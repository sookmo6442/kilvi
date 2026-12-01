class_name Juice
extends Node
## 타격감 담당. main이 하나 만들어 두고, 어디서든 Juice.shake(0.3)처럼 부른다.
## - 멈칫(히트스톱)과 슬로모션: 게임 속도(Engine.time_scale)는 여기서만 바꾼다.
## - 화면 흔들림: 카메라 offset에 흔들림을 더한다(결투 카메라 당김은 base_offset으로 받는다).
## - 적이 맞을 때 불티, 쓰러질 때 터지는 조각. 적이 많아도 무겁지 않게 동시에 뜨는 수를 제한한다.
## 수치는 GameData.JUICE에 있다.

const HitSpark := preload("res://scripts/effects/hit_spark.gd")
const DeathBurst := preload("res://scripts/effects/death_burst.gd")
const MeleeSpark := preload("res://scripts/effects/melee_spark.gd")

## 설정: 화면 흔들림 켬/끔
static var shake_on := true
## 지금 화면에 떠 있는 불티·터짐 수 (효과가 스스로 줄인다)
static var sparks_alive := 0
static var bursts_alive := 0
static var splats_alive := 0
## 체술 타격 중이면 true (enemy_hit이 일반 불티를 건너뛴다)
static var in_melee := false

static var _inst: Juice = null

var cam: Camera2D
var player: Node2D
var hud: Node
var base_offset := Vector2.ZERO # main이 결투 중 카메라를 당길 때 쓴다

var _trauma := 0.0
var _kick := Vector2.ZERO
var _stop_until := 0.0
var _last_stop := -99.0
var _last_stop_len := 0.0
var _slow_until := 0.0
var _slow_scale := 1.0
var _seed := 0.0
var _last_melee := -99.0


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS # 멈칫 중에도 실제 시간으로 흔든다
	sparks_alive = 0
	bursts_alive = 0
	splats_alive = 0
	_seed = randf() * 100.0


func _exit_tree() -> void:
	if _inst == self:
		_inst = null
	Engine.time_scale = 1.0


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	var now := _now()
	# 게임 속도: 멈칫 > 슬로모션 > 보통
	var ts := 1.0
	if now < _slow_until:
		ts = _slow_scale
	if now < _stop_until:
		ts = GameData.JUICE.hitstop_scale
	if get_tree().paused:
		ts = 1.0
	Engine.time_scale = ts
	# 실제로 흐른 시간 (게임 속도와 상관없이)
	var real := delta / ts if ts > 0.0 and not get_tree().paused else delta
	real = minf(real, 0.1)
	_trauma = maxf(_trauma - real * GameData.JUICE.shake_decay, 0.0)
	_kick = _kick.lerp(Vector2.ZERO, minf(1.0, real * 18.0))
	if cam == null or not is_instance_valid(cam):
		return
	var shake := Vector2.ZERO
	if _trauma > 0.0 and shake_on:
		var p := _trauma * _trauma
		var t := now * 38.0 + _seed
		shake = Vector2(sin(t * 1.0) + sin(t * 2.3) * 0.5, cos(t * 1.3) + sin(t * 2.9) * 0.5) * 0.67
		shake *= GameData.JUICE.shake_max * p
	cam.offset = base_offset + shake + (_kick if shake_on else Vector2.ZERO)


## 화면 흔들림. amount는 0~1 (0.1 살짝, 0.3 쾅, 0.6 크게 맞음)
static func shake(amount: float) -> void:
	if _inst != null:
		_inst._trauma = minf(maxf(_inst._trauma, amount), 1.0)


## 카메라를 한쪽으로 툭 민다 (픽셀)
static func kick(v: Vector2) -> void:
	if _inst != null:
		_inst._kick += v


## 짧은 멈칫. gap 안에 다시 부르면 더 긴 멈칫일 때만 받는다(연달아 끊기지 않게).
## 멈칫 길이에 맞춰 화면도 살짝 흔든다.
static func hitstop(duration: float, gap: float = 0.25) -> void:
	if _inst == null:
		return
	var now := _now()
	if now - _inst._last_stop < gap and duration <= _inst._last_stop_len:
		return
	_inst._last_stop = now
	_inst._last_stop_len = duration
	_inst._stop_until = maxf(_inst._stop_until, now + duration)
	shake(minf(duration * GameData.JUICE.hitstop_shake, 0.8))


static func slowmo(scale: float, real_seconds: float) -> void:
	if _inst == null:
		return
	_inst._slow_scale = scale
	_inst._slow_until = _now() + real_seconds


