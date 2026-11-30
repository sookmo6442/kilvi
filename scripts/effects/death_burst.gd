extends Node2D
## 적이 쓰러질 때: 하얗게 번쩍 터지며 몸 색 조각이 마지막으로 맞은 방향으로 흩어진다. 0.3초.
## 동시에 뜨는 수는 Juice가 제한한다.

const LIFE := 0.3

var color := Color.WHITE
var dir := Vector2.ZERO
var size := 1.0
var _t := 0.0
var _bits := []


func _ready() -> void:
	z_index = 5
	Juice.bursts_alive += 1
	var base := dir.angle() if dir != Vector2.ZERO else randf() * TAU
	var spread := 1.2 if dir != Vector2.ZERO else PI
	for i in 6:
		_bits.append([base + randf_range(-spread, spread), randf_range(14.0, 30.0) * size, randf_range(1.5, 3.0) * size])


func _exit_tree() -> void:
	Juice.bursts_alive -= 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var fade := 1.0 - k
	# 가운데 하얀 번쩍임이 빠르게 줄어든다
	if k < 0.35:
		draw_circle(Vector2.ZERO, 9.0 * size * (1.0 - k / 0.35 * 0.7), Color(1, 1, 1, 1.0 - k / 0.35))
	draw_arc(Vector2.ZERO, (6.0 + 16.0 * sqrt(k)) * size, 0.0, TAU, 16, Color(1, 1, 1, fade * 0.7), 1.5)
	# 조각: 빠르게 튀어나갔다가 느려진다
	var c := color.lightened(0.2)
	c.a = fade
	for b in _bits:
		var d := Vector2.from_angle(b[0])
		var p: Vector2 = d * b[1] * (1.0 - (1.0 - k) * (1.0 - k))
		var s: float = b[2] * (0.5 + fade * 0.5)
		draw_rect(Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), c)
