extends Node2D
## 쓰러진 적이 바닥에 남기는 잉크 얼룩. 한 번 그리고 천천히 사라진다 (매 프레임 다시 그리지 않음).
## 동시에 남는 수는 GameData.JUICE.max_splats까지.

const LIFE := 1.6

var color := Color.WHITE
var dir := Vector2.RIGHT
var size := 1.0
var _t := 0.0
var _dots := []


func _ready() -> void:
	z_index = -1 # 캐릭터 아래, 바닥 위
	Juice.splats_alive += 1
	# 가운데 큰 얼룩 + 맞은 방향으로 이어지는 작은 얼룩들
	_dots.append([Vector2.ZERO, randf_range(4.0, 6.0) * size])
	for i in 6:
		var d := dir.rotated(randf_range(-0.6, 0.6))
		_dots.append([d * randf_range(6.0, 26.0) * size, randf_range(1.0, 3.0) * size])
	var c := color.darkened(0.35)
	c.a = 0.75
	modulate = Color.WHITE
	self_modulate = c


func _exit_tree() -> void:
	Juice.splats_alive -= 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
		return
	# 그림은 그대로 두고 투명도만 바꾼다 (가볍게)
	modulate.a = 1.0 - maxf(_t - LIFE * 0.5, 0.0) / (LIFE * 0.5)


func _draw() -> void:
	for d in _dots:
		draw_circle(d[0], d[1], Color.WHITE)
