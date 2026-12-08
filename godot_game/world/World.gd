extends Node2D
class_name World

@onready var world_grid: Node2D = $WorldGrid
@onready var firewall_scanner: Node2D = $FirewallZone
@onready var glitch_overlay: ColorRect = get_node_or_null("PostProcessLayer/GlitchOverlay")

var player: Node = null
var hud: CanvasLayer = null
var automation_manager: Node = null
var wave_manager: Node = null
var quest_manager: Node = null
var llm_client: Node = null
var _antivirus_stations: Array[Node] = []

var _game_started: bool = false
var _paused: bool = false
var _redraw_accum: float = 0.0

# Click-to-move state
var _move_path: Array[Vector2i] = []
var _pending_interact_cell: Vector2i = Vector2i(-1, -1)
var _pending_tool_cell: Vector2i = Vector2i(-1, -1)

func _ready() -> void:
	_setup_autoloads()
	
	# Create managers
	automation_manager = preload("res://systems/AutomationManager.gd").new()
	automation_manager.name = "AutomationManager"
	add_child(automation_manager)
	
	wave_manager = preload("res://systems/WaveManager.gd").new()
	wave_manager.name = "WaveManager"
	add_child(wave_manager)
	
	quest_manager = preload("res://systems/QuestManager.gd").new()
	quest_manager.name = "QuestManager"
	add_child(quest_manager)
	
	llm_client = preload("res://systems/LLMClient.gd").new()
	llm_client.name = "LLMClient"
	add_child(llm_client)
	
	_load_or_new_game()
	
	# Create HUD
	hud = preload("res://ui/HUD.gd").new()
	hud.name = "HUD"
	add_child(hud)
	
	# Create player
	_create_player()
	
	# Create modals
	var drone_painter = preload("res://ui/DronePainterModal.tscn").instantiate()
	drone_painter.name = "DronePainterModal"
	if drone_painter.has_signal("drone_compiled"):
		drone_painter.drone_compiled.connect(_on_drone_compiled)
	add_child(drone_painter)
	
	var terminal_quiz = preload("res://ui/TerminalQuizModal.tscn").instantiate()
	terminal_quiz.name = "TerminalQuizModal"
	add_child(terminal_quiz)
	
	var npc_dialog = preload("res://ui/NPCDialogModal.tscn").instantiate()
	npc_dialog.name = "NPCDialogModal"
	add_child(npc_dialog)
	
	automation_manager._world = self
	wave_manager._world = self
	
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	add_to_group("world")
	world_grid.add_to_group("world")
	firewall_scanner.add_to_group("world")
	
	_update_glitch_shader(GameState.gpu_hp)
	AudioManager.play_music(AudioManager.MusicTrack.MENU)

func _setup_autoloads() -> void:
	randomize()
	EventBus.open_terminal_quiz.connect(_on_open_terminal)
	EventBus.open_npc_dialog.connect(_on_open_npc_dialog)
	EventBus.open_drone_painter.connect(_on_open_drone_painter)
	EventBus.drone_compiled.connect(_on_drone_compiled)
	EventBus.player_modules_changed.connect(_on_player_modules_changed)

func _on_player_modules_changed(_cpu: float, gpu: float, _power: float) -> void:
	_update_glitch_shader(gpu)

func _update_glitch_shader(gpu: float) -> void:
	if glitch_overlay == null:
		return
	var mat := glitch_overlay.material as ShaderMaterial
	if mat == null:
		return
	if gpu < 50.0:
		var strength := clampf((50.0 - gpu) / 50.0, 0.15, 1.0)
		mat.set_shader_parameter("glitch_strength", strength)
	else:
		mat.set_shader_parameter("glitch_strength", 0.0)

func _load_or_new_game() -> void:
	var save_data = SaveManager.load_game()
	if not save_data.is_empty():
		GameState.from_dict(save_data)
		_apply_loaded_state()
		EventBus.notification_requested.emit("Сохранение загружено", false)
	else:
		_new_game()

