extends Node2D

# Самостоятельная, нативная реализация первого играбельного этапа Godot 4.
# Это новая реализация, а не импорт JavaScript или его сохранений.
const TILE = 32
const MAP_W = 60
const MAP_H = 40
const PLOT_W = 15
const PLOT_H = 20
const SAVE = "user://kernel_valley_godot_v1.json"
const BIOMES = ["Кибер-деревня", "Пустыня", "Тундра", "Болото"]
const CROPS = ["Кукуруза", "Кактус", "Крио-капуста", "Гриб"]
const CROP_COLORS = [Color("9ede46"), Color("80c881"), Color("89d8ec"), Color("f977ce")]
const DIFFS = ["Лёгкая", "Обычная", "Сложная", "Кошмар"]
const COSTS = [0, 150, 280, 420, 600, 900, 1400, 2200]
const BUILDINGS = ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"]
const BUILD_COSTS = [250, 200, 180, 400, 300, 350, 500]
const HEROES = ["Курьер", "Бастион", "Дронолог", "Хакер"]
const HERO_COSTS = [0, 1500, 5000, 15000]
const WEAPONS = ["Бластер", "Дробовик", "Лазер", "Сабля", "Рельсотрон"]
const WEAPON_COSTS = [0, 250, 400, 500, 700]
const TOOLS = ["Рука", "Конвейер", "Турель", "Выстрел", "Снести"]
var biome = 0
var difficulty = 1
var started = false
var paused = true
var modal_open = false
var day = 1
var wave = 0
var phase = "day"
var phase_time = 95.0
var raid_spawn = 0
var spawn_timer = 0.0
var credits = 45
var seeds = 8
var crop = 0
var hp = 100.0
var house_hp = 100.0
var player = Vector2(7.5, 8.5)
var aim = Vector2.RIGHT
var weapon = 0
var hero = 0
var hero_owned = [0]
var weapons_owned = [0]
var ability_timer = 0.0
var ability_cd = 0.0
var shoot_cd = 0.0
var pulse_cd = 0.0
var turret_cd = 0.0
var conveyor_cd = 0.0
var wave_victory = false
var plots = [true, false, false, false, false, false, false, false]
var plot_buildings = [-1, -1, -1, -1, -1, -1, -1, -1]
var tiles = {}
var enemies = []
var projectiles = []
var selected_tool = 0
var coins_gained = 0
var harvested = 0
var killed = 0
var planted = 0
var message = ""
var message_time = 0.0
var elapsed_autosave = 0.0
var camera: Camera2D
var hud: Label
var instruction: Label
var message_label: Label
var modal_status: Label
var tool_buttons = []
var layer: CanvasLayer
var overlay: ColorRect
var overlay_column: VBoxContainer
var rng = RandomNumberGenerator.new()

func _ready():
	rng.randomize()
	camera = Camera2D.new()
	camera.position = player * TILE
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8
	add_child(camera)
	_create_ui()
	_start_menu()

func _style(bg: String, border: String = "315664", width: int = 1) -> StyleBoxFlat:
	var st = StyleBoxFlat.new()
	st.bg_color = Color(bg)
	st.border_color = Color(border)
	st.set_border_width_all(width)
	st.set_corner_radius_all(5)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	return st

func _button(text: String, callback: Callable) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color("cceef2"))
	b.add_theme_stylebox_override("normal", _style("101c25"))
	b.add_theme_stylebox_override("hover", _style("163341", "49d7ea"))
	b.add_theme_stylebox_override("pressed", _style("235364", "52e5f4"))
	b.pressed.connect(callback)
	return b

func _create_ui():
	layer = CanvasLayer.new()
	add_child(layer)
	var top = PanelContainer.new()
	top.position = Vector2(12, 10)
	top.size = Vector2(1256, 71)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel", _style("0a131d", "2f6677"))
	layer.add_child(top)
	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_color", Color("dbf8fc"))
	top.add_child(hud)
	var bottom = PanelContainer.new()
	bottom.position = Vector2(12, 626)
	bottom.size = Vector2(1256, 84)
	bottom.add_theme_stylebox_override("panel", _style("0a131d", "2f6677"))
	layer.add_child(bottom)
	var col = VBoxContainer.new()
	bottom.add_child(col)
	instruction = Label.new()
	instruction.add_theme_font_size_override("font_size", 13)
	instruction.add_theme_color_override("font_color", Color("96b8c5"))
	col.add_child(instruction)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for i in range(5):
		var b = _button("", func(): _select_tool(i))
		row.add_child(b)
		tool_buttons.append(b)
	row.add_child(_button("B Магазин", func(): _shop_menu()))
	row.add_child(_button("L Земля", func(): _land_menu()))
	row.add_child(_button("E Здания", func(): _building_menu()))
	row.add_child(_button("H Помощь", func(): _help_menu()))
	row.add_child(_button("⏸", func(): _pause_menu()))
	message_label = Label.new()
	message_label.position = Vector2(300, 100)
	message_label.size = Vector2(680, 50)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 22)
	message_label.add_theme_color_override("font_color", Color("f8dc6c"))
	message_label.add_theme_color_override("font_outline_color", Color("000000"))
	message_label.add_theme_constant_override("outline_size", 5)
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(message_label)
	overlay = ColorRect.new()
	overlay.color = Color(0.0, 0.02, 0.04, 0.9)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)
	_update_hud()

