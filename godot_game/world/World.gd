extends Node2D
class_name World

@onready var world_grid: Node2D = $WorldGrid
@onready var firewall_scanner: Node2D = $FirewallZone

var player: Node = null
var hud: CanvasLayer = null
var automation_manager: Node = null
var wave_manager: Node = null
var quest_manager: Node = null
var llm_client: Node = null

var _game_started: bool = false
var _paused: bool = false

func _ready() -> void:
	# Initialize singletons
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
	
	# Load save or start new
	_load_or_new_game()
	
	# Create HUD
	hud = preload("res://ui/HUD.gd").new()
	hud.name = "HUD"
	add_child(hud)
	
	# Create player
	_create_player()
	
	# Create drone painter modal
	var drone_painter = preload("res://ui/DronePainterModal.tscn").instantiate()
	drone_painter.name = "DronePainterModal"
	add_child(drone_painter)
	
	# Create terminal quiz modal
	var terminal_quiz = preload("res://ui/TerminalQuizModal.tscn").instantiate()
	terminal_quiz.name = "TerminalQuizModal"
	add_child(terminal_quiz)
	
	# Create NPC dialog modal
	var npc_dialog = preload("res://ui/NPCDialogModal.tscn").instantiate()
	npc_dialog.name = "NPCDialogModal"
	add_child(npc_dialog)
	
	# Set world reference for automation
	automation_manager._world = self
	
	# Setup input
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	# Add to groups
	add_to_group("world")
	world_grid.add_to_group("world")
	firewall_scanner.add_to_group("world")
	
	# Start day music
	AudioManager.play_music(AudioManager.MusicTrack.MENU)

func _setup_autoloads() -> void:
	# Ensure GameState is initialized
	randomize()
	
	# Connect signals
	EventBus.open_terminal_quiz.connect(_on_open_terminal)
	EventBus.open_npc_dialog.connect(_on_open_npc_dialog)
	EventBus.open_drone_painter.connect(_on_open_drone_painter)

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
	# Update world grid
	world_grid.unlocked_plots = GameState.unlocked_plots
	world_grid.plot_buildings = GameState.plot_buildings
	world_grid._sync_walkability()
	
	# Reveal owned plots ground
	for i in range(8):
		if GameState.unlocked_plots[i]:
			world_grid._reveal_plot_ground(i)
	
	# Rebuild buildings
	for key in GameState.conveyor_nodes:
		var node = GameState.conveyor_nodes[key]
		var parts = key.split(",")
		var cell = Vector2i(int(parts[0]), int(parts[1]))
		var atlas = _get_building_atlas_from_node(node)
		world_grid.build_layer.set_cell(cell, 0, atlas)
	
	# Rebuild plot buildings
	for i in range(8):
		if GameState.plot_buildings[i] >= 0:
			_place_plot_building(i, GameState.plot_buildings[i])
	
	# Update wave manager
	wave_manager.day = GameState.day
	wave_manager.wave = GameState.wave
	wave_manager.phase = GameState.phase
	wave_manager.phase_time = GameState.phase_time
	wave_manager.raid_spawn = GameState.raid_spawn
	wave_manager.spawn_timer = GameState.spawn_timer
	
	# Calculate offline progress
	if GameState.idle_mode_enabled and GameState.last_save_time > 0:
		var current_time = Time.get_unix_time_from_system()
		var elapsed = current_time - GameState.last_save_time
		var offline = SaveManager.calculate_offline_progress(current_time)
		if elapsed > 60:  # Only if more than a minute
			GameState.add_corn(offline.corn)
			GameState.add_patches(offline.patches)
			GameState.add_chips(offline.chips)
			GameState.add_credits(offline.credits)
			EventBus.notification_requested.emit("Офлайн-прогресс: +%d кукурузы, +%d патчей, +%d кредитов" % [offline.corn, offline.patches, offline.credits], false)
	
	_game_started = true

func _create_player() -> void:
	var player_scene = preload("res://entities/player/Player.tscn")
	player = player_scene.instantiate()
	player.global_position = GameState.player_position * GameState.TILE_SIZE
	player.name = "Player"
	add_child(player)
	player.add_to_group("player")
	
	# Set world reference
	player.world_grid = world_grid
	
	# Sync player state
	player.set("hp", GameState.player_hp)
	player.set("max_hp", GameState.player_max_hp)
	player.set("current_weapon", GameState.weapon_index)
	player.set("face_direction", GameState.player_face)
	player.set("invincibility", GameState.player_invincibility)

func _place_plot_building(plot_index: int, building_type: int) -> void:
	var building_names = ["Таверна", "Оружейная", "Лавка семян", "Лаборатория", "Мастерская", "Майнер", "Башня"]
	var rect = world_grid.get_plot_rect(plot_index)
	var bx = rect.position.x + 11
	var by = rect.position.y + 4
	
	# Draw building outline
	for y in range(2):
		for x in range(3):
			var cell = Vector2i(bx + x, by + y)
			world_grid.build_layer.set_cell(cell, 0, Vector2i(5, 1), Color("28324d"))
	
	# Label
	# Note: In production, use a Label node instead of draw_string

