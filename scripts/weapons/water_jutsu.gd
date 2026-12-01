extends Weapon
## 인술 · 수둔: 적을 끝까지 따라가는 물 유도탄. 맞은 적은 느려지고 젖는다.
## 매 레벨: 유도탄 +1, 크기 +10%, 피해 증가, 쿨타임 감소

const WaterBolt := preload("res://scripts/weapons/water_bolt.gd")
const TidalWave := preload("res://scripts/effects/tidal_wave.gd")


func get_cooldown() -> float:
	return maxf(0.6, tech("water", "cooldown"))


func _count() -> int:
	return lv_count()


func fire() -> void:
	# 가까운 적부터 서로 다른 적을 노린다
	var targets := []
	var all := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.dead)
	all.sort_custom(func(a, b): return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	# 한 적에게 한 발만: 적이 유도탄 수보다 적으면 남는 유도탄은 쏘지 않는다
	# (보스 1:1 결투에서 8발이 전부 보스 한 마리에 몰리지 않게. 뇌둔과 같은 규칙)
	for i in mini(_count(), all.size()):
		var b := WaterBolt.new()
		b.position = player.global_position
		b.target = all[i]
		b.velocity = Vector2.from_angle(randf() * TAU) * GameData.TECH.water.speed
		b.damage = tech("water", "damage") * player.might
		b.wet_time = GameData.TECH.water.wet_time * player.duration
		b.slow_time = GameData.TECH.water.slow_time * player.duration
		b.splash_radius = GameData.TECH.water.splash * player.area * lv_size() * player.ninja_area() * (1.5 if level >= 4 else 1.0)
		b.scale = Vector2.ONE * lv_size()
		player.world.add_child(b)
	# 8레벨: 쏠 때마다 킬비 둘레로 파도가 퍼진다
	if level >= 8:
		var w: Node2D = TidalWave.new()
		w.position = player.global_position
		w.max_radius = 130.0 * player.area * player.ninja_area()
		w.damage = tech("water", "damage") * player.might * 1.5
		w.wet_time = GameData.TECH.water.wet_time * player.duration
		player.world.add_child(w)
