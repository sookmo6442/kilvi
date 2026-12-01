class_name Enemy
extends Area2D
## 일반 적. 플레이어를 향해 다가가고, 닿으면 피해를 준다.
## 충돌 레이어 2(enemies)에 있어서 무기가 감지한다.

signal killed(enemy: Enemy)

var type_id := "wisp"
var player: Player
var max_hp := 6.0
var hp := 6.0
var speed := 38.0
var damage := 5.0
var radius := 7.0
var xp_value := 1
var color := Color.WHITE
var behavior := "chase"
var dead := false
## 달빛 모래: 0보다 크면 모든 적과 적 탄이 멈춘다(main이 줄인다).
static var frozen_left := 0.0
## 킬비의 치명타 확률 (네잎클로버). 치명타는 피해 2배. 판 시작 때 0으로.
static var crit_chance := 0.0
var slow_time := 0.0
var spark_hit_ms := -100000 # 뇌둔 전기장에 마지막으로 맞은 때 (겹친 전기장 중복 피해 막기)

## 암살 표식: 쿠나이에 맞을 때마다 1개. mark_limit개가 되면 즉시 처형.
var marks := 0
var mark_limit := 3
var executed := false

## 표적 의뢰 대상(엘리트). 제한 시간 안에 못 잡으면 도망간다.
var is_target := false
var target_time_left := 0.0
var escaped := false
var size_mult := 1.0
var knock_resist := 0.0
var is_boss := false
## 적끼리 겹치지 않게 main이 매 프레임 채워 주는 밀어내기 벡터
var separation := Vector2.ZERO

var _knock := Vector2.ZERO
var _flash := 0.0
var _crit := 0.0 # 치명타를 맞으면 잠깐 노랗게 번쩍
var _punch := 0.0 # 맞으면 1이 되어 몸이 찌그러졌다 돌아온다
## 마지막으로 맞은 방향 (쓰러질 때 조각이 이쪽으로 튄다)
var last_hit_dir := Vector2.ZERO
var _t := 0.0
var _charge_timer := 0.0
var _charge_dir := Vector2.ZERO
var _charging := 0.0
## 예고 후 돌진(까마귀 급강하, 닌자 순보). 예고 중에는 멈춰서 돌진 방향에 붉은 선을 그린다.
var _windup := 0.0
var _windup_len := 0.0 # 예고선 길이(px)
var _rush_left := 0.0
var _rush_speed := 0.0
var _recover := 0.0 # 돌진 뒤 잠깐 물러나는 시간(까마귀)


func setup(id: String, p: Player, hp_mult: float, target: bool = false, target_time: float = 30.0) -> void:
	var d: Dictionary = GameData.ENEMIES[id]
	type_id = id
	player = p
	max_hp = d.hp * hp_mult
	hp = max_hp
	speed = d.speed
	damage = d.damage
	radius = d.radius
	xp_value = d.xp
	color = d.color
	behavior = d.behavior
	_charge_timer = randf_range(1.5, 3.0)
	_t = randf() * 10.0
	if behavior == "tank":
		knock_resist = 0.85
	if target:
		is_target = true
		target_time_left = target_time
		max_hp *= 12.0
		hp = max_hp
		damage *= 1.5
		xp_value = 10
		size_mult = 1.7
		mark_limit = 6


func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)
	add_to_group("enemies")


## 보스 1:1 결투 중에는 잡몹이 멈춘다: 무기가 노리지 않게 적 무리에서 빼고, 흐리게 그린다.
var duel_frozen := false


func set_duel_frozen(on: bool) -> void:
	if dead or on == duel_frozen:
		return
	duel_frozen = on
	if on:
		remove_from_group("enemies")
		add_to_group("duel_frozen")
		collision_layer = 0
		modulate = Color(0.45, 0.45, 0.6, 0.55)
	else:
		remove_from_group("duel_frozen")
		add_to_group("enemies")
		collision_layer = 2
		modulate = Color.WHITE


