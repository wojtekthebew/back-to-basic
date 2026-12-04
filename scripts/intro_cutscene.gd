# res://scripts/intro_cutscene.gd
# Opening comic: each Space (interact) press shows the next panel + caption,
# then a black "1 WEEK LATER" card, then (optional) the dramatic building shot, then the first room.
# Esc skips straight to the first room.
extends Control

# One entry per comic panel. Drag the art into `panels`; captions line up by index.
# A panel with no picture yet just shows its caption on black.
@export var panels: Array[Texture2D] = []
@export_multiline var captions: Array[String] = [
	"(Placeholder) The founders start B.A.S.I.C. in a garage.",
	"(Placeholder) It grows into a huge office company.",
	"(Placeholder) One day, the other founders fire you.",
	"(Placeholder) You walk out the front doors with a cardboard box.",
	"(Placeholder) Sad... then you decide to take back what's yours.",
]
@export var time_skip_text: String = "1 WEEK LATER"
@export var time_skip_seconds: float = 1.5
@export var final_shot: Texture2D # Optional: MC overlooking the B.A.S.I.C building
@export_multiline var final_shot_caption: String = ""
@export_file("*.tscn") var next_scene: String = "res://scenes/Rooms/Outside.tscn"
@export_file("*.tscn") var fallback_scene: String = "res://scenes/Rooms/Lobby.tscn" # Used while Outside doesn't exist yet

@onready var panel_rect: TextureRect = $PanelImage
@onready var caption_label: Label = $Caption
@onready var big_label: Label = $BigText
@onready var hint_label: Label = $Hint

var index: int = -1
var busy: bool = false # True while fading / showing the time-skip card
var showing_final_shot: bool = false
var finished: bool = false

func _ready() -> void:
	big_label.visible = false
	_next()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed("interact") and not busy:
		get_viewport().set_input_as_handled()
		if showing_final_shot:
			_finish()
		else:
			_next()

func _panel_count() -> int:
	return max(panels.size(), captions.size())

func _next() -> void:
	index += 1
	if index < _panel_count():
		await _show_panel(panels[index] if index < panels.size() else null, captions[index] if index < captions.size() else "")
	else:
		await _time_skip()

func _show_panel(tex: Texture2D, caption: String) -> void:
	busy = true
	var fade_out := create_tween()
	fade_out.tween_property(panel_rect, "modulate:a", 0.0, 0.15)
	fade_out.parallel().tween_property(caption_label, "modulate:a", 0.0, 0.15)
	await fade_out.finished
	panel_rect.texture = tex
	caption_label.text = caption
	var fade_in := create_tween()
	fade_in.tween_property(panel_rect, "modulate:a", 1.0, 0.25)
	fade_in.parallel().tween_property(caption_label, "modulate:a", 1.0, 0.25)
	await fade_in.finished
	busy = false

func _time_skip() -> void:
	busy = true
	hint_label.visible = false
	panel_rect.visible = false
	caption_label.visible = false
	if time_skip_text != "" and time_skip_seconds > 0.0:
		big_label.text = time_skip_text
		big_label.visible = true
		await get_tree().create_timer(time_skip_seconds).timeout
		if finished:
			return # Skipped with Esc during the card
		big_label.visible = false

	if final_shot:
		panel_rect.texture = final_shot
		panel_rect.visible = true
		caption_label.text = final_shot_caption
		caption_label.visible = true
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
	get_tree().change_scene_to_file(target)
