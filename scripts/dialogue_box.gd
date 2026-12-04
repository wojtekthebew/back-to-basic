# res://scripts/DialogueBox.gd
extends CanvasLayer

signal dialogue_finished

@onready var panel: PanelContainer = $UIRoot/Panel
@onready var speaker_label: Label = $UIRoot/Panel/MarginContainer/VBoxContainer/SpeakerLabel
@onready var body_label: RichTextLabel = $UIRoot/Panel/MarginContainer/VBoxContainer/BodyLabel
@onready var continue_hint: Label = get_node_or_null("UIRoot/Panel/MarginContainer/VBoxContainer/ContinueHint")

var queue: Array[Dictionary] = []
var is_active: bool = false
var is_typing: bool = false
var full_text: String = ""
var char_timer: float = 0.0
const CHAR_SPEED: float = 0.025

func _ready() -> void:
	panel.visible = false

# Pass an array of dicts: [{"speaker": "Intern", "text": "Hey!"}]
func start_dialogue(lines: Array[Dictionary], player: Node = null) -> void:
	if is_active or lines.is_empty():
		return

	is_active = true
	queue = lines.duplicate()
	panel.visible = true

	if player and "can_move" in player:
		player.can_move = false

	_show_next_line()
	await dialogue_finished

	if player and is_instance_valid(player) and "can_move" in player:
		player.can_move = true

func _show_next_line() -> void:
	if queue.is_empty():
		_end_dialogue()
		return

	var line: Dictionary = queue.pop_front()
	var spk: String = line.get("speaker", "")
	speaker_label.text = spk
	speaker_label.visible = spk != ""
	full_text = line.get("text", "")
	body_label.text = full_text
	body_label.visible_characters = 0
	is_typing = true
	char_timer = 0.0
	if continue_hint:
		continue_hint.visible = false

func _process(delta: float) -> void:
	if not is_active or not is_typing:
		return

	char_timer += delta
	while char_timer >= CHAR_SPEED and is_typing:
		char_timer -= CHAR_SPEED
		body_label.visible_characters += 1
		if body_label.visible_characters >= full_text.length():
			is_typing = false
			if continue_hint:
				continue_hint.visible = true

func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return

	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if is_typing:
			body_label.visible_characters = -1
			is_typing = false
			if continue_hint:
				continue_hint.visible = true
		else:
			_show_next_line()

func _end_dialogue() -> void:
	is_active = false
	panel.visible = false
	dialogue_finished.emit()
