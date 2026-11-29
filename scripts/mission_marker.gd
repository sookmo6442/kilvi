extends Node2D
## 임무 표식: 봉인 부적. 화면 밖이면 가장자리에 화살표가 뜬다.

var kind := "talisman" # talisman
var player: Player
var _t := randf() * TAU

const TALISMAN_COLOR := Color(1.0, 0.85, 0.35)


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	match kind:
		"talisman":
			# 바닥의 빛 + 둥실 떠 있는 노란 부적(붉은 봉인 글자)
			var bob := sin(_t * 3.0) * 2.0
			var pulse := 0.5 + 0.5 * sin(_t * 4.0)
			draw_circle(Vector2(0, 12), 18.0 + 4.0 * pulse, Color(TALISMAN_COLOR, 0.16 + 0.1 * pulse))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.6, 1.6))
			var rect := Rect2(-5, -9 + bob, 10, 16)
			draw_rect(rect, Color(0.98, 0.88, 0.5))
			draw_rect(rect, Color(0.6, 0.35, 0.1), false, 1.0)
			draw_line(Vector2(0, -6 + bob), Vector2(0, 4 + bob), Color(0.85, 0.15, 0.1), 1.5)
			draw_line(Vector2(-3, -3 + bob), Vector2(3, -3 + bob), Color(0.85, 0.15, 0.1), 1.5)
			draw_circle(Vector2(0, 2 + bob), 1.6, Color(0.85, 0.15, 0.1))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			SpecialItem.draw_offscreen_arrow(self, player, TALISMAN_COLOR)
