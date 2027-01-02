# res://scripts/RoomDoor.gd
extends Area2D

@export_file("*.tscn") var target_scene: String
@export var target_spawn_id: String = "default"
@export var display_name: String = ""
@export var trigger_on_touch: bool = true

@export_group("Lock Settings")
@export_enum("none", "security_keycard", "physical_bitcoin", "fixed_keycard") var required_item: String = "none"
@export var locked_message: String = "It's locked."

@export_group("Stairs Transition (Optional)")
@export var stair_text: String = ""
@export var start_floor: int = 0 # Set 2 for Lobby->F15, 16 for F15->F30
@export var end_floor: int = 0   # Set 15 for Lobby->F15, 30 for F15->F30

var transitioning: bool = false
var _last_buzz_ms: int = 0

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
	_attempt_transition(player)

func _get_locked_message() -> String:
	if required_item == "fixed_keycard":
		if GameState.cracked_keycards >= 3 and not GameState.has_tape_gun:
			return "The reader blinks red. You have 3/3 keycard pieces, but need a Heavy-Duty Tape Gun to fix them."
		if GameState.has_tape_gun and GameState.cracked_keycards < 3:
			return "The reader blinks red. You have the Tape Gun, but still need keycard pieces (%d/3)." % GameState.cracked_keycards
		if GameState.cracked_keycards > 0 and GameState.cracked_keycards < 3:
			return "The reader blinks red. Keycard pieces found: %d/3 (plus something to stick them together)." % GameState.cracked_keycards
	return locked_message

func _attempt_transition(player: CharacterBody2D) -> void:
	if transitioning or GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active or target_scene == "":
		return

	if not _has_required_key():
		var now: int = Time.get_ticks_msec()
		if now - _last_buzz_ms >= 250:
			_last_buzz_ms = now
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -9.0, 0.72)
		await DialogueBox.start_dialogue([{"speaker": "", "text": _get_locked_message()}], player)
		return

	transitioning = true
	player.can_move = false
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -12.0, 1.0)
	GameState.change_room(target_scene, target_spawn_id, stair_text, start_floor, end_floor)
	if not GameState.is_transitioning:
		transitioning = false
		if is_instance_valid(player):
			player.can_move = true

func _has_required_key() -> bool:
	if required_item == "none" or required_item == "":
		return true
	if required_item == "fixed_keycard":
		return GameState.has_fixed_keycard
	if required_item == "physical_bitcoin":
		return GameState.has_physical_bitcoin or ("physical_bitcoin" in GameState.collected_items)
	return required_item in GameState.collected_items
