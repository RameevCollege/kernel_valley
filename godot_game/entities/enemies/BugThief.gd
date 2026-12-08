extends "res://entities/enemies/EnemyBase.gd"
class_name BugThief

var _crop_target: Node2D = null

func _ready() -> void:
	super._ready()
	# Thieves prefer crops over combat
	state = "patrol"
	body_color = Color("f59e0b")
	queue_redraw()

func _exit_tree() -> void:
	if _crop_target != null and is_instance_valid(_crop_target):
		_crop_target.queue_free()
		_crop_target = null

func _update_target(player: Node2D, dist_to_player: float) -> void:
	# Look for ripe crops first
	var crop_target = _find_ripe_crop()
	
	if crop_target != null:
		target = crop_target
		target_position = crop_target.global_position
		state = "chase"
		return
	
	# If player is close, chase player
	if dist_to_player <= detection_range * 32.0:
		target = player
		target_position = player.global_position
		state = "chase"
	else:
		target = player
		target_position = player.global_position

func _find_ripe_crop() -> Node2D:
	# Check tiles for ripe crops
	var world = get_parent()
	if world == null or not world.has_method("get_farm_cells") or world.get("world_grid") == null:
		return null
	
	var farm_cells = world.get_farm_cells()
	var best_pos: Vector2 = Vector2.ZERO
	var found := false
	var best_dist = 99999.0
	
	for cell in farm_cells:
		var key = "%d,%d" % [cell.x, cell.y]
		if world.has_method("get_tile_data") and world.get_tile_data(key).has("growth"):
			var growth = world.get_tile_data(key)["growth"]
			if growth >= 20.0:
				var crop_pos = world.world_grid.cell_to_world(cell)
				var dist = global_position.distance_to(crop_pos)
				if dist < best_dist:
					best_dist = dist
					best_pos = crop_pos
					found = true
	
	if not found:
		return null
	
	if _crop_target == null or not is_instance_valid(_crop_target):
		_crop_target = Node2D.new()
		world.add_child(_crop_target)
	_crop_target.global_position = best_pos
	return _crop_target

func _state_attack(delta: float) -> void:
	super._state_attack(delta)
	
	# If target is a crop, steal it
	if target != null and target != get_tree().get_first_node_in_group("player"):
		var dist = global_position.distance_to(target.global_position)
		if dist <= attack_range * 32.0:
			_steal_crop()
			queue_free()  # Thief escapes after stealing

func _steal_crop() -> void:
	# Remove crop from world
	var world = get_parent()
	if world != null and world.has_method("remove_crop_at") and world.get("world_grid") != null and target != null:
		var cell = world.world_grid.world_to_cell(target.global_position)
		world.remove_crop_at(cell)
	
	if _event_bus != null:
		_event_bus.notification_requested.emit("Вор украл зрелую кукурузу!", true)
	if _audio_manager != null:
		_audio_manager.play_sfx(AudioManager.SfxType.ERROR)

func _on_core_damaged() -> void:
	super._on_core_damaged()
	# Thief becomes more desperate, moves faster when core damaged
	speed *= 1.2