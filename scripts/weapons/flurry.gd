extends Weapon
## 난무(체술, 근접): range 안에 적이 있으면 자동으로 연속 베기. 1~3레벨 3연속, 4레벨부터 5연속.
## 앞의 타는 가장 가까운 적 쪽으로 부채꼴, 마지막 타는 크게 한 바퀴. 8레벨은 마지막 타에 충격파.
## 멀리 있으면 나가지 않는다 (파고들어야 쓰는 기술). 맞힐 때마다 기세가 쌓인다.

const SlashArc := preload("res://scripts/effects/slash_arc.gd")
const Explosion := preload("res://scripts/effects/explosion.gd")

var _hits_left := 0
var _hit_t := 0.0
var _hit_i := 0


func get_cooldown() -> float:
	return maxf(0.5, tech("flurry", "cooldown"))


func _hits() -> int:
	return 5 if level >= 4 else 3


func _range() -> float:
	return tech("flurry", "range") * player.area


func can_fire() -> bool:
	return _hits_left <= 0 and nearest_enemy(_range()) != null


func fire() -> void:
	start_combo()


## 연속 베기 시작. instant면 모든 타를 한 번에 (반격 난무)
func start_combo(instant: bool = false) -> void:
	if player == null:
		return
	_cooldown_left = get_cooldown() * player.cooldown_mult
	_hit_i = 0
	if instant:
		for i in _hits():
			_hit_i = i
			_do_hit(i == _hits() - 1)
		_hits_left = 0
		return
	_hits_left = _hits()
	_hit_t = 0.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _hits_left <= 0 or player == null or player.is_dead:
		return
	_hit_t -= delta
	if _hit_t <= 0.0:
		_hit_t = GameData.TECH.flurry.interval
		_hits_left -= 1
		_do_hit(_hits_left == 0)
		_hit_i += 1


func _do_hit(final: bool) -> void:
	var world := player.world
	if world == null:
		return
	var pos := player.global_position
	var target := nearest_enemy(_range() * 1.6)
	var aim := (target.global_position - pos).angle() if target else player.facing.angle()
	var dmg := tech("flurry", "damage") * player.might * (1.6 if final else 1.0)
	var r := (tech("flurry", "finisher") if final else tech("flurry", "radius")) * player.area_visual() * lv_size()
	var sweep := TAU if final else 2.2
	# 칼자국: 좌우로 번갈아 휘두른다
	var sgn := 1.0 if _hit_i % 2 == 0 else -1.0
	var fx: Node2D = SlashArc.new()
	fx.position = pos
	fx.radius = r
	fx.sweep = sweep * sgn
	fx.start_angle = aim - fx.sweep / 2.0
	fx.duration = 0.08 if not final else 0.13
	fx.color = Color(1.0, 0.85, 0.5) if not final else Color(1.0, 0.6, 0.2)
	fx.follow = player
	world.add_child(fx)
	var any := false
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - pos
		if to.length() > r + enemy.radius * enemy.size_mult:
			continue
		if not final and to.length() > 10.0 and absf(angle_difference(aim, to.angle())) > sweep / 2.0:
			continue
		any = true
		player.body_hit(enemy, dmg, to.normalized() * (180.0 if final else 50.0))
	if final and level >= 8:
		# 충격파
		var wave: Node2D = Explosion.new()
		wave.position = pos
		wave.radius = r * 1.8
		wave.color = Color(1.0, 0.75, 0.3)
		world.add_child(wave)
		for enemy in enemies_in_radius(pos, r * 1.8):
			player.body_hit(enemy, dmg * 0.6, (enemy.global_position - pos).normalized() * 220.0)
	if final and any:
		player.hitstop(0.035)
