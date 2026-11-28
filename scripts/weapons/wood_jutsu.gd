extends Weapon
## 인술 · 목둔: 킬비 근처 적 밑에서 덩굴이 솟아 닿은 적을 묶는다(제자리 고정). 덩굴 자국이 잠깐 남는다.
## 성장(수+목): 젖은 적 밑에서 솟은 덩굴은 더 크고 오래 묶는다.
## 들불(화+목): 화둔이 덩굴 자국이나 묶인 적에 닿으면 덩굴을 타고 불이 번진다(wildfire.gd).
## 매 레벨: 피해·묶는 시간 증가, 쿨타임 감소 / 3·5·7레벨: 덩굴 +1

const VineBurst := preload("res://scripts/effects/vine_burst.gd")
const REACH := 170.0


func get_cooldown() -> float:
	return maxf(0.9, tech("wood", "cooldown"))


func _count() -> int:
	return 2 + (1 if level >= 3 else 0) + (1 if level >= 5 else 0) + (1 if level >= 7 else 0)


func fire() -> void:
	var near := enemies_in_radius(player.global_position, REACH)
	if near.is_empty():
		return
	near.shuffle()
	# 젖은 적을 먼저 노린다(성장)
	near.sort_custom(func(a, b): return a.wet_left > 0.0 and b.wet_left <= 0.0)
	for i in mini(_count(), near.size()):
		var v: Node2D = VineBurst.new()
		v.position = near[i].global_position
		v.radius = tech("wood", "radius") * player.area
		v.damage = tech("wood", "damage") * player.might
		v.root_time = tech("wood", "root_time") * player.duration
		v.patch_time = GameData.TECH.wood.patch_time * player.duration
		player.world.add_child(v)
