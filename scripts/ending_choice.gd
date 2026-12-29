# res://scripts/ending_choice.gd
# Post-C.E.O. ending selector, Canon v4 beats, and 9-character epilogue roll call.
extends Control

enum Phase { CHOICE, BEATS, ROLL_CALL }

const PIX_FONT: FontFile = preload("res://assets/fonts/PixAntiqua.ttf")
const CREDITS_SCENE: String = "res://scenes/Credits.tscn"
const CLICK_SFX: String = "res://assets/audio/sfx/SFX_RetroSinglev2.wav"

const ENDING_ART: Dictionary = {
	"rebuild": "res://assets/intro/panel_1_garage.jpg",
	"rebrand": "res://assets/intro/panel_2_tower.jpg",
	"cardboard": "res://assets/sprites/CEO-cardboard.png",
}

const ENDING_TITLES: Dictionary = {
	"rebuild": "BACK TO B.A.S.I.C.",
	"rebrand": "HOSTILE REBRAND",
	"cardboard": "THE NEW CARDBOARD",
}

const ROLL_CALL_ORDER: Array[String] = [
	"Carl",
	"The Janitor",
	"Intern Sara & Sam",
	"BitCoin Guy",
	"Finance Guy",
	"Manager",
	"Toby",
	"Maya",
	"Devon",
]

const ROLL_CALL_LINES: Dictionary = {
	"rebuild": {
		"Carl": "Finally eats a warm donut on a paid weekend.",
		"The Janitor": "Floor stays wet. Gets promoted to Head of Gravity.",
		"Intern Sara & Sam": "Real paychecks, matching badges, zero oat-latte runs.",
		"BitCoin Guy": "Switched to normal gravel. Happiest he's ever been.",
		"Finance Guy": "One normal monitor. One honest tab. Sleeps eight hours.",
		"Manager": "Sent a two-sentence email and survived.",
		"Toby": "Cleared the shredder and took his first nap since Tuesday.",
		"Maya": "Back upstairs running real boxes - no basement lamp.",
		"Devon": "Back in a sunburned hoodie, answering help-desk tickets.",
	},
	"rebrand": {
		"Carl": "Keeps the tactical-grade flashlight. Opens a bakery kiosk.",
		"The Janitor": "Leases the wet Lobby as a splash zone. Still blocks the Lift.",
		"Intern Sara & Sam": "Buy a cafe with aquarium money. Oat milk is banned.",
		"BitCoin Guy": "Bought his own desk plant at auction. Still swinging.",
		"Finance Guy": "Runs a livestream yelling at real grocery prices.",
		"Manager": "Hosts a mandatory 3-hour webinar on why meetings are bad.",
		"Toby": "Converted the Complaint Box into a paper-shredding cat bed.",
		"Maya": "Turned v0.9 into a weird free tool nobody can buy.",
		"Devon": "Still refreshing 'Meeting ended. Building sold.'",
	},
	"cardboard": {
		"Carl": "Still reading Code Red emails one week late.",
		"The Janitor": "Guards the Lift from the next kid holding a box.",
		"Intern Sara & Sam": "Still comparing lanyards. Sara is still waiting on that LinkedIn endorsement.",
		"BitCoin Guy": "Found tutorial #4. Now mining the breakroom tile.",
		"Finance Guy": "Already pre-drafting your successor's severance memo.",
		"Manager": "Scheduled a 4pm sync to welcome the new cutout.",
		"Toby": "Got your own badge-wipe ticket. He'll clear it next Tuesday.",
		"Maya": "Left one note on Fl 22 and unplugged the terminal.",
		"Devon": "One deck chair over. Two sunglasses. Zero words.",
	},
}

@onready var choice_phase: Control = $ChoicePhase
@onready var btn_rebuild: Button = $ChoicePhase/ChoiceCard/VBox/BtnRebuild
@onready var btn_rebrand: Button = $ChoicePhase/ChoiceCard/VBox/BtnRebrand
@onready var btn_cardboard: Button = $ChoicePhase/ChoiceCard/VBox/BtnCardboard

@onready var beats_phase: Control = $BeatsPhase
@onready var ending_title_label: Label = $BeatsPhase/EndingTitleLabel
@onready var ending_meta_label: Label = $BeatsPhase/EndingMetaLabel
@onready var art_image: TextureRect = $BeatsPhase/ArtFrame/ArtImage
@onready var beat_tag_label: Label = $BeatsPhase/BeatBox/VBox/BeatTagLabel
@onready var beat_text_label: Label = $BeatsPhase/BeatBox/VBox/BeatTextLabel
@onready var beat_dots_label: Label = $BeatsPhase/BeatDotsLabel

