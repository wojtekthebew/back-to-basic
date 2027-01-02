# res://scripts/GameState.gd
extends Node

# --- Player & Progression State ---
var player_max_hp: int = 100
var player_hp: int = 100
var next_spawn_id: String = "default"
var return_scene_path: String = ""

# --- Inventory & Puzzle Flags ---
var cracked_keycards: int = 0
var has_tape_gun: bool = false
var has_baton: bool = false
var has_fixed_keycard: bool = false
var has_physical_bitcoin: bool = false
var has_manager_coffee: bool = false
var has_coffee_thermos: bool = false

var collected_items: Array[String] = []
var story_flags: Array[String] = []
var started_quests: Array[String] = []
var defeated_enemies: Array[String] = []
var triggered_events: Array[String] = []
var bypassed_ambushes: Array[String] = []
var seen_tutorials: Array[String] = []
var active_enemy: Dictionary = {}
var just_defeated: String = "" # enemy_id of the fight you just won; its drops play the pop animation once
var return_position: Vector2 = Vector2.ZERO # Where the player stood when a fight started
var has_return_position: bool = false # True = put the player back at return_position when the room reloads

# --- Story Expansion State (Canon v4) ---
var total_safe_talks: int = 0
var total_spicy_talks: int = 0
var boss_talk_style: Dictionary = {}
var visited_floors: Array[String] = []
var selected_ending: String = ""
var ending_used_usb: bool = false

const SAVE_PATH := "user://save.json"
const MetaStore = preload("res://scripts/MetaStore.gd")
const TouchControlsScript = preload("res://scripts/TouchControls.gd")
const PIX_FONT: FontFile = preload("res://assets/fonts/PixAntiqua.ttf")
var touch_controls: CanvasLayer = null

const MEMO_ORDER: Array[String] = [
	"memo_carl_code_red",
	"memo_tuesday_auto",
	"memo_sara_equity",
	"memo_fund_customers",
	"memo_mgmt_sync",
	"memo_garage_readme",
]

const MEMO_DATA: Dictionary = {
	"memo_carl_code_red": {
		"title": "Code Red - Unapproved Common Sense",
		"meta": "Day 0, 7:45 AM | From: HR Automation | To: Front Desk (General)",
		"body": "From: HR Automation | Sent: Day -7 (Delivered 7 days late - Mailroom jam) | To: Front Desk (General). Revoke Co-Founder badge #001 on sight. Facilities note: Lobby Sector A remains under active SAPU JAGAT wet-floor alert. [Margin note in pen: \"Didn't even put my name on it.\" -C]",
	},
	"memo_tuesday_auto": {
		"title": "RE: Tuesday Restructuring Vote",
		"meta": "Day -7, 9:01 AM | From: Devon (Auto-Reply)",
		"body": "From: Devon (Auto-Reply) | Status: Out of Office (Day 182). Thanks for reaching out! I am pursuing deep asynchronous alignment off-site. All restructuring and offboarding tickets are AUTO-APPROVED. Please do not read this twice.",
	},
	"memo_sara_equity": {
		"title": "Re: Re: Intern Pay Typo",
		"meta": "Day -7 | From: HR Ops",
		"body": "From: HR Ops | Template v2 accidentally checked 'PAID' on Intern Sam ($0.01/hr + bus pass + iced coffee). Intern Sara remains on 'Founder Proximity.' Fixing the checkbox requires 3 VP approvals, so please pretend Sara is just 'not paid enough for this.'",
	},
	"memo_fund_customers": {
		"title": "Monday Audit - Real Revenue Check",
		"meta": "Day -8, 11:30 PM | From: The Stakeholder",
		"body": "From: The Stakeholder | Paying external customers: 0. Internal self-purchases do not count. Unexplained line item: 'Asset #004 - Lobby Display Case (1x BitCoin, Corporate Art), $400,000.00.' Resolve before next vote.",
	},
	"memo_mgmt_sync": {
		"title": "Recurring Hold - DO NOT DECLINE",
		"meta": "Day -14 | From: Manager | To: All-Staff (BCC: Self)",
		"body": "From: Manager | To: All-Staff (BCC: Self). Extend 4pm alignment syncs through 2028. Nobody has opened Floor 30 in six months, and idle staff ask awkward questions.",
	},
	"memo_garage_readme": {
		"title": "README.txt (v0.9 - DO NOT RENAME)",
		"meta": "Year 0 - 2:14 AM | Garage Archive",
		"body": "B.A.S.I.C. ('Big And Serious Important Company') - 140 lines by You, Devon, and Maya. Runs local, loads fast, breaks rarely. TODO: change the joke name before anyone in a fleece vest reads this.",
	},
}

const FLOOR_ORDER: Array[String] = [
	"lobby",
	"mailroom",
	"cubicles",
	"legacy",
	"boardroom",
	"ceo",
	"stakeholder",
]

const FLOOR_DATA: Dictionary = {
	"lobby": {"label": "Fl 1 - Lobby (Still Wet)", "scene": "res://scenes/Rooms/Lobby.tscn"},
	"mailroom": {"label": "Fl 8 - Mailroom", "scene": "res://scenes/Rooms/Mailroom.tscn"},
	"cubicles": {"label": "Fl 15 - Office Cubicles", "scene": "res://scenes/Rooms/Office_Cubicles.tscn"},
	"legacy": {"label": "Fl 22 - Legacy Systems", "scene": "res://scenes/Rooms/LegacyServerRoom.tscn"},
	"boardroom": {"label": "Fl 29 - Glass Boardroom", "scene": "res://scenes/Rooms/AbandonedBoardroom.tscn"},
	"ceo": {"label": "Fl 30 - Executive Suite", "scene": "res://scenes/Rooms/CEORoom.tscn"},
	"stakeholder": {"key": "stakeholder", "label": "Fl 31 - Q5 Board Review", "scene": "res://scenes/Rooms/StakeholderRoom.tscn", "spawn": "from_elevator"},
}

func has_flag(flag: String) -> bool:
	return flag in story_flags or flag in collected_items

func set_flag(flag: String) -> void:
	if flag != "" and not (flag in story_flags):
		story_flags.append(flag)

func has_event(event_id: String) -> bool:
	return event_id in triggered_events or event_id in defeated_enemies

func mark_event(event_id: String) -> void:
	if event_id != "" and not (event_id in triggered_events):
		triggered_events.append(event_id)

func unlock_memo(memo_id: String) -> bool:
	if memo_id == "" or not MEMO_DATA.has(memo_id):
		return false
	if has_memo(memo_id):
		return false
	set_flag(memo_id)
	MetaStore.record_memo_ever(memo_id)
	play_sfx(pickup_sfx)
	return true

func has_memo(memo_id: String) -> bool:
	return memo_id != "" and has_flag(memo_id)

func get_unlocked_memo_count() -> int:
	var count: int = 0
	for memo_id: String in MEMO_ORDER:
		if has_memo(memo_id):
			count += 1
	return count

