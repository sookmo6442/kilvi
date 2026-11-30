extends Node2D
## 패링 불꽃: 하얀 섬광 고리 + 사방으로 튀는 노란 불티. 0.3초.

const LIFE := 0.3

var _t := 0.0
var _sparks := []


func _ready() -> void:
	z_index = 6
	for i in 12:
		_sparks.append([randf() * TAU, randf_range(26.0, 52.0), randf_range(3.0, 8.0)])


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE # 0 → 1
	var fade := 1.0 - k
	# 가운데 번쩍임
	draw_circle(Vector2.ZERO, 10.0 * (1.0 - k * 0.6), Color(1, 1, 1, fade))
	draw_arc(Vector2.ZERO, 8.0 + 26.0 * k, 0.0, TAU, 24, Color(1.0, 0.95, 0.7, fade), 2.0)
	# 불티: 바깥으로 날아가며 짧아진다
	for s in _sparks:
		var dir := Vector2.from_angle(s[0])
		var d: float = s[1] * sqrt(k)
		var from: Vector2 = dir * d
		var to: Vector2 = dir * (d + s[2] * fade + 2.0)
		draw_line(from, to, Color(1.0, 0.85, 0.35, fade), 2.0)
