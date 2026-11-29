extends Node2D
## 통나무 둔갑 Lv.4: 하늘에서 거대 통나무가 떨어져 쿵. 떨어지기 전에 그림자가 커진다.

const FALL := 0.45

var damage := 60.0
var radius := 90.0
var _t := 0.0
var _landed := false


func _ready() -> void:
	z_index = 5


func _process(delta: float) -> void:
	_t += delta
	if not _landed and _t >= FALL:
		_landed = true
		_land()
	if _t >= FALL + 0.5:
		queue_free()
	queue_redraw()


func _land() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to: Vector2 = enemy.global_position - global_position
		if to.length() < radius + enemy.radius * enemy.size_mult:
			enemy.take_damage(damage, to.normalized() * 300.0)
	var fx: Node2D = preload("res://scripts/effects/explosion.gd").new()
	fx.position = position
	fx.radius = radius
	fx.color = Color(1.0, 0.8, 0.35)
	get_parent().add_child(fx)
	var m := get_tree().current_scene
	if m and m.has_method("_hitstop"):
		m._hitstop(0.08)
		m.hud.flash_screen(Color(1.0, 0.85, 0.4, 0.3))


func _draw() -> void:
	if not _landed:
		var k := _t / FALL
		draw_circle(Vector2.ZERO, radius * 0.5 * k, Color(0, 0, 0, 0.35 * k))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 40, Color(1.0, 0.62, 0.1, 0.6 * k), 1.5)
		# 떨어지는 통나무 (위에서 아래로)
		var y := -260.0 * (1.0 - k * k)
		draw_rect(Rect2(-16, y - 44, 32, 56), Color(0.5, 0.33, 0.18))
		draw_rect(Rect2(-16, y - 44, 8, 56), Color(0.4, 0.25, 0.13))
		draw_circle(Vector2(0, y - 44), 16.0, Color(0.72, 0.55, 0.35))
		draw_arc(Vector2(0, y - 44), 9.0, 0, TAU, 16, Color(0.5, 0.33, 0.18), 2.0)
	else:
		# 땅에 박힌 통나무가 빠르게 사라진다
		var a := 1.0 - (_t - FALL) / 0.5
		draw_rect(Rect2(-16, -44, 32, 56), Color(0.5, 0.33, 0.18, a))
		draw_circle(Vector2(0, -44), 16.0, Color(0.72, 0.55, 0.35, a))
