extends Node2D
## 풍둔 회오리. velocity로 life초 나아가며 radius*pull 안의 적을 가운데로 끌어당기고(보스 제외),
## radius 안의 적에게 tick초마다 피해. 수명이 끝나면 radius*1.5 범위로 터진다(피해 3배).
## burning(불회오리): 맞은 적이 불탄다. storm(뇌운): 0.5초마다 회오리 안 적 하나에 번개.

const Explosion := preload("res://scripts/effects/explosion.gd")
const Strike := preload("res://scripts/effects/lightning_strike.gd")

var velocity := Vector2.RIGHT * 70.0
var radius := 22.0
var damage := 5.0
var life := 2.4
var burning := false
var burn_dps := 4.0
var storm := false
var storm_damage := 12.0
var _t := 0.0
var _tick := 0.0
var _storm_t := 0.3


func _ready() -> void:
	z_index = 3


func _process(delta: float) -> void:
	_t += delta
	position += velocity * delta
	var t: Dictionary = GameData.TECH.wind
	var pull_r := radius * float(t.pull)
	_tick -= delta
	var tick_now := _tick <= 0.0
	if tick_now:
		_tick = float(t.tick)
	var inside: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := global_position - enemy.global_position
		var d := to.length()
		if d > pull_r + enemy.radius:
			continue
		if not enemy.is_boss and d > 4.0:
			# 가운데로 빨려 들어가며 조금 돈다
			var swirl := to.normalized().orthogonal() * 0.6
			enemy.global_position += (to.normalized() + swirl).normalized() * float(t.pull_force) * delta * (1.0 if d > radius else 0.5)
		if d <= radius + enemy.radius:
			inside.append(enemy)
			if tick_now:
				enemy.take_damage(damage)
				if burning and not enemy.dead:
					enemy.apply_burn(2.0, burn_dps)
	if storm and not inside.is_empty():
		_storm_t -= delta
		if _storm_t <= 0.0:
			_storm_t = 0.5
			var s := Strike.new()
			var target: Enemy = inside[randi() % inside.size()]
			s.target = target
			s.position = target.global_position
			s.damage = storm_damage
			s.radius = radius * 0.8
			get_parent().add_child(s)
	queue_redraw()
	if _t >= life:
		_explode()


func _explode() -> void:
	var r := radius * 1.5
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var to := enemy.global_position - global_position
		if to.length() <= r + enemy.radius:
			enemy.take_damage(damage * 3.0, to.normalized() * 160.0)
			if burning and not enemy.dead:
				enemy.apply_burn(3.0, burn_dps)
	var fx: Node2D = Explosion.new()
	fx.position = global_position
	fx.radius = r
	fx.color = Color(1.0, 0.5, 0.15) if burning else Color(0.75, 0.95, 0.85)
	get_parent().add_child(fx)
	queue_free()


func _draw() -> void:
	# 위로 갈수록 넓어지는 회오리: 타원 고리 여러 겹이 돈다
	var base := Color(1.0, 0.55, 0.2) if burning else Color(0.8, 0.95, 0.9)
	if storm:
		base = base.lerp(Color(0.75, 0.8, 1.0), 0.4)
	var fade := minf(1.0, (life - _t) * 3.0)
	draw_circle(Vector2.ZERO, radius, Color(base, 0.12 * fade))
	for i in 6:
		var k := float(i) / 5.0
		var y := radius * 0.5 - k * radius * 1.9
		var w := radius * (0.35 + k * 0.75)
		var ph := _t * 14.0 + i * 1.1
		var cx := sin(ph) * radius * 0.12
		var pts := PackedVector2Array()
		for j in 13:
			var a := TAU * j / 12.0 + ph
			pts.append(Vector2(cx + cos(a) * w, y + sin(a) * w * 0.28))
		draw_polyline(pts, Color(base, (0.75 - k * 0.3) * fade), 1.5)
	# 흩날리는 잎
	for i in 4:
		var a := _t * 9.0 + TAU * i / 4.0
		draw_circle(Vector2(cos(a) * radius * 0.9, -radius * 0.4 + sin(a) * radius * 0.25), 1.5, Color(base.darkened(0.2), fade))
