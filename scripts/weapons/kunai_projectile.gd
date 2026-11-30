extends Area2D
## 날아가는 쿠나이 한 자루.

var velocity := Vector2.RIGHT * 300.0
var damage := 5.0
var pierce := 1
var life := 1.2
var crit := false
var size := 1.0 # 공격 범위(검은 털)에 따라 커진다. 맞는 범위도 같이 커진다.
var heavy := false # 관통 쿠나이: 더 길고 푸른 빛 꼬리
var meteor := false # 유성 쿠나이(관통 쿠나이 진화): 꿰뚫을 때마다 피해 +10%, 끝에서 한 번 되돌아온다
var _returned := false
var _life0 := -1.0
## 조합 (던질 때 무기가 켠다)
var smoke_crit := false # 연막 저격: 연기 속 적에게 피해 2배
var mark_hunt := false  # 표식 사냥: 표식이 이미 있는 적에게 표식 +1 더
var fuse_light := false # 도화선: 지나가며 박힌 기폭수리검을 바로 터뜨린다
const SMOKE_CRIT_MULT := 2.0
var _spent := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	shape.shape = circle
	add_child(shape)
	rotation = velocity.angle()
	scale = Vector2.ONE * size
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	position += velocity * delta
	if fuse_light:
		for b in get_tree().get_nodes_in_group("stuck_bombs"):
			if b.global_position.distance_to(global_position) < 12.0 * size:
				b.detonate()
	if _life0 < 0.0:
		_life0 = life
	life -= delta
	if life <= 0.0:
		if meteor and not _returned:
			_returned = true
			velocity = -velocity
			rotation = velocity.angle()
			life = _life0
			return
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _spent:
		return
	var enemy := area as Enemy
	if enemy == null or enemy.dead:
		return
	var had_mark: bool = enemy.marks > 0
	var dmg := damage
	if smoke_crit and enemy.smoked_left > 0.0:
		dmg *= SMOKE_CRIT_MULT
		SmokeSnipeFx.spawn(get_parent(), enemy.global_position)
	enemy.take_damage(dmg, velocity.normalized() * 60.0)
	if meteor:
		damage *= 1.1
	if not enemy.dead:
		enemy.add_mark()
		if mark_hunt and had_mark and not enemy.dead:
			enemy.add_mark()
	# 연막 저격장: 연기 속 적을 꿰뚫을 때는 관통 횟수가 줄지 않는다
	if enemy.smoked_left <= 0.0:
		pierce -= 1
	if pierce <= 0:
		_spent = true
		queue_free()


func _draw() -> void:
	if heavy:
		if meteor:
			draw_line(Vector2(-34, 0), Vector2(-6, 0), Color(1.0, 0.6, 0.2, 0.5), 4.0)
		draw_line(Vector2(-22, 0), Vector2(-6, 0), Color(0.55, 0.8, 1.0, 0.45), 3.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(10, 0), Vector2(0, -2.6), Vector2(-3, 0), Vector2(0, 2.6)]), Color(0.92, 0.95, 1.0))
		draw_line(Vector2(-3, 0), Vector2(-8, 0), Color(0.2, 0.2, 0.22), 2.5)
		draw_arc(Vector2(-10, 0), 2.4, 0, TAU, 8, Color(0.55, 0.8, 1.0), 1.2)
		return
	if crit:
		# 기습 치명타: 붉은 잔상
		draw_line(Vector2(-18, 0), Vector2(-4, 0), Color(1.0, 0.2, 0.15, 0.6), 3.0)
	# 칼날
	var blade := Color(1.0, 0.35, 0.3) if crit else Color(0.85, 0.87, 0.92)
	draw_colored_polygon(PackedVector2Array([
		Vector2(7, 0), Vector2(0, -2), Vector2(-2, 0), Vector2(0, 2)]), blade)
	# 손잡이와 고리
	draw_line(Vector2(-2, 0), Vector2(-6, 0), Color(0.2, 0.2, 0.22), 2.0)
	draw_arc(Vector2(-8, 0), 2.0, 0, TAU, 8, Color(0.85, 0.87, 0.92), 1.0)
