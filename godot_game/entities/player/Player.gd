extends CharacterBody2D
class_name Player

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var glitch_overlay: ColorRect = $GlitchOverlay
@onready var weapon_pivot: Node2D = $WeaponPivot

## Movement
var move_speed: float = 3.5
var dash_speed: float = 0.0
var dash_cooldown: float = 0.0
var dash_duration: float = 0.0

## Combat
var current_weapon: int = 0
var shoot_cooldown: float = 0.0
var pulse_cooldown: float = 0.0
var ability_cooldown: float = 0.0
var ability_timer: float = 0.0

## Health
var hp: float = 100.0
var max_hp: float = 100.0
var invincibility: float = 0.0

## Aim direction
var aim_direction: Vector2 = Vector2.RIGHT
var face_direction: Vector2i = Vector2i(0, 1)

## World reference
var world_grid: Node2D = null

## Animation states
const ANIM_IDLE: Array[String] = ["idle_down", "idle_up", "idle_right", "idle_left"]
const ANIM_WALK: Array[String] = ["walk_down", "walk_up", "walk_right", "walk_left"]
const ANIM_ATTACK: Array[String] = ["attack_down", "attack_up", "attack_right", "attack_left"]

func _ready() -> void:
	_setup_animations()
	_connect_signals()
	
	# Initialize from GameState
	hp = GameState.player_hp
	max_hp = GameState.player_max_hp
	current_weapon = GameState.weapon_index
	face_direction = GameState.player_face
	invincibility = GameState.player_invincibility
	
	# Set initial position
	global_position = GameState.player_position * GameState.TILE_SIZE
	
	# Add to player group
	add_to_group("player")
	
	# Setup glitch shader
	var mat = glitch_overlay.material as ShaderMaterial
	mat.set_shader_parameter("glitch_strength", 0.0)

func _setup_animations() -> void:
	# Create procedural animations since we don't have sprite sheets
	# In production, these would be loaded from SpriteFrames resource
	var sprite_frames = SpriteFrames.new()
	
	# Generate simple colored rectangles for each animation
	var directions = ["down", "up", "right", "left"]
	var colors = {
		"idle": Color("9bd5d9"),
		"walk": Color("75eff6"),
		"attack": Color("f8f5a2"),
	}
	
	for dir in directions:
		for anim_type in ["idle", "walk", "attack"]:
			var anim_name = "%s_%s" % [anim_type, dir]
			sprite_frames.add_animation(anim_name)
			
			var frame_count = 1 if anim_type == "idle" else (4 if anim_type == "walk" else 2)
			
			for i in range(frame_count):
				var img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
				var base_color = colors[anim_type]
				
				# Body
				img.fill(base_color)
				
				# Draw directional indicator
				var center = Vector2i(16, 16)
				match dir:
					"down": img.set_pixel(center.x, center.y + 8, Color("07313c"))
					"up": img.set_pixel(center.x, center.y - 8, Color("07313c"))
					"right": img.set_pixel(center.x + 8, center.y, Color("07313c"))
					"left": img.set_pixel(center.x - 8, center.y, Color("07313c"))
				
				# Eyes
				img.set_pixel(center.x - 4, center.y - 4, Color("07313c"))
				img.set_pixel(center.x + 4, center.y - 4, Color("07313c"))
				
				var tex = ImageTexture.create_from_image(img)
				sprite_frames.add_frame(anim_name, tex, 0.15 if anim_type == "walk" else 0.1)
	
	animated_sprite.sprite_frames = sprite_frames
	animated_sprite.animation = "idle_down"

func _connect_signals() -> void:
	EventBus.player_modules_changed.connect(_on_modules_changed)
	EventBus.player_hp_changed.connect(_on_hp_changed)

func _on_modules_changed(cpu: float, gpu: float, power: float) -> void:
	# Update glitch shader based on GPU
	var mat = glitch_overlay.material as ShaderMaterial
	if gpu < 50.0:
		var strength = clampf((50.0 - gpu) / 50.0, 0.15, 1.0)
		mat.set_shader_parameter("glitch_strength", strength)
	else:
		mat.set_shader_parameter("glitch_strength", 0.0)
	
	# Update movement speed based on Power
	move_speed = 3.5 * GameState.get_movement_speed_multiplier()
	
	# Update cooldowns based on Power/CPU
	# (handled in ability/shoot logic)

func _on_hp_changed(current: float, max: float) -> void:
	hp = current
	max_hp = max

func _physics_process(delta: float) -> void:
	_handle_movement(delta)
	_handle_cooldowns(delta)
	_handle_ability(delta)
	_handle_invincibility(delta)
	_update_animation(delta)
	
	# Sync with GameState
	GameState.player_position = global_position / GameState.TILE_SIZE
	GameState.player_hp = hp
	GameState.player_max_hp = max_hp
	GameState.player_face = face_direction
	GameState.player_invincibility = invincibility