func _open_modal(title: String, subtitle: String = ""):
	modal_open = true
	overlay.visible = true
	for c in overlay.get_children():
		c.queue_free()
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", _style("0c1620", "33d8ef", 2))
	center.add_child(panel)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 450)
	scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_child(scroll)
	overlay_column = VBoxContainer.new()
	overlay_column.custom_minimum_size = Vector2(680, 0)
	overlay_column.add_theme_constant_override("separation", 9)
	scroll.add_child(overlay_column)
	var head = Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", Color("64ecff"))
	overlay_column.add_child(head)
	if subtitle != "":
		_add_text(subtitle)
	modal_status = Label.new()
	modal_status.add_theme_font_size_override("font_size", 14)
	modal_status.add_theme_color_override("font_color", Color("ffe082"))
	modal_status.text = message if message_time > 0 else ""
	overlay_column.add_child(modal_status)

func _add_text(s: String):
	var label = Label.new()
	label.text = s
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 650
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("c3dce3"))
	overlay_column.add_child(label)

func _add_button(s: String, callback: Callable):
	overlay_column.add_child(_button(s, callback))

func _close_modal():
	modal_open = false
	overlay.visible = false

func _start_menu():
	_open_modal("KERNEL VALLEY  ·  GODOT", "Первая играбельная сборка: ферма, ночная защита и развитие деревни.\nВыбери биом и сложность, затем начни игру.")
	var biome_line = OptionButton.new()
	for item in BIOMES:
		biome_line.add_item(item)
	biome_line.select(biome)
	biome_line.item_selected.connect(func(idx): biome = idx)
	overlay_column.add_child(biome_line)
	var difficulty_line = OptionButton.new()
	for item in DIFFS:
		difficulty_line.add_item(item)
	difficulty_line.select(difficulty)
	difficulty_line.item_selected.connect(func(idx): difficulty = idx)
	overlay_column.add_child(difficulty_line)
	_add_button("▶ Новая игра", func():
		if FileAccess.file_exists(SAVE): _confirm_new_game()
		else: _new_game())
	if FileAccess.file_exists(SAVE):
		_add_button("⏵ Продолжить сохранённую игру", func(): _load_game())
	_add_text("Управление: WASD / стрелки • мышь • 1–5 • B • L • E • Q • Shift • Пробел\nЭто не браузерная версия: сохранения между ними пока несовместимы.")

func _confirm_new_game():
	_open_modal("НАЧАТЬ НОВУЮ ИГРУ?", "Новая игра заменит существующее сохранение. Продолжить?")
	_add_button("Да, начать заново", func(): _new_game())
	_add_button("Отмена", func(): _start_menu())

func _new_game():
	day = 1
	wave = 0
	phase = "day"
	phase_time = [115.0, 95.0, 65.0, 55.0][difficulty]
	credits = [90, 45, 35, 25][difficulty]
	seeds = 8
	crop = 0
	hp = 100.0
	house_hp = 100.0
	player = Vector2(7.5, 8.5)
	plots = [true, false, false, false, false, false, false, false]
	plot_buildings = [-1, -1, -1, -1, -1, -1, -1, -1]
	tiles.clear()
	enemies.clear()
	projectiles.clear()
	hero = 0
	weapon = 0
	hero_owned = [0]
	weapons_owned = [0]
	planted = 0
	harvested = 0
	killed = 0
	wave_victory = false
	selected_tool = 0
	for x in range(10, 14):
		for y in range(10, 14):
			tiles[_key(x, y)] = {"soil": true, "growth": -1.0, "build": ""}
	started = true
	paused = false
	_close_modal()
	_update_hud()
	_notify("Посади семена: выбери руку (1) и нажми на землю рядом")

func _key(x: int, y: int) -> String:
	return "%d,%d" % [x, y]

func _tile(x: int, y: int) -> Dictionary:
	var k = _key(x, y)
	if not tiles.has(k):
		tiles[k] = {"soil": false, "growth": -1.0, "build": ""}
	return tiles[k]