func record_boss_talks(enemy_id: String, safe_count: int, spicy_count: int) -> void:
	if enemy_id == "" or enemy_id == "Janitor":
		return
	var prev_entry: Dictionary = boss_talk_style.get(enemy_id, {}) as Dictionary
	var prev_safe: int = int(prev_entry.get("safe", 0))
	var prev_spicy: int = int(prev_entry.get("spicy", 0))
	var safe_val: int = maxi(safe_count, 0)
	var spicy_val: int = maxi(spicy_count, 0)
	boss_talk_style[enemy_id] = {"safe": safe_val, "spicy": spicy_val}
	total_safe_talks = maxi(0, total_safe_talks - prev_safe + safe_val)
	total_spicy_talks = maxi(0, total_spicy_talks - prev_spicy + spicy_val)

func get_reputation_tier() -> String:
	if total_safe_talks > total_spicy_talks:
		return "Empathetic (Safe)"
	if total_spicy_talks > total_safe_talks:
		return "Menace (Spicy)"
	return "HR-Neutral"

func floor_key_for_scene(scene_path: String) -> String:
	if "StakeholderRoom.tscn" in scene_path:
		return "stakeholder"
	var file_name: String = scene_path.get_file()
	if "Lobby" in file_name:
		return "lobby"
	if "Mailroom" in file_name:
		return "mailroom"
	if "Office_Cubicles" in file_name:
		return "cubicles"
	if "LegacyServerRoom" in file_name:
		return "legacy"
	if "AbandonedBoardroom" in file_name:
		return "boardroom"
	if "CEORoom" in file_name:
		return "ceo"
	return ""

func mark_floor_visited(scene_path: String) -> void:
	var key: String = floor_key_for_scene(scene_path)
	if key != "" and not (key in visited_floors):
		visited_floors.append(key)

func get_elevator_destinations(current_scene_path: String) -> Array[Dictionary]:
	var current_key: String = floor_key_for_scene(current_scene_path)
	var out: Array[Dictionary] = []
	for key: String in FLOOR_ORDER:
		if key == current_key:
			continue
		if key == "stakeholder":
			if not MetaStore.is_floor31_unlocked():
				continue
		else:
			if not (key in visited_floors):
				continue
			if key == "cubicles" and not ("intern" in defeated_enemies):
				continue
			if key == "ceo" and not (has_fixed_keycard and has_event("ceo_cardboard_reveal")):
				continue
		var info: Dictionary = FLOOR_DATA[key] as Dictionary
		out.append({
			"key": key,
			"label": str(info.get("label", key)),
			"scene": str(info.get("scene", "")),
			"spawn": str(info.get("spawn", "from_elevator")),
		})
	return out

func _is_numeric_variant(v: Variant) -> bool:
	var t: int = typeof(v)
	return t == TYPE_INT or t == TYPE_FLOAT

