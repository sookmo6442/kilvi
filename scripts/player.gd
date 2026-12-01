class_name Player
extends Node2D
## 킬비. 이동과 대시만 직접 조작하고, 공격은 무기 노드가 자동으로 한다.

signal died
signal leveled_up
signal hp_changed(hp: float, max_hp: float)
signal xp_changed(xp: int, xp_needed: int, level: int)
signal weapon_evolved(weapon_id: String)

const KilviVisual := preload("res://scripts/kilvi_visual.gd")
const OverheadBars := preload("res://scripts/ui/overhead_bars.gd")
const WEAPON_SCRIPTS := {
	"kunai": preload("res://scripts/weapons/kunai.gd"),
	"shuriken": preload("res://scripts/weapons/shuriken.gd"),
	"smoke": preload("res://scripts/weapons/smoke.gd"),
	"bomb": preload("res://scripts/weapons/bomb_shuriken.gd"),
	"pierce": preload("res://scripts/weapons/pierce_kunai.gd"),
	"gale": preload("res://scripts/weapons/body_tech.gd"),
	"burst": preload("res://scripts/weapons/body_tech.gd"),
	"clone": preload("res://scripts/weapons/body_tech.gd"),
	"counter": preload("res://scripts/weapons/body_tech.gd"),
	"flurry": preload("res://scripts/weapons/flurry.gd"),
	"fire": preload("res://scripts/weapons/fire_jutsu.gd"),
	"water": preload("res://scripts/weapons/water_jutsu.gd"),
	"thunder": preload("res://scripts/weapons/thunder_jutsu.gd"),
	"wood": preload("res://scripts/weapons/wood_jutsu.gd"),
	"wind": preload("res://scripts/weapons/wind_jutsu.gd"),
}

const DASH_DISTANCE := 64.0
const DASH_TIME := 0.12
const DASH_COOLDOWN := 2.0
const INVULN_TIME := 0.5
const HIT_RADIUS := 8.0
const STEALTH_TIME := 2.0
const AMBUSH_MULT := 3.0

var world: Node2D

var max_hp := 80.0
var hp := 80.0
var base_speed := 120.0
var base_pickup := 40.0

# 패시브로 오르는 배율
var might := 1.0
var area := 1.0
var duration := 1.0
var extra_projectiles := 0
var speed_mult := 1.0
var pickup_mult := 1.0
var cooldown_mult := 1.0 # 달빛 염주
var damage_taken_mult := 1.0 # 두꺼운 가죽
var xp_bonus := 1.0 # 네잎클로버


## 공격 범위가 눈에 보이도록 크기는 범위 증가분의 2배로 키운다.
## (검은 털 5레벨 = 범위 1.5배 → 쿠나이·표창 크기 2배)
func area_visual() -> float:
	return 1.0 + (area - 1.0) * 2.0

var level := 1
var xp := 0
var _xp_frac := 0.0 # 경험치 배율로 생긴 소수점 나머지
var xp_needed := GameData.xp_for_level(1)
var pending_levelups := 0

var weapons := {} # id -> Weapon
var passives := {} # id -> level

var facing := Vector2.RIGHT
var move_dir := Vector2.ZERO
var dash_cooldown_left := 0.0
var is_dead := false

## 그림자 은신: 대시하면 잠깐 사라지고, 적은 마지막으로 본 위치를 쫓는다.
var stealth_left := 0.0
var last_seen_position := Vector2.ZERO
## 은신이 끝난 뒤 첫 쿠나이 공격이 치명타가 된다.
var ambush_ready := false

## 특수 스킬: 판마다 1개. GameData.SKILLS의 id.
var skill_id := ""
var skill_level := 1 # 특수 스킬 단계 (보스 비전서로 오른다)
var skill_cooldown_left := 0.0
## 통나무 둔갑으로 남긴 통나무. 살아 있는 동안 적이 이쪽으로 몰려간다.
var decoy: Node2D = null

var _invuln := 0.0
var _dash_time := 0.0
var _dash_dir := Vector2.ZERO
var _dash_speed := 0.0
var _visual: Node2D


