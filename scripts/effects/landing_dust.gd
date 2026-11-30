extends Node2D
## 보스 착지: 바깥으로 퍼지는 흙먼지 덩어리 + 땅을 훑는 충격파 고리 + 갈라진 자국. 1초.

const LIFE := 1.0

var size := 1.0
var _t := 0.0
var _puffs := []
var _cracks := []


func _ready() -> void:
	z_index = -1 # 보스·킬비보다 아래(바닥)에
	for i in 16:
		var a := TAU * i / 16.0 + randf_range(-0.15, 0.15)
		_puffs.append([a, randf_range(60.0, 95.0), randf_range(8.0, 14.0)])
	for i in 6:
		_cracks.append([randf() * TAU, randf_range(18.0, 34.0)])


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var ease_out := 1.0 - pow(1.0 - k, 3.0)
	var s := size
	# 바닥 자국
	for c in _cracks:
		var d := Vector2.from_angle(c[0])
		draw_line(d * 6.0 * s, d * float(c[1]) * s, Color(0.12, 0.1, 0.08, 0.7 * (1.0 - k)), 2.0)
	# 충격파 고리 (위에서 내려다본 납작한 원)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
	draw_arc(Vector2.ZERO, (14.0 + 110.0 * ease_out) * s, 0.0, TAU, 40, Color(1.0, 0.9, 0.7, 0.8 * (1.0 - k)), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 흙먼지: 바깥으로 밀려나며 커지고 옅어진다
	for p in _puffs:
		var d := Vector2.from_angle(p[0])
		var pos: Vector2 = Vector2(d.x, d.y * 0.6) * float(p[1]) * ease_out * s
		var r: float = float(p[2]) * (0.6 + k * 0.9) * s
		var a := 0.65 * (1.0 - k)
		draw_circle(pos + Vector2(0, -r * 0.3), r, Color(0.72, 0.66, 0.58, a))
		draw_circle(pos + Vector2(r * 0.4, -r * 0.6), r * 0.6, Color(0.82, 0.78, 0.7, a))