func _physics_process(delta: float) -> void:
	if dead or player == null or duel_frozen:
		return
	if Enemy.frozen_left > 0.0:
		modulate = Color(0.6, 0.8, 1.4)
		return
	modulate = Color.WHITE
	_t += delta
	slow_time = maxf(slow_time - delta, 0.0)
	if is_target:
		target_time_left -= delta
		if target_time_left <= 0.0:
			_escape()
			return
	# 은신 중이면 킬비가 마지막으로 보였던 자리로 간다
	var to_goal := player.chase_position() - global_position
	var goal_dist := to_goal.length()
	var dir := to_goal / goal_dist if goal_dist > 2.0 else Vector2.ZERO
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	# 화면 밖으로 너무 멀리 뒤처진 적은 킬비 근처 화면 가장자리로 다시 데려온다
	if dist > 650.0 and not is_target:
		global_position = player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(370.0, 420.0)
		return
	var spd := speed * (0.5 if slow_time > 0.0 else 1.0)

	if behavior == "swarm":
		# 박쥐: 지그재그로 날아든다
		dir = dir.rotated(sin(_t * 6.0) * 0.7)
	elif behavior == "ninja" or behavior == "swoop":
		# 예고 → 돌진. 잡몹은 탄을 쏘지 않는다(탄막은 보스만).
		if _windup > 0.0:
			_windup -= delta
			dir = Vector2.ZERO
			queue_redraw()
			if _windup <= 0.0:
				var d: Dictionary = GameData.ENEMY_DASH[behavior]
				_rush_left = d.dash_time
				_rush_speed = d.dash_len / d.dash_time
		elif _rush_left > 0.0:
			_rush_left -= delta
			dir = _charge_dir
			spd = _rush_speed
			if _rush_left <= 0.0:
				_recover = GameData.ENEMY_DASH[behavior].recover
		elif _recover > 0.0:
			_recover -= delta
			dir = -dir # 돌진 뒤 잠깐 물러난다
		else:
			if behavior == "swoop":
				# 까마귀: 140px쯤 거리를 두고 빙빙 돈다
				if dist < 110.0:
					dir = -dir
				elif dist < 170.0:
					dir = dir.orthogonal() * (1.0 if int(_t / 3.0) % 2 == 0 else -1.0)
			_charge_timer -= delta
			var d: Dictionary = GameData.ENEMY_DASH[behavior]
			if _charge_timer <= 0.0 and dist < d.trigger and not player.is_stealthed():
				_charge_timer = randf_range(d.interval[0], d.interval[1])
				if behavior == "ninja" and dist > 110.0:
					# 그림자 닌자: 연기와 함께 킬비 가까이로 순간이동한 뒤 벤다
					var puff := preload("res://scripts/effects/smoke_puff.gd").new()
					puff.position = global_position
					get_parent().add_child(puff)
					position += to_player.normalized() * (dist - 90.0)
					to_player = player.global_position - global_position
				_charge_dir = to_player.normalized()
				_windup = d.windup
				# 화면 안에서 예고할 때만 소리(멀리 있는 적까지 울리면 시끄럽다)
				var off := (global_position - player.global_position).abs()
				if off.x < 480.0 and off.y < 270.0:
					Sfx.play("warn")
				_windup_len = d.dash_len
				dir = Vector2.ZERO
	elif behavior == "charge":
		_charge_timer -= delta
		if _charging > 0.0:
			_charging -= delta
			dir = _charge_dir
			spd *= 2.8
		elif _charge_timer <= 0.0 and dist < 180.0:
			_charge_dir = dir
			_charging = 0.45
			_charge_timer = randf_range(2.2, 3.2)

	if root_left > 0.0 or stun_left > 0.0:
		spd = 0.0 # 덩굴에 묶이거나 기절해서 제자리
		_windup = 0.0
		_rush_left = 0.0
	position += dir * spd * delta + _knock * delta + separation * delta
	separation = Vector2.ZERO
	_knock = _knock.move_toward(Vector2.ZERO, GameData.JUICE.knock_friction * delta)

	if dist < radius * size_mult + Player.HIT_RADIUS:
		player.take_damage(damage)

	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			queue_redraw()
	if _crit > 0.0:
		_crit -= delta
		if _crit <= 0.0:
			queue_redraw()
	# 좌우 방향 + 살랑임
	var flip := -1.0 if to_player.x < 0.0 else 1.0
	scale = Vector2(flip, 1.0 + sin(_t * 8.0) * 0.06) * size_mult * punch_scale()
	_punch = maxf(_punch - delta * 9.0, 0.0)