func _new_game() -> void:
	GameState.day = 1
	GameState.wave = 0
	GameState.phase = "day"
	GameState.phase_time = [115.0, 95.0, 65.0, 55.0][GameState.difficulty]
	GameState.credits = [90, 45, 35, 25][GameState.difficulty]
	GameState.seeds = 8
	GameState.corn = 0
	GameState.patches = 0
	GameState.chips = 0
	GameState.player_hp = 100.0
	GameState.player_max_hp = 100.0
	GameState.house_hp = 100.0
	GameState.house_max_hp = 100.0
	GameState.player_position = Vector2(7.5, 8.5)
	GameState.unlocked_plots = [true, false, false, false, false, false, false, false]
	GameState.plot_buildings = [-1, -1, -1, -1, -1, -1, -1, -1]
	GameState.tiles.clear()
	GameState.enemies.clear()
	GameState.projectiles.clear()
	GameState.hero_class = 0
	GameState.weapon_index = 0
	GameState.hero_owned = [0]
	GameState.weapons_owned = [0]
	GameState.planted = 0
	GameState.harvested = 0
	GameState.killed = 0
	GameState.wave_victory = false
	GameState.quest_generator_started = false
	GameState.quest_generator_done = false
	GameState.solved_terminals.clear()
	GameState.drone_pixels.resize(256)
	GameState.drone_pixels.fill(0)
	GameState.drones_owned = 0
	GameState.conveyor_nodes.clear()
	GameState.factory_recipes.clear()
	GameState.last_save_time = Time.get_unix_time_from_system()
	GameState.idle_mode_enabled = true
	
	# Initialize farm area
	for x in range(4, 16):
		for y in range(8, 18):
			var key = "%d,%d" % [x, y]
			GameState.tiles[key] = {"soil": true, "growth": -1.0, "build": ""}
	
	_apply_loaded_state()
	EventBus.notification_requested.emit("Посади семена: выбери руку (1) и нажми на землю рядом", false)

func _apply_loaded_state() -> void:
	world_grid.unlocked_plots = GameState.unlocked_plots
	world_grid.plot_buildings = GameState.plot_buildings
	world_grid._sync_walkability()
	
	for i in range(8):
		if GameState.unlocked_plots[i]:
			world_grid._reveal_plot_ground(i)
	
	for key in GameState.conveyor_nodes:
		var node = GameState.conveyor_nodes[key]
		var parts = key.split(",")
		var cell = Vector2i(int(parts[0]), int(parts[1]))
		var atlas = _get_building_atlas_from_node(node)
		world_grid.build_layer.set_cell(cell, 0, atlas)
	
	for i in range(8):
		if GameState.plot_buildings[i] >= 0:
			_place_plot_building(i, GameState.plot_buildings[i])
	
	# Spawn antivirus stations from saved state
	for key in GameState.conveyor_nodes:
		var node = GameState.conveyor_nodes[key]
		if node.get("type", "") == "antivirus":
			var parts = key.split(",")
			var cell = Vector2i(int(parts[0]), int(parts[1]))
			_spawn_antivirus_station(cell)
	
	wave_manager.day = GameState.day
	wave_manager.wave = GameState.wave
	wave_manager.phase = GameState.phase
	wave_manager.phase_time = GameState.phase_time
	wave_manager.raid_spawn = GameState.raid_spawn
	wave_manager.spawn_timer = GameState.spawn_timer
	
	if GameState.idle_mode_enabled and GameState.last_save_time > 0:
		var current_time = Time.get_unix_time_from_system()
		var elapsed = current_time - GameState.last_save_time
		var offline = SaveManager.calculate_offline_progress(current_time)
		if elapsed > 60:
			GameState.add_corn(offline.corn)
			GameState.add_patches(offline.patches)
			GameState.add_chips(offline.chips)
			GameState.add_credits(offline.credits)
			EventBus.notification_requested.emit("Офлайн-прогресс: +%d кукурузы, +%d патчей, +%d кредитов" % [offline.corn, offline.patches, offline.credits], false)
	
	_game_started = true
	world_grid.queue_redraw()

