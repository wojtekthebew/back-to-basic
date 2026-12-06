# res://scripts/ManagerBoss.gd
# The Manager in her office. Same as any EnemyNPC (fight, drops, loss options), plus the coffee cutscene:
#   1. Without the coffee: she's busy yelling at Intern Sara and won't talk to you.
#   2. With the coffee: Intern Sara thanks you and escapes, then the Manager turns on you.
#   3. Then the normal boss fight starts. Sara gives you her lanyard in the hallway afterwards.
extends "res://scripts/EnemyNPC.gd"

@export var intern_prop: Node2D # Drag the Intern Sara sprite/node inside Manager's Office here

func _ready() -> void:
	super._ready()
	if "manager_coffee_delivered" in GameState.collected_items and is_instance_valid(intern_prop):
		intern_prop.queue_free()

func interact(player: CharacterBody2D) -> void:
	# Phase 1: Still yelling at Intern Sara until MC picks up and brings the coffee
	if not GameState.has_manager_coffee:
		if not ("manager_yelled" in GameState.collected_items):
			GameState.collected_items.append("manager_yelled")
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "HOW hard is it to remember oat milk?! No, I'm not talking to you yet!"},
			{"speaker": "Intern Sara", "text": "I'm sorry! The breakroom machine was jammed!"}
		], player)
		return

	# Phase 2: Deliver coffee -> Intern Sara thanks you and escapes -> the Manager turns on YOU -> Boss Fight
	# (Sara hands over her lanyard later, in the hallway, once the Manager is beaten: see SaraLanyardScene.gd)
	if not ("manager_coffee_delivered" in GameState.collected_items):
		GameState.collected_items.append("manager_coffee_delivered")
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "Oat milk. Extra hot. FINALLY, someone competent. Intern, get out of my sight."},
			{"speaker": "Intern Sara", "text": "Thank you, thank you, THANK YOU! I owe you my whole unpaid life!"}
		], player)

		if is_instance_valid(intern_prop):
			var leave := intern_prop.create_tween()
			leave.tween_property(intern_prop, "position:y", intern_prop.position.y + 40.0, 0.35)
			leave.parallel().tween_property(intern_prop, "modulate:a", 0.0, 0.35)
			await leave.finished
			if is_instance_valid(intern_prop):
				intern_prop.queue_free()

		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "*sip* ...Mmm. Perfect temperature."},
			{"speaker": display_name, "text": "...Wait. YOU. YOU OVER THERE!"},
			{"speaker": display_name, "text": "You're the founder HR deactivated! And you are NOT on my calendar!"}
		], player)

	# Phase 3: Launch standard EnemyNPC BossBattle
	super.interact(player)