func _handle_movement(delta: float) -> void:
	var input_dir = Vector2.ZERO
	
	if Input.is_action_pressed("move_up"):
		input_dir.y -= 1
	if Input.is_action_pressed("move_down"):
		input_dir.y += 1
	if Input.is_action_pressed("move_left"):
		input_dir.x -= 1
	if Input.is_action_pressed("move_right"):
		input_dir.x += 1
	
	if input_dir != Vector2.ZERO:
		input_dir = input_dir.normalized()
		velocity = input_dir * move_speed * GameState.TILE_SIZE
		
		# Update face direction
		if abs(input_dir.x) > abs(input_dir.y):
			face_direction = Vector2i(signi(input_dir.x), 0)
		else:
			face_direction = Vector2i(0, signi(input_dir.y))
		
		# Update aim direction
		aim_direction = input_dir
	else:
		velocity = Vector2.ZERO
	
	move_and_slide()
	
	# Clamp to owned area
	var cell = GameState.get_plot_index(Vector2i(int(global_position.x / GameState.TILE_SIZE), int(global_position.y / GameState.TILE_SIZE)))
	# Let WorldGrid handle boundaries via walkability

func _handle_cooldowns(delta: float) -> void:
	shoot_cooldown = max(0.0, shoot_cooldown - delta)
	pulse_cooldown = max(0.0, pulse_cooldown - delta)
	ability_cooldown = max(0.0, ability_cooldown - delta * GameState.get_ability_cooldown_multiplier())
	dash_cooldown = max(0.0, dash_cooldown - delta)
	dash_duration = max(0.0, dash_duration - delta)

func _handle_ability(delta: float) -> void:
	if ability_timer > 0.0:
		ability_timer -= delta
		if ability_timer <= 0.0:
			_on_ability_end()

func _handle_invincibility(delta: float) -> void:
	if invincibility > 0.0:
		invincibility -= delta
		# Flicker effect
		animated_sprite.modulate = Color(1, 1, 1, 0.5 + 0.5 * sin(invincibility * 20.0))
	else:
		animated_sprite.modulate = Color(1, 1, 1, 1)

func _update_animation(delta: float) -> void:
	var moving = velocity.length() > 0.1
	var anim_suffix = _get_direction_suffix()
	
	if moving:
		animated_sprite.animation = "walk_%s" % anim_suffix
	else:
		animated_sprite.animation = "idle_%s" % anim_suffix

func _get_direction_suffix() -> String:
	# Determine animation suffix from face_direction
	if face_direction == Vector2i(0, 1):
		return "down"
	elif face_direction == Vector2i(0, -1):
		return "up"
	elif face_direction == Vector2i(1, 0):
		return "right"
	elif face_direction == Vector2i(-1, 0):
		return "left"
	return "down"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q:
				_switch_weapon()
			KEY_SPACE:
				_use_pulse()
			KEY_SHIFT:
				_use_ability()
			KEY_R:
				_rotate_selected_belt()
	
	# Mouse aim for shooting
	if event is InputEventMouseMotion:
		var mouse_pos = get_global_mouse_position()
		var to_mouse = (mouse_pos - global_position).normalized()
		if to_mouse.length() > 0.1:
			aim_direction = to_mouse
	
	# Left click to shoot
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() == null:
			_shoot(aim_direction)

func _switch_weapon() -> void:
	var owned = GameState.weapons_owned
	if owned.is_empty():
		return
	
	var current_idx = owned.find(current_weapon)
	var next_idx = (current_idx + 1) % owned.size()
	current_weapon = owned[next_idx]
	GameState.weapon_index = current_weapon
	EventBus.notification_requested.emit("Оружие: %s" % _get_weapon_name(), false)

func _get_weapon_name() -> String:
	if current_weapon == 5:
		var biome_names = ["Ядро протокола", "Песчаный шторм", "Крио-рельса", "Споровый залп"]
		return biome_names[GameState.biome_index]
	
	var names = ["Бластер", "Дробовик", "Лазер", "Сабля", "Рельсотрон"]
	return names[min(current_weapon, names.size() - 1)]