func _plot(x: int, y: int) -> int:
	return int(x / PLOT_W) + 4 * int(y / PLOT_H)

func _owned(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < MAP_W and y < MAP_H and plots[_plot(x, y)]

func _near(x: int, y: int) -> bool:
	return player.distance_to(Vector2(x + 0.5, y + 0.5)) <= 3.2

func _select_tool(i: int):
	selected_tool = i
	_update_hud()

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if modal_open and started:
				_close_modal()
			elif started:
				_pause_menu()
			return
		if not started or modal_open or paused:
			return
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			_select_tool(event.keycode - KEY_1)
		elif event.keycode == KEY_B:
			_shop_menu()
		elif event.keycode == KEY_L:
			_land_menu()
		elif event.keycode == KEY_E:
			_building_menu()
		elif event.keycode == KEY_H:
			_help_menu()
		elif event.keycode == KEY_Q:
			weapon = weapons_owned[(weapons_owned.find(weapon) + 1) % weapons_owned.size()]
			_notify("Оружие: " + _weapon_name())
		elif event.keycode == KEY_SPACE:
			_pulse()
		elif event.keycode == KEY_SHIFT:
			_ability()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and started and not paused and not modal_open:
		_click_world(get_global_mouse_position() / TILE)

func _click_world(pos: Vector2):
	var x = floori(pos.x)
	var y = floori(pos.y)
	if selected_tool == 3:
		_shoot(pos)
		return
	if not _owned(x, y):
		_notify("Участок не открыт. Нажми L, чтобы купить землю.")
		return
	if not _near(x, y):
		_notify("Подойди ближе к клетке")
		return
	if Vector2(x + 0.5, y + 0.5).distance_to(Vector2(7.5, 5.5)) < 1.5:
		_notify("Это изба — защищай её от врагов")
		return
	var t = _tile(x, y)
	if selected_tool == 0:
		if t["build"] != "":
			_notify("Постройка цела. Выбери 5, чтобы убрать её.")
		elif float(t["growth"]) >= 20.0:
			crop += 1
			harvested += 1
			t["growth"] = -1.0
			_notify("Урожай собран! Открой магазин клавишей B.")
		elif float(t["growth"]) >= 0:
			_notify("Растение ещё растёт")
		elif not t["soil"]:
			t["soil"] = true
		else:
			if seeds <= 0:
				_notify("Нет семян. Купи их в магазине (B).")
				return
			seeds -= 1
			planted += 1
			t["growth"] = 0.0
	elif selected_tool == 1 or selected_tool == 2:
		var cost = 6 if selected_tool == 1 else 45
		if t["build"] != "" or float(t["growth"]) >= 0:
			_notify("Клетка занята")
		elif credits < cost:
			_notify("Не хватает кредитов")
		else:
			credits -= cost
			t["build"] = "conveyor" if selected_tool == 1 else "turret"
	elif selected_tool == 4:
		if t["build"] != "":
			t["build"] = ""
		elif float(t["growth"]) >= 0:
			t["growth"] = -1.0
	_update_hud()
	queue_redraw()

func _physics_process(delta):
	if not started or paused or modal_open:
		return
	var move = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): move.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): move.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): move.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): move.x += 1
	var speed = 3.5 if hero != 1 else 2.8
	var next = player + move.normalized() * speed * delta
	if _owned(floori(next.x), floori(player.y)): player.x = next.x
	if _owned(floori(player.x), floori(next.y)): player.y = next.y
	camera.position = player * TILE
	shoot_cd = maxf(0.0, shoot_cd - delta)
	pulse_cd = maxf(0.0, pulse_cd - delta)
	ability_cd = maxf(0.0, ability_cd - delta)
	ability_timer = maxf(0.0, ability_timer - delta)
	if selected_tool == 3 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and get_viewport().gui_get_hovered_control() == null:
		_shoot(get_global_mouse_position() / TILE)
	if phase == "day":
		phase_time -= delta
		if phase_time <= 0: _start_wave()
	else:
		if raid_spawn > 0:
			spawn_timer -= delta
			if spawn_timer <= 0:
				_spawn_enemy(raid_spawn == 1 and wave % 10 == 0)
				raid_spawn -= 1
				spawn_timer = 1.1
		if raid_spawn == 0 and enemies.is_empty():
			_end_wave()
	for t in tiles.values():
		if float(t["growth"]) >= 0 and float(t["growth"]) < 20:
			t["growth"] += delta
	_update_turrets(delta)
	_update_conveyors(delta)
	_update_enemies(delta)
	_update_projectiles(delta)
	message_time = maxf(0.0, message_time - delta)
	elapsed_autosave += delta
	if elapsed_autosave >= 15.0:
		elapsed_autosave = 0.0
		_save_game(false)
	_update_hud()
	queue_redraw()

