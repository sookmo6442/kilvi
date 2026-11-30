class_name Boss
extends Enemy
## 보스. 패턴 서너 개를 쿨타임마다 돌린다. 탄막(나선, 고리, 쓸기, 조여드는 원)이 섞인다.
## 체력이 절반 아래(phase2)면 탄이 늘고 간격이 짧아진다.
## 암살 표식이 mark_limit개 쌓이면 3초간 그로기(멈춤, 받는 피해 2배).

signal staggered(boss: Boss)

const STAGGER_TIME := 3.0

var boss_id := ""
var boss_name := ""
var is_final := false
var stagger_left := 0.0

var _a := 2.0
var _b := 5.0
var _c := 7.0
var _dash_tele := 0.0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _dash_len := 160.0 # 이번 돌진 거리. 예고선 길이와 같다

const DASH_SPEED := 340.0
var _burst_left := 0
var _burst_t := 0.0
var _blink_t := 0.0
var _blink_to := Vector2.ZERO
var _d := 9.0
# 나선 탄막: 남은 시간 동안 arms 갈래로 돌며 쏜다
var _spiral_left := 0.0
var _spiral_t := 0.0
var _spiral_ang := 0.0
var _spiral_arms := 2
var _spiral_step := 0.25
var _spiral_speed := 90.0
var _spiral_color := Color.WHITE
# 쓸기 탄막: 킬비 쪽 부채꼴을 한쪽 끝에서 반대쪽 끝으로 훑는다
var _sweep_left := 0.0
var _sweep_total := 1.0
var _sweep_t := 0.0
var _sweep_base := 0.0


func setup_boss(d: Dictionary, p: Player, hp_mult: float) -> void:
	boss_id = d.id
	boss_name = d.name
	type_id = d.id
	player = p
	max_hp = d.hp * hp_mult
	hp = max_hp
	speed = d.speed
	damage = d.damage
	radius = d.radius
	color = d.color
	mark_limit = d.mark_limit
	xp_value = 30
	is_boss = true
	is_final = d.get("final", false)
	knock_resist = 0.95


# --- 등장: 하늘에서 떨어진다 -------------------------------------------------
# 처음 drop_left초 동안은 땅에 그림자(붉은 경고 고리)만 커지고, 몸은 위에서 점점 빨라지며 떨어진다.
# 떨어지는 동안은 공격도 안 하고 맞지도 않는다. 땅에 닿으면 landed 신호.
signal landed(boss: Boss)

const DROP_HEIGHT := 420.0
var drop_left := 0.0
var _drop_total := 1.0


func start_drop(seconds: float) -> void:
	drop_left = seconds
	_drop_total = seconds


func _ready() -> void:
	super()
	if drop_left > 0.0:
		remove_from_group("enemies") # 무기가 노리지 않게
		collision_layer = 0


## 마지막 DROP_FALL초에만 순식간에 내리꽂힌다. 그 전에는 화면 위 멀리(안 보임) 있고 그림자만 커진다.
const DROP_FALL := 0.1


func _drop_height() -> float:
	if drop_left > DROP_FALL:
		return 3000.0
	var k := drop_left / DROP_FALL # 1 → 0
	return DROP_HEIGHT * k


func _update_drop(delta: float) -> void:
	_t += delta
	drop_left -= delta
	queue_redraw()
	if drop_left <= 0.0:
		drop_left = 0.0
		add_to_group("enemies")
		collision_layer = 2
		landed.emit(self)


