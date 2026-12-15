extends CharacterBody2D
class_name EnemyBase

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hp_bar: Node2D = $HPBar
@onready var hp_bar_fill: ColorRect = $HPBar/Fill
@onready var hp_bar_bg: ColorRect = $HPBar/BG

## Enemy data
var enemy_data: Resource = null
var enemy_id: String = ""

## Stats
var hp: float = 10.0
var max_hp: float = 10.0
var speed: float = 1.0
var damage: float = 2.0
var attack_cooldown: float = 1.0
var attack_timer: float = 0.0
var attack_range: float = 1.5

## Modular damage
var shield_hp: float = 0.0
var max_shield_hp: float = 0.0
var core_hp: float = 0.0
var max_core_hp: float = 0.0
var shield_active: bool = true
var core_damaged: bool = false

## AI
var target: Node2D = null
var target_position: Vector2 = Vector2.ZERO
var state: String = "idle"  # idle, chase, attack, flee, patrol
var patrol_points: Array[Vector2] = []
var patrol_index: int = 0
var detection_range: float = 4.0
var wander_timer: float = 0.0

## Visual
var body_color: Color = Color("ca5c78")
var is_boss: bool = false
var size: float = 18.0
var _sprite: Sprite2D = null

## Rewards
var xp_reward: int = 5
var credit_reward: int = 3

var _audio_manager = null
var _event_bus = null
var _game_state = null

func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 1 << 2  # Enemy layer
	collision_mask = 1 << 0 | 1 << 1  # World + Player
	
	_audio_manager = get_node_or_null("/root/AudioManager")
	_event_bus = get_node_or_null("/root/EventBus")
	_game_state = get_node_or_null("/root/GameState")
	
	_setup_hp_bar()
	_randomize_patrol()
	queue_redraw()

func _setup_hp_bar() -> void:
	hp_bar_bg.color = Color(0.1, 0.1, 0.1, 0.8)
	hp_bar_fill.color = Color("82e86e")
	hp_bar.visible = false

func _randomize_patrol() -> void:
	# Generate random patrol points around spawn
	var rng = RandomNumberGenerator.new()
	rng.randomize()
	for i in range(4):
		patrol_points.append(global_position + Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100)))

func initialize(data: Resource, wave: int = 1, difficulty: int = 1) -> void:
	enemy_data = data
	enemy_id = data.enemy_id
	
	max_hp = data.get_scaled_hp(wave, difficulty)
	hp = max_hp
	speed = data.get_scaled_speed(wave, difficulty)
	damage = data.get_scaled_damage(wave, difficulty)
	attack_cooldown = data.attack_cooldown
	attack_range = data.attack_range
	
	shield_hp = data.get_shield_hp()
	max_shield_hp = shield_hp
	core_hp = data.get_core_hp()
	max_core_hp = core_hp
	shield_active = shield_hp > 0
	core_damaged = false
	
	is_boss = data.is_boss
	body_color = data.boss_sprite_color if is_boss else data.sprite_color
	size = data.boss_size if is_boss else data.size
	
	detection_range = data.detection_range
	xp_reward = data.xp_reward
	credit_reward = data.credit_reward
	
	_update_visual()
	_update_hp_bar()

func _physics_process(delta: float) -> void:
	if hp <= 0:
		return
	
	attack_timer = max(0.0, attack_timer - delta)
	
	_update_ai(delta)
	_move(delta)
	_update_visual()
	_update_hp_bar()

func _update_ai(delta: float) -> void:
	# Find player
	var player = get_tree().get_first_node_in_group("player")
	if player == null:
		_state_idle(delta)
		return
	
	var dist_to_player = global_position.distance_to(player.global_position)
	
	# Check for nearby targets based on enemy type
	_update_target(player, dist_to_player)
	
	match state:
		"chase":
			_state_chase(delta)
		"attack":
			_state_attack(delta)
		"flee":
			_state_flee(delta)
		"patrol":
			_state_patrol(delta, dist_to_player)
		_:
			_state_idle(delta)

func _update_target(player: Node2D, dist_to_player: float) -> void:
	# Override in subclasses
	target = player
	target_position = player.global_position

func _state_idle(delta: float) -> void:
	wander_timer -= delta
	if wander_timer <= 0.0:
		state = "patrol"
		wander_timer = randf_range(2.0, 5.0)

func _state_patrol(delta: float, dist_to_player: float) -> void:
	if patrol_points.is_empty():
		state = "idle"
		return
	
	var target_point = patrol_points[patrol_index]
	var dist = global_position.distance_to(target_point)
	
	if dist < 20.0:
		patrol_index = (patrol_index + 1) % patrol_points.size()
	else:
		var dir = (target_point - global_position).normalized()
		velocity = dir * speed * 32 * 0.5
	
	if dist_to_player < detection_range * 32.0:
		state = "chase"

func _state_chase(delta: float) -> void:
	if target == null:
		state = "idle"
		return
	
	var dist = global_position.distance_to(target.global_position)
	
	if dist <= attack_range * 32.0:
		state = "attack"
		return
	
	var dir = (target.global_position - global_position).normalized()
	velocity = dir * speed * 32

func _state_attack(delta: float) -> void:
	velocity = Vector2.ZERO
	
	if target == null:
		state = "idle"
		return
	
	var dist = global_position.distance_to(target.global_position)
	
	if dist > attack_range * 32.0 * 1.2:
		state = "chase"
		return
	
	if attack_timer <= 0.0:
		_attack()
		attack_timer = attack_cooldown

func _state_flee(delta: float) -> void:
	if target == null:
		state = "idle"
		return
	
	var dir = (global_position - target.global_position).normalized()
	velocity = dir * speed * 32 * 1.5

