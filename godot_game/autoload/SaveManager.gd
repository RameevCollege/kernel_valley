extends Node

const SAVE_PATH: String = "user://kernel_valley_save_v2.json"
const SAVE_VERSION: int = 2
const AUTO_SAVE_INTERVAL: float = 15.0

var auto_save_timer: float = 0.0

func _ready() -> void:
	# Ensure user:// directory exists
	var dir = DirAccess.open("user://")
	if dir == null:
		DirAccess.make_dir_recursive_absolute("user://")

func _process(delta: float) -> void:
	auto_save_timer += delta
	if auto_save_timer >= AUTO_SAVE_INTERVAL:
		auto_save_timer = 0.0
		save_game(GameState.to_dict(), false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		save_game(GameState.to_dict(), false)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game(GameState.to_dict(), false)

func save_game(state_dict: Dictionary, show_notification: bool = true) -> bool:
	state_dict["version"] = SAVE_VERSION
	state_dict["last_save_time"] = Time.get_unix_time_from_system()
	
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		if show_notification:
			EventBus.notification_requested.emit("Ошибка записи сохранения!", true)
		return false
	
	file.store_string(JSON.stringify(state_dict, "\t"))
	file.close()
	
	if show_notification:
		EventBus.notification_requested.emit("Игра сохранена", false)
	EventBus.save_completed.emit(true)
	return true

func load_game() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		EventBus.load_completed.emit(false)
		return {}
	
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		EventBus.load_completed.emit(false)
		return {}
	
	var content: String = file.get_as_text()
	file.close()
	
	var parsed: Variant = JSON.parse_string(content)
	# Strict JSON validation: malformed JSON or non-dictionary root is rejected
	if parsed == null or not _validate_save(parsed):
		EventBus.notification_requested.emit("Сохранение повреждено. Создана новая деревня.", true)
		EventBus.load_completed.emit(false)
		return {}
	
	EventBus.load_completed.emit(true)
	return parsed

func _validate_save(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	
	var dict: Dictionary = data
	
	# Check version
	if int(dict.get("version", -1)) != SAVE_VERSION:
		return false
	
	# Check required numeric fields with bounds
	var required_fields: Dictionary = {
		"credits": [0, 1000000],
		"corn": [0, 100000],
		"patches": [0, 100000],
		"chips": [0, 100000],
		"seeds": [0, 100000],
		"day": [1, 10000],
		"wave": [0, 1000],
		"phase_time": [0.0, 10000.0],
		"raid_spawn": [0, 1000],
		"spawn_timer": [0.0, 1000.0],
		"player_hp": [0.0, 1000.0],
		"player_max_hp": [1.0, 1000.0],
		"house_hp": [0.0, 1000.0],
		"house_max_hp": [1.0, 1000.0],
		"cpu_hp": [0.0, 100.0],
		"gpu_hp": [0.0, 100.0],
		"power_hp": [0.0, 100.0],
		"game_time": [0.0, 1e9],
		"difficulty": [0, 3],
		"biome_index": [0, 3],
		"hero_class": [0, 3],
		"weapon_index": [0, 5],
		"planted": [0, 100000],
		"harvested": [0, 100000],
		"killed": [0, 100000],
		"drones_owned": [0, 100],
		"last_save_time": [0, 2147483647],
	}
	
	for key in required_fields:
		if not dict.has(key):
			return false
		var val = dict[key]
		var min_val = required_fields[key][0]
		var max_val = required_fields[key][1]
		if typeof(val) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var fval = float(val)
		if fval < min_val or fval > max_val:
			return false
	
	# Check player position
	if not dict.has("player_position") or typeof(dict["player_position"]) != TYPE_ARRAY or dict["player_position"].size() != 2:
		return false
	var pos = dict["player_position"]
	if typeof(pos[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(pos[1]) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if float(pos[0]) < 0 or float(pos[0]) >= GameState.MAP_SIZE.x or float(pos[1]) < 0 or float(pos[1]) >= GameState.MAP_SIZE.y:
		return false
	
	# Check player face direction
	if not dict.has("player_face") or typeof(dict["player_face"]) != TYPE_ARRAY or dict["player_face"].size() != 2:
		return false
	var face = dict["player_face"]
	if typeof(face[0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(face[1]) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if abs(int(face[0])) + abs(int(face[1])) != 1:
		return false
	
	# Check arrays
	if not dict.has("unlocked_plots") or typeof(dict["unlocked_plots"]) != TYPE_ARRAY or dict["unlocked_plots"].size() != 8:
		return false
	if not dict.has("plot_buildings") or typeof(dict["plot_buildings"]) != TYPE_ARRAY or dict["plot_buildings"].size() != 8:
		return false
	if not dict.has("hero_owned") or typeof(dict["hero_owned"]) != TYPE_ARRAY:
		return false
	if not dict.has("weapons_owned") or typeof(dict["weapons_owned"]) != TYPE_ARRAY:
		return false
	if not dict.has("solved_terminals") or typeof(dict["solved_terminals"]) != TYPE_ARRAY:
		return false
	
	# Check tiles dictionary
	if not dict.has("tiles") or typeof(dict["tiles"]) != TYPE_DICTIONARY:
		return false
	var tiles = dict["tiles"]
	for key in tiles:
		var tile = tiles[key]
		if typeof(tile) != TYPE_DICTIONARY:
			return false
		# Validate tile structure
		if not tile.has("soil") or typeof(tile["soil"]) != TYPE_BOOL:
			return false
		if not tile.has("growth") or typeof(tile["growth"]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		if not tile.has("build") or typeof(tile["build"]) != TYPE_STRING:
			return false
	
	# Check enemies array
	if not dict.has("enemies") or typeof(dict["enemies"]) != TYPE_ARRAY:
		return false
	for enemy in dict["enemies"]:
		if typeof(enemy) != TYPE_DICTIONARY:
			return false
		if not enemy.has("x") or not enemy.has("y") or not enemy.has("hp") or not enemy.has("max_hp"):
			return false
		if typeof(enemy["x"]) not in [TYPE_INT, TYPE_FLOAT] or typeof(enemy["y"]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		if float(enemy["x"]) < 0 or float(enemy["x"]) >= GameState.MAP_SIZE.x or float(enemy["y"]) < 0 or float(enemy["y"]) >= GameState.MAP_SIZE.y:
			return false
		if float(enemy["hp"]) < 0 or float(enemy["max_hp"]) <= 0:
			return false
	
	# Check projectiles array
	if not dict.has("projectiles") or typeof(dict["projectiles"]) != TYPE_ARRAY:
		return false
	
	# Check conveyor nodes
	if not dict.has("conveyor_nodes") or typeof(dict["conveyor_nodes"]) != TYPE_DICTIONARY:
		return false
	var conveyor_nodes = dict["conveyor_nodes"]
	for key in conveyor_nodes:
		var node = conveyor_nodes[key]
		if typeof(node) != TYPE_DICTIONARY:
			return false
		if not node.has("type") or typeof(node["type"]) != TYPE_STRING:
			return false
		if node["type"] not in ["belt", "factory", "turret", "bunker"]:
			return false
		if node.has("dir") and typeof(node["dir"]) == TYPE_ARRAY and node["dir"].size() == 2:
			if typeof(node["dir"][0]) not in [TYPE_INT, TYPE_FLOAT] or typeof(node["dir"][1]) not in [TYPE_INT, TYPE_FLOAT]:
				return false
		if node.has("item") and typeof(node["item"]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
	
	# Check factory recipes (recipe index 0-2)
	if not dict.has("factory_recipes") or typeof(dict["factory_recipes"]) != TYPE_DICTIONARY:
		return false
	var factory_recipes = dict["factory_recipes"]
	for key in factory_recipes:
		var recipe = factory_recipes[key]
		if typeof(recipe) not in [TYPE_INT, TYPE_FLOAT] or int(recipe) < 0 or int(recipe) > 2:
			return false
	
	# Check drone pixels
	if not dict.has("drone_pixels"):
		return false
	var pixels = dict["drone_pixels"]
	if typeof(pixels) != TYPE_PACKED_BYTE_ARRAY and typeof(pixels) != TYPE_ARRAY:
		return false
	
	# Check boolean fields
	var bool_fields = ["wave_victory", "quest_generator_started", "quest_generator_done", "idle_mode_enabled"]
	for field in bool_fields:
		if not dict.has(field) or typeof(dict[field]) != TYPE_BOOL:
			return false
	
	# Check LLM settings
	if not dict.has("llm_endpoint") or typeof(dict["llm_endpoint"]) != TYPE_STRING:
		return false
	if not dict.has("llm_model") or typeof(dict["llm_model"]) != TYPE_STRING:
		return false
	if not dict.has("llm_timeout") or typeof(dict["llm_timeout"]) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	
	# Final walkability check - player must be on an unlocked plot in the save data
	var player_cell = Vector2i(int(float(pos[0])), int(float(pos[1])))
	var plot_idx := GameState.get_plot_index(player_cell)
	if plot_idx < 0 or plot_idx >= dict["unlocked_plots"].size() or not bool(dict["unlocked_plots"][plot_idx]):
		return false
	
	return true

func delete_save() -> bool:
	if FileAccess.file_exists(SAVE_PATH):
		return DirAccess.remove_absolute(SAVE_PATH) == OK
	return false

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func get_save_info() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {"exists": false}
	
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {"exists": true, "readable": false}
	
	var content: String = file.get_as_text()
	file.close()
	
	var parsed: Variant = JSON.parse_string(content)
	if not parsed is Dictionary:
		return {"exists": true, "readable": false, "valid": false}
	
	return {
		"exists": true,
		"readable": true,
		"valid": _validate_save(parsed),
		"version": int(parsed.get("version", 0)),
		"day": int(parsed.get("day", 0)),
		"wave": int(parsed.get("wave", 0)),
		"credits": int(parsed.get("credits", 0)),
		"phase": str(parsed.get("phase", "")),
		"last_save_time": int(parsed.get("last_save_time", 0)),
	}

func calculate_offline_progress(current_time: int) -> Dictionary:
	var save_info = get_save_info()
	if not save_info.exists or not save_info.valid or not GameState.idle_mode_enabled:
		return {"corn": 0, "patches": 0, "chips": 0, "credits": 0, "elapsed_seconds": 0}
	
	var last_save = save_info.last_save_time
	var elapsed = current_time - last_save
	if elapsed <= 0:
		return {"corn": 0, "patches": 0, "chips": 0, "credits": 0, "elapsed_seconds": 0}
	
	# Cap offline progress at 24 hours
	elapsed = min(elapsed, 86400)
	
	# Load the save to simulate
	var save_data = load_game()
	if save_data.is_empty():
		return {"corn": 0, "patches": 0, "chips": 0, "credits": 0, "elapsed_seconds": elapsed}
	
	# Simulate conveyor/factory production
	var corn_produced = 0
	var patches_produced = 0
	var chips_produced = 0
	var credits_earned = 0
	
	# This is a simplified simulation - in reality we'd replay the automation
	# For now, estimate based on factory count
	var factory_count = 0
	for cell in save_data.conveyor_nodes:
		var node = save_data.conveyor_nodes[cell]
		if node["type"] == "factory":
			factory_count += 1
	
	# Each factory produces 1 patch per 3 seconds when supplied
	# Assume 50% uptime for offline
	var effective_time = elapsed * 0.5
	patches_produced = int(factory_count * effective_time / 3.0)
	corn_produced = patches_produced * 2  # 2 corn per patch
	
	# Miner buildings generate credits
	var miner_count = 0
	for i in save_data.plot_buildings:
		if i == 5:  # Miner index
			miner_count += 1
	
	# Miners produce 30 credits per wave, approximate waves
	var waves_offline = int(effective_time / 120.0)  # ~2 min per wave
	credits_earned = miner_count * waves_offline * 30
	
	return {
		"corn": corn_produced,
		"patches": patches_produced,
		"chips": chips_produced,
		"credits": credits_earned,
		"elapsed_seconds": elapsed,
	}