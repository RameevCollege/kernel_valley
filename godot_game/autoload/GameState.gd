extends Node

## Game metadata
var version: int = 2
var seed: int = 12345
var game_time: float = 0.0

## Player state
var player_position: Vector2 = Vector2(7.5, 8.5)
var player_hp: float = 100.0
var player_max_hp: float = 100.0
var player_face: Vector2i = Vector2i(0, 1)
var player_invincibility: float = 0.0

## Modular damage system (0.0 - 100.0)
var cpu_hp: float = 100.0
var gpu_hp: float = 100.0
var power_hp: float = 100.0

## Hero and weapon system
var hero_class: int = 0
var hero_owned: Array[int] = [0]
var weapon_index: int = 0
var weapons_owned: Array[int] = [0]

## Resources
var credits: int = 45
var corn: int = 0
var patches: int = 0
var chips: int = 0
var seeds: int = 8

## World state
var day: int = 1
var wave: int = 0
var phase: String = "day"
var phase_time: float = 95.0
var raid_spawn: int = 0
var spawn_timer: float = 0.0
var difficulty: int = 1
var biome_index: int = 0

## Farm plots (8 plots, 15x20 each)
var unlocked_plots: Array[bool] = [true, false, false, false, false, false, false, false]
var plot_buildings: Array[int] = [-1, -1, -1, -1, -1, -1, -1, -1]

## Tile data: Dictionary<"x,y", Dictionary>
var tiles: Dictionary = {}

## Enemies and projectiles
var enemies: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []

## House
var house_hp: float = 100.0
var house_max_hp: float = 100.0

## Statistics
var planted: int = 0
var harvested: int = 0
var killed: int = 0
var wave_victory: bool = false

## Quest flags
var quest_generator_started: bool = false
var quest_generator_done: bool = false
var solved_terminals: Array[int] = []

## Drone painter data
var drone_pixels: PackedByteArray = PackedByteArray()
var drones_owned: int = 0

## Conveyor/Factory system
var conveyor_nodes: Dictionary = {}  # cell -> {type, dir, item, timer, input_buffer}
var factory_recipes: Dictionary = {}  # factory cell -> recipe_index

## Offline progress
var last_save_time: int = 0
var idle_mode_enabled: bool = true

## LLM settings
var llm_endpoint: String = "http://localhost:11434/v1/chat/completions"
var llm_model: String = "llama3.2"
var llm_timeout: float = 8.0

## Constants
const TILE_SIZE: int = 32
const MAP_SIZE: Vector2i = Vector2i(60, 40)
const PLOT_W: int = 15
const PLOT_H: int = 20
const GROW_TIME: float = 20.0  # seconds for full growth
const MAX_MODULE_HP: float = 100.0

enum ItemType { NONE, CORN, PATCH, CHIP, AMMO }
enum ToolType { HAND, BELT, TURRET, SHOOT, DEMOLISH }
enum HeroClass { COURIER, BASTION, DRONOLOGIST, HACKER }
enum WeaponType { BLASTER, SHOTGUN, LASER, SABER, RAILGUN, BIOME_BOSS }

func _ready() -> void:
	randomize()
	last_save_time = Time.get_unix_time_from_system()

func get_plot_index(cell: Vector2i) -> int:
	return (cell.x / PLOT_W) + 4 * (cell.y / PLOT_H)

func is_cell_owned(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= MAP_SIZE.x or cell.y >= MAP_SIZE.y:
		return false
	var plot_idx := get_plot_index(cell)
	return plot_idx < unlocked_plots.size() and unlocked_plots[plot_idx]

func add_credits(amount: int) -> void:
	credits += amount
	EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)

func add_corn(amount: int) -> void:
	corn += amount
	EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)

func add_patches(amount: int) -> void:
	patches += amount
	EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)

func add_chips(amount: int) -> void:
	chips += amount
	EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)

func spend_credits(amount: int) -> bool:
	if credits >= amount:
		credits -= amount
		EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)
		return true
	return false

func spend_corn(amount: int) -> bool:
	if corn >= amount:
		corn -= amount
		EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)
		return true
	return false

func spend_patches(amount: int) -> bool:
	if patches >= amount:
		patches -= amount
		EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)
		return true
	return false

func damage_module(module: String, amount: float) -> void:
	match module:
		"cpu":
			cpu_hp = max(0.0, cpu_hp - amount)
		"gpu":
			gpu_hp = max(0.0, gpu_hp - amount)
		"power":
			power_hp = max(0.0, power_hp - amount)
	EventBus.player_modules_changed.emit(cpu_hp, gpu_hp, power_hp)