func _draw_drop_shadow() -> void:
	var k := 1.0 - drop_left / _drop_total
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2(0, radius * 2.0), radius * (0.5 + 1.2 * k), Color(0, 0, 0, 0.25 + 0.35 * k))
	var pulse := 0.5 + 0.5 * absf(sin(_t * 10.0))
	draw_arc(Vector2(0, radius * 2.0), radius * 2.2, 0.0, TAU, 32, Color(1.0, 0.2, 0.15, 0.4 + 0.4 * pulse), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var h := _drop_height()
	if drop_left <= DROP_FALL:
		# 내리꽂히는 빛줄기: 몸 위로 길게 남는 잔상
		for w in [radius * 1.6, radius * 0.7]:
			draw_line(Vector2(0, -h), Vector2(0, -h - 260.0), Color(1.0, 0.95, 0.85, 0.35 if w > radius else 0.8), w)
	draw_set_transform(Vector2(0, -h), 0.0, Vector2.ONE)


func phase2() -> bool:
	return hp < max_hp * 0.5


func _physics_process(delta: float) -> void:
	if dead or player == null:
		return
	if drop_left > 0.0:
		_update_drop(delta)
		return
	if Enemy.frozen_left > 0.0:
		modulate = Color(0.6, 0.8, 1.4)
		return
	modulate = Color.WHITE
	_t += delta
	if _flash > 0.0:
		_flash -= delta
	queue_redraw()
	for i in range(_claws.size() - 1, -1, -1):
		_claws[i][0] -= delta
		if _claws[i][0] <= 0.0:
			_claws.remove_at(i)
	if stagger_left > 0.0:
		stagger_left -= delta
		return

	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var dir := (player.chase_position() - global_position).normalized()
	var spd := speed * (0.6 if slow_time > 0.0 else 1.0)
	slow_time = maxf(slow_time - delta, 0.0)

	_a -= delta
	_b -= delta
	_c -= delta
	_d -= delta
	_update_spiral(delta)
	_update_sweep(delta)
	match boss_id:
		"big_goblin": dir = _goblin(delta, dir)
		"gumiho":
			if duel:
				_gumiho_duel(delta, to_player)
				dir = Vector2.ZERO
			else:
				_gumiho(delta, to_player)
		"great_crow": _crow(delta)
		"moon_hunter": dir = _hunter(delta, to_player, dir)

	if _dash_tele > 0.0:
		dir = Vector2.ZERO
	elif _dash_left > 0.0:
		# 돌진은 느려짐을 무시하고 예고선 끝까지 정확히 간다
		# (졸개 무리에 밀리거나 넉백되지 않게 이때는 위치만 옮긴다)
		dir = _dash_dir
		spd = DASH_SPEED
		separation = Vector2.ZERO
		_knock = Vector2.ZERO
	if root_left > 0.0 and _dash_left <= 0.0:
		spd *= 0.4 # 덩굴: 보스는 느려지기만
	if stun_left > 0.0 and _dash_left <= 0.0:
		spd = 0.0 # 분신술 기절(보스는 짧게)
	position += dir * spd * delta + _knock * delta + separation * 0.2 * delta
	separation = Vector2.ZERO
	_knock = _knock.move_toward(Vector2.ZERO, GameData.JUICE.knock_friction * delta)

	if dist < radius + Player.HIT_RADIUS and not duel:
		player.take_damage(damage)
	scale = Vector2(-1.0 if to_player.x < 0.0 else 1.0, 1.0 + sin(_t * 5.0) * 0.04) * punch_scale()
	_punch = maxf(_punch - delta * 9.0, 0.0)


# --- 패턴 ---------------------------------------------------------------

func _goblin(delta: float, dir: Vector2) -> Vector2:
	# 돌진: 0.7초 예고선 → 0.6초 돌진
	if _dash_tele > 0.0:
		_dash_tele -= delta
		if _dash_tele <= 0.0:
			_dash_left = _dash_len / DASH_SPEED
	elif _dash_left > 0.0:
		_dash_left -= delta
		if _dash_left <= 0.0:
			# 곤봉 내려찍기: 멈춘 자리에서 느리게 퍼지다 빨라지는 고리
			_ring(14 if not phase2() else 20, 60.0, Color(1.0, 0.45, 0.3), 4.0, 90.0)
	elif _a <= 0.0:
		_a = 4.0 if not phase2() else 3.2
		var to_p := player.global_position - global_position
		_dash_dir = to_p.normalized()
		# 킬비가 있던 자리를 조금 지나칠 만큼 돌진한다
		_dash_len = clampf(to_p.length() + 50.0, 120.0, 300.0)
		_dash_tele = 0.7
	# 도깨비불 나선
	if _c <= 0.0 and _spiral_left <= 0.0:
		_c = 6.5 if not phase2() else 5.0
		_start_spiral(2.4, 2 if not phase2() else 3, 0.23, 85.0, Color(0.55, 0.8, 1.0))
	# 졸개 소환
	if _b <= 0.0:
		_b = 9.0
		_summon("wisp", 6)
	return dir * (0.0 if _spiral_left > 0.0 else 1.0)


func _gumiho(_delta: float, to_player: Vector2) -> void:
	# 휘어지는 여우불: 양쪽으로 감기며 퍼진다
	if _c <= 0.0:
		_c = 5.5 if not phase2() else 4.2
		var n := 12
		for i in n:
			for sgn in [-1.0, 1.0]:
				var b := EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(TAU * i / n) * 85.0, damage * 0.5, player, Color(1.0, 0.4, 0.6), 3.5)
				b.turn = 0.9 * sgn
				b.life = 5.0
	# 2페이즈: 아홉 꼬리 나선
	if phase2() and _d <= 0.0 and _spiral_left <= 0.0:
		_d = 7.0
		_start_spiral(3.0, 3, 0.19, 95.0, Color(1.0, 0.85, 0.6))
	# 여우불 고리
	if _a <= 0.0:
		_a = 3.2 if not phase2() else 2.4
		var n := 16 if not phase2() else 22
		var off := randf() * TAU
		for i in n:
			EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(off + TAU * i / n) * 90.0, damage * 0.6, player, Color(1.0, 0.55, 0.2), 4.0)
	# 조준 부채꼴 3연발
	if _b <= 0.0:
		_b = 6.0
		_burst_left = 3
		_burst_t = 0.0
	if _burst_left > 0:
		_burst_t -= get_physics_process_delta_time()
		if _burst_t <= 0.0:
			_burst_t = 0.25
			_burst_left -= 1
			var base := to_player.angle()
			for k in 5:
				EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(base + (k - 2) * 0.18) * 130.0, damage * 0.5, player, Color(1.0, 0.8, 0.4))