func _ready() -> void:
	_visual = KilviVisual.new()
	_visual.base_scale = 1.4
	_visual.scale = Vector2.ONE * 1.4
	add_child(_visual)
	add_child(OverheadBars.new())


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_invuln = maxf(_invuln - delta, 0.0)
	counter_cd_left = maxf(counter_cd_left - delta, 0.0)
	if momentum > 0:
		_momentum_left -= delta
		if _momentum_left <= 0.0:
			momentum = 0
	_recharge_dash(delta)
	skill_cooldown_left = maxf(skill_cooldown_left - delta, 0.0)
	if stealth_left > 0.0:
		stealth_left = maxf(stealth_left - delta, 0.0)
	else:
		last_seen_position = global_position
	_update_parry(delta)
	if Input.is_action_just_pressed("skill") and not (duel_mode and Player.parry_on_skill):
		use_skill()

	move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_dir != Vector2.ZERO:
		facing = move_dir.normalized()

	_dash_buffer = maxf(_dash_buffer - delta, 0.0)
	if _dash_time > 0.0:
		_dash_time -= delta
		position += _dash_dir * _dash_speed * delta
		if _body_dash:
			_update_body_dash(delta)
		if Input.is_action_just_pressed("dash"):
			_dash_buffer = DASH_BUFFER # 대시 중에 누른 건 끝나자마자 다음 대시로
	else:
		position += move_dir * base_speed * speed_mult * delta + _recoil * delta
		_handle_dash_input(delta)
	_recoil = _recoil.move_toward(Vector2.ZERO, GameData.JUICE.recoil_friction * delta)

	_visual.moving = move_dir != Vector2.ZERO
	_visual.dashing = _dash_time > 0.0 and not _body_dash_visible()
	_visual.invulnerable = _invuln > 0.0 and _dash_time <= 0.0 and stealth_left <= 0.0
	_visual.stealthed = stealth_left > 0.0
	_visual.ambush = ambush_ready
	if absf(facing.x) > 0.01:
		_visual.scale = Vector2(signf(facing.x), 1.0) * _visual.base_scale


func _body_dash_visible() -> bool:
	# 체술을 하나라도 들면 대시 중에도 몸이 보이고 잔상이 남는다
	return weapon_level("gale") > 0 or weapon_level("burst") > 0 or weapon_level("clone") > 0


func _start_dash() -> void:
	Sfx.play("dash")
	dash_charges -= 1
	if dash_cooldown_left <= 0.0:
		dash_cooldown_left = dash_cooldown()
		_refund_budget = dash_cooldown() * GameData.BODY_REFUND_MAX
	_dash_dir = facing
	# 질풍 레벨이 오를수록 더 멀리 간다(시간은 조금만 늘려 더 빨라 보이게)
	var mult := _body_tech("gale", "dash_mult") if weapon_level("gale") > 0 else 1.0
	_dash_time = DASH_TIME * sqrt(mult)
	_dash_speed = DASH_DISTANCE * mult / _dash_time
	_invuln = maxf(_invuln, _dash_time + 0.1)
	_body_dash = _body_dash_visible()
	_gale_hit.clear()
	_dash_start = position
	_afterimage_t = 0.0
	_spawn_puff(position)
	if weapon_level("clone") > 0:
		_clone_rush()


# --- 체술: 대시 버튼을 강화한다 ------------------------------------------
# 질풍(gale): 대시가 지나간 길의 적을 베고, 끝에서 초승달 검기를 휘두른다.
#   레벨마다 대시가 길어지고, 3·6레벨에 대시 충전 +1.
# 잔영 폭발(burst): 대시가 끝나면 도착점이 터진다. 4·7레벨에는 지나온 잔영도 차례로 터진다.
# 분신 돌격(clone): 대시할 때 분신이 양옆에서 같이 돌진해 도착점에서 함께 벤다.
# 난무(flurry): weapons/flurry.gd. 가까운 적을 자동으로 연속 베기.
const Afterimage := preload("res://scripts/effects/afterimage.gd")
const GaleTrail := preload("res://scripts/effects/gale_trail.gd")
const SlashArc := preload("res://scripts/effects/slash_arc.gd")
const BurstChain := preload("res://scripts/effects/burst_chain.gd")
const CloneRush := preload("res://scripts/effects/clone_rush.gd")

