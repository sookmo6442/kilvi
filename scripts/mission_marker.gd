extends Node2D
## 임무 표식: 결계 원. 화면 밖이면 가장자리에 화살표가 뜬다.

var kind := "barrier" # barrier
var player: Player
var radius := 60.0
var progress := 0.0 # 결계: 0~1
var _t := 0.0

const BARRIER_COLOR := Color(0.55, 0.75, 1.0)


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	match kind:
		"barrier":
			var pulse := 0.5 + 0.5 * sin(_t * 3.0)
			draw_circle(Vector2.ZERO, radius, Color(BARRIER_COLOR, 0.08 + 0.05 * pulse))
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(BARRIER_COLOR, 0.5), 1.5)
			if progress > 0.0:
				draw_arc(Vector2.ZERO, radius - 3, -PI / 2, -PI / 2 + TAU * progress, 48, Color(1.0, 1.0, 1.0, 0.85), 3.0)
			# 가운데 문양
			for i in 4:
				var a := _t * 0.6 + TAU * i / 4.0
				draw_line(Vector2.from_angle(a) * 8.0, Vector2.from_angle(a) * 18.0, Color(BARRIER_COLOR, 0.6), 1.5)
			SpecialItem.draw_offscreen_arrow(self, player, BARRIER_COLOR)
