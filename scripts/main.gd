extends Node2D
## 게임 한 판을 관리한다: 스폰, 레벨업, 게임 오버, 일시정지.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const GemScript := preload("res://scripts/xp_gem.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const SkillSlot := preload("res://scripts/ui/skill_slot.gd")
const LevelUpScript := preload("res://scripts/ui/level_up_ui.gd")
const MenuScript := preload("res://scripts/ui/menu_panel.gd")
const BackgroundScript := preload("res://scripts/background.gd")
const PostFxScript := preload("res://scripts/ui/post_fx.gd")
const SlashScript := preload("res://scripts/effects/slash.gd")
const ChestScript := preload("res://scripts/treasure_chest.gd")
const BossScript := preload("res://scripts/boss.gd")
const MissionsScript := preload("res://scripts/missions.gd")
const SEP_CELL := 16.0
const RING_WAVES := [[35.0, "wisp"], [90.0, "wisp"], [180.0, "bat"], [300.0, "bat"], [540.0, "fox"], [840.0, "imp"], [1080.0, "ninja"]]

const BASE_SIZE := Vector2i(960, 540) # 게임 화면 해상도 (project.godot과 같게). Full HD = 2배

## 다시 하기를 눌러도 지난번 고른 스킬에 커서를 둔다
static var last_skill := "flash"

var world: Node2D
var player: Player
var hud: CanvasLayer
var level_up_ui: CanvasLayer
var menu: CanvasLayer
var post_fx: CanvasLayer

var time := 0.0
var kills := 0
var _spawn_acc := 0.0
var _ring_index := 0
var _boss_index := 0
var _boss: Boss = null
var _finished := false
var missions: Node
var _cam: Camera2D
## 보스 1:1 결투 중 (잡몹·시계·임무가 멈춘다)
var _duel := false


func _ready() -> void:
	randomize()
	Enemy.frozen_left = 0.0 # 다시 하기 때 남아 있지 않게
	Enemy.crit_chance = 0.0
	_setup_input()
	_fit_window()

	var bg := BackgroundScript.new()
	add_child(bg)

	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)

	player = PlayerScript.new()
	player.name = "Kilvi"
	player.world = world
	world.add_child(player)
	bg.target = player

	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 10.0
	player.add_child(cam)
	_cam = cam

	post_fx = PostFxScript.new()
	add_child(post_fx)
	hud = HudScript.new()
	add_child(hud)
	add_child(Sfx.new())
	add_child(Music.new())
	var juice := Juice.new()
	juice.cam = _cam
	juice.player = player
	juice.hud = hud
	add_child(juice)
	missions = MissionsScript.new()
	missions.main = self
	add_child(missions)
	level_up_ui = LevelUpScript.new()
	add_child(level_up_ui)
	menu = MenuScript.new()
	add_child(menu)

	player.xp_changed.connect(hud.set_xp)
	player.leveled_up.connect(_on_leveled_up)
	player.died.connect(_on_player_died)
	player.weapon_evolved.connect(_on_weapon_evolved)
	level_up_ui.chosen.connect(_on_upgrade_chosen)
	menu.button_pressed.connect(_on_menu_button)

	player.add_or_level_weapon("kunai")
	hud.set_xp(player.xp, player.xp_needed, player.level)
	_open_skill_select.call_deferred()


func _open_skill_select() -> void:
	var options := []
	var focus := 0
	for id in GameData.SKILLS:
		var d: Dictionary = GameData.SKILLS[id]
		if d.get("village", false):
			continue # 마을에서 배우는 스킬은 아직 안 나온다
		if id == last_skill:
			focus = options.size()
		options.append(_option("skill", id, d.name, "%s · 쿨타임 %d초" % [d.key, int(d.cooldown)], "%s\n쿨타임 %d초" % [d.desc, int(d.cooldown)], "", d.key))
	level_up_ui.open(options, "특수 스킬을 하나 고르세요", focus)


func _process(delta: float) -> void:
	if _finished or player.is_dead:
		return
	hud.set_skill(player.skill_cooldown_left, player.skill_cooldown())
	_update_duel_camera(delta)
	if _duel:
		_update_bosses() # 결투 중에는 시계·스폰·임무가 멈춘다
	else:
		time += delta
		hud.set_time(time)
		_update_spawns(delta)
		_update_bosses()
		missions.update(delta)
	if Enemy.frozen_left > 0.0:
		Enemy.frozen_left = maxf(Enemy.frozen_left - delta, 0.0)
		hud.set_tint(Color(0.35, 0.55, 1.0, 0.18 * minf(Enemy.frozen_left, 1.0)))


func _physics_process(_delta: float) -> void:
	_separate_enemies()