func _read_save_dict(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = json.data as Dictionary
	var ver_raw: Variant = data.get("version", -1)
	if not _is_numeric_variant(ver_raw) or int(ver_raw) != 1:
		return {}
	var scene_raw: Variant = data.get("scene_path", "")
	if typeof(scene_raw) != TYPE_STRING:
		return {}
	var scene_path: String = str(scene_raw)
	if scene_path == "" or not ("/Rooms/" in scene_path) or not ResourceLoader.exists(scene_path):
		return {}
	for coord_key: String in ["player_x", "player_y"]:
		if data.has(coord_key):
			var c_raw: Variant = data[coord_key]
			if not _is_numeric_variant(c_raw) or not is_finite(float(c_raw)):
				return {}
	return data

func _to_string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(raw) == TYPE_ARRAY:
		var arr: Array = raw as Array
		for item: Variant in arr:
			result.append(str(item))
	return result

func _read_bool(data: Dictionary, key: String, fallback: bool = false) -> bool:
	if not data.has(key):
		return fallback
	var v: Variant = data[key]
	return bool(v) if typeof(v) == TYPE_BOOL else fallback

func _read_int(data: Dictionary, key: String, fallback: int = 0) -> int:
	if not data.has(key):
		return fallback
	var v: Variant = data[key]
	return int(v) if _is_numeric_variant(v) and is_finite(float(v)) else fallback

func has_save(path: String = SAVE_PATH) -> bool:
	return not _read_save_dict(path).is_empty()

func save_game(scene_path: String = "", player_pos: Vector2 = Vector2.ZERO, path: String = SAVE_PATH) -> bool:
	if path == "":
		return false
	var target_scene: String = scene_path
	if target_scene == "":
		var cur: Node = get_tree().current_scene if get_tree() else null
		if cur != null:
			target_scene = cur.scene_file_path
	if target_scene == "" or not ResourceLoader.exists(target_scene):
		return false
	var target_pos: Vector2 = player_pos
	if target_pos == Vector2.ZERO and get_tree():
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty() and players[0] is Node2D:
			target_pos = (players[0] as Node2D).global_position
	var clean_styles: Dictionary = {}
	for k: Variant in boss_talk_style:
		var entry_var: Variant = boss_talk_style[k]
		if typeof(entry_var) == TYPE_DICTIONARY:
			var entry: Dictionary = entry_var as Dictionary
			clean_styles[str(k)] = {
				"safe": _read_int(entry, "safe", 0),
				"spicy": _read_int(entry, "spicy", 0),
			}
	var payload: Dictionary = {
		"version": 1,
		"scene_path": target_scene,
		"player_x": float(target_pos.x),
		"player_y": float(target_pos.y),
		"player_max_hp": player_max_hp,
		"player_hp": player_hp,
		"cracked_keycards": cracked_keycards,
		"has_tape_gun": has_tape_gun,
		"has_baton": has_baton,
		"has_fixed_keycard": has_fixed_keycard,
		"has_physical_bitcoin": has_physical_bitcoin,
		"has_manager_coffee": has_manager_coffee,
		"has_coffee_thermos": has_coffee_thermos,
		"collected_items": collected_items.duplicate(),
		"story_flags": story_flags.duplicate(),
		"started_quests": started_quests.duplicate(),
		"defeated_enemies": defeated_enemies.duplicate(),
		"triggered_events": triggered_events.duplicate(),
		"bypassed_ambushes": bypassed_ambushes.duplicate(),
		"seen_tutorials": seen_tutorials.duplicate(),
		"total_safe_talks": total_safe_talks,
		"total_spicy_talks": total_spicy_talks,
		"boss_talk_style": clean_styles,
		"visited_floors": visited_floors.duplicate(),
		"selected_ending": selected_ending,
		"ending_used_usb": ending_used_usb,
	}
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("GameState.save_game: failed to open temp file %s" % tmp_path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK:
		push_warning("GameState.save_game: write error %d for %s" % [write_err, tmp_path])
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return false
	var rename_err: Error = DirAccess.rename_absolute(tmp_path, path)
	if rename_err != OK:
		push_warning("GameState.save_game: rename error %d (%s -> %s)" % [rename_err, tmp_path, path])
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return false
	return true

func load_game(path: String = SAVE_PATH, transition: bool = true) -> bool:
	var data: Dictionary = _read_save_dict(path)
	if data.is_empty():
		return false
	var scene_path: String = str(data.get("scene_path", ""))
	reset()
	player_max_hp = maxi(1, _read_int(data, "player_max_hp", 100))
	player_hp = clampi(_read_int(data, "player_hp", player_max_hp), 1, player_max_hp)
	cracked_keycards = maxi(0, _read_int(data, "cracked_keycards", 0))
	has_tape_gun = _read_bool(data, "has_tape_gun", false)
	has_baton = _read_bool(data, "has_baton", false)
	has_fixed_keycard = _read_bool(data, "has_fixed_keycard", false)
	has_physical_bitcoin = _read_bool(data, "has_physical_bitcoin", false)
	has_manager_coffee = _read_bool(data, "has_manager_coffee", false)
	has_coffee_thermos = _read_bool(data, "has_coffee_thermos", false)
	collected_items = _to_string_array(data.get("collected_items", []))
	story_flags = _to_string_array(data.get("story_flags", []))
	started_quests = _to_string_array(data.get("started_quests", []))
	defeated_enemies = _to_string_array(data.get("defeated_enemies", []))
	triggered_events = _to_string_array(data.get("triggered_events", []))
	bypassed_ambushes = _to_string_array(data.get("bypassed_ambushes", []))
	seen_tutorials = _to_string_array(data.get("seen_tutorials", []))
	total_safe_talks = maxi(0, _read_int(data, "total_safe_talks", 0))
	total_spicy_talks = maxi(0, _read_int(data, "total_spicy_talks", 0))
	var raw_styles: Variant = data.get("boss_talk_style", {})
	if typeof(raw_styles) == TYPE_DICTIONARY:
		var styles_dict: Dictionary = raw_styles as Dictionary
		for k: Variant in styles_dict:
			var entry_var: Variant = styles_dict[k]
			if typeof(entry_var) == TYPE_DICTIONARY:
				var entry: Dictionary = entry_var as Dictionary
				boss_talk_style[str(k)] = {
					"safe": maxi(0, _read_int(entry, "safe", 0)),
					"spicy": maxi(0, _read_int(entry, "spicy", 0)),
				}
	if not boss_talk_style.is_empty():
		var recomputed_safe: int = 0
		var recomputed_spicy: int = 0
		for boss_id: Variant in boss_talk_style:
			var style_entry: Dictionary = boss_talk_style[boss_id] as Dictionary
			recomputed_safe += int(style_entry["safe"])
			recomputed_spicy += int(style_entry["spicy"])
		total_safe_talks = recomputed_safe
		total_spicy_talks = recomputed_spicy
	visited_floors = _to_string_array(data.get("visited_floors", []))
	var ending_raw: Variant = data.get("selected_ending", "")
	selected_ending = str(ending_raw) if typeof(ending_raw) == TYPE_STRING else ""
	ending_used_usb = _read_bool(data, "ending_used_usb", false)
	return_scene_path = scene_path
	var has_coords: bool = data.has("player_x") and data.has("player_y") and _is_numeric_variant(data["player_x"]) and _is_numeric_variant(data["player_y"])
	if has_coords:
		var px: float = float(data["player_x"])
		var py: float = float(data["player_y"])
		var pos := Vector2(px, py)
		if is_finite(px) and is_finite(py) and pos != Vector2.ZERO:
			return_position = pos
			has_return_position = true
		else:
			return_position = Vector2.ZERO
			has_return_position = false
	else:
		return_position = Vector2.ZERO
		has_return_position = false
	if transition:
		change_room(scene_path, "default")
	return true

func delete_save(path: String = SAVE_PATH) -> void:
	if path != "" and FileAccess.file_exists(path):
		var err: Error = DirAccess.remove_absolute(path)
		if err != OK:
			push_warning("GameState.delete_save: failed to remove %s (%d)" % [path, err])

# --- Item info: one place for every item's name and icon ---
# Drop a PNG at the icon path and every pickup/drop of that type uses it automatically.
const ITEM_INFO: Dictionary = {
	"keycard": {"name": "Cracked Keycard", "icon": "res://assets/keycard 32.png"},
	"fixed_keycard": {"name": "Repaired CEO Keycard", "icon": "res://assets/taped keycard 32.png"},
	"tape_gun": {"name": "Heavy-Duty Tape Gun", "icon": "res://assets/tape gun 32.png"},
	"baton": {"name": "Security Baton", "icon": "res://assets/Baton 16.png"},
	"physical_bitcoin": {"name": "BitCoin", "icon": "res://assets/Bitcoin 32.png"},
	"manager_coffee": {"name": "Manager's Coffee", "icon": "res://assets/Coffee 32.png"},
	"coffee_thermos": {"name": "Breakroom Thermos", "icon": "res://assets/sprites/coffee_mug.png"},
	"security_keycard": {"name": "Security Keycard", "icon": ""},
	"manager_access": {"name": "Manager's Office Clearance", "icon": ""},
	"pickaxe": {"name": "Spare Pickaxe", "icon": ""},
}

func get_item_name(item_type: String) -> String:
	return ITEM_INFO.get(item_type, {}).get("name", item_type.capitalize())

func get_item_icon(item_type: String) -> Texture2D:
	var path: String = ITEM_INFO.get(item_type, {}).get("icon", "")
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return null

@onready var transition_ui: Control = $TransitionLayer/UIRoot
@onready var fade_rect: ColorRect = $TransitionLayer/UIRoot/FadeRect
@onready var stair_label: Label = $TransitionLayer/UIRoot/StairLabel
@onready var overworld_hud: Control = $OverworldLayer/OverworldHUD
@onready var hud_hp_label: Label = $OverworldLayer/OverworldHUD/VBox/HPLabel
@onready var hud_hp_bar: ProgressBar = get_node_or_null("OverworldLayer/OverworldHUD/VBox/HPBar")
@onready var hud_items_label: Label = $OverworldLayer/OverworldHUD/VBox/ItemsLabel
@onready var hud_icon_row: HBoxContainer = get_node_or_null("OverworldLayer/OverworldHUD/VBox/IconRow")
@onready var quest_hud: Control = get_node_or_null("OverworldLayer/QuestHUD")
@onready var quest_label: Label = get_node_or_null("OverworldLayer/QuestHUD/VBox/QuestLabel")
@onready var pause_menu: ColorRect = $OverworldLayer/PauseMenu
@onready var pause_center: Control = get_node_or_null("OverworldLayer/PauseMenu/Center")
@onready var pause_resume: Button = $OverworldLayer/PauseMenu/Center/Panel/VBox/ResumeButton
@onready var inbox_button: Button = get_node_or_null("OverworldLayer/PauseMenu/Center/Panel/VBox/InboxButton")
@onready var inbox_panel: ColorRect = get_node_or_null("OverworldLayer/PauseMenu/InboxPanel")
@onready var inbox_title: Label = get_node_or_null("OverworldLayer/PauseMenu/InboxPanel/Center/Panel/VBox/Header/InboxTitle")
@onready var inbox_back_btn: Button = get_node_or_null("OverworldLayer/PauseMenu/InboxPanel/Center/Panel/VBox/Header/InboxBackButton")
@onready var inbox_scroll: ScrollContainer = get_node_or_null("OverworldLayer/PauseMenu/InboxPanel/Center/Panel/VBox/InboxScroll")
@onready var inbox_list: VBoxContainer = get_node_or_null("OverworldLayer/PauseMenu/InboxPanel/Center/Panel/VBox/InboxScroll/InboxList")
@onready var pause_volume: HSlider = $OverworldLayer/PauseMenu/Center/Panel/VBox/VolumeRow/VolumeSlider
@onready var pause_volume_pct: Label = get_node_or_null("OverworldLayer/PauseMenu/Center/Panel/VBox/VolumeRow/VolumePct")
@onready var pause_sfx_volume: HSlider = $OverworldLayer/PauseMenu/Center/Panel/VBox/SFXRow/SFXSlider
@onready var pause_sfx_pct: Label = get_node_or_null("OverworldLayer/PauseMenu/Center/Panel/VBox/SFXRow/SFXPct")
@onready var pause_fullscreen: CheckButton = $OverworldLayer/PauseMenu/Center/Panel/VBox/FullscreenCheck
@onready var pause_menu_btn: Button = $OverworldLayer/PauseMenu/Center/Panel/VBox/MenuButton
@onready var bgm_player: AudioStreamPlayer = get_node_or_null("BGMPlayer")
@onready var sfx_player: AudioStreamPlayer = get_node_or_null("SFXPlayer")

const SETTINGS_PATH := "user://settings.cfg"
var music_volume: float = 100.0
var sfx_volume: float = 100.0
var is_fullscreen: bool = false

const BGM_MENU := "res://assets/audio/Eric Skiff - Underclocked (Main Menu).mp3"
const BGM_LOBBY := "res://assets/audio/A Lonely Cherry Tree (Lobby room music).mp3"
const BGM_CUBICLES := "res://assets/audio/Monplaisir - Soundtrack (Cubicle room).mp3"
const BGM_CEO := "res://assets/audio/Jorge Hernandez - Chopsticks (CEO room office).mp3"

@export_group("Audio Placeholders")
@export var overworld_bgm: AudioStream
@export var battle_flash_sfx: AudioStream
@export var pickup_sfx: AudioStream

var is_transitioning: bool = false
var in_cutscene: bool = false
var _transition_id: int = 0
var _active_transition_tweens: Array[Tween] = []
var _active_shutter_nodes: Array[Node] = []
var _saved_focus: Control = null
var _quit_armed: bool = false
var _quitting: bool = false
var _last_sfx_preview_ms: int = 0
var _last_ui_sfx_ms: int = 0
var _ui_sfx_suppress_until_ms: int = 0
var _battle_music_ducked: bool = false
var _battle_music_base_db: float = 0.0
var _last_hud_icons: Array[String] = []
var _current_bgm_path: String = ""
var _last_bgm_scene: String = ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cache: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bind_wasd_and_arrows()
	load_settings()
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)
	if battle_flash_sfx == null and ResourceLoader.exists("res://assets/audio/sfx/SFX_RetroSinglev4.wav"):
		battle_flash_sfx = load("res://assets/audio/sfx/SFX_RetroSinglev4.wav") as AudioStream
	if pickup_sfx == null and ResourceLoader.exists("res://assets/audio/sfx/SFX_RetroSinglev3.wav"):
		pickup_sfx = load("res://assets/audio/sfx/SFX_RetroSinglev3.wav") as AudioStream
	touch_controls = TouchControlsScript.new()
	touch_controls.name = "TouchControls"
	add_child(touch_controls)
	pause_resume.pressed.connect(func(): _set_paused(false))
	if inbox_button:
		inbox_button.pressed.connect(_open_inbox)
		wire_ui_sfx(inbox_button)
	if inbox_back_btn:
		inbox_back_btn.pressed.connect(_close_inbox)
		wire_ui_sfx(inbox_back_btn)
	_update_inbox_button()
	pause_volume.value_changed.connect(set_music_volume)
	pause_sfx_volume.value_changed.connect(func(v: float): set_sfx_volume(v, true))
	pause_fullscreen.toggled.connect(set_fullscreen)
	pause_menu_btn.pressed.connect(_on_quit_to_menu)
	wire_ui_sfx(pause_resume)
	wire_ui_sfx(pause_fullscreen)
	wire_ui_sfx(pause_menu_btn, false)
	_update_volume_labels()
	_sync_scene_bgm()

func suppress_ui_sfx_for(ms: int = 90) -> void:
	_ui_sfx_suppress_until_ms = maxi(_ui_sfx_suppress_until_ms, Time.get_ticks_msec() + ms)

func wire_ui_sfx(btn: BaseButton, include_press: bool = true) -> void:
	if btn == null:
		return
	var play_hover := func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		var now: int = Time.get_ticks_msec()
		if now < _ui_sfx_suppress_until_ms or now - _last_ui_sfx_ms < 60:
			return
		_last_ui_sfx_ms = now
		play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -15.0, 1.0)
	btn.mouse_entered.connect(play_hover)
	btn.focus_entered.connect(play_hover)
	if include_press:
		btn.pressed.connect(func() -> void:
			if not is_instance_valid(btn) or btn.disabled:
				return
			play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -9.0, 1.0)
		)

