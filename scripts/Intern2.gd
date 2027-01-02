# res://scripts/Intern2.gd
# Intern Sam: hidden until Intern Sara is beaten. When you come back from that fight he shows up,
# boots the full battle transition, then forfeits immediately ("not paid enough").
extends StaticBody2D

@export var display_name: String = "Intern Sam"
@export var after_enemy_id: String = "intern"
@export var done_id: String = "intern_2_done"
@export var fight_texture: Texture2D
@export_multiline var lines: Array[String] = ["Wait - you beat Sara?!"]
@export_multiline var starter_lines: Array[String] = ["Hold it right there! Nobody gets past - "]
var _owns_cutscene: bool = false

func _exit_tree() -> void:
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _ready() -> void:
	if done_id in GameState.defeated_enemies:
		queue_free()
		return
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
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if not player:
		return
	player.can_move = false
	GameState.in_cutscene = true
	_owns_cutscene = true
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	while GameState.is_transitioning:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return

	var dialogue: Array[Dictionary] = []
	for t in lines:
		dialogue.append({"speaker": display_name, "text": t})
	await DialogueBox.start_dialogue(dialogue)
	if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
			player.can_move = true
		return

	var cur := get_tree().current_scene
	if cur == null:
		_owns_cutscene = false
		GameState.in_cutscene = false
		return
	GameState.return_scene_path = cur.scene_file_path
	GameState.return_position = player.global_position
	GameState.has_return_position = true
	GameState.active_enemy = {
		"id": done_id,
		"name": display_name,
		"fight_texture": fight_texture,
		"max_hp": 60,
		"damage": 10,
		"forfeit_immediately": true,
		"personality_style": "intern",
		"starter_dialogue": starter_lines,
		"attacks": ["paper_pile"],
	}
	_owns_cutscene = false
	GameState.in_cutscene = false
	GameState.start_battle_transition("res://scenes/BossBattle.tscn")