## 적끼리 겹치지 않게 살짝 밀어낸다. 격자로 나눠서 가까운 적끼리만 비교한다.
func _separate_enemies() -> void:
	var grid := {}
	var enemies := get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		var cell := Vector2i(floori(e.position.x / SEP_CELL), floori(e.position.y / SEP_CELL))
		if grid.has(cell):
			grid[cell].append(e)
		else:
			grid[cell] = [e]
	for e in enemies:
		var cell := Vector2i(floori(e.position.x / SEP_CELL), floori(e.position.y / SEP_CELL))
		var push := Vector2.ZERO
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var bucket = grid.get(cell + Vector2i(dx, dy))
				if bucket == null:
					continue
				for o in bucket:
					if o == e:
						continue
					var d: Vector2 = e.position - o.position
					var min_d: float = (e.radius * e.size_mult + o.radius * o.size_mult) * 0.8
					var l := d.length()
					if l < min_d:
						push += (d / l if l > 0.01 else Vector2.from_angle(randf() * TAU)) * (min_d - l)
		e.separation = push * 12.0


## 창 크기: 화면은 960×540을 정수배로 키워서 그린다(도트가 고르게 보이도록).
## 창으로 띄울 때보다 전체 화면이 더 큰 배수가 되면(1080p 모니터 = 2배) 전체 화면으로 시작한다.
## 아니면 모니터에 들어가는 가장 큰 배수 크기의 창으로 가운데에 띄운다. F11로 전환.
static var _window_fitted := false


func _fit_window() -> void:
	# 에디터 안 Game 탭에 끼워 넣어 실행하면 창 크기는 Game 탭이 정한다.
	# 끼워 넣은 창은 전체 화면이 안 돼서 경고가 뜨므로 건드리지 않는다.
	if _window_fitted or DisplayServer.get_name() == "headless" or _is_embedded():
		return
	_window_fitted = true
	var win := get_window()
	if win.mode != Window.MODE_WINDOWED:
		return
	var screen := DisplayServer.window_get_current_screen()
	var full := DisplayServer.screen_get_size(screen)
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var k_full := mini(full.x / BASE_SIZE.x, full.y / BASE_SIZE.y)
	var k_win := maxi(1, mini(usable.size.x / BASE_SIZE.x, (usable.size.y - 40) / BASE_SIZE.y))
	if k_full > k_win:
		win.mode = Window.MODE_FULLSCREEN
		return
	_set_windowed(k_win, usable)


static func _is_embedded() -> bool:
	return Engine.is_embedded_in_editor() or OS.get_cmdline_args().has("--embedded")


func _set_windowed(k: int, usable: Rect2i) -> void:
	var win := get_window()
	win.size = BASE_SIZE * k
	win.position = usable.position + (usable.size - win.size) / 2


func _toggle_fullscreen() -> void:
	if _is_embedded():
		return # 에디터 Game 탭 안에서는 전체 화면이 안 된다
	var win := get_window()
	if _is_fullscreen():
		win.mode = Window.MODE_WINDOWED
		var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		_set_windowed(maxi(1, mini(usable.size.x / BASE_SIZE.x, (usable.size.y - 40) / BASE_SIZE.y)), usable)
	else:
		win.mode = Window.MODE_FULLSCREEN


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		_toggle_fullscreen()
		if _menu_page == "settings":
			_open_settings()
		get_viewport().set_input_as_handled()
		return
	if GameData.CHEATS and event is InputEventKey and event.pressed and not event.echo:
		if _cheat_key(event.physical_keycode):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("pause") and not _finished and not level_up_ui.visible:
		if _menu_page == "settings":
			_open_pause() # 설정에서 ESC는 일시정지로 돌아간다
		elif menu.visible:
			menu.close()
			_menu_page = ""
		else:
			_open_pause()
		get_viewport().set_input_as_handled()


var _menu_page := "" # "pause" / "settings" / ""


## 테스트용 치트키. 처리했으면 true.
func _cheat_key(key: int) -> bool:
	if player == null or player.is_dead or _finished or menu.visible or level_up_ui.visible:
		return false
	match key:
		KEY_F1:
			player.cheat_god = not player.cheat_god
			hud.flash_message("치트: 무적 " + ("켬" if player.cheat_god else "끔"))
			hud.set_cheat_text("무적" if player.cheat_god else "")
		KEY_F2:
			player.xp = player.xp_needed
			player.add_xp(0)
			hud.flash_message("치트: 레벨업")
		KEY_F3:
			if _boss != null or _boss_index >= GameData.BOSSES.size():
				hud.flash_message("치트: 부를 보스가 없다")
			else:
				time = maxf(time, GameData.BOSSES[_boss_index].time)
		KEY_F4:
			time += 60.0
			hud.flash_message("치트: 1분 건너뛰기")
		KEY_F5:
			if player.skill_level >= GameData.SKILL_MAX_LEVEL:
				hud.flash_message("치트: 특수 스킬이 이미 최대")
			else:
				_upgrade_skill()
		KEY_F7:
			if _boss != null:
				hud.flash_message("치트: 이미 보스가 있다")
			else:
				for d in GameData.BOSSES:
					if d.id == "gumiho":
						_spawn_boss(d)
		KEY_F6:
			for e in get_tree().get_nodes_in_group("enemies"):
				if not (e is Boss) and not e.dead:
					e.take_damage(e.hp + 1.0)
			hud.flash_message("치트: 잡몹 처치")
		_:
			return false
	return true


