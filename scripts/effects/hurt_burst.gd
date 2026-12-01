extends Node2D
## 킬비가 맞았을 때 (할로우 나이트 느낌): 검은 잉크 가시가 사방으로 터지고 흰 금이 번쩍. 0.35초.

const LIFE := 0.35

var _t := 0.0
var _spikes := []


func _ready() -> void:
	z_index = 7
	for i in 10:
		_spikes.append([TAU * i / 10.0 + randf_range(-0.2, 0.2), randf_range(26.0, 48.0), randf_range(3.0, 6.0)])


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var fade := 1.0 - k
	var grow := sqrt(minf(k / 0.4, 1.0))
	for s in _spikes:
		var d := Vector2.from_angle(s[0])
		var n := d.orthogonal()
		var tip: Vector2 = d * s[1] * grow
		var w: float = s[2] * fade
		# 검은 잉크 가시 + 가운데 흰 금
		draw_colored_polygon(PackedVector2Array([d * 6.0 + n * w, tip, d * 6.0 - n * w]), Color(0.04, 0.03, 0.06, fade))
		if k < 0.5:
			draw_line(d * 8.0, d * (8.0 + (s[1] - 8.0) * grow * 0.8), Color(1, 1, 1, 1.0 - k * 2.0), 1.0)
	if k < 0.2:
		draw_circle(Vector2.ZERO, 14.0 * (1.0 - k * 3.0), Color(1, 1, 1, 1.0 - k / 0.2))