func _create_player() -> void:
	var player_scene = preload("res://entities/player/Player.tscn")
	player = player_scene.instantiate()
	player.global_position = GameState.player_position * GameState.TILE_SIZE
	player.name = "Player"
	add_child(player)
	player.add_to_group("player")
	player.world_grid = world_grid
	
	player.set("hp", GameState.player_hp)
	player.set("max_hp", GameState.player_max_hp)
	player.set("current_weapon", GameState.weapon_index)
	player.set("face_direction", GameState.player_face)
	player.set("invincibility", GameState.player_invincibility)
	
	# Attach Camera2D to follow player within map bounds
	if player.get_node_or_null("Camera2D") == null:
		var cam := Camera2D.new()
		cam.name = "Camera2D"
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = GameState.MAP_SIZE.x * GameState.TILE_SIZE
		cam.limit_bottom = GameState.MAP_SIZE.y * GameState.TILE_SIZE
		cam.position_smoothing_enabled = true
		cam.position_smoothing_speed = 8.0
		player.add_child(cam)

func _place_plot_building(plot_index: int, building_type: int) -> void:
	var rect = world_grid.get_plot_rect(plot_index)
	var bx = rect.position.x + 11
	var by = rect.position.y + 4
	var atlas: Vector2i = world_grid._get_building_atlas(building_type)
	
	for y in range(2):
		for x in range(3):
			var cell = Vector2i(bx + x, by + y)
			world_grid.build_layer.set_cell(cell, 0, atlas)

func _get_building_atlas_from_node(node: Dictionary) -> Vector2i:
	match node.get("type", ""):
		"belt": return world_grid.BuildAtlas["BELT"]
		"factory": return world_grid.BuildAtlas["FACTORY"]
		"turret": return world_grid.BuildAtlas["TURRET"]
	return world_grid.BuildAtlas["HOUSE"]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			_toggle_pause()
			return
		
		if not _game_started or _paused:
			return
		
		# Cancel click-to-move if player uses WASD/Arrow keys
		if event.is_action("move_up") or event.is_action("move_down") or event.is_action("move_left") or event.is_action("move_right"):
			_clear_move_path()
		
		# Tool selection 1-5
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			var tool: int = event.keycode - KEY_1
			if hud != null:
				hud._on_tool_selected(tool)
			EventBus.notification_requested.emit("Инструмент: %s" % ["Рука", "Конвейер", "Турель", "Выстрел", "Снести"][tool], false)
		elif event.keycode == KEY_6:
			if hud != null:
				hud.selected_tool = 5
				for i in range(hud.tool_buttons.size()):
					hud.tool_buttons[i].button_pressed = false
			EventBus.notification_requested.emit("Инструмент: Завод (8 кр)", false)
		elif event.keycode == KEY_7:
			if hud != null:
				hud._on_tool_selected(6)
			EventBus.notification_requested.emit("Инструмент: Антивирус (30 кр)", false)
		elif event.keycode == KEY_B:
			if hud != null:
				hud._show_shop()
		elif event.keycode == KEY_L:
			if hud != null:
				hud._show_land()
		elif event.keycode == KEY_E:
			if hud != null:
				hud._show_buildings()
		elif event.keycode == KEY_Q:
			# Weapon switch is handled by Player._unhandled_input; update HUD label if needed
			pass
		elif event.keycode == KEY_R:
			var mouse_pos = get_global_mouse_position()
			var cell = world_grid.world_to_cell(mouse_pos)
			if automation_manager.has_method("rotate_belt") and automation_manager.rotate_belt(cell):
				world_grid.queue_redraw()
	
	# Click handling
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _game_started and not _paused:
			if get_viewport().gui_get_hovered_control() != null:
				return
			var tool: int = hud.selected_tool if hud else 0
			if tool == 3:  # Shoot tool is handled by Player
				return
			var mouse_pos = get_global_mouse_position()
			_handle_world_click(mouse_pos)

func _clear_move_path() -> void:
	_move_path.clear()
	_pending_interact_cell = Vector2i(-1, -1)
	_pending_tool_cell = Vector2i(-1, -1)
	if world_grid != null:
		world_grid.active_move_path = []
		world_grid.queue_redraw()

func _is_interactable_cell(cell: Vector2i) -> bool:
	if world_grid.terminal_positions.has(cell):
		return true
	if cell == world_grid.shop_position or cell == world_grid.workshop_position or cell == world_grid.bunker_position:
		return true
	var key := "%d,%d" % [cell.x, cell.y]
	if GameState.conveyor_nodes.has(key) and GameState.conveyor_nodes[key].get("type", "") == "factory":
		return true
	return false

