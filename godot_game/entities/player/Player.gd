extends CharacterBody2D
class_name Player

const WeaponDataScript = preload("res://data/definitions/WeaponData.gd")

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var glitch_overlay: ColorRect = $GlitchOverlay
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var camera: Camera2D = get_node_or_null("Camera2D")

static var _projectile_script: GDScript = null
static var _fx_script: GDScript = null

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
	
	# Ensure world grid reference (World sets it after instancing)
	if world_grid == null:
		var parent = get_parent()
		if parent != null:
			world_grid = parent.get_node_or_null("WorldGrid")
	
	# Set initial position
	global_position = GameState.player_position * GameState.TILE_SIZE
	
	# Ensure collision layers (Player = layer 2, collides with World + Enemy)
	collision_layer = 1 << 1
	collision_mask = (1 << 0) | (1 << 2)
	
	# Ensure Camera2D is active and smooth
	if camera == null:
		camera = Camera2D.new()
		camera.name = "Camera2D"
		add_child(camera)
	camera.enabled = true
	camera.zoom = Vector2(1.5, 1.5)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	camera.make_current()
	
	# Add to player group
	add_to_group("player")
	
	# Setup glitch shader
	if glitch_overlay != null and glitch_overlay.material is ShaderMaterial:
		var mat = glitch_overlay.material as ShaderMaterial
		mat.set_shader_parameter("glitch_strength", 0.0)

func _setup_animations() -> void:
	var sprite_frames = SpriteFrames.new()
	var sprite_path := "res://assets/sprites/entities/player_android.png"
	if ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path)
		if tex != null:
			var ts = maxf(1.0, float(tex.get_width()))
			animated_sprite.scale = Vector2(32.0 / ts, 32.0 / ts)
			for dir in ["down", "up", "right", "left"]:
				for anim_type in ["idle", "walk", "attack"]:
					var anim_name = "%s_%s" % [anim_type, dir]
					sprite_frames.add_animation(anim_name)
					sprite_frames.add_frame(anim_name, tex, 0.15)
			animated_sprite.sprite_frames = sprite_frames
			animated_sprite.animation = "idle_down"
			animated_sprite.play()
			return
	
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
	animated_sprite.play()

func _connect_signals() -> void:
	EventBus.player_modules_changed.connect(_on_modules_changed)
	EventBus.player_hp_changed.connect(_on_hp_changed)

func _on_modules_changed(cpu: float, gpu: float, power: float) -> void:
	# Update glitch shader based on GPU
	if glitch_overlay != null and glitch_overlay.material is ShaderMaterial:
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
	if event.is_action_pressed("switch_weapon"):
		_switch_weapon()
	elif event.is_action_pressed("pulse"):
		_use_pulse()
	elif event.is_action_pressed("ability"):
		_use_ability()
	elif event.is_action_pressed("rotate_belt"):
		_rotate_selected_belt()
	
	# Mouse aim for shooting
	if event is InputEventMouseMotion:
		var mouse_pos = get_global_mouse_position()
		var to_mouse = mouse_pos - global_position
		if to_mouse.length() > 0.01:
			aim_direction = to_mouse.normalized()
	
	# Left click / interact action to shoot or melee
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() == null:
			var mouse_pos = get_global_mouse_position()
			var to_mouse = mouse_pos - global_position
			if to_mouse.length() > 0.01:
				aim_direction = to_mouse.normalized()
			_shoot(aim_direction)
	elif event.is_action_pressed("interact") and not (event is InputEventMouseButton):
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

func _attack() -> void:
	_shoot(aim_direction)

func _shoot(direction: Vector2) -> void:
	if shoot_cooldown > 0.0:
		return
	
	var dir = direction.normalized() if direction.length() > 0.01 else Vector2(face_direction)
	if dir.length() <= 0.01:
		dir = Vector2.RIGHT
	
	var weapon_data = _get_current_weapon_data()
	if weapon_data == null:
		return
	
	shoot_cooldown = weapon_data.fire_rate * GameState.get_ability_cooldown_multiplier()
	
	# Play shoot sound
	AudioManager.play_sfx(AudioManager.SfxType.SHOOT, 1.0, -6.0)
	
	if weapon_data.weapon_type == "melee":
		_melee_attack(dir, weapon_data)
	else:
		# Create projectiles
		var count = weapon_data.projectile_count
		var spread = weapon_data.spread_angle
		var parent_node = get_parent() if get_parent() != null else self
		
		for i in range(count):
			var angle_offset = (i - (count - 1) * 0.5) * spread
			var proj_dir = dir.rotated(angle_offset)
			
			var projectile = _create_projectile(proj_dir, weapon_data)
			parent_node.add_child(projectile)
	
	# Play attack animation
	animated_sprite.animation = "attack_%s" % _get_direction_suffix()
	animated_sprite.play()

func _melee_attack(direction: Vector2, weapon_data: Resource) -> void:
	var reach = weapon_data.range * GameState.TILE_SIZE
	var hit_center = global_position + direction * (reach * 0.5)
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.new()
	query.collision_mask = 1 << 2  # Enemy layer
	var circle_shape = CircleShape2D.new()
	circle_shape.radius = reach * 0.6
	query.shape = circle_shape
	query.transform = Transform2D(0.0, hit_center)
	
	var collisions = space_state.intersect_shape(query)
	for collision in collisions:
		var body = collision.get("collider")
		if body != null and body.is_in_group("enemy") and body.has_method("take_damage"):
			body.take_damage(weapon_data.base_damage, global_position)
	
	_spawn_ring_effect(hit_center, reach * 0.5, weapon_data.projectile_color)

