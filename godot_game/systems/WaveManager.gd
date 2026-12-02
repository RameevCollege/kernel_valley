extends Node
class_name WaveManager

const EnemyDataScript = preload("res://data/definitions/EnemyData.gd")

var phase: String = "day"
var day: int = 1
var wave: int = 0
var phase_time: float = 95.0
var raid_spawn: int = 0
var spawn_timer: float = 0.0

var _world: Node = null
var _difficulty_multipliers: Array[float] = [0.75, 1.0, 1.3, 1.7]
var _wave_difficulty_modifier: float = 1.0
var _modifiers: Dictionary = {}

func _ready() -> void:
	_world = get_tree().get_first_node_in_group("world")
	if _world == null:
		_world = get_parent()
	
	EventBus.wave_difficulty_modified.connect(_on_difficulty_modified)
	EventBus.phase_changed.connect(_on_phase_changed)

func _on_phase_changed(new_phase: String, new_day: int, new_wave: int) -> void:
	phase = new_phase
	day = new_day
	wave = new_wave

func _on_difficulty_modified(multiplier: float, reason: String) -> void:
	_modifiers[reason] = multiplier
	_recalculate_modifier()

func _recalculate_modifier() -> void:
	_wave_difficulty_modifier = 1.0
	for reason in _modifiers:
		_wave_difficulty_modifier *= _modifiers[reason]
	
	# Clamp to reasonable range
	_wave_difficulty_modifier = clamp(_wave_difficulty_modifier, 0.5, 3.0)

func _physics_process(delta: float) -> void:
	if phase == "day":
		phase_time -= delta
		if phase_time <= 0.0:
			_start_wave()
	else:
		if raid_spawn > 0:
			spawn_timer -= delta
			if spawn_timer <= 0.0:
				_spawn_enemy()
				raid_spawn -= 1
				spawn_timer = 1.1
		
		# Check if wave cleared
		if raid_spawn == 0:
			var enemies = _get_living_enemies()
			if enemies.is_empty():
				_end_wave()

func _start_wave() -> void:
	phase = "raid"
	wave += 1
	
	# Calculate spawn count based on wave and difficulty
	var base_spawn = 6 + wave * 2
	var difficulty = clampi(GameState.difficulty, 0, _difficulty_multipliers.size() - 1)
	var mult = _difficulty_multipliers[difficulty] * _wave_difficulty_modifier
	raid_spawn = min(60, int(base_spawn * mult))
	
	spawn_timer = 1.0
	
	var boss_text = " · БОСС" if wave % 10 == 0 else " · ЗАЩИТИ ИЗБУ"
	EventBus.notification_requested.emit("ВОЛНА %d%s" % [wave, boss_text], true)
	EventBus.phase_changed.emit(phase, day, wave)
	
	# Play night music
	AudioManager.play_music(AudioManager.MusicTrack.NIGHT)

func _spawn_enemy() -> void:
	var is_boss = (wave % 10 == 0 and raid_spawn == 1)  # Last spawn of boss wave
	
	var enemy_scene: PackedScene
	var enemy_type: String
	
	if is_boss:
		enemy_scene = load("res://entities/enemies/HackerBoss.tscn")
		enemy_type = "HackerBoss"
	else:
		# Choose enemy type based on wave
		var rand = randf()
		if rand < 0.4:
			enemy_scene = load("res://entities/enemies/BugThief.tscn")
			enemy_type = "BugThief"
		elif rand < 0.7:
			enemy_scene = load("res://entities/enemies/DDoSBot.tscn")
			enemy_type = "DDoSBot"
		else:
			enemy_scene = load("res://entities/enemies/TrojanGolem.tscn")
			enemy_type = "TrojanGolem"
	
	var enemy = enemy_scene.instantiate()
	
	# Spawn position - from right side of map
	var spawn_x = randf_range(18.0, 22.0) * GameState.TILE_SIZE
	var spawn_y = randf_range(3.0, 17.0) * GameState.TILE_SIZE
	enemy.global_position = Vector2(spawn_x, spawn_y)
	
	var parent_node: Node = _world if _world != null else get_parent()
	if parent_node == null:
		enemy.queue_free()
		return
	parent_node.add_child(enemy)
	
	# Initialize enemy after add_child so @onready vars are ready
	var enemy_data = _get_enemy_data(enemy_type)
	enemy.initialize(enemy_data, wave, GameState.difficulty)
	
	EventBus.enemy_spawned.emit(enemy)