func _interact_at(cell: Vector2i) -> void:
	# 1. Terminals
	var t_idx: int = world_grid.terminal_positions.find(cell)
	if t_idx >= 0:
		EventBus.open_terminal_quiz.emit("terminal_%d" % t_idx)
		return
	
	# 2. Shop
	if cell == world_grid.shop_position:
		if hud != null:
			hud._show_shop()
		return
	
	# 3. Workshop (Drone Painter)
	if cell == world_grid.workshop_position:
		EventBus.open_drone_painter.emit()
		return
	
	# 4. Bunker
	if cell == world_grid.bunker_position:
		EventBus.notification_requested.emit(
			"Бункер: кукурузы %d, патчей %d, чипов %d" % [GameState.corn, GameState.patches, GameState.chips],
			false
		)
		return
	
	# 5. Factory (cycle recipe)
	var key := "%d,%d" % [cell.x, cell.y]
	if GameState.conveyor_nodes.has(key) and GameState.conveyor_nodes[key].get("type", "") == "factory":
		var current_recipe: int = int(GameState.factory_recipes.get(key, 0))
		var next_recipe := (current_recipe + 1) % 3
		GameState.factory_recipes[key] = next_recipe
		GameState.conveyor_nodes[key]["recipe"] = next_recipe
		var recipe_names := ["Патчи (2 кукурузы)", "Чипы (3 кукурузы)", "Патроны (1 кукуруза)"]
		EventBus.notification_requested.emit("Рецепт завода: %s" % recipe_names[next_recipe], false)

func _handle_world_click(world_pos: Vector2) -> void:
	var cell: Vector2i = world_grid.world_to_cell(world_pos)
	var player_cell: Vector2i = world_grid.world_to_cell(player.global_position)
	
	# Check ownership first
	if not world_grid.is_cell_owned(cell):
		EventBus.notification_requested.emit("Участок не открыт. Нажми L, чтобы купить землю.", true)
		return
	
	# Check if clicking house
	if world_grid.house_rect.has_point(cell):
		EventBus.notification_requested.emit("Это изба — защищай её от врагов", false)
		return
	
	# Interactable objects (Terminals, Shop, Workshop, Bunker, Factory)
	if _is_interactable_cell(cell):
		if Vector2(cell).distance_to(Vector2(player_cell)) <= 2.5:
			_clear_move_path()
			_interact_at(cell)
		else:
			var target_cell: Vector2i = world_grid.find_adjacent_walkable(cell, player_cell)
			if target_cell != Vector2i(-1, -1):
				var path: Array = world_grid.find_path(player_cell, target_cell)
				if not path.is_empty():
					_move_path = path
					_pending_interact_cell = cell
					_pending_tool_cell = Vector2i(-1, -1)
					world_grid.active_move_path = path
					world_grid.queue_redraw()
					return
			EventBus.notification_requested.emit("Подойди ближе к объекту", true)
		return
	
	# Distant empty ground or distant tile -> click-to-move
	if Vector2(cell).distance_to(Vector2(player_cell)) > 3.0:
		var path: Array = world_grid.find_path(player_cell, cell)
		if path.is_empty():
			var adj: Vector2i = world_grid.find_adjacent_walkable(cell, player_cell)
			if adj != Vector2i(-1, -1):
				path = world_grid.find_path(player_cell, adj)
		if not path.is_empty():
			_move_path = path
			_pending_interact_cell = Vector2i(-1, -1)
			var tool: int = hud.selected_tool if hud else 0
			_pending_tool_cell = cell if tool == 0 else Vector2i(-1, -1)
			world_grid.active_move_path = path
			world_grid.queue_redraw()
		else:
			EventBus.notification_requested.emit("Подойди ближе к клетке", true)
		return
	
	var tool: int = hud.selected_tool if hud else 0
	var tile_key := "%d,%d" % [cell.x, cell.y]
	var tile: Dictionary = GameState.tiles.get(tile_key, {"soil": false, "growth": -1.0, "build": ""})
	
	match tool:
		0:  # Hand
			_handle_hand_tool(cell, tile, tile_key)
		1:  # Belt
			_handle_belt_tool(cell, tile, tile_key)
		2:  # Turret
			_handle_turret_tool(cell, tile, tile_key)
		6:  # Antivirus
			_handle_antivirus_tool(cell, tile, tile_key)
		3:  # Shoot - handled by player
			pass
		4:  # Demolish
			_handle_demolish_tool(cell, tile, tile_key)
		5:  # Factory (Tool 6)
			_handle_factory_tool(cell, tile, tile_key)

