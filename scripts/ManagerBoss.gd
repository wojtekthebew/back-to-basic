# res://scripts/ManagerBoss.gd
# The Manager in her office. Same as any EnemyNPC (fight, drops, loss options), plus the coffee cutscene:
#   1. Without the coffee: she's busy yelling at Intern Sara and won't talk to you.
#   2. With the coffee: Intern Sara is released, gives you her lanyard (keycard piece hidden inside).
#   3. Then the normal boss fight starts.
extends "res://scripts/EnemyNPC.gd"

@export var intern_prop: Node2D # Drag the Intern Sara sprite/node inside Manager's Office here

func _ready() -> void:
	super._ready()
	if "manager_coffee_delivered" in GameState.collected_items and is_instance_valid(intern_prop):
		intern_prop.queue_free()

func interact(player: CharacterBody2D) -> void:
	# Phase 1: Still yelling at Intern Sara until MC picks up and brings the coffee
	if not GameState.has_manager_coffee:
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "HOW hard is it to remember oat milk?! No, I'm not talking to you yet!"},
			{"speaker": "Intern Sara", "text": "I'm sorry! The breakroom machine was jammed!"}
		], player)
		return

	# Phase 2: Deliver coffee -> Intern Sara leaves & gives Lanyard -> Keycard Piece 2 -> Boss Fight
	if not ("manager_coffee_delivered" in GameState.collected_items):
		GameState.collected_items.append("manager_coffee_delivered")
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "Finally! Someone competent. Get out of my sight, Intern!"},
			{"speaker": "Intern Sara", "text": "You saved my life! Here, take my Lanyard—I don't even want to work here anymore."}
		], player)

		if is_instance_valid(intern_prop):
			intern_prop.queue_free()

		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "You inspect Intern Sara's Lanyard..."},
			{"speaker": "", "text": "There's a snapped plastic card tucked behind the ID sleeve!"}
		], player)

		var piece_msg := GameState.collect_item("keycard_2", "keycard")
		if piece_msg != "":
			await DialogueBox.start_dialogue([{"speaker": "", "text": piece_msg}], player)

		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "*sips latte* ...Wait a second. You're the founder HR deactivated!"},
			{"speaker": display_name, "text": "You're NOT on my calendar! Nobody leaves this office without an approved agenda!"}
		], player)

	# Phase 3: Launch standard EnemyNPC BossBattle
	super.interact(player)
