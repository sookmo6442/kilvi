class_name Wildfire
## 들불(화+목): 화둔 폭발이 덩굴 자국이나 묶인 적에 닿으면 불이 번진다.
## - 폭발 범위에 걸린 덩굴 자국은 남은 시간 동안 타오르며 안의 적을 태운다.
## - 폭발에 맞은 묶인 적에서 시작해, 근처(SPREAD)의 묶인 적에게로 줄줄이 불이 옮겨붙는다.

const SPREAD := 70.0
const FLAME := preload("res://scripts/effects/explosion.gd")


static func ignite(tree: SceneTree, world: Node, center: Vector2, r: float, burn_time: float, burn_dps: float) -> void:
	for v in tree.get_nodes_in_group("vine_patches"):
		if v.is_patch() and v.global_position.distance_to(center) < r + v.radius:
			v.ignite(burn_dps * 1.5)
	# 묶인 적끼리 불이 번진다
	var rooted := []
	for e in tree.get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy and not enemy.dead and enemy.root_left > 0.0:
			rooted.append(enemy)
	if rooted.is_empty():
		return
	var lit := {}
	var queue := []
	for enemy in rooted:
		if enemy.global_position.distance_to(center) < r + enemy.radius:
			queue.append(enemy)
			lit[enemy.get_instance_id()] = true
	var spread := 0
	while not queue.is_empty() and spread < 40:
		var cur: Enemy = queue.pop_front()
		if not is_instance_valid(cur):
			continue
		cur.apply_burn(burn_time * 1.5, burn_dps * 1.5)
		for other in rooted:
			if lit.has(other.get_instance_id()) or not is_instance_valid(other):
				continue
			if other.global_position.distance_to(cur.global_position) < SPREAD:
				lit[other.get_instance_id()] = true
				queue.append(other)
				spread += 1
				# 옮겨붙는 불꽃 하나
				var fx: Node2D = FLAME.new()
				fx.position = other.global_position
				fx.radius = 12.0
				world.add_child(fx)