@onready var roll_call_phase: Control = $RollCallPhase
@onready var roll_meta_label: Label = $RollCallPhase/RollCallPanel/VBox/RollMeta
@onready var roll_rows: VBoxContainer = $RollCallPhase/RollCallPanel/VBox/Rows
@onready var credits_button: Button = $RollCallPhase/RollCallPanel/VBox/CreditsButton

var phase: int = Phase.CHOICE
var _selected_key: String = ""
var _used_usb: bool = false
var _rep_tier: String = "HR-Neutral"
var _beats: Array[Dictionary] = []
var _beat_index: int = 0
var _transitioning: bool = false
var _phase_enter_ms: int = 0
var _beat_tween: Tween = null

func _ready() -> void:
	art_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	btn_rebuild.pressed.connect(func() -> void: _pick_ending("rebuild"))
	btn_rebrand.pressed.connect(func() -> void: _pick_ending("rebrand"))
	btn_cardboard.pressed.connect(func() -> void: _pick_ending("cardboard"))
	credits_button.pressed.connect(_go_to_credits)

	GameState.wire_ui_sfx(btn_rebuild, false)
	GameState.wire_ui_sfx(btn_rebrand, false)
	GameState.wire_ui_sfx(btn_cardboard, false)
	GameState.wire_ui_sfx(credits_button, false)

	choice_phase.visible = true
	beats_phase.visible = false
	roll_call_phase.visible = false
	phase = Phase.CHOICE
	_phase_enter_ms = Time.get_ticks_msec()

	GameState.suppress_ui_sfx_for(90)
	btn_rebuild.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if _transitioning:
		return
	if phase == Phase.CHOICE:
		if event is InputEventKey:
			var key_ev: InputEventKey = event as InputEventKey
			if key_ev.pressed and not key_ev.echo:
				if key_ev.keycode == KEY_1 or key_ev.keycode == KEY_KP_1:
					get_viewport().set_input_as_handled()
					_pick_ending("rebuild")
				elif key_ev.keycode == KEY_2 or key_ev.keycode == KEY_KP_2:
					get_viewport().set_input_as_handled()
					_pick_ending("rebrand")
				elif key_ev.keycode == KEY_3 or key_ev.keycode == KEY_KP_3:
					get_viewport().set_input_as_handled()
					_pick_ending("cardboard")
		return

	if phase == Phase.BEATS:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			GameState.play_sfx_path(CLICK_SFX, -6.0)
			_enter_roll_call()
			return
		var advance_beat: bool = (
			event.is_action_pressed("interact")
			or event.is_action_pressed("ui_accept")
			or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed())
		)
		if advance_beat and (Time.get_ticks_msec() - _phase_enter_ms >= 140):
			get_viewport().set_input_as_handled()
			GameState.play_sfx_path(CLICK_SFX, -8.0)
			_advance_beat()
		return

	if phase == Phase.ROLL_CALL:
		var advance_credits: bool = (
			event.is_action_pressed("interact")
			or event.is_action_pressed("ui_accept")
			or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and event.is_pressed())
		)
		if advance_credits and (Time.get_ticks_msec() - _phase_enter_ms >= 180):
			get_viewport().set_input_as_handled()
			_go_to_credits()

func _pick_ending(ending_key: String) -> void:
	if phase != Phase.CHOICE or _transitioning:
		return
	if not ENDING_TITLES.has(ending_key):
		return
	_selected_key = ending_key
	_used_usb = GameState.has_flag("srv_maya_usb_taken")
	_rep_tier = GameState.get_reputation_tier()
	GameState.selected_ending = _selected_key
	GameState.ending_used_usb = _used_usb
	GameState.play_sfx_path(CLICK_SFX, -5.0)
	_enter_beats_phase()

func _usb_variant_label(ending_key: String, used_usb: bool) -> String:
	if ending_key == "rebuild":
		return "True Rebuild" if used_usb else "Scrappy Rebuild"
	if ending_key == "rebrand":
		return "Backup USB: Open-Sourced" if used_usb else "Backup USB: Not Used"
	return "Backup USB: Coaster" if used_usb else "Backup USB: Left on Fl 22"

