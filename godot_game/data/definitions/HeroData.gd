extends Resource
class_name HeroData

@export var hero_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var base_speed: float = 3.5
@export var base_hp: float = 100.0

@export var ability_name: String = ""
@export var ability_description: String = ""
@export var ability_cooldown: float = 12.0
@export var ability_duration: float = 4.0

@export var ability_type: String = ""  # dash, aoe_damage, shield, hack, drone_boost

@export var starting_weapon: int = 0
@export var preferred_weapons: Array[int] = []

@export var passive_bonuses: Dictionary = {}
# e.g., {"conveyor_speed": 1.2, "factory_output": 1.1, "drone_capacity": 1}

@export var cost: int = 0
@export var unlock_condition: String = ""  # "build_tavern", "complete_quest", etc.

@export var color: Color = Color("9bd5d9")
@export var icon_path: String = ""

func get_modified_speed(game_state: GameState) -> float:
	var speed = base_speed
	if game_state.power_hp < 50.0:
		speed *= 0.65
	if passive_bonuses.has("speed_multiplier"):
		speed *= passive_bonuses["speed_multiplier"]
	return speed

func get_modified_hp(game_state: GameState) -> float:
	var hp = base_hp
	if game_state.home_upgraded:
		hp = 150.0
	if passive_bonuses.has("hp_multiplier"):
		hp *= passive_bonuses["hp_multiplier"]
	return hp

func get_ability_cooldown(game_state: GameState) -> float:
	var cd = ability_cooldown
	if game_state.power_hp < 50.0:
		cd *= 2.0
	if game_state.cpu_hp < 50.0:
		cd *= 1.5
	if passive_bonuses.has("cooldown_reduction"):
		cd *= passive_bonuses["cooldown_reduction"]
	return cd

func apply_passive_bonuses(game_state: GameState) -> void:
	# These would be applied by the game systems
	pass