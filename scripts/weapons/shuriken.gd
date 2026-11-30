extends Weapon
## 귀환 표창: 가까운 적 쪽으로 큰 표창을 던진다. 모든 적을 꿰뚫으며 날아갔다가 킬비에게 되돌아온다.
## 갈 때와 올 때 한 번씩, 같은 적을 두 번 맞힐 수 있다. 여러 장이면 첫 장은 적 쪽, 나머지는 둘레에 고르게.
## 매 레벨: 한 장 +1, 크기 +10%, 피해 증가, 쿨타임 감소
## 진화(만월 표창): 표창이 크게 자라고, 되돌아서는 자리에서 작은 표창 여섯 장을 사방에 뿌린다.

const Blade := preload("res://scripts/weapons/shuriken_blade.gd")


func get_cooldown() -> float:
	return maxf(0.8, tech("shuriken", "cooldown"))


func _damage() -> float:
	return tech("shuriken", "damage") * player.might * (1.5 if evolved else 1.0)


func can_fire() -> bool:
	return nearest_enemy(400.0) != null


func fire() -> void:
	var target := nearest_enemy(400.0)
	var base := player.facing.angle()
	if target:
		base = (target.global_position - player.global_position).angle()
	var n := lv_count() + player.extra_projectiles
	for i in n:
		var b := Blade.new()
		b.player = player
		b.dir = Vector2.from_angle(base + TAU * i / n)
		b.reach = tech("shuriken", "reach") * player.area * (1.2 if evolved else 1.0)
		b.time = tech("shuriken", "time")
		b.damage = _damage()
		b.size = player.area_visual() * lv_size() * (1.8 if evolved else 1.0)
		b.evolved = evolved
		b.chain_bombs = player.has_combo("shuriken", "bomb")
		b.global_position = player.global_position
		player.world.add_child(b)