func _start_wave():
	phase = "raid"
	wave += 1
	raid_spawn = mini(60, int((6 + wave * 2) * [0.75, 1.0, 1.25, 1.5][difficulty]))
	spawn_timer = 1.0
	_notify("ВОЛНА %d%s" % [wave, " · БОСС" if wave % 10 == 0 else " · ЗАЩИТИ ИЗБУ"])

func _spawn_enemy(boss: bool):
	var p = Vector2(14.0, rng.randf_range(3.0, 17.0))
	var enemy_hp = (60.0 if boss else 4.0 + wave * 1.4) * [0.75, 1.0, 1.3, 1.7][difficulty]
	enemies.append({"x": p.x, "y": p.y, "hp": enemy_hp, "max_hp": enemy_hp, "boss": boss, "cd": 0.0})

func _update_enemies(delta: float):
	var slow = 0.35 if hero == 3 and ability_timer > 0 else 1.0
	for e in enemies:
		var pos = Vector2(float(e["x"]), float(e["y"]))
		var target = Vector2(7.5, 5.5)
		var speed = 0.5 if e["boss"] else 1.0 + minf(wave * 0.03, 0.5)
		if pos.distance_to(player) < 2.0: target = player
		if pos.distance_to(target) > 0.8:
			pos += (target - pos).normalized() * speed * delta * slow
			e["x"] = pos.x
			e["y"] = pos.y
		else:
			e["cd"] = float(e["cd"]) - delta
			if float(e["cd"]) <= 0:
				e["cd"] = 0.9
				var dmg = (8.0 if e["boss"] else 2.0 + wave * 0.2) * [0.6, 1.0, 1.3, 1.6][difficulty]
				if target == player:
					hp -= dmg * (0.15 if hero == 1 and ability_timer > 0 else 1.0)
				else:
					house_hp -= dmg
	if hp <= 0:
		hp = 60.0
		credits = maxi(0, credits - 20)
		player = Vector2(7.5, 8.5)
		_notify("Андроид восстановлен: −20 кредитов")
	if house_hp <= 0:
		house_hp = 1.0
		paused = true
		_open_modal("ИЗБА РАЗРУШЕНА", "Деревня не выдержала атаку. Начни новую игру или загрузи последнее сохранение.")
		_add_button("Новая игра", func(): _new_game())
		_add_button("Загрузить сохранение", func(): _load_game())

func _shoot(target: Vector2):
	if shoot_cd > 0: return
	aim = (target - player).normalized()
	if aim == Vector2.ZERO: aim = Vector2.RIGHT
	var dmg = [3.0, 2.4, 2.5, 5.0, 9.0, 6.0][mini(weapon, 5)]
	shoot_cd = [0.28, 0.55, 0.13, 0.42, 0.7, 0.22][mini(weapon, 5)]
	var count = 5 if weapon == 1 else 1
	for i in range(count):
		var dir = aim.rotated((i - (count - 1) * 0.5) * 0.14)
		projectiles.append({"x": player.x, "y": player.y, "dx": dir.x, "dy": dir.y, "life": 1.0, "dmg": dmg})

func _update_projectiles(delta: float):
	for projectile in projectiles.duplicate():
		projectile["x"] = float(projectile["x"]) + float(projectile["dx"]) * 12.0 * delta
		projectile["y"] = float(projectile["y"]) + float(projectile["dy"]) * 12.0 * delta
		projectile["life"] = float(projectile["life"]) - delta
		var p = Vector2(float(projectile["x"]), float(projectile["y"]))
		var hit = false
		for e in enemies.duplicate():
			if p.distance_to(Vector2(float(e["x"]), float(e["y"]))) < (0.8 if e["boss"] else 0.4):
				_damage_enemy(e, float(projectile["dmg"]))
				hit = true
				break
		if hit or float(projectile["life"]) <= 0:
			projectiles.erase(projectile)

func _damage_enemy(enemy: Dictionary, amount: float):
	if not enemies.has(enemy): return
	enemy["hp"] = float(enemy["hp"]) - amount
	if float(enemy["hp"]) <= 0:
		var boss = bool(enemy["boss"])
		enemies.erase(enemy)
		killed += 1
		credits += 100 if boss else 3
		if boss:
			if not weapons_owned.has(5): weapons_owned.append(5)
			weapon = 5
			_notify("БОСС ПОВЕРЖЕН · получено оружие биома")