func _open_pause() -> void:
	_menu_page = "pause"
	menu.open("일시정지", "", [["resume", "계속하기"], ["settings", "설정"], ["restart", "처음부터"], ["quit", "게임 종료"]], _status_rows(), _skill_sections(), _combo_rows())


## 설정창. 지금은 화면 모드만. 고른 쪽 앞에 ●.
func _open_settings() -> void:
	_menu_page = "settings"
	var full := _is_fullscreen()
	menu.open("설정", "화면 모드  (F11로도 전환)", [
		["mode_window", ("● " if not full else "○ ") + "창 모드"],
		["mode_full", ("● " if full else "○ ") + "전체 화면"],
		["parry_key", ("● " if not Player.parry_on_skill else "○ ") + "보스전 패링: 따로 (F / 마우스 오른쪽)"],
		["parry_skill", ("● " if Player.parry_on_skill else "○ ") + "보스전 패링: 특수 스킬 키 (Q)"],
		["shake_toggle", ("● " if Juice.shake_on else "○ ") + "화면 흔들림"],
		["back", "뒤로"]])


func _is_fullscreen() -> bool:
	var m := get_window().mode
	return m == Window.MODE_FULLSCREEN or m == Window.MODE_EXCLUSIVE_FULLSCREEN


# --- 일시정지 양옆 정보 -------------------------------------------------

func _pct(mult: float) -> String:
	var p := roundi((mult - 1.0) * 100.0)
	return "+%d%%" % p if p > 0 else "-"


## 줄어드는 배율: 0.88 → "-12%"
func _pct_down(mult: float) -> String:
	var p := roundi((1.0 - mult) * 100.0)
	return "-%d%%" % p if p > 0 else "-"


## 왼쪽: 레벨과 능력치
func _status_rows() -> Dictionary:
	var p := player
	return {"title": "상태", "rows": [
		["레벨", str(p.level)],
		[],
		["공격력", _pct(p.might)],
		["공격 범위", _pct(p.area)],
		["지속시간", _pct(p.duration)],
		["투사체", "+%d" % p.extra_projectiles if p.extra_projectiles > 0 else "-"],
		["비술 관통", "+%d" % p.secret_pierce() if p.secret_pierce() > 0 else "-"],
		["인술 범위", _pct(p.ninja_area())],
		["이동 속도", _pct(p.speed_mult)],
		["획득 범위", _pct(p.pickup_mult)],
		["대시 충전", str(p.max_dash_charges())],
	] + _extra_status_rows()}


## 새 패시브(당근 주머니·두꺼운 가죽·달빛 염주·네잎클로버) 능력치는 올랐을 때만 보인다 (상태 칸이 너무 길어지지 않게)
func _extra_status_rows() -> Array:
	var p := player
	var rows := []
	if p.passive_level("pouch") > 0:
		rows.append(["최대 체력", str(roundi(p.max_hp))])
	if p.damage_taken_mult < 1.0:
		rows.append(["받는 피해", _pct_down(p.damage_taken_mult)])
	if p.cooldown_mult < 1.0:
		rows.append(["쿨타임", _pct_down(p.cooldown_mult)])
	if p.xp_bonus > 1.0:
		rows.append(["경험치", _pct(p.xp_bonus)])
	if Enemy.crit_chance > 0.0:
		rows.append(["치명타", "%d%%" % roundi(Enemy.crit_chance * 100.0)])
	return rows


## 왼쪽 아래: 지금 켜진 조합 (두 기술을 모두 들었을 때)
func _combo_rows() -> Dictionary:
	var rows := []
	for c in GameData.COMBO_LIST:
		var a: String = c.pair[0]
		var b: String = c.pair[1]
		if player.weapon_level(a) > 0 and player.weapon_level(b) > 0:
			var school: String = GameData.WEAPONS[a].get("school", "")
			rows.append({"name": c.name, "desc": c.desc,
				"parts": c.parts,
				"color": GameData.SCHOOLS.get(school, UiStyle.CREAM)})
	return {"title": "조합  %d" % rows.size(), "rows": rows}


## 오른쪽: 특수 스킬, 기술, 패시브를 아이콘 칸으로. 칸 안 왼쪽 아래에 레벨.
func _skill_sections() -> Array:
	var p := player
	var cream := Color(0.95, 0.75, 0.6, 0.8)
	var sections := []
	if p.skill_id != "":
		var sk: Dictionary = GameData.SKILLS[p.skill_id]
		sections.append({"title": "특수 스킬", "tiles": [
			{"id": p.skill_id, "name": sk.name, "corner": "Lv.%d" % p.skill_level, "border": SkillSlot.level_color(p.skill_level)}]})
	var tiles := []
	for id in p.weapons:
		var w = p.weapons[id]
		var d: Dictionary = GameData.WEAPONS[id]
		var tname: String = d.name
		var corner := "Lv.%d" % w.level
		if w.evolved:
			tname = GameData.EVOLUTIONS[id].name
			corner = "진화"
		elif w.level >= d.max_level:
			corner = "MAX"
		tiles.append({"id": id, "name": tname, "corner": corner, "border": GameData.SCHOOLS.get(d.school, cream)})
	sections.append({"title": "기술  %d/%d" % [p.weapons.size(), GameData.MAX_WEAPONS], "tiles": tiles})
	tiles = []
	for id in p.passives:
		var d: Dictionary = GameData.PASSIVES[id]
		var lv: int = p.passives[id]
		tiles.append({"id": id, "name": d.name, "corner": "MAX" if lv >= d.max_level else "Lv.%d" % lv, "border": cream})
	sections.append({"title": "패시브  %d/%d" % [p.passives.size(), GameData.MAX_PASSIVES], "tiles": tiles})
	return sections