## 판이 끝나거나 다시 할 때: 멈칫·슬로모션을 바로 푼다
static func clear() -> void:
	if _inst != null:
		_inst._stop_until = 0.0
		_inst._slow_until = 0.0
	Engine.time_scale = 1.0


static func _on_screen(pos: Vector2) -> bool:
	if _inst == null or _inst.player == null:
		return false
	var off := (pos - _inst.player.global_position).abs()
	return off.x < 500.0 and off.y < 290.0


## 적이 맞았을 때 (enemy.gd가 부른다)
static func enemy_hit(e: Enemy, amount: float, knock: Vector2, crit: bool) -> void:
	if _inst == null:
		return
	var j: Dictionary = GameData.JUICE
	var strong: bool = crit or knock.length() >= j.strong_knock or e.is_boss
	# 넉백 없는 지속 피해(불탐·연기·장판)는 번쩍이기만 한다
	if knock == Vector2.ZERO and not crit and not e.is_boss:
		return
	if not _on_screen(e.global_position):
		return
	Sfx.play("crit" if crit else "hit")
	if crit:
		shake(j.crit_shake)
	elif e.is_boss:
		shake(j.boss_hit_shake)
	if sparks_alive >= j.max_sparks or in_melee:
		return
	var dir := knock.normalized()
	if dir == Vector2.ZERO:
		dir = (e.global_position - _inst.player.global_position).normalized()
	var fx: Node2D = HitSpark.new()
	fx.position = e.global_position
	fx.dir = dir
	fx.big = strong
	fx.crit = crit
	fx.size = clampf(e.radius * e.size_mult / 7.0, 0.8, 2.5)
	fx.ink = e.color
	e.get_parent().add_child(fx)


## 체술 타격 (할로우 나이트 느낌). player.body_hit이 부른다.
## 한 번 휘둘러 여러 적을 맞히면 멈칫·반동·흔들림은 한 번(melee_gap 안), 흑백 스파크는 적마다.
static func melee_hit(p: Player, e: Enemy, dir: Vector2) -> void:
	if _inst == null:
		return
	var j: Dictionary = GameData.JUICE
	var killed := e.dead
	var now := _now()
	var near: bool = e.global_position.distance_to(p.global_position) < j.recoil_range
	if now - _inst._last_melee >= j.melee_gap:
		_inst._last_melee = now
		hitstop(j.melee_stop + (j.melee_kill_bonus if killed else 0.0), 0.0)
		shake(j.melee_kill_shake if killed else j.melee_shake)
		kick(dir * j.melee_kick) # 때린 쪽으로 화면을 툭
		if near:
			p.apply_recoil(-dir * j.recoil_speed)
	if not _on_screen(e.global_position) or sparks_alive >= j.max_sparks:
		return
	var fx: Node2D = MeleeSpark.new()
	fx.position = e.global_position - dir * e.radius * e.size_mult * 0.5 # 맞은 면
	fx.dir = dir
	fx.kill = killed
	fx.size = clampf(e.radius * e.size_mult / 8.0, 0.85, 1.6)
	e.get_parent().add_child.call_deferred(fx)


## 적이 쓰러졌을 때 (main이 부른다)
static func enemy_killed(e: Enemy) -> void:
	if _inst == null or e.escaped:
		return
	var j: Dictionary = GameData.JUICE
	var big := e.is_target or e.size_mult > 1.2 or e.behavior == "tank"
	if big and not e.is_boss:
		hitstop(j.big_kill_stop, 0.4)
		shake(j.big_kill_shake)
	if not _on_screen(e.global_position) or bursts_alive >= j.max_bursts:
		return
	var fx: Node2D = DeathBurst.new()
	fx.position = e.global_position
	fx.color = e.color
	fx.dir = e.last_hit_dir
	fx.size = clampf(e.radius * e.size_mult / 7.0, 0.8, 3.0)
	e.get_parent().add_child.call_deferred(fx)


## 킬비가 맞았을 때: 크게 멈칫 + 흔들림 + 붉은 번쩍
static func player_hurt(from_dir: Vector2) -> void:
	if _inst == null:
		return
	var j: Dictionary = GameData.JUICE
	hitstop(j.hurt_stop, 0.0)
	shake(j.hurt_shake)
	kick(from_dir * 6.0)
	if _inst.player != null:
		var fx: Node2D = preload("res://scripts/effects/hurt_burst.gd").new()
		fx.position = _inst.player.global_position
		_inst.player.get_parent().add_child.call_deferred(fx)
	if _inst.hud != null and _inst.hud.has_method("flash_screen"):
		_inst.hud.flash_screen(Color(0.9, 0.05, 0.05, 0.32))
