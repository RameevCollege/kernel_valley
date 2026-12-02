extends "res://entities/enemies/EnemyBase.gd"
class_name HackerBoss

var phase: int = 1
var minion_spawn_timer: float = 0.0
var special_attack_timer: float = 0.0
var teleport_cooldown: float = 0.0

static var _zone_script: GDScript = null

static func _get_zone_script() -> GDScript:
	if _zone_script == null:
		var s = GDScript.new()
		s.source_code = """extends Area2D
var duration: float = 5.0
var timer: float = 0.0

func _process(delta: float) -> void:
	timer += delta
	if timer >= duration:
		queue_free()
		return
	var p = get_tree().get_first_node_in_group("player")
	if p != null and overlaps_body(p) and p.has_method("take_damage"):
		p.take_damage(3.0 * delta, global_position)
"""
		s.reload()
		_zone_script = s
	return _zone_script

func _ready() -> void:
	super._ready()
	is_boss = true
	size = 30.0
	body_color = Color("f3449a")
	phase = 1
	minion_spawn_timer = 5.0
	special_attack_timer = 8.0
	teleport_cooldown = 10.0
	_update_visual()

const EnemyDataClass = preload("res://data/definitions/EnemyData.gd")

func initialize(data: Resource, wave: int = 1, difficulty: int = 1) -> void:
	super.initialize(data, wave, difficulty)
	
	# Boss has extra HP
	max_hp *= 3.0
	hp = max_hp
	
	# Boss has shield and core
	shield_hp = max_hp * 0.3
	max_shield_hp = shield_hp
	core_hp = max_hp * 0.2
	max_core_hp = core_hp
	shield_active = true
	
	damage *= 1.5
	speed *= 1.2

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	
	if hp <= 0:
		return
	
	# Phase transitions
	var hp_ratio = hp / max_hp
	if hp_ratio < 0.3 and phase < 3:
		phase = 3
		_enter_phase_3()
	elif hp_ratio < 0.6 and phase < 2:
		phase = 2
		_enter_phase_2()
	
	# Timers
	minion_spawn_timer -= delta
	special_attack_timer -= delta
	teleport_cooldown -= delta
	
	if minion_spawn_timer <= 0.0:
		_spawn_minions()
		minion_spawn_timer = 10.0 / phase
	
	if special_attack_timer <= 0.0:
		_special_attack()
		special_attack_timer = 12.0 / phase
	
	if teleport_cooldown <= 0.0 and phase >= 2:
		_teleport()
		teleport_cooldown = 15.0

func _enter_phase_2() -> void:
	_event_bus.notification_requested.emit("Хакер входит в фазу 2: Ускоренная атака!", true)
	speed *= 1.3
	attack_cooldown *= 0.7
	_audio_manager.play_sfx(_audio_manager.SfxType.ALARM)

func _enter_phase_3() -> void:
	_event_bus.notification_requested.emit("ХАКЕР ВХОДИТ В ФАЗУ 3: ПОЛНЫЙ ПРОРЫВ!", true)
	body_color = Color("ff0000")
	speed *= 1.5
	damage *= 1.5
	minion_spawn_timer = 3.0
	queue_redraw()
	_audio_manager.play_sfx(_audio_manager.SfxType.ALARM, 1.2)

func _update_target(player: Node2D, dist_to_player: float) -> void:
	# Boss always targets player
	target = player
	target_position = player.global_position

func _state_chase(delta: float) -> void:
	super._state_chase(delta)
	
	# Boss can break through obstacles
	_Break_obstacles_in_path()

func _Break_obstacles_in_path() -> void:
	var ray_length = 50.0
	var to_target = (target_position - global_position).normalized()
	var ray_end = global_position + to_target * ray_length
	
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsRayQueryParameters2D.create(global_position, ray_end)
	query.collision_mask = 1 << 3  # Buildings
	
	var collision = space_state.intersect_ray(query)
	if collision:
		var body = collision.collider
		if body.has_method("take_damage"):
			body.take_damage(damage * 3.0, global_position)

func _spawn_minions() -> void:
	var minion_types = ["BugThief", "DDoSBot"]
	var count = phase
	
	for i in range(count):
		var angle = randf() * 2.0 * PI
		var spawn_pos = global_position + Vector2(cos(angle), sin(angle)) * 100.0
		
		var minion_type = minion_types[randi() % minion_types.size()]
		var minion_scene = load("res://entities/enemies/%s.tscn" % minion_type)
		var minion = minion_scene.instantiate()
		minion.global_position = spawn_pos
		get_parent().add_child(minion)
		
		var wave = _game_state.wave
		var difficulty = _game_state.difficulty
		var enemy_data = _get_enemy_data(minion_type)
		minion.initialize(enemy_data, wave, difficulty)
	
	_event_bus.notification_requested.emit("Хакер призывает миньонов!", true)
	_audio_manager.play_sfx(_audio_manager.SfxType.ENEMY_DEATH, 0.8)

