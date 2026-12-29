# res://scripts/HintNPC.gd
extends StaticBody2D

@export var npc_name: String = "Coworker"
@export_multiline var dialogue_lines: Array[String] = ["..."]
@export var sets_flag: String = ""
@export var after_flag: String = ""
@export_multiline var after_flag_lines: Array[String] = []

func interact(player: CharacterBody2D) -> void:
	var use_after: bool = after_flag != "" and not after_flag_lines.is_empty() and (after_flag in GameState.collected_items or (after_flag == "has_fixed_keycard" and GameState.has_fixed_keycard))
	var chosen: Array[String] = after_flag_lines if use_after else dialogue_lines
	var formatted: Array[Dictionary] = []
	for text in chosen:
		formatted.append({"speaker": npc_name, "text": text})
	await DialogueBox.start_dialogue(formatted, player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return
	if sets_flag != "" and not (sets_flag in GameState.collected_items):
		GameState.collected_items.append(sets_flag)