func _crow(_delta: float) -> void:
	# 깃털비: 킬비 주변 경고 원
	if _a <= 0.0:
		_a = 5.0 if not phase2() else 3.8
		AoeWarning.spawn(get_parent(), player.global_position, 28.0, 1.1, damage, player)
		for i in (8 if not phase2() else 12):
			var pos := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 130.0)
			AoeWarning.spawn(get_parent(), pos, 26.0, 1.1 + randf() * 0.4, damage, player)
	if _b <= 0.0:
		_b = 8.0
		_summon("crow", 3)
	# 날개 쓸기: 킬비 쪽 120도를 깃털로 훑는다
	if _c <= 0.0 and _sweep_left <= 0.0:
		_c = 6.0 if not phase2() else 4.5
		_sweep_total = 1.4
		_sweep_left = _sweep_total
		_sweep_base = (player.global_position - global_position).angle()


func _hunter(delta: float, to_player: Vector2, dir: Vector2) -> Vector2:
	var p2 := phase2()
	# 순간이동 베기: 경고 원 → 그 자리로 이동
	if _blink_t > 0.0:
		_blink_t -= delta
		if _blink_t <= 0.0:
			global_position = _blink_to
		return Vector2.ZERO
	if _a <= 0.0:
		_a = 3.5 if not p2 else 2.4
		_blink_to = player.global_position + Vector2.from_angle(randf() * TAU) * 20.0
		_blink_t = 0.8
		AoeWarning.spawn(get_parent(), _blink_to, 40.0, 0.8, damage, player, Color(0.7, 0.75, 1.0))
	# 쿠나이 부채꼴
	if _b <= 0.0:
		_b = 4.0 if not p2 else 3.0
		var base := to_player.angle()
		var n := 7 if not p2 else 11
		for k in n:
			EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(base + (k - n / 2) * 0.14) * 150.0, damage * 0.5, player, Color(0.85, 0.87, 0.95))
	# 달빛 포위: 킬비 둘레에 탄이 떠 있다가 한가운데로 모인다. 빈틈은 한 곳뿐
	if _d <= 0.0:
		_d = 7.5 if not p2 else 5.5
		var n := 28
		var gap := randi() % n
		for i in n:
			if i == gap or i == (gap + 1) % n or i == (gap + 2) % n:
				continue
			var a := TAU * i / n
			var pos := player.global_position + Vector2.from_angle(a) * 110.0
			var b := EnemyBullet.fire(get_parent(), pos, Vector2.from_angle(a + PI) * 40.0, damage * 0.5, player, Color(0.75, 0.8, 1.0), 3.5)
			b.delay = 0.9
			b.accel = 140.0
	# 2페이즈: 달빛 고리 + 여우 소환
	if p2 and _c <= 0.0:
		_c = 7.0
		for i in 24:
			EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(TAU * i / 24.0) * 80.0, damage * 0.5, player, Color(0.75, 0.8, 1.0), 4.0)
		_summon("fox", 4)
	return dir * (1.3 if p2 else 1.0)


