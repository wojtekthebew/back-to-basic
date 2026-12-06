# res://scripts/main_menu.gd
# Title screen: Start / Options / Quit.
extends Control

@export_file("*.tscn") var start_scene: String = "res://scenes/IntroCutscene.tscn"

@onready var main_buttons: VBoxContainer = $Center/MainButtons
@onready var start_button: Button = $Center/MainButtons/StartButton
@onready var options_button: Button = $Center/MainButtons/OptionsButton
@onready var quit_button: Button = $Center/MainButtons/QuitButton

@onready var options_panel: PanelContainer = $Center/OptionsPanel
@onready var volume_slider: HSlider = $Center/OptionsPanel/Margin/VBox/VolumeRow/VolumeSlider
@onready var fullscreen_check: CheckButton = $Center/OptionsPanel/Margin/VBox/FullscreenCheck
@onready var back_button: Button = $Center/OptionsPanel/Margin/VBox/BackButton

func _ready() -> void:
	start_button.pressed.connect(_on_start)
	options_button.pressed.connect(_on_options)
	quit_button.pressed.connect(_on_quit)
	back_button.pressed.connect(_on_back)
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	# Show current settings
	volume_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0)) * 100.0
	fullscreen_check.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN

	# Quit does nothing in a web build, so hide it there
	quit_button.visible = not OS.has_feature("web")

	options_panel.visible = false
	start_button.disabled = true
	await get_tree().create_timer(0.4).timeout
	start_button.disabled = false
	start_button.grab_focus()

func _on_start() -> void:
	GameState.reset()
	get_tree().change_scene_to_file(start_scene)

func _on_options() -> void:
	main_buttons.visible = false
	options_panel.visible = true
	volume_slider.grab_focus()

func _on_back() -> void:
	options_panel.visible = false
	main_buttons.visible = true
	options_button.grab_focus()

func _on_quit() -> void:
	get_tree().quit()

func _on_volume_changed(value: float) -> void:
	# Bus 0 = Master. 0 on the slider = silent.
	AudioServer.set_bus_volume_db(0, linear_to_db(max(value / 100.0, 0.0001)))
	AudioServer.set_bus_mute(0, value <= 0.0)

func _on_fullscreen_toggled(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