# --- 스폰 ---------------------------------------------------------------

func _update_spawns(delta: float) -> void:
	# 뱀서식: 최소 마릿수 아래로 떨어지면 바로 채우고, 그 위로는 간격마다 몇 마리씩 더 나온다.
	var wave: Array = GameData.WAVES[0]
	for row in GameData.WAVES:
		if time >= row[0]:
			wave = row
	var minimum: int = wave[1]
	var per_tick: int = wave[3]
	if _boss != null:
		minimum /= 2
		per_tick = maxi(per_tick / 2, 1)
	var alive := get_tree().get_nodes_in_group("enemies").size()
	var to_spawn := 0
	_spawn_acc += delta
	if _spawn_acc >= wave[2]:
		_spawn_acc -= wave[2]
		to_spawn += per_tick
	to_spawn = maxi(to_spawn, mini(minimum - alive, GameData.WAVE_FILL_PER_FRAME))
	to_spawn = mini(to_spawn, GameData.MAX_ENEMIES - alive)
	while to_spawn > 0:
		var id := _pick_enemy_type()
		var pos := _random_edge_position()
		var pack: int = GameData.ENEMIES[id].get("pack", 1)
		for k in pack:
			_spawn_enemy(id, pos + Vector2(randf_range(-14, 14), randf_range(-14, 14)))
		to_spawn -= pack

	# 포위 웨이브: 킬비를 둥글게 둘러싼다
	if _ring_index < RING_WAVES.size() and time >= RING_WAVES[_ring_index][0]:
		var id: String = RING_WAVES[_ring_index][1]
		_ring_index += 1
		hud.flash_message("포위당했다!")
		var n := 20 if time < 120.0 else 32 # 초반 포위는 조금 성기게
		for i in n:
			_spawn_enemy(id, player.global_position + Vector2.from_angle(TAU * i / float(n)) * 300.0)


func _pick_enemy_type() -> String:
	var weights: Dictionary = GameData.SPAWN_TABLE[0][1]
	for row in GameData.SPAWN_TABLE:
		if time >= row[0]:
			weights = row[1]
	var total := 0.0
	for k in weights:
		total += weights[k]
	var r := randf() * total
	for k in weights:
		r -= weights[k]
		if r <= 0.0:
			return k
	return "wisp"


## 잡몹 체력 배율: 2분마다 +1배, 10분 뒤로는 2.5분마다 +1배가 더 붙는다(후반에 레벨이 높아 너무 쉬워지지 않게)
func _hp_mult() -> float:
	return 1.0 + time / 120.0 + maxf(time - GameData.LATE_HP_START, 0.0) / GameData.LATE_HP_PER


## 보스가 졸개를 부를 때 쓴다.
func spawn_enemy_at(id: String, pos: Vector2) -> void:
	_spawn_enemy(id, pos)


# --- 보스 ---------------------------------------------------------------

func _update_bosses() -> void:
	if _boss != null:
		if is_instance_valid(_boss) and not _boss.dead:
			hud.set_boss(_boss.boss_name, _boss.hp, _boss.max_hp, _boss.marks, _boss.mark_limit, _boss.stagger_left > 0.0)
		return
	if _boss_index >= GameData.BOSSES.size():
		return
	var d: Dictionary = GameData.BOSSES[_boss_index]
	if time < d.time:
		return
	_boss_index += 1
	_spawn_boss(d)


func _spawn_boss(d: Dictionary) -> void:
	var b: Boss = BossScript.new()
	b.setup_boss(d, player, 1.0 + time / 600.0)
	var duel: bool = GameData.DUEL_BOSSES.has(d.id)
	# 화면 안, 킬비 옆쪽(위아래로 너무 멀지 않게)에 떨어진다
	var a := randf() * TAU
	b.position = player.global_position + Vector2(cos(a) * 170.0, sin(a) * 110.0)
	b.start_drop(BOSS_DROP_TIME)
	b.killed.connect(_on_enemy_killed)
	b.staggered.connect(_on_boss_staggered)
	b.landed.connect(_on_boss_landed)
	world.add_child(b)
	_boss = b
	hud.flash_message("위에서 무언가 떨어진다...!")
	Sfx.play("boss")
	Music.play_boss()
	Juice.shake(0.15)
	if duel:
		_start_duel(b)


const BOSS_DROP_TIME := 1.2 # 경고 그림자 시간. 낙하 자체는 마지막 0.1초 (boss.gd DROP_FALL)
const LandingDust := preload("res://scripts/effects/landing_dust.gd")


