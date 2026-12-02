extends CharacterBody2D
class_name HelperDrone

## Drone stats (set by DronePainter)
var speed: float = 60.0
var armor: float = 10.0
var carry: int = 1
var damage: float = 2.0
var role: int = 0  # 0 = Farmer, 1 = Defender
var pixels: PackedByteArray = PackedByteArray()

## AI state
var target: Node2D = null
var state: String = "idle"  # idle, chase, harvest, deliver, attack
var carry_amount: int = 0
var max_carry: int = 1
var attack_timer: float = 0.0
var attack_cooldown: float = 1.0
var attack_range: float = 40.0
var detection_range: float = 160.0

var _world: Node = null
var _event_bus: Node = null
var _game_state: Node = null
var _target_node: Node2D = null

func _ready() -> void:
	add_to_group("drone")
	var collision = get_node_or_null("CollisionShape2D")
	if collision != null:
		var shape = CircleShape2D.new()
		shape.radius = 8.0
		collision.shape = shape
	_world = get_tree().get_first_node_in_group("world")
	_event_bus = get_node_or_null("/root/EventBus")
	_game_state = get_node_or_null("/root/GameState")
	
	# Apply stats
	max_carry = carry
	carry_amount = 0
	
	# Ensure visible default sprite if none set yet
	var sprite = get_node_or_null("Sprite")
	if sprite != null and sprite.texture == null:
		sprite.texture = _create_default_texture()
	queue_redraw()
	
	# Random starting position near center
	if _world:
		var rng = RandomNumberGenerator.new()
		rng.randomize()
		global_position = Vector2(rng.randf_range(100, 400), rng.randf_range(100, 300))

func _exit_tree() -> void:
	if _target_node != null and is_instance_valid(_target_node):
		_target_node.queue_free()
		_target_node = null

func _create_default_texture() -> ImageTexture:
	var img = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body_col = Color("4ADE80") if role == 0 else Color("EFFE74")
	for y in range(2, 6):
		for x in range(2, 6):
			img.set_pixel(x, y, body_col)
	img.set_pixel(1, 3, Color("75eff6"))
	img.set_pixel(6, 3, Color("75eff6"))
	img.set_pixel(3, 3, Color("07313c"))
	img.set_pixel(4, 3, Color("07313c"))
	return ImageTexture.create_from_image(img)

func _draw() -> void:
	var sprite = get_node_or_null("Sprite")
	if sprite == null or sprite.texture == null:
		var col = Color("4ADE80") if role == 0 else Color("EFFE74")
		draw_rect(Rect2(-8, -8, 16, 16), col)
		draw_rect(Rect2(-8, -8, 16, 16), Color("07313c"), false, 1.5)

func set_stats(stats: Dictionary, texture: ImageTexture, drone_role: int) -> void:
	speed = float(stats["speed"]) if stats.has("speed") else 60.0
	armor = float(stats["armor"]) if stats.has("armor") else 10.0
	carry = int(stats["carry"]) if stats.has("carry") else 1
	damage = float(stats["damage"]) if stats.has("damage") else 2.0
	role = drone_role
	pixels = stats["pixels"] if stats.has("pixels") else PackedByteArray()
	max_carry = carry
	carry_amount = 0
	
	# Set sprite texture
	var sprite = $Sprite
	if sprite and texture:
		sprite.texture = texture
	
	# Set label text based on role
	var label = $Label
	if label:
		label.text = "ДРОН-ФЕРМЕР" if role == 0 else "ДРОН-ЗАЩИТНИК"
		label.add_theme_color_override("font_color", Color("4ADE80") if role == 0 else Color("EFFE74"))

func _physics_process(delta: float) -> void:
	if not _world:
		return
	
	attack_timer = max(0.0, attack_timer - delta)
	_update_ai(delta)
	_move(delta)

func _update_ai(delta: float) -> void:
	var player = get_tree().get_first_node_in_group("player")
	
	match role:
		0: _update_farmer_ai(player, delta)
		1: _update_defender_ai(player, delta)

func _update_farmer_ai(player: Node2D, delta: float) -> void:
	match state:
		"idle":
			# Find nearest ripe crop or seeds to plant
			var crop_cell = _find_ripe_crop()
			if crop_cell != null:
				target = _make_target_node(crop_cell)
				state = "harvest"
			else:
				state = "idle"
			
		"harvest":
			if target == null or not is_instance_valid(target):
				state = "idle"
				return
			var dist = global_position.distance_to(target.global_position)
			if dist > 40.0:
				velocity = (target.global_position - global_position).normalized() * speed
			else:
				velocity = Vector2.ZERO
				_harvest_crop()
				state = "deliver"
			
		"deliver":
			if carry_amount <= 0:
				state = "idle"
				target = null
				return
			# Deliver to bunker or conveyor
			var bunker_pos = _world.get_bunker_position() if _world.has_method("get_bunker_position") else Vector2(550, 320)
			if global_position.distance_to(bunker_pos) > 60.0:
				velocity = (bunker_pos - global_position).normalized() * speed
			else:
				velocity = Vector2.ZERO
				_deliver_corn()
				state = "idle"