## 맞은 직후 몸이 옆으로 퍼지고 납작해졌다가 돌아온다
func punch_scale() -> Vector2:
	if _punch <= 0.0:
		return Vector2.ONE
	var s: float = GameData.JUICE.squash * _punch * _punch
	return Vector2(1.0 + s, 1.0 - s * 0.8)


# --- 상태 이상 (인술) ---------------------------------------------------
var wet_left := 0.0   # 수둔: 젖음. 젖은 적에게 떨어진 번개는 주변 젖은 적에게 튄다.
var burn_left := 0.0  # 화둔: 불탐. 0.5초마다 피해.
var burn_dps := 0.0
var _burn_tick := 0.0
var root_left := 0.0  # 목둔: 묶임. 제자리에 고정된다(보스는 느려지기만).
var smoked_left := 0.0 # 연기탄 안에 있음(연막 저격 조합)
var stun_left := 0.0  # 검은토끼 분신술: 기절. 제자리에 멈춘다(보스는 짧게).


func apply_stun(t: float) -> void:
	stun_left = maxf(stun_left, t * (0.3 if is_boss else 1.0))
	queue_redraw()


func apply_root(t: float) -> void:
	if root_left <= 0.0:
		queue_redraw()
	root_left = maxf(root_left, t * (0.3 if is_boss else 1.0))


func apply_wet(t: float) -> void:
	if wet_left <= 0.0:
		queue_redraw()
	wet_left = maxf(wet_left, t)


func apply_burn(t: float, dps: float) -> void:
	if burn_left <= 0.0:
		queue_redraw()
	burn_left = maxf(burn_left, t)
	burn_dps = maxf(burn_dps, dps)


func _process(delta: float) -> void:
	if dead:
		return
	if wet_left > 0.0:
		wet_left -= delta
		if wet_left <= 0.0:
			queue_redraw()
	if root_left > 0.0:
		root_left -= delta
		if root_left <= 0.0:
			queue_redraw()
	if stun_left > 0.0:
		stun_left -= delta
		queue_redraw()
	smoked_left = maxf(smoked_left - delta, 0.0)
	if burn_left > 0.0:
		burn_left -= delta
		_burn_tick += delta
		if _burn_tick >= 0.5:
			_burn_tick -= 0.5
			take_damage(burn_dps * 0.5)
		if burn_left <= 0.0:
			burn_dps = 0.0
			queue_redraw()


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> void:
	if dead:
		return
	var crit := false
	if crit_chance > 0.0 and amount < hp and randf() < crit_chance:
		amount *= 2.0
		_crit = 0.15
		crit = true
	hp -= amount
	_knock += knockback * (1.0 - knock_resist) * GameData.JUICE.knock_mult
	if knockback != Vector2.ZERO:
		last_hit_dir = knockback.normalized()
		_punch = 1.0
	elif amount > 0.0 and _punch < 0.5:
		_punch = 0.5
	_flash = GameData.JUICE.flash_time
	queue_redraw()
	if amount > 0.0:
		Juice.enemy_hit(self, amount, knockback, crit)
	if hp <= 0.0:
		dead = true
		killed.emit(self)
		queue_free()


func add_mark() -> void:
	if dead:
		return
	marks += 1
	if marks >= mark_limit:
		executed = true
		take_damage(hp + 1.0)
	else:
		queue_redraw()


func _escape() -> void:
	# 표적이 연기와 함께 사라진다
	dead = true
	escaped = true
	var puff := preload("res://scripts/effects/smoke_puff.gd").new()
	puff.position = global_position
	get_parent().add_child(puff)
	killed.emit(self)
	queue_free()


