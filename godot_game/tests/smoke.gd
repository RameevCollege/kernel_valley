extends SceneTree
class_name SmokeTest

var errors = 0
var test_scene: Node = null

var GameStateClass
var EventBusClass
var SaveManagerClass
var AudioManagerClass

var game_state: Object
var event_bus: Object
var save_manager: Object
var audio_manager: Object

func check(ok: bool, label: String):
	if ok:
		print("PASS ", label)
	else:
		errors += 1
		printerr("FAIL ", label)

func _initialize():
	# Load autoload classes
	GameStateClass = load("res://autoload/GameState.gd")
	EventBusClass = load("res://autoload/EventBus.gd")
	SaveManagerClass = load("res://autoload/SaveManager.gd")
	AudioManagerClass = load("res://autoload/AudioManager.gd")
	
	call_deferred("run")

func run():
	# Use project.godot autoload singletons when present
	game_state = root.get_node_or_null("GameState")
	event_bus = root.get_node_or_null("EventBus")
	save_manager = root.get_node_or_null("SaveManager")
	audio_manager = root.get_node_or_null("AudioManager")
	if game_state == null:
		game_state = GameStateClass.new()
		game_state.name = "GameState"
		root.add_child(game_state)
	if event_bus == null:
		event_bus = EventBusClass.new()
		event_bus.name = "EventBus"
		root.add_child(event_bus)
	if save_manager == null:
		save_manager = SaveManagerClass.new()
		save_manager.name = "SaveManager"
		root.add_child(save_manager)
	if audio_manager == null:
		audio_manager = AudioManagerClass.new()
		audio_manager.name = "AudioManager"
		root.add_child(audio_manager)

	save_manager.delete_save()

	# Load main scene
	var main_scene = load("res://main.tscn")
	test_scene = main_scene.instantiate()
	root.add_child(test_scene)
	await process_frame
	
	# Get world instance
	var world = test_scene.get_node("WorldInstance")
	check(world != null, "World instance exists")
	
	# Wait for initialization
	await process_frame
	await process_frame
	
	# Test 1: Game started
	check(world._game_started == true, "Game started")
	check(world.world_grid != null, "WorldGrid exists")
	check(world.automation_manager != null, "AutomationManager exists")
	check(world.wave_manager != null, "WaveManager exists")
	check(world.quest_manager != null, "QuestManager exists")
	
	# Test 2: Player exists
	var player = world.get_node("Player")
	check(player != null, "Player exists")
	check(player.is_in_group("player"), "Player in group")
	
	# Test 3: HUD exists
	var hud = world.get_node("HUD")
	check(hud != null, "HUD exists")
	
	# Test 4: Plant and harvest
	var automation = world.automation_manager
	var grid = world.world_grid
	
	# Move player to farm area
	player.global_position = Vector2(10.5, 9.5) * GameStateClass.TILE_SIZE
	await process_frame
	
	# Simulate hand tool (tool 0) - plant
	hud.selected_tool = 0
	hud._on_tool_selected(0)
	
	# Click to plant
	var tile_pos = Vector2(10.5, 10.5) * GameStateClass.TILE_SIZE
	world._handle_world_click(tile_pos)
	await process_frame
	check(game_state.planted == 1 and game_state.seeds == 7, "Plant seed")
	
	# Wait for growth
	world._process(20.1)
	await process_frame
	
	# Harvest
	world._handle_world_click(tile_pos)
	await process_frame
	check(game_state.harvested == 1 and game_state.corn >= 1, "Harvest")
	
	# Test 5: Place turret
	hud.selected_tool = 2
	hud._on_tool_selected(2)
	game_state.credits = 100
	world._handle_world_click(Vector2(11.5, 10.5) * GameStateClass.TILE_SIZE)
	await process_frame
	var tile_key = "11,10"
	check(game_state.tiles.has(tile_key) and game_state.tiles[tile_key]["build"] == "turret", "Turret placed")
	
	# Test 6: Conveyor chain
	var belt1_pos = Vector2(9, 5) * GameStateClass.TILE_SIZE
	var belt2_pos = Vector2(10, 5) * GameStateClass.TILE_SIZE
	
	# Set up crop at 11,5
	game_state.tiles["11,5"] = {"soil": true, "growth": 20.0, "build": ""}
	
	# Move player near belt cells
	player.global_position = Vector2(9.5, 5.5) * GameStateClass.TILE_SIZE
	await process_frame
	
	# Place belts
	hud.selected_tool = 1
	hud._on_tool_selected(1)
	game_state.credits = 500
	
	world._handle_world_click(belt1_pos)
	await process_frame
	world._handle_world_click(belt2_pos)
	await process_frame
	
	# Check conveyor auto-harvest
	var before_crop = game_state.corn
	automation._step_belts()
	automation._step_belts()
	await process_frame
	
	check(game_state.tiles["9,5"]["build"] == "conveyor", "Belt 1 placed")
	check(game_state.tiles["10,5"]["build"] == "conveyor", "Belt 2 placed")
	
	# Test 7: Buy adjacent plot
	world._buy_plot(1)
	await process_frame
	check(game_state.unlocked_plots[1] and game_state.credits == 346, "Adjacent plot purchase")
	
	# Test 8: Wave system
	world.wave_manager.wave = 9
	world.wave_manager._start_wave()
	await process_frame
	check(world.wave_manager.wave == 10 and world.wave_manager.phase == "raid" and world.wave_manager.raid_spawn > 0, "Tenth wave started")
	
	# Test 9: Boss spawn and defeat
	world.wave_manager.raid_spawn = 1
	world.wave_manager._spawn_enemy()
	await process_frame
	var enemies = world.wave_manager._get_living_enemies()
	check(enemies.size() > 0, "Boss spawned")
	
	if enemies.size() > 0:
		var boss = enemies[0]
		boss.take_damage(99999, boss.global_position)
		boss.take_damage(99999, boss.global_position)
		boss.take_damage(99999, boss.global_position)
		await process_frame
		check(game_state.weapon_index == 5 and game_state.weapons_owned.has(5), "Boss drops biome weapon")
	
	# Test 10: Victory
	enemies.clear()
	world.wave_manager.raid_spawn = 0
	world.wave_manager._end_wave()
	await process_frame
	check(game_state.wave_victory, "Victory achieved")
	
	# Test 11: Save and load
	game_state.credits = 777
	save_manager.save_game(game_state.to_dict(), false)
	await process_frame
	
	game_state.credits = 12
	var loaded = save_manager.load_game()
	check(loaded.has("credits") and loaded["credits"] == 777, "Save/Load credits")
	check(loaded.has("wave_victory") and loaded["wave_victory"] == true, "Save/Load wave victory")
	check(loaded.has("unlocked_plots") and loaded["unlocked_plots"][1] == true, "Save/Load plot")
	check(loaded.has("weapon_index") and loaded["weapon_index"] == 5, "Save/Load weapon")
	
	# Test 12: Modular damage
	game_state.cpu_hp = 100.0
	game_state.gpu_hp = 100.0
	game_state.power_hp = 100.0
	event_bus.player_modules_changed.emit(100.0, 100.0, 100.0)
	await process_frame
	
	game_state.damage_module("gpu", 60.0)
	await process_frame
	check(game_state.gpu_hp == 40.0, "GPU damage applied")
	check(game_state.get_glitch_strength() > 0.0, "Glitch shader activated")
	
	game_state.damage_module("power", 60.0)
	await process_frame
	check(game_state.get_movement_speed_multiplier() == 0.65, "Power damage reduces speed")
	
	# Test 13: Drone painter stats
	var painter = world.get_node("DronePainterModal")
	if painter:
		painter.pixels.resize(256)
		painter.pixels.fill(0)
		painter.pixels[0] = 1
		painter.pixels[1] = 1
		painter.pixels[2] = 2
		painter.pixels[3] = 3
		painter.pixels[4] = 4
		painter._update_stats()
		await process_frame
		
		var stats = painter._calculate_stats()
		check(stats["speed"] == 65.0, "Drone speed calculation")
		check(stats["armor"] == 11.5, "Drone armor calculation")
		check(stats["carry"] == 1, "Drone carry calculation")
		check(stats["damage"] == 2.4, "Drone damage calculation")
	
	# Test 14: Terminal quiz logic
	var quiz_modal = world.get_node("TerminalQuizModal")
	if quiz_modal:
		quiz_modal._open_quiz("terminal_0")
		await process_frame
		check(quiz_modal.current_quiz != null, "Quiz loaded")
		check(quiz_modal.current_quiz.correct_index == 1, "Quiz correct answer")
		
		quiz_modal._open_quiz("logic_gate_0")
		await process_frame
		check(quiz_modal.current_quiz.is_logic_gate_puzzle, "Logic gate puzzle loaded")
		check(quiz_modal.current_quiz.logic_gate_type == "AND", "Logic gate type AND")
	
	# Test 15: Quest system
	check(game_state.quest_generator_started == false, "Generator quest not started")
	
	world.quest_manager.start_quest("generator")
	await process_frame
	check(game_state.quest_generator_started == true, "Generator quest started")
	
	game_state.patches = 2
	game_state.credits = 5
	world.quest_manager.advance_quest("generator", game_state)
	await process_frame
	check(game_state.quest_generator_done == true, "Generator quest completed")
	check(game_state.house_max_hp == 150.0, "Generator quest reward: house upgrade")
	check(game_state.credits >= 10, "Generator quest reward: credits")
	
	# Test 16: Save validation - corrupted save
	var corrupted = {"version": 999, "credits": "not_a_number"}
	var file = FileAccess.open(save_manager.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(corrupted))
	file.close()
	
	var loaded_corrupt = save_manager.load_game()
	check(loaded_corrupt.is_empty(), "Corrupted save rejected")
	
	# Test 17: LLM fallback
	var llm = world.llm_client
	llm.ask_npc("junior", "Test message")
	await process_frame
	await process_frame
	
	# Test 18: Idle mode offline progress
	game_state.idle_mode_enabled = true
	save_manager.save_game(game_state.to_dict(), false)
	var offline = save_manager.calculate_offline_progress(Time.get_unix_time_from_system() + 3600)
	check(offline.elapsed_seconds > 0, "Offline progress calculated")
	
	# Test 19: Player weapon switching and shooting
	game_state.weapons_owned.assign([0, 1])
	player.current_weapon = 0
	player.shoot_cooldown = 0.0
	player._switch_weapon()
	check(player.current_weapon == 1, "Player switched weapon")
	var before_children = world.get_child_count()
	player._shoot(Vector2.RIGHT)
	await process_frame
	check(world.get_child_count() > before_children, "Player shoot spawned projectile(s)")
	
	# Test 20: GameState round-trip with enemies and projectiles
	var sample_enemies: Array[Dictionary] = [{"type": "ddos", "hp": 6.0, "x": 100.0, "y": 200.0}]
	var sample_projectiles: Array[Dictionary] = [{"x": 50.0, "y": 60.0, "dx": 1.0, "dy": 0.0, "damage": 3.0}]
	game_state.enemies.assign(sample_enemies)
	game_state.projectiles.assign(sample_projectiles)
	var snapshot: Dictionary = game_state.to_dict()
	var json_roundtrip: Variant = JSON.parse_string(JSON.stringify(snapshot))
	check(json_roundtrip is Dictionary, "GameState JSON round-trip parsed")
	if json_roundtrip is Dictionary:
		game_state.enemies.clear()
		game_state.projectiles.clear()
		game_state.from_dict(json_roundtrip)
		check(game_state.enemies.size() == 1 and game_state.enemies[0]["type"] == "ddos", "GameState enemies round-trip")
		check(game_state.projectiles.size() == 1 and game_state.projectiles[0]["damage"] == 3.0, "GameState projectiles round-trip")
	
	print("TEST_ERRORS=", errors)
	quit(1 if errors else 0)