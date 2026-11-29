extends CanvasLayer
## 레벨업(과 특수 스킬 선택) 3지선다 카드. 열려 있는 동안 게임은 일시정지된다.
## 마우스, 방향키+Enter, 숫자키 1~3, 게임패드 모두 된다.
## 스페이스와 게임패드 A는 대시 버튼이기도 해서, HOLD_TIME초 길게 눌러야 골라진다
## (대시를 연타하다 카드가 뜨면 실수로 골라지지 않게). 누르는 동안 카드 아래 게이지가 찬다.
##
## 카드 구조 (위 → 아래)
##   1. 아이콘 칸: res://art/icons/<id>.png 가 있으면 그 그림을, 없으면 빈 칸을 보여 준다.
##      오른쪽 아래에 배지 (새 기술 "NEW", 레벨업 "Lv.1▸2").
##   2. 설명 칸: "갈래:이름" (갈래는 갈래 색), 설명, 단축키 [1]~[3].
##   조합은 카드에 적지 않고 ESC 화면의 조합 칸에 보여 준다.

signal chosen(option: Dictionary)

const CARD_SIZE := Vector2(180, 248)
const DESC_FONT_SIZE := 12
const NAME_FONT_SIZE := 12 # 이름 줄 (갈래·콜론·이름 모두 같은 크기)
const DESC_WIDTH := 140.0 # 카드 폭 - 테두리·여백
const ICON_SIZE := 72
const BADGE_FONT_SIZE := 16
const CARD_RED := Color(0.62, 0.11, 0.12)
const CARD_RED_FOCUS := Color(0.78, 0.16, 0.14)
const INNER := Color(0.1, 0.05, 0.06)

var _cards: Array[Button] = []
var _icons: Array[TextureRect] = []
var _badges: Array[Label] = []
var _schools: Array[Label] = []
var _colons: Array[Label] = []
var _names: Array[Label] = []
var _descs: Array[Label] = []
var _scrolls: Array[ScrollContainer] = []
var _options: Array = []
var _title: Label
var _hold_bars: Array[ColorRect] = []

## 스페이스·A로 고를 때 눌러야 하는 시간(초)
const HOLD_TIME := 0.3
var _holding := false # 카드가 뜬 뒤 새로 누른 스페이스·A를 누르고 있는 중
var _hold_t := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var ui := UiStyle.ui_root(self)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_color", UiStyle.ORANGE)
	box.add_child(_title)
	var hint := Label.new()
	hint.text = "스페이스·A는 길게 눌러 선택"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", DESC_FONT_SIZE)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	box.add_child(hint)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	for i in 3:
		row.add_child(_make_card(i))



func _make_card(i: int) -> Button:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_ALL
	card.custom_minimum_size = CARD_SIZE
	card.add_theme_stylebox_override("normal", _card_box(CARD_RED, Color(0.3, 0.05, 0.05), 2))
	card.add_theme_stylebox_override("hover", _card_box(CARD_RED_FOCUS, UiStyle.ORANGE, 2))
	card.add_theme_stylebox_override("focus", _card_box(CARD_RED_FOCUS, UiStyle.ORANGE, 3))
	card.add_theme_stylebox_override("pressed", _card_box(CARD_RED_FOCUS, UiStyle.CREAM, 3))
	card.pressed.connect(_on_pressed.bind(i))
	card.focus_entered.connect(_on_card_focus.bind(i, true))
	card.focus_exited.connect(_on_card_focus.bind(i, false))
	card.mouse_entered.connect(func(): card.grab_focus())

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)

	# 1. 아이콘 칸 (그림은 나중에 art/icons/에 넣으면 자동으로 뜬다)
	var icon_row := CenterContainer.new()
	icon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon_row)
	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon_box.add_theme_stylebox_override("panel", _card_box(INNER, Color(0.95, 0.75, 0.6, 0.8), 1))
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_row.add_child(icon_box)
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(icon)
	_icons.append(icon)
	var badge := _label(UiStyle.ORANGE)
	badge.add_theme_font_size_override("font_size", BADGE_FONT_SIZE)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	badge.size_flags_vertical = Control.SIZE_SHRINK_END
	icon_box.add_child(badge)
	_badges.append(badge)

	# 2. 설명 칸
	var desc_box := PanelContainer.new()
	desc_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_box.add_theme_stylebox_override("panel", _card_box(INNER, Color(0.95, 0.75, 0.6, 0.8), 1))
	desc_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(desc_box)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 3)
	dv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc_box.add_child(dv)

	# 이름 줄: [갈래][:][이름]. 갈래가 없으면 이름만.
	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 0)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(name_row)
	var school_label := _label(UiStyle.ORANGE)
	school_label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	name_row.add_child(school_label)
	_schools.append(school_label)
	var colon := _label(UiStyle.CREAM)
	colon.text = ":"
	colon.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	name_row.add_child(colon)
	_colons.append(colon)
	var name_label := _label(UiStyle.CREAM)
	name_label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
	name_row.add_child(name_label)
	_names.append(name_label)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dv.add_child(gap)

	var desc := _label(Color(0.85, 0.82, 0.76))
	desc.add_theme_font_size_override("font_size", DESC_FONT_SIZE)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 설명이 길어도 카드가 늘어나지 않게: 설명만 스크롤된다 (마우스 휠, 위·아래 방향키)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_style_scrollbar(scroll.get_v_scroll_bar())
	scroll.add_child(desc)
	dv.add_child(scroll)
	_descs.append(desc)
	_scrolls.append(scroll)

	var key := _label(Color(1, 1, 1, 0.45))
	key.add_theme_font_size_override("font_size", DESC_FONT_SIZE)
	key.text = "[%d]" % (i + 1)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(key)

	# 스페이스·A 길게 누르기 게이지 (카드 아래 가장자리)
	var bar := ColorRect.new()
	bar.color = UiStyle.ORANGE
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = Vector2(4, CARD_SIZE.y - 6)
	bar.size = Vector2(0, 3)
	card.add_child(bar)
	_hold_bars.append(bar)

	_cards.append(card)
	return card


