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

	if enemy_id == "intern":
		title_label.text = "DOWN ON THE CARPET"
		tip_label.text = "Intern Sara panicked and stepped back. Take a breather and try again."
	else:
		title_label.text = "TERMINATED"
		tip_label.text = "Your HP hit 0. Retry immediately or regroup on the floor."

	boss_label.text = "Reviewed by: %s" % boss_name
	taunt_label.text = "\"%s\"" % taunt

	retry_button.disabled = data.is_empty()
	retry_button.pressed.connect(_on_retry_pressed)
	return_button.pressed.connect(_on_return_pressed)

	if not retry_button.disabled:
		retry_button.grab_focus()
	else:
		return_button.grab_focus()

	if card:
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(card, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_retry_pressed() -> void:
	if returning:
		return
	if GameState.active_enemy.is_empty():
		_on_return_pressed()
		return
	returning = true
	GameState.player_hp = GameState.player_max_hp
	get_tree().change_scene_to_file("res://scenes/BossBattle.tscn")

func _on_return_pressed() -> void:
	if returning:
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
		return
	if GameState.return_scene_path != "":
		get_tree().change_scene_to_file(GameState.return_scene_path)
		return
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
