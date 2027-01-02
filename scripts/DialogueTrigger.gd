# res://scripts/DialogueTrigger.gd
# An invisible tripwire: walk into it and a short cutscene plays ONCE (camera pans to `focus_target`,
# lines play, camera comes back). Used for the cardboard CEO reveal, reusable for any "walk in, someone talks" beat.
# Give it a CollisionShape2D child to set the area.
extends Area2D

@export var trigger_id: String = "ceo_cardboard_reveal" # Saved in GameState so it never plays twice
@export var focus_target: Node2D # Optional: the camera pans here while the lines play
@export var cardboard_drop_reveal: bool = false
@export var reveal_target: Node2D

@export_group("Dialogue")
# One speaker per line, matched by position. Leave a speaker blank for narration.
@export var speakers: Array[String] = ["", "You", "You"]
@export_multiline var lines: Array[String] = [
	"There he is... the C.E.O.",
	"...wait. It's a cardboard stand.",
	"C.E.O.... Cardboard Executive Officer. Figures.",
]

var triggered: bool = false
var _owns_cutscene: bool = false
var _owns_blackout: bool = false
var _fade_tw: Tween = null

func _exit_tree() -> void:
	if is_instance_valid(_fade_tw):
		_fade_tw.kill()
		_fade_tw = null
	if _owns_blackout and GameState.fade_rect:
		_owns_blackout = false
		GameState.fade_rect.color = Color(0, 0, 0, 0)
		GameState.fade_rect.visible = false
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _clear_blackout() -> void:
	if is_instance_valid(_fade_tw):
		_fade_tw.kill()
		_fade_tw = null
	if _owns_blackout and GameState.fade_rect:
		_owns_blackout = false
		GameState.fade_rect.color.a = 0.0
		GameState.fade_rect.visible = false

func _set_reveal_target_active(active: bool) -> void:
	if not is_instance_valid(reveal_target):
		return
	reveal_target.visible = active
	for child in reveal_target.get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not active)

func _apply_fallen_cardboard() -> void:
	if is_instance_valid(focus_target):
		focus_target.position += Vector2(64.0, 18.0)
		focus_target.rotation_degrees = 90.0
		focus_target.z_index = 0
	_set_reveal_target_active(true)

func _ready() -> void:
	if GameState.has_event(trigger_id):
		if cardboard_drop_reveal:
			_apply_fallen_cardboard()
		queue_free()
		return
	if cardboard_drop_reveal:
		_set_reveal_target_active(false)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if triggered or not body.is_in_group("player"):
		return
	if GameState.in_cutscene or GameState.is_transitioning or DialogueBox.is_active:
		return
	var player := body as CharacterBody2D
	if player == null:
		return
	triggered = true

	player.can_move = false
	GameState.in_cutscene = true
	_owns_cutscene = true
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	var cam_home: Vector2 = cam.position if cam else Vector2.ZERO
	if is_instance_valid(cam) and is_instance_valid(focus_target):
		var pan_in := cam.create_tween()
		pan_in.tween_property(cam, "global_position", focus_target.global_position, 0.6).set_trans(Tween.TRANS_SINE)
		await pan_in.finished
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return

	var formatted: Array[Dictionary] = []
	for i in lines.size():
		formatted.append({"speaker": speakers[i] if i < speakers.size() else "", "text": lines[i]})

	if cardboard_drop_reveal and not formatted.is_empty():
		var first_lines: Array[Dictionary] = [formatted[0]]
		await DialogueBox.start_dialogue(first_lines)
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
				if is_instance_valid(cam):
					cam.position = cam_home
			return
		if GameState.fade_rect:
			_owns_blackout = true
			GameState.fade_rect.visible = true
			GameState.fade_rect.color = Color(0, 0, 0, 1)
		GameState.play_sfx_path("res://assets/audio/sfx/Finance_Shelfdrop-attack.wav", -5.0)
		await get_tree().create_timer(0.45, false).timeout
		if not is_inside_tree() or not is_instance_valid(player):
			_clear_blackout()
			_owns_cutscene = false
			GameState.in_cutscene = false
			return
		_apply_fallen_cardboard()
		GameState.mark_event(trigger_id)
		if GameState.fade_rect:
			_fade_tw = GameState.fade_rect.create_tween()
			_fade_tw.tween_property(GameState.fade_rect, "color:a", 0.0, 0.25)
			await _fade_tw.finished
			_fade_tw = null
			_clear_blackout()
			if not is_inside_tree() or not is_instance_valid(player):
				_owns_cutscene = false
				GameState.in_cutscene = false
				return
		var rest_lines: Array[Dictionary] = []
		for i in range(1, formatted.size()):
			rest_lines.append(formatted[i])
		if not rest_lines.is_empty():
			await DialogueBox.start_dialogue(rest_lines)
			if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
				_owns_cutscene = false
				GameState.in_cutscene = false
				if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
					player.can_move = true
					if is_instance_valid(cam):
						cam.position = cam_home
				return
	else:
		await DialogueBox.start_dialogue(formatted)
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
				if is_instance_valid(cam):
					cam.position = cam_home
			return

	if is_instance_valid(cam):
		var pan_back := cam.create_tween()
		pan_back.tween_property(cam, "position", cam_home, 0.4)
		await pan_back.finished
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return

	if not GameState.has_event(trigger_id):
		GameState.mark_event(trigger_id)
	_owns_cutscene = false
	GameState.in_cutscene = false
	player.can_move = true
	queue_free()