func _handle_hand_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "":
		EventBus.notification_requested.emit("Постройка цела. Выбери 5, чтобы убрать её.", false)
	elif tile["growth"] >= GameState.GROW_TIME:
		GameState.add_corn(2)
		GameState.add_credits(3)
		GameState.harvested += 1
		tile["growth"] = -1.0
		GameState.tiles[tile_key] = tile
		EventBus.notification_requested.emit("Урожай собран! +2 кукурузы, +3 кредита", false)
		AudioManager.play_sfx(AudioManager.SfxType.HARVEST)
	elif tile["growth"] >= 0:
		EventBus.notification_requested.emit("Растение ещё растёт — %.1f с" % (GameState.GROW_TIME - tile["growth"]), false)
	elif not tile["soil"]:
		tile["soil"] = true
		GameState.tiles[tile_key] = tile
		EventBus.notification_requested.emit("Земля вспахана", false)
		AudioManager.play_sfx(AudioManager.SfxType.PLANT)
	else:
		if GameState.seeds <= 0:
			EventBus.notification_requested.emit("Нет семян. Купи их в магазине (B).", true)
			return
		GameState.seeds -= 1
		GameState.planted += 1
		tile["growth"] = 0.0
		GameState.tiles[tile_key] = tile
		EventBus.resources_changed.emit(GameState.credits, GameState.corn, GameState.patches, GameState.chips, GameState.seeds)
		EventBus.notification_requested.emit("Кукуруза посажена", false)
		AudioManager.play_sfx(AudioManager.SfxType.PLANT)
	
	world_grid.queue_redraw()

func _handle_belt_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "" or tile["growth"] >= 0:
		EventBus.notification_requested.emit("Клетка занята", true)
		return
	
	if not GameState.spend_credits(2):
		EventBus.notification_requested.emit("Не хватает кредитов (нужно 2)", true)
		return
	
	tile["build"] = "conveyor"
	GameState.tiles[tile_key] = tile
	automation_manager.add_item_to_belt(cell, GameState.ItemType.NONE)
	world_grid.build_layer.set_cell(cell, 0, world_grid.BuildAtlas["BELT"])
	
	EventBus.notification_requested.emit("Конвейер установлен (R — поворот)", false)
	AudioManager.play_sfx(AudioManager.SfxType.BUILD)
	world_grid.queue_redraw()

func _handle_factory_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if not world_grid.factory_zone_rect.has_point(cell):
		EventBus.notification_requested.emit("Заводы можно ставить только в заводской зоне", true)
		return
	if tile["build"] != "" or tile["growth"] >= 0:
		EventBus.notification_requested.emit("Клетка занята", true)
		return
	if not GameState.spend_credits(8):
		EventBus.notification_requested.emit("Не хватает кредитов (нужно 8)", true)
		return
	
	tile["build"] = "factory"
	GameState.tiles[tile_key] = tile
	GameState.conveyor_nodes[tile_key] = {"type": "factory", "input_buffer": 0, "output_buffer": 0, "timer": 0.0, "recipe": 0}
	GameState.factory_recipes[tile_key] = 0
	world_grid.build_layer.set_cell(cell, 0, world_grid.BuildAtlas["FACTORY"])
	world_grid._sync_walkability()
	
	EventBus.notification_requested.emit("Завод установлен (клик по заводу — сменить рецепт)", false)
	AudioManager.play_sfx(AudioManager.SfxType.BUILD)
	world_grid.queue_redraw()