func _get_enemy_data(enemy_type: String) -> Resource:
	var data = EnemyDataScript.new()
	match enemy_type:
		"BugThief":
			data.enemy_id = "thief"
			data.display_name = "Вор кукурузы"
			data.base_hp = 4.0
			data.base_speed = 1.2
			data.base_damage = 2.0
			data.detection_range = 5.0
			data.can_steal_crops = true
			data.prefers_crops = true
			data.avoids_combat = true
			data.shield_hp = 0.0
			data.core_hp = 0.0
			data.credit_reward = 3
		
		"DDoSBot":
			data.enemy_id = "ddos"
			data.display_name = "DDoS-бот"
			data.base_hp = 6.0
			data.base_speed = 1.0
			data.base_damage = 3.0
			data.detection_range = 6.0
			data.shield_hp = 15.0
			data.core_hp = 10.0
			data.credit_reward = 5
		
		"TrojanGolem":
			data.enemy_id = "trojan"
			data.display_name = "Троянский голем"
			data.base_hp = 20.0
			data.base_speed = 0.6
			data.base_damage = 8.0
			data.detection_range = 4.0
			data.shield_hp = 30.0
			data.core_hp = 15.0
			data.credit_reward = 15
		
		"HackerBoss":
			data.enemy_id = "hacker_boss"
			data.display_name = "Хакер-Босс"
			data.base_hp = 200.0
			data.base_speed = 1.5
			data.base_damage = 15.0
			data.detection_range = 10.0
			data.is_boss = true
			data.shield_hp = 100.0
			data.core_hp = 50.0
			data.drops_weapon = true
			data.weapon_drop_id = "biome_boss"
			data.credit_reward = 100
	
	return data

func _get_living_enemies() -> Array[Node2D]:
	var enemies: Array[Node2D] = []
	var world: Node = _world if _world != null else get_parent()
	if world == null:
		return enemies
	
	for child in world.get_children():
		if child is Node2D and not child.is_queued_for_deletion() and child.is_in_group("enemy"):
			enemies.append(child)
	
	return enemies

func _end_wave() -> void:
	phase = "day"
	day += 1
	
	# Day duration based on difficulty
	var day_durations = [95.0, 75.0, 65.0, 55.0]
	phase_time = day_durations[clampi(GameState.difficulty, 0, day_durations.size() - 1)]
	
	# Wave rewards
	GameState.add_credits(10 + wave * 6)
	
	# House recovery
	GameState.house_hp = min(GameState.house_max_hp, GameState.house_hp + 25.0)
	EventBus.house_hp_changed.emit(GameState.house_hp, GameState.house_max_hp)
	
	# Miner income
	for i in range(8):
		if GameState.plot_buildings[i] == 5:  # Miner
			GameState.add_credits(30)
	
	# Save
	SaveManager.save_game(GameState.to_dict(), false)
	
	# Check victory
	if wave >= 10 and not GameState.wave_victory:
		GameState.wave_victory = true
		SaveManager.save_game(GameState.to_dict(), false)
		EventBus.game_won.emit()
	else:
		EventBus.notification_requested.emit("Волна отбита! Наступил день %d" % day, false)
	
	# Play day music
	AudioManager.play_music(AudioManager.MusicTrack.DAY)
	
	EventBus.phase_changed.emit(phase, day, wave)

func get_wave_info() -> Dictionary:
	return {
		"phase": phase,
		"day": day,
		"wave": wave,
		"phase_time": phase_time,
		"raid_spawn": raid_spawn,
		"difficulty_modifier": _wave_difficulty_modifier,
	}