static func _get_projectile_script() -> GDScript:
	if _projectile_script == null:
		var s = GDScript.new()
		s.source_code = """extends CharacterBody2D
var damage: float = 5.0
var lifetime: float = 1.0
var weapon_type: String = "ranged"
var age: float = 0.0

func _physics_process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
		return
	move_and_slide()
	for i in range(get_slide_collision_count()):
		var col = get_slide_collision(i)
		var collider = col.get_collider()
		if collider != null and collider.is_in_group("enemy"):
			if collider.has_method("take_damage"):
				collider.take_damage(damage, global_position)
			queue_free()
			return
		elif collider != null and not collider.is_in_group("player"):
			queue_free()
			return
"""
		s.reload()
		_projectile_script = s
	return _projectile_script

static func _get_fx_script() -> GDScript:
	if _fx_script == null:
		var s = GDScript.new()
		s.source_code = """extends Node2D
var max_radius: float = 32.0
var fx_color: Color = Color("75eff6")
var duration: float = 0.25
var elapsed: float = 0.0

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t = clampf(elapsed / duration, 0.0, 1.0)
	var r = lerpf(8.0, max_radius, t)
	var c = fx_color
	c.a = 1.0 - t
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 32, c, 2.5)
"""
		s.reload()
		_fx_script = s
	return _fx_script

func _spawn_ring_effect(pos: Vector2, radius: float, color: Color) -> void:
	var fx = Node2D.new()
	fx.set_script(_get_fx_script())
	fx.global_position = pos
	fx.set("max_radius", radius)
	fx.set("fx_color", color)
	var parent_node = get_parent() if get_parent() != null else self
	parent_node.add_child(fx)

func _create_projectile(direction: Vector2, weapon_data: Resource) -> Node2D:
	var projectile = CharacterBody2D.new()
	projectile.name = "Projectile"
	projectile.set_script(_get_projectile_script())
	projectile.collision_layer = 0
	projectile.collision_mask = (1 << 0) | (1 << 2)  # World + Enemy
	projectile.global_position = global_position + direction * 20.0
	projectile.velocity = direction * weapon_data.projectile_speed * GameState.TILE_SIZE
	
	# Visual
	var sprite = Sprite2D.new()
	var tex_size = max(4, int(weapon_data.projectile_size * 2))
	var img = Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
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
	query.transform = Transform2D(0.0, global_position)
	
	var collisions = space_state.intersect_shape(query)
	for collision in collisions:
		var body = collision.get("collider")
		if body != null and body.is_in_group("enemy") and body.has_method("take_damage"):
			body.take_damage(5.0, global_position)
	
	_spawn_ring_effect(global_position, radius, Color("75eff6"))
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
			var can_dash = true
			if world_grid != null and world_grid.has_method("world_to_cell") and world_grid.has_method("is_cell_owned"):
				var target_cell = world_grid.world_to_cell(target_pos)
				can_dash = world_grid.is_cell_owned(target_cell)
			if can_dash:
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
	if world_grid == null or not world_grid.has_method("world_to_cell"):
		return
	# Rotate conveyor under cursor (R key)
	var mouse_pos = get_global_mouse_position()
	var cell = world_grid.world_to_cell(mouse_pos)
	
	var parent_node = get_parent()
	var automation = parent_node.get_node_or_null("AutomationManager") if parent_node != null else null
	if automation != null and automation.has_method("rotate_belt"):
		if automation.rotate_belt(cell):
			EventBus.notification_requested.emit("Конвейер повернут", false)
		return
	
	# Fallback: rotate belt directly in GameState
	var key = "%d,%d" % [cell.x, cell.y]
	
	if GameState.conveyor_nodes.has(key):
		var node = GameState.conveyor_nodes[key]
		if node["type"] == "belt":
			var dirs = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
			var current_idx = dirs.find(node["dir"])
			var next_idx = (current_idx + 1) % dirs.size()
			node["dir"] = dirs[next_idx]
			EventBus.notification_requested.emit("Конвейер повернут", false)

func take_damage(amount: float, source: Variant = "") -> void:
	if invincibility > 0.0:
		return
	
	var source_str := str(source)
	
	# Apply damage reduction from hero abilities
	var hero_class = GameState.hero_class
	if hero_class == 1 and ability_timer > 0.0:  # Bastion shield
		amount *= 0.15
	
	hp -= amount
	invincibility = 1.2
	
	# Modular damage from combat hits (cpu / gpu / power)
	var module_damage = amount * 0.1
	var modules = ["cpu", "gpu", "power"]
	GameState.damage_module(modules[randi() % 3], module_damage)
	
	EventBus.player_damaged.emit(amount, source_str)
	EventBus.player_hp_changed.emit(hp, max_hp)
	
	AudioManager.play_sfx(AudioManager.SfxType.HIT)
	
	if hp <= 0.0:
		_on_death()

func _on_death() -> void:
	# Respawn at house
	hp = 60.0
	max_hp = 150.0 if GameState.house_max_hp > 100.0 else 100.0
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
	var data = WeaponDataScript.new()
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