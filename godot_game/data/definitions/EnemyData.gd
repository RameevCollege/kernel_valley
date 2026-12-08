extends Resource
class_name EnemyData

@export var enemy_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var base_hp: float = 10.0
@export var base_speed: float = 1.0
@export var base_damage: float = 2.0
@export var attack_cooldown: float = 1.0
@export var attack_range: float = 1.5

@export var xp_reward: int = 5
@export var credit_reward: int = 3

@export var can_steal_crops: bool = false
@export var prefers_crops: bool = false
@export var avoids_combat: bool = false
@export var is_boss: bool = false

@export var shield_hp: float = 0.0
@export var core_hp: float = 0.0

@export var drops_weapon: bool = false
@export var weapon_drop_id: String = ""

@export var sprite_color: Color = Color("ca5c78")
@export var boss_sprite_color: Color = Color("f3449a")
@export var size: float = 18.0
@export var boss_size: float = 30.0

@export var movement_pattern: String = "chase"  # chase, patrol, flee, ambush
@export var detection_range: float = 4.0

## Damage multipliers per wave
@export var hp_per_wave: float = 1.4
@export var damage_per_wave: float = 0.2
@export var speed_per_wave: float = 0.03

## Difficulty multipliers
@export var difficulty_multipliers: Array[float] = [0.75, 1.0, 1.3, 1.7]

func get_scaled_hp(wave: int, difficulty: int) -> float:
	var mult = difficulty_multipliers[clamp(difficulty, 0, 3)]
	return base_hp * mult * pow(1.0 + hp_per_wave / 10.0, wave)

func get_scaled_damage(wave: int, difficulty: int) -> float:
	var mult = difficulty_multipliers[clamp(difficulty, 0, 3)]
	return base_damage * mult * (1.0 + damage_per_wave * wave)

func get_scaled_speed(wave: int, difficulty: int) -> float:
	var mult = difficulty_multipliers[clamp(difficulty, 0, 3)]
	return base_speed * mult * (1.0 + min(speed_per_wave * wave, 0.5))

func get_shield_hp() -> float:
	return shield_hp

func get_core_hp() -> float:
	return core_hp

func has_modular_damage() -> bool:
	return shield_hp > 0.0 or core_hp > 0.0