func _update_turrets(delta: float):
	turret_cd -= delta
	if turret_cd > 0 or enemies.is_empty(): return
	turret_cd = 0.75
	for k in tiles:
		var t = tiles[k]
		if t["build"] != "turret": continue
		var xy = k.split(",")
		var pos = Vector2(int(xy[0]) + 0.5, int(xy[1]) + 0.5)
		var best = null
		var dist = 5.0
		for e in enemies:
			var d = pos.distance_to(Vector2(float(e["x"]), float(e["y"])))
			if d < dist:
				best = e
				dist = d
		if best != null: _damage_enemy(best, 2.0)
	for i in range(plot_buildings.size()):
		if plot_buildings[i] != 6: continue
		var pos = Vector2(i % 4 * PLOT_W + 12.5, int(i / 4) * PLOT_H + 5.0)
		var best = null
		var dist = 8.0
		for e in enemies:
			var d = pos.distance_to(Vector2(float(e["x"]), float(e["y"])))
			if d < dist:
				best = e
				dist = d
		if best != null: _damage_enemy(best, 4.0)

func _conveyor_connected(start: Vector2i) -> bool:
	var pending = [start]
	var seen = {}
	while not pending.is_empty():
		var point = pending.pop_front()
		var key = _key(point.x, point.y)
		if seen.has(key): continue
		seen[key] = true
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next = point + direction
			if next.x >= 6 and next.x <= 8 and next.y >= 4 and next.y <= 5:
				return true
			var next_key = _key(next.x, next.y)
			if tiles.has(next_key) and tiles[next_key]["build"] == "conveyor" and not seen.has(next_key):
				pending.append(next)
	return false

func _update_conveyors(delta: float):
	conveyor_cd -= delta
	if conveyor_cd > 0: return
	conveyor_cd = 1.0
	for key in tiles.keys():
		var tile = tiles[key]
		if float(tile["growth"]) < 20.0: continue
		var xy = key.split(",")
		var point = Vector2i(int(xy[0]), int(xy[1]))
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next = point + direction
			var next_key = _key(next.x, next.y)
			if tiles.has(next_key) and tiles[next_key]["build"] == "conveyor" and _conveyor_connected(next):
				crop += 1
				harvested += 1
				if seeds > 0:
					seeds -= 1
					planted += 1
					tile["growth"] = 0.0
				else:
					tile["growth"] = -1.0
				break

func _end_wave():
	phase = "day"
	day += 1
	phase_time = [95.0, 75.0, 65.0, 55.0][difficulty]
	credits += 10 + wave * 6
	house_hp = minf(100.0, house_hp + 25.0)
	for building in plot_buildings:
		if building == 5: credits += 30
	_save_game(false)
	if wave >= 10 and not wave_victory:
		wave_victory = true
		_save_game(false)
		_open_modal("ДЕРЕВНЯ СПАСЕНА", "Ты отбил 10 волн и защитил избу! Можно продолжить игру.")
		_add_button("Играть дальше", func(): _close_modal())
	else:
		_notify("Волна отбита! Наступил день %d" % day)

func _pulse():
	if pulse_cd > 0: return
	pulse_cd = 2.0
	for e in enemies.duplicate():
		if player.distance_to(Vector2(float(e["x"]), float(e["y"]))) < 2.8:
			_damage_enemy(e, 5.0)
	_notify("Импульс!")

func _ability():
	if ability_cd > 0:
		_notify("Способность перезаряжается")
		return
	ability_cd = 12.0
	ability_timer = 4.0
	if hero == 0:
		var dest = player + aim * 2.0
		if _owned(floori(dest.x), floori(dest.y)): player = dest
	elif hero == 2:
		for e in enemies.duplicate():
			if player.distance_to(Vector2(float(e["x"]), float(e["y"]))) < 5.0:
				_damage_enemy(e, 8.0)
	_notify("Способность: " + HEROES[hero])

func _weapon_name() -> String:
	if weapon == 5: return ["Ядро протокола", "Песчаный шторм", "Крио-рельса", "Споровый залп"][biome]
	return WEAPONS[weapon]

func _notify(text: String):
	message = text
	message_time = 3.5
	if modal_open and is_instance_valid(modal_status): modal_status.text = text
	_update_hud()

func _update_hud():
	if hud == null: return
	var state = "ДЕНЬ %d · до волны %d: %d с" % [day, wave + 1, maxi(0, ceili(phase_time))] if phase == "day" else "НОЧЬ · ВОЛНА %d · врагов: %d" % [wave, enemies.size() + raid_spawn]
	hud.text = "  KERNEL VALLEY    💰 %d кр    🌱 %d    🌽 %d    ♥ %d    🏠 %d\n  %s    |    %s · %s · %s" % [credits, seeds, crop, ceili(hp), ceili(house_hp), state, BIOMES[biome], HEROES[hero], _weapon_name()]
	instruction.text = "WASD — движение  •  ЛКМ — действие  •  Q — оружие  •  Пробел — импульс  •  Shift — способность  •  Esc — пауза"
	for i in range(tool_buttons.size()):
		tool_buttons[i].text = ("▶ " if selected_tool == i else "") + str(i + 1) + " " + TOOLS[i]
	message_label.text = message if message_time > 0 else ""

