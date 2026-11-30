extends Node2D
## 맞은 자리의 불티: 하얀 번쩍임 + 맞은 방향으로 튀는 짧은 선 몇 개. 0.14초.
## 동시에 뜨는 수는 Juice가 제한한다.

const LIFE := 0.14

var dir := Vector2.RIGHT
var big := false
var crit := false
var size := 1.0
var _t := 0.0
var _lines := []


func _ready() -> void:
	z_index = 6
	Juice.sparks_alive += 1
	var n := 5 if big else 3
	for i in n:
		# 맞은 방향 쪽으로 부채꼴로 퍼진다
		_lines.append([dir.angle() + randf_range(-0.9, 0.9), randf_range(10.0, 18.0) * size, randf_range(4.0, 8.0) * size])


func _exit_tree() -> void:
	Juice.sparks_alive -= 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k := _t / LIFE
	var fade := 1.0 - k
	var col := Color(1.0, 0.85, 0.25, fade) if crit else Color(1.0, 0.97, 0.85, fade)
	# 처음 두 프레임쯤 크게 번쩍
	if k < 0.4:
		var r := (7.0 if big else 4.5) * size * (1.0 - k)
		draw_circle(Vector2.ZERO, r, Color(1, 1, 1, 0.9 * (1.0 - k / 0.4)))
	if big:
		draw_arc(Vector2.ZERO, (5.0 + 14.0 * k) * size, 0.0, TAU, 14, col, 1.5)
	var w := 2.0 if big else 1.0
	for l in _lines:
		var d := Vector2.from_angle(l[0])
		var dist: float = l[1] * sqrt(k)
		draw_line(d * dist, d * (dist + l[2] * fade + 1.0), col, w)
