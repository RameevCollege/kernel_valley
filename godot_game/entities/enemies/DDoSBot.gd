extends "res://entities/enemies/EnemyBase.gd"
class_name DDoSBot

func _ready() -> void:
	super._ready()
	# DDoS bots go straight for player or house
	state = "chase"

func _update_target(player: Node2D, dist_to_player: float) -> void:
	# Also target house
	var house = get_tree().get_first_node_in_group("house")
	
	if house != null:
		var dist_to_house = global_position.distance_to(house.global_position)
		if dist_to_house < dist_to_player:
			target = house
			target_position = house.global_position
			return
	
	target = player
	target_position = player.global_position

func _attack() -> void:
	super._attack()
	
	# DDoS bots damage player modules
	if target != null and target.is_in_group("player"):
		# Random module damage
		var modules = ["cpu", "gpu", "power"]
		var module = modules[randi() % modules.size()]
		if _game_state != null:
			_game_state.damage_module(module, 5.0)
		if _event_bus != null:
			_event_bus.notification_requested.emit("DDoS-атака: %s поврежден!" % module.to_upper(), true)

func _on_shield_broken() -> void:
	super._on_shield_broken()
	# DDoS bot becomes more aggressive when shield broken
	damage *= 1.3
	attack_cooldown *= 0.8