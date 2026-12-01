extends Node2D
## 맞은 자리 이펙트 (할로우 나이트 느낌).
## - 맞은 방향으로 길고 날카로운 하얀 마름모 섬광이 적을 가로지른다. 길어지면서 가늘어진다.
## - 센 타격·치명타는 엇갈린 두 번째 섬광(X자)과 얇은 충격 고리.
## - 적 몸 색 잉크 방울이 맞은 방향으로 튀고, 작은 흰 파편이 흩어진다.
## 0.2초. 동시에 뜨는 수는 Juice가 제한한다.

const LIFE := 0.2

var dir := Vector2.RIGHT
var big := false
var crit := false
var size := 1.0
var ink := Color(1.0, 0.55, 0.2) # 잉크 방울 색 (Juice가 적 색으로 넣어 준다)
var _t := 0.0
var _ang := 0.0
var _ang2 := 0.0
var _drops := []


func _ready() -> void:
	z_index = 6
	Juice.sparks_alive += 1
	_ang = dir.angle() + randf_range(-0.25, 0.25)
	_ang2 = _ang + (1.0 if randf() < 0.5 else -1.0) * randf_range(0.9, 1.3)
	var n := 6 if big else 4
	for i in n:
		# [각도, 날아갈 거리, 크기, 흰 파편인가]
		_drops.append([_ang + randf_range(-0.7, 0.7), randf_range(14.0, 30.0) * size, randf_range(1.5, 3.2) * size, i % 3 == 2])


func _exit_tree() -> void:
	Juice.sparks_alive -= 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


## 가운데가 가장 넓은 길쭉한 마름모 (날카로운 섬광)
func _streak(ang: float, length: float, width: float, col: Color) -> void:
	var d := Vector2.from_angle(ang)
	var n := d.orthogonal()
	draw_colored_polygon(PackedVector2Array([d * length, n * width, -d * length, -n * width]), col)


func _draw() -> void:
	var k := _t / LIFE
	var fade := 1.0 - k
	var white := Color(1, 1, 1, 1)
	var gold := Color(1.0, 0.86, 0.3)
	# 섬광: 첫 순간 가장 굵고, 길게 뻗으며 가늘어진다
	var sk := minf(k / 0.55, 1.0)
	if sk < 1.0:
		var ln := (14.0 + 26.0 * sqrt(sk)) * size * (1.35 if big else 1.0)
		var w := (4.5 if big else 3.0) * size * (1.0 - sk)
		var c := gold if crit else white
		_streak(_ang, ln + 4.0, w + 1.5, Color(0, 0, 0, 0.55 * (1.0 - sk))) # 검은 테두리로 또렷하게
		_streak(_ang, ln, w, c)
		if big or crit:
			_streak(_ang2, ln * 0.65, w * 0.8, c)
	if big and k < 0.6:
		var rk := k / 0.6
		draw_arc(Vector2.ZERO, (6.0 + 18.0 * rk) * size, 0.0, TAU, 18, Color(1, 1, 1, 1.0 - rk), 1.5)
	# 잉크 방울·흰 파편: 빠르게 튀어나갔다가 멈추며 작아진다
	var ez := 1.0 - (1.0 - k) * (1.0 - k)
	for p in _drops:
		var d := Vector2.from_angle(p[0])
		var pos: Vector2 = d * p[1] * ez
		var r: float = p[2] * (0.4 + 0.6 * fade)
		if p[3]:
			draw_line(pos - d * r * 1.5, pos + d * r * 1.5, Color(1, 1, 1, fade), 1.0)
		else:
			var c := ink
			c.a = fade
			draw_circle(pos, r, c)
