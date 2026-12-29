# res://scripts/intro_cutscene.gd
# Opening comic: each Space (interact) press shows the next panel + caption,
# then a black "1 WEEK LATER" card, then (optional) the dramatic building shot, then the first room.
# Esc skips straight to the first room.
extends Control

@export var panels: Array[Texture2D] = []
@export_multiline var captions: Array[String] = [
	"Three friends start B.A.S.I.C. together in a cramped garage.",
	"Overnight, the tiny tool explodes into a thirty-story corporate empire.",
	"Then the boardroom suits decide founders ask too many awkward questions.",
	"They fire you on a Tuesday and hand you a single cardboard box.",
	"Out on the sidewalk, you stare at your empty lanyard. They snapped your keycard in three and kept the pieces.",
]
@export var time_skip_text: String = "1 WEEK LATER"
@export var time_skip_seconds: float = 1.5
@export var final_shot: Texture2D # Optional: MC overlooking the B.A.S.I.C building
@export_multiline var final_shot_caption: String = ""
@export_file("*.tscn") var next_scene: String = "res://scenes/Rooms/Outside.tscn"
@export_file("*.tscn") var fallback_scene: String = "res://scenes/Rooms/Lobby.tscn" # Used while Outside doesn't exist yet

@onready var panel_rect: TextureRect = $PanelImage
@onready var panel_frame: Panel = get_node_or_null("PanelFrame")
@onready var caption_label: Label = $Caption
@onready var dots_label: Label = get_node_or_null("DotsLabel")
@onready var big_label: Label = $BigText
@onready var hint_label: Label = $Hint

var index: int = -1
var busy: bool = false # True while fading / showing the time-skip card
var typing_tween: Tween = null
var is_typing_caption: bool = false
var showing_final_shot: bool = false
var finished: bool = false
var _last_type_sfx_ms: int = 0
var _last_visible_chars: int = 0

func _ready() -> void:
	big_label.visible = false
	_next()

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
		return
	var advance: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	if advance and not busy:
		get_viewport().set_input_as_handled()
		if is_typing_caption:
			_finish_caption_typing()
		elif showing_final_shot:
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -10.0, 1.0)
			_finish()
		else:
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -10.0, 1.0)
			_next()

func _finish_caption_typing() -> void:
	if is_instance_valid(typing_tween):
		typing_tween.kill()
		typing_tween = null
	caption_label.visible_ratio = 1.0
	is_typing_caption = false

func _update_dots(active_idx: int) -> void:
	if not dots_label:
		return
	var total: int = _panel_count()
	var parts: Array[String] = []
	for i in range(total):
		parts.append("O" if i == active_idx else "o")
	dots_label.text = "  ".join(parts)

func _panel_count() -> int:
	return max(panels.size(), captions.size())

func _next() -> void:
	index += 1
	if index < _panel_count():
		_update_dots(index)
		await _show_panel(panels[index] if index < panels.size() else null, captions[index] if index < captions.size() else "")
	else:
		await _time_skip()

func _show_panel(tex: Texture2D, caption: String) -> void:
	busy = true
	hint_label.text = "SPACE / ENTER / CLICK: Next   |   ESC: Skip"
	hint_label.visible = true
	var fade_out := create_tween()
	fade_out.tween_property(panel_rect, "modulate:a", 0.0, 0.14)
	fade_out.parallel().tween_property(caption_label, "modulate:a", 0.0, 0.14)
	await fade_out.finished
	if not is_inside_tree() or finished:
		return
	panel_rect.texture = tex
	caption_label.text = caption
	caption_label.visible_ratio = 0.0 if caption != "" else 1.0
	var fade_in := create_tween()
	fade_in.tween_property(panel_rect, "modulate:a", 1.0, 0.22)
	fade_in.parallel().tween_property(caption_label, "modulate:a", 1.0, 0.22)
	await fade_in.finished
	if not is_inside_tree() or finished:
		return
	busy = false
	if caption != "":
		is_typing_caption = true
		_last_visible_chars = 0
		var char_total: int = caption.length()
		var dur := clampf(float(char_total) * 0.022, 0.35, 1.5)
		typing_tween = create_tween()
		typing_tween.tween_method(func(r: float) -> void:
			caption_label.visible_ratio = r
			var vis_chars: int = int(floor(r * float(char_total)))
			if vis_chars > _last_visible_chars:
				_last_visible_chars = vis_chars
				var now_ms: int = Time.get_ticks_msec()
				if now_ms - _last_type_sfx_ms >= 65:
					_last_type_sfx_ms = now_ms
					GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -13.0, randf_range(0.95, 1.05))
		, 0.0, 1.0, dur)
		typing_tween.tween_callback(func(): is_typing_caption = false)

func _time_skip() -> void:
	busy = true
	_finish_caption_typing()
	hint_label.text = "ESC: Skip"
	hint_label.visible = true
	if dots_label:
		dots_label.visible = false
	if panel_frame:
		panel_frame.visible = false
	panel_rect.visible = false
	caption_label.visible = false
	if time_skip_text != "" and time_skip_seconds > 0.0:
		big_label.text = time_skip_text
		big_label.visible = true
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -9.0, 0.78)
		await get_tree().create_timer(time_skip_seconds, false).timeout
		if not is_inside_tree() or finished:
			return # Skipped with Esc during the card
		big_label.visible = false

	if final_shot:
		if panel_frame:
			panel_frame.visible = true
		panel_rect.texture = final_shot
		panel_rect.visible = true
		caption_label.text = final_shot_caption
		caption_label.visible_ratio = 1.0
		caption_label.visible = true
		hint_label.text = "SPACE / ENTER / CLICK: Start   |   ESC: Skip"
		hint_label.visible = true
		showing_final_shot = true
		busy = false # Next press finishes
		return
	_finish()

func _finish() -> void:
	if finished:
		return
	finished = true
	var target := next_scene if ResourceLoader.exists(next_scene) else fallback_scene
	var err := get_tree().change_scene_to_file(target)
	if err != OK:
		push_error("IntroCutscene: failed to load %s (%d)" % [target, err])
		finished = false
