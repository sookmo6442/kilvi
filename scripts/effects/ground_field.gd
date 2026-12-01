extends Node2D
## 바닥에 잠깐 남는 장판. kind "fire"(화둔 4: 불길, 안의 적이 불탄다) / "spark"(뇌둔 4: 전기장, tick마다 피해).

var kind := "fire"
var radius := 24.0
var life := 1.5
var dps := 4.0 # fire: 불탐 초당 피해
var damage := 5.0 # spark: tick마다 피해
var tick := 0.3
var _t := 0.0
var _tick := 0.0


func _ready() -> void:
	z_index = -1


func _process(delta: float) -> void:
	_t += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = tick if kind == "spark" else 0.4
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as Enemy
			if enemy == null or enemy.dead:
				continue
			if enemy.global_position.distance_to(global_position) <= radius + enemy.radius:
				if kind == "fire":
					enemy.apply_burn(1.5, dps)
				elif Time.get_ticks_msec() - enemy.spark_hit_ms >= int(tick * 900.0):
					# 전기장이 여러 겹 겹쳐도 한 적은 한 tick에 한 번만 맞는다
					enemy.spark_hit_ms = Time.get_ticks_msec()
					enemy.take_damage(damage)
	queue_redraw()
	if _t >= life:
		queue_free()


func _draw() -> void:
	var fade := clampf((life - _t) / 0.4, 0.0, 1.0)
	if kind == "fire":
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.35, 0.05, 0.22 * fade))
		for i in 7:
			var a := TAU * i / 7.0 + i
			var p := Vector2.from_angle(a) * radius * (0.3 + 0.55 * fmod(i * 0.37, 1.0))
			var h := 4.0 + 3.0 * sin(_t * 18.0 + i)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, 0), p + Vector2(0, -h), p + Vector2(2.5, 0)]), Color(1.0, 0.55 + 0.05 * i, 0.1, 0.8 * fade))
	else:
		draw_circle(Vector2.ZERO, radius, Color(0.6, 0.7, 1.0, 0.15 * fade))
		draw_arc(Vector2.ZERO, radius, 0, TAU, 28, Color(0.75, 0.85, 1.0, 0.6 * fade), 1.0)
		# 지지직: 무작위 번개 선
		for i in 3:
			var a := randf() * TAU
			var p1 := Vector2.from_angle(a) * radius * randf()
			var p2 := p1 + Vector2.from_angle(randf() * TAU) * 7.0
			var p3 := p2 + Vector2.from_angle(randf() * TAU) * 6.0
			draw_polyline(PackedVector2Array([p1, p2, p3]), Color(0.9, 0.95, 1.0, 0.9 * fade), 1.0)