func _build_beats(ending_key: String, used_usb: bool, rep_tier: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if ending_key == "rebuild":
		out.append({"tag": "BEAT 1 OF 5", "text": "You slam Devon's laptop shut. Somewhere far away, a Zoom chime dies mid-sentence."})
		out.append({"tag": "BEAT 2 OF 5", "text": "On a sunny beach, a sunburned co-founder stares at a frozen window: 'Host removed you from the company.'"})
		out.append({"tag": "BEAT 3 OF 5", "text": "You slide the cardboard cutout out the 30th-floor window. It glides majestically into a dumpster."})
		if used_usb:
			out.append({"tag": "BEAT 4 OF 5  -  TRUE REBUILD", "text": "One click restores v0.9 from Maya's drive. No charts. No pop-ups. Just a fast little tool that works. Weeks later, Devon shows up in a faded hoodie carrying a box of cables and zero excuses."})
		else:
			out.append({"tag": "BEAT 4 OF 5  -  SCRAPPY REBUILD", "text": "No backup drive - just a whiteboard, two mugs, and your memory. Three ugly nights and one bad typo. Still beats a single slide deck."})
		if rep_tier == "Empathetic (Safe)":
			out.append({"tag": "REPUTATION  -  Empathetic (Safe)", "text": "Even Carl brings donuts to the garage launch."})
		elif rep_tier == "Menace (Spicy)":
			out.append({"tag": "REPUTATION  -  Menace (Spicy)", "text": "Finance Guy still flinches when anyone says 'audit.'"})
		else:
			out.append({"tag": "REPUTATION  -  HR-Neutral", "text": "Nobody in the lobby cries. Honestly, healthy."})
	elif ending_key == "rebrand":
		out.append({"tag": "BEAT 1 OF 5", "text": "Not spite - clean demolition so nobody else gets crushed under slide decks. You list all fourteen neon Excel monitors and the shark-free aquarium online. Proceeds cover intern back-pay in full."})
		out.append({"tag": "BEAT 2 OF 5", "text": "You unplug the hype servers, dump the empty slide decks onto a public link, and cancel every recurring 4pm sync in the building."})
		out.append({"tag": "BEAT 3 OF 5", "text": "On a sunny beach, Devon keeps tapping Refresh. His screen shows one sentence: 'Meeting ended. Building sold.'"})
		if used_usb:
			out.append({"tag": "BEAT 4 OF 5  -  BACKUP USB USED", "text": "You open-source v0.9 for free with the license text: 'Don't sell this to suits.'"})
		else:
			out.append({"tag": "BEAT 4 OF 5  -  NO BACKUP USB", "text": "You just publish the raw Monday audit PDF and let the internet handle the rest."})
		if rep_tier == "Empathetic (Safe)":
			out.append({"tag": "REPUTATION  -  Empathetic (Safe)", "text": "You leave Carl the good chair on the way out."})
		elif rep_tier == "Menace (Spicy)":
			out.append({"tag": "REPUTATION  -  Menace (Spicy)", "text": "You CC the Manager on the receipt. Twice."})
		else:
			out.append({"tag": "REPUTATION  -  HR-Neutral", "text": "You turn off the lights on Floor 30 and lock up neatly."})
	else:
		out.append({"tag": "BEAT 1 OF 5", "text": "You exhale. Sit down in the leather chair. It really is comfortable."})
		out.append({"tag": "BEAT 2 OF 5", "text": "You leave Auto-Approve turned ON and book a flight with the same view Devon had."})
		out.append({"tag": "BEAT 3 OF 5  -  1 WEEK LATER", "text": "A second cardboard cutout stands behind the desk. Down on the sidewalk, a newly fired junior dev grips a cardboard box and glares straight up."})
		if used_usb:
			out.append({"tag": "BEAT 4 OF 5  -  BACKUP USB USED", "text": "You drop Maya's backup drive under your iced coffee. It makes an okay coaster. Sticky note beside it: \"Kept your mug clean. You kept the chair.\""})
		else:
			out.append({"tag": "BEAT 4 OF 5  -  NO BACKUP USB", "text": "Down on Floor 22, Maya powers off her lamp and leaves one note on the lobby door: \"Guess the name really stuck. Don't call when the Wi-Fi drops.\""})
		if rep_tier == "Empathetic (Safe)":
			out.append({"tag": "REPUTATION  -  Empathetic (Safe)", "text": "At least you gave Carl Fridays off first."})
		elif rep_tier == "Menace (Spicy)":
			out.append({"tag": "REPUTATION  -  Menace (Spicy)", "text": "You left HR a one-line memo: 'My turn.'"})
		else:
			out.append({"tag": "REPUTATION  -  HR-Neutral", "text": "Nobody even noticed the swap for four days."})
	return out

func _enter_beats_phase() -> void:
	phase = Phase.BEATS
	_phase_enter_ms = Time.get_ticks_msec()
	_beats = _build_beats(_selected_key, _used_usb, _rep_tier)
	_beat_index = 0

	ending_title_label.text = str(ENDING_TITLES.get(_selected_key, "ENDING"))
	ending_meta_label.text = "%s   |   Reputation: %s" % [_usb_variant_label(_selected_key, _used_usb), _rep_tier]

	var art_path: String = str(ENDING_ART.get(_selected_key, ""))
	if art_path != "" and ResourceLoader.exists(art_path):
		art_image.texture = load(art_path) as Texture2D
	else:
		art_image.texture = null

	choice_phase.visible = false
	roll_call_phase.visible = false
	beats_phase.visible = true
	_show_beat(_beat_index)

func _show_beat(idx: int) -> void:
	if idx < 0 or idx >= _beats.size():
		return
	var entry: Dictionary = _beats[idx]
	beat_tag_label.text = str(entry.get("tag", ""))
	beat_text_label.text = str(entry.get("text", ""))
	var parts: Array[String] = []
	for i: int in range(_beats.size()):
		parts.append("O" if i == idx else "o")
	beat_dots_label.text = "  ".join(parts)

	if is_instance_valid(_beat_tween):
		_beat_tween.kill()
	beat_text_label.modulate.a = 0.25
	_beat_tween = create_tween()
	_beat_tween.tween_property(beat_text_label, "modulate:a", 1.0, 0.16)

func _advance_beat() -> void:
	_beat_index += 1
	if _beat_index < _beats.size():
		_show_beat(_beat_index)
	else:
		_enter_roll_call()

func _enter_roll_call() -> void:
	phase = Phase.ROLL_CALL
	_phase_enter_ms = Time.get_ticks_msec()
	if is_instance_valid(_beat_tween):
		_beat_tween.kill()
		_beat_tween = null

	for child: Node in roll_rows.get_children():
		child.queue_free()

	var title: String = str(ENDING_TITLES.get(_selected_key, ""))
	roll_meta_label.text = "%s   |   %s   |   Reputation: %s" % [title, _usb_variant_label(_selected_key, _used_usb), _rep_tier]

	var fates: Dictionary = ROLL_CALL_LINES.get(_selected_key, {}) as Dictionary
	for i: int in range(ROLL_CALL_ORDER.size()):
		var char_name: String = ROLL_CALL_ORDER[i]
		var fate_text: String = str(fates.get(char_name, ""))

		var row_panel: PanelContainer = PanelContainer.new()
		var row_style: StyleBoxFlat = StyleBoxFlat.new()
		row_style.bg_color = Color(0.085, 0.098, 0.145, 0.85) if (i % 2 == 0) else Color(0.068, 0.078, 0.115, 0.78)
		row_style.content_margin_left = 14.0
		row_style.content_margin_right = 14.0
		row_style.content_margin_top = 6.0
		row_style.content_margin_bottom = 6.0
		row_style.corner_radius_top_left = 2
		row_style.corner_radius_top_right = 2
		row_style.corner_radius_bottom_left = 2
		row_style.corner_radius_bottom_right = 2
		row_panel.add_theme_stylebox_override("panel", row_style)
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_panel.add_child(hbox)

		var name_lbl: Label = Label.new()
		name_lbl.custom_minimum_size = Vector2(204, 0)
		name_lbl.text = char_name
		name_lbl.add_theme_font_override("font", PIX_FONT)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.3, 1))
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hbox.add_child(name_lbl)

		var fate_lbl: Label = Label.new()
		fate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fate_lbl.text = fate_text
		fate_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fate_lbl.add_theme_font_override("font", PIX_FONT)
		fate_lbl.add_theme_font_size_override("font_size", 15)
		fate_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.99, 1))
		fate_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hbox.add_child(fate_lbl)

		roll_rows.add_child(row_panel)

	choice_phase.visible = false
	beats_phase.visible = false
	roll_call_phase.visible = true
	GameState.suppress_ui_sfx_for(90)
	credits_button.grab_focus()

func _go_to_credits() -> void:
	if _transitioning:
		return
	_transitioning = true
	GameState.play_sfx_path(CLICK_SFX, -5.0)
	GameState.change_room(CREDITS_SCENE, "default")