var dash_charges := 1
var _body_dash := false
var _gale_hit := {}
var _dash_start := Vector2.ZERO
var _afterimage_t := 0.0


func dash_cooldown() -> float:
	return DASH_COOLDOWN * cooldown_mult


func has_body_tech() -> bool:
	for id in GameData.BODY_TECHS:
		if weapon_level(id) > 0:
			return true
	return false


var _refund_budget := 0.0 # 한 번 충전되는 동안 숙련으로 줄일 수 있는 남은 시간

## 체술 숙련: 가까이서 적이 죽으면 대시가 조금 바로 찬다 (main이 적이 죽을 때 부른다)
func on_enemy_killed_at(pos: Vector2) -> void:
	if dash_cooldown_left <= 0.0 or not has_body_tech():
		return
	if pos.distance_to(global_position) <= GameData.BODY_NEAR_KILL and _refund_budget > 0.0:
		var r := minf(GameData.BODY_KILL_DASH_REFUND, _refund_budget)
		_refund_budget -= r
		dash_cooldown_left = maxf(dash_cooldown_left - r, 0.01)


# --- 기세: 체술로 맞힐 때마다 쌓이고, 체술 피해가 오른다 ----------------
var momentum := 0
var _momentum_left := 0.0


func momentum_mult() -> float:
	return 1.0 + GameData.MOMENTUM_DMG * momentum


## 체술 타격 한 번: 기세 배율을 곱해 때리고 기세를 쌓는다
func body_hit(enemy: Enemy, dmg: float, knock: Vector2 = Vector2.ZERO) -> void:
	Juice.in_melee = true # 일반 타격 이펙트 대신 체술 전용 흑백 스파크를 쓴다
	enemy.take_damage(dmg * momentum_mult(), knock)
	Juice.in_melee = false
	var dir := knock.normalized()
	if dir == Vector2.ZERO:
		dir = (enemy.global_position - global_position).normalized()
	Juice.melee_hit(self, enemy, dir)
	momentum = mini(momentum + 1, GameData.MOMENTUM_MAX)
	_momentum_left = GameData.MOMENTUM_TIME


## 체술 반동: 때린 반대쪽으로 살짝 밀려난다 (대시 중에는 없음)
var _recoil := Vector2.ZERO


func apply_recoil(v: Vector2) -> void:
	if _dash_time > 0.0:
		return
	_recoil = v


func is_dashing() -> bool:
	return _dash_time > 0.0


## 타격감: 짧은 멈칫
func hitstop(t: float = 0.03) -> void:
	var m := get_tree().current_scene
	if m and m.has_method("_hitstop"):
		m._hitstop(t)


## 두 기술을 모두 들었으면 조합이 켜진다
func has_combo(a: String, b: String) -> bool:
	return weapon_level(a) > 0 and weapon_level(b) > 0


## 인술 숙련: 인술 레벨 합에 따른 범위 배율
func ninja_area() -> float:
	var lv := 0
	for id in GameData.NINJA_TECHS:
		lv += weapon_level(id)
	return 1.0 + minf(GameData.NINJA_AREA_MAX, (lv / GameData.NINJA_PER_LV) * GameData.NINJA_AREA_STEP)


## 비술 숙련: 비술 레벨 합에 따른 관통 보너스
func secret_pierce() -> int:
	var lv := 0
	for id in GameData.SECRET_TECHS:
		lv += weapon_level(id)
	return mini(GameData.PIERCE_MAX_BONUS, lv / GameData.PIERCE_PER_SECRET_LV)


func max_dash_charges() -> int:
	var lv := weapon_level("gale")
	return 1 + (1 if lv >= 3 else 0) + (1 if lv >= 6 else 0)


func _recharge_dash(delta: float) -> void:
	var cap := max_dash_charges()
	if dash_charges >= cap:
		dash_charges = cap
		dash_cooldown_left = 0.0
		return
	dash_cooldown_left -= delta
	if dash_cooldown_left <= 0.0:
		dash_charges += 1
		dash_cooldown_left = dash_cooldown() if dash_charges < cap else 0.0
		_refund_budget = dash_cooldown() * GameData.BODY_REFUND_MAX