func _update_defender_ai(player: Node2D, delta: float) -> void:
	var enemy = _find_nearest_enemy()
	if enemy != null:
		target = enemy
		state = "attack"
	else:
		state = "idle"
		target = null
	
	match state:
		"idle":
			# Patrol around center
			if target == null:
				var center = Vector2(320, 320)
				if global_position.distance_to(center) > 100.0:
					velocity = (center - global_position).normalized() * speed * 0.5
				else:
					velocity = Vector2.ZERO
		
		"attack":
			if target == null or not is_instance_valid(target) or not target.is_inside_tree():
				state = "idle"
				return
			var dist = global_position.distance_to(target.global_position)
			if dist > attack_range:
				velocity = (target.global_position - global_position).normalized() * speed
			else:
				velocity = Vector2.ZERO
				if attack_timer <= 0.0:
					if target.has_method("take_damage"):
						target.take_damage(damage, global_position)
					attack_timer = attack_cooldown

func _find_ripe_crop() -> Vector2i:
	if not _world or not _world.has_method("get_farm_cells"):
		return Vector2i(-1, -1)
	
	var farm_cells = _world.get_farm_cells()
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_dist: float = 1e9
	
	for cell in farm_cells:
		var key = "%d,%d" % [cell.x, cell.y]
		if _world.has_method("get_tile_data"):
			var tile = _world.get_tile_data(key)
			if tile and tile.has("growth") and float(tile["growth"]) >= 20.0:
				var crop_pos = _world.grid_cell_to_world(cell) if _world.has_method("grid_cell_to_world") else Vector2(cell.x * 32, cell.y * 32)
				var dist = global_position.distance_to(crop_pos)
				if dist < best_dist:
					best_dist = dist
					best_cell = cell
	
	return best_cell

func _find_nearest_enemy() -> Node2D:
	var enemies = []
	var world = _world
	if world == null:
		return null
	
	for child in world.get_children():
		if child.is_in_group("enemy"):
			enemies.append(child)
	
	if enemies.is_empty():
		return null
	
	var nearest: Node2D = null
	var nearest_dist: float = 1e9
	for enemy in enemies:
		var dist = global_position.distance_to(enemy.global_position)
		if dist < nearest_dist and dist < detection_range:
			nearest_dist = dist
			nearest = enemy
	
	return nearest

func _make_target_node(cell: Vector2i) -> Node2D:
	var pos = Vector2(cell.x * 32 + 16, cell.y * 32 + 16)
	if _target_node == null or not is_instance_valid(_target_node):
		_target_node = Node2D.new()
		_world.add_child(_target_node)
	_target_node.global_position = pos
	return _target_node

func _harvest_crop() -> void:
	if not _world or not _world.has_method("harvest_crop") or target == null or not is_instance_valid(target):
		return
	
	var cell := Vector2i(-1, -1)
	if _world.get("world_grid") != null and _world.world_grid.has_method("world_to_cell"):
		cell = _world.world_grid.world_to_cell(target.global_position)
	else:
		cell = Vector2i(int(target.global_position.x / 32.0), int(target.global_position.y / 32.0))
	if cell != Vector2i(-1, -1):
		_world.harvest_crop(cell)
		if _game_state != null:
			_game_state.add_corn(2)
			_game_state.add_credits(3)
			_game_state.harvested += 1
		carry_amount = min(carry_amount + 1, max_carry)

func _deliver_corn() -> void:
	if carry_amount > 0:
		if _game_state != null:
			_game_state.add_corn(carry_amount)
			_game_state.add_credits(carry_amount * 3)
		carry_amount = 0

func _move(delta: float) -> void:
	if velocity.length() > 0.1:
		move_and_slide()

func take_damage(amount: float, source_position: Vector2) -> void:
	# Drones have armor that reduces damage
	var actual_damage = max(0.1, amount - armor)
	var sprite = $Sprite
	if sprite:
		sprite.modulate = Color(1, 0.5, 0.5, 1)
		var tween = create_tween()
		tween.tween_property(sprite, "modulate", Color(1, 1, 1, 1), 0.2)
	
	# Simple drone destruction - could be made more complex
	if armor <= 0:
		queue_free()

func get_save_data() -> Dictionary:
	return {
		"role": role,
		"speed": speed,
		"armor": armor,
		"carry": carry,
		"damage": damage,
		"position": [global_position.x, global_position.y],
		"pixels": pixels,
	}