func _move(delta: float) -> void:
	if velocity.length() > 0.1:
		move_and_slide()

func _attack() -> void:
	if target == null or not target.has_method("take_damage"):
		return
	
	target.take_damage(damage, global_position)
	if _audio_manager != null:
		_audio_manager.play_sfx(AudioManager.SfxType.ENEMY_HIT)

func take_damage(amount: float, source_position: Vector2) -> void:
	if hp <= 0:
		return
	
	# Modular damage system
	if shield_active and shield_hp > 0:
		shield_hp -= amount
		if shield_hp <= 0:
			shield_hp = 0
			shield_active = false
			_on_shield_broken()
		if _audio_manager != null:
			_audio_manager.play_sfx(AudioManager.SfxType.HIT, 1.2)
		_update_hp_bar()
		queue_redraw()
		return
	
	if not core_damaged and core_hp > 0:
		core_hp -= amount
		if core_hp <= 0:
			core_hp = 0
			core_damaged = true
			_on_core_damaged()
		if _audio_manager != null:
			_audio_manager.play_sfx(AudioManager.SfxType.HIT, 0.8)
		_update_hp_bar()
		queue_redraw()
		return
	
	# Regular HP damage
	hp -= amount
	if _audio_manager != null:
		_audio_manager.play_sfx(AudioManager.SfxType.ENEMY_HIT)
	
	if hp <= 0:
		die()
	
	_update_hp_bar()
	queue_redraw()

func _on_shield_broken() -> void:
	# Shield broken - visual effect
	if _event_bus != null:
		_event_bus.notification_requested.emit("Щит врага разрушен!", false)
	# Disable aura effects
	pass

func _on_core_damaged() -> void:
	# Core damaged - slow down
	speed *= 0.5
	if _event_bus != null:
		_event_bus.notification_requested.emit("Ядро питания врага повреждено!", false)

func _update_hp_bar() -> void:
	if hp_bar == null or hp_bar_fill == null:
		return
	if max_hp <= 0:
		hp_bar.visible = false
		return
	
	hp_bar.visible = true
	var total_hp = max_hp + max_shield_hp + max_core_hp
	var current_hp = hp + shield_hp + core_hp
	var ratio = current_hp / total_hp
	
	# Update fill width
	var bar_width = 30.0
	hp_bar_fill.size = Vector2(bar_width * ratio, 4.0)
	
	# Color based on state
	if shield_active:
		hp_bar_fill.color = Color("64e9f4")  # Blue for shield
	elif not core_damaged and core_hp > 0:
		hp_bar_fill.color = Color("e0a852")  # Yellow for core
	else:
		hp_bar_fill.color = Color("82e86e")  # Green for HP

func _update_visual() -> void:
	# Update collision shape size
	if collision_shape != null and collision_shape.shape != null:
		if collision_shape.shape is CircleShape2D:
			collision_shape.shape.radius = size / 2
		elif collision_shape.shape is RectangleShape2D:
			collision_shape.shape.size = Vector2(size, size)
	var sprite_path := "res://assets/sprites/entities/%s.png" % enemy_id
	if enemy_id != "" and ResourceLoader.exists(sprite_path):
		var tex: Texture2D = load(sprite_path)
		if tex != null:
			if _sprite == null:
				_sprite = Sprite2D.new()
				_sprite.name = "Sprite2D"
				add_child(_sprite)
			_sprite.texture = tex
			var target_px = maxf(size, 28.0)
			var ts = maxf(1.0, float(tex.get_width()))
			_sprite.scale = Vector2(target_px / ts, target_px / ts)
	queue_redraw()

func _draw() -> void:
	var radius = size * 0.5
	if _sprite == null:
		# Body
		draw_circle(Vector2.ZERO, radius, body_color)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, Color("07313c"), 1.5)
		# Eyes
		var eye_offset_x = radius * 0.35
		var eye_offset_y = -radius * 0.2
		var eye_r = maxf(1.5, radius * 0.15)
		draw_circle(Vector2(-eye_offset_x, eye_offset_y), eye_r, Color("07313c"))
		draw_circle(Vector2(eye_offset_x, eye_offset_y), eye_r, Color("07313c"))
		# Boss core highlight
		if is_boss:
			draw_arc(Vector2.ZERO, radius * 0.55, 0.0, TAU, 16, Color("f8f5a2"), 1.5)
	# Shield ring
	if shield_active and shield_hp > 0:
		draw_arc(Vector2.ZERO, radius + 3.0, 0.0, TAU, 24, Color("64e9f4"), 2.0)

func die() -> void:
	hp = 0
	velocity = Vector2.ZERO
	
	# Rewards
	if _game_state != null:
		_game_state.add_credits(credit_reward)
	if _event_bus != null:
		_event_bus.enemy_killed.emit(enemy_id, global_position)
		_event_bus.notification_requested.emit("Враг уничтожен: +%d кредитов" % credit_reward, false)
	if _audio_manager != null:
		_audio_manager.play_sfx(AudioManager.SfxType.ENEMY_DEATH)
	
	# Drop weapon if boss
	if is_boss and enemy_data != null and enemy_data.drops_weapon:
		_drop_weapon()
	
	queue_free()

func _drop_weapon() -> void:
	# Emit signal for weapon drop
	pass

func get_save_data() -> Dictionary:
	return {
		"enemy_id": enemy_id,
		"hp": hp,
		"max_hp": max_hp,
		"position": [global_position.x, global_position.y],
		"shield_hp": shield_hp,
		"core_hp": core_hp,
		"shield_active": shield_active,
		"core_damaged": core_damaged,
		"state": state,
	}