## 보스 착지: 쿵! 흙먼지, 땅 흔들림, 근처 잡몹과 킬비를 밀쳐낸다
func _on_boss_landed(b: Boss) -> void:
	Sfx.play("land")
	Juice.shake(0.9)
	_hitstop(0.12)
	post_fx.execution_flash(0.6)
	hud.flash_screen(Color(1.0, 0.95, 0.85, 0.25))
	hud.flash_message("%s 출현!" % b.boss_name)
	var dust: Node2D = LandingDust.new()
	dust.position = b.global_position + Vector2(0, b.radius * 0.9)
	world.add_child(dust)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e == b or e.dead:
			continue
		var to: Vector2 = e.global_position - b.global_position
		if to.length() < 110.0:
			e.take_damage(0.0, to.normalized() * 320.0)
	var to_p := player.global_position - b.global_position
	if to_p.length() < 60.0:
		player.position += to_p.normalized() * (60.0 - to_p.length())


# --- 보스 1:1 결투 (시험) --------------------------------------------------

func _start_duel(b: Boss) -> void:
	_duel = true
	b.duel = true
	player.duel_mode = true
	player.duel_target = b
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != b and not e.is_boss:
			e.set_duel_frozen(true)
	for bullet in get_tree().get_nodes_in_group("enemy_bullets"):
		bullet.queue_free()
	var key := "Q" if Player.parry_on_skill else "F / 마우스 오른쪽"
	hud.flash_message("%s와 1:1 결투!\n%s: 패링" % [b.boss_name, key])
	hud.set_duel_hint("패링 [%s]   고리가 킬비에 닿을 때!" % key)
	hud.set_tint(Color(0.05, 0.0, 0.1, 0.25))


func _end_duel() -> void:
	_duel = false
	player.duel_mode = false
	player.duel_target = null
	for e in get_tree().get_nodes_in_group("duel_frozen"):
		e.set_duel_frozen(false)
	hud.set_duel_hint("")
	hud.set_tint(Color(0, 0, 0, 0))


## 결투 중 카메라를 킬비와 보스 사이로 조금 당긴다
func _update_duel_camera(delta: float) -> void:
	var want := Vector2.ZERO
	if _duel and _boss != null and is_instance_valid(_boss):
		want = ((_boss.global_position - player.global_position) * 0.4).limit_length(110.0)
	Juice._inst.base_offset = Juice._inst.base_offset.lerp(want, minf(1.0, delta * 4.0))


## 보스가 패링당했을 때 (boss.gd가 부른다): 팅 + 불꽃 + 짧은 멈칫
## last: 연격의 마지막 한 방이면 슬로모션을 길게, 화면도 더 번쩍
func on_parry(pos: Vector2, last: bool = false) -> void:
	var P: Dictionary = GameData.PARRY
	Sfx.play("parry")
	var fx: Node2D = preload("res://scripts/effects/parry_spark.gd").new()
	fx.position = pos
	world.add_child(fx)
	_hitstop(0.04)
	# 슬로모션: 멈칫이 풀리면 잠깐 느리게 흐른다
	_slowmo(P.slow_scale, P.slow_last if last else P.slow_time)
	hud.flash_screen(Color(0.8, 0.9, 1.0, 0.22 if last else 0.1))
	if last:
		post_fx.execution_flash(0.5)


func _on_boss_staggered(b: Boss) -> void:
	if b.duel:
		b.deathblows += 1
		if b.deathblows >= GameData.PARRY.executions:
			_execute_boss(b)
			return
		# 체간이 무너지면 인살: 큰 한 방 (그로기 중이라 2배). 보스 머리 위 붉은 점이 하나 찬다
		b.take_damage(b.max_hp * GameData.PARRY.deathblow)
		hud.flash_screen(Color(1.0, 0.2, 0.15, 0.3))
		var left: int = GameData.PARRY.executions - b.deathblows
		hud.flash_message("그로기!\n%d번 더 무너뜨리면 처형" % left)
	else:
		hud.flash_message("그로기!")
	var slash: Node2D = SlashScript.new()
	slash.position = b.global_position
	slash.length = 70.0
	world.add_child(slash)
	post_fx.execution_flash(0.8)
	_hitstop(0.1)


## 결투에서 그로기를 정해진 횟수만큼 내면 처형: 남은 체력과 상관없이 바로 쓰러뜨린다
func _execute_boss(b: Boss) -> void:
	hud.flash_message("처형!")
	hud.flash_screen(Color(1.0, 0.1, 0.1, 0.55))
	Juice.shake(0.7)
	for k in 2:
		var slash: Node2D = SlashScript.new()
		slash.position = b.global_position
		slash.length = 120.0
		world.add_child(slash)
		slash.rotation = -0.7 + PI / 2.0 * k # 십자로 두 번 벤다
	b.executed = true
	b.take_damage(b.hp + 999999.0)
	_hitstop(0.25)
	_slowmo(0.2, 1.0)


