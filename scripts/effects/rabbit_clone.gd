extends Node2D
## 검은토끼 분신술의 분신 하나. 킬비 자리에서 정해진 방향(heading)으로 달려 나가고,
## 앞쪽에 적이 있으면 살짝 휘어 붙는다. 적에게 닿거나 fuse초가 지나면 검은 연기와 함께 자폭한다.
## 폭발은 적을 킬비 바깥쪽으로 멀리 밀쳐내고 stun초 동안 기절시킨다(포위됐을 때 숨 돌릴 공간을 만드는 생존기).
## (체술 "그림자 분신"은 제자리에서 끌어모았다가 보라색으로 터진다. 이쪽은 달려가서 검게 터진다.)

const KilviVisual := preload("res://scripts/kilvi_visual.gd")
const Explosion := preload("res://scripts/effects/explosion.gd")
const SmokePuff := preload("res://scripts/effects/smoke_puff.gd")

const SEEK_RANGE := 150.0
const SEEK_CONE := 1.1   # 앞쪽 이 각도(rad) 안의 적만 노린다
const TURN := 5.0        # 초당 회전(rad)

var heading := Vector2.RIGHT
var origin := Vector2.INF # 분신술을 쓴 자리(킬비). 여기서 멀어지는 쪽으로 밀친다
var speed := 200.0
var fuse := 1.0
var damage := 40.0
var radius := 40.0
var stun := 1.0 # 맞은 적이 멈추는 시간
var push := 420.0 # 바깥으로 밀쳐내는 세기
var big_finish := false # Lv.4: 터질 때 화면이 번쩍 (한 분신만 true)
var _t := 0.0
var _tint: Node2D
var _body: Node2D


func _ready() -> void:
	z_index = 1
	_tint = Node2D.new()
	add_child(_tint)
	_body = KilviVisual.new()
	_body.base_scale = 1.1
	_body.scale = Vector2(1.0 if heading.x >= 0.0 else -1.0, 1.0) * 1.1
	_body.running = true
	_tint.add_child(_body)


func _process(delta: float) -> void:
	_t += delta
	var target := _seek()
	if target:
		var want := (target.global_position - global_position).angle()
		var cur := heading.angle()
		heading = Vector2.from_angle(cur + clampf(wrapf(want - cur, -PI, PI), -TURN * delta, TURN * delta))
		if global_position.distance_to(target.global_position) < target.radius * target.size_mult + 8.0:
			_explode()
			return
	global_position += heading * speed * delta
	if absf(heading.x) > 0.05:
		_body.scale.x = signf(heading.x) * absf(_body.scale.x)
	# 검은 분신. 터질 때가 다가오면 붉게 깜빡인다
	var warn := _t > fuse - 0.25 and int(_t * 24.0) % 2 == 0
	_tint.modulate = Color(1.0, 0.35, 0.3, 0.95) if warn else Color(0.18, 0.15, 0.25, 0.9)
	if _t >= fuse:
		_explode()


func _seek() -> Enemy:
	var best: Enemy = null
	var best_d := SEEK_RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - global_position
		var d := to.length()
		if d < best_d and absf(heading.angle_to(to)) < SEEK_CONE:
			best_d = d
			best = enemy
	return best


func _explode() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - global_position
		if to.length() < radius + enemy.radius * enemy.size_mult:
			# 킬비에게서 멀어지는 쪽으로 민다
			var away := (enemy.global_position - origin).normalized() if origin != Vector2.INF else to.normalized()
			# 이미 다른 분신에 맞아 날아가는 중이면 조금만 더 민다(겹쳐서 화면 밖까지 날아가지 않게)
			enemy.take_damage(damage, away * push * (0.25 if enemy.stun_left > 0.0 else 1.0))
			if not enemy.dead:
				enemy.apply_stun(stun)
	var fx: Node2D = Explosion.new()
	fx.position = position
	fx.radius = radius
	fx.color = Color(0.2, 0.15, 0.3)
	get_parent().add_child(fx)
	for i in 2:
		var p := SmokePuff.new()
		p.position = position + Vector2(randf_range(-8, 8), randf_range(-6, 6))
		p.scale = Vector2.ONE * 1.8
		get_parent().add_child(p)
	if big_finish:
		var m := get_tree().current_scene
		if m and m.has_method("_hitstop"):
			m._hitstop(0.08)
			m.hud.flash_screen(Color(0.1, 0.05, 0.15, 0.35))
			m.post_fx.execution_flash(0.6)
	queue_free()