func stop_bgm() -> void:
	_current_bgm_path = ""
	if bgm_player:
		bgm_player.stop()

func _bgm_path_for_scene(scene_path: String) -> String:
	if "MainMenu.tscn" in scene_path or "IntroCutscene.tscn" in scene_path or "Credits.tscn" in scene_path or "EndingChoice.tscn" in scene_path:
		return BGM_MENU
	if "Outside.tscn" in scene_path or "Lobby.tscn" in scene_path or "LegacyServerRoom.tscn" in scene_path:
		return BGM_LOBBY
	if "Mailroom.tscn" in scene_path or "Office_Cubicles.tscn" in scene_path or "FUND_office.tscn" in scene_path or "ManagerRoom.tscn" in scene_path or "TestRoom.tscn" in scene_path:
		return BGM_CUBICLES
	if "AbandonedBoardroom.tscn" in scene_path or "CEORoom.tscn" in scene_path or "StakeholderRoom.tscn" in scene_path:
		return BGM_CEO
	return ""

func _sync_scene_bgm() -> void:
	if is_transitioning:
		return
	var scene := get_tree().current_scene
	var scene_path: String = scene.scene_file_path if scene else ""
	if scene_path == "" or scene_path == _last_bgm_scene:
		return
	_last_bgm_scene = scene_path
	mark_floor_visited(scene_path)
	var target_path: String = _bgm_path_for_scene(scene_path)
	if target_path == "":
		stop_bgm()
		return
	if target_path == _current_bgm_path and bgm_player and bgm_player.playing:
		return
	_play_bgm_path(target_path)

func _play_bgm_path(path: String) -> void:
	if not bgm_player:
		return
	var stream: AudioStream = null
	if path != "" and ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	if stream == null:
		stream = overworld_bgm
	if stream == null:
		return
	if stream is AudioStreamMP3:
		stream.loop = true
	_current_bgm_path = path
	bgm_player.volume_db = -8.0 if pause_menu.visible else 0.0
	bgm_player.stream = stream
	bgm_player.play()

