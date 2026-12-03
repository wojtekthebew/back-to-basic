# res://scripts/ManagerBoss.gd
# The Manager in her office. Same as any EnemyNPC (fight, drops, loss options), plus the coffee cutscene:
#   1. Without the coffee: she's busy yelling at Intern 1 and won't talk to you.
#   2. With the coffee: Intern 1 is released, gives you her lanyard (keycard piece hidden inside).
#   3. Then the normal boss fight starts.
extends "res://scripts/EnemyNPC.gd"

@export var intern_prop: Node2D # Drag the Intern 1 sprite/node inside the Manager's office here

const COFFEE_ID: String = "managers_coffee"           # Given by CoffeeStation.gd
const DELIVERED_ID: String = "manager_coffee_delivered" # Saved once the coffee is handed over
const LANYARD_PIECE_ID: String = "lanyard_keycard"      # Unique id of the keycard piece in the lanyard

func _ready() -> void:
	super._ready()
	if DELIVERED_ID in GameState.collected_items and is_instance_valid(intern_prop):
		intern_prop.queue_free()

func interact(player: CharacterBody2D) -> void:
	if triggered:
		return

	# Phase 1: Still yelling at Intern 1 until MC brings coffee
	if not (COFFEE_ID in GameState.collected_items):
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "HOW hard is it to remember oat milk?! No, I'm not talking to you yet!"},
			{"speaker": "Intern 1", "text": "I'm sorry! The breakroom machine was jammed!"}
		], player)
		return

	# Phase 2: Deliver coffee -> Intern 1 leaves & gives Lanyard -> Keycard Piece -> Boss Fight
	if not (DELIVERED_ID in GameState.collected_items):
		GameState.collected_items.append(DELIVERED_ID)
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "Finally! Someone competent. Get out of my sight, Intern!"},
			{"speaker": "Intern 1", "text": "You saved my life! Here, take my Lanyard—I don't even want to work here anymore."}
		], player)

		if is_instance_valid(intern_prop):
			intern_prop.queue_free()

		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "You inspect Intern 1's Lanyard..."},
			{"speaker": "", "text": "There's a snapped plastic card tucked behind the ID sleeve!"}
		], player)

		var piece_msg: String = GameState.collect_item(LANYARD_PIECE_ID, "keycard")
		if piece_msg != "":
			await DialogueBox.start_dialogue([{"speaker": "", "text": piece_msg}], player)

	# Phase 3: Launch standard EnemyNPC BossBattle
	super.interact(player)
