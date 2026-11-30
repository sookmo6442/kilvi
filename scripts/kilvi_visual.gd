extends Node2D
## 킬비 도트 그림 한 장. art/kilvi.png (tools/kilvi_sprite.py로 만든다)을 그린다.
## 오른쪽을 보는 모습이고, 왼쪽은 player.gd에서 scale.x = -1 로 뒤집는다.

const TEX := preload("res://art/kilvi.png")
const SIZE := Vector2(32, 35) # 한 장 크기. 오른쪽 절반은 붉은 눈 버전
## 플레이어는 scale 1.4로 붙는다. 그때 도트 한 칸이 화면 2픽셀이 되도록 2/1.4로 그린다.
const PIXEL := 2.0 / 1.4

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

	# 걸을 때는 통통 튀고, 대시 중엔 앞으로 기운다
	var hop := -absf(sin(_t * 12.0)) * 1.5 if moving and not dashing else 0.0
	var tilt := 0.25 if dashing else 0.0
	var src := Rect2(Vector2(SIZE.x if ambush else 0.0, 0.0), SIZE)
	draw_set_transform(Vector2(0, 13 + hop), tilt, Vector2.ONE * PIXEL)
	draw_texture_rect_region(TEX, Rect2(Vector2(-SIZE.x / 2.0, -SIZE.y), SIZE), src)
	if ambush and not stealthed:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2(1, -14), 7.0 + sin(_t * 12.0), Color(1.0, 0.2, 0.15, 0.18))