func _body_tech(id: String, key: String) -> float:
	var d: Dictionary = GameData.TECH[id]
	return d[key] + d.get(key + "_lv", 0.0) * (weapon_level(id) - 1)


## 체술 기술 레벨에 따른 크기 배율: 레벨마다 +10%
func _body_size(id: String) -> float:
	return 1.0 + GameData.SIZE_PER_LEVEL * (weapon_level(id) - 1)


## 대시 입력 버퍼: 쿨타임이 끝나기 직전이나 대시 중에 누른 것도 DASH_BUFFER초 동안 기억했다가 바로 쓴다.
## (딱 맞춰 누르지 않으면 대시가 안 나가는 것처럼 느껴지던 문제)
const DASH_BUFFER := 0.25
var _dash_buffer := 0.0


func _handle_dash_input(_delta: float) -> void:
	var pressed := Input.is_action_just_pressed("dash")
	if pressed:
		_dash_buffer = DASH_BUFFER
	if _dash_buffer > 0.0 and dash_charges > 0:
		_dash_buffer = 0.0
		_start_dash()


func _update_body_dash(delta: float) -> void:
	_afterimage_t -= delta
	if _afterimage_t <= 0.0:
		_afterimage_t = 0.025
		_spawn_afterimage()
	if weapon_level("gale") > 0:
		var r := 12.0 * area_visual() * _body_size("gale")
		var dmg := _body_tech("gale", "damage") * might
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as Enemy
			if enemy == null or enemy.dead or _gale_hit.has(enemy.get_instance_id()):
				continue
			if position.distance_to(enemy.global_position) <= r + enemy.radius * enemy.size_mult:
				_gale_hit[enemy.get_instance_id()] = true
				body_hit(enemy, dmg, _dash_dir.orthogonal() * (90.0 if randf() < 0.5 else -90.0))
	if _dash_time <= 0.0:
		_body_dash = false
		if weapon_level("gale") > 0 and world:
			var trail := GaleTrail.new()
			trail.from = _dash_start
			trail.to = position
			world.add_child(trail)
			_gale_crescent()
		if weapon_level("burst") > 0 and world:
			_burst()
		# 난무 돌입: 대시가 끝나면 난무가 바로 시작
		if weapon_level("gale") > 0 and weapon_level("flurry") > 0:
			weapons["flurry"].start_combo()


func _spawn_afterimage() -> void:
	if world == null:
		return
	var a := Afterimage.new()
	a.position = position + _visual.position
	a.visual_scale = _visual.scale
	a.visual_rotation = _visual.rotation
	world.add_child(a)


## 질풍: 대시 끝에서 초승달 검기를 휘두른다. 레벨마다 검기 +1: 첫 검기는 앞쪽, 나머지는 둘레에 고르게.
## 검기 안의 적은 질풍 피해를 한 번 더 받는다(검기가 겹친 자리는 검기마다).
func _gale_crescent() -> void:
	var r := _body_tech("gale", "crescent") * area_visual() * _body_size("gale")
	var n := maxi(weapon_level("gale"), 1)
	var sweep := 2.8 if n <= 2 else TAU / n + 0.3
	var dmg := _body_tech("gale", "damage") * might
	var dir_sign := 1.0 if randf() < 0.5 else -1.0
	for i in n:
		var center := _dash_dir.angle() + TAU * i / n
		var fx: Node2D = SlashArc.new()
		fx.position = position
		fx.radius = r
		fx.sweep = sweep * dir_sign
		fx.start_angle = center - fx.sweep / 2.0
		fx.duration = 0.1
		fx.color = Color(1.0, 0.75, 0.35)
		world.add_child(fx)
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as Enemy
			if enemy == null or enemy.dead:
				continue
			var to := enemy.global_position - position
			if to.length() > r + enemy.radius * enemy.size_mult:
				continue
			# 킬비 바로 옆은 방향과 상관없이 맞는다
			if to.length() > 10.0 and absf(angle_difference(center, to.angle())) > sweep / 2.0:
				continue
			body_hit(enemy, dmg, to.normalized() * 120.0)


