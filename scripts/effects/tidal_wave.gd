extends Node2D
## 수둔 8레벨: 킬비 둘레로 퍼지는 파도 고리. 0.5초 동안 max_radius까지 커지며 닿은 적을 밀어내고 젖게 한다.

var max_radius := 140.0
var damage := 8.0
var wet_time := 3.0
var _t := 0.0
var _hit := {}
const TIME := 0.5


func _ready() -> void:
	z_index = 2


func _process(delta: float) -> void:
	_t += delta
	var r := max_radius * minf(_t / TIME, 1.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead or _hit.has(enemy.get_instance_id()):
			continue
		var to := enemy.global_position - global_position
		if to.length() <= r + enemy.radius:
			_hit[enemy.get_instance_id()] = true
			enemy.apply_wet(wet_time)
			enemy.take_damage(damage, to.normalized() * 200.0)
	queue_redraw()
	if _t >= TIME + 0.15:
		queue_free()


func _draw() -> void:
	var k := minf(_t / TIME, 1.0)
	var r := max_radius * k
	var a := 1.0 - maxf(0.0, (_t - TIME) / 0.15)
	draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(0.45, 0.75, 1.0, 0.8 * a), 5.0)
	draw_arc(Vector2.ZERO, r - 5.0, 0, TAU, 48, Color(0.85, 0.95, 1.0, 0.6 * a), 2.0)
	for i in 16:
		var ang := TAU * i / 16.0 + _t * 2.0
		draw_circle(Vector2.from_angle(ang) * (r + 3.0), 1.6, Color(0.85, 0.95, 1.0, a))
