# res://scripts/Intern2.gd
# Intern 2: hidden until Intern 1 is beaten. When you come back from that fight he shows up,
# says he isn't paid enough, and walks off for good. Place him next to Intern 1 on the cubicle floor.
extends StaticBody2D

@export var display_name: String = "Intern 2"
@export var after_enemy_id: String = "intern" # enemy_id of Intern 1 (her EnemyNPC's enemy_id)
@export var done_id: String = "intern_2_done"  # Saved in GameState.defeated_enemies so this plays only once
@export_multiline var lines: Array[String] = ["I'm not paid enough for this."]
@export var reply_speaker: String = "Intern 1"
@export_multiline var reply_lines: Array[String] = ["You're getting paid??"]
@export var leave_offset: Vector2 = Vector2(0, 120) # Where he walks to before vanishing

func _ready() -> void:
	# Already happened on an earlier visit: he's gone
	if done_id in GameState.defeated_enemies:
		queue_free()
		return
	# Intern 1 not beaten yet: not here yet
	if not (after_enemy_id in GameState.defeated_enemies):
		_set_present(false)
		return
	_set_present(true)
	_play_scene.call_deferred()

func _set_present(present: bool) -> void:
	visible = present
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", not present)

func _play_scene() -> void:
	GameState.defeated_enemies.append(done_id)
	await get_tree().process_frame # Let the room and the player finish loading
	var player := get_tree().get_first_node_in_group("player")

	var dialogue: Array[Dictionary] = []
	for t in lines:
		dialogue.append({"speaker": display_name, "text": t})
	for t in reply_lines:
		dialogue.append({"speaker": reply_speaker, "text": t})
	await DialogueBox.start_dialogue(dialogue, player)

	# Walk off and fade out
	_set_present(true)
	var tween := create_tween()
	tween.tween_property(self, "global_position", global_position + leave_offset, 0.8)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.8)
	await tween.finished
	queue_free()
