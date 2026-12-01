extends Node2D
## 쿠나이 베기·회전 베기 이펙트. start_angle에서 sweep만큼 빠르게 휘두르는 칼자국.
## follow가 있으면 그 노드를 따라다닌다(회전 베기).

var radius := 40.0
var start_angle := 0.0
var sweep := 2.0
var duration := 0.16
var color := Color(0.95, 0.95, 1.0)
var follow: Node2D = null
var _t := 0.0


func _ready() -> void:
	z_index = 4


func _process(delta: float) -> void:
	_t += delta
	if follow and is_instance_valid(follow):
		global_position = follow.global_position
	if _t >= duration + 0.12:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	# 할로우 나이트식 검기: 양 끝이 뾰족한 꽉 찬 초승달(거의 흰색) + 안쪽 검은 테두리.
	# 머리가 먼저 휘둘러지고 꼬리가 따라와 사라진다.
	var k := clampf(_t / duration, 0.0, 1.0) # 휘두른 정도
	var fade := 1.0 - clampf((_t - duration) / 0.12, 0.0, 1.0)
	var head_k := ease(clampf(k / 0.75, 0.0, 1.0), 0.4)
	var tail_k := clampf(k - 0.45, 0.0, 0.55) / 0.55 * 0.8 + (1.0 - fade) * 0.2
	if head_k - tail_k < 0.02:
		return
	var n := 18
	var thick := clampf(radius * 0.32, 6.0, 22.0)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in n + 1:
		var s := lerpf(tail_k, head_k, float(i) / n)
		var a := start_angle + sweep * s
		var taper := sin(float(i) / n * PI)
		outer.append(Vector2.from_angle(a) * radius)
		inner.append(Vector2.from_angle(a) * (radius - thick * taper - 1.0))
	var poly := outer.duplicate()
	for i in range(inner.size() - 1, -1, -1):
		poly.append(inner[i])
	var fill := color.lerp(Color.WHITE, 0.75)
	fill.a = 0.95 * fade
	draw_colored_polygon(poly, fill)
	draw_polyline(inner, Color(0.03, 0.03, 0.06, 0.7 * fade), 2.0)
	# 칼끝 반짝임
	draw_circle(outer[outer.size() - 1], 2.5, Color(1, 1, 1, fade))