func _shoot(direction: Vector2) -> void:
	if shoot_cooldown > 0.0:
		return
	
	var weapon_data = _get_current_weapon_data()
	if weapon_data == null:
		return
	
	shoot_cooldown = weapon_data.fire_rate * GameState.get_ability_cooldown_multiplier()
	
	# Play shoot sound
	AudioManager.play_sfx(AudioManager.SfxType.SHOOT, 1.0, -6.0)
	
	# Create projectiles
	var count = weapon_data.projectile_count
	var spread = weapon_data.spread_angle
	
	for i in range(count):
		var angle_offset = (i - (count - 1) * 0.5) * spread
		var proj_dir = direction.rotated(angle_offset)
		
		var projectile = _create_projectile(proj_dir, weapon_data)
		get_parent().add_child(projectile)
	
	# Play attack animation
	animated_sprite.animation = "attack_%s" % _get_direction_suffix()
	animated_sprite.play()

func _create_projectile(direction: Vector2, weapon_data: Resource) -> Node2D:
	var projectile = CharacterBody2D.new()
	projectile.name = "Projectile"
	projectile.global_position = global_position + direction * 20.0
	projectile.velocity = direction * weapon_data.projectile_speed * GameState.TILE_SIZE
	
	# Visual
	var sprite = Sprite2D.new()
	var img = Image.create(int(weapon_data.projectile_size * 2), int(weapon_data.projectile_size * 2), false, Image.FORMAT_RGBA8)
	img.fill(weapon_data.projectile_color)
	var tex = ImageTexture.create_from_image(img)
	sprite.texture = tex
	projectile.add_child(sprite)
	
	# Collision
	var collision = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = weapon_data.projectile_size
	collision.shape = shape
	projectile.add_child(collision)
	
	# Script
	var script = """
	extends CharacterBody2D
	@export var damage: float = 5.0
	@export var lifetime: float = 1.0
	@export var weapon_type: String = "ranged"
	var age: float = 0.0
	
	func _physics_process(delta):
		age += delta
		if age >= lifetime:
			queue_free()
			return
		move_and_slide()
		for body in get_slide_collision_count():
			var collision = get_slide_collision(body)
			if collision.get_collider().is_in_group("enemy"):
				collision.get_collider().take_damage(damage, global_position)
				queue_free()
				break
	"""
	projectile.set_script(GDScript.new())
	# In practice, this would be a separate script file
	
	# Store data
	projectile.set("damage", weapon_data.base_damage)
	projectile.set("lifetime", weapon_data.projectile_lifetime)
	projectile.set("weapon_type", weapon_data.weapon_type)
	
	return projectile

func _use_pulse() -> void:
	if pulse_cooldown > 0.0:
		return
	
	pulse_cooldown = 2.0
	AudioManager.play_sfx(AudioManager.SfxType.PULSE)
	
	# Damage nearby enemies
	var radius = 2.8 * GameState.TILE_SIZE
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.new()
	query.collision_mask = 1 << 2  # Enemy layer
	var circle_shape = CircleShape2D.new()
	circle_shape.radius = radius
	query.shape = circle_shape
	query.transform = Transform2D.IDENTITY.translated(global_position)
	
	var collisions = space_state.intersect_shape(query)
	for collision in collisions:
		var body = collision.get_collider()
		if body.is_in_group("enemy"):
			body.take_damage(5.0, global_position)
	
	EventBus.notification_requested.emit("Импульс!", false)

func _use_ability() -> void:
	if ability_cooldown > 0.0:
		EventBus.notification_requested.emit("Способность перезаряжается", true)
		return
	
	var hero_class = GameState.hero_class
	
	match hero_class:
		0:  # Courier - Dash
			ability_cooldown = 12.0
			ability_timer = 0.2
			dash_duration = 0.2
			dash_cooldown = 12.0
			var dash_distance = 2.0 * GameState.TILE_SIZE
			var target_pos = global_position + aim_direction * dash_distance
			
			# Check if destination is walkable
			var target_cell = world_grid.world_to_cell(target_pos)
			if world_grid.is_cell_owned(target_cell):
				global_position = target_pos
				AudioManager.play_sfx(AudioManager.SfxType.ABILITY)
				EventBus.notification_requested.emit("Способность: Курьер - Рывок", false)
			
		1:  # Bastion - Shield
			ability_cooldown = 15.0
			ability_timer = 4.0
			# Shield effect handled by damage reduction
			AudioManager.play_sfx(AudioManager.SfxType.ABILITY)
			EventBus.notification_requested.emit("Способность: Бастион - Щит", false)
			
		2:  # Dronologist - Drone boost
			ability_cooldown = 20.0
			ability_timer = 4.0
			# Boost all drones
			AudioManager.play_sfx(AudioManager.SfxType.ABILITY)
			EventBus.notification_requested.emit("Способность: Дронолог - Усиление дронов", false)
			
		3:  # Hacker - Slow enemies
			ability_cooldown = 18.0
			ability_timer = 4.0
			# Slow all enemies
			AudioManager.play_sfx(AudioManager.SfxType.ABILITY)
			EventBus.notification_requested.emit("Способность: Хакер - Замедление", false)