func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.pitch_scale = pitch
			p.play()
			return
	if sfx_player:
		sfx_player.stream = stream
		sfx_player.volume_db = volume_db
		sfx_player.pitch_scale = pitch
		sfx_player.play()

func play_sfx_path(path: String, volume_db: float = -3.0, pitch: float = 1.0) -> void:
	if path == "":
		return
	var stream: AudioStream = _sfx_cache.get(path, null)
	if stream == null and ResourceLoader.exists(path):
		stream = load(path) as AudioStream
		_sfx_cache[path] = stream
	play_sfx(stream, volume_db, pitch)

func _is_in_overworld_room() -> bool:
	var scene := get_tree().current_scene
	return scene != null and "/Rooms/" in scene.scene_file_path

func _process(_delta: float) -> void:
	_sync_scene_bgm()
	var show_hud: bool = _is_in_overworld_room() and not is_transitioning and not pause_menu.visible
	overworld_hud.visible = show_hud
	if quest_hud:
		quest_hud.visible = show_hud
	if not show_hud:
		return
	hud_hp_label.text = "HP: %d/%d" % [player_hp, player_max_hp]
	if hud_hp_bar:
		hud_hp_bar.max_value = player_max_hp
		hud_hp_bar.value = player_hp
	var parts: Array[String] = []
	parts.append("CEO Keycard: READY" if has_fixed_keycard else "Keycards: %d/3" % cracked_keycards)
	if "quest_bitcoin" in started_quests and not has_physical_bitcoin: parts.append("Pickaxe")
	if has_physical_bitcoin: parts.append("BitCoin")
	if has_tape_gun: parts.append("Tape Gun")
	if has_manager_coffee: parts.append("Coffee")
	if has_coffee_thermos: parts.append("Thermos")
	if has_baton: parts.append("Baton")
	hud_items_label.text = " | ".join(parts)
	_sync_hud_icons()
	if quest_label:
		quest_label.text = _compute_current_objective()

# Objectives only nudge: the actual "where / what" comes from talking to people.
func _compute_current_objective() -> String:
	var scene := get_tree().current_scene
	var scene_path: String = scene.scene_file_path if scene else ""
	if "StakeholderRoom.tscn" in scene_path:
		if "stakeholder" in defeated_enemies:
			return "The Stakeholder is dismissed."
		return "Attend the Q5 Board Review."
	if "Outside.tscn" in scene_path:
		if not ("security_guard" in defeated_enemies):
			return "Get back into B.A.S.I.C. Tower."
		if not ("security_guard_drop_0" in collected_items):
			return "Carl dropped his baton by the door!"
		return "The way in is clear."
	if has_fixed_keycard and not ("ceo" in defeated_enemies):
		if "CEORoom.tscn" in scene_path:
			if has_event("ceo_cardboard_reveal"):
				return "Confront the real C.E.O.!"
			return "Find out who's really running B.A.S.I.C."
		if "AbandonedBoardroom.tscn" in scene_path:
			return "Head up to Floor 30 - Executive Suite."
		if "LegacyServerRoom.tscn" in scene_path:
			return "Talk to Maya or take the stairs up to Floor 29."
		return "Take the C.E.O. stairs (east side of Floor 15) to Fl 22."
	if "Mailroom.tscn" in scene_path:
		if not ("intern" in defeated_enemies):
			return "Talk to Toby or head up to Floor 15."
		return "Head up to Floor 15 or back down to the Lobby."
	if "LegacyServerRoom.tscn" in scene_path:
		return "Talk to Maya or take the stairs up to Floor 29."
	if "AbandonedBoardroom.tscn" in scene_path:
		return "Look around the Boardroom, then head up to Floor 30."
	if "Lobby.tscn" in scene_path:
		if "quest_bitcoin" in started_quests and not has_physical_bitcoin:
			if has_flag("lobby_bitcoin_rock"):
				return "Pick up the BitCoin on the Lobby floor!"
			return "Crack open the BitCoin display case in the Lobby!"
		if not ("Janitor" in defeated_enemies) and not has_event("janitor_ambush"):
			return "Find a way up to Floor 15."
		if "intern" in defeated_enemies:
			return "Head back up the stairs to Floor 15."
		return "The Janitor's not budging. Try the stairs."
	if not ("intern" in defeated_enemies):
		return "Look around Floor 15."
	var goals: Array[String] = []
	if "FUND_office.tscn" in scene_path and not ("accountant" in defeated_enemies):
		goals.append("- Confront Finance Guy.")
	if "quest_bitcoin" in started_quests and not has_physical_bitcoin:
		if has_flag("lobby_bitcoin_rock"):
			goals.append("- Pick up the BitCoin on the Lobby floor!")
		else:
			goals.append("- Crack the display case in the Lobby.")
	if not ("manager" in defeated_enemies):
		if has_flag("manager_coffee_delivered"):
			goals.append("- Talk to the Manager in M.G.M.T.")
		elif has_manager_coffee:
			goals.append("- Bring the oat latte to M.G.M.T.")
		elif has_flag("coffee_station_dispensed") and not ("coffee_station_drop_0" in collected_items):
			goals.append("- Pick up the latte by the Coffee Machine!")
		elif has_flag("manager_latte_hint") or has_flag("manager_yelled") or has_flag("coffee_rumor_heard"):
			goals.append("- Get an oat latte from the breakroom Coffee Machine.")
	if "accountant" in defeated_enemies:
		var need_tape: bool = not ("accountant_drop_0" in collected_items) and not has_tape_gun
		var need_kc: bool = not ("accountant_drop_1" in collected_items)
		if need_tape and need_kc:
			goals.append("- Grab Tape Gun & Keycard in F.U.N.D.")
		elif need_tape:
			goals.append("- Grab the Tape Gun in F.U.N.D.")
		elif need_kc:
			goals.append("- Grab the Keycard in F.U.N.D.")
	if "manager" in defeated_enemies and not ("manager_drop_0" in collected_items):
		goals.append("- Grab the Keycard in M.G.M.T.")
	if cracked_keycards >= 3 and not has_tape_gun:
		goals.append("- Keycard 3/3 (need Tape Gun from F.U.N.D.!)")
	elif cracked_keycards > 0 and cracked_keycards < 3:
		goals.append("- Keycard pieces: %d/3" % cracked_keycards)
	if goals.is_empty():
		return "Talk to people on Floor 15."
	if goals.size() > 2:
		return "\n".join([goals[0], goals[1]])
	return "\n".join(goals)

func _sync_hud_icons() -> void:
	if not hud_icon_row:
		return
	var icons: Array[String] = []
	if has_fixed_keycard:
		icons.append("fixed_keycard")
	elif cracked_keycards > 0:
		icons.append("keycard")
	if has_physical_bitcoin:
		icons.append("physical_bitcoin")
	if has_tape_gun:
		icons.append("tape_gun")
	if has_manager_coffee:
		icons.append("manager_coffee")
	if has_coffee_thermos:
		icons.append("coffee_thermos")
	if has_baton:
		icons.append("baton")
	if icons == _last_hud_icons:
		return
	_last_hud_icons = icons.duplicate()
	for child in hud_icon_row.get_children():
		child.queue_free()
	hud_icon_row.visible = not icons.is_empty()
	for item_id in icons:
		var tex: Texture2D = get_item_icon(item_id)
		if not tex:
			continue
		var rect := TextureRect.new()
		rect.texture = tex
		rect.custom_minimum_size = Vector2(22, 22)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_icon_row.add_child(rect)