func _handle_turret_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "" or tile["growth"] >= 0:
		EventBus.notification_requested.emit("Клетка занята", true)
		return
	
	if not GameState.spend_credits(45):
		EventBus.notification_requested.emit("Не хватает кредитов (нужно 45)", true)
		return
	
	tile["build"] = "turret"
	GameState.tiles[tile_key] = tile
	GameState.conveyor_nodes[tile_key] = {
		"type": "turret",
		"ammo_buffer": 0,
	}
	world_grid.build_layer.set_cell(cell, 0, world_grid.BuildAtlas["TURRET"])
	
	EventBus.notification_requested.emit("Турель установлена", false)
	AudioManager.play_sfx(AudioManager.SfxType.BUILD)
	world_grid.queue_redraw()

func _handle_antivirus_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "" or tile.get("growth", -1.0) >= 0:
		EventBus.notification_requested.emit("Клетка занята", true)
		return
	
	if not GameState.spend_credits(30):
		EventBus.notification_requested.emit("Не хватает кредитов (нужно 30)", true)
		return
	
	tile["build"] = "antivirus"
	GameState.tiles[tile_key] = tile
	GameState.conveyor_nodes[tile_key] = {"type": "antivirus"}
	world_grid.build_layer.set_cell(cell, 0, world_grid.BuildAtlas["ANTIVIRUS"])
	_spawn_antivirus_station(cell)
	world_grid._sync_walkability()
	
	EventBus.notification_requested.emit("Антивирусная станция установлена", false)
	AudioManager.play_sfx(AudioManager.SfxType.BUILD)
	world_grid.queue_redraw()

func _spawn_antivirus_station(cell: Vector2i) -> void:
	var station = preload("res://entities/buildings/AntivirusStation.tscn").instantiate()
	station.global_position = world_grid.cell_to_world(cell) + Vector2(GameState.TILE_SIZE * 0.5, GameState.TILE_SIZE * 0.5)
	add_child(station)
	_antivirus_stations.append(station)

func _handle_demolish_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "":
		tile["build"] = ""
		GameState.tiles[tile_key] = tile
		
		if GameState.conveyor_nodes.has(tile_key):
			GameState.conveyor_nodes.erase(tile_key)
		if GameState.factory_recipes.has(tile_key):
			GameState.factory_recipes.erase(tile_key)
		
		# Remove antivirus station node if present
		if _antivirus_stations.size() > 0:
			for i in range(_antivirus_stations.size() - 1, -1, -1):
				var st = _antivirus_stations[i]
				if is_instance_valid(st) and world_grid.world_to_cell(st.global_position) == cell:
					st.queue_free()
					_antivirus_stations.remove_at(i)
		
		EventBus.notification_requested.emit("Постройка убрана", false)
		AudioManager.play_sfx(AudioManager.SfxType.DEMOLISH)
		world_grid.build_layer.erase_cell(cell)
		world_grid._sync_walkability()
		world_grid.queue_redraw()
	elif tile["growth"] >= 0:
		tile["growth"] = -1.0
		GameState.tiles[tile_key] = tile
		EventBus.notification_requested.emit("Растение удалено", false)
		world_grid.queue_redraw()

func _on_open_terminal(quiz_id: String) -> void:
	var terminal_idx = -1
	if quiz_id.begins_with("terminal_"):
		terminal_idx = int(quiz_id.get_slice("_", 1))
	
	if terminal_idx >= 0 and GameState.solved_terminals.has(terminal_idx):
		EventBus.notification_requested.emit("Узел уже защищён", false)
		return
	
	if GameState.patches < 1:
		EventBus.notification_requested.emit("Для ремонта нужен 1 патч. Собери производственную линию.", true)
		return
	
	var modal = get_node("TerminalQuizModal")
	if modal:
		modal.popup_centered()
		modal._open_quiz(quiz_id)

func _on_open_npc_dialog(npc_id: String) -> void:
	var modal = get_node("NPCDialogModal")
	if modal:
		modal.popup_centered()
		modal._open_dialog(npc_id)

func _on_open_drone_painter() -> void:
	var modal = get_node("DronePainterModal")
	if modal:
		modal.popup_centered()

func _on_drone_compiled(stats: Dictionary, texture: ImageTexture, role: int) -> void:
	var drone_scene = preload("res://entities/drones/HelperDrone.tscn")
	var drone = drone_scene.instantiate()
	drone.set_stats(stats, texture, role)
	add_child(drone)

