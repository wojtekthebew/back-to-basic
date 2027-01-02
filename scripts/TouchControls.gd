# res://scripts/TouchControls.gd
# Context-smart mobile touch controls (virtual analog thumbstick, ACT/FAST, PAUSE/BACK/SKIP).
# Auto-hidden on non-touch desktop devices unless force-enabled for testing.
extends CanvasLayer

const PIX_FONT: FontFile = preload("res://assets/fonts/PixAntiqua.ttf")

const STICK_HOME: Vector2 = Vector2(116.0, 276.0)
const STICK_OUTER_RADIUS: float = 62.0
const STICK_MAX_TRAVEL: float = 54.0
const STICK_KNOB_RADIUS: float = 25.0
const STICK_DEADZONE: float = 0.15

const MOVE_ACTIONS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var _touch_detected: bool = false
var _force_enabled: bool = false
var _last_scene_path: String = ""

var _root: Control
var _stick_zone: _StickControl
var _act_btn: _CircleButton
var _top_btn: _PillButton

var _stick_touch_idx: int = -1
var _stick_anchor: Vector2 = STICK_HOME
var _knob_vec: Vector2 = Vector2.ZERO
var _held_moves: Dictionary = {
	"move_left": false,
	"move_right": false,
	"move_up": false,
	"move_down": false,
}

var _act_touch_idx: int = -1
var _act_held: bool = false
var _top_touch_idx: int = -1
var _top_held: bool = false

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS

	_touch_detected = DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"):
		var js_touch: Variant = JavaScriptBridge.eval("('ontouchstart' in window) || (navigator.maxTouchPoints > 0)", true)
		if bool(js_touch):
			_touch_detected = true

	_root = Control.new()
	_root.name = "TouchRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.focus_mode = Control.FOCUS_NONE
	add_child(_root)

	_stick_zone = _StickControl.new(self)
	_stick_zone.name = "StickZone"
	_stick_zone.anchor_left = 0.0
	_stick_zone.anchor_top = 1.0
	_stick_zone.anchor_right = 0.0
	_stick_zone.anchor_bottom = 1.0
	_stick_zone.offset_left = 0.0
	_stick_zone.offset_top = -388.0
	_stick_zone.offset_right = 340.0
	_stick_zone.offset_bottom = 0.0
	_stick_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_stick_zone.focus_mode = Control.FOCUS_NONE
	_stick_zone.visible = false
	_root.add_child(_stick_zone)

	_act_btn = _CircleButton.new(self)
	_act_btn.name = "ActBtn"
	_act_btn.anchor_left = 1.0
	_act_btn.anchor_top = 1.0
	_act_btn.anchor_right = 1.0
	_act_btn.anchor_bottom = 1.0
	_act_btn.offset_left = -132.0
	_act_btn.offset_top = -148.0
	_act_btn.offset_right = -20.0
	_act_btn.offset_bottom = -36.0
	_act_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_act_btn.focus_mode = Control.FOCUS_NONE
	_act_btn.visible = false
	_root.add_child(_act_btn)

	_top_btn = _PillButton.new(self)
	_top_btn.name = "TopBtn"
	_top_btn.anchor_left = 0.0
	_top_btn.anchor_top = 0.0
	_top_btn.anchor_right = 0.0
	_top_btn.anchor_bottom = 0.0
	_top_btn.offset_left = 530.0
	_top_btn.offset_top = 14.0
	_top_btn.offset_right = 622.0
	_top_btn.offset_bottom = 50.0
	_top_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_btn.focus_mode = Control.FOCUS_NONE
	_top_btn.visible = false
	_root.add_child(_top_btn)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not _touch_detected:
		_touch_detected = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all_inputs()

func set_force_enabled(enabled: bool) -> void:
	_force_enabled = enabled
	if not is_touch_active():
		_hide_all_and_release()

func is_touch_active() -> bool:
	return _force_enabled or _touch_detected

func simulate_stick_vector(vec: Vector2) -> void:
	_apply_stick_vector(vec)
	if is_instance_valid(_stick_zone):
		_stick_zone.queue_redraw()

func release_all_inputs() -> void:
	_release_stick()
	_release_act()
	_release_top()

