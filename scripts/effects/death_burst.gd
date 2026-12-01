extends Node2D
## 적이 쓰러질 때 (할로우 나이트 느낌).
## - 마지막으로 맞은 방향으로 아주 길고 굵은 하얀 섬광이 몸을 꿰뚫는다 + 얇은 충격 고리.
## - 몸 색 잉크가 그 방향으로 크게 튄다. 바닥에는 잉크 얼룩(InkSplat)이 잠깐 남는다.
## 0.32초. 동시에 뜨는 수는 Juice가 제한한다.

const LIFE := 0.32
const InkSplat := preload("res://scripts/effects/ink_splat.gd")

var color := Color.WHITE
var dir := Vector2.ZERO
var size := 1.0
var _t := 0.0
var _ang := 0.0
var _blobs := []


func _ready() -> void:
	z_index = 6
	Juice.bursts_alive += 1
	var has_dir := dir != Vector2.ZERO
	_ang = dir.angle() if has_dir else randf() * TAU
	var spread := 0.9 if has_dir else PI
	for i in 9:
		# [각도, 거리, 크기]  큰 방울은 가깝게, 작은 방울은 멀리
		var s := randf_range(1.5, 4.0)
		_blobs.append([_ang + randf_range(-spread, spread), randf_range(16.0, 40.0) * size * (1.6 - s / 4.0), s * size])
	if Juice.splats_alive < GameData.JUICE.max_splats:
		var sp: Node2D = InkSplat.new()
		sp.position = position
		sp.color = color
		sp.dir = Vector2.from_angle(_ang)
		sp.size = size
		get_parent().add_child.call_deferred(sp)


func _exit_tree() -> void:
	Juice.bursts_alive -= 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _streak(ang: float, length: float, width: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([d * length, n * width, -d * length, -n * width]), col)


func _draw() -> void:
	var k := _t / LIFE
	var fade := 1.0 - k
	# 꿰뚫는 섬광
	var sk := minf(k / 0.5, 1.0)
	if sk < 1.0:
		var ln := (24.0 + 34.0 * sqrt(sk)) * size
		var w := 6.0 * size * (1.0 - sk)
		_streak(_ang, ln + 5.0, w + 2.0, Color(0, 0, 0, 0.6 * (1.0 - sk)))
		_streak(_ang, ln, w, Color.WHITE)
		_streak(_ang + PI / 2.0, ln * 0.35, w * 0.7, Color.WHITE)
	# 가운데 번쩍임 + 충격 고리
	if k < 0.25:
		draw_circle(Vector2.ZERO, 8.0 * size * (1.0 - k * 2.0), Color(1, 1, 1, 1.0 - k / 0.25))
	draw_arc(Vector2.ZERO, (8.0 + 22.0 * sqrt(k)) * size, 0.0, TAU, 20, Color(1, 1, 1, fade * 0.8), 1.5)
	# 잉크 방울
	var c := color.lightened(0.1)
	c.a = fade
	var ez := 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)
	for b in _blobs:
		var d := Vector2.from_angle(b[0])
		var pos: Vector2 = d * b[1] * ez
		var r: float = b[2] * (0.5 + 0.5 * fade)
		draw_circle(pos, r, c)
		# 방울 꼬리: 날아온 방향으로 길쭉하게
		if k < 0.5:
			draw_line(pos, pos - d * r * 3.0 * (1.0 - k * 2.0), c, r)
