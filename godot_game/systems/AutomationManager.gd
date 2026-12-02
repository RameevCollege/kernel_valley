extends Node
class_name AutomationManager

enum ItemType { NONE, CORN, PATCH, CHIP, AMMO }
enum NodeType { BELT, FACTORY, TURRET, BUNKER }

var tick_accum: float = 0.0
const TICK_RATE: float = 0.5

var _world: Node = null

func _ready() -> void:
	# Find world reference
	_world = get_tree().get_first_node_in_group("world")
	if _world == null:
		_world = get_parent()

func _physics_process(delta: float) -> void:
	tick_accum += delta
	if tick_accum < TICK_RATE:
		return
	tick_accum -= TICK_RATE
	
	_step_belts()
	_step_factories()
	_step_turrets()

func _step_belts() -> void:
	var conveyor_nodes = GameState.conveyor_nodes
	var moved: Dictionary = {}
	
	for key in conveyor_nodes.keys():
		var node = conveyor_nodes[key]
		if node["type"] != "belt":
			continue
		
		var item_type = node["item"]
		if item_type == ItemType.NONE or moved.has(key):
			continue
		
		var parts = key.split(",")
		var cell = Vector2i(int(parts[0]), int(parts[1]))
		var next_cell = cell + node["dir"]
		var next_key = "%d,%d" % [next_cell.x, next_cell.y]
		
		if not conveyor_nodes.has(next_key):
			# Check if it's bunker
			if next_cell == _world.bunker_position and item_type == ItemType.CORN:
				GameState.add_corn(1)
				node["item"] = ItemType.NONE
				moved[key] = true
				EventBus.conveyor_item_moved.emit(cell, next_cell, item_type)
			continue
		
		var target = conveyor_nodes[next_key]
		if target["type"] == "belt" and target["item"] == ItemType.NONE:
			target["item"] = item_type
			node["item"] = ItemType.NONE
			moved[next_key] = true
			EventBus.conveyor_item_moved.emit(cell, next_cell, item_type)
		elif target["type"] == "factory" and item_type == ItemType.CORN:
			target["input_buffer"] = target.get("input_buffer", 0) + 1
			node["item"] = ItemType.NONE
			EventBus.conveyor_item_moved.emit(cell, next_cell, item_type)
		elif target["type"] == "turret" and item_type == ItemType.AMMO:
			# Turret consumes ammo for buffed shots
			target["ammo_buffer"] = target.get("ammo_buffer", 0) + 1
			node["item"] = ItemType.NONE
			EventBus.conveyor_item_moved.emit(cell, next_cell, item_type)

func _step_factories() -> void:
	var conveyor_nodes = GameState.conveyor_nodes
	
	for key in conveyor_nodes.keys():
		var node = conveyor_nodes[key]
		if node["type"] != "factory":
			continue
		
		var recipe = node.get("recipe", 0)
		var input_needed = 2
		var process_time = 3.0
		var output_type = ItemType.PATCH
		var output_amount = 1
		
		match recipe:
			0:  # Patch
				input_needed = 2
				process_time = 3.0
				output_type = ItemType.PATCH
				output_amount = 1
			1:  # Chip
				input_needed = 3
				process_time = 5.0
				output_type = ItemType.CHIP
				output_amount = 1
			2:  # Ammo
				input_needed = 1
				process_time = 2.0
				output_type = ItemType.AMMO
				output_amount = 5
		
		# Consume input
		var input_buffer = node.get("input_buffer", 0)
		if input_buffer >= input_needed:
			node["timer"] = node.get("timer", 0.0) + TICK_RATE
			
			if node["timer"] >= process_time:
				node["timer"] = 0.0
				node["input_buffer"] = input_buffer - input_needed
				
				# Output to next belt
				var parts = key.split(",")
				var cell = Vector2i(int(parts[0]), int(parts[1]))
				
				# Find output direction (first belt connected to factory output)
				var output_cell = _find_factory_output(cell)
				if output_cell != null:
					var out_key = "%d,%d" % [output_cell.x, output_cell.y]
					if conveyor_nodes.has(out_key) and conveyor_nodes[out_key]["type"] == "belt":
						if conveyor_nodes[out_key]["item"] == ItemType.NONE:
							conveyor_nodes[out_key]["item"] = output_type
							EventBus.factory_produced.emit(int(output_type), output_amount)
							
							# Add to GameState resources
							match output_type:
								ItemType.PATCH:
									GameState.add_patches(output_amount)
								ItemType.CHIP:
									GameState.add_chips(output_amount)
								ItemType.AMMO:
									# Ammo stored in turret buffers
									pass
						else:
							# Buffer full, store in factory output buffer
							node["output_buffer"] = node.get("output_buffer", 0) + output_amount
					else:
						# No output belt, store in buffer
						node["output_buffer"] = node.get("output_buffer", 0) + output_amount

func _find_factory_output(factory_cell: Vector2i) -> Vector2i:
	# Check adjacent cells for belt
	var directions = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	for dir in directions:
		var next = factory_cell + dir
		var key = "%d,%d" % [next.x, next.y]
		if GameState.conveyor_nodes.has(key) and GameState.conveyor_nodes[key]["type"] == "belt":
			return next
	return Vector2i(-1, -1)

