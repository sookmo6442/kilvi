extends Weapon
## 인술 · 목둔: 킬비 근처 적 밑에서 덩굴이 솟아 닿은 적을 묶는다(제자리 고정). 덩굴 자국이 잠깐 남는다.
## 성장(수+목): 젖은 적 밑에서 솟은 덩굴은 더 크고 오래 묶는다.
## 들불(화+목): 화둔이 덩굴 자국이나 묶인 적에 닿으면 덩굴을 타고 불이 번진다(wildfire.gd).
## 매 레벨: 덩굴 +1, 크기 +10%, 피해·묶는 시간 증가, 쿨타임 감소

const VineBurst := preload("res://scripts/effects/vine_burst.gd")
const REACH := 170.0


func get_cooldown() -> float:
	return maxf(0.9, tech("wood", "cooldown"))


func _count() -> int:
	return lv_count(2)


func fire() -> void:
	var near := enemies_in_radius(player.global_position, REACH)
	if near.is_empty():
		return
	near.shuffle()
	# 젖은 적을 먼저 노린다(성장)
	near.sort_custom(func(a, b): return a.wet_left > 0.0 and b.wet_left <= 0.0)
	var r := tech("wood", "radius") * player.area * lv_size() * player.ninja_area()
	# 한 번 쓸 때 솟는 덩굴들은 같은 적을 한 번만 때린다(묶기는 그대로).
	# 4레벨 양옆 덩굴이 가운데 적과 겹쳐서 보스 한 마리를 세 번씩 때리던 문제
	var hit := {}
	for i in mini(_count(), near.size()):
		var at: Vector2 = near[i].global_position
		_vine(at, r, 1.0).hit_set = hit
		# 4레벨: 덩굴이 킬비→적 방향과 직각으로 세 곳에 줄지어 솟는다
		if level >= 4:
			var side := (at - player.global_position).normalized().orthogonal() * r * 1.6
			_vine(at + side, r * 0.8, 0.8).hit_set = hit
			_vine(at - side, r * 0.8, 0.8).hit_set = hit
	# 8레벨: 가장 가까운 적 밑에서 거대한 나무가 솟아 넓게 묶는다
	if level >= 8:
		var target := nearest_enemy(REACH)
		if target:
			var tree_v := _vine(target.global_position, r * 2.2, 2.0)
			tree_v.root_time *= 1.5
			tree_v.giant = true


func _vine(at: Vector2, r: float, dmg_mult: float) -> Node2D:
	var v: Node2D = VineBurst.new()
	v.position = at
	v.radius = r
	v.damage = tech("wood", "damage") * player.might * dmg_mult
	v.root_time = tech("wood", "root_time") * player.duration
	v.patch_time = GameData.TECH.wood.patch_time * player.duration
	player.world.add_child(v)
	return v
