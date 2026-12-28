# res://scripts/RoomDoor.gd
extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id: String = "default"
@export var trigger_on_touch: bool = true

@export_group("Lock Settings")
@export_enum("none", "security_keycard", "physical_bitcoin", "fixed_keycard") var required_item: String = "none"
@export var locked_message: String = "It's locked."

@export_group("Stairs Transition (Optional)")
@export var stair_text: String = ""
@export var start_floor: int = 0 # Set 2 for Lobby->F15, 16 for F15->F30
@export var end_floor: int = 0   # Set 15 for Lobby->F15, 30 for F15->F30

var transitioning: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if not trigger_on_touch or not body.is_in_group("player"):
		return
	var player := body as CharacterBody2D
	if player == null or not player.can_move or DialogueBox.is_active:
		return
	_attempt_transition(player)

func interact(player: CharacterBody2D) -> void:
	if not trigger_on_touch or not _has_required_key():
		_attempt_transition(player)

func _attempt_transition(player: CharacterBody2D) -> void:
	if transitioning or GameState.is_transitioning or target_scene == "":
		return

	if not _has_required_key():
		await DialogueBox.start_dialogue([{"speaker": "", "text": locked_message}], player)
		return

	transitioning = true
	player.can_move = false
	GameState.change_room(target_scene, target_spawn_id, stair_text, start_floor, end_floor)

func _has_required_key() -> bool:
	if required_item == "none" or required_item == "":
		return true
	if required_item == "fixed_keycard":
		return GameState.has_fixed_keycard
	if required_item == "physical_bitcoin":
		return GameState.has_physical_bitcoin or ("physical_bitcoin" in GameState.collected_items)
	return required_item in GameState.collected_items