func _step_turrets() -> void:
	var conveyor_nodes = GameState.conveyor_nodes
	
	for key in conveyor_nodes.keys():
		var node = conveyor_nodes[key]
		if node["type"] != "turret":
			continue
		
		# Check for ammo buffer
		var ammo = node.get("ammo_buffer", 0)
		var has_ammo = ammo > 0
		
		# Find target
		var parts = key.split(",")
		var turret_pos = Vector2(int(parts[0]) * GameState.TILE_SIZE + GameState.TILE_SIZE / 2, int(parts[1]) * GameState.TILE_SIZE + GameState.TILE_SIZE / 2)
		
		var enemies = _get_enemies_in_range(turret_pos, 5.0 * GameState.TILE_SIZE)
		if enemies.is_empty():
			continue
		
		# Attack nearest
		var target = enemies[0]
		var damage = 2.0
		if has_ammo:
			damage = 4.0  # Double damage with ammo
			node["ammo_buffer"] = ammo - 1
		
		if target.has_method("take_damage"):
			target.take_damage(damage, turret_pos)
			AudioManager.play_sfx(AudioManager.SfxType.SHOOT, 0.8)
		
		EventBus.notification_requested.emit("Турель атакует!", false)

func _get_enemies_in_range(position: Vector2, range: float) -> Array[Node2D]:
	var enemies = []
	
	# Use world's space state if available
	var space_state = null
	if _world != null:
		space_state = _world.get_world_2d().direct_space_state
	else:
		space_state = get_tree().get_root().get_world_2d().direct_space_state
	
	if space_state == null:
		return []
	
	var query = PhysicsShapeQueryParameters2D.new()
	query.collision_mask = 1 << 2  # Enemy layer
	var circle_shape = CircleShape2D.new()
	circle_shape.radius = range
	query.shape = circle_shape
	query.transform.origin = position
	
	var collisions = space_state.intersect_shape(query)
	for collision in collisions:
		var body = collision.get_collider()
		if body.is_in_group("enemy"):
			enemies.append(body)
	
	# Sort by distance
	enemies.sort_custom(func(a, b): return a.global_position.distance_to(position) < b.global_position.distance_to(position))
	return enemies

func add_item_to_belt(cell: Vector2i, item_type: ItemType) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	if not GameState.conveyor_nodes.has(key):
		return false
	
	var node = GameState.conveyor_nodes[key]
	if node["type"] != "belt" or node["item"] != ItemType.NONE:
		return false
	
	node["item"] = item_type
	return true

func harvest_crop_at(cell: Vector2i) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	if not GameState.conveyor_nodes.has(key):
		return false
	
	var node = GameState.conveyor_nodes[key]
	if node["type"] != "belt":
		return false
	
	# Check adjacent farm tiles for ripe crops
	var directions = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
	for dir in directions:
		var farm_cell = cell + dir
		if _world != null and _world.has_method("is_crop_ripe") and _world.is_crop_ripe(farm_cell):
			_world.harvest_crop(farm_cell)
			node["item"] = ItemType.CORN
			# Replant if seeds available
			if GameState.seeds > 0:
				GameState.seeds -= 1
				GameState.planted += 1
				_world.plant_crop(farm_cell)
			return true
	
	return false

func set_factory_recipe(cell: Vector2i, recipe: int) -> bool:
	var key = "%d,%d" % [cell.x, cell.y]
	if not GameState.conveyor_nodes.has(key):
		return false
	
	var node = GameState.conveyor_nodes[key]
	if node["type"] != "factory":
		return false
	
	node["recipe"] = recipe
	GameState.factory_recipes[key] = recipe
	return true

func get_factory_info(cell: Vector2i) -> Dictionary:
	var key = "%d,%d" % [cell.x, cell.y]
	if not GameState.conveyor_nodes.has(key):
		return {}
	
	var node = GameState.conveyor_nodes[key]
	if node["type"] != "factory":
		return {}
	
	return {
		"recipe": node.get("recipe", 0),
		"input_buffer": node.get("input_buffer", 0),
		"output_buffer": node.get("output_buffer", 0),
		"timer": node.get("timer", 0.0),
	}

func calculate_offline_production(elapsed_seconds: float) -> Dictionary:
	# Simplified offline calculation
	var corn_produced = 0
	var patches_produced = 0
	var chips_produced = 0
	var ammo_produced = 0
	
	# Count factories
	var factory_count = 0
	var chip_factory_count = 0
	var ammo_factory_count = 0
	
	for key in GameState.conveyor_nodes:
		var node = GameState.conveyor_nodes[key]
		if node["type"] == "factory":
			var recipe = node.get("recipe", 0)
			if recipe == 0:
				factory_count += 1
			elif recipe == 1:
				chip_factory_count += 1
			elif recipe == 2:
				ammo_factory_count += 1
	
	# Assume 50% uptime
	var effective_time = elapsed_seconds * 0.5
	
	patches_produced = int(factory_count * effective_time / 3.0)
	chips_produced = int(chip_factory_count * effective_time / 5.0)
	ammo_produced = int(ammo_factory_count * effective_time / 2.0) * 5
	
	return {
		"corn": patches_produced * 2,  # 2 corn per patch
		"patches": patches_produced,
		"chips": chips_produced,
		"ammo": ammo_produced,
	}