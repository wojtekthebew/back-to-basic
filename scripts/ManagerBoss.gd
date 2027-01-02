# res://scripts/ManagerBoss.gd
# The Manager in her office. Same as any EnemyNPC (fight, drops, loss options), plus the coffee cutscene:
#   1. Without the coffee: she's busy yelling at Intern Sara and won't talk to you.
#   2. With the coffee: Intern Sara thanks you and escapes, then the Manager turns on you.
#   3. Then the normal boss fight starts. Sara gives you her lanyard in the hallway afterwards.
extends "res://scripts/EnemyNPC.gd"

@export var intern_prop: Node2D # Drag the Intern Sara sprite/node inside Manager's Office here
var _delivering_coffee: bool = false
var _owns_cutscene: bool = false

func _exit_tree() -> void:
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _ready() -> void:
	super._ready()
	if GameState.has_flag("manager_coffee_delivered") and is_instance_valid(intern_prop):
		intern_prop.queue_free()

func interact(player: CharacterBody2D) -> void:
	if triggered or _delivering_coffee or GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return

	# Phase 1: Still yelling at Intern Sara until MC picks up and brings the coffee
	if not GameState.has_manager_coffee and not GameState.has_flag("manager_coffee_delivered"):
		GameState.set_flag("manager_yelled")
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "HOW hard is it to remember oat milk?! No, I'm not talking to you yet!"},
			{"speaker": "Intern Sara", "text": "I'm sorry! The breakroom machine was jammed!"}
		], player)
		return

	# Phase 2: Deliver coffee -> Intern Sara thanks you and escapes -> the Manager turns on YOU -> Boss Fight
	# (Sara hands over her lanyard later, in the hallway, once the Manager is beaten: see SaraLanyardScene.gd)
	if not GameState.has_flag("manager_coffee_delivered"):
		_delivering_coffee = true
		GameState.in_cutscene = true
		_owns_cutscene = true
		player.can_move = false
		if player.has_method("update_movement_visuals"):
			player.update_movement_visuals(Vector2.ZERO)
		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "Oat milk. Extra hot. FINALLY, someone competent. Intern, get out of my sight."},
			{"speaker": "Intern Sara", "text": "Thank you, thank you, THANK YOU! I owe you my whole unpaid life!"}
		], null)
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_delivering_coffee = false
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
			return

		if is_instance_valid(intern_prop):
			var sara_col := intern_prop.get_node_or_null("SaraTalk/CollisionShape2D") as CollisionShape2D
			if sara_col:
				sara_col.set_deferred("disabled", true)
			var leave := intern_prop.create_tween()
			leave.tween_property(intern_prop, "position:y", intern_prop.position.y + 40.0, 0.35)
			leave.parallel().tween_property(intern_prop, "modulate:a", 0.0, 0.35)
			await leave.finished
			if not is_inside_tree() or not is_instance_valid(player):
				_delivering_coffee = false
				_owns_cutscene = false
				GameState.in_cutscene = false
				return
			if is_instance_valid(intern_prop):
				intern_prop.queue_free()

		await DialogueBox.start_dialogue([
			{"speaker": display_name, "text": "*sip* ...Mmm. Perfect temperature."},
			{"speaker": display_name, "text": "...Wait. YOU. YOU OVER THERE!"},
			{"speaker": display_name, "text": "You're the founder HR deactivated! And you are NOT on my calendar!"}
		], null)
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_delivering_coffee = false
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
			return

		GameState.has_manager_coffee = false
		GameState.set_flag("manager_coffee_delivered")
		_delivering_coffee = false
		_owns_cutscene = false
		GameState.in_cutscene = false

	# Phase 3: Launch standard EnemyNPC BossBattle
	super.interact(player)
