extends Weapon
## 인술 · 풍둔: 바라보는 방향으로 회오리를 날린다. 천천히 나아가며 주변 적을 빨아들이고, 끝에서 터진다.
## 1~3레벨 회오리 1개, 4~7레벨 2개(부채꼴), 8레벨은 둘이 합쳐진 거대 회오리 1개.
## 불회오리(풍+화): 빨려든 적이 불탄다. 뇌운(풍+뇌): 회오리 안 적에게 번개가 떨어진다.
## 매 레벨: 크기 +10%, 피해 증가, 쿨타임 감소

const Tornado := preload("res://scripts/effects/tornado.gd")


func get_cooldown() -> float:
	return maxf(1.6, tech("wind", "cooldown"))


func fire() -> void:
	var t: Dictionary = GameData.TECH.wind
	var aim := player.facing.angle()
	var giant := level >= 8
	var n := 1 if (level < 4 or giant) else 2
	for i in n:
		var tw: Node2D = Tornado.new()
		var spread := 0.0 if n == 1 else (-0.35 if i == 0 else 0.35)
		tw.position = player.global_position
		tw.velocity = Vector2.from_angle(aim + spread) * float(t.speed)
		tw.radius = float(t.radius) * player.area * lv_size() * player.ninja_area() * (1.7 if giant else 1.0)
		tw.damage = tech("wind", "damage") * player.might * (2.0 if giant else 1.0)
		tw.life = float(t.life) * player.duration
		tw.burning = player.has_combo("wind", "fire")
		if tw.burning:
			tw.burn_dps = tech("fire", "burn_dps") * player.might if player.weapon_level("fire") > 0 else 4.0
		tw.storm = player.has_combo("wind", "thunder")
		if tw.storm:
			tw.storm_damage = player.weapons["thunder"].tech("thunder", "damage") * player.might * 0.6
		player.world.add_child(tw)