func _get_building_atlas_from_node(node: Dictionary) -> Vector2i:
	match node["type"]:
		"belt": return Vector2i(0, 1)
		"factory": return Vector2i(7, 0)
		"turret": return Vector2i(2, 1)
	return Vector2i(0, 0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			_toggle_pause()
			return
		
		if not _game_started or _paused:
			return
		
		# Tool selection
		if event.keycode >= KEY_1 and event.keycode <= KEY_5:
			var tool = event.keycode - KEY_1
			EventBus.notification_requested.emit("Инструмент: %s" % ["Рука", "Конвейер", "Турель", "Выстрел", "Снести"][tool], false)
			# HUD handles tool selection
		
		elif event.keycode == KEY_Q:
			# Switch weapon - handled by player
			pass
		
		elif event.keycode == KEY_R:
			# Rotate belt
			var mouse_pos = get_global_mouse_position()
			var cell = world_grid.world_to_cell(mouse_pos)
			automation_manager.add_item_to_belt(cell, GameState.ItemType.CORN)
	
	# Click handling
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _game_started and not _paused:
			var mouse_pos = get_global_mouse_position()
			_handle_world_click(mouse_pos)

func _handle_world_click(world_pos: Vector2) -> void:
	var cell = world_grid.world_to_cell(world_pos)
	var player_cell = world_grid.world_to_cell(player.global_position)
	
	# Check distance
	if cell.distance_to(player_cell) > 3:
		EventBus.notification_requested.emit("Подойди ближе к клетке", true)
		return
	
	# Check ownership
	if not world_grid.is_cell_owned(cell):
		EventBus.notification_requested.emit("Участок не открыт. Нажми L, чтобы купить землю.", true)
		return
	
	# Check if clicking house
	if world_grid.house_rect.has_point(cell):
		EventBus.notification_requested.emit("Это изба — защищай её от врагов", false)
		return
	
	# Get selected tool from HUD
	var tool = hud.selected_tool if hud else 0
	
	var tile_key = "%d,%d" % [cell.x, cell.y]
	var tile = GameState.tiles.get(tile_key, {"soil": false, "growth": -1.0, "build": ""})
	
	match tool:
		0:  # Hand
			_handle_hand_tool(cell, tile, tile_key)
		1:  # Belt
			_handle_belt_tool(cell, tile, tile_key)
		2:  # Turret
			_handle_turret_tool(cell, tile, tile_key)
		3:  # Shoot - handled by player
			pass
		4:  # Demolish
			_handle_demolish_tool(cell, tile, tile_key)

func _handle_hand_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "":
		EventBus.notification_requested.emit("Постройка цела. Выбери 5, чтобы убрать её.", false)
	elif tile["growth"] >= GameState.GROW_TIME:
		# Harvest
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
	
	# Add to automation
	automation_manager.add_item_to_belt(cell, GameState.ItemType.NONE)
	
	EventBus.notification_requested.emit("Конвейер установлен (R — поворот)", false)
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
	
	# Add to automation
	var key = "%d,%d" % [cell.x, cell.y]
	GameState.conveyor_nodes[key] = {
		"type": "turret",
		"ammo_buffer": 0,
	}
	
	EventBus.notification_requested.emit("Турель установлена", false)
	AudioManager.play_sfx(AudioManager.SfxType.BUILD)
	world_grid.queue_redraw()

func _handle_demolish_tool(cell: Vector2i, tile: Dictionary, tile_key: String) -> void:
	if tile["build"] != "":
		tile["build"] = ""
		GameState.tiles[tile_key] = tile
		
		# Remove from automation
		var key = "%d,%d" % [cell.x, cell.y]
		if GameState.conveyor_nodes.has(key):
			GameState.conveyor_nodes.erase(key)
		if GameState.factory_recipes.has(key):
			GameState.factory_recipes.erase(key)
		
		EventBus.notification_requested.emit("Постройка убрана", false)
		AudioManager.play_sfx(AudioManager.SfxType.DEMOLISH)
		world_grid.build_layer.erase_cell(cell)
		world_grid._sync_walkability()
	elif tile["growth"] >= 0:
		tile["growth"] = -1.0
		GameState.tiles[tile_key] = tile
		EventBus.notification_requested.emit("Растение удалено", false)
		world_grid.queue_redraw()

func _on_open_terminal(quiz_id: String) -> void:
	# Check if terminal already solved
	var terminal_idx = -1
	if quiz_id.begins_with("terminal_"):
		terminal_idx = int(quiz_id.get_slice("_", 1))
	
	if terminal_idx >= 0 and GameState.solved_terminals.has(terminal_idx):
		EventBus.notification_requested.emit("Узел уже защищён", false)
		return
	
	# Check patches
	if GameState.patches < 1:
		EventBus.notification_requested.emit("Для ремонта нужен 1 патч. Собери производственную линию.", true)
		return
	
	# Open quiz modal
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

func _toggle_pause() -> void:
	_paused = not _paused
	
	if _paused:
		Engine.time_scale = 0.0
		var pause_modal = preload("res://ui/PauseModal.gd").new()
		add_child(pause_modal)
		pause_modal.popup_centered()
	else:
		Engine.time_scale = 1.0

func _process(delta: float) -> void:
	if not _game_started or _paused:
		return
	
	# Update GameState time
	GameState.game_time += delta
	
	# Auto-save
	GameState.last_save_time = Time.get_unix_time_from_system()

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

func plant_crop(cell: Vector2i) -> void:
	var key = "%d,%d" % [cell.x, cell.y]
	var tile = GameState.tiles.get(key, {"soil": true, "growth": -1.0, "build": ""})
	tile["soil"] = true
	tile["growth"] = 0.0
	GameState.tiles[key] = tile

func remove_building(cell: Vector2i) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	if GameState.conveyor_nodes.has(key):
		GameState.conveyor_nodes.erase(key)
	if GameState.factory_recipes.has(key):
		GameState.factory_recipes.erase(key)
	world_grid.build_layer.erase_cell(cell)
	world_grid._sync_walkability()
	return true

func get_conveyor_nodes() -> Dictionary:
	return GameState.conveyor_nodes

func get_save_data() -> Dictionary:
	return GameState.to_dict()