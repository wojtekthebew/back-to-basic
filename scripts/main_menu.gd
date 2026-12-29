# res://scripts/main_menu.gd
# Title screen: Start / Options / Quit.
extends Control

@export_file("*.tscn") var start_scene: String = "res://scenes/IntroCutscene.tscn"

@onready var main_buttons: VBoxContainer = $Center/MainButtons
@onready var continue_button: Button = get_node_or_null("Center/MainButtons/ContinueButton")
@onready var start_button: Button = $Center/MainButtons/StartButton
@onready var options_button: Button = $Center/MainButtons/OptionsButton
@onready var quit_button: Button = $Center/MainButtons/QuitButton

@onready var options_panel: PanelContainer = $Center/OptionsPanel
@onready var volume_slider: HSlider = $Center/OptionsPanel/Margin/VBox/VolumeRow/VolumeSlider
@onready var sfx_slider: HSlider = $Center/OptionsPanel/Margin/VBox/SFXRow/SFXSlider
@onready var fullscreen_check: CheckButton = $Center/OptionsPanel/Margin/VBox/FullscreenCheck
@onready var back_button: Button = $Center/OptionsPanel/Margin/VBox/BackButton
@onready var volume_pct: Label = get_node_or_null("Center/OptionsPanel/Margin/VBox/VolumeRow/VolumePct")
@onready var sfx_pct: Label = get_node_or_null("Center/OptionsPanel/Margin/VBox/SFXRow/SFXPct")

var starting: bool = false
var _user_interacted: bool = false

func _ready() -> void:
	if continue_button:
		continue_button.visible = GameState.has_save()
		continue_button.pressed.connect(_on_continue)
		GameState.wire_ui_sfx(continue_button)
	start_button.pressed.connect(_on_start)
	options_button.pressed.connect(_on_options)
	quit_button.pressed.connect(_on_quit)
	back_button.pressed.connect(_on_back)
	GameState.wire_ui_sfx(start_button)
	GameState.wire_ui_sfx(options_button)
	GameState.wire_ui_sfx(quit_button)
	GameState.wire_ui_sfx(back_button)
	volume_slider.value_changed.connect(_on_music_volume_changed)
	sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	_sync_options_ui()

	# Quit does nothing in a web build, so hide it there
	quit_button.visible = not OS.has_feature("web")

	options_panel.visible = false
	if continue_button:
		continue_button.disabled = true
	start_button.disabled = true
	await get_tree().create_timer(0.4, false).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if continue_button:
		continue_button.disabled = false
	start_button.disabled = false
	if not _user_interacted and main_buttons.visible:
		GameState.suppress_ui_sfx_for(90)
		if continue_button and continue_button.visible:
			continue_button.grab_focus()
		else:
			start_button.grab_focus()

func _sync_options_ui() -> void:
	GameState.sync_fullscreen_from_display()
	volume_slider.set_value_no_signal(GameState.music_volume)
	sfx_slider.set_value_no_signal(GameState.sfx_volume)
	fullscreen_check.set_pressed_no_signal(GameState.is_fullscreen)
	if volume_pct:
		volume_pct.text = "%d%%" % roundi(GameState.music_volume)
	if sfx_pct:
		sfx_pct.text = "%d%%" % roundi(GameState.sfx_volume)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			_user_interacted = true
	if options_panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()

func _on_continue() -> void:
	_user_interacted = true
	if starting:
		return
	starting = true
	if not GameState.load_game():
		starting = false

func _on_start() -> void:
	_user_interacted = true
	if starting:
		return
	starting = true
	GameState.reset()
	var err := get_tree().change_scene_to_file(start_scene)
	if err != OK:
		push_error("MainMenu: failed to load %s (%d)" % [start_scene, err])
		starting = false

func _on_options() -> void:
	_user_interacted = true
	_sync_options_ui()
	main_buttons.visible = false
	options_panel.visible = true
	GameState.suppress_ui_sfx_for(90)
	volume_slider.grab_focus()

func _on_back() -> void:
	_user_interacted = true
	options_panel.visible = false
	main_buttons.visible = true
	GameState.suppress_ui_sfx_for(90)
	options_button.grab_focus()

func _on_quit() -> void:
	get_tree().quit()

func _on_music_volume_changed(value: float) -> void:
	GameState.set_music_volume(value)
	if volume_pct:
		volume_pct.text = "%d%%" % roundi(GameState.music_volume)

func _on_sfx_volume_changed(value: float) -> void:
	GameState.set_sfx_volume(value, true)
	if sfx_pct:
		sfx_pct.text = "%d%%" % roundi(GameState.sfx_volume)

func _on_fullscreen_toggled(on: bool) -> void:
	GameState.set_fullscreen(on)