func _get_enemy_data(type_name: String) -> Resource:
	var data = EnemyDataClass.new()
	match type_name:
		"BugThief":
			data.enemy_id = "thief"
			data.base_hp = 4.0
			data.base_speed = 1.2
			data.base_damage = 2.0
			data.detection_range = 5.0
		"DDoSBot":
			data.enemy_id = "ddos"
			data.base_hp = 6.0
			data.base_speed = 1.0
			data.base_damage = 3.0
			data.shield_hp = 10.0
			data.detection_range = 6.0
	return data

func _special_attack() -> void:
	match phase:
		1:
			# EMP pulse - disables player modules temporarily
			_emp_pulse()
		2:
			# Code injection - spawns damaging zones
			_code_injection()
		3:
			# Full system crash - massive damage + stun
			_system_crash()

func _emp_pulse() -> void:
	_event_bus.notification_requested.emit("EMP ИМПУЛЬС! Модули временно отключены!", true)
	
	# Damage all player modules
	_game_state.damage_module("cpu", 15.0)
	_game_state.damage_module("gpu", 15.0)
	_game_state.damage_module("power", 15.0)
	
	_audio_manager.play_sfx(_audio_manager.SfxType.PULSE, 1.5)

func _code_injection() -> void:
	_event_bus.notification_requested.emit("Внедрение кода! Избегай красных зон!", true)
	
	# Create damaging zones around player
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	
	for i in range(5):
		var angle = randf() * 2.0 * PI
		var zone_pos = player.global_position + Vector2(cos(angle), sin(angle)) * randf_range(50, 150)
		
		var zone = Area2D.new()
		zone.global_position = zone_pos
		var collision = CollisionShape2D.new()
		var shape = CircleShape2D.new()
		shape.radius = 60.0
		collision.shape = shape
		zone.add_child(collision)
		zone.collision_layer = 0
		zone.collision_mask = 1 << 1  # Player
		
		# Visual
		var sprite = Sprite2D.new()
		var img = Image.create(120, 120, false, Image.FORMAT_RGBA8)
		for y in range(120):
			for x in range(120):
				var dist = Vector2(x - 60, y - 60).length()
				if dist < 60:
					var alpha = (1.0 - dist / 60.0) * 0.3
					img.set_pixel(x, y, Color(1.0, 0.0, 0.0, alpha))
		sprite.texture = ImageTexture.create_from_image(img)
		zone.add_child(sprite)
		
		# Damage over time
		zone.set_script(_get_zone_script())
		zone.set("duration", 5.0)
		
		get_parent().add_child(zone)
	
	_audio_manager.play_sfx(_audio_manager.SfxType.ABILITY, 1.2)

func _system_crash() -> void:
	_event_bus.notification_requested.emit("СИСТЕМНЫЙ СБОЙ! Критический урон!", true)
	
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		player.take_damage(30.0, global_position)
		# Stun player
		player.set("invincibility", 0.0)  # Remove invincibility
	
	# Damage house
	var house = get_tree().get_first_node_in_group("house")
	if house != null and house.has_method("take_damage"):
		house.take_damage(20.0, global_position)
	
	_audio_manager.play_sfx(_audio_manager.SfxType.ALARM, 1.5)

func _teleport() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		return
	
	# Teleport behind player
	var to_player = (player.global_position - global_position).normalized()
	var new_pos = player.global_position - to_player * 80.0
	
	# Ensure valid position
	var world = get_parent()
	if world and world.get("world_grid"):
		var cell = world.world_grid.world_to_cell(new_pos)
		if world.world_grid.is_cell_owned(cell) and not world.world_grid.astar.is_point_solid(cell):
			global_position = new_pos
			_event_bus.notification_requested.emit("Хакер телепортируется!", false)
			_audio_manager.play_sfx(_audio_manager.SfxType.ABILITY, 1.0)

func die() -> void:
	# Boss death - drop unique weapon
	super.die()
	
	_event_bus.notification_requested.emit("БОСС ПОВЕРЖЕН! Получено уникальное оружие биома!", false)
	
	# Unlock biome weapon
	if not _game_state.weapons_owned.has(5):
		_game_state.weapons_owned.append(5)
		_game_state.weapon_index = 5
		_event_bus.resources_changed.emit(_game_state.credits, _game_state.corn, _game_state.patches, _game_state.chips, _game_state.seeds)
	
	# Victory
	_game_state.wave_victory = true
	_event_bus.game_won.emit()