## 잔영 폭발: 지나온 길과 도착점이 차례로 터진다. 레벨마다 잔영 폭발 +1(1레벨은 도착점만).
func _burst() -> void:
	var lv := weapon_level("burst")
	var trail_points := lv - 1
	var r := _body_tech("burst", "radius") * area * _body_size("burst")
	var chain: Node2D = BurstChain.new()
	chain.damage = _body_tech("burst", "damage") * might * momentum_mult()
	var t := 0.05
	for i in trail_points:
		var k := float(i + 1) / float(trail_points + 1)
		chain.points.append(_dash_start.lerp(position, k))
		chain.delays.append(t)
		chain.radii.append(r * 0.6)
		t += 0.06
	chain.points.append(position)
	chain.delays.append(t + 0.04)
	chain.radii.append(r)
	world.add_child(chain)


## 분신 돌격: 대시할 때 분신이 양옆에서 같이 돌진해 도착점에서 함께 벤다. 4·7레벨에 분신 +1.
func _clone_rush() -> void:
	if world == null:
		return
	var lv := weapon_level("clone")
	var n := 1 + (1 if lv >= 4 else 0) + (1 if lv >= 7 else 0)
	var side_d := _body_tech("clone", "side")
	var dist := _dash_speed * _dash_time
	for i in n:
		# 1마리: 한쪽 옆, 2마리: 양옆, 3마리: 양옆 + 조금 뒤
		var sgn := 1.0 if i % 2 == 0 else -1.0
		if randf() < 0.5 and n == 1:
			sgn = -1.0
		var off := _dash_dir.orthogonal() * side_d * sgn * (1.0 if i < 2 else 0.0) - _dash_dir * (14.0 if i >= 2 else 0.0)
		var c: Node2D = CloneRush.new()
		c.player = self
		c.from = position + off
		c.to = position + off + _dash_dir * dist
		c.time = _dash_time + 0.03 * i
		c.radius = _body_tech("clone", "radius") * area * _body_size("clone")
		c.damage = _body_tech("clone", "damage") * might
		c.gale = weapon_level("gale") > 0 # 함께 베기
		c.burst = weapon_level("burst") > 0 # 세 곳 폭발
		c.facing_x = signf(_visual.scale.x)
		world.add_child(c)


# --- 체술: 받아치기 ----------------------------------------------------
# 맞는 순간 피해를 막고 주위를 한 바퀴 벤다. 쿨타임마다 한 번. 다른 체술과 조합:
#   받아치면 대시가 바로 찬다. 잔영 폭발: 받아친 자리가 터진다 / 난무: 받아친 뒤 난무가 한 번에.
var counter_cd_left := 0.0


func counter_ready() -> bool:
	return weapon_level("counter") > 0 and counter_cd_left <= 0.0


func _try_counter() -> bool:
	if not counter_ready() or world == null:
		return false
	var lv := weapon_level("counter")
	counter_cd_left = maxf(2.5, _body_tech("counter", "cooldown")) * cooldown_mult
	_invuln = maxf(_invuln, 0.5 if lv < 4 else 0.8)
	var r := _body_tech("counter", "radius") * area * _body_size("counter")
	var dmg := _body_tech("counter", "damage") * might
	# 한 바퀴 베기: 흰 칼자국 두 겹
	for k in 2:
		var fx: Node2D = SlashArc.new()
		fx.position = position
		fx.radius = r * (1.0 if k == 0 else 0.7)
		fx.start_angle = facing.angle() + PI * k
		fx.sweep = TAU * (1.0 if k == 0 else -1.0)
		fx.duration = 0.12
		fx.color = Color(1.0, 0.95, 0.8) if k == 0 else Color(1.0, 0.7, 0.3)
		world.add_child(fx)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - position
		if to.length() <= r + enemy.radius * enemy.size_mult:
			body_hit(enemy, dmg, to.normalized() * 220.0)
			if not enemy.dead:
				enemy.add_mark()
	# 5레벨부터 주변 적 탄을 지운다
	if lv >= 5:
		for b in get_tree().get_nodes_in_group("enemy_bullets"):
			if b.global_position.distance_to(position) < r * 1.6:
				b.queue_free()
	# 받아치면 대시가 바로 찬다 (예전 반격 질주 조합이 기본이 됨)
	dash_charges = mini(dash_charges + 1, max_dash_charges())
	# 조합
	if weapon_level("burst") > 0:
		var chain: Node2D = BurstChain.new()
		chain.damage = _body_tech("burst", "damage") * might
		chain.points.append(position)
		chain.delays.append(0.08)
		chain.radii.append(_body_tech("burst", "radius") * area * _body_size("burst"))
		world.add_child(chain)
	# 반격 난무: 받아친 뒤 난무가 한 번에 몰아친다
	if weapon_level("flurry") > 0:
		weapons["flurry"].start_combo(true)
	hitstop(0.06)
	return true


