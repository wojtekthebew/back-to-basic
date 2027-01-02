# res://scripts/game_over.gd
# Corporate Game Over screen with Retry Fight & Back to Floor options.
extends Control

@onready var title_label: Label = $Card/VBox/TitleLabel
@onready var boss_label: Label = $Card/VBox/BossLabel
@onready var taunt_label: Label = $Card/VBox/TauntLabel
@onready var tip_label: Label = $Card/VBox/TipLabel
@onready var retry_button: Button = $Card/VBox/Buttons/RetryButton
@onready var return_button: Button = $Card/VBox/Buttons/ReturnButton
@onready var card: PanelContainer = $Card

var returning: bool = false

func _ready() -> void:
	var data: Dictionary = GameState.active_enemy if GameState.active_enemy is Dictionary else {}
	var boss_name: String = str(data.get("name", "Corporate HR"))
	var enemy_id: String = str(data.get("id", ""))
	var loss_lines: Array = data.get("loss_dialogue", [])
	var taunt: String = str(loss_lines[loss_lines.size() - 1]) if not loss_lines.is_empty() else "Your badge has been deactivated."

	var loss_scene: String = str(data.get("loss_scene", ""))
	if enemy_id == "intern":
		title_label.text = "DOWN ON THE CARPET"
		tip_label.text = "Intern Sara panicked and stepped back. Take a breather and try again."
	elif "Outside.tscn" in loss_scene:
		title_label.text = "TERMINATED"
		tip_label.text = "Your HP hit 0. Retry immediately or step back to the sidewalk."
		return_button.text = "BACK TO STREET"
	else:
		title_label.text = "TERMINATED"
		tip_label.text = "Your HP hit 0. Retry immediately or regroup on the floor."

	boss_label.text = "Reviewed by: %s" % boss_name
	taunt_label.text = "\"%s\"" % taunt

	var can_retry := not data.is_empty()
	retry_button.disabled = true
	return_button.disabled = true
	retry_button.pressed.connect(_on_retry_pressed)
	return_button.pressed.connect(_on_return_pressed)
	GameState.wire_ui_sfx(retry_button)
	GameState.wire_ui_sfx(return_button)

	if card:
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(card, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	await get_tree().create_timer(0.35, false).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	retry_button.disabled = not can_retry
	return_button.disabled = false
	GameState.suppress_ui_sfx_for(90)
	if not retry_button.disabled:
		retry_button.grab_focus()
	else:
		return_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if return_button.disabled or returning or GameState.is_transitioning:
			return
		get_viewport().set_input_as_handled()
		_on_return_pressed()

func _on_retry_pressed() -> void:
	if returning or GameState.is_transitioning:
		return
	if GameState.active_enemy.is_empty():
		_on_return_pressed()
		return
	returning = true
	GameState.player_hp = GameState.player_max_hp
	var err := get_tree().change_scene_to_file("res://scenes/BossBattle.tscn")
	if err != OK:
		push_error("GameOver: failed to load BossBattle.tscn (%d)" % err)
		returning = false

func _on_return_pressed() -> void:
	if returning or GameState.is_transitioning:
		return
	returning = true
	GameState.player_hp = GameState.player_max_hp
	var data: Dictionary = GameState.active_enemy if GameState.active_enemy is Dictionary else {}
	var loss_scene: String = str(data.get("loss_scene", ""))
	if loss_scene != "":
		GameState.has_return_position = false
		GameState.change_room(
			loss_scene,
			str(data.get("loss_spawn_id", "default")),
			str(data.get("loss_stair_text", "")),
			int(data.get("loss_start_floor", 0)),
			int(data.get("loss_end_floor", 0))
		)
		if not GameState.is_transitioning:
			returning = false
		return
	var enemy_id: String = str(data.get("id", ""))
	if enemy_id != "" and not (enemy_id in GameState.bypassed_ambushes):
		GameState.bypassed_ambushes.append(enemy_id)
	if GameState.return_scene_path != "":
		var err := get_tree().change_scene_to_file(GameState.return_scene_path)
		if err != OK:
			push_error("GameOver: failed to load %s (%d)" % [GameState.return_scene_path, err])
			returning = false
		return
	var menu_err := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if menu_err != OK:
		push_error("GameOver: failed to load MainMenu.tscn (%d)" % menu_err)
		returning = false
