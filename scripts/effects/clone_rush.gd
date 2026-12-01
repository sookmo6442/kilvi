extends Node2D
## 분신 돌격: 킬비 옆에서 같이 돌진하는 그림자 분신. from → to를 time초에 달린 뒤
## 도착점에서 radius 범위를 베고 사라진다.
## gale(함께 베기): 지나간 길의 적도 벤다. burst(세 곳 폭발): 도착점이 터진다.

const KilviVisual := preload("res://scripts/kilvi_visual.gd")
const SlashArc := preload("res://scripts/effects/slash_arc.gd")
const BurstChain := preload("res://scripts/effects/burst_chain.gd")

var player: Player
var from := Vector2.ZERO
var to := Vector2.ZERO
var time := 0.12
var radius := 34.0
var damage := 30.0
var gale := false
var burst := false
var facing_x := 1.0
var _t := 0.0
var _done := false
var _fade := 0.0
var _hit := {}
var _tint: Node2D


func _ready() -> void:
	z_index = 1
	position = from
	_tint = Node2D.new()
	_tint.modulate = Color(0.3, 0.22, 0.5, 0.8)
	add_child(_tint)
	var body: Node2D = KilviVisual.new()
	body.base_scale = 1.4
	body.scale = Vector2(facing_x, 1.0) * 1.4
	body.dashing = false
	body.running = true
	_tint.add_child(body)


func _process(delta: float) -> void:
	if _done:
		_fade -= delta
		_tint.modulate.a = maxf(_fade / 0.2, 0.0) * 0.8
		if _fade <= 0.0:
			queue_free()
		return
	_t += delta
	position = from.lerp(to, minf(_t / time, 1.0))
	if gale and player:
		var dmg := GameData.TECH.gale.damage * player.might * 0.6
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as Enemy
			if enemy == null or enemy.dead or _hit.has(enemy.get_instance_id()):
				continue
			if position.distance_to(enemy.global_position) <= 12.0 + enemy.radius * enemy.size_mult:
				_hit[enemy.get_instance_id()] = true
				player.body_hit(enemy, dmg, (enemy.global_position - position).normalized() * 80.0)
	if _t >= time:
		_slash()


func _slash() -> void:
	_done = true
	_fade = 0.2
	var dir := (to - from).normalized()
	var fx: Node2D = SlashArc.new()
	fx.position = position
	fx.radius = radius
	fx.start_angle = dir.angle() - 1.6
	fx.sweep = 3.2
	fx.duration = 0.1
	fx.color = Color(0.75, 0.6, 1.0)
	get_parent().add_child(fx)
	var any := false
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var d := enemy.global_position - position
		if d.length() <= radius + enemy.radius * enemy.size_mult:
			any = true
			if player:
				player.body_hit(enemy, damage, d.normalized() * 160.0)
			else:
				enemy.take_damage(damage, d.normalized() * 160.0)
	if burst and player:
		var chain: Node2D = BurstChain.new()
		chain.damage = player._body_tech("burst", "damage") * player.might * 0.7 * player.momentum_mult()
		chain.points.append(position)
		chain.delays.append(0.06)
		chain.radii.append(player._body_tech("burst", "radius") * player.area * player._body_size("burst") * 0.8)
		get_parent().add_child(chain)
	if any and player:
		player.hitstop(0.03)