# --- 패링 (보스 1:1 결투에서만) -------------------------------------------
## 설정: true면 결투 중 특수 스킬 키(Q)가 패링이 된다. false면 따로 패링 키(F / 마우스 오른쪽).
static var parry_on_skill := false
var duel_mode := false
var duel_target: Node2D = null # 패링 자세를 이쪽으로 향한다
var parry_age := 99.0 # 패링 버튼을 누른 지 몇 초 지났나
var _parry_lock := 0.0


func parry_action() -> String:
	return "skill" if Player.parry_on_skill else "parry"


func _update_parry(delta: float) -> void:
	parry_age += delta
	_parry_lock = maxf(_parry_lock - delta, 0.0)
	if not duel_mode or not Input.is_action_just_pressed(parry_action()) or _parry_lock > 0.0:
		return
	var P: Dictionary = GameData.PARRY
	parry_age = 0.0
	_parry_lock = P.window + P.lockout
	# 누른 게 보이도록: 보스 쪽으로 짧은 칼 막기 자세
	if world:
		var dir := facing
		if duel_target and is_instance_valid(duel_target):
			dir = (duel_target.global_position - global_position).normalized()
		var fx: Node2D = SlashArc.new()
		fx.position = position
		fx.radius = 18.0
		fx.start_angle = dir.angle() - 0.9
		fx.sweep = 1.8
		fx.duration = 0.06
		fx.color = Color(0.75, 0.9, 1.0)
		world.add_child(fx)


## 보스 공격이 닿는 순간 부른다. 패링 자세였으면 막고 true (그 입력은 써 버린다).
func try_parry_hit() -> bool:
	if is_dead or parry_age > GameData.PARRY.window:
		return false
	parry_age = 99.0
	_parry_lock = 0.0 # 막았으면 다음 박자를 바로 누를 수 있다
	_invuln = maxf(_invuln, 0.05)
	return true


func _spawn_puff(at: Vector2) -> void:
	if world:
		var puff := preload("res://scripts/effects/smoke_puff.gd").new()
		puff.position = at
		world.add_child(puff)


func skill_cooldown() -> float:
	if skill_id == "":
		return 1.0
	return GameData.SKILLS[skill_id].cooldown * (1.0 - GameData.SKILL_CD_CUT_PER_LV * (skill_level - 1)) * cooldown_mult


## Q 키로 쓰는 스킬. 자동 스킬(통나무 둔갑)은 여기서 아무것도 하지 않는다.
func use_skill() -> void:
	if is_dead or skill_id == "" or skill_cooldown_left > 0.0:
		return
	_visual.play_special()
	if skill_id == "stealth":
		skill_cooldown_left = skill_cooldown()
		last_seen_position = global_position
		stealth_left = STEALTH_TIME
		ambush_ready = true
		_spawn_puff(position)
	elif skill_id == "flash":
		_flash_slash()
	elif skill_id == "clones":
		_rabbit_clones()


