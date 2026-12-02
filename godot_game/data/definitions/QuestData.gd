extends Resource
class_name QuestData

@export var quest_id: String = ""
@export var display_name: String = ""
@export var description: String = ""

@export var npc_id: String = ""
@export var npc_name: String = ""

@export var stages: Array[Dictionary] = []
# Each stage: {
#   "description": "Текст этапа",
#   "requirements": {
#     "items": {"patches": 2, "credits": 5},
#     "flags": {"questGeneratorStarted": true},
#     "location": "workshop"
#   },
#   "rewards": {"credits": 10, "house_upgrade": true, "factory_speed_multiplier": 2.0},
#   "next_stage": 1,
#   "dialogue_on_complete": "Старик вздыхает с облегчением..."
# }

@export var is_main_quest: bool = false
@export var is_repeatable: bool = false
@export var required_level: int = 0
@export var required_quests: Array[String] = []

func get_stage(stage_index: int) -> Dictionary:
	if stage_index >= 0 and stage_index < stages.size():
		return stages[stage_index]
	return {}

func check_requirements(stage_index: int, game_state: GameState) -> bool:
	var stage = get_stage(stage_index)
	if stage.is_empty() or not stage.has("requirements"):
		return true
	
	var req = stage["requirements"]
	
	# Check items
	if req.has("items"):
		var items = req["items"]
		if items.has("patches") and game_state.patches < items["patches"]:
			return false
		if items.has("credits") and game_state.credits < items["credits"]:
			return false
		if items.has("corn") and game_state.corn < items["corn"]:
			return false
		if items.has("chips") and game_state.chips < items["chips"]:
			return false
	
	# Check flags
	if req.has("flags"):
		var flags = req["flags"]
		for flag_name in flags:
			var flag_value = flags[flag_name]
			if not _check_flag(game_state, flag_name, flag_value):
				return false
	
	# Check location
	if req.has("location"):
		# This would be checked by the quest system when player interacts
		pass
	
	return true

func _check_flag(game_state: GameState, flag_name: String, expected_value) -> bool:
	match flag_name:
		"questGeneratorStarted": return game_state.quest_generator_started == expected_value
		"questGeneratorDone": return game_state.quest_generator_done == expected_value
		_: return false

func apply_rewards(stage_index: int, game_state: GameState) -> void:
	var stage = get_stage(stage_index)
	if stage.is_empty() or not stage.has("rewards"):
		return
	
	var rewards = stage["rewards"]
	
	if rewards.has("credits"):
		game_state.add_credits(rewards["credits"])
	if rewards.has("patches"):
		game_state.add_patches(rewards["patches"])
	if rewards.has("corn"):
		game_state.add_corn(rewards["corn"])
	if rewards.has("chips"):
		game_state.add_chips(rewards["chips"])
	if rewards.has("house_upgrade") and rewards["house_upgrade"]:
		game_state.house_max_hp = 150.0
		game_state.house_hp = game_state.house_max_hp
		EventBus.house_hp_changed.emit(game_state.house_hp, game_state.house_max_hp)
	if rewards.has("factory_speed_multiplier"):
		# Store multiplier for automation system
		pass
	if rewards.has("free_building"):
		# Grant free building
		pass

func consume_requirements(stage_index: int, game_state: GameState) -> void:
	var stage = get_stage(stage_index)
	if stage.is_empty() or not stage.has("requirements"):
		return
	
	var req = stage["requirements"]
	if req.has("items"):
		var items = req["items"]
		if items.has("patches"):
			game_state.spend_patches(items["patches"])
		if items.has("credits"):
			game_state.spend_credits(items["credits"])
		if items.has("corn"):
			game_state.spend_corn(items["corn"])
		if items.has("chips"):
			game_state.spend_chips(items["chips"])
	
	if req.has("flags"):
		var flags = req["flags"]
		for flag_name in flags:
			var flag_value = flags[flag_name]
			match flag_name:
				"questGeneratorStarted":
					game_state.quest_generator_started = flag_value
				"questGeneratorDone":
					game_state.quest_generator_done = flag_value