func _can_pause_current_scene() -> bool:
	if _is_in_overworld_room():
		return true
	var scene := get_tree().current_scene
	return scene != null and "BossBattle.tscn" in scene.scene_file_path

func _unhandled_input(event: InputEvent) -> void:
	if inbox_panel and inbox_panel.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_inbox()
			return
		if inbox_scroll and event.is_action_pressed("ui_down"):
			var max_scroll: int = int(inbox_scroll.get_v_scroll_bar().max_value)
			inbox_scroll.scroll_vertical = clampi(inbox_scroll.scroll_vertical + 72, 0, max_scroll)
			get_viewport().set_input_as_handled()
			return
		if inbox_scroll and event.is_action_pressed("ui_up"):
			var max_scroll: int = int(inbox_scroll.get_v_scroll_bar().max_value)
			inbox_scroll.scroll_vertical = clampi(inbox_scroll.scroll_vertical - 72, 0, max_scroll)
			get_viewport().set_input_as_handled()
			return
		return
	if event.is_action_pressed("ui_cancel") and _can_pause_current_scene() and not is_transitioning and not in_cutscene:
		if fade_rect and fade_rect.color.a > 0.01:
			return
		if not pause_menu.visible and (DialogueBox.is_choosing or DialogueBox.is_popup_active):
			return
		var scene := get_tree().current_scene
		if not pause_menu.visible and scene != null and "BossBattle.tscn" in scene.scene_file_path:
			if scene.get("outcome_played") == true or scene.get("battle_over") == true:
				return
			var talk_menu = scene.get("talk_choice_menu")
			if talk_menu != null and talk_menu.visible:
				return
		get_viewport().set_input_as_handled()
		_set_paused(not pause_menu.visible)

func _update_inbox_button() -> void:
	if inbox_button:
		inbox_button.text = "INBOX (%d/%d)" % [get_unlocked_memo_count(), MEMO_ORDER.size()]

func _make_inbox_card_style(unlocked: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.content_margin_left = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_right = 12.0
	sb.content_margin_bottom = 8.0
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	if unlocked:
		sb.bg_color = Color(0.08, 0.095, 0.135, 0.96)
		sb.border_color = Color(0.55, 0.48, 0.28, 0.9)
	else:
		sb.bg_color = Color(0.06, 0.07, 0.095, 0.88)
		sb.border_color = Color(0.24, 0.28, 0.36, 0.72)
	return sb

func _open_inbox() -> void:
	if inbox_panel == null or inbox_list == null:
		return
	var unlocked_count: int = get_unlocked_memo_count()
	if inbox_title:
		inbox_title.text = "INBOX (%d/%d)" % [unlocked_count, MEMO_ORDER.size()]
	for child: Node in inbox_list.get_children():
		inbox_list.remove_child(child)
		child.queue_free()
	for i: int in range(MEMO_ORDER.size()):
		var memo_id: String = MEMO_ORDER[i]
		var unlocked: bool = has_memo(memo_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_inbox_card_style(unlocked))
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 4)
		card.add_child(vbox)
		if unlocked:
			var memo: Dictionary = MEMO_DATA.get(memo_id, {}) as Dictionary
			var title_lbl := Label.new()
			title_lbl.text = "%d. %s" % [i + 1, str(memo.get("title", memo_id))]
			title_lbl.add_theme_font_override("font", PIX_FONT)
			title_lbl.add_theme_font_size_override("font_size", 15)
			title_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.38, 1))
			title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(title_lbl)

			var meta_lbl := Label.new()
			meta_lbl.text = str(memo.get("meta", ""))
			meta_lbl.add_theme_font_override("font", PIX_FONT)
			meta_lbl.add_theme_font_size_override("font_size", 12)
			meta_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.92, 0.95))
			meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(meta_lbl)

			var body_lbl := Label.new()
			body_lbl.text = str(memo.get("body", ""))
			body_lbl.add_theme_font_override("font", PIX_FONT)
			body_lbl.add_theme_font_size_override("font_size", 13)
			body_lbl.add_theme_color_override("font_color", Color(0.93, 0.95, 0.98, 1))
			body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vbox.add_child(body_lbl)
		else:
			var locked_lbl := Label.new()
			locked_lbl.text = "%d. [LOCKED] ???" % (i + 1)
			locked_lbl.add_theme_font_override("font", PIX_FONT)
			locked_lbl.add_theme_font_size_override("font_size", 14)
			locked_lbl.add_theme_color_override("font_color", Color(0.55, 0.6, 0.68, 0.9))
			vbox.add_child(locked_lbl)
		inbox_list.add_child(card)
	if pause_center:
		pause_center.visible = false
	inbox_panel.visible = true
	if inbox_scroll:
		inbox_scroll.scroll_vertical = 0
	if inbox_back_btn:
		suppress_ui_sfx_for(90)
		inbox_back_btn.grab_focus()

func _close_inbox() -> void:
	if inbox_panel:
		inbox_panel.visible = false
	if pause_center:
		pause_center.visible = true
	_update_inbox_button()
	if pause_menu.visible and inbox_button:
		suppress_ui_sfx_for(90)
		inbox_button.grab_focus()

func sync_fullscreen_from_display() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		is_fullscreen = true
	elif mode == DisplayServer.WINDOW_MODE_WINDOWED:
		is_fullscreen = false

func _update_volume_labels() -> void:
	if pause_volume_pct:
		pause_volume_pct.text = "%d%%" % roundi(music_volume)
	if pause_sfx_pct:
		pause_sfx_pct.text = "%d%%" % roundi(sfx_volume)

func _set_paused(paused: bool) -> void:
	var prev_paused: bool = pause_menu.visible
	if paused and not prev_paused:
		_saved_focus = get_viewport().gui_get_focus_owner()
	if inbox_panel:
		inbox_panel.visible = false
	if pause_center:
		pause_center.visible = true
	pause_menu.visible = paused
	get_tree().paused = paused
	if bgm_player:
		bgm_player.volume_db = -8.0 if paused else 0.0
	var scene := get_tree().current_scene
	if scene != null and "BossBattle.tscn" in scene.scene_file_path:
		var battle_music = scene.get("music_player")
		if battle_music is AudioStreamPlayer:
			if paused:
				if not _battle_music_ducked:
					_battle_music_base_db = battle_music.volume_db
					_battle_music_ducked = true
				battle_music.volume_db = _battle_music_base_db - 8.0
			elif _battle_music_ducked:
				battle_music.volume_db = _battle_music_base_db
				_battle_music_ducked = false
	elif not paused:
		_battle_music_ducked = false
	if paused:
		sync_fullscreen_from_display()
		_update_inbox_button()
		pause_volume.set_value_no_signal(music_volume)
		pause_sfx_volume.set_value_no_signal(sfx_volume)
		pause_fullscreen.set_pressed_no_signal(is_fullscreen)
		_update_volume_labels()
		suppress_ui_sfx_for(90)
		pause_resume.grab_focus()
	else:
		_quit_armed = false
		if pause_menu_btn:
			pause_menu_btn.text = "Quit to Menu"
		if prev_paused:
			if is_instance_valid(_saved_focus) and _saved_focus.is_inside_tree() and _saved_focus.is_visible_in_tree():
				suppress_ui_sfx_for(90)
				_saved_focus.grab_focus()
			_saved_focus = null

