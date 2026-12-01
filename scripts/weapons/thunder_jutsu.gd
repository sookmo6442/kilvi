extends Weapon
## 인술 · 뇌둔: 화면 안의 랜덤한 적에게 번개가 떨어진다(바닥 예고 후).
## 젖은 적이 화면에 있으면 그쪽을 먼저 노리고, 근처의 젖은 적에게도 연쇄로 튄다(감전).
## 매 레벨: 번개 +1, 크기 +10%, 피해 증가, 쿨타임 감소

const Strike := preload("res://scripts/effects/lightning_strike.gd")

const SCREEN_HALF := Vector2(480, 270)


func get_cooldown() -> float:
	return maxf(0.8, tech("thunder", "cooldown"))


func _count() -> int:
	return lv_count()


func fire() -> void:
	var on_screen := []
	var origin := player.global_position
	for e in get_tree().get_nodes_in_group("enemies"):
		var enemy := e as Enemy
		if enemy == null or enemy.dead:
			continue
		var d := (enemy.global_position - origin).abs()
		if d.x < SCREEN_HALF.x and d.y < SCREEN_HALF.y:
			on_screen.append(enemy)
	on_screen.shuffle()
	# 번개는 젖은 적에게 끌린다: 젖은 적을 먼저 노린다
	var wet := on_screen.filter(func(e): return e.wet_left > 0.0)
	var dry := on_screen.filter(func(e): return e.wet_left <= 0.0)
	on_screen = wet + dry
	var r: float = GameData.TECH.thunder.radius * player.area * lv_size() * player.ninja_area()
	var dmg := tech("thunder", "damage") * player.might
	for i in mini(_count(), on_screen.size()):
		_strike(on_screen[i], dmg, r, 0.0)
	# 8레벨: 번개가 비처럼 쏟아진다 (화면 안 적에게 8줄기 더, 조금씩 늦게)
	# 한 적에게는 한 줄기만: 적이 적을 때(보스 1:1 결투) 8줄기가 전부 보스 한 마리에 꽂히지 않게
	if level >= 8 and not on_screen.is_empty():
		var rain := on_screen.duplicate()
		rain.shuffle()
		for i in mini(8, rain.size()):
			_strike(rain[i], dmg * 0.5, r * 0.8, randf() * 0.6)


func _strike(target: Enemy, dmg: float, r: float, delay: float) -> void:
	var s := Strike.new()
	s.target = target
	s.position = target.global_position
	s.damage = dmg
	s.radius = r
	s.delay = delay
	s.field = level >= 4 # 4레벨: 떨어진 자리에 전기장
	player.world.add_child(s)
