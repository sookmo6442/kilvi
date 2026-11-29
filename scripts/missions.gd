extends Node
## 임무: 표적 암살, 무피격, 봉인 부적 회수.
## 처음 MISSION_FIRST초, 그 뒤 MISSION_INTERVAL초마다 하나씩 랜덤으로 낸다(같은 임무 연속 금지, 보스전 중에는 쉰다).
## 성공하면 보물 상자나 특수 아이템을 주고, 어려운 임무(부적 회수)는 둘 다 준다. 실패해도 벌칙은 없다.

const MarkerScript := preload("res://scripts/mission_marker.gd")
const EnemyScript := preload("res://scripts/enemy.gd")

var main: Node # main.gd
var active := ""
var left := 0.0
var _next := GameData.MISSION_FIRST
var _last := ""

var _target: Enemy = null
var _last_hp := 0.0
var _talismans: Array = [] # 아직 안 주운 부적 표식
var _got := 0


func update(delta: float) -> void:
	var p: Player = main.player
	if active == "":
		if main._boss != null:
			_next = maxf(_next, main.time + 20.0)
			return
		if main.time >= _next:
			_next = main.time + GameData.MISSION_INTERVAL
			_start(_pick())
		return

	var d: Dictionary = GameData.MISSIONS[active]
	left -= delta
	var info := ""
	match active:
		"target":
			if _target == null or not is_instance_valid(_target):
				return
			left = _target.target_time_left
		"no_hit":
			if p.hp < _last_hp:
				_finish(false)
				main.hud.break_edge()
				return
			_last_hp = p.hp
		"talisman":
			for m in _talismans.duplicate():
				if p.global_position.distance_to(m.global_position) < d.pickup + Player.HIT_RADIUS:
					_talismans.erase(m)
					_got += 1
					_pickup_fx(m.global_position)
					m.queue_free()
			if _talismans.is_empty():
				_finish(true)
				return
			info = "  %d/%d" % [_got, d.count]
	main.hud.set_contract("%s  %d초%s" % [d.name, ceili(left), info])
	if left <= 0.0 and active != "target":
		# 무피격은 시간을 버티면 성공, 나머지는 시간 초과로 실패
		_finish(active == "no_hit")


func _pick() -> String:
	var ids := GameData.MISSIONS.keys()
	ids.erase(_last)
	return ids[randi() % ids.size()]


func _start(id: String) -> void:
	var p: Player = main.player
	active = id
	_last = id
	left = GameData.MISSIONS[id].time
	_last_hp = p.hp
	match id:
		"target":
			var e: Enemy = EnemyScript.new()
			e.setup("fox", p, main._hp_mult(), true, left)
			e.position = main._random_edge_position()
			e.killed.connect(main._on_enemy_killed)
			main.world.add_child(e)
			_target = e
			main.hud.flash_message("표적 출현!")
		"no_hit":
			main.hud.set_edge(true)
			main.hud.flash_message("임무: 30초 동안 맞지 마라")
		"talisman":
			# 부적을 사방에 고르게 흩뿌린다(방향은 조금씩 흔든다)
			var d: Dictionary = GameData.MISSIONS[id]
			_got = 0
			_talismans.clear()
			var base := randf() * TAU
			for i in d.count:
				var ang: float = base + TAU * i / d.count + randf_range(-0.35, 0.35)
				var dist := randf_range(d.dist[0], d.dist[1])
				_talismans.append(_marker("talisman", p.global_position + Vector2.from_angle(ang) * dist))
			main.hud.flash_message("임무: 흩어진 봉인 부적 %d장을 모아라" % d.count)


func _marker(kind: String, at: Vector2) -> Node2D:
	var m: Node2D = MarkerScript.new()
	m.kind = kind
	m.player = main.player
	m.position = at
	main.world.add_child(m)
	return m


## 부적을 주우면 작은 빛과 함께 주변 적을 살짝 밀어낸다(줍는 순간 몰매 맞지 않게)
func _pickup_fx(at: Vector2) -> void:
	main.hud.flash_message("부적 %d / %d" % [_got, GameData.MISSIONS.talisman.count])
	main.post_fx.execution_flash(0.25)
	for e in main.get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead or enemy is Boss:
			continue
		var to := enemy.global_position - at
		if to.length() < 70.0:
			enemy.take_damage(0.0, to.normalized() * 260.0)


## 표적이 죽거나 도망쳤을 때 main에서 부른다.
func on_target_done(success: bool, pos: Vector2) -> void:
	if active != "target":
		return
	_finish(success, pos)


func _finish(success: bool, pos: Vector2 = Vector2.INF) -> void:
	var id := active
	active = ""
	_target = null
	for m in _talismans:
		if m != null and is_instance_valid(m):
			m.queue_free()
	_talismans.clear()
	main.hud.set_contract("")
	main.hud.set_edge(false)
	if not success:
		main.hud.flash_message({"target": "표적이 도망쳤다", "no_hit": "무피격 실패", "talisman": "부적이 바람에 흩어졌다"}[id])
		return
	main.hud.flash_message("임무 완수!")
	main.post_fx.execution_flash(1.0)
	main._hitstop(0.12)
	var p: Player = main.player
	if pos == Vector2.INF:
		pos = p.global_position + Vector2.from_angle(randf() * TAU) * 30.0
	if GameData.MISSIONS[id].hard:
		main.drop_chest(pos)
		main.drop_item(main.random_item(), pos + Vector2(24, 0))
	elif randf() < 0.5:
		main.drop_chest(pos)
	else:
		main.drop_item(main.random_item(), pos)
