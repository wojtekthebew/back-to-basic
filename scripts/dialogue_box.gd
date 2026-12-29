# res://scripts/DialogueBox.gd
extends CanvasLayer

const TextStylizer = preload("res://scripts/TextStylizer.gd")

signal dialogue_finished

@onready var panel: PanelContainer = $UIRoot/Panel
@onready var speaker_label: Label = $UIRoot/Panel/MarginContainer/VBoxContainer/SpeakerLabel
@onready var body_label: RichTextLabel = $UIRoot/Panel/MarginContainer/VBoxContainer/BodyLabel
@onready var continue_hint: Label = get_node_or_null("UIRoot/Panel/MarginContainer/VBoxContainer/ContinueHint")

var queue: Array[Dictionary] = []
var is_active: bool = false
var is_typing: bool = false
var last_closed_by_force: bool = false
var _opened_frame: int = -1
var full_text: String = ""
var plain_text: String = ""
var current_speaker: String = ""
var line_counter: int = 0
var char_timer: float = 0.0
var next_char_delay: float = 0.02

func _ready() -> void:
	panel.visible = false
	body_label.bbcode_enabled = true

# Pass an array of dicts: [{"speaker": "Intern", "text": "Hey!"}]
func start_dialogue(lines: Array[Dictionary], player: Node = null) -> void:
	if is_active:
		return
	last_closed_by_force = false
	if lines.is_empty():
		return

	is_active = true
	_opened_frame = Engine.get_process_frames()
	queue = lines.duplicate()
	panel.visible = true

	if player and "can_move" in player:
		player.can_move = false
		if player.has_method("update_movement_visuals"):
			player.update_movement_visuals(Vector2.ZERO)

	_show_next_line()
	await dialogue_finished

	if player and is_instance_valid(player) and "can_move" in player and not last_closed_by_force and not GameState.is_transitioning and not GameState.in_cutscene:
		player.can_move = true

func force_close() -> void:
	var was_active := is_active
	last_closed_by_force = was_active
	queue.clear()
	is_active = false
	is_typing = false
	if panel:
		panel.visible = false
	if was_active:
		dialogue_finished.emit()

func _show_next_line() -> void:
	if queue.is_empty():
		_end_dialogue()
		return

	var line: Dictionary = queue.pop_front()
	current_speaker = str(line.get("speaker", ""))
	speaker_label.text = current_speaker
	speaker_label.visible = current_speaker != ""
	full_text = str(line.get("text", ""))
	body_label.bbcode_enabled = true
	body_label.text = TextStylizer.stylize(full_text, current_speaker == "")
	plain_text = body_label.get_parsed_text()
	body_label.visible_characters = 0
	line_counter += 1
	is_typing = true
	char_timer = 0.0
	next_char_delay = TextStylizer.get_char_delay(current_speaker, plain_text, 0, line_counter)
	if continue_hint:
		continue_hint.visible = true
		continue_hint.modulate.a = 0.0

func _process(delta: float) -> void:
	if not is_active or not is_typing:
		return

	char_timer += delta
	var total_chars := body_label.get_total_character_count()
	var played_blip := false
	while char_timer >= next_char_delay and is_typing:
		char_timer -= next_char_delay
		body_label.visible_characters += 1
		var vis_idx: int = body_label.visible_characters - 1
		if not played_blip and vis_idx >= 0 and vis_idx < plain_text.length() and vis_idx % 3 == 0 and plain_text[vis_idx] != " ":
			played_blip = true
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -12.0, randf_range(0.94, 1.06))
		if body_label.visible_characters >= total_chars:
			is_typing = false
			if continue_hint:
				continue_hint.modulate.a = 1.0
		else:
			next_char_delay = TextStylizer.get_char_delay(current_speaker, plain_text, body_label.visible_characters - 1, line_counter)

func _unhandled_input(event: InputEvent) -> void:
	if not is_active or Engine.get_process_frames() == _opened_frame:
		return

	var advance: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if advance:
		get_viewport().set_input_as_handled()
		if is_typing:
			body_label.visible_characters = -1
			is_typing = false
			if continue_hint:
				continue_hint.modulate.a = 1.0
		else:
			_show_next_line()

func _end_dialogue() -> void:
	last_closed_by_force = false
	is_active = false
	panel.visible = false
	dialogue_finished.emit()
