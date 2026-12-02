extends EnemyBase
class_name TrojanGolem

func _ready() -> void:
	super._ready()
	# Trojans are tanks that break walls and conveyors
	state = "patrol"
	size = 28.0

func _update_target(player: Node2D, dist_to_player: float) -> void:
	# Look for buildings to destroy
	var building_target = _find_building_target()
	
	if building_target != null:
		target = building_target
		target_position = building_target.global_position
		state = "chase"
		return
	
	# Chase player if close
	if dist_to_player <= detection_range:
		target = player
		target_position = player.global_position
		state = "chase"
	else:
		target = player
		target_position = player.global_position

func _find_building_target() -> Node2D:
	var world = get_parent()
	if world == null:
		return null
	
	# Check conveyor nodes and buildings
	if world.has_method("get_conveyor_nodes"):
		var conveyors = world.get_conveyor_nodes()
		for key in conveyors:
			var node = conveyors[key]
			# Target conveyors and factories
			if node["type"] in ["belt", "factory"]:
				var parts = key.split(",")
				var cell = Vector2i(int(parts[0]), int(parts[1]))
				var pos = WorldGrid.cell_to_world(cell)
				
				var target_node = Node2D.new()
				target_node.global_position = pos
				target_node.name = "BuildingTarget"
				target_node.set_meta("cell", cell)
				target_node.set_meta("node_type", node["type"])
				world.add_child(target_node)
				return target_node
	
	return null

func _attack() -> void:
	if target == null:
		return
	
	# Check if target is a building
	if target.has_meta("node_type"):
		var node_type = target.get_meta("node_type")
		var cell = target.get_meta("cell")
		
		if node_type == "belt":
			_Destroy_conveyor(cell)
		elif node_type == "factory":
			_Destroy_factory(cell)
		
		target.queue_free()
		return
	
	# Regular attack on player/house
	super._attack()
	
	# Trojans also damage structures near player
	if target.is_in_group("player"):
		_Damage_nearby_structures()

func _Destroy_conveyor(cell: Vector2i) -> void:
	var world = get_parent()
	if world != null and world.has_method("remove_building"):
		world.remove_building(cell)
	_event_bus.notification_requested.emit("Троян разрушил конвейер!", true)

func _Destroy_factory(cell: Vector2i) -> void:
	var world = get_parent()
	if world != null and world.has_method("remove_building"):
		world.remove_building(cell)
	_event_bus.notification_requested.emit("Троян уничтожил завод!", true)

func _Damage_nearby_structures() -> void:
	# Damage nearby conveyors/turrets
	var world = get_parent()
	if world == null:
		return
	
	var radius = 3.0 * 32
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.create(CircleShape2D.new(), global_position)
	query.collision_mask = 1 << 3  # Building layer
	query.shape.radius = radius
	
	var collisions = space_state.intersect_shape(query)
	for collision in collisions:
		var body = collision.get_collider()
		if body.has_method("take_damage"):
			body.take_damage(damage * 2.0, global_position)

func _on_core_damaged() -> void:
	super._on_core_damaged()
	# Trojan becomes slower but hits harder
	speed *= 0.5
	damage *= 1.5