func _hide_all_and_release() -> void:
	if is_instance_valid(_stick_zone):
		_stick_zone.visible = false
	if is_instance_valid(_act_btn):
		_act_btn.visible = false
	if is_instance_valid(_top_btn):
		_top_btn.visible = false
	release_all_inputs()

func _place_top_center() -> void:
	_top_btn.offset_left = 530.0
	_top_btn.offset_top = 14.0
	_top_btn.offset_right = 622.0
	_top_btn.offset_bottom = 50.0

func _place_top_right() -> void:
	_top_btn.offset_left = 1046.0
	_top_btn.offset_top = 14.0
	_top_btn.offset_right = 1138.0
	_top_btn.offset_bottom = 50.0

func _process(_delta: float) -> void:
	if not is_touch_active():
		_hide_all_and_release()
		return

	var tree := get_tree()
	var scene: Node = tree.current_scene if tree else null
	var scene_path: String = scene.scene_file_path if scene != null else ""
	if scene_path != _last_scene_path:
		_last_scene_path = scene_path
		release_all_inputs()

	var pause_vis: bool = GameState.pause_menu != null and GameState.pause_menu.visible
	var inbox_vis: bool = GameState.inbox_panel != null and GameState.inbox_panel.visible
	if GameState.is_transitioning or (tree != null and tree.paused) or pause_vis or inbox_vis or DialogueBox.is_choosing or DialogueBox.is_popup_active:
		_hide_all_and_release()
		return

	if DialogueBox.is_active:
		_hide_all_and_release()
		return

	if scene == null:
		_hide_all_and_release()
		return

	if "BossBattle.tscn" in scene_path:
		if bool(scene.get("battle_over")) or bool(scene.get("outcome_played")):
			_hide_all_and_release()
			return
		var in_dodge: bool = bool(scene.get("in_dodge_phase"))
		_stick_zone.visible = in_dodge
		if not in_dodge:
			_release_stick()
		_act_btn.visible = false
		_release_act()
		var baton_on: bool = bool(scene.get("_baton_active"))
		_top_btn.visible = not baton_on
		if baton_on:
			_release_top()
		else:
			_place_top_right()
			var talk_menu = scene.get("talk_choice_menu")
			var talk_open: bool = talk_menu != null and bool(talk_menu.visible)
			_top_btn.set_label("< BACK" if talk_open else "II PAUSE")
		return

	if "IntroCutscene.tscn" in scene_path:
		_stick_zone.visible = false
		_release_stick()
		_act_btn.visible = false
		_release_act()
		_place_top_right()
		_top_btn.set_label("SKIP >>")
		_top_btn.visible = true
		return

	if "Credits.tscn" in scene_path:
		var finished: bool = bool(scene.get("finished_scroll"))
		_stick_zone.visible = false
		_release_stick()
		_act_btn.visible = not finished
		_act_btn.set_label("FAST >>")
		_act_btn.highlighted = false
		if finished:
			_release_act()
		_top_btn.visible = not finished
		if finished:
			_release_top()
		else:
			_place_top_right()
			_top_btn.set_label("SKIP >>")
		return

	if "EndingChoice.tscn" in scene_path:
		var beats := scene.get_node_or_null("BeatsPhase") as Control
		var choice_p := scene.get_node_or_null("ChoicePhase") as Control
		var roll_p := scene.get_node_or_null("RollCallPhase") as Control
		var in_beats: bool = beats != null and beats.visible and (choice_p == null or not choice_p.visible) and (roll_p == null or not roll_p.visible)
		_stick_zone.visible = false
		_release_stick()
		_act_btn.visible = false
		_release_act()
		_top_btn.visible = in_beats
		if in_beats:
			_place_top_right()
			_top_btn.set_label("SKIP >>")
		else:
			_release_top()
		return

	if GameState._is_in_overworld_room() and not GameState.in_cutscene:
		_stick_zone.visible = true
		_act_btn.visible = true
		_act_btn.set_label("ACT")
		var near_interactable: bool = false
		var player := tree.get_first_node_in_group("player") if tree else null
		if player != null and is_instance_valid(player):
			var prompt := player.get_node_or_null("InteractPrompt") as Control
			near_interactable = prompt != null and prompt.visible
		_act_btn.highlighted = near_interactable
		_place_top_center()
		_top_btn.set_label("II PAUSE")
		_top_btn.visible = true
		return

	_hide_all_and_release()