func repair_module(module: String, amount: float) -> void:
	match module:
		"cpu":
			cpu_hp = min(MAX_MODULE_HP, cpu_hp + amount)
		"gpu":
			gpu_hp = min(MAX_MODULE_HP, gpu_hp + amount)
		"power":
			power_hp = min(MAX_MODULE_HP, power_hp + amount)
	EventBus.player_modules_changed.emit(cpu_hp, gpu_hp, power_hp)

func get_module_hp(module: String) -> float:
	match module:
		"cpu": return cpu_hp
		"gpu": return gpu_hp
		"power": return power_hp
	return 100.0

func is_module_damaged(module: String) -> bool:
	return get_module_hp(module) < 50.0

func get_movement_speed_multiplier() -> float:
	if power_hp < 50.0:
		return 0.65  # 35% speed penalty
	return 1.0

func get_ability_cooldown_multiplier() -> float:
	if power_hp < 50.0:
		return 2.0  # Double cooldown
	if cpu_hp < 50.0:
		return 1.5
	return 1.0

func get_interaction_delay() -> float:
	if cpu_hp < 50.0:
		return 0.5  # 500ms delay
	return 0.0

func get_glitch_strength() -> float:
	if gpu_hp < 50.0:
		return clampf((50.0 - gpu_hp) / 50.0, 0.15, 1.0)
	return 0.0

func to_dict() -> Dictionary:
	return {
		"version": version,
		"seed": seed,
		"game_time": game_time,
		"player_position": [player_position.x, player_position.y],
		"player_hp": player_hp,
		"player_max_hp": player_max_hp,
		"player_face": [player_face.x, player_face.y],
		"player_invincibility": player_invincibility,
		"cpu_hp": cpu_hp,
		"gpu_hp": gpu_hp,
		"power_hp": power_hp,
		"hero_class": hero_class,
		"hero_owned": hero_owned,
		"weapon_index": weapon_index,
		"weapons_owned": weapons_owned,
		"credits": credits,
		"corn": corn,
		"patches": patches,
		"chips": chips,
		"seeds": seeds,
		"day": day,
		"wave": wave,
		"phase": phase,
		"phase_time": phase_time,
		"raid_spawn": raid_spawn,
		"spawn_timer": spawn_timer,
		"difficulty": difficulty,
		"biome_index": biome_index,
		"unlocked_plots": unlocked_plots,
		"plot_buildings": plot_buildings,
		"tiles": tiles,
		"enemies": enemies,
		"projectiles": projectiles,
		"house_hp": house_hp,
		"house_max_hp": house_max_hp,
		"planted": planted,
		"harvested": harvested,
		"killed": killed,
		"wave_victory": wave_victory,
		"quest_generator_started": quest_generator_started,
		"quest_generator_done": quest_generator_done,
		"solved_terminals": solved_terminals,
		"drone_pixels": Array(drone_pixels),
		"drones_owned": drones_owned,
		"conveyor_nodes": conveyor_nodes,
		"factory_recipes": factory_recipes,
		"last_save_time": last_save_time,
		"idle_mode_enabled": idle_mode_enabled,
		"llm_endpoint": llm_endpoint,
		"llm_model": llm_model,
		"llm_timeout": llm_timeout,
	}

func _assign_int_array(target: Array[int], raw: Variant) -> void:
	if not (raw is Array):
		return
	var copy: Array = (raw as Array).duplicate()
	target.clear()
	for item in copy:
		if typeof(item) in [TYPE_INT, TYPE_FLOAT]:
			target.append(int(item))

func _assign_bool_array(target: Array[bool], raw: Variant) -> void:
	if not (raw is Array):
		return
	var copy: Array = (raw as Array).duplicate()
	target.clear()
	for item in copy:
		target.append(bool(item))

func _assign_dict_array(target: Array[Dictionary], raw: Variant) -> void:
	if not (raw is Array):
		return
	var copy: Array = (raw as Array).duplicate()
	target.clear()
	for item in copy:
		if item is Dictionary:
			target.append(item)

