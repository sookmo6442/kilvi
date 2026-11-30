extends Weapon
## 비술 · 관통 쿠나이: 바라보는 방향으로 큰 쿠나이를 던진다. 모든 적을 꿰뚫고 멀리 날아간다.
## 매 레벨: 개수 +1(부채꼴로 벌어짐), 크기 +10%, 피해 증가, 쿨타임 감소

const KunaiProjectile := preload("res://scripts/weapons/kunai_projectile.gd")


func get_cooldown() -> float:
	return maxf(0.6, tech("pierce", "cooldown"))


func can_fire() -> bool:
	return not player.is_stealthed()


func fire() -> void:
	var n := lv_count() + player.extra_projectiles
	var aim := player.facing.angle()
	for i in n:
		var p := KunaiProjectile.new()
		p.position = player.global_position
		var spread := (i - (n - 1) / 2.0) * GameData.TECH.pierce.spread
		p.velocity = Vector2.from_angle(aim + spread) * GameData.TECH.pierce.speed
		p.damage = tech("pierce", "damage") * player.might
		p.pierce = 9999 # 전부 꿰뚫는다
		p.life = GameData.TECH.pierce.life * player.duration
		p.size = GameData.TECH.pierce.size * player.area_visual() * lv_size()
		p.heavy = true
		p.meteor = evolved # 유성 쿠나이
		if evolved:
			p.size *= 1.3
		p.mark_hunt = player.has_combo("kunai", "pierce")
		p.fuse_light = player.has_combo("pierce", "bomb")
		player.world.add_child(p)