func _draw() -> void:
	_draw_marks()
	if _windup > 0.0:
		# 돌진 예고선: 돌진할 길을 붉게 보여 준다(몸의 좌우 반전과 크기를 되돌려서)
		var local := _charge_dir * _windup_len
		local.x *= signf(scale.x) if scale.x != 0.0 else 1.0
		local /= size_mult
		var blink := 0.35 + 0.35 * sin(_t * 30.0)
		draw_line(Vector2.ZERO, local, Color(1.0, 0.2, 0.15, blink), 2.0)
		draw_circle(local, 3.0, Color(1.0, 0.2, 0.15, blink))
	var c := Color(1.0, 0.9, 0.2) if _crit > 0.0 else (Color.WHITE if _flash > 0.0 else color)
	if type_id == "wisp":
		draw_circle(Vector2.ZERO, radius, c)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-radius, 0), Vector2(0, -radius * 2.2), Vector2(radius, 0)]), c)
		draw_rect(Rect2(1, -2, 2, 3), Color(0.1, 0.1, 0.2))
		draw_rect(Rect2(-3, -2, 2, 3), Color(0.1, 0.1, 0.2))
	elif type_id == "bat":
		var flap := sin(_t * 20.0) * 3.0
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(-9, -3 + flap), Vector2(-5, 2)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(9, -3 + flap), Vector2(5, 2)]), c)
		draw_circle(Vector2.ZERO, radius * 0.7, c)
		draw_rect(Rect2(1, -1, 1, 1), Color(1, 0.3, 0.3))
		draw_rect(Rect2(-2, -1, 1, 1), Color(1, 0.3, 0.3))
	elif type_id == "imp":
		draw_circle(Vector2.ZERO, radius, c)
		draw_colored_polygon(PackedVector2Array([Vector2(-3, -7), Vector2(0, -15), Vector2(2, -7)]), Color(0.95, 0.9, 0.8))
		draw_rect(Rect2(1, -3, 2, 2), Color(1, 1, 0.5))
		draw_rect(Rect2(-4, -3, 2, 2), Color(1, 1, 0.5))
		draw_line(Vector2(7, -6), Vector2(12, 4), Color(0.45, 0.3, 0.15), 3.0)
	elif type_id == "ninja":
		# 그림자 닌자: 검은 두건 + 붉은 눈 + 머리띠
		draw_circle(Vector2.ZERO, radius, c)
		draw_rect(Rect2(-radius, -3, radius * 2, 2), Color(0.6, 0.1, 0.1))
		draw_line(Vector2(-radius, -2), Vector2(-radius - 6, 0 + sin(_t * 9.0) * 2.0), Color(0.6, 0.1, 0.1), 1.0)
		draw_rect(Rect2(2, -1, 3, 1), Color(1.0, 0.25, 0.2))
	elif type_id == "crow":
		# 급강하 까마귀: 검은 몸 + 부리 + 펼친 날개(급강하 중엔 접는다)
		draw_circle(Vector2.ZERO, radius, c)
		draw_colored_polygon(PackedVector2Array([Vector2(5, -3), Vector2(12, -1), Vector2(5, 1)]), Color(1.0, 0.75, 0.2))
		var wing := 0.3 if _rush_left > 0.0 else 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(-4, -2), Vector2(-12, -10 * wing), Vector2(-14, 1)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(-2, 2), Vector2(-10, 9 * wing), Vector2(-13, 3)]), c)
		draw_circle(Vector2(3, -3), 1.5, Color(1.0, 0.3, 0.2))
	elif type_id == "turtle":
		# 돌 거북: 등껍질 + 머리
		draw_circle(Vector2(9, 2), 4.0, Color(0.45, 0.5, 0.42))
		draw_circle(Vector2.ZERO, radius, c)
		draw_circle(Vector2.ZERO, radius * 0.65, c.darkened(0.25))
		draw_line(Vector2(-radius * 0.6, 0), Vector2(radius * 0.6, 0), c.darkened(0.4), 1.0)
		draw_line(Vector2(0, -radius * 0.6), Vector2(0, radius * 0.6), c.darkened(0.4), 1.0)
	else:
		# 여우 자객: 몸통 + 귀 + 꼬리 + 가면
		draw_circle(Vector2.ZERO, radius, c)
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -6), Vector2(-3, -15), Vector2(0, -7)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(1, -7), Vector2(5, -15), Vector2(7, -5)]), c)
		draw_colored_polygon(PackedVector2Array([Vector2(-7, 2), Vector2(-17, -4), Vector2(-14, 6)]), c)
		draw_circle(Vector2(3, -1), 4.0, Color(0.95, 0.93, 0.88))
		draw_line(Vector2(1, -2), Vector2(3, -2), Color.RED, 1.0)
		draw_line(Vector2(4, -2), Vector2(6, -2), Color.RED, 1.0)


