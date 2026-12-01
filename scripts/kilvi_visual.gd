extends Node2D
## 킬비 애니메이션 스프라이트. art/kilvi_anim.png (tools/kilvi_anim_sheet.py로 만든다)를 그린다.
## 시트는 동작마다 한 줄, 칸 하나가 CELL 크기이고 칸 안의 FOOT 높이에 발끝이 온다.
## 오른쪽을 보는 모습이고, 왼쪽은 player.gd에서 scale.x = -1 로 뒤집는다.

const TEX := preload("res://art/kilvi_anim.png")
const CELL := Vector2(160, 160)
const FOOT := 150.0
## 원본 그림이 커서 줄여 그린다. 플레이어(scale 1.4)일 때 키가 예전 도트 킬비와 비슷하다.
const DRAW_SCALE := 0.46
## 시트 줄 순서와 같아야 한다: [줄, 프레임 수, 초당 프레임, 반복]
const ANIMS := {
	"idle": [0, 7, 8.0, true],
	"move": [1, 7, 12.0, true],
	"run": [2, 7, 16.0, true],
	"hurt": [3, 3, 14.0, false],
	"die": [4, 9, 10.0, false],
	"special": [5, 8, 16.0, false],
}

var moving := false
var running := false ## 분신처럼 늘 달리는 모습
var dashing := false
var invulnerable := false
var dead := false
var stealthed := false
var ambush := false
var base_scale := 1.0

var _t := 0.0
var _anim := "idle"
var _anim_t := 0.0
var _oneshot := "" ## 피격·인술처럼 한 번만 보여주는 동작
var _oneshot_left := 0.0


func _ready() -> void:
	_anim = _pick_anim() # 잔상처럼 _process를 끈 채로 그릴 때도 상태에 맞는 동작으로


func _init() -> void:
	# 원본이 매끈한 그림이라 줄여 그릴 때 부드럽게 거른다 (프로젝트 기본은 도트용 nearest)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


## 맞았을 때 잠깐 움찔
func play_hurt() -> void:
	_play_once("hurt")


## 인술을 쓸 때 손짓
func play_special() -> void:
	_play_once("special")


func _play_once(anim: String) -> void:
	if dead:
		return
	_oneshot = anim
	_oneshot_left = ANIMS[anim][1] / ANIMS[anim][2]


func _process(delta: float) -> void:
	_t += delta
	_oneshot_left -= delta
	if _oneshot_left <= 0.0:
		_oneshot = ""
	var want := _pick_anim()
	if want != _anim:
		_anim = want
		_anim_t = 0.0
	else:
		_anim_t += delta
	if dead:
		# 게임오버 메뉴가 트리를 멈춰도 쓰러지는 모습은 끝까지 보여준다
		process_mode = Node.PROCESS_MODE_ALWAYS
	if stealthed:
		modulate = Color(0.5, 0.5, 0.7, 0.3)
		queue_redraw()
		return
	modulate = Color.WHITE
	if invulnerable and not dead:
		modulate.a = 0.35 if int(_t * 20.0) % 2 == 0 else 1.0
	elif dashing:
		modulate.a = 0.55
	else:
		modulate.a = 1.0
	queue_redraw()


func _pick_anim() -> String:
	if dead:
		return "die"
	if _oneshot != "":
		return _oneshot
	if dashing or running:
		return "run"
	if moving:
		return "move"
	return "idle"


func _frame() -> int:
	var a: Array = ANIMS[_anim]
	var f := int(_anim_t * a[2])
	return clampi(f, 0, a[1] - 1) if not a[3] else f % a[1]


func _draw() -> void:
	# 그림자 (쓰러지면 옆으로 넓게)
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.6 if dead else 1.0, 0.35))
	draw_circle(Vector2.ZERO, 8.0, Color(0, 0, 0, 0.35))

	var a: Array = ANIMS[_anim]
	var src := Rect2(Vector2(_frame() * CELL.x, a[0] * CELL.y), CELL)
	draw_set_transform(Vector2(0, 15), 0.0, Vector2.ONE * DRAW_SCALE)
	draw_texture_rect_region(TEX, Rect2(Vector2(-CELL.x / 2.0, -FOOT), CELL), src)
	if ambush and not stealthed:
		# 기습 준비: 눈가에 붉은 기운
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2(3, -14), 8.0 + sin(_t * 12.0), Color(1.0, 0.2, 0.15, 0.22))
