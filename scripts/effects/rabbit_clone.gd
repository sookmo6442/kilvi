extends Node2D
## 검은토끼 분신술의 분신 하나. 킬비 둘레(offset)에 서서 따라다니며,
## interval초마다 가까운 적에게 초승달 검기를 날린다. 처형은 하지 않는다.
## final_volley(Lv.4)면 사라지는 순간 모두 한 번 더 검기를 날린다.

const KilviVisual := preload("res://scripts/kilvi_visual.gd")
const FlashWave := preload("res://scripts/effects/flash_wave.gd")
const SmokePuff := preload("res://scripts/effects/smoke_puff.gd")

var player: Player
var offset := Vector2.ZERO
var life := 4.0
var interval := 0.8
var first_delay := 0.1
var damage := 18.0
var final_volley := false
var facing_x := 1.0
var _t := 0.0
var _next := 0.0
var _tint: Node2D
var _body: Node2D


func _ready() -> void:
	z_index = 1
	_next = first_delay
	_tint = Node2D.new()
	add_child(_tint)
	_body = KilviVisual.new()
	_body.base_scale = 1.1
	_body.scale = Vector2(facing_x, 1.0) * 1.1
	_tint.add_child(_body)
	if player:
		global_position = player.global_position + offset
	_puff()


func _process(delta: float) -> void:
	_t += delta
	if player and is_instance_valid(player):
		# 킬비를 살짝 늦게 따라간다
		global_position = global_position.lerp(player.global_position + offset, minf(1.0, delta * 12.0))
		_body.moving = player.move_dir != Vector2.ZERO
	# 검은 분신: 어둡게, 가장자리는 보라빛으로 깜빡인다
	_tint.modulate = Color(0.25, 0.2, 0.4, 0.85 + 0.1 * sin(_t * 9.0))
	if _t >= _next:
		_next += interval
		_shoot()
	if _t >= life:
		if final_volley:
			_shoot()
		_puff()
		queue_free()


func _shoot() -> void:
	var target: Node2D = null
	var best := GameData.CLONES.range * GameData.CLONES.range
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var d := global_position.distance_squared_to(enemy.global_position)
		if d < best:
			best = d
			target = enemy
	if target == null:
		return
	var dir := (target.global_position - global_position).normalized()
	var w := FlashWave.new()
	w.position = global_position
	w.direction = dir
	w.damage = damage
	w.size = 0.7 * (player.area_visual() if player else 1.0)
	w.life = 0.35
	w.execute = false
	w.tint = Color(0.7, 0.55, 1.0)
	get_parent().add_child(w)
	if absf(dir.x) > 0.01:
		_body.scale.x = signf(dir.x) * absf(_body.scale.x)


func _puff() -> void:
	var p := SmokePuff.new()
	p.global_position = global_position
	if get_parent():
		get_parent().add_child.call_deferred(p)
