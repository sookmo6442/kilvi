extends Area2D
## 날아가는 기폭수리검. 적에게 박히면 그 적을 따라다니다 fuse초 뒤 폭발한다.
## 박힌 적이 먼저 죽으면 그 자리에서 터진다. 꿰뚫기만 하고 박히지 못하면 날아간 끝에서 터지고, 아무것도 못 맞히면 사라진다.

const Explosion := preload("res://scripts/effects/explosion.gd")

var velocity := Vector2.RIGHT * 200.0
var life := 1.4
var fuse := 2.0
var damage := 14.0
var blast_radius := 30.0
var size := 1.0
var pass_through := 1 # 박히기 전에 꿰뚫고 지나가는 적 수. 지나갈 때 폭발 피해의 PASS_DAMAGE배
const PASS_DAMAGE := 0.3
const BurstChain := preload("res://scripts/effects/burst_chain.gd")
var chain := false # 연쇄 폭뢰(진화): 폭발 둘레에 작은 폭발 셋이 잇따라
var _passed := {}
var _pass_used := 0

var _stuck_to: Enemy = null
var _stuck := false
var _offset := Vector2.ZERO
var _fuse_left := 0.0
var _spin := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	scale = Vector2.ONE * size
	z_index = 2
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if not _stuck:
		_spin += 18.0 * delta
		position += velocity * delta
		life -= delta
		if life <= 0.0:
			# 적을 꿰뚫고 지나갔으면 날아간 끝에서 터진다
			if _passed.size() > 0:
				_explode()
			else:
				queue_free()
		queue_redraw()
		return
	if _stuck_to != null and is_instance_valid(_stuck_to) and not _stuck_to.dead:
		global_position = _stuck_to.global_position + _offset
	_fuse_left -= delta
	queue_redraw()
	if _fuse_left <= 0.0:
		_explode()


func _on_area_entered(area: Area2D) -> void:
	if _stuck:
		return
	var enemy := area as Enemy
	if enemy == null or enemy.dead or _passed.has(enemy.get_instance_id()):
		return
	# 연막 저격장: 연기 속 적은 꿰뚫어도 횟수를 쓰지 않는다
	if _pass_used < pass_through or enemy.smoked_left > 0.0:
		_passed[enemy.get_instance_id()] = true
		if enemy.smoked_left <= 0.0:
			_pass_used += 1
		enemy.take_damage(damage * PASS_DAMAGE, velocity.normalized() * 40.0)
		return
	_stuck = true
	add_to_group("stuck_bombs")
	_stuck_to = enemy
	_fuse_left = fuse
	_offset = (global_position - enemy.global_position).limit_length(enemy.radius * 0.6)
	set_deferred("monitoring", false)


## 도화선: 관통 쿠나이가 꿰뚫으면 바로 터진다
func detonate() -> void:
	if _stuck and not is_queued_for_deletion():
		_fuse_left = 0.0
		remove_from_group("stuck_bombs")
		_explode()


var _exploded := false

func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	remove_from_group("stuck_bombs")
	var center := global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - center
		if to.length() <= blast_radius + enemy.radius:
			enemy.take_damage(damage, to.normalized() * 90.0)
	var fx := Explosion.new()
	fx.position = center
	fx.radius = blast_radius
	get_parent().add_child(fx)
	if chain:
		var c: Node2D = BurstChain.new()
		c.damage = damage * 0.5
		var base := randf() * TAU
		for i in 3:
			c.points.append(center + Vector2.from_angle(base + TAU * i / 3.0) * blast_radius * 1.1)
			c.delays.append(0.12 + 0.1 * i)
			c.radii.append(blast_radius * 0.6)
		get_parent().add_child.call_deferred(c)
	queue_free()


func _draw() -> void:
	# 네 날 수리검 + 가운데 기폭 부적
	var steel := Color(0.85, 0.87, 0.92)
	var rot := _spin if not _stuck else 0.6
	for k in 4:
		var a := rot + TAU * k / 4.0
		var tip := Vector2.from_angle(a) * 6.0
		var side := Vector2.from_angle(a + PI / 2.0) * 1.8
		draw_colored_polygon(PackedVector2Array([tip, side, -side * 0.2, -side]), steel)
	var core := UiStyle.ORANGE
	if _stuck:
		# 터지기 직전일수록 빠르게 깜빡인다
		var rate := 4.0 + (1.0 - _fuse_left / fuse) * 14.0
		if fmod(_fuse_left * rate, 1.0) < 0.5:
			core = Color(1.0, 0.2, 0.15)
		# 폭발 범위 미리보기
		draw_arc(Vector2.ZERO, blast_radius / size, 0, TAU, 32,
			Color(1.0, 0.4, 0.15, 0.25 + 0.35 * (1.0 - _fuse_left / fuse)), 1.0)
	draw_circle(Vector2.ZERO, 2.0, core)