func _apply_bus_volume(bus_name: String, val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		idx = 0
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(val / 100.0, 0.0001)))
	AudioServer.set_bus_mute(idx, val <= 0.0)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		music_volume = clampf(float(cfg.get_value("audio", "music_volume", 100.0)), 0.0, 100.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 100.0)), 0.0, 100.0)
		is_fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	_apply_bus_volume("Music", music_volume)
	_apply_bus_volume("SFX", sfx_volume)
	if not OS.has_feature("web"):
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if is_fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("display", "fullscreen", is_fullscreen)
	var err: Error = cfg.save(SETTINGS_PATH)
	if err != OK:
		push_warning("GameState.save_settings: failed to save %s (%d)" % [SETTINGS_PATH, err])

func set_music_volume(val: float) -> void:
	music_volume = clampf(val, 0.0, 100.0)
	_apply_bus_volume("Music", music_volume)
	_update_volume_labels()
	save_settings()

func set_sfx_volume(val: float, preview: bool = false) -> void:
	sfx_volume = clampf(val, 0.0, 100.0)
	_apply_bus_volume("SFX", sfx_volume)
	_update_volume_labels()
	save_settings()
	if preview and sfx_volume > 0.0:
		var now_ms: int = Time.get_ticks_msec()
		if now_ms - _last_sfx_preview_ms >= 90:
			_last_sfx_preview_ms = now_ms
			play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -10.0, 1.0)

func set_fullscreen(on: bool) -> void:
	is_fullscreen = on
	if not OS.has_feature("web"):
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
	save_settings()

func _track_transition_tween(tw: Tween) -> Tween:
	_active_transition_tweens.append(tw)
	return tw

func _release_transition_tween(tw: Tween) -> void:
	_active_transition_tweens.erase(tw)

func _on_quit_to_menu() -> void:
	if _quitting:
		return
	if not _quit_armed:
		_quit_armed = true
		play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -11.0, 0.78)
		if pause_menu_btn:
			pause_menu_btn.text = "Confirm Quit?"
		if pause_resume:
			suppress_ui_sfx_for(90)
			pause_resume.grab_focus()
		return
	_quitting = true
	_quit_armed = false
	play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -9.0, 1.0)
	if pause_menu_btn:
		pause_menu_btn.text = "Quit to Menu"
	_set_paused(false)
	reset()
	var err := get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	if err != OK:
		push_error("GameState: failed to load MainMenu.tscn (%d)" % err)
		_quitting = false

# Wipe all progress for a fresh run (called by the main menu's Start button)
func reset() -> void:
	if touch_controls and touch_controls.has_method("release_all_inputs"):
		touch_controls.release_all_inputs()
	_transition_id += 1
	for tw in _active_transition_tweens:
		if is_instance_valid(tw):
			tw.kill()
	_active_transition_tweens.clear()
	for node in _active_shutter_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_active_shutter_nodes.clear()
	player_max_hp = 100
	player_hp = player_max_hp
	_last_bgm_scene = ""
	_last_hud_icons.clear()
	next_spawn_id = "default"
	return_scene_path = ""
	cracked_keycards = 0
	has_tape_gun = false
	has_baton = false
	has_fixed_keycard = false
	has_physical_bitcoin = false
	has_manager_coffee = false
	has_coffee_thermos = false
	collected_items.clear()
	story_flags.clear()
	started_quests.clear()
	defeated_enemies.clear()
	triggered_events.clear()
	bypassed_ambushes.clear()
	seen_tutorials.clear()
	total_safe_talks = 0
	total_spicy_talks = 0
	boss_talk_style.clear()
	visited_floors.clear()
	selected_ending = ""
	ending_used_usb = false
	active_enemy = {}
	just_defeated = ""
	return_position = Vector2.ZERO
	has_return_position = false
	_saved_focus = null
	_quit_armed = false
	_quitting = false
	if pause_menu_btn:
		pause_menu_btn.text = "Quit to Menu"
	if inbox_panel:
		inbox_panel.visible = false
	if pause_center:
		pause_center.visible = true
	_update_inbox_button()
	if pause_menu:
		pause_menu.visible = false
	get_tree().paused = false
	if bgm_player:
		bgm_player.volume_db = 0.0
	is_transitioning = false
	in_cutscene = false
	_battle_music_ducked = false
	if fade_rect:
		fade_rect.color = Color(0, 0, 0, 0)
		fade_rect.visible = false
	if stair_label:
		stair_label.modulate.a = 0.0
	DialogueBox.force_close()

func collect_item(unique_id: String, item_type: String) -> String:
	if unique_id in collected_items:
		return ""
	collected_items.append(unique_id)
	play_sfx(pickup_sfx)

	var pickup_msg: String = ""
	match item_type:
		"keycard":
			cracked_keycards += 1
			pickup_msg = "Obtained Cracked Keycard (%d/3)." % cracked_keycards
		"tape_gun":
			has_tape_gun = true
			pickup_msg = "Obtained the Heavy-Duty Tape Gun!"
		"baton":
			has_baton = true
			pickup_msg = "Obtained the Security Baton!"
		"security_keycard":
			pickup_msg = "Obtained the Security Keycard!"
		"physical_bitcoin":
			has_physical_bitcoin = true
			pickup_msg = "Obtained a BitCoin!"
		"manager_access":
			pickup_msg = "Obtained Manager's Office Clearance!"
		"manager_coffee":
			has_manager_coffee = true
			pickup_msg = "Obtained the Manager's Coffee!"
		_:
			pickup_msg = "Obtained %s!" % get_item_name(item_type)

	# Auto-combine once all 3 cracked keycards + tape gun are found
	if cracked_keycards >= 3 and has_tape_gun and not has_fixed_keycard:
		has_fixed_keycard = true
		play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -6.0, 1.25)
		pickup_msg += "\nCombined 3 Cracked Keycards + Tape Gun -> Repaired CEO Keycard!"

	return pickup_msg

