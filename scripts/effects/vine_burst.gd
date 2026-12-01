extends Node2D
## 목둔 덩굴: WARN초 동안 바닥에 싹이 트는 예고 → 덩굴이 솟아 반경 안 적을 묶고 피해.
## 가운데 적이 젖어 있으면(성장) 반경 1.6배, 묶는 시간 1.5배. 솟은 뒤에는 덩굴 자국(patch)이 남는다.

const WARN := 0.25
const GROW_RADIUS := 1.6
const GROW_ROOT := 1.5

var radius := 18.0
var damage := 8.0
var root_time := 1.5
var patch_time := 3.0
var _t := 0.0
var _sprung := false
var _grown := false
var _patch_left := 0.0
var burning := 0.0 # 들불로 불붙은 남은 시간
var _burn_tick := 0.0
var burn_dps := 6.0
var giant := false # 목둔 8레벨: 가운데에 거대한 나무가 솟는다
var hit_set = null # 같이 솟은 덩굴끼리 나눠 쓰는 {적 id: true}. 이미 맞은 적은 피해 없이 묶기만


func _ready() -> void:
	z_index = -1
	add_to_group("vine_patches")
	# 성장: 가운데에 젖은 적이 있으면 크게 자란다
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy and not enemy.dead and enemy.wet_left > 0.0 and enemy.global_position.distance_to(global_position) < radius:
			_grown = true
			break
	if _grown:
		radius *= GROW_RADIUS
		root_time *= GROW_ROOT


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if not _sprung:
		if _t >= WARN:
			_spring()
		return
	_patch_left -= delta
	if burning > 0.0:
		burning -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			for e in get_tree().get_nodes_in_group("enemies"):
				var enemy := e as Enemy
				if enemy and not enemy.dead and enemy.global_position.distance_to(global_position) < radius + enemy.radius:
					enemy.apply_burn(2.0, burn_dps)
	if _patch_left <= 0.0 and burning <= 0.0:
		queue_free()


func _spring() -> void:
	_sprung = true
	_patch_left = patch_time
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		if enemy.global_position.distance_to(global_position) < radius + enemy.radius * enemy.size_mult:
			var id := enemy.get_instance_id()
			if hit_set == null or not hit_set.has(id):
				if hit_set != null:
					hit_set[id] = true
				enemy.take_damage(damage)
			if not enemy.dead:
				enemy.apply_root(root_time)


## 들불: 불이 닿으면 자국 전체가 타오른다.
func ignite(dps: float) -> void:
	if burning > 0.0 or not _sprung:
		return
	burning = maxf(_patch_left, 1.5)
	burn_dps = dps
	_burn_tick = 0.0


func is_patch() -> bool:
	return _sprung and _patch_left > 0.0


func _draw() -> void:
	var green := Color(0.35, 0.75, 0.3)
	if not _sprung:
		# 예고: 바닥에 싹이 튼다
		var k := _t / WARN
		draw_circle(Vector2.ZERO, radius * k, Color(green, 0.18))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 24, Color(green, 0.5), 1.0)
		return
	var fade := clampf(_patch_left / 0.5, 0.0, 1.0) if burning <= 0.0 else 1.0
	var spring := clampf((_t - WARN) / 0.12, 0.0, 1.0) # 솟아오르는 정도
	# 바닥 자국
	draw_circle(Vector2.ZERO, radius, Color(0.2, 0.4, 0.15, 0.35 * fade))
	# 솟은 덩굴 가지들
	var n := 6 if not _grown else 9
	for i in n:
		var a := TAU * i / n + 0.3
		var base := Vector2.from_angle(a) * radius * 0.5
		var tip := base + Vector2(sin(a * 3.0) * 4.0, -14.0 * spring * (1.2 if _grown else 1.0))
		draw_line(base, tip, Color(0.25, 0.6, 0.2, fade), 2.5)
		draw_circle(tip, 2.0, Color(0.45, 0.85, 0.35, fade))
	if giant:
		# 거대한 나무: 굵은 줄기와 둥근 잎
		var h := 46.0 * spring
		draw_rect(Rect2(-6, -h, 12, h), Color(0.4, 0.26, 0.14, fade))
		draw_rect(Rect2(-6, -h, 4, h), Color(0.3, 0.19, 0.1, fade))
		draw_circle(Vector2(0, -h - 10), 22.0 * spring, Color(0.22, 0.55, 0.2, fade))
		draw_circle(Vector2(-14, -h), 14.0 * spring, Color(0.28, 0.62, 0.24, fade))
		draw_circle(Vector2(14, -h - 2), 15.0 * spring, Color(0.25, 0.58, 0.22, fade))
	if burning > 0.0:
		# 들불: 덩굴을 타고 불길
		for i in n:
			var a := TAU * i / n + _t * 2.0
			var p := Vector2.from_angle(a) * radius * 0.6 + Vector2(0, -6 - sin(_t * 12.0 + i) * 3.0)
			draw_circle(p, 3.5, Color(1.0, 0.45, 0.1, 0.8))
			draw_circle(p + Vector2(0, -2), 1.8, Color(1.0, 0.9, 0.4))