func _on_boss_killed(b: Boss) -> void:
	_boss = null
	hud.hide_boss()
	Music.stop()
	if _duel:
		_end_duel()
	post_fx.execution_flash(1.0)
	_hitstop(0.2)
	if b.is_final:
		_finish.call_deferred(true)
		return
	hud.flash_message("%s 처치!" % b.boss_name)
	# 중간 보스 보상: 비전서(특수 스킬 강화). 이미 최대 단계면 보물 상자
	if player.skill_id != "" and player.skill_level < GameData.SKILL_MAX_LEVEL:
		drop_item("scroll", b.global_position)
	else:
		drop_chest(b.global_position)
	drop_item("bell", b.global_position + Vector2(26, 0)) # 중간 보스는 모우의 방울 확정


func _random_edge_position() -> Vector2:
	return player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(570.0, 620.0)


func _spawn_enemy(id: String, pos: Vector2) -> void:
	var e: Enemy = EnemyScript.new()
	e.setup(id, player, _hp_mult())
	e.position = pos
	e.killed.connect(_on_enemy_killed)
	world.add_child(e)


# --- 보상과 특수 아이템 ---------------------------------------------------

func drop_chest(pos: Vector2) -> void:
	var chest: Node2D = ChestScript.new()
	chest.player = player
	chest.position = pos
	world.add_child.call_deferred(chest)


func drop_item(kind: String, pos: Vector2) -> void:
	SpecialItem.spawn(world, pos, kind, player, _on_item_picked)


## 임무 보상용: 네 가지 중 하나. 체력이 반 아래면 당근이 잘 나온다.
func random_item() -> String:
	if player.hp < player.max_hp * 0.5 and randf() < 0.5:
		return "carrot"
	var ids := GameData.ITEMS.keys().filter(func(k): return not GameData.ITEMS[k].get("boss_only", false))
	return ids[randi() % ids.size()]


## 일반 적 처치 시 아주 낮은 확률로 떨어진다.
func _roll_item_drop(pos: Vector2) -> void:
	var r := randf()
	for k in GameData.ITEMS:
		r -= GameData.ITEMS[k].drop
		if r < 0.0:
			drop_item(k, pos)
			return


func _on_item_picked(kind: String) -> void:
	hud.flash_message(GameData.ITEMS[kind].name + "!")
	match kind:
		"bell":
			for g in get_tree().get_nodes_in_group("gems"):
				g.attract()
		"charm":
			# 화면 안 일반 적 정리 (보스·표적 제외). 경험치는 그대로 떨어진다
			post_fx.execution_flash(1.4)
			hud.flash_screen(Color(1, 1, 1, 0.7))
			_hitstop(0.1)
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.is_boss or e.is_target or e.dead:
					continue
				var off: Vector2 = e.global_position - player.global_position
				if absf(off.x) < 340.0 and absf(off.y) < 200.0:
					e.take_damage(e.hp + 99999.0)
		"sand":
			Enemy.frozen_left = GameData.SAND_TIME
		"carrot":
			player.heal(GameData.CARROT_HEAL)
		"scroll":
			_upgrade_skill()


## 비전서: 특수 스킬 한 단계 강화. 잠깐 느려지며 번쩍이고, 바뀐 점이 화면에 뜬다.
func _upgrade_skill() -> void:
	if player.skill_id == "" or player.skill_level >= GameData.SKILL_MAX_LEVEL:
		return
	player.skill_level += 1
	player.skill_cooldown_left = 0.0
	var lv := player.skill_level
	var d: Dictionary = GameData.SKILLS[player.skill_id]
	hud.set_skill_level(lv)
	hud.flash_message("%s Lv.%d!\n%s" % [d.name, lv, GameData.SKILL_UPGRADES[player.skill_id].get(lv, "")])
	post_fx.execution_flash(0.6 + 0.3 * lv)
	hud.flash_screen(Color(1.0, 0.85, 0.3, 0.12 + 0.05 * lv))
	_slowmo(0.25, 0.5 + 0.15 * lv)


func _slowmo(scale: float, real_seconds: float) -> void:
	Juice.slowmo(scale, real_seconds)


func _on_weapon_evolved(id: String) -> void:
	hud.flash_message("진화! %s" % GameData.EVOLUTIONS[id].name)
	post_fx.execution_flash(1.0)
	_hitstop(0.15)


## 짧은 멈칫 (타격감). 실제 처리는 juice.gd.
func _hitstop(duration: float) -> void:
	Juice.hitstop(duration)


func _on_enemy_killed(e: Enemy) -> void:
	Sfx.play("kill")
	Juice.enemy_killed(e)
	player.on_enemy_killed_at(e.global_position) # 체술 숙련
	if e.is_boss:
		_on_boss_killed(e as Boss)
	if e.is_target:
		missions.on_target_done(not e.escaped, e.global_position)
	if e.escaped:
		return
	if e.executed:
		var slash: Node2D = SlashScript.new()
		slash.position = e.global_position
		slash.length = 34.0 * e.size_mult
		world.add_child.call_deferred(slash)
		if not e.is_target:
			post_fx.execution_flash(0.5)
			_hitstop(0.04)
	# 작은 도깨비는 죽으면 도깨비불 둘로 나뉜다
	var split: String = GameData.ENEMIES.get(e.type_id, {}).get("split", "")
	if split != "" and not e.executed:
		for k in 2:
			_spawn_enemy.call_deferred(split, e.global_position + Vector2.from_angle(randf() * TAU) * 10.0)
	kills += 1
	hud.set_kills(kills)
	if not e.is_boss and not e.is_target:
		_roll_item_drop(e.global_position)
	var gem: Node2D = GemScript.new()
	gem.value = e.xp_value
	gem.player = player
	gem.position = e.global_position
	world.add_child.call_deferred(gem)


