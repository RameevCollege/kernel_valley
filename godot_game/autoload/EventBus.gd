extends Node

## Economy and Resources
signal resources_changed(credits: int, corn: int, patches: int, chips: int, seeds: int)
signal notification_requested(text: String, is_warning: bool)

## Player and Modular Damage
signal player_modules_changed(cpu: float, gpu: float, power: float)
signal player_hp_changed(current: float, max_hp: float)
signal house_hp_changed(current: float, max_hp: float)

## World and Waves
signal phase_changed(phase: String, day: int, wave: int)
signal wave_difficulty_modified(multiplier: float, reason: String)

## Interaction and UI
signal open_terminal_quiz(quiz_id: String)
signal open_drone_painter()
signal open_npc_dialog(npc_id: String)
signal quest_updated(quest_id: String, stage: int)
signal biome_changed(biome_index: int)
signal game_won()
signal game_over()
signal save_completed(success: bool)
signal load_completed(success: bool)

## Drone and Automation
signal drone_compiled(stats: Dictionary, texture: ImageTexture, role: int)
signal conveyor_item_moved(from_cell: Vector2i, to_cell: Vector2i, item_type: int)
signal factory_produced(output_type: int, amount: int)

## Combat
signal enemy_spawned(enemy: Node2D)
signal enemy_killed(enemy_type: String, position: Vector2)
signal player_damaged(amount: float, source: String)
signal house_damaged(amount: float)

## Quest System
signal quest_started(quest_id: String)
signal quest_stage_changed(quest_id: String, stage: int)
signal quest_completed(quest_id: String, rewards: Dictionary)

## LLM / NPC Chat
signal llm_request_sent(npc_id: String, prompt: String)
signal llm_reply_received(npc_id: String, reply: String)
signal llm_fallback_used(npc_id: String)

## Audio
signal music_changed(track_name: String)
signal volume_changed(bus: String, volume_db: float)