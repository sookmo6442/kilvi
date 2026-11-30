extends Weapon
## 기폭수리검: 아무 방향으로 날아가며 적을 꿰뚫고(관통 수만큼 지나가며 약한 피해), 그다음 적에게 박혀 2초 뒤 폭발한다.
## 매 레벨: 개수 +1, 폭발·수리검 크기 +10%, 폭발 피해 증가, 쿨타임 감소

const BombProjectile := preload("res://scripts/weapons/bomb_shuriken_projectile.gd")

const FUSE_TIME := 2.0


func get_cooldown() -> float:
	return 1.8 * (1.0 - 0.03 * (level - 1))


func _count() -> int:
	return lv_count() + player.extra_projectiles


func explosion_damage() -> float:
	return (14.0 + 7.0 * (level - 1)) * player.might


func explosion_radius() -> float:
	return 30.0 * player.area * lv_size()


func fire() -> void:
	var n := _count()
	var base := randf() * TAU
	for i in n:
		var p := BombProjectile.new()
		p.position = player.global_position
		# 아무 방향이지만 여러 개면 서로 겹치지 않게 벌린다
		var ang := base + TAU * i / n + randf_range(-0.4, 0.4)
		p.velocity = Vector2.from_angle(ang) * 200.0
		p.life = 1.4 * player.duration
		p.fuse = FUSE_TIME
		p.damage = explosion_damage()
		p.blast_radius = explosion_radius()
		p.size = lv_size() * player.area_visual()
		p.pass_through = 1 + player.secret_pierce()
		p.chain = evolved # 연쇄 폭뢰
		player.world.add_child(p)
