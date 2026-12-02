extends Node
class_name QuestManager

var active_quests: Dictionary = {}

func _ready() -> void:
	EventBus.quest_started.connect(_on_quest_started)
	EventBus.quest_stage_changed.connect(_on_quest_stage_changed)
	EventBus.quest_completed.connect(_on_quest_completed)

func _on_quest_started(quest_id: String) -> void:
	active_quests[quest_id] = {
		"stage": 0,
		"started": true,
		"completed": false,
	}
	EventBus.notification_requested.emit("Квест начат: %s" % quest_id, false)

func _on_quest_stage_changed(quest_id: String, stage: int) -> void:
	if active_quests.has(quest_id):
		active_quests[quest_id]["stage"] = stage
		EventBus.notification_requested.emit("Квест '%s': этап %d" % [quest_id, stage], false)

func _on_quest_completed(quest_id: String, _rewards: Dictionary) -> void:
	if active_quests.has(quest_id):
		active_quests[quest_id]["completed"] = true
		EventBus.notification_requested.emit("Квест '%s' завершён!" % quest_id, false)

func start_quest(quest_id: String) -> bool:
	if active_quests.has(quest_id):
		return false
	
	active_quests[quest_id] = {
		"stage": 0,
		"started": true,
		"completed": false,
	}
	
	EventBus.quest_started.emit(quest_id)
	
	# Handle specific quests
	match quest_id:
		"generator":
			GameState.quest_generator_started = true
	
	return true

func advance_quest(quest_id: String, game_state: GameState) -> bool:
	if game_state == null:
		return false
	if not active_quests.has(quest_id) or active_quests[quest_id]["completed"]:
		return false
	
	var current_stage = active_quests[quest_id]["stage"]
	var next_stage = current_stage + 1
	
	# Check requirements for next stage
	if _check_stage_requirements(quest_id, next_stage, game_state):
		active_quests[quest_id]["stage"] = next_stage
		EventBus.quest_stage_changed.emit(quest_id, next_stage)
		
		if _is_quest_complete(quest_id, next_stage):
			_complete_quest(quest_id, game_state)
		
		return true
	
	return false

func _check_stage_requirements(quest_id: String, stage: int, game_state: GameState) -> bool:
	match quest_id:
		"generator":
			match stage:
				1:  # Bring 2 patches + 5 credits
					if game_state.patches >= 2 and game_state.credits >= 5:
						game_state.patches -= 2
						game_state.credits -= 5
						return true
					return false
		"main":
			# Main quest: 3 terminals, 3 bugs, helper, home upgrade, 3 patches
			return false  # Checked separately
	
	return false

func _is_quest_complete(quest_id: String, stage: int) -> bool:
	match quest_id:
		"generator":
			return stage >= 1
		"main":
			return stage >= 5
	return false

func _complete_quest(quest_id: String, game_state: GameState) -> void:
	active_quests[quest_id]["completed"] = true
	
	var rewards = {}
	match quest_id:
		"generator":
			rewards = {"credits": 10, "house_upgrade": true, "factory_speed_multiplier": 2.0}
			game_state.add_credits(10)
			game_state.house_max_hp = 150.0
			game_state.house_hp = game_state.house_max_hp
			EventBus.house_hp_changed.emit(game_state.house_hp, game_state.house_max_hp)
			game_state.quest_generator_done = true
		"main":
			rewards = {"win": true}
			EventBus.game_won.emit()
	
	EventBus.quest_completed.emit(quest_id, rewards)

func try_complete_main_quest(game_state: GameState) -> bool:
	if game_state == null:
		return false
	var conditions = [
		game_state.solved_terminals.size() >= 3,
		game_state.killed >= 3,
		game_state.drones_owned > 0,
		game_state.house_max_hp > 100.0,
		game_state.patches >= 3,
	]
	
	var all_met = true
	for condition in conditions:
		if not condition:
			all_met = false
			break
	
	if all_met:
		EventBus.game_won.emit()
		return true
	
	return false

func get_quest_progress(quest_id: String) -> Dictionary:
	if not active_quests.has(quest_id):
		return {"started": false}
	
	return active_quests[quest_id].duplicate()

func can_interact_with_npc(npc_id: String, game_state: GameState) -> Dictionary:
	if game_state == null:
		return {"can_talk": false, "quests": []}
	# Returns available quest interactions for NPC
	var result = {"can_talk": true, "quests": []}
	
	match npc_id:
		"mechanic":
			if not game_state.quest_generator_started:
				result["quests"].append({"id": "generator", "stage": 0, "action": "start"})
			elif game_state.quest_generator_started and not game_state.quest_generator_done:
				if game_state.patches >= 2 and game_state.credits >= 5:
					result["quests"].append({"id": "generator", "stage": 2, "action": "complete"})
				else:
					result["quests"].append({"id": "generator", "stage": 1, "action": "progress"})
		
		"junior", "secops", "sysadmin":
			# HR terminal NPCs
			result["quests"].append({"id": "chat", "action": "chat"})
	
	return result