# --- 1:1 결투 (시험): 박자에 맞춰 오는 할퀴기 연격을 패링한다 ----------------
# 쉬기 → 연격(킬비 앞에 붙어서 박자마다 할퀴기) → 쉬기 → ... 세 번째마다 여우불 고리(패링 안 됨, 대시로 피한다).
# 할퀴기마다 킬비 둘레에 붉은 고리가 줄어들고, 고리가 킬비에 닿는 순간이 맞는 박자다.
var duel := false
var _duel_rest := 1.6
var _duel_cycle := 0
var _strikes: Array[float] = [] # 다음 할퀴기들까지 남은 시간
var _late := [] # 막 닿은 할퀴기: [남은 유예, 각도]. 유예 안에 패링하면 막힌다
var _claws := [] # 그리기: [남은 시간, 각도, 막힘?]
var _tell := 0.0
var _parry_posture := false
var deathblows := 0 # 결투에서 낸 그로기 수. GameData.PARRY.executions가 되면 처형


func _gumiho_duel(delta: float, to_player: Vector2) -> void:
	var P: Dictionary = GameData.PARRY
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.01)
	_tell = maxf(_tell - delta, 0.0)
	_update_late(delta)
	if not _strikes.is_empty():
		# 연격 중: 킬비 바로 앞에 붙어 따라간다 (도망쳐도 못 떨친다. 막거나 대시로 피한다)
		global_position = global_position.move_toward(player.global_position - dir * P.stand, P.follow * delta)
		for i in _strikes.size():
			_strikes[i] -= delta
		while not _strikes.is_empty() and _strikes[0] <= 0.0:
			_strikes.pop_front()
			_strike()
		if _strikes.is_empty():
			_duel_rest = P.rest * (0.7 if phase2() else 1.0)
		return
	# 쉬는 동안: 거리를 두고 옆으로 맴돈다
	global_position += (dir.orthogonal() * 35.0 + dir * clampf(dist - P.keep, -70.0, 70.0)) * delta
	_duel_rest -= delta
	if _duel_rest > 0.0:
		return
	_duel_cycle += 1
	if _duel_cycle % 3 == 0:
		_ring(14 if not phase2() else 20, 70.0, Color(1.0, 0.55, 0.2), 4.0, 60.0)
		_duel_rest = 1.3
	else:
		var list: Array = GameData.GUMIHO_COMBOS_P2 if phase2() else GameData.GUMIHO_COMBOS
		var acc := 0.0
		for g in list[randi() % list.size()]:
			acc += g
			_strikes.append(acc)
		_tell = 0.35
		Sfx.play("tell")


func _strike() -> void:
	var to := player.global_position - global_position
	var ang := to.angle()
	if to.length() > GameData.PARRY.reach:
		_claws.append([0.15, ang, false]) # 헛침
	elif player.try_parry_hit():
		_parried(ang)
	else:
		_late.append([GameData.PARRY.late, ang])


## 닿은 뒤 짧은 유예: 그 안에 누르면 막고, 지나면 맞는다
func _update_late(delta: float) -> void:
	for i in range(_late.size() - 1, -1, -1):
		var l: Array = _late[i]
		if player.try_parry_hit():
			_late.remove_at(i)
			_parried(l[1])
			continue
		l[0] -= delta
		if l[0] <= 0.0:
			_late.remove_at(i)
			_claws.append([0.15, l[1], false])
			player.take_damage(damage * GameData.PARRY.strike_mult)


func _parried(ang: float) -> void:
	_claws.append([0.12, ang, true])
	_knock = -Vector2.from_angle(ang) * 140.0
	var main := get_tree().current_scene
	if main and main.has_method("on_parry"):
		main.on_parry(global_position.lerp(player.global_position, 0.55), _strikes.is_empty() and _late.size() <= 1)
	_parry_posture = true
	for i in GameData.PARRY.posture:
		add_mark()
	_parry_posture = false