func _apply_stick_vector(vec: Vector2) -> void:
	var mag: float = vec.length()
	if mag < STICK_DEADZONE:
		_knob_vec = Vector2.ZERO
	elif mag > 1.0:
		_knob_vec = vec / mag
	else:
		_knob_vec = vec
	var want: Dictionary = {
		"move_left": maxf(0.0, -_knob_vec.x),
		"move_right": maxf(0.0, _knob_vec.x),
		"move_up": maxf(0.0, -_knob_vec.y),
		"move_down": maxf(0.0, _knob_vec.y),
	}
	for act: String in MOVE_ACTIONS:
		var strength: float = float(want[act])
		if strength > 0.0:
			Input.action_press(act, strength)
			_held_moves[act] = true
		elif bool(_held_moves[act]):
			Input.action_release(act)
			_held_moves[act] = false

func _release_stick() -> void:
	_stick_touch_idx = -1
	_stick_anchor = STICK_HOME
	_knob_vec = Vector2.ZERO
	for act: String in MOVE_ACTIONS:
		if bool(_held_moves[act]):
			Input.action_release(act)
			_held_moves[act] = false
	if is_instance_valid(_stick_zone):
		_stick_zone.queue_redraw()

func _dispatch_action(action_name: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = pressed
	ev.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)

func _release_act() -> void:
	_act_touch_idx = -1
	if _act_held:
		_act_held = false
		_dispatch_action("interact", false)
	if is_instance_valid(_act_btn):
		_act_btn.queue_redraw()

func _release_top() -> void:
	_top_touch_idx = -1
	if _top_held:
		_top_held = false
		_dispatch_action("ui_cancel", false)
	if is_instance_valid(_top_btn):
		_top_btn.queue_redraw()

class _StickControl extends Control:
	var owner_layer: CanvasLayer

	func _init(p_owner: CanvasLayer) -> void:
		owner_layer = p_owner

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed:
				if int(owner_layer._stick_touch_idx) == -1:
					owner_layer._stick_touch_idx = te.index
					var ax: float = clampf(te.position.x, 72.0, 268.0)
					var ay: float = clampf(te.position.y, 72.0, 316.0)
					owner_layer._stick_anchor = Vector2(ax, ay)
					owner_layer._apply_stick_vector((te.position - owner_layer._stick_anchor) / STICK_MAX_TRAVEL)
					queue_redraw()
			elif te.index == int(owner_layer._stick_touch_idx):
				owner_layer._release_stick()
			accept_event()
		elif event is InputEventScreenDrag:
			var de := event as InputEventScreenDrag
			if de.index == int(owner_layer._stick_touch_idx):
				owner_layer._apply_stick_vector((de.position - owner_layer._stick_anchor) / STICK_MAX_TRAVEL)
				queue_redraw()
			accept_event()
		elif event is InputEventMouseButton or event is InputEventMouseMotion:
			accept_event()

	func _draw() -> void:
		var held: bool = int(owner_layer._stick_touch_idx) != -1
		var center: Vector2 = owner_layer._stick_anchor
		var bg_col := Color(0.055, 0.063, 0.086, 0.78 if held else 0.52)
		var rim_col := Color(0.96, 0.78, 0.24, 0.95 if held else 0.55)
		var arrow_col := Color(0.96, 0.84, 0.38, 0.65 if held else 0.38)
		draw_circle(center, STICK_OUTER_RADIUS, bg_col)
		draw_arc(center, STICK_OUTER_RADIUS, 0.0, TAU, 48, rim_col, 2.5, true)
		var d: float = STICK_OUTER_RADIUS - 14.0
		var dirs: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
		for dir: Vector2 in dirs:
			var tip: Vector2 = center + dir * (d + 5.0)
			var perp := Vector2(-dir.y, dir.x) * 4.5
			var base: Vector2 = center + dir * (d - 2.0)
			draw_colored_polygon(PackedVector2Array([tip, base + perp, base - perp]), arrow_col)
		var knob_pos: Vector2 = center + owner_layer._knob_vec * STICK_MAX_TRAVEL
		var knob_fill := Color(0.96, 0.78, 0.24, 0.92) if held else Color(0.14, 0.16, 0.22, 0.78)
		var knob_rim := Color(1.0, 0.94, 0.62, 1.0) if held else Color(0.96, 0.78, 0.24, 0.72)
		draw_circle(knob_pos, STICK_KNOB_RADIUS, knob_fill)
		draw_arc(knob_pos, STICK_KNOB_RADIUS, 0.0, TAU, 32, knob_rim, 2.5, true)

