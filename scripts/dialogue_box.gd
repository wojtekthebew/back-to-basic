# res://scripts/DialogueBox.gd
extends CanvasLayer

const TextStylizer = preload("res://scripts/TextStylizer.gd")

signal dialogue_finished
signal choice_selected(index: int)
signal popup_closed

const PIX_FONT: FontFile = preload("res://assets/fonts/PixAntiqua.ttf")

@onready var panel: PanelContainer = $UIRoot/Panel
@onready var speaker_label: Label = $UIRoot/Panel/MarginContainer/VBoxContainer/SpeakerLabel
@onready var body_label: RichTextLabel = $UIRoot/Panel/MarginContainer/VBoxContainer/BodyLabel
@onready var continue_hint: Label = get_node_or_null("UIRoot/Panel/MarginContainer/VBoxContainer/ContinueHint")
@onready var choice_panel: PanelContainer = get_node_or_null("UIRoot/ChoicePanel")
@onready var choice_scroll: ScrollContainer = get_node_or_null("UIRoot/ChoicePanel/ChoiceScroll")
@onready var choice_buttons_box: VBoxContainer = get_node_or_null("UIRoot/ChoicePanel/ChoiceScroll/ChoiceButtons")
@onready var image_popup_overlay: ColorRect = get_node_or_null("UIRoot/ImagePopupOverlay")
@onready var popup_image: TextureRect = get_node_or_null("UIRoot/ImagePopupOverlay/Center/PopupPanel/VBox/PopupImage")
@onready var popup_caption: Label = get_node_or_null("UIRoot/ImagePopupOverlay/Center/PopupPanel/VBox/PopupCaption")

var queue: Array[Dictionary] = []
var is_active: bool = false
var is_choosing: bool = false
var is_popup_active: bool = false
var is_typing: bool = false
var last_closed_by_force: bool = false
var _opened_frame: int = -1
var _choice_opened_frame: int = -1
var _popup_opened_frame: int = -1
var _choice_buttons: Array[Button] = []
var _choice_resolved: bool = false
var full_text: String = ""
var plain_text: String = ""
var current_speaker: String = ""
var line_counter: int = 0
var char_timer: float = 0.0
var next_char_delay: float = 0.02

func _ready() -> void:
	panel.visible = false
	body_label.bbcode_enabled = true
	if choice_panel:
		choice_panel.visible = false
	if image_popup_overlay:
		image_popup_overlay.visible = false
		image_popup_overlay.gui_input.connect(_on_popup_gui_input)
	if popup_image:
		popup_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		popup_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		popup_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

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

func ask_choice(prompt_lines: Array[Dictionary], options: Array[String], player: Node = null) -> int:
	if is_active or is_choosing or is_popup_active:
		return -1
	if options.is_empty():
		return -1
	last_closed_by_force = false

	if player and "can_move" in player:
		player.can_move = false
		if player.has_method("update_movement_visuals"):
			player.update_movement_visuals(Vector2.ZERO)

	var keep_prompt_panel: bool = false
	if not prompt_lines.is_empty():
		await start_dialogue(prompt_lines, null)
		if last_closed_by_force or not is_inside_tree():
			return -1
		keep_prompt_panel = true

	is_active = true
	is_choosing = true
	_choice_resolved = false
	_choice_opened_frame = Engine.get_process_frames()

	if keep_prompt_panel and panel:
		panel.visible = true
		if continue_hint:
			continue_hint.visible = false

	_clear_choice_buttons()
	if choice_buttons_box == null or choice_panel == null:
		is_choosing = false
		is_active = false
		if panel:
			panel.visible = false
		return -1

	for i: int in range(options.size()):
		var btn := Button.new()
		btn.text = options[i]
		btn.custom_minimum_size = Vector2(0, 26)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.focus_mode = Control.FOCUS_ALL
		btn.add_theme_font_override("font", PIX_FONT)
		btn.add_theme_font_size_override("font_size", 14)
		var idx: int = i
		GameState.wire_ui_sfx(btn)
		btn.pressed.connect(func() -> void: _resolve_choice(idx))
		choice_buttons_box.add_child(btn)
		_choice_buttons.append(btn)

	if choice_scroll != null:
		var est_height: float = float(options.size()) * 30.0 + float(maxi(0, options.size() - 1)) * 4.0
		choice_scroll.custom_minimum_size = Vector2(0.0, minf(est_height, 244.0))
		choice_scroll.scroll_vertical = 0

	for i: int in range(_choice_buttons.size()):
		var prev_idx: int = (i - 1 + _choice_buttons.size()) % _choice_buttons.size()
		var next_idx: int = (i + 1) % _choice_buttons.size()
		_choice_buttons[i].focus_neighbor_top = _choice_buttons[prev_idx].get_path()
		_choice_buttons[i].focus_neighbor_bottom = _choice_buttons[next_idx].get_path()

	choice_panel.visible = true
	GameState.suppress_ui_sfx_for(90)
	_choice_buttons[0].grab_focus()

	var picked: int = await choice_selected

	if choice_panel:
		choice_panel.visible = false
	_clear_choice_buttons()
	if panel:
		panel.visible = false
	is_choosing = false
	is_active = false

	if player and is_instance_valid(player) and "can_move" in player and not last_closed_by_force and not GameState.is_transitioning and not GameState.in_cutscene:
		player.can_move = true

	return picked