func change_room(scene_path: String, spawn_id: String, show_text: String = "", start_floor: int = 0, end_floor: int = 0) -> void:
	if scene_path == "":
		push_error("GameState.change_room: empty scene_path")
		return
	if is_transitioning:
		return
	var my_id := _transition_id + 1
	_transition_id = my_id
	is_transitioning = true
	next_spawn_id = spawn_id
	get_tree().paused = true
	DialogueBox.force_close()
	if my_id != _transition_id:
		return

	# Ensure overlay covers the screen and starts from transparent black
	fade_rect.visible = true
	fade_rect.color = Color(0, 0, 0, 0)

	# Fade to black
	var tween := _track_transition_tween(create_tween())
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "color:a", 1.0, 0.35)
	var has_floor_counter: bool = (end_floor > start_floor and start_floor > 0) or (end_floor < start_floor and end_floor > 0)
	if show_text != "" and not has_floor_counter:
		stair_label.text = show_text
		tween.parallel().tween_property(stair_label, "modulate:a", 1.0, 0.35)
	await tween.finished
	_release_transition_tween(tween)
	if my_id != _transition_id:
		return

	# Tick floor counter (ascending e.g. 2..15, or descending e.g. 15..8) while screen is black
	if end_floor > start_floor and start_floor > 0:
		stair_label.modulate.a = 1.0
		var total_steps: int = max(end_floor - start_floor, 1)
		for f in range(start_floor, end_floor + 1):
			stair_label.text = "FLOOR %d" % f
			if (f - start_floor) % 2 == 0:
				var frac: float = float(f - start_floor) / float(total_steps)
				play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -14.0, lerpf(0.92, 1.28, frac))
			await get_tree().create_timer(0.08, true).timeout
			if my_id != _transition_id:
				return
		await get_tree().create_timer(0.35, true).timeout
		if my_id != _transition_id:
			return
	elif end_floor < start_floor and end_floor > 0:
		stair_label.modulate.a = 1.0
		var total_steps_desc: int = max(start_floor - end_floor, 1)
		for f in range(start_floor, end_floor - 1, -1):
			stair_label.text = "FLOOR %d" % f
			if (start_floor - f) % 2 == 0:
				var frac_desc: float = float(start_floor - f) / float(total_steps_desc)
				play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -14.0, lerpf(1.22, 0.88, frac_desc))
			await get_tree().create_timer(0.08, true).timeout
			if my_id != _transition_id:
				return
		await get_tree().create_timer(0.35, true).timeout
		if my_id != _transition_id:
			return
	elif show_text != "":
		await get_tree().create_timer(1.0, true).timeout
		if my_id != _transition_id:
			return

	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("GameState.change_room failed (%d) for %s" % [err, scene_path])
		fade_rect.color = Color(0, 0, 0, 0)
		fade_rect.visible = false
		stair_label.modulate.a = 0.0
		get_tree().paused = false
		is_transitioning = false
		return
	mark_floor_visited(scene_path)
	await get_tree().process_frame
	if my_id != _transition_id:
		return

	# Fade back in
	var fade_in := _track_transition_tween(create_tween())
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.35)
	fade_in.parallel().tween_property(stair_label, "modulate:a", 0.0, 0.25)
	await fade_in.finished
	_release_transition_tween(fade_in)
	if my_id != _transition_id:
		return
	fade_rect.visible = false
	get_tree().paused = false
	is_transitioning = false

func start_battle_transition(battle_scene_path: String) -> void:
	if battle_scene_path == "":
		push_error("GameState.start_battle_transition: empty battle_scene_path")
		return
	if is_transitioning:
		return
	var my_id := _transition_id + 1
	_transition_id = my_id
	is_transitioning = true
	get_tree().paused = true
	DialogueBox.force_close()
	if my_id != _transition_id:
		return
	stop_bgm()
	_last_bgm_scene = ""
	play_sfx(battle_flash_sfx)

	# 1. Classic Pokémon-style white strobe flashes
	fade_rect.visible = true
	fade_rect.color = Color(1, 1, 1, 0)
	var flash_tween := _track_transition_tween(create_tween())
	flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for i in 3:
		flash_tween.tween_property(fade_rect, "color:a", 0.95, 0.055)
		flash_tween.tween_property(fade_rect, "color:a", 0.0, 0.055)
	await flash_tween.finished
	_release_transition_tween(flash_tween)
	if my_id != _transition_id:
		return

	# 2. Horizontal black shutter bars closing in toward the center
	var view_size: Vector2 = transition_ui.size
	if view_size == Vector2.ZERO:
		view_size = get_viewport().get_visible_rect().size
	var half_h: float = view_size.y * 0.5

	var top_bar := ColorRect.new()
	top_bar.color = Color.BLACK
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.position = Vector2.ZERO
	top_bar.size = Vector2(view_size.x, 0.0)

	var bottom_bar := ColorRect.new()
	bottom_bar.color = Color.BLACK
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_bar.position = Vector2(0.0, view_size.y)
	bottom_bar.size = Vector2(view_size.x, 0.0)

	_active_shutter_nodes.append(top_bar)
	_active_shutter_nodes.append(bottom_bar)
	transition_ui.add_child(top_bar)
	transition_ui.add_child(bottom_bar)

	var close_tween := _track_transition_tween(create_tween())
	close_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	close_tween.set_parallel(true)
	close_tween.tween_property(top_bar, "size:y", half_h + 2.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	close_tween.tween_property(bottom_bar, "position:y", half_h - 2.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	close_tween.tween_property(bottom_bar, "size:y", half_h + 2.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await close_tween.finished
	_release_transition_tween(close_tween)
	if my_id != _transition_id:
		return

	# 3. Hold solid black across scene swap, then fade into the battle
	fade_rect.color = Color(0, 0, 0, 1)
	_active_shutter_nodes.erase(top_bar)
	_active_shutter_nodes.erase(bottom_bar)
	if is_instance_valid(top_bar):
		top_bar.queue_free()
	if is_instance_valid(bottom_bar):
		bottom_bar.queue_free()

	var err := get_tree().change_scene_to_file(battle_scene_path)
	if err != OK:
		push_error("GameState.start_battle_transition failed (%d) for %s" % [err, battle_scene_path])
		fade_rect.color = Color(0, 0, 0, 0)
		fade_rect.visible = false
		get_tree().paused = false
		is_transitioning = false
		return
	await get_tree().process_frame
	if my_id != _transition_id:
		return

	var fade_in := _track_transition_tween(create_tween())
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.25)
	await fade_in.finished
	_release_transition_tween(fade_in)
	if my_id != _transition_id:
		return
	fade_rect.visible = false
	get_tree().paused = false
	is_transitioning = false

# WASD and the arrow keys do the same thing everywhere: walking, dodging and menus.
func _bind_wasd_and_arrows() -> void:
	var pairs := {
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"up": [KEY_W, KEY_UP],
		"down": [KEY_S, KEY_DOWN],
	}
	for dir: String in pairs:
		for action: String in ["move_" + dir, "ui_" + dir]:
			if not InputMap.has_action(action):
				continue
			for key: Key in pairs[dir]:
				var already := false
				for ev in InputMap.action_get_events(action):
					if ev is InputEventKey and (ev.physical_keycode == key or ev.keycode == key):
						already = true
				if not already:
					var k := InputEventKey.new()
					k.physical_keycode = key
					InputMap.action_add_event(action, k)
	if InputMap.has_action("interact"):
		for key: Key in [KEY_ENTER, KEY_KP_ENTER]:
			var already := false
			for ev in InputMap.action_get_events("interact"):
				if ev is InputEventKey and (ev.physical_keycode == key or ev.keycode == key):
					already = true
			if not already:
				var k := InputEventKey.new()
				k.physical_keycode = key
				InputMap.action_add_event("interact", k)