func _draw_duel() -> void:
	# 월드 좌표로 그린다 (좌우 뒤집힘·흔들림 무시)
	draw_set_transform_matrix(get_global_transform().affine_inverse())
	var P: Dictionary = GameData.PARRY
	var pp := player.global_position
	var any := false
	for t in _strikes:
		if t > P.ring:
			break
		any = true
		var k: float = t / P.ring # 1 → 0
		draw_arc(pp, lerpf(13.0, 60.0, k), 0.0, TAU, 32, Color(1.0, lerpf(0.9, 0.2, k), 0.2, 1.0 - k * 0.5), 2.0)
	if any:
		draw_arc(pp, 13.0, 0.0, TAU, 24, Color(1, 1, 1, 0.5), 1.0) # 맞는 자리
	for c in _claws:
		var dir := Vector2.from_angle(c[1])
		var col := Color(1.0, 0.95, 0.7) if c[2] else Color(1.0, 0.25, 0.3)
		var a := clampf(c[0] / 0.15, 0.0, 1.0)
		for j in 3:
			var side := dir.orthogonal() * (j - 1) * 6.0
			var from := global_position + dir * 8.0 + side
			draw_line(from, from + dir * (P.reach * (0.5 if c[2] else 0.9)), Color(col, a), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- 탄막 도우미 ---------------------------------------------------------

## 보스 자리에서 사방으로 n발. accel이 있으면 느리게 출발해 빨라진다.
func _ring(n: int, spd: float, col: Color, sz: float = 3.5, accel: float = 0.0) -> void:
	var off := randf() * TAU
	for i in n:
		var b := EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(off + TAU * i / n) * spd, damage * 0.5, player, col, sz)
		b.accel = accel
		b.max_speed = spd * 2.5


func _start_spiral(time: float, arms: int, step: float, spd: float, col: Color) -> void:
	_spiral_left = time
	_spiral_t = 0.0
	_spiral_ang = randf() * TAU
	_spiral_arms = arms
	_spiral_step = step
	_spiral_speed = spd
	_spiral_color = col


func _update_spiral(delta: float) -> void:
	if _spiral_left <= 0.0:
		return
	_spiral_left -= delta
	_spiral_t -= delta
	if _spiral_t <= 0.0:
		_spiral_t = 0.09
		_spiral_ang += _spiral_step
		for k in _spiral_arms:
			EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(_spiral_ang + TAU * k / _spiral_arms) * _spiral_speed, damage * 0.5, player, _spiral_color, 3.5)


func _update_sweep(delta: float) -> void:
	if _sweep_left <= 0.0:
		return
	_sweep_left -= delta
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_t = 0.05
		var k := 1.0 - _sweep_left / _sweep_total # 0 → 1
		var a := _sweep_base + lerpf(-1.05, 1.05, k)
		EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(a) * 150.0, damage * 0.5, player, Color(0.75, 0.55, 1.0))
		if phase2():
			# 반대 방향에서도 동시에
			EnemyBullet.fire(get_parent(), global_position, Vector2.from_angle(_sweep_base + lerpf(1.05, -1.05, k)) * 150.0, damage * 0.5, player, Color(0.75, 0.55, 1.0))


func _summon(id: String, count: int) -> void:
	var main := get_tree().current_scene
	if main and main.has_method("spawn_enemy_at"):
		for i in count:
			main.spawn_enemy_at(id, global_position + Vector2.from_angle(TAU * i / count) * 30.0)


# --- 피해와 그로기 --------------------------------------------------------

func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> void:
	if drop_left > 0.0:
		return
	super.take_damage(amount * (2.0 if stagger_left > 0.0 else 1.0), knockback)


func add_mark() -> void:
	if dead or stagger_left > 0.0:
		return
	if duel and not _parry_posture:
		return # 결투 중 체간은 패링으로만 쌓인다
	marks += 1
	if marks >= mark_limit:
		marks = 0
		stagger_left = STAGGER_TIME
		_dash_tele = 0.0
		_dash_left = 0.0
		_spiral_left = 0.0
		_sweep_left = 0.0
		_strikes.clear()
		_late.clear()
		_duel_rest = 0.8
		staggered.emit(self)


