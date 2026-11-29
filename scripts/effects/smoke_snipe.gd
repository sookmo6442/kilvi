class_name SmokeSnipeFx
extends Node2D
## 연막 저격: 연기 속 적이 쿠나이에 맞으면 붉은 조준 표시가 잠깐 번쩍인다.

const LIFE := 0.25
var _t := 0.0


static func spawn(parent: Node, at: Vector2) -> void:
	if parent == null:
		return
	var fx := SmokeSnipeFx.new()
	fx.position = at
	parent.add_child(fx)


func _ready() -> void:
	z_index = 3


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var r := 6.0 + 6.0 * k
	var c := Color(1.0, 0.3, 0.25, 1.0 - k)
	draw_arc(Vector2.ZERO, r, 0, TAU, 16, c, 1.5)
	for i in 4:
		var d := Vector2.from_angle(TAU * i / 4.0)
		draw_line(d * (r - 3.0), d * (r + 3.0), c, 1.5)
