class_name UiStyle
extends RefCounted
## UI 색과 상자 모양. 흑백 + 주황 강조.

const ORANGE := Color(1.0, 0.62, 0.1)
const CREAM := Color(0.92, 0.89, 0.82)
const DARK := Color(0.07, 0.07, 0.08)

## UI는 640×360 기준으로 만들고 1.5배로 키워 960×540 화면을 채운다.
## 게임 화면만 넓어지고 글자·버튼 크기는 그대로다.
const UI_SCALE := 1.5


## CanvasLayer에 깔 UI 뿌리. 이 아래의 FULL_RECT는 640×360 기준이 된다.
static func ui_root(layer: CanvasLayer) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.scale = Vector2.ONE * UI_SCALE
	root.size = layer.get_viewport().get_visible_rect().size / UI_SCALE
	layer.add_child(root)
	return root


static func box(bg: Color, border: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_content_margin_all(6)
	return s


static func bar(fill: Color, height: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("background", box(Color(0, 0, 0, 0.6)))
	var f := box(fill)
	f.set_content_margin_all(0)
	b.add_theme_stylebox_override("fill", f)
	return b


static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", box(DARK, CREAM, 1))
	b.add_theme_stylebox_override("hover", box(Color(0.18, 0.15, 0.1), ORANGE, 1))
	b.add_theme_stylebox_override("focus", box(Color(0.18, 0.15, 0.1), ORANGE, 2))
	b.add_theme_stylebox_override("pressed", box(Color(0.3, 0.2, 0.05), ORANGE, 2))
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", ORANGE)
	b.add_theme_color_override("font_focus_color", ORANGE)
	return b