func _shop_menu():
	if not started: return
	_open_modal("СЕЛЬПО", "Кредиты: %d   ·   Урожай: %d   ·   Семена: %d" % [credits, crop, seeds])
	_add_button("Продать весь урожай (6 кр за штуку)", func():
		if crop <= 0:
			_notify("Урожая пока нет")
		else:
			credits += crop * 6
			crop = 0
		_shop_menu())
	_add_button("Купить 5 семян — 10 кр", func():
		if credits >= 10:
			credits -= 10
			seeds += 5
		else: _notify("Не хватает кредитов")
		_shop_menu())
	_add_button("Назад", func(): _close_modal())

func _land_menu():
	if not started: return
	_open_modal("ЗЕМЕЛЬНЫЕ УЧАСТКИ", "Купить можно только участок, соседний с уже открытым. Кредиты: %d" % credits)
	for i in range(8):
		var id = i
		var state = "ОТКРЫТ" if plots[id] else "%d кр" % COSTS[id]
		_add_button("Участок %d · %s" % [id + 1, state], func(): _buy_plot(id))
	_add_button("Назад", func(): _close_modal())

func _buy_plot(id: int):
	if plots[id]:
		_notify("Участок уже открыт")
		return
	var x = id % 4
	var y = int(id / 4)
	var adjacent = false
	for p in range(8):
		if plots[p] and absi(p % 4 - x) + absi(int(p / 4) - y) == 1:
			adjacent = true
	if not adjacent:
		_notify("Сначала открой соседний участок")
	elif credits < COSTS[id]:
		_notify("Не хватает кредитов")
	else:
		credits -= COSTS[id]
		plots[id] = true
		_notify("Участок %d открыт" % (id + 1))
	_land_menu()
	queue_redraw()

func _building_menu():
	if not started: return
	_open_modal("ПОСТРОЙКИ И УЛУЧШЕНИЯ", "Одно здание на каждом купленном участке. Текущие кредиты: %d" % credits)
	_add_button("Строительство", func(): _build_select_plot())
	if plot_buildings.has(0):
		_add_button("Таверна · герои", func(): _hero_menu())
	if plot_buildings.has(1):
		_add_button("Оружейная · оружие", func(): _weapon_menu())
	_add_text("Майнер приносит 30 кредитов после волны, башня стреляет по врагам. Лавка семян, лаборатория и мастерская пока без функций.")
	_add_button("Назад", func(): _close_modal())

func _build_select_plot():
	_open_modal("СТРОИТЕЛЬСТВО", "Выбери открытый участок без здания")
	for i in range(8):
		var id = i
		if plots[id] and plot_buildings[id] < 0:
			_add_button("Участок %d" % (id + 1), func(): _build_select_type(id))
	_add_button("Назад", func(): _building_menu())

func _build_select_type(id: int):
	_open_modal("УЧАСТОК %d" % (id + 1), "Выбери здание. Кредиты: %d" % credits)
	for i in range(BUILDINGS.size()):
		var idx = i
		_add_button("%s — %d кр%s" % [BUILDINGS[idx], BUILD_COSTS[idx], " · уже построено" if plot_buildings.has(idx) else ""], func():
			if plot_buildings.has(idx):
				_notify("Такое здание уже есть")
			elif credits < BUILD_COSTS[idx]:
				_notify("Не хватает кредитов")
			else:
				credits -= BUILD_COSTS[idx]
				plot_buildings[id] = idx
				_notify("Построено: " + BUILDINGS[idx])
			_building_menu())
	_add_button("Назад", func(): _build_select_plot())

func _hero_menu():
	_open_modal("ТАВЕРНА", "Кредиты: %d · Shift применяет способность героя" % credits)
	for i in range(HEROES.size()):
		var id = i
		var desc = "выбрать" if hero_owned.has(id) else "%d кр" % HERO_COSTS[id]
		_add_button("%s — %s" % [HEROES[id], desc], func():
			if not hero_owned.has(id):
				if credits < HERO_COSTS[id]:
					_notify("Не хватает кредитов")
					return
				credits -= HERO_COSTS[id]
				hero_owned.append(id)
			hero = id
			_notify("Герой: " + HEROES[id])
			_building_menu())
	_add_button("Назад", func(): _building_menu())