func _resolve_choice(idx: int) -> void:
	if _choice_resolved or not is_choosing:
		return
	_choice_resolved = true
	last_closed_by_force = false
	choice_selected.emit(idx)

func _clear_choice_buttons() -> void:
	_choice_buttons.clear()
	if choice_buttons_box == null:
		return
	for child: Node in choice_buttons_box.get_children():
		choice_buttons_box.remove_child(child)
		child.queue_free()

func show_image_popup(texture_path: String, caption: String, player: Node = null) -> void:
	if is_active or is_choosing or is_popup_active:
		return
	if texture_path == "" or not ResourceLoader.exists(texture_path):
		push_warning("DialogueBox.show_image_popup: missing texture %s" % texture_path)
		return
	var tex: Texture2D = load(texture_path) as Texture2D
	if tex == null or image_popup_overlay == null or popup_image == null:
		return

	last_closed_by_force = false
	is_active = true
	is_popup_active = true
	_popup_opened_frame = Engine.get_process_frames()

	if player and "can_move" in player:
		player.can_move = false
		if player.has_method("update_movement_visuals"):
			player.update_movement_visuals(Vector2.ZERO)

	popup_image.texture = tex
	popup_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	popup_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	popup_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if popup_caption:
		popup_caption.text = caption
		popup_caption.visible = caption != ""
	image_popup_overlay.visible = true

	await popup_closed

	if image_popup_overlay:
		image_popup_overlay.visible = false
	if popup_image:
		popup_image.texture = null
	is_popup_active = false
	is_active = false

	if player and is_instance_valid(player) and "can_move" in player and not last_closed_by_force and not GameState.is_transitioning and not GameState.in_cutscene:
		player.can_move = true

func _close_popup() -> void:
	if not is_popup_active:
		return
	last_closed_by_force = false
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -12.0, 1.0)
	popup_closed.emit()

func _on_popup_gui_input(event: InputEvent) -> void:
	if not is_popup_active or Engine.get_process_frames() == _popup_opened_frame:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			get_viewport().set_input_as_handled()
			_close_popup()

func force_close() -> void:
	var was_dialogue: bool = is_active and not is_choosing and not is_popup_active
	var was_choosing: bool = is_choosing
	var was_popup: bool = is_popup_active
	var was_any: bool = is_active or is_choosing or is_popup_active
	last_closed_by_force = was_any
	queue.clear()
	is_active = false
	is_choosing = false
	is_popup_active = false
	is_typing = false
	_choice_resolved = true
	if panel:
		panel.visible = false
	if choice_panel:
		choice_panel.visible = false
	if image_popup_overlay:
		image_popup_overlay.visible = false
	if popup_image:
		popup_image.texture = null
	_clear_choice_buttons()
	if was_choosing:
		choice_selected.emit(-1)
	if was_popup:
		popup_closed.emit()
	if was_dialogue:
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
	if not is_active or is_choosing or is_popup_active or not is_typing:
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
	if is_popup_active:
		if Engine.get_process_frames() == _popup_opened_frame:
			return
		var close_popup: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed)
		if close_popup:
			get_viewport().set_input_as_handled()
			_close_popup()
		return

	if is_choosing:
		if Engine.get_process_frames() == _choice_opened_frame:
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_resolve_choice(-1)
			return
		if event.is_action_pressed("interact") and not event.is_action_pressed("ui_accept"):
			var focused := get_viewport().gui_get_focus_owner()
			var idx: int = _choice_buttons.find(focused as Button)
			if idx >= 0:
				get_viewport().set_input_as_handled()
				_resolve_choice(idx)
		return

	if not is_active or Engine.get_process_frames() == _opened_frame:
		return

	var advance: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and (event as InputEventMouseButton).pressed)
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
