# res://scripts/credits.gd
# Scrolling end-game credits for Back to B.A.S.I.C.
extends Control

@onready var scroll_root: VBoxContainer = $ScrollRoot
@onready var subtitle_label: Label = $ScrollRoot/SubTitle
@onready var run_summary_label: Label = get_node_or_null("ScrollRoot/RunSummaryLabel")
@onready var menu_button: Button = $ScrollRoot/MenuButton
@onready var hint_label: Label = $HintLabel

const SCROLL_SPEED: float = 52.0
const FAST_SPEED: float = 175.0

const ENDING_SUBTITLES: Dictionary = {
	"rebuild": "YOU BUILT IT. IT RUNS AGAIN.",
	"rebrand": "SYNERGY LIQUIDATED. NO REFUNDS.",
	"cardboard": "OUT OF OFFICE. DO NOT REPLY.",
}

const ENDING_NAMES: Dictionary = {
	"rebuild": "BACK TO B.A.S.I.C.",
	"rebrand": "HOSTILE REBRAND",
	"cardboard": "THE NEW CARDBOARD",
}

var finished_scroll: bool = false
var returning: bool = false

func _ready() -> void:
	_apply_ending_summary()
	menu_button.pressed.connect(_return_to_menu)
	GameState.wire_ui_sfx(menu_button, false)
	var vp: Vector2 = get_viewport_rect().size
	scroll_root.position.y = vp.y + 36.0
	await get_tree().process_frame
	if is_instance_valid(scroll_root):
		scroll_root.position.y = get_viewport_rect().size.y + 36.0

func _apply_ending_summary() -> void:
	var ending_key: String = GameState.selected_ending
	if ENDING_SUBTITLES.has(ending_key):
		subtitle_label.text = str(ENDING_SUBTITLES[ending_key])
	if not run_summary_label:
		return
	var rep_tier: String = GameState.get_reputation_tier()
	var memo_count: int = GameState.get_unlocked_memo_count()
	if ENDING_NAMES.has(ending_key):
		var ending_name: String = str(ENDING_NAMES[ending_key])
		var usb_text: String = "USB: Used" if GameState.ending_used_usb else "USB: Unused"
		run_summary_label.text = "%s  |  %s  |  Reputation: %s  |  INBOX (%d/6)" % [ending_name, usb_text, rep_tier, memo_count]
	else:
		run_summary_label.text = "DIRECT RUN  |  Reputation: %s  |  INBOX (%d/6)" % [rep_tier, memo_count]

func _process(delta: float) -> void:
	if finished_scroll or returning:
		return
	var vp_h: float = get_viewport_rect().size.y
	var content_h: float = maxf(scroll_root.size.y, scroll_root.get_combined_minimum_size().y)
	var stop_y: float = minf((vp_h - content_h) * 0.5, vp_h * 0.84 - content_h)
	var spd: float = FAST_SPEED if (Input.is_action_pressed("interact") or Input.is_action_pressed("ui_accept")) else SCROLL_SPEED
	scroll_root.position.y = maxf(scroll_root.position.y - spd * delta, stop_y)
	if scroll_root.position.y <= stop_y + 0.5:
		scroll_root.position.y = stop_y
		finished_scroll = true
		hint_label.text = "SPACE / ENTER: Select   |   ESC: Main Menu"
		GameState.suppress_ui_sfx_for(90)
		menu_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if returning:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()

func _return_to_menu() -> void:
	if returning:
		return
	returning = true
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -5.0)
	GameState.reset()
	GameState.change_room("res://scenes/MainMenu.tscn", "default")
