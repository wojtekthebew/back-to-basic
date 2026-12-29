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
@onready var pause_resume: Button = $OverworldLayer/PauseMenu/Center/Panel/VBox/ResumeButton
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
	pause_resume.pressed.connect(func(): _set_paused(false))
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
	if "MainMenu.tscn" in scene_path or "IntroCutscene.tscn" in scene_path or "Credits.tscn" in scene_path:
		return BGM_MENU
	if "Outside.tscn" in scene_path or "Lobby.tscn" in scene_path:
		return BGM_LOBBY
	if "Office_Cubicles.tscn" in scene_path or "FUND_office.tscn" in scene_path or "ManagerRoom.tscn" in scene_path or "TestRoom.tscn" in scene_path:
		return BGM_CUBICLES
	if "CEORoom.tscn" in scene_path:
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
		return "Head to the C.E.O. stairs (east side of Floor 15)."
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
	if event.is_action_pressed("ui_cancel") and _can_pause_current_scene() and not is_transitioning and not in_cutscene:
		if fade_rect and fade_rect.color.a > 0.01:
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
	cfg.save(SETTINGS_PATH)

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
	_transition_id += 1
	for tw in _active_transition_tweens:
		if is_instance_valid(tw):
			tw.kill()
	_active_transition_tweens.clear()
	for node in _active_shutter_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_active_shutter_nodes.clear()
	player_hp = player_max_hp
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
	active_enemy = {}
	just_defeated = ""
	return_position = Vector2.ZERO
	has_return_position = false
	_saved_focus = null
	_quit_armed = false
	_quitting = false
	if pause_menu_btn:
		pause_menu_btn.text = "Quit to Menu"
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
	if show_text != "" and end_floor <= start_floor:
		stair_label.text = show_text
		tween.parallel().tween_property(stair_label, "modulate:a", 1.0, 0.35)
	await tween.finished
	_release_transition_tween(tween)
	if my_id != _transition_id:
		return

	# Tick floor counter (e.g., 2..15 or 16..30) while screen is black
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
