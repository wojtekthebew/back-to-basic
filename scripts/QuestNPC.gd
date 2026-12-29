# res://scripts/QuestNPC.gd
extends StaticBody2D

@export var quest_id: String = "quest_bitcoin"
@export var speaker_name: String = "Crypto Coworker"
@export var npc_texture: Texture2D

@export_group("Prerequisite (Optional)")
@export var required_defeated_enemy: String = "" # Set "boss_financier" for the Manager quest!
@export_multiline var locked_dialogue: Array[String] = ["Talk to me after someone puts the F.U.N.D. in their place."]

@export_group("Quest & Reward")
@export var gives_reward_directly: bool = true
@export var start_notification: String = ""
@export_multiline var quest_dialogue: Array[String] = ["Here, take this BitCoin - go crash the F.U.N.D."]
@export_multiline var in_progress_dialogue: Array[String] = ["Check the Lobby downstairs - that display case won't crack itself!"]
@export var reward_unique_id: String = "physical_bitcoin"
@export_enum("physical_bitcoin", "keycard", "tape_gun", "baton") var reward_type: String = "physical_bitcoin"
@export_multiline var completed_dialogue: Array[String] = ["Good luck up there!"]

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	if npc_texture:
		sprite.texture = npc_texture

func interact(player: CharacterBody2D) -> void:
	# 1. Already has the quest item
	var has_reward: bool = (reward_unique_id in GameState.collected_items) or (reward_type == "physical_bitcoin" and GameState.has_physical_bitcoin)
	if has_reward:
		await DialogueBox.start_dialogue(_format(completed_dialogue), player)
		return

	# 2. Check prerequisite (e.g., Manager quest unlocks after F.U.N.D. boss)
	if required_defeated_enemy != "" and not (required_defeated_enemy in GameState.defeated_enemies):
		await DialogueBox.start_dialogue(_format(locked_dialogue), player)
		return

	# 3. Already started quest, waiting for completion
	if quest_id != "" and quest_id in GameState.started_quests and not has_reward:
		if quest_id == "quest_bitcoin" and ("lobby_bitcoin_rock" in GameState.collected_items):
			await DialogueBox.start_dialogue([{"speaker": speaker_name, "text": "You already cracked the case? Pick up that BitCoin on the Lobby floor!"}], player)
			return
		await DialogueBox.start_dialogue(_format(in_progress_dialogue), player)
		return

	# 4. Play quest dialogue and optionally grant reward directly
	await DialogueBox.start_dialogue(_format(quest_dialogue), player)
	if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
		return
	var newly_started: bool = false
	if quest_id != "" and not (quest_id in GameState.started_quests):
		GameState.started_quests.append(quest_id)
		GameState.play_sfx(GameState.pickup_sfx)
		newly_started = true
	if gives_reward_directly:
		var item_msg := GameState.collect_item(reward_unique_id, reward_type)
		if item_msg != "":
			await DialogueBox.start_dialogue([{"speaker": "", "text": item_msg}], player)
			if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
				return
	elif newly_started:
		var note: String = start_notification if start_notification != "" else ("Obtained Spare Pickaxe!" if quest_id == "quest_bitcoin" else "")
		if note != "":
			await DialogueBox.start_dialogue([{"speaker": "", "text": note}], player)
			if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
				return

func _format(raw: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in raw:
		out.append({"speaker": speaker_name, "text": line})
	return out
