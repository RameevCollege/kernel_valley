extends Resource
class_name WeaponData

@export var weapon_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var base_damage: float = 5.0
@export var fire_rate: float = 0.3
@export var projectile_speed: float = 12.0
@export var projectile_lifetime: float = 1.0
@export var projectile_count: int = 1
@export var spread_angle: float = 0.14

@export var weapon_type: String = "ranged"  # ranged, melee, emp
@export var range: float = 8.0
@export var knockback: float = 0.0

@export var cost: int = 0
@export var biome_specific: int = -1  # -1 for all, 0-3 for specific biome

@export var projectile_color: Color = Color("7af8ff")
@export var projectile_size: float = 3.0

@export var special_effect: String = ""  # pierce, explosive, emp, lifesteal
@export var effect_chance: float = 1.0
@export var effect_value: float = 0.0

@export var upgrade_level: int = 0
@export var max_upgrade_level: int = 3

@export var sprite_path: String = ""
@export var icon_path: String = ""

func get_damage_at_level(level: int) -> float:
	return base_damage * pow(1.25, level)

func get_fire_rate_at_level(level: int) -> float:
	return fire_rate * pow(0.9, level)

func get_projectile_count_at_level(level: int) -> float:
	return projectile_count + level

func get_biome_weapon_name(biome: int) -> String:
	match biome:
		0: return "Ядро протокола"      # Cyber Village
		1: return "Песчаный шторм"      # Desert
		2: return "Крио-рельса"         # Tundra
		3: return "Споровый залп"       # Swamp
	return display_name

func is_unlocked_for_biome(biome: int) -> bool:
	return biome_specific == -1 or biome_specific == biome