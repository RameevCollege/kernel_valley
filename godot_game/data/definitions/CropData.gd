extends Resource
class_name CropData

@export var crop_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var biome_index: int = 0
@export var growth_time: float = 20.0

@export var yield_amount: int = 2
@export var credit_reward: int = 3

@export var seed_cost: int = 2
@export var seed_shop_price: int = 10  # for 5 seeds

@export var stage_textures: Array[Texture2D] = []
@export var final_crop_color: Color = Color("9ede46")

@export var can_grow_on_biomes: Array[int] = [0, 1, 2, 3]
@export var requires_water: bool = false
@export var water_consumption: float = 0.0

## Factory conversion
@export var factory_output: String = "patch"  # patch, chip, ammo
@export var factory_input_amount: int = 2
@export var factory_process_time: float = 3.0
@export var factory_output_amount: int = 1

func is_compatible_with_biome(biome: int) -> bool:
	return biome in can_grow_on_biomes

func get_factory_output_type() -> GameState.ItemType:
	match factory_output:
		"patch": return GameState.ItemType.PATCH
		"chip": return GameState.ItemType.CHIP
		"ammo": return GameState.ItemType.AMMO
	return GameState.ItemType.NONE