func _draw_marks() -> void:
	# 크기 배율을 되돌려서 표식을 원래 크기로 그린다 (모양이 좌우 대칭이라 반전은 무시)
	var inv := Vector2.ONE / size_mult
	if is_target:
		# 머리 위 붉은 표적 표시
		var top := Vector2(0, -radius - 12)
		draw_set_transform(top, 0.0, inv)
		draw_arc(Vector2.ZERO, 5.0, 0, TAU, 16, Color(1.0, 0.2, 0.15), 1.5)
		draw_line(Vector2(-7, 0), Vector2(7, 0), Color(1.0, 0.2, 0.15), 1.0)
		draw_line(Vector2(0, -7), Vector2(0, 7), Color(1.0, 0.2, 0.15), 1.0)
	if marks > 0:
		draw_set_transform(Vector2(0, radius + 5), 0.0, inv)
		var w := mark_limit * 4.0
		for i in mark_limit:
			var c := Color(1.0, 0.25, 0.2) if i < marks else Color(0, 0, 0, 0.35)
			draw_rect(Rect2(-w / 2.0 + i * 4.0, 0, 3, 3), c)
	_draw_status(inv)
	if is_target:
		_draw_target_arrow()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 표적 임무: 화면 밖이면 가장자리에 깜빡이는 주황 화살표와 조준 표시 (보스의 빨간 화살표와 구분)
func _draw_target_arrow() -> void:
	# 좌우 뒤집힘·크기·흔들림을 되돌려 월드 방향 그대로 그린다
	draw_set_transform_matrix(get_global_transform().affine_inverse() * Transform2D(0.0, global_position))
	var at := SpecialItem.offscreen_point(self, player)
	if at == Vector2.INF:
		return
	var col := Color(1.0, 0.55, 0.1, 0.6 + 0.4 * absf(sin(_t * 6.0)))
	SpecialItem.draw_offscreen_arrow(self, player, col, 1.8)
	# 화살표 안쪽(화면 가운데 쪽)에 작은 조준 표시
	var c := at - (global_position - player.global_position).normalized() * 16.0
	draw_circle(c, 7.0, Color(0, 0, 0, 0.55))
	draw_arc(c, 5.0, 0, TAU, 16, col, 1.5)
	draw_line(c + Vector2(-7, 0), c + Vector2(7, 0), col, 1.0)
	draw_line(c + Vector2(0, -7), c + Vector2(0, 7), col, 1.0)


func _draw_status(inv: Vector2) -> void:
	if root_left > 0.0:
		# 발목을 감은 덩굴
		draw_set_transform(Vector2(0, radius * 0.6), 0.0, inv)
		draw_arc(Vector2.ZERO, radius * 0.9, 0.2, PI - 0.2, 10, Color(0.3, 0.7, 0.25), 2.0)
		draw_arc(Vector2(0, -3), radius * 0.8, 0.4, PI - 0.4, 10, Color(0.4, 0.8, 0.3), 1.5)
	if stun_left > 0.0:
		# 기절: 머리 위를 도는 작은 별 셋
		draw_set_transform(Vector2(0, -radius - 4), 0.0, inv)
		var t := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var a := t * 6.0 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * 6.0, sin(a) * 2.0), 1.5, Color(1.0, 0.9, 0.4))
	# 머리 위 작은 상태 표시: 젖음(물방울), 불탐(불꽃)
	var x := -4.0 if wet_left > 0.0 and burn_left > 0.0 else 0.0
	if wet_left > 0.0:
		draw_set_transform(Vector2(x, -radius - 6), 0.0, inv)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(2.5, 0), Vector2(-2.5, 0)]), Color(0.4, 0.7, 1.0))
		draw_circle(Vector2(0, 0.5), 2.5, Color(0.4, 0.7, 1.0))
		x += 8.0
	if burn_left > 0.0:
		draw_set_transform(Vector2(x, -radius - 6), 0.0, inv)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -5), Vector2(3, 1), Vector2(0, 3), Vector2(-3, 1)]), Color(1.0, 0.45, 0.1))
		draw_circle(Vector2(0, 1), 1.5, Color(1.0, 0.85, 0.3))