func _toggle_pause() -> void:
	_paused = not _paused
	
	if _paused:
		Engine.time_scale = 0.0
		var pause_modal = preload("res://ui/PauseModal.gd").new()
		add_child(pause_modal)
		pause_modal.popup_centered()
	else:
		Engine.time_scale = 1.0

func _physics_process(delta: float) -> void:
	if not _game_started or _paused or player == null:
		return
	
	# Process click-to-move path
	if not _move_path.is_empty():
		var next_cell := _move_path[0]
		var target_pos: Vector2 = world_grid.cell_to_world(next_cell) + Vector2(GameState.TILE_SIZE * 0.5, GameState.TILE_SIZE * 0.5)
		var dir: Vector2 = target_pos - player.global_position
		if dir.length() > 1.0:
			var speed: float = float(player.get("move_speed")) * GameState.TILE_SIZE
			player.global_position = player.global_position.move_toward(target_pos, speed * delta)
			if absf(dir.x) > absf(dir.y):
				player.face_direction = Vector2i(signi(dir.x), 0)
			else:
				player.face_direction = Vector2i(0, signi(dir.y))
		else:
			player.global_position = target_pos
			_move_path.remove_at(0)
			world_grid.active_move_path = _move_path
			world_grid.queue_redraw()
			
			if _move_path.is_empty():
				var interact_cell := _pending_interact_cell
				var tool_cell := _pending_tool_cell
				_pending_interact_cell = Vector2i(-1, -1)
				_pending_tool_cell = Vector2i(-1, -1)
				if interact_cell != Vector2i(-1, -1):
					_interact_at(interact_cell)
				elif tool_cell != Vector2i(-1, -1):
					_handle_world_click(world_grid.cell_to_world(tool_cell) + Vector2(16, 16))

func _process(delta: float) -> void:
	if not _game_started or _paused:
		return
	
	GameState.game_time += delta
	
	# Update CRT glitch shader time
	if glitch_overlay != null:
		var mat := glitch_overlay.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("time", fmod(GameState.game_time, 1000.0))
	
	# Grow planted crops
	for key in GameState.tiles:
		var tile = GameState.tiles[key]
		if tile.get("growth", -1.0) >= 0.0 and tile["growth"] < GameState.GROW_TIME:
			tile["growth"] = minf(GameState.GROW_TIME, tile["growth"] + delta)
	
	# Periodic visual refresh for crop stages and conveyor items
	_redraw_accum += delta
	if _redraw_accum >= 0.25:
		_redraw_accum = 0.0
		world_grid.queue_redraw()
	
	GameState.last_save_time = Time.get_unix_time_from_system()

func _buy_plot(plot_index: int) -> bool:
	if plot_index < 0 or plot_index >= 8:
		return false
	if GameState.unlocked_plots[plot_index]:
		return false
	var cost: int = world_grid._get_plot_cost(plot_index)
	if not GameState.spend_credits(cost):
		return false
	GameState.unlocked_plots[plot_index] = true
	world_grid.unlocked_plots = GameState.unlocked_plots
	world_grid._reveal_plot_ground(plot_index)
	world_grid._sync_walkability()
	world_grid.queue_redraw()
	return true

func is_crop_ripe(cell: Vector2i) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	var tile = GameState.tiles.get(key)
	if tile == null:
		return false
	return tile["growth"] >= GameState.GROW_TIME

func harvest_crop(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	var tile = GameState.tiles.get(key)
	if tile:
		tile["growth"] = -1.0
		GameState.tiles[key] = tile
		world_grid.queue_redraw()

func plant_crop(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	var tile = GameState.tiles.get(key, {"soil": true, "growth": -1.0, "build": ""})
	tile["soil"] = true
	tile["growth"] = 0.0
	GameState.tiles[key] = tile
	world_grid.queue_redraw()

func remove_building(cell: Vector2i) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	if GameState.conveyor_nodes.has(key):
		GameState.conveyor_nodes.erase(key)
	if GameState.factory_recipes.has(key):
		GameState.factory_recipes.erase(key)
	world_grid.build_layer.erase_cell(cell)
	world_grid._sync_walkability()
	world_grid.queue_redraw()
	return true

func get_conveyor_nodes() -> Dictionary:
	return GameState.conveyor_nodes

func get_save_data() -> Dictionary:
	return GameState.to_dict()