class _CircleButton extends Control:
	var owner_layer: CanvasLayer
	var label_text: String = "ACT"
	var highlighted: bool = false:
		set(val):
			if highlighted != val:
				highlighted = val
				queue_redraw()

	func _init(p_owner: CanvasLayer) -> void:
		owner_layer = p_owner

	func set_label(t: String) -> void:
		if label_text != t:
			label_text = t
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed:
				if int(owner_layer._act_touch_idx) == -1:
					owner_layer._act_touch_idx = te.index
					owner_layer._act_held = true
					owner_layer._dispatch_action("interact", true)
					queue_redraw()
			elif te.index == int(owner_layer._act_touch_idx):
				owner_layer._release_act()
			accept_event()
		elif event is InputEventMouseButton:
			accept_event()

	func _draw() -> void:
		var held: bool = bool(owner_layer._act_held)
		var center: Vector2 = size * 0.5
		var rad: float = minf(size.x, size.y) * 0.5 - 3.0
		var bg_col := Color(0.24, 0.18, 0.05, 0.90) if held else (Color(0.14, 0.12, 0.06, 0.80) if highlighted else Color(0.055, 0.063, 0.086, 0.62))
		var rim_col := Color(1.0, 0.92, 0.42, 1.0) if (held or highlighted) else Color(0.96, 0.78, 0.24, 0.70)
		var txt_col := Color(1.0, 0.95, 0.58, 1.0) if (held or highlighted) else Color(0.96, 0.84, 0.38, 0.95)
		draw_circle(center, rad, bg_col)
		draw_arc(center, rad, 0.0, TAU, 48, rim_col, 3.0 if (held or highlighted) else 2.5, true)
		var fsize: int = 18 if label_text.length() <= 4 else 15
		var str_sz: Vector2 = PIX_FONT.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var ascent: float = PIX_FONT.get_ascent(fsize)
		var descent: float = PIX_FONT.get_descent(fsize)
		var tx: float = center.x - str_sz.x * 0.5
		var ty: float = center.y + (ascent - descent) * 0.5
		draw_string(PIX_FONT, Vector2(tx, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)

class _PillButton extends Control:
	var owner_layer: CanvasLayer
	var label_text: String = "II PAUSE"

	func _init(p_owner: CanvasLayer) -> void:
		owner_layer = p_owner

	func set_label(t: String) -> void:
		if label_text != t:
			label_text = t
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var te := event as InputEventScreenTouch
			if te.pressed:
				if int(owner_layer._top_touch_idx) == -1:
					owner_layer._top_touch_idx = te.index
					owner_layer._top_held = true
					owner_layer._dispatch_action("ui_cancel", true)
					queue_redraw()
			elif te.index == int(owner_layer._top_touch_idx):
				owner_layer._release_top()
			accept_event()
		elif event is InputEventMouseButton:
			accept_event()

	func _draw() -> void:
		var held: bool = bool(owner_layer._top_held)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.20, 0.15, 0.05, 0.90) if held else Color(0.055, 0.063, 0.086, 0.72)
		sb.border_color = Color(1.0, 0.90, 0.40, 1.0) if held else Color(0.96, 0.78, 0.24, 0.78)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var fsize: int = 13
		var str_sz: Vector2 = PIX_FONT.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var ascent: float = PIX_FONT.get_ascent(fsize)
		var descent: float = PIX_FONT.get_descent(fsize)
		var tx: float = (size.x - str_sz.x) * 0.5
		var ty: float = size.y * 0.5 + (ascent - descent) * 0.5
		draw_string(PIX_FONT, Vector2(tx, ty), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.98, 0.88, 0.44, 0.98))
