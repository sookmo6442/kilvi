extends Area2D
## 귀환 표창 한 장. 킬비에게서 dir 쪽으로 reach만큼 날아갔다가(느려지며) 킬비에게 되돌아온다.
## 갈 때·올 때 각각 같은 적은 한 번만 맞힌다(관통 무한). 킬비에게 닿으면 사라진다.

const Kunai := preload("res://scripts/weapons/kunai_projectile.gd")

var player: Player
var dir := Vector2.RIGHT
var reach := 150.0
var time := 1.0 # 갔다 오는 데 걸리는 시간(대략)
var damage := 9.0
var size := 1.0
var evolved := false
var chain_bombs := false # 귀환 연쇄: 박힌 기폭수리검을 지나가면 바로 터뜨린다
var _t := 0.0
var _returning := false
var _hit := {}
var _spin := 0.0
var _out_from := Vector2.ZERO


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	z_index = 2
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 8.0
	shape.shape = circle
	add_child(shape)
	scale = Vector2.ONE * size
	_out_from = global_position
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	_t += delta
	_spin += 16.0 * delta
	var half := time * 0.5
	if not _returning:
		# 나갈 때: 빠르게 나가서 끝에서 멈칫 (ease-out)
		var k := minf(_t / half, 1.0)
		global_position = _out_from + dir * reach * (1.0 - (1.0 - k) * (1.0 - k))
		if k >= 1.0:
			_returning = true
			_hit.clear()
			if evolved:
				_scatter()
	elif player and is_instance_valid(player):
		# 돌아올 때: 킬비를 쫓아간다 (점점 빨라진다)
		var to := player.global_position - global_position
		var speed := reach / half * (1.0 + (_t - half) * 2.0)
		if to.length() < speed * delta + 8.0:
			queue_free()
			return
		global_position += to.normalized() * speed * delta
	else:
		queue_free()
		return
	if chain_bombs:
		for b in get_tree().get_nodes_in_group("stuck_bombs"):
			if b.global_position.distance_to(global_position) < 14.0 * size:
				b.detonate()
	# 이미 겹쳐 있는 적도 되돌아올 때 다시 맞도록 매 프레임 겹친 적을 본다
	for area in get_overlapping_areas():
		_on_area_entered(area)
	if _t > time * 4.0:
		queue_free()
	queue_redraw()


func _on_area_entered(area: Area2D) -> void:
	var enemy := area as Enemy
	if enemy == null or enemy.dead:
		return
	var id := enemy.get_instance_id()
	if _hit.has(id):
		return
	_hit[id] = true
	var push := (enemy.global_position - global_position).normalized() * 80.0
	enemy.take_damage(damage, push)


## 만월 표창: 되돌아서는 자리에서 작은 표창 여섯 장
func _scatter() -> void:
	for i in 6:
		var k := Kunai.new()
		k.velocity = Vector2.from_angle(_spin + TAU * i / 6.0) * 260.0
		k.damage = damage * 0.5
		k.pierce = 3
		k.life = 0.6
		k.global_position = global_position
		get_parent().add_child(k)


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var r := 8.0 if i % 2 == 0 else 3.0
		pts.append(Vector2.from_angle(_spin + TAU * i / 8.0) * r)
	var col := Color(1.0, 0.85, 0.35) if evolved else Color(0.8, 0.82, 0.88)
	draw_circle(Vector2.ZERO, 9.0, Color(col, 0.15))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, Color(0.15, 0.15, 0.18), 1.0)
	draw_circle(Vector2.ZERO, 1.6, Color(0.15, 0.15, 0.18))
