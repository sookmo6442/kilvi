extends Node2D
## 체술 타격 스파크 (할로우 나이트 느낌): 맞은 방향으로 튀는 흰 줄·검은 줄 + 한두 프레임 보이는 가시 모양 충격 섬광.
## 파티클 노드 없이 직접 그려서 가볍다. 0.24초. 동시에 뜨는 수는 Juice가 제한한다.

const LIFE := 0.24
const IMPACT := 0.09 # 충격 섬광이 보이는 시간

var dir := Vector2.RIGHT
var size := 1.0
var kill := false
var _t := 0.0
var _lines := [] # [각도, 최종 거리, 길이, 흰색인가]
var _rays := []  # [각도, 길이 배율]


func _ready() -> void:
	z_index = 8
	Juice.sparks_alive += 1
	var base := dir.angle()
	var spread := deg_to_rad(48.0 if kill else 38.0)
	var white := 9 if kill else 7
	var black := 6 if kill else 4
	for i in white + black:
		var w := i < white
		_lines.append([base + randf_range(-spread, spread), randf_range(26.0, 60.0) * size * (1.25 if kill else 1.0), randf_range(9.0, 16.0) * size * (1.0 if w else 1.35), w])
	for i in 5:
		var a := base + randf_range(-1.1, 1.1) if i < 3 else randf() * TAU
		_rays.append([a, randf_range(0.55, 1.0)])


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
	# 줄: 처음에 아주 빠르게 튀어나가고 금방 멈추며 짧아진다
	var go := 1.0 - pow(1.0 - k, 4.0)
	var shrink := 1.0 - k
	for l in _lines:
		var d := Vector2.from_angle(l[0])
		var head: Vector2 = d * l[1] * go
		var tail: Vector2 = head - d * l[2] * shrink
		var c := Color(1, 1, 1, 1) if l[3] else Color(0.02, 0.02, 0.04, 1)
		draw_line(tail, head, c, (2.0 if l[3] else 2.5) * size * (0.4 + 0.6 * shrink))
	# 충격 섬광: 흰 가시 + 검은 테두리
	var ik := _t / IMPACT
	if ik < 1.0:
		var imp := (40.0 if kill else 30.0) * size
		var grow := 0.6 + 0.4 * ik
		var alpha := 1.0 - ik * ik
		for r in _rays:
			var d := Vector2.from_angle(r[0])
			var side := d.orthogonal()
			var w := imp * 0.12
			var tip: Vector2 = d * imp * r[1] * grow
			draw_colored_polygon(PackedVector2Array([side * w, tip, -side * w, -d * w * 0.8]), Color(1, 1, 1, alpha))
			draw_polyline(PackedVector2Array([side * w, tip, -side * w]), Color(0, 0, 0, alpha), 1.5)
		draw_circle(Vector2.ZERO, imp * 0.18 * grow, Color(1, 1, 1, alpha))
