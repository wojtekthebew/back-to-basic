# res://scripts/DialogueTrigger.gd
# An invisible tripwire: walk into it and a short cutscene plays ONCE (camera pans to `focus_target`,
# lines play, camera comes back). Used for the cardboard CEO reveal, reusable for any "walk in, someone talks" beat.
# Give it a CollisionShape2D child to set the area.
extends Area2D

@export var trigger_id: String = "ceo_cardboard_reveal" # Saved in GameState so it never plays twice
@export var focus_target: Node2D # Optional: the camera pans here while the lines play

@export_group("Dialogue")
# One speaker per line, matched by position. Leave a speaker blank for narration.
@export var speakers: Array[String] = ["", "You", "You"]
@export_multiline var lines: Array[String] = [
	"There he is... the C.E.O.",
	"...wait. It's a cardboard stand.",
	"C.E.O.... Cardboard Executive Officer. Figures.",
]

var triggered: bool = false

func _ready() -> void:
	if trigger_id in GameState.defeated_enemies:
		queue_free()
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if triggered or not (body is CharacterBody2D):
		return
	triggered = true
	GameState.defeated_enemies.append(trigger_id)

	var player := body as CharacterBody2D
	player.can_move = false
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam and is_instance_valid(focus_target):
		var pan_in := create_tween()
		pan_in.tween_property(cam, "global_position", focus_target.global_position, 0.6).set_trans(Tween.TRANS_SINE)
		await pan_in.finished

	var formatted: Array[Dictionary] = []
	for i in lines.size():
		formatted.append({"speaker": speakers[i] if i < speakers.size() else "", "text": lines[i]})
	await DialogueBox.start_dialogue(formatted, player)

	if cam:
		var pan_back := create_tween()
		pan_back.tween_property(cam, "position", Vector2.ZERO, 0.4)
		await pan_back.finished

	player.can_move = true
	queue_free()