## 검은토끼 분신술: 분신 2 → 4 → 8 → 16마리가 사방으로 고르게 흩어져 달려가고,
## 적에게 닿거나 1초가 지나면 자폭한다. 폭발은 적을 밀쳐내고 1초 기절시킨다. Lv.4는 거의 동시에 터지며 화면이 번쩍인다.
func _rabbit_clones() -> void:
	skill_cooldown_left = skill_cooldown()
	var c: Dictionary = GameData.CLONES
	var n := 2 << (skill_level - 1) # 2, 4, 8, 16
	var dmg: float = c.damage * c.dmg_mult[skill_level] * might
	var base := facing.angle()
	for i in n:
		var cl: Node2D = preload("res://scripts/effects/rabbit_clone.gd").new()
		cl.position = position
		cl.heading = Vector2.from_angle(base + TAU * i / n + randf_range(-0.15, 0.15))
		cl.speed = c.speed * randf_range(0.9, 1.1)
		# Lv.4는 다 같이 터지도록 도화선을 맞춘다
		cl.fuse = c.fuse * duration * (1.0 if skill_level >= 4 else randf_range(0.85, 1.15))
		cl.damage = dmg
		cl.radius = c.radius * area
		cl.origin = position
		cl.stun = c.stun
		cl.push = c.push
		cl.big_finish = skill_level >= 4 and i == 0
		world.add_child(cl)
	_spawn_puff(position)
	if skill_level >= 3:
		var m := get_tree().current_scene
		if m and m.has_method("_hitstop"):
			m._hitstop(0.05)


## 섬광 베기: 바라보는 방향으로 빠르게 돌진하며 초승달 검기를 날린다.
## Lv.2 검기 두 갈래 / Lv.3 돌진한 길에 잔상 베기 / Lv.4 월광: 큰 금빛 초승달 셋과 화면 섬광
func _flash_slash() -> void:
	var f: Dictionary = GameData.FLASH
	skill_cooldown_left = skill_cooldown()
	_dash_dir = facing
	_dash_time = f.dash_time
	_dash_speed = f.dash_distance / f.dash_time
	_invuln = maxf(_invuln, f.dash_time + 0.15)
	var angles := [0.0]
	if skill_level == 2 or skill_level == 3:
		angles = [-0.2, 0.2]
	elif skill_level >= 4:
		angles = [-0.35, 0.0, 0.35]
	for off in angles:
		var wave := preload("res://scripts/effects/flash_wave.gd").new()
		wave.position = position
		wave.direction = facing.rotated(off)
		wave.damage = f.damage * might
		wave.size = area_visual() * (1.4 if skill_level >= 4 else 1.0)
		wave.life = f.wave_life * duration
		if skill_level >= 4:
			wave.tint = Color(1.0, 0.85, 0.35)
		world.add_child(wave)
	if skill_level >= 3:
		_flash_trail_slashes.call_deferred(position, position + facing * f.dash_distance)
	if skill_level >= 4:
		var m := get_tree().current_scene
		if m:
			m.post_fx.execution_flash(0.7)
			m.hud.flash_screen(Color(1.0, 0.9, 0.5, 0.35))


## 섬광 베기 Lv.3: 돌진한 길을 따라 잔상이 차례로 벤다.
func _flash_trail_slashes(from: Vector2, to: Vector2) -> void:
	var dmg: float = GameData.FLASH.damage * 0.8 * might
	for i in 4:
		await get_tree().create_timer(0.05).timeout
		if world == null:
			return
		var at := from.lerp(to, (i + 0.5) / 4.0)
		var fx: Node2D = SlashArc.new()
		fx.position = at
		fx.radius = 22.0 * area_visual()
		fx.start_angle = randf() * TAU
		fx.sweep = 2.4
		fx.duration = 0.08
		fx.color = Color(0.75, 0.9, 1.0)
		world.add_child(fx)
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as Enemy
			if enemy and not enemy.dead and enemy.global_position.distance_to(at) < fx.radius + enemy.radius * enemy.size_mult:
				enemy.take_damage(dmg, (enemy.global_position - at).normalized() * 90.0)


## 통나무 둔갑: 맞는 순간 통나무를 남기고 빈자리로 순간이동한다.
func _try_substitution() -> bool:
	if skill_id != "log" or skill_cooldown_left > 0.0:
		return false
	skill_cooldown_left = skill_cooldown()
	# Lv.2 통나무 2개 / Lv.3 폭발이 커지고 불이 붙는다 / Lv.4 하늘에서 거대 통나무
	var logs := 2 if skill_level >= 2 else 1
	for i in logs:
		var log_node: Node2D = preload("res://scripts/effects/log_decoy.gd").new()
		log_node.position = position + (Vector2.from_angle(randf() * TAU) * 36.0 if i > 0 else Vector2.ZERO)
		log_node.player = self
		log_node.level = skill_level
		world.add_child(log_node)
		if i == 0:
			decoy = log_node
	_spawn_puff(position)
	position = _find_escape_spot()
	_spawn_puff(position)
	_invuln = 0.6
	return true


