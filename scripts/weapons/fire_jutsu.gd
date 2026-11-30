extends Weapon
## 인술 · 화둔: 가장 가까운 적에게 불덩이를 쏜다 (적이 없으면 바라보는 방향). 맞으면 터지고, 폭발에 휘말린 적은 불탄다.
## 매 레벨: 불덩이 +1, 크기 +10%, 폭발·불탐 피해 증가, 쿨타임 감소

const Fireball := preload("res://scripts/weapons/fireball.gd")


func get_cooldown() -> float:
	return maxf(0.7, tech("fire", "cooldown"))


func _count() -> int:
	return lv_count()


func fire() -> void:
	var n := _count()
	var aim := player.facing.angle()
	var target := nearest_enemy(360.0)
	if target:
		aim = (target.global_position - player.global_position).angle()
	for i in n:
		var b := Fireball.new()
		b.position = player.global_position
		var spread := (i - (n - 1) / 2.0) * 0.22
		b.velocity = Vector2.from_angle(aim + spread) * GameData.TECH.fire.speed
		b.damage = tech("fire", "damage") * player.might
		b.blast_radius = tech("fire", "blast") * player.area * lv_size() * player.ninja_area()
		b.patch = level >= 4 # 4레벨: 터진 자리에 불길
		b.split = level >= 8 # 8레벨: 세 갈래로 나뉘어 또 터진다
		b.scale = Vector2.ONE * lv_size()
		b.burn_time = GameData.TECH.fire.burn_time * player.duration
		b.burn_dps = tech("fire", "burn_dps") * player.might
		b.life = 1.3 * player.duration
		player.world.add_child(b)
