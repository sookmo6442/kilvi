extends Node2D
## 킬비 도트 그림. art/kilvi_sheet.png (tools/kilvi_sprites.py로 만든다)에서 한 칸씩 잘라 그린다.
## 오른쪽을 보는 모습이고, 왼쪽은 player.gd에서 scale.x = -1 로 뒤집는다.

const SHEET := preload("res://art/kilvi_sheet.png")
const FRAME := Vector2(48, 72)
const FOOT := Vector2(24, 68) # 칸 안에서 발바닥 위치
## 플레이어는 scale 1.4로 붙는다. 그때 도트 한 칸이 화면 1픽셀이 되도록 1/1.4로 줄여 그린다.
const PIXEL := 1.0 / 1.4
## 줄 번호, 장 수, 초당 장 수
const ANIM_IDLE := [0, 4, 5.0]
const ANIM_RUN := [1, 6, 12.0]
const ANIM_DASH := [2, 2, 16.0]
const RED_ROW_OFFSET := 3 # 기습 준비(붉은 눈) 그림은 아래 세 줄

var moving := false
var dashing := false
var invulnerable := false
var dead := false
var stealthed := false
var ambush := false
var base_scale := 1.0

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if stealthed:
		modulate = Color(0.5, 0.5, 0.7, 0.3)
		queue_redraw()
		return
	modulate = Color.WHITE
	if invulnerable:
		modulate.a = 0.35 if int(_t * 20.0) % 2 == 0 else 1.0
	elif dashing:
		modulate.a = 0.4
	else:
		modulate.a = 1.0
	queue_redraw()


func _draw() -> void:
	if dead:
		rotation = PI / 2.0
	# 그림자
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.35))

	var anim: Array = ANIM_IDLE
	if dashing:
		anim = ANIM_DASH
	elif moving:
		anim = ANIM_RUN
	var frame := int(_t * float(anim[2])) % int(anim[1])
	var row := int(anim[0]) + (RED_ROW_OFFSET if ambush else 0)
	var src := Rect2(Vector2(frame, row) * FRAME, FRAME)
	draw_set_transform(Vector2(0, 13), 0.0, Vector2.ONE * PIXEL)
	draw_texture_rect_region(SHEET, Rect2(-FOOT, FRAME), src)
	if ambush and not stealthed:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2(1, -17), 6.0 + sin(_t * 12.0), Color(1.0, 0.2, 0.15, 0.18))