func open(options: Array, title: String = "레벨 업!", focus_index: int = 0) -> void:
	_title.text = title
	_options = options
	for i in _cards.size():
		var c := _cards[i]
		if i < options.size():
			var o: Dictionary = options[i]
			c.visible = true
			_names[i].text = o.get("name", o.get("label", ""))
			var school: String = o.get("school", "")
			_schools[i].text = school
			_schools[i].visible = school != ""
			_colons[i].visible = school != ""
			_schools[i].add_theme_color_override("font_color", GameData.SCHOOLS.get(school, GameData.PASSIVE_COLOR if school == GameData.PASSIVE_TAG else UiStyle.ORANGE))
			_badges[i].text = o.get("badge", "")
			_descs[i].text = _wrap(o.get("desc", ""), _descs[i])
			_scrolls[i].scroll_vertical = 0
			var path: String = o.get("icon", "")
			_icons[i].texture = load(path) if path != "" and ResourceLoader.exists(path) else null
			c.pivot_offset = CARD_SIZE / 2.0
		else:
			c.visible = false
	# 방향키 좌우로 보이는 카드 사이를 오간다 (양 끝은 반대편으로 넘어간다)
	var n := mini(options.size(), _cards.size())
	for i in n:
		var c := _cards[i]
		c.focus_neighbor_left = c.get_path_to(_cards[(i + n - 1) % n])
		c.focus_neighbor_right = c.get_path_to(_cards[(i + 1) % n])
		c.focus_neighbor_top = NodePath(".")
		c.focus_neighbor_bottom = NodePath(".")
	_holding = false
	_set_hold(0.0)
	visible = true
	get_tree().paused = true
	_cards[clampi(focus_index, 0, options.size() - 1)].grab_focus()


func _on_card_focus(i: int, focused: bool) -> void:
	# 고른 카드는 살짝 커진다
	_cards[i].scale = Vector2.ONE * (1.05 if focused else 1.0)


## 스페이스·게임패드 A인지 (대시 버튼)
static func _is_dash_confirm(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE
	if event is InputEventJoypadButton:
		return event.button_index == JOY_BUTTON_A
	return false


func _input(event: InputEvent) -> void:
	# GUI보다 먼저 받아서, 스페이스·A가 카드 버튼을 바로 누르지 못하게 한다
	if not visible or not _is_dash_confirm(event):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo():
		return
	if event.is_pressed():
		_holding = true # 카드가 뜬 뒤 새로 누른 것만 센다 (뜨기 전부터 누르던 키는 무시)
		_hold_t = 0.0
	else:
		_holding = false
		_set_hold(0.0)


func _process(delta: float) -> void:
	if not visible or not _holding:
		return
	_hold_t += delta
	_set_hold(_hold_t / HOLD_TIME)
	if _hold_t >= HOLD_TIME:
		_holding = false
		for i in _options.size():
			if _cards[i].has_focus():
				_on_pressed(i)
				return
		_on_pressed(0)


## 포커스된 카드의 게이지를 k(0~1)만큼 채운다
func _set_hold(k: float) -> void:
	for i in _hold_bars.size():
		var w := (CARD_SIZE.x - 8.0) * clampf(k, 0.0, 1.0) if _cards[i].has_focus() else 0.0
		_hold_bars[i].size = Vector2(w, 3)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# 위·아래: 고른 카드의 설명을 스크롤
	var dy := 0
	if event.is_action_pressed("ui_up", true):
		dy = -1
	elif event.is_action_pressed("ui_down", true):
		dy = 1
	if dy != 0:
		for i in _cards.size():
			if _cards[i].has_focus():
				_scrolls[i].scroll_vertical += dy * 16
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < _options.size():
			get_viewport().set_input_as_handled()
			_on_pressed(idx)


func _on_pressed(i: int) -> void:
	if not visible or i >= _options.size():
		return
	visible = false
	_holding = false
	_set_hold(0.0)
	get_tree().paused = false
	chosen.emit(_options[i])


## 한글이 글자 중간에서 끊기지 않게 띄어쓰기 단위로 줄을 바꾼다.
static func _wrap(text: String, label: Label) -> String:
	var font := label.get_theme_font("font")
	var lines := []
	for para in text.split("\n"):
		var line := ""
		for word in para.split(" ", false):
			var trial := word if line == "" else line + " " + word
			if line != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, DESC_FONT_SIZE).x > DESC_WIDTH:
				lines.append(line)
				line = word
			else:
				line = trial
		lines.append(line)
	return "\n".join(lines)


static func _style_scrollbar(bar: VScrollBar) -> void:
	bar.custom_minimum_size = Vector2(4, 0)
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(UiStyle.ORANGE, 0.8)
	grabber.content_margin_left = 2
	grabber.content_margin_right = 2
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(st, grabber)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.08)
	track.content_margin_left = 2
	track.content_margin_right = 2
	bar.add_theme_stylebox_override("scroll", track)


static func _card_box(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := UiStyle.box(bg, border, w)
	s.set_corner_radius_all(3)
	return s


static func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