func _draw() -> void:
	var c := Color.WHITE if _flash > 0.0 else color
	if drop_left > 0.0:
		_draw_drop_shadow() # 그림자를 그리고, 몸은 하늘 높이만큼 위로 올려 그린다
	# 돌진 예고선
	if _dash_tele > 0.0:
		var local_dir := Vector2(_dash_dir.x * scale.x, _dash_dir.y)
		draw_line(Vector2.ZERO, local_dir * _dash_len, Color(1.0, 0.2, 0.15, 0.5), radius * 1.4)
	match boss_id:
		"big_goblin":
			draw_circle(Vector2.ZERO, radius, c)
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -14), Vector2(-4, -28), Vector2(0, -16)]), Color(0.95, 0.9, 0.8))
			draw_rect(Rect2(2, -6, 4, 4), Color(1, 1, 0.5))
			draw_rect(Rect2(-6, -6, 4, 4), Color(1, 1, 0.5))
			draw_line(Vector2(-8, 6), Vector2(10, 6), Color(0.3, 0.05, 0.05), 2.0)
			draw_line(Vector2(14, -12), Vector2(26, 10), Color(0.45, 0.3, 0.15), 4.0)
		"gumiho":
			for i in 9:
				var a := PI + (i - 4) * 0.22 + sin(_t * 3.0 + i) * 0.08
				draw_line(Vector2(-6, 2), Vector2(-6, 2) + Vector2.from_angle(a) * 22.0, c, 4.0)
			draw_circle(Vector2.ZERO, radius, c)
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -10), Vector2(-4, -24), Vector2(0, -12)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(2, -12), Vector2(7, -24), Vector2(10, -9)]), c)
			draw_line(Vector2(2, -3), Vector2(7, -4), Color(0.9, 0.2, 0.1), 1.5)
		"great_crow":
			draw_colored_polygon(PackedVector2Array([Vector2(-4, -4), Vector2(-34, -18), Vector2(-26, 6)]), c)
			draw_colored_polygon(PackedVector2Array([Vector2(4, -4), Vector2(30, -22), Vector2(24, 4)]), c)
			draw_circle(Vector2.ZERO, radius, c)
			draw_colored_polygon(PackedVector2Array([Vector2(12, -4), Vector2(24, 0), Vector2(12, 3)]), Color(1.0, 0.75, 0.2))
			draw_circle(Vector2(7, -5), 2.5, Color(1.0, 0.2, 0.2))
			draw_circle(Vector2(0, -6), 2.5, Color(1.0, 0.2, 0.2))
		"moon_hunter":
			draw_circle(Vector2(0, -2), radius + 6, Color(0.75, 0.8, 1.0, 0.25))
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -6), Vector2(8, -6), Vector2(10, 14), Vector2(-10, 14)]), Color(0.12, 0.12, 0.18))
			draw_circle(Vector2(0, -10), 8.0, c)
			draw_arc(Vector2(0, -10), 8.0, PI * 0.9, PI * 2.1, 12, Color(0.12, 0.12, 0.18), 3.0)
			draw_rect(Rect2(1, -12, 5, 2), Color(0.5, 0.7, 1.0))
			draw_arc(Vector2(14, 0), 10.0, -1.2, 1.2, 10, Color(0.85, 0.87, 0.95), 2.0)
	# 연격 시작 예고: 눈이 번쩍
	if _tell > 0.0:
		draw_circle(Vector2(5, -4), 3.0 + 8.0 * _tell, Color(1.0, 0.3, 0.2, _tell * 2.0))
	if duel:
		_draw_duel()
	# 처형까지 남은 그로기: 머리 위 붉은 점 (찬 점 = 이미 낸 그로기)
	if duel:
		var n: int = GameData.PARRY.executions
		for i in n:
			var p := Vector2((i - (n - 1) / 2.0) * 9.0 * scale.x, -radius - 18.0)
			if i < deathblows:
				draw_circle(p, 3.5, Color(0.95, 0.1, 0.1))
			draw_arc(p, 3.5, 0.0, TAU, 12, Color(1.0, 0.3, 0.25), 1.0)
	# 그로기 표시
	if stagger_left > 0.0:
		for i in 3:
			var a := _t * 4.0 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * 12.0, -radius - 8 + sin(a) * 3.0), 2.0, Color(1.0, 0.9, 0.3))
	# 화면 밖이면 가장자리에 깜빡이는 빨간 화살표 (좌우 뒤집힘·흔들림을 되돌려 월드 방향 그대로 그린다)
	draw_set_transform_matrix(get_global_transform().affine_inverse() * Transform2D(0.0, global_position))
	var pulse := 0.6 + 0.4 * absf(sin(_t * 6.0))
	SpecialItem.draw_offscreen_arrow(self, player, Color(1.0, 0.15, 0.15, pulse), 1.6)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