func _weapon_menu():
	_open_modal("ОРУЖЕЙНАЯ", "Кредиты: %d · Q переключает оружие" % credits)
	for i in range(WEAPONS.size()):
		var id = i
		var desc = "выбрать" if weapons_owned.has(id) else "%d кр" % WEAPON_COSTS[id]
		_add_button("%s — %s" % [WEAPONS[id], desc], func():
			if not weapons_owned.has(id):
				if credits < WEAPON_COSTS[id]:
					_notify("Не хватает кредитов")
					return
				credits -= WEAPON_COSTS[id]
				weapons_owned.append(id)
			weapon = id
			_notify("Оружие: " + _weapon_name())
			_building_menu())
	_add_button("Назад", func(): _building_menu())

func _help_menu():
	if not started: return
	_open_modal("УПРАВЛЕНИЕ И ЦЕЛЬ", "Выращивай урожай днём и защищай избу ночью. Цель — пережить 10 волн и победить босса.")
	_add_text("WASD / стрелки — движение.\n1 Рука: вспахать траву, посадить семя, собрать урожай.\n2 Конвейер (соединяй грядку с избой), 3 Турель, 4 Выстрел, 5 Снести.\nB — магазин, L — земля, E — здания, Q — смена оружия.\nЛКМ — действие выбранным инструментом. Пробел — импульс. Shift — способность. Esc — пауза.")
	_add_text("Важно: этот Godot-проект — первый этап переноса, а не полная копия браузерной версии.")
	_add_button("Понятно", func(): _close_modal())

func _pause_menu():
	if not started: return
	_open_modal("ПАУЗА", "Пока окно открыто, игровое время остановлено.")
	_add_button("Продолжить", func(): _close_modal())
	_add_button("Сохранить", func():
		_save_game(true)
		_close_modal())
	_add_button("В главное меню", func():
		_save_game(false)
		started = false
		_start_menu())

func _save_game(show_message: bool):
	if not started: return
	var data = {"version": 1, "biome": biome, "difficulty": difficulty, "day": day, "wave": wave, "phase": phase, "phase_time": phase_time, "raid_spawn": raid_spawn, "spawn_timer": spawn_timer, "credits": credits, "seeds": seeds, "crop": crop, "hp": hp, "house_hp": house_hp, "player_x": player.x, "player_y": player.y, "weapon": weapon, "hero": hero, "hero_owned": hero_owned, "weapons_owned": weapons_owned, "plots": plots, "plot_buildings": plot_buildings, "tiles": tiles, "enemies": enemies, "planted": planted, "harvested": harvested, "killed": killed, "wave_victory": wave_victory}
	var file = FileAccess.open(SAVE, FileAccess.WRITE)
	if file == null:
		_notify("Ошибка сохранения")
		return
	file.store_string(JSON.stringify(data))
	if show_message: _notify("Игра сохранена")

func _load_game():
	if not FileAccess.file_exists(SAVE):
		_notify("Сохранение не найдено")
		return
	var file = FileAccess.open(SAVE, FileAccess.READ)
	if file == null:
		_notify("Не удалось открыть сохранение")
		return
	var data = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or not data.has("version") or int(data["version"]) != 1:
		_notify("Сохранение повреждено или имеет неподходящий формат")
		return
	biome = int(data.get("biome", 0))
	difficulty = int(data.get("difficulty", 1))
	day = int(data.get("day", 1))
	wave = int(data.get("wave", 0))
	phase = str(data.get("phase", "day"))
	phase_time = float(data.get("phase_time", 75.0))
	raid_spawn = int(data.get("raid_spawn", 0))
	spawn_timer = float(data.get("spawn_timer", 0.0))
	credits = int(data.get("credits", 45))
	seeds = int(data.get("seeds", 8))
	crop = int(data.get("crop", 0))
	hp = float(data.get("hp", 100.0))
	house_hp = float(data.get("house_hp", 100.0))
	player = Vector2(float(data.get("player_x", 7.5)), float(data.get("player_y", 8.5)))
	weapon = int(data.get("weapon", 0))
	hero = int(data.get("hero", 0))
	hero_owned = data.get("hero_owned", [0])
	weapons_owned = data.get("weapons_owned", [0])
	plots = data.get("plots", [true, false, false, false, false, false, false, false])
	plot_buildings = data.get("plot_buildings", [-1, -1, -1, -1, -1, -1, -1, -1])
	tiles = data.get("tiles", {})
	enemies = data.get("enemies", [])
	projectiles.clear()
	planted = int(data.get("planted", 0))
	harvested = int(data.get("harvested", 0))
	killed = int(data.get("killed", 0))
	wave_victory = bool(data.get("wave_victory", false))
	started = true
	paused = false
	_close_modal()
	_update_hud()
	_notify("Сохранение загружено")
	queue_redraw()

