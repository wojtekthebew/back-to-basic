# res://scripts/HintNPC.gd
extends StaticBody2D

@export var npc_name: String = "Coworker"
@export_multiline var dialogue_lines: Array[String] = ["..."]

func interact(player: CharacterBody2D) -> void:
	var formatted: Array[Dictionary] = []
	for text in dialogue_lines:
		formatted.append({"speaker": npc_name, "text": text})
	await DialogueBox.start_dialogue(formatted, player)
