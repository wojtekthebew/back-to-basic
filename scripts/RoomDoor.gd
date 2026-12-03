# res://scripts/RoomDoor.gd
extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id: String = "default"
@export var require_fixed_keycard: bool = false
@export var walk_in_trigger: bool = true # True = walk into doorway, False = press Interact
@export var stair_text: String = "" # Leave empty for instant fade; fill in for Stairs text

var transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	print("Door touched by: ", body.name)
	if walk_in_trigger and body is CharacterBody2D:
		_attempt_transition()

func interact(_player: CharacterBody2D) -> void:
	if not walk_in_trigger:
		_attempt_transition()

func _attempt_transition() -> void:
	if transitioning or target_scene == "":
		return

	if require_fixed_keycard and not GameState.has_fixed_keycard:
		print("Locked! Need 3 Cracked Keycards taped together (%d/3 cards, Tape Gun: %s)" % [
			GameState.cracked_keycards, str(GameState.has_tape_gun)
		])
		return

	transitioning = true
	GameState.change_room(target_scene, target_spawn_id, stair_text)
