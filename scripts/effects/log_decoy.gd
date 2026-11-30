extends Node2D
## 통나무 둔갑으로 남는 통나무. 2초 동안 적을 끌어모았다가 터진다.

var player: Player
var level := 1 # 통나무 둔갑 단계
var _blast: float = GameData.LOG.blast_radius
var _life: float = GameData.LOG.life


func _ready() -> void:
	z_index = 0
	var mults: Array = GameData.LOG.radius_mult
	_blast = GameData.LOG.blast_radius * float(mults[clampi(level, 0, mults.size() - 1)])


func _process(delta: float) -> void:
	_life -= delta
	queue_redraw()
	if _life <= 0.0:
		_explode()


func _explode() -> void:
	var dmg := 20.0 * (player.might if player else 1.0) * (1.5 if level >= 3 else 1.0) * (2.0 if level >= 4 else 1.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to: Vector2 = enemy.global_position - global_position
		if to.length() < _blast:
			enemy.take_damage(dmg, to.normalized() * 200.0)
			if level >= 3 and not enemy.dead:
				enemy.apply_burn(3.0, 6.0)
	# 폭발 범위가 단계마다 커지는 게 보이도록 모든 단계에서 폭발 효과를 그린다
	var fx: Node2D = preload("res://scripts/effects/explosion.gd").new()
	fx.position = position
	fx.radius = _blast
	fx.color = Color(1.0, 0.5, 0.15) if level >= 3 else Color(0.85, 0.7, 0.45)
	get_parent().add_child(fx)
	if level >= 4:
		# 거대 통나무가 떨어져 한 번 더 쿵
		var giant: Node2D = preload("res://scripts/effects/giant_log.gd").new()
		giant.position = position
		giant.damage = dmg * 1.5
		giant.radius = _blast * 1.3
		get_parent().add_child(giant)
	var puff := preload("res://scripts/effects/smoke_puff.gd").new()
	puff.position = position
	puff.scale = Vector2.ONE * 2.5
	get_parent().add_child(puff)
	queue_free()


func _draw() -> void:
	# 흔들리는 통나무 (끝날수록 빨리 흔들린다)
	var shake := sin(_life * (30.0 - _life * 10.0)) * (1.5 - _life * 0.5)
	draw_set_transform(Vector2(shake, 0), 0.0, Vector2.ONE)
	draw_circle(Vector2(0, 10), 9.0, Color(0, 0, 0, 0.3))
	draw_rect(Rect2(-6, -12, 12, 22), Color(0.5, 0.33, 0.18))
	draw_rect(Rect2(-6, -12, 3, 22), Color(0.4, 0.25, 0.13))
	draw_circle(Vector2(0, -12), 6.0, Color(0.72, 0.55, 0.35))
	draw_arc(Vector2(0, -12), 3.5, 0, TAU, 12, Color(0.5, 0.33, 0.18), 1.0)
	draw_line(Vector2(6, -2), Vector2(10, -6), Color(0.4, 0.25, 0.13), 2.0)
	# 터지기 직전 범위 표시
	if _life < 0.6:
		draw_arc(Vector2.ZERO, _blast, 0, TAU, 32, Color(1.0, 0.62, 0.1, 0.5 * (1.0 - _life / 0.6)), 1.0)