func _find_escape_spot() -> Vector2:
	var enemies := get_tree().get_nodes_in_group("enemies")
	var best := position
	var best_score := INF
	for i in 12:
		var cand := position + Vector2.from_angle(randf() * TAU) * randf_range(80.0, 140.0)
		var score := 0.0
		for e in enemies:
			var d: float = cand.distance_to(e.global_position)
			if d < 60.0:
				score += 60.0 - d
		if score < best_score:
			best_score = score
			best = cand
	return best


func is_stealthed() -> bool:
	return stealth_left > 0.0


## 적이 쫓아갈 위치. 통나무가 있으면 통나무, 은신 중에는 마지막으로 본 자리.
func chase_position() -> Vector2:
	if decoy != null and is_instance_valid(decoy):
		return decoy.global_position
	return last_seen_position if stealth_left > 0.0 else global_position


## 기습 치명타를 한 번 꺼내 쓴다. 준비돼 있으면 배율, 아니면 1.
func consume_ambush() -> float:
	if ambush_ready and stealth_left <= 0.0:
		ambush_ready = false
		return AMBUSH_MULT
	return 1.0


func pickup_range() -> float:
	return base_pickup * pickup_mult


var cheat_god := false # 치트 F1: 무적

func take_damage(amount: float) -> void:
	if is_dead or _invuln > 0.0 or cheat_god:
		return
	if _try_counter():
		return
	if _try_substitution():
		return
	hp = maxf(hp - amount * damage_taken_mult, 0.0)
	Sfx.play("hurt")
	Juice.player_hurt(Vector2.from_angle(randf() * TAU))
	_invuln = INVULN_TIME
	hp_changed.emit(hp, max_hp)
	_visual.play_hurt()
	if hp <= 0.0:
		is_dead = true
		_visual.dead = true
		died.emit()


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


func grant_levelups(count: int) -> void:
	pending_levelups += count
	leveled_up.emit()


func add_xp(amount: int) -> void:
	if is_dead:
		return
	var gain := amount * GameData.XP_MULT * xp_bonus + _xp_frac
	xp += int(gain)
	_xp_frac = gain - int(gain)
	var gained := false
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		xp_needed = GameData.xp_for_level(level)
		pending_levelups += 1
		gained = true
	xp_changed.emit(xp, xp_needed, level)
	if gained:
		leveled_up.emit()


func weapon_level(id: String) -> int:
	return weapons[id].level if weapons.has(id) else 0


func passive_level(id: String) -> int:
	return passives.get(id, 0)


func add_or_level_weapon(id: String) -> void:
	if weapons.has(id):
		weapons[id].level_up()
		return
	var w: Weapon = WEAPON_SCRIPTS[id].new()
	w.player = self
	weapons[id] = w
	add_child(w)


## 진화할 수 있는 무기 id. 없으면 "".
func evolvable_weapon() -> String:
	for id in weapons:
		var w: Weapon = weapons[id]
		var evo: Dictionary = GameData.EVOLUTIONS.get(id, {})
		if evo.is_empty() or w.evolved:
			continue
		if w.level >= GameData.WEAPONS[id].max_level and passive_level(evo.passive) > 0:
			return id
	return ""


func evolve_weapon(id: String) -> void:
	weapons[id].evolve()
	weapon_evolved.emit(id)


func add_passive(id: String) -> void:
	passives[id] = passive_level(id) + 1
	var S: Dictionary = GameData.PASSIVE_STATS
	match id:
		"wraps": extra_projectiles += int(S.wraps)
		"fur": area += S.fur
		"collar": duration += S.collar
		"charm": might += S.charm
		"legs": speed_mult += S.legs
		"ears": pickup_mult += S.ears
		"pouch":
			max_hp += S.pouch
			hp += S.pouch
			hp_changed.emit(hp, max_hp)
		"hide": damage_taken_mult = maxf(0.3, damage_taken_mult - S.hide)
		"moon": cooldown_mult = maxf(0.5, cooldown_mult - S.moon)
		"clover":
			xp_bonus += S.clover_xp
			Enemy.crit_chance += S.clover_crit