func from_dict(data: Dictionary) -> void:
	version = int(data.get("version", version))
	seed = int(data.get("seed", seed))
	game_time = float(data.get("game_time", game_time))
	var pos = data.get("player_position", [player_position.x, player_position.y])
	if pos is Array and pos.size() >= 2:
		player_position = Vector2(float(pos[0]), float(pos[1]))
	player_hp = float(data.get("player_hp", player_hp))
	player_max_hp = float(data.get("player_max_hp", player_max_hp))
	var face = data.get("player_face", [player_face.x, player_face.y])
	if face is Array and face.size() >= 2:
		player_face = Vector2i(int(face[0]), int(face[1]))
	player_invincibility = float(data.get("player_invincibility", player_invincibility))
	cpu_hp = float(data.get("cpu_hp", cpu_hp))
	gpu_hp = float(data.get("gpu_hp", gpu_hp))
	power_hp = float(data.get("power_hp", power_hp))
	hero_class = int(data.get("hero_class", hero_class))
	if data.has("hero_owned"):
		_assign_int_array(hero_owned, data["hero_owned"])
	weapon_index = int(data.get("weapon_index", weapon_index))
	if data.has("weapons_owned"):
		_assign_int_array(weapons_owned, data["weapons_owned"])
	credits = int(data.get("credits", credits))
	corn = int(data.get("corn", corn))
	patches = int(data.get("patches", patches))
	chips = int(data.get("chips", chips))
	seeds = int(data.get("seeds", seeds))
	day = int(data.get("day", day))
	wave = int(data.get("wave", wave))
	phase = str(data.get("phase", phase))
	phase_time = float(data.get("phase_time", phase_time))
	raid_spawn = int(data.get("raid_spawn", raid_spawn))
	spawn_timer = float(data.get("spawn_timer", spawn_timer))
	difficulty = int(data.get("difficulty", difficulty))
	biome_index = int(data.get("biome_index", biome_index))
	if data.has("unlocked_plots"):
		_assign_bool_array(unlocked_plots, data["unlocked_plots"])
	if data.has("plot_buildings"):
		_assign_int_array(plot_buildings, data["plot_buildings"])
	var raw_tiles = data.get("tiles", tiles)
	if raw_tiles is Dictionary:
		tiles = raw_tiles
	if data.has("enemies"):
		_assign_dict_array(enemies, data["enemies"])
	if data.has("projectiles"):
		_assign_dict_array(projectiles, data["projectiles"])
	house_hp = float(data.get("house_hp", house_hp))
	house_max_hp = float(data.get("house_max_hp", house_max_hp))
	planted = int(data.get("planted", planted))
	harvested = int(data.get("harvested", harvested))
	killed = int(data.get("killed", killed))
	wave_victory = bool(data.get("wave_victory", wave_victory))
	quest_generator_started = bool(data.get("quest_generator_started", quest_generator_started))
	quest_generator_done = bool(data.get("quest_generator_done", quest_generator_done))
	if data.has("solved_terminals"):
		_assign_int_array(solved_terminals, data["solved_terminals"])
	if data.has("drone_pixels"):
		var raw_pixels = data["drone_pixels"]
		if raw_pixels is PackedByteArray:
			drone_pixels = raw_pixels
		elif raw_pixels is Array:
			var bytes := PackedByteArray()
			for b in raw_pixels:
				if typeof(b) in [TYPE_INT, TYPE_FLOAT]:
					bytes.append(clampi(int(b), 0, 255))
			drone_pixels = bytes
	drones_owned = int(data.get("drones_owned", drones_owned))
	var raw_conveyors = data.get("conveyor_nodes", conveyor_nodes)
	if raw_conveyors is Dictionary:
		conveyor_nodes = raw_conveyors
	var raw_recipes = data.get("factory_recipes", factory_recipes)
	if raw_recipes is Dictionary:
		factory_recipes = raw_recipes
	last_save_time = int(data.get("last_save_time", last_save_time))
	idle_mode_enabled = bool(data.get("idle_mode_enabled", idle_mode_enabled))
	llm_endpoint = str(data.get("llm_endpoint", llm_endpoint))
	llm_model = str(data.get("llm_model", llm_model))
	llm_timeout = float(data.get("llm_timeout", llm_timeout))
	
	EventBus.resources_changed.emit(credits, corn, patches, chips, seeds)
	EventBus.player_modules_changed.emit(cpu_hp, gpu_hp, power_hp)
	EventBus.player_hp_changed.emit(player_hp, player_max_hp)
	EventBus.house_hp_changed.emit(house_hp, house_max_hp)
	EventBus.phase_changed.emit(phase, day, wave)