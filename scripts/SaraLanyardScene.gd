# res://scripts/SaraLanyardScene.gd
# Floor 15 hallway beat: right after you beat the Manager and walk out of her office,
# Intern Sara is waiting outside the door. She thanks you, vents about management,
# and hands over her lanyard, which has a piece of the CEO keycard tucked inside.
extends Node2D

@export var arrive_spawn_id: String = "marker_manager" # Only plays when you come out of the Manager's office
@export var sara_texture: Texture2D
@export var sara_offset: Vector2 = Vector2(44, 6) # Where Sara stands, relative to the player
const DONE_FLAG := "sara_lanyard_done"
var _owns_cutscene: bool = false

func _exit_tree() -> void:
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _ready() -> void:
	if GameState.has_flag(DONE_FLAG) or not ("manager" in GameState.defeated_enemies):
		queue_free()
		return
	if GameState.next_spawn_id != arrive_spawn_id:
		return
	_play.call_deferred()

func _play() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		return
	player.can_move = false
	GameState.in_cutscene = true
	_owns_cutscene = true
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# Wait for the room fade-in to finish so the scene isn't hidden behind black
	while GameState.is_transitioning:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return

	# Sara pops in next to the door
	var sara := Sprite2D.new()
	sara.texture = sara_texture
	sara.z_index = 5
	add_child(sara)
	var stand: Vector2 = player.global_position + sara_offset
	sara.global_position = stand + Vector2(0, -30)
	sara.modulate.a = 0.0
	var tw := sara.create_tween()
	tw.tween_property(sara, "global_position", stand, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sara, "modulate:a", 1.0, 0.25)
	await tw.finished
	if not is_inside_tree() or not is_instance_valid(player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		return

	await DialogueBox.start_dialogue([
		{"speaker": "Intern Sara", "text": "Psst! Over here! I heard EVERYTHING through the door."},
		{"speaker": "Intern Sara", "text": "You actually beat her?! Nobody has ever survived a one-on-one with her calendar!"},
		{"speaker": "You", "text": "She'll be fine. Probably rescheduling the fight as we speak."},
		{"speaker": "Intern Sara", "text": "Honestly? This place went downhill the second you left. Now it's all-hands about all-hands."},
		{"speaker": "Intern Sara", "text": "Our 'wellness program' is a stress ball with the company logo on it. It's already cracked."},
		{"speaker": "Intern Sara", "text": "Anyway... thank you. Really. Here, take my lanyard. I'm clocking out FOREVER."},
	])
	if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
			player.can_move = true
		return
	await DialogueBox.start_dialogue([
		{"speaker": "", "text": "You inspect Intern Sara's lanyard..."},
		{"speaker": "", "text": "There's a snapped piece of keycard tucked behind the ID sleeve!"},
	])
	if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
			player.can_move = true
		return
	GameState.set_flag(DONE_FLAG)
	var piece_msg := GameState.collect_item("keycard_2", "keycard")
	if piece_msg != "":
		await DialogueBox.start_dialogue([{"speaker": "", "text": piece_msg}])
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
			return
	await DialogueBox.start_dialogue([
		{"speaker": "Intern Sara", "text": "Thanks again, founder. Go get 'em. Slap one for me!"},
	])
	if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
			player.can_move = true
		return

	if is_instance_valid(sara):
		var out := sara.create_tween()
		out.tween_property(sara, "global_position:y", sara.global_position.y + 40.0, 0.4)
		out.parallel().tween_property(sara, "modulate:a", 0.0, 0.4)
		await out.finished
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return
		if is_instance_valid(sara):
			sara.queue_free()
	_owns_cutscene = false
	GameState.in_cutscene = false
	if is_instance_valid(player):
		player.can_move = true
