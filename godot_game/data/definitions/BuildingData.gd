extends Resource
class_name BuildingData

@export var building_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var cost: int = 0
@export var category: String = "production"  # production, defense, utility, special

@export var size: Vector2i = Vector2i(3, 2)  # in tiles
@export var requires_power: bool = false
@export var power_consumption: int = 0

@export var produces_items: bool = false
@export var production_type: GameState.ItemType = GameState.ItemType.NONE
@export var production_rate: float = 1.0  # per second
@export var production_amount: int = 1

@export var storage_capacity: int = 0
@export var accepted_inputs: Array[GameState.ItemType] = []

@export var attack_damage: float = 0.0
@export var attack_range: float = 5.0
@export var attack_cooldown: float = 1.0
@export var attack_projectile_color: Color = Color("7af8ff")

@export var provides_passive_income: bool = false
@export var passive_income_amount: int = 0
@export var passive_income_interval: float = 120.0  # per wave

@export var unlocks_feature: String = ""  # heroes, weapons, seeds, lab, workshop, drone_painter

@export var sprite_path: String = ""
@export var preview_sprite_path: String = ""

@export var can_be_built_on_plot: bool = true
@export var max_per_village: int = 1

func get_production_per_tick(tick_rate: float) -> int:
	return int(production_rate * tick_rate * production_amount)

func is_unlocked(built_buildings: Array[int], building_definitions: Array[BuildingData]) -> bool:
	if max_per_village <= 1:
		for idx in built_buildings:
			if idx >= 0 and idx < building_definitions.size():
				if building_definitions[idx].building_id == building_id:
					return false
	return true