# --- 레벨업 -------------------------------------------------------------

func _on_leveled_up() -> void:
	if not level_up_ui.visible:
		_open_next_level_up.call_deferred()


func _open_next_level_up() -> void:
	if player.pending_levelups <= 0 or player.is_dead:
		return
	level_up_ui.open(_roll_options())
	Sfx.play("levelup")


var _levelups_rolled := 0


## 카드 한 장. label은 예전 한 줄 표기(테스트·로그용), 카드는 name/school/badge/desc를 쓴다.
## badge는 아이콘 칸 오른쪽 아래 글씨: 새 기술은 "NEW", 레벨업은 "Lv.1▸2".
## icon은 res://art/icons/<id>.png 가 있으면 카드 윗칸에 표시된다.
static func _option(kind: String, id: String, title: String, level_text: String, desc: String, school: String = "", badge: String = "") -> Dictionary:
	if school != "":
		level_text = "%s · %s" % [school, level_text]
	return {"kind": kind, "id": id, "name": title, "level": level_text, "desc": desc, "school": school, "badge": badge,
		"icon": "res://art/icons/%s.png" % (id if id != "" else kind),
		"label": "%s  %s\n   %s" % [title, level_text, desc.replace("\n", " ")]}


## 카드 배지: 새 기술은 NEW, 마지막 레벨로 올리면 Lv.7▸MAX
static func _lv_badge(lv: int, max_level: int = 99) -> String:
	if lv == 0:
		return "NEW"
	return "Lv.%d▸%s" % [lv, "MAX" if lv + 1 >= max_level else str(lv + 1)]


static func _lv_text(prefix: String, lv: int, max_level: int) -> String:
	return "%sLv %d → %s" % [prefix, lv, "MAX" if lv + 1 >= max_level else str(lv + 1)]


## 첫 레벨업: 체술·비술·인술에서 아직 없는 기술을 하나씩 뽑아 3장 (화면은 보통 레벨업과 같다)
func _first_pick_options() -> Array:
	var options := []
	for school in GameData.FIRST_PICK_SCHOOLS:
		var ids := []
		for id in GameData.WEAPONS:
			if id != "kunai" and GameData.WEAPONS[id].get("school", "") == school and player.weapon_level(id) == 0:
				ids.append(id)
		if not ids.is_empty():
			var id: String = ids[randi() % ids.size()]
			var d: Dictionary = GameData.WEAPONS[id]
			options.append(_option("weapon", id, d.name, "새 기술", d.desc, school, "NEW"))
	options.shuffle() # 갈래 순서가 늘 같으면 고르라는 화면처럼 보여서 섞는다
	return options


func _roll_options() -> Array:
	if _levelups_rolled == 0:
		_levelups_rolled += 1
		var first := _first_pick_options()
		if first.size() == 3:
			return first
	# 이미 든 기술의 갈래(시작 쿠나이 제외)와 조합 짝을 보고 카드마다 가중치를 매긴다
	var schools := {}
	for wid in player.weapons:
		if wid != "kunai":
			schools[GameData.WEAPONS[wid].get("school", "")] = true
	var W: Dictionary = GameData.CARD_WEIGHT
	var pool := []
	for id in GameData.WEAPONS:
		var d: Dictionary = GameData.WEAPONS[id]
		var lv := player.weapon_level(id)
		if lv == 0 and player.weapons.size() < GameData.MAX_WEAPONS:
			var o := _option("weapon", id, d.name, "새 기술", d.desc, d.get("school", ""), "NEW")
			var partners: Array = GameData.COMBOS.get(id, []).filter(func(pid): return player.weapon_level(pid) > 0)
			if not partners.is_empty():
				o.combo = "조합: " + ", ".join(partners.map(func(pid): return GameData.WEAPONS[pid].name))
			if partners.any(func(pid): return pid != "kunai"):
				o.weight = W.combo
			elif schools.has(d.get("school", "")):
				o.weight = W.same_school
			pool.append(o)
		elif lv > 0 and lv < d.max_level:
			var desc: String = d.desc
			if lv + 1 == d.max_level and GameData.EVOLUTIONS.has(id):
				var evo: Dictionary = GameData.EVOLUTIONS[id]
				desc += "\n\n최대 레벨! %s가 있으면\n보물 상자에서 진화" % GameData.PASSIVES[evo.passive].name
			var o := _option("weapon", id, d.name, _lv_text("", lv, d.max_level), desc, d.get("school", ""), _lv_badge(lv, d.max_level))
			o.weight = W.owned_weapon
			pool.append(o)
	for id in GameData.PASSIVES:
		var d: Dictionary = GameData.PASSIVES[id]
		var lv := player.passive_level(id)
		if lv == 0 and player.passives.size() >= GameData.MAX_PASSIVES:
			continue
		if lv < d.max_level:
			var o := _option("passive", id, d.name, _lv_text("", lv, d.max_level), d.desc, GameData.PASSIVE_TAG, _lv_badge(lv, d.max_level))
			o.weight = W.owned_passive if lv > 0 else 1.0
			pool.append(o)
	# 가중치 뽑기: 키 = randf()^(1/가중치), 큰 순서대로
	for o in pool:
		o.key = pow(randf(), 1.0 / o.get("weight", 1.0))
	pool.sort_custom(func(x, y): return x.key > y.key)
	_levelups_rolled += 1
	# 패시브는 3장 중 PASSIVE_CARD_MAX장까지 (기술 칸이 다 찼거나 기술 카드가 모자라면 나머지를 패시브로 채운다)
	var options := []
	var skipped := []
	var passive_cap := 3 if player.weapons.size() >= GameData.MAX_WEAPONS else GameData.PASSIVE_CARD_MAX
	var passive_n := 0
	for o in pool:
		if options.size() >= 3:
			break
		if o.kind == "passive":
			if passive_n >= passive_cap:
				skipped.append(o)
				continue
			passive_n += 1
		options.append(o)
	for o in skipped:
		if options.size() >= 3:
			break
		options.append(o)
	if options.is_empty():
		options = [_option("heal", "", "당근", "회복", "체력 30 회복")]
	return options


func _on_upgrade_chosen(option: Dictionary) -> void:
	if option.kind == "skill":
		player.skill_id = option.id
		last_skill = option.id
		var d: Dictionary = GameData.SKILLS[option.id]
		hud.setup_skill(option.id, d.name, d.key)
		return
	match option.kind:
		"weapon": player.add_or_level_weapon(option.id)
		"passive": player.add_passive(option.id)
		"heal": player.heal(30.0)
	player.pending_levelups -= 1
	if player.pending_levelups > 0:
		_open_next_level_up.call_deferred()


# --- 끝 -----------------------------------------------------------------

func _on_player_died() -> void:
	_finish(false)


func _finish(won: bool) -> void:
	if _finished:
		return
	_finished = true
	Juice.clear()
	Music.stop()
	level_up_ui.visible = false
	var body := "생존 시간 %02d:%02d\n레벨 %d · 처치 %d" % [int(time) / 60, int(time) % 60, player.level, kills]
	menu.open("살아남았다!" if won else "쓰러졌다...", body, [["restart", "다시 하기"], ["quit", "게임 종료"]])


func _on_menu_button(id: String) -> void:
	match id:
		"resume":
			menu.close()
			_menu_page = ""
		"settings":
			_open_settings()
		"back":
			_open_pause()
		"mode_window", "mode_full":
			if (id == "mode_full") != _is_fullscreen():
				_toggle_fullscreen()
			_open_settings()
		"parry_key", "parry_skill":
			Player.parry_on_skill = id == "parry_skill"
			if _duel:
				var key := "Q" if Player.parry_on_skill else "F / 마우스 오른쪽"
				hud.set_duel_hint("패링 [%s]   고리가 킬비에 닿을 때!" % key)
			_open_settings()
		"shake_toggle":
			Juice.shake_on = not Juice.shake_on
			if Juice.shake_on:
				Juice.shake(0.3)
			_open_settings()
		"restart":
			get_tree().paused = false
			Juice.clear()
			get_tree().reload_current_scene()
		"quit":
			get_tree().quit()


# --- 입력 ---------------------------------------------------------------

func _setup_input() -> void:
	## 키 설정을 코드에서 만든다. 나중에 프로젝트 설정 > 입력 맵으로 옮겨도 된다.
	if InputMap.has_action("dash"):
		return # 다시 하기로 씬을 새로 불러온 경우
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"dash": [KEY_SPACE, KEY_SHIFT],
		"skill": [KEY_Q, KEY_E],
		"parry": [KEY_F, KEY_K],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in keys:
		InputMap.add_action(action, 0.2)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	}
	for action in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axes[action][0]
		ev.axis_value = axes[action][1]
		InputMap.action_add_event(action, ev)
	# 전체 화면 전환: F11
	InputMap.add_action("fullscreen")
	var f11 := InputEventKey.new()
	f11.physical_keycode = KEY_F11
	InputMap.action_add_event("fullscreen", f11)
	var rmb := InputEventMouseButton.new()
	rmb.button_index = MOUSE_BUTTON_RIGHT
	InputMap.action_add_event("parry", rmb)
	var buttons := {"dash": JOY_BUTTON_A, "skill": JOY_BUTTON_Y, "pause": JOY_BUTTON_START, "parry": JOY_BUTTON_RIGHT_SHOULDER}
	for action in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = buttons[action]
		InputMap.action_add_event(action, ev)