func _on_ability_end() -> void:
	var hero_class = GameState.hero_class
	# Cleanup ability effects
	pass

func _rotate_selected_belt() -> void:
	# Rotate conveyor under cursor
	var mouse_pos = get_global_mouse_position()
	var cell = world_grid.world_to_cell(mouse_pos)
	var key = "%d,%d" % [cell.x, cell.y]
	
	if GameState.conveyor_nodes.has(key):
		var node = GameState.conveyor_nodes[key]
		if node["type"] == "belt":
			var dirs = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
			var current_idx = dirs.find(node["dir"])
			var next_idx = (current_idx + 1) % dirs.size()
			node["dir"] = dirs[next_idx]
			EventBus.notification_requested.emit("Конвейер повернут", false)

func take_damage(amount: float, source: String = "") -> void:
	if invincibility > 0.0:
		return
	
	# Apply damage reduction from hero abilities
	var hero_class = GameState.hero_class
	if hero_class == 1 and ability_timer > 0.0:  # Bastion shield
		amount *= 0.15
	
	hp -= amount
	invincibility = 1.2
	
	EventBus.player_damaged.emit(amount, source)
	EventBus.player_hp_changed.emit(hp, max_hp)
	
	AudioManager.play_sfx(AudioManager.SfxType.HIT)
	
	if hp <= 0.0:
		_on_death()

func _on_death() -> void:
	# Respawn at house
	hp = 60.0
	max_hp = 150.0 if GameState.home_upgraded else 100.0
	GameState.player_hp = hp
	GameState.player_max_hp = max_hp
	
	# Lose credits
	var penalty = 20
	GameState.credits = max(0, GameState.credits - penalty)
	EventBus.resources_changed.emit(GameState.credits, GameState.corn, GameState.patches, GameState.chips, GameState.seeds)
	
	# Respawn position
	var house_center = Vector2(7.5, 5.5) * GameState.TILE_SIZE
	global_position = house_center
	GameState.player_position = Vector2(7.5, 5.5)
	
	invincibility = 3.0
	EventBus.notification_requested.emit("Андроид восстановлен: −%d кредитов" % penalty, true)

func heal(amount: float) -> void:
	hp = min(max_hp, hp + amount)
	EventBus.player_hp_changed.emit(hp, max_hp)

func repair_modules(amount: float) -> void:
	GameState.repair_module("cpu", amount)
	GameState.repair_module("gpu", amount)
	GameState.repair_module("power", amount)

func _get_current_weapon_data() -> Resource:
	var data = Resource.new()
	match current_weapon:
		0:
			data.weapon_id = "blaster"
			data.display_name = "Бластер"
			data.base_damage = 3.0
			data.fire_rate = 0.28
			data.projectile_speed = 12.0
			data.projectile_count = 1
			data.projectile_color = Color("7af8ff")
		1:
			data.weapon_id = "shotgun"
			data.display_name = "Дробовик"
			data.base_damage = 2.4
			data.fire_rate = 0.55
			data.projectile_speed = 10.0
			data.projectile_count = 5
			data.spread_angle = 0.14
			data.projectile_color = Color("e0a852")
		2:
			data.weapon_id = "laser"
			data.display_name = "Лазер"
			data.base_damage = 2.5
			data.fire_rate = 0.13
			data.projectile_speed = 20.0
			data.projectile_count = 1
			data.projectile_color = Color("f3449a")
		3:
			data.weapon_id = "saber"
			data.display_name = "Сабля"
			data.weapon_type = "melee"
			data.base_damage = 5.0
			data.fire_rate = 0.42
			data.range = 2.0
			data.projectile_color = Color("f8f5a2")
		4:
			data.weapon_id = "railgun"
			data.display_name = "Рельсотрон"
			data.base_damage = 9.0
			data.fire_rate = 0.7
			data.projectile_speed = 25.0
			data.projectile_count = 1
			data.projectile_color = Color("ffffff")
		5:
			data.weapon_id = "biome_boss"
			data.display_name = _get_weapon_name()
			data.base_damage = 6.0
			data.fire_rate = 0.22
			data.projectile_speed = 15.0
			data.projectile_count = 1
			data.projectile_color = Color("4ade80")
	return data

func get_save_data() -> Dictionary:
	return {
		"hp": hp,
		"max_hp": max_hp,
		"position": [global_position.x / GameState.TILE_SIZE, global_position.y / GameState.TILE_SIZE],
		"face_direction": [face_direction.x, face_direction.y],
		"aim_direction": [aim_direction.x, aim_direction.y],
		"current_weapon": current_weapon,
		"invincibility": invincibility,
	}