func _draw():
	var backgrounds = [Color("101c28"), Color("33281f"), Color("1d3542"), Color("1b302b")]
	for y in range(MAP_H):
		for x in range(MAP_W):
			var p = Vector2(x * TILE, y * TILE)
			var c = backgrounds[biome]
			if (x + y) % 2 == 0: c = c.lightened(0.045)
			if not _owned(x, y): c = Color("080d14")
			draw_rect(Rect2(p, Vector2(TILE - 1, TILE - 1)), c)
			if not _owned(x, y): continue
			var t = tiles.get(_key(x, y), {})
			if t.is_empty():
				if (x * 13 + y * 7) % 17 == 0:
					draw_rect(Rect2(p + Vector2(11, 18), Vector2(10, 3)), Color("245544"))
				continue
			if t["soil"]:
				draw_rect(Rect2(p + Vector2(2, 2), Vector2(27, 27)), Color("473126"))
				draw_line(p + Vector2(3, 11), p + Vector2(28, 11), Color("634337"), 1)
				draw_line(p + Vector2(3, 21), p + Vector2(28, 21), Color("634337"), 1)
			var grow = float(t["growth"])
			if grow >= 0:
				var height = 6.0 + minf(16.0, grow * 0.8)
				draw_rect(Rect2(p + Vector2(14, 27 - height), Vector2(4, height)), Color("4ba167"))
				draw_rect(Rect2(p + Vector2(7, 21 - height * 0.4), Vector2(9, 5)), Color("4ba167"))
				if grow >= 20: draw_rect(Rect2(p + Vector2(11, 3), Vector2(10, 10)), CROP_COLORS[biome])
			if t["build"] == "turret":
				draw_rect(Rect2(p + Vector2(5, 10), Vector2(22, 16)), Color("298c9f"))
				draw_rect(Rect2(p + Vector2(13, 3), Vector2(7, 12)), Color("64e9f4"))
			elif t["build"] == "conveyor":
				draw_rect(Rect2(p + Vector2(3, 8), Vector2(26, 17)), Color("555770"))
				draw_rect(Rect2(p + Vector2(7, 13), Vector2(18, 7)), Color("e0a852"))
	# Дом и простая разметка построек.
	draw_rect(Rect2(6 * TILE, 4 * TILE, 3 * TILE, 2 * TILE), Color("2c2745"))
	draw_rect(Rect2(7 * TILE, 5 * TILE, TILE, TILE), Color("38c5d4"))
	draw_string(ThemeDB.fallback_font, Vector2(6 * TILE, 4 * TILE - 6), "ИЗБА", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("94f2ff"))
	for i in range(8):
		if not plots[i] or plot_buildings[i] < 0: continue
		var px = (i % 4 * PLOT_W + 11) * TILE
		var py = (int(i / 4) * PLOT_H + 4) * TILE
		draw_rect(Rect2(px, py, 3 * TILE, 2 * TILE), Color("28324d"))
		draw_rect(Rect2(px, py, 3 * TILE, 2 * TILE), Color("54d9ef"), false, 2)
		draw_string(ThemeDB.fallback_font, Vector2(px, py - 6), BUILDINGS[plot_buildings[i]], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("b5eff7"))
	for e in enemies:
		var p = Vector2(float(e["x"]), float(e["y"])) * TILE
		var size = 30 if e["boss"] else 18
		draw_rect(Rect2(p - Vector2(size, size) / 2, Vector2(size, size)), Color("f3449a") if e["boss"] else Color("ca5c78"))
		draw_rect(Rect2(p + Vector2(-5, -4), Vector2(3, 3)), Color.WHITE)
		draw_rect(Rect2(p + Vector2(2, -4), Vector2(3, 3)), Color.WHITE)
		var ratio = clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		draw_rect(Rect2(p + Vector2(-size / 2, -size / 2 - 7), Vector2(size * ratio, 3)), Color("82e86e"))
	for p in projectiles:
		draw_circle(Vector2(float(p["x"]), float(p["y"])) * TILE, 3, Color("7af8ff"))
	var pp = player * TILE
	draw_rect(Rect2(pp + Vector2(-11, -12), Vector2(22, 22)), Color("9bd5d9"))
	draw_rect(Rect2(pp + Vector2(-9, -16), Vector2(18, 11)), Color("75eff6"))
	draw_rect(Rect2(pp + Vector2(-5, -12), Vector2(3, 3)), Color("07313c"))
	draw_rect(Rect2(pp + Vector2(2, -12), Vector2(3, 3)), Color("07313c"))
	draw_line(pp, pp + aim * 17, Color("f8f5a2"), 3)
