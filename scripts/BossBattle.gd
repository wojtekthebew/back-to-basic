# res://scripts/BossBattle.gd
extends Control

const BossAttacks = preload("res://scripts/BossAttacks.gd")
const BossPresentation = preload("res://scripts/BossPresentation.gd")
const FX = preload("res://scripts/BossFX.gd")

# --- UI & View References ---
@onready var player_hp_label: Label = $HUD/PlayerBox/PlayerHPLabel
@onready var player_hp_bar: ProgressBar = $HUD/PlayerBox/PlayerHPBar
@onready var enemy_hp_label: Label = $HUD/EnemyBox/EnemyHPLabel
@onready var enemy_hp_bar: ProgressBar = $HUD/EnemyBox/EnemyHPBar

@onready var undertale_view: Control = $UndertaleView
@onready var left_side_status: Label = get_node_or_null("UndertaleView/LeftSidePanel/VBox/StatusLabel")
@onready var right_side_title: Label = get_node_or_null("UndertaleView/RightSidePanel/VBox/Title")
@onready var right_side_prop: Label = get_node_or_null("UndertaleView/RightSidePanel/VBox/PropLabel")
@onready var enemy_top_sprite: TextureRect = $UndertaleView/EnemyTopSprite
@onready var banter_bubble: PanelContainer = $UndertaleView/BanterBubble
@onready var banter_label: RichTextLabel = $UndertaleView/BanterBubble/BanterLabel
@onready var dodge_box: Panel = $UndertaleView/DodgeBox
@onready var soul_player: CharacterBody2D = $UndertaleView/SoulPlayer
@onready var box_bullets: Node2D = $UndertaleView/BoxBullets
@onready var bullet_container: Node2D = $UndertaleView/BoxBullets
@onready var arena_bullets: Node2D = $UndertaleView/ArenaBullets

@onready var attack_menu: HBoxContainer = $AttackMenu
@onready var slap_button: Button = $AttackMenu/SlapButton
@onready var talk_button: Button = $AttackMenu/TalkButton
@onready var slap_meter_box: Control = get_node_or_null("SlapMeterBox")
@onready var slap_meter_label: Label = get_node_or_null("SlapMeterBox/SlapMeterLabel")
@onready var slap_meter_bar: ProgressBar = get_node_or_null("SlapMeterBox/SlapMeterBar")
@onready var talk_choice_menu: Control = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu")
@onready var safe_talk_button: Button = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/SafeTalkButton")
@onready var spicy_talk_button: Button = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/SpicyTalkButton")
@onready var box_tip_label: RichTextLabel = get_node_or_null("UndertaleView/DodgeBox/BoxTipLabel")

@onready var pokemon_view: Control = $PokemonView
@onready var enemy_far_sprite: TextureRect = $PokemonView/EnemyFarSprite
@onready var player_back_sprite: TextureRect = $PokemonView/PlayerBackSprite
@onready var slap_anim: AnimatedSprite2D = $PokemonView/SlapAnimSprite
@onready var music_player: AudioStreamPlayer = get_node_or_null("MusicPlayer")
@onready var sfx_player: AudioStreamPlayer = get_node_or_null("SFXPlayer")

@export_group("Audio Placeholders")
@export var default_boss_music: AudioStream
@export var slap_sfx: AudioStream
@export var hurt_sfx: AudioStream

# --- Combat State ---
var enemy_data: Dictionary
var enemy_hp: int = 60
var enemy_max_hp: int = 60
var turn_index: int = 0
var talk_index: int = 0
var debuff_applied: bool = false
var next_turn_debuffed: bool = false
var is_muted: bool = false
var failed_slap_count: int = 0
var dodged_first_slap: bool = false
var low_hp_played: bool = false
var current_phase: int = 1
var in_phase_2: bool = false
var phase_2_box_open: bool = false
var phase_2_slapped: bool = false
var maze_cleared: bool = false
var use_slap_meter: bool = false
const GRAZE_SLAP_PCT: int = 3 # slap meter gained per graze (close dodge)
var is_tutorial_fight: bool = false
var tutorial_active: bool = false
var tutorial_dodge_shown: bool = false
var tutorial_slap_shown: bool = false
var is_first_tutorial_dodge: bool = false
var slap_meter: int = 0
var spicy_talk_index: int = 0
var next_turn_speed_mult: float = -1.0
var slap_pulse_tween: Tween = null

var ctrl_z_charges: int = 1
var undo_epoch: int = 0
var janitor_undo_gag_shown: bool = false
var color_bullets: Array[Area2D] = []

var in_dodge_phase: bool = false
var invuln_timer: float = 0.0
var hits_this_turn: int = 0
var turn_hit_cap_reached: bool = false
var slap_count: int = 0
var battle_over: bool = false
var outcome_played: bool = false

var base_enemy_top_pos: Vector2
var idle_time: float = 0.0
var muted_badge: Label = null
var phase_2_touch_area: Area2D = null

# --- Mini HP bar under the dodge box + low-HP warning (so damage is obvious) ---
const BOX_HP_W: float = 180.0
var box_hp_root: Control = null
var box_hp_fill: ColorRect = null
var box_hp_ghost: ColorRect = null
var box_hp_label: Label = null
var box_hp_shown: int = -1
var low_hp_fx: Array[ColorRect] = []
var low_hp_tween: Tween = null

const ADMIN_KEYS_ENABLED: bool = true
const SOUL_SPEED: float = 180.0
const SOUL_RADIUS: float = 17.0
const SLAP_DAMAGE: int = 20
const DEFAULT_BOX_SIZE := Vector2(420.0, 260.0)
const BOX_CENTER_Y := -229.0 # Midpoint of offset_top (-359) and offset_bottom (-99)

var box_sides: Dictionary = {"left": true, "right": true, "top": true, "bottom": true}
var no_box_mode: bool = false
var box_tween: Tween = null

func _ready() -> void:
	enemy_data = GameState.active_enemy
	enemy_max_hp = enemy_data.get("max_hp", 60)
	enemy_hp = enemy_max_hp
	is_muted = enemy_data.get("requires_talk_to_damage", false)
	use_slap_meter = bool(enemy_data.get("use_slap_meter", false))
	is_tutorial_fight = bool(enemy_data.get("is_tutorial_fight", false))
	var eid: String = str(enemy_data.get("id", ""))
	tutorial_active = is_tutorial_fight and not (eid in GameState.seen_tutorials)
	base_enemy_top_pos = enemy_top_sprite.position

	var tex: Texture2D = enemy_data.get("fight_texture")
	if tex:
		enemy_top_sprite.texture = tex
		enemy_far_sprite.texture = tex

	slap_button.pressed.connect(_on_slap_pressed)
	talk_button.pressed.connect(_on_talk_pressed)
	if safe_talk_button:
		safe_talk_button.pressed.connect(_on_safe_talk_pressed)
	if spicy_talk_button:
		spicy_talk_button.pressed.connect(_on_spicy_talk_pressed)
	if slap_meter_box:
		slap_meter_box.visible = use_slap_meter
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	_update_slap_meter_ui(false)

	BossPresentation.apply_theme(self)
	BossPresentation.update_side_status(self)
	FX.setup_graze(self, soul_player) # Deltarune-style graze sparks
	_build_box_hp()
	_update_hud()
	_add_admin_hint()
	_start_boss_music()
	_run_battle_start()

func _start_boss_music() -> void:
	if not music_player:
		return
	var track: AudioStream = enemy_data.get("boss_music")
	if track == null:
		track = default_boss_music
	if track:
		music_player.stream = track
		music_player.play()

func _play_sfx(stream: AudioStream) -> void:
	if sfx_player and stream:
		sfx_player.stream = stream
		sfx_player.play()

func _update_hud() -> void:
	player_hp_label.text = "YOU HP: %d/%d" % [GameState.player_hp, GameState.player_max_hp]
	player_hp_bar.max_value = GameState.player_max_hp
	player_hp_bar.value = GameState.player_hp
	_update_box_hp()

# Small HP bar that sits right under the dodge box, where the player is looking.
func _build_box_hp() -> void:
	box_hp_root = Control.new()
	box_hp_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.z_index = 8
	undertale_view.add_child(box_hp_root)
	box_hp_label = Label.new()
	box_hp_label.add_theme_font_size_override("font_size", 14)
	box_hp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	box_hp_label.add_theme_constant_override("outline_size", 3)
	box_hp_label.position = Vector2(-74, -3)
	box_hp_label.size = Vector2(70, 20)
	box_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box_hp_root.add_child(box_hp_label)
	var bg := ColorRect.new()
	bg.size = Vector2(BOX_HP_W, 14)
	bg.color = Color(0.35, 0.05, 0.08)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(bg)
	box_hp_ghost = ColorRect.new() # white chunk that drains after a hit = "how much you just lost"
	box_hp_ghost.size = Vector2(BOX_HP_W, 14)
	box_hp_ghost.color = Color(1.0, 0.95, 0.85)
	box_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(box_hp_ghost)
	box_hp_fill = ColorRect.new()
	box_hp_fill.size = Vector2(BOX_HP_W, 14)
	box_hp_fill.color = Color(1.0, 0.84, 0.2)
	box_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(box_hp_fill)
	var frame := ReferenceRect.new()
	frame.editor_only = false
	frame.border_color = Color(1, 1, 1, 0.85)
	frame.border_width = 2.0
	frame.size = Vector2(BOX_HP_W, 14)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(frame)
	# Low-HP warning: red edges around the whole screen that pulse
	for i in range(4):
		var edge := ColorRect.new()
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		edge.color = Color(1.0, 0.05, 0.1, 0.0)
		edge.z_index = 40
		match i:
			0: edge.set_anchors_preset(Control.PRESET_TOP_WIDE); edge.offset_bottom = 26.0
			1: edge.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); edge.offset_top = -26.0
			2: edge.set_anchors_preset(Control.PRESET_LEFT_WIDE); edge.offset_right = 26.0
			3: edge.set_anchors_preset(Control.PRESET_RIGHT_WIDE); edge.offset_left = -26.0
		add_child(edge)
		low_hp_fx.append(edge)

func _update_box_hp() -> void:
	if box_hp_root == null:
		return
	var hp: int = GameState.player_hp
	var max_hp: int = maxi(GameState.player_max_hp, 1)
	var frac: float = clampf(float(hp) / max_hp, 0.0, 1.0)
	box_hp_label.text = "HP %d" % hp
	var low: bool = frac <= 0.3
	box_hp_fill.color = Color(1.0, 0.25, 0.25) if low else Color(1.0, 0.84, 0.2)
	box_hp_label.modulate = Color(1.0, 0.4, 0.4) if low else Color(1, 1, 1)
	box_hp_fill.size.x = BOX_HP_W * frac
	if box_hp_shown == -1 or hp > box_hp_shown:
		box_hp_ghost.size.x = BOX_HP_W * frac # first show or healed: no drain
	else:
		var gt := box_hp_ghost.create_tween()
		gt.tween_interval(0.35)
		gt.tween_property(box_hp_ghost, "size:x", BOX_HP_W * frac, 0.45).set_ease(Tween.EASE_OUT)
	box_hp_shown = hp
	_set_low_hp_warning(low and hp > 0)

func _set_low_hp_warning(on: bool) -> void:
	if on and low_hp_tween == null:
		low_hp_tween = create_tween().set_loops()
		for e in low_hp_fx:
			low_hp_tween.parallel().tween_property(e, "color:a", 0.45, 0.45)
		low_hp_tween.chain()
		for e in low_hp_fx:
			low_hp_tween.parallel().tween_property(e, "color:a", 0.08, 0.45)
	elif not on and low_hp_tween != null:
		low_hp_tween.kill()
		low_hp_tween = null
		for e in low_hp_fx:
			e.color.a = 0.0

func _place_box_hp() -> void:
	if box_hp_root == null:
		return
	if no_box_mode or not dodge_box.visible:
		var vp := get_viewport_rect().size
		box_hp_root.position = Vector2((vp.x - BOX_HP_W) * 0.5, vp.y - 40.0)
	else:
		box_hp_root.position = dodge_box.position + Vector2((dodge_box.size.x - BOX_HP_W) * 0.5 + 30.0, dodge_box.size.y + 10.0)

	var clamped_hp: int = max(enemy_hp, 0)
	enemy_hp_label.text = "%s HP: %d/%d" % [enemy_data.get("name", "Enemy"), clamped_hp, enemy_max_hp]
	enemy_hp_bar.max_value = enemy_max_hp
	enemy_hp_bar.value = clamped_hp

func _process(delta: float) -> void:
	if not undertale_view.visible or battle_over:
		return
	idle_time += delta
	BossPresentation.update_idle(self, idle_time)

# ==============================================================================
# 1. START -> UNDERTALE DODGE PHASE
# ==============================================================================
func _run_battle_start() -> void:
	undertale_view.visible = true
	pokemon_view.visible = false
	attack_menu.visible = false
	soul_player.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	banter_bubble.visible = false

	if enemy_data.get("intro_slide_in", false):
		enemy_top_sprite.position = base_enemy_top_pos + Vector2(0, 220)
		var slide := create_tween()
		slide.tween_property(enemy_top_sprite, "position", base_enemy_top_pos, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await slide.finished

	var intro_key: String = "intro_" + str(enemy_data.get("id", ""))
	if not (is_tutorial_fight and (intro_key in GameState.seen_tutorials)):
		var lines := _format_lines(enemy_data.get("starter_dialogue", ["Let's fight!"]))
		await DialogueBox.start_dialogue(lines)
		if is_tutorial_fight:
			GameState.seen_tutorials.append(intro_key)

	# Intern 2 fake-out: forfeits right after starter dialogue
	if enemy_data.get("forfeit_immediately", false):
		await get_tree().create_timer(0.8).timeout
		await DialogueBox.start_dialogue([
			{"speaker": enemy_data.get("name", "Intern 2"), "text": "Actually, I saw what you just did to Sarah. I'm going on lunch."}
		])
		var leave := create_tween()
		leave.tween_property(enemy_top_sprite, "position:x", base_enemy_top_pos.x + 520.0, 0.55)
		leave.parallel().tween_property(enemy_top_sprite, "modulate:a", 0.0, 0.5)
		await leave.finished
		_finish_win_cleanup()
		return

	if enemy_data.get("player_acts_first", true):
		_open_attack_menu()
	else:
		_start_enemy_turn()

func _get_active_attacks() -> Array:
	if current_phase >= 3 and not enemy_data.get("phase_3_attacks", []).is_empty():
		return enemy_data.get("phase_3_attacks", [])
	if current_phase >= 2 and not enemy_data.get("phase_2_attacks", []).is_empty():
		return enemy_data.get("phase_2_attacks", [])
	return enemy_data.get("attacks", ["horizontal_wave", "falling_objects"])

func _start_enemy_turn() -> void:
	if battle_over:
		return

	undertale_view.visible = true
	pokemon_view.visible = false
	attack_menu.visible = false
	attack_menu.modulate = Color.WHITE
	talk_button.disabled = false
	soul_player.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	hits_this_turn = 0
	turn_hit_cap_reached = false
	phase_2_slapped = false
	janitor_undo_gag_shown = false

	var active_attacks: Array = _get_active_attacks()
	var idx: int = turn_index % active_attacks.size()
	var current_attack: String = "janitor_wipe" if enemy_data.get("undodgeable", false) else str(active_attacks[idx])

	# Talk-First-Then-Attack: show attack callout before bullets spawn
	BossPresentation.update_side_status(self)
	var callout: String = _pick_turn_callout(idx, current_attack)
	if callout != "":
		await BossPresentation.show_banter_and_wait(self, callout)
	else:
		banter_bubble.visible = false

	if battle_over:
		return

	await reset_dodge_box(0.0)
	soul_player.position = box_to_view(dodge_box.size * 0.5)
	soul_player.visible = true
	in_dodge_phase = true
	turn_index += 1
	BossPresentation.update_side_status(self)

	if tutorial_active and not tutorial_dodge_shown:
		tutorial_dodge_shown = true
		is_first_tutorial_dodge = true
		_show_tutorial_note("* Move with [color=#ffd84d]WASD / Arrows[/color] — stay out of the yellow flashes!")
		var wait_t: float = 0.0
		var moved_once: bool = false
		var post_move_t: float = 0.0
		while wait_t < 2.2 and not battle_over:
			await get_tree().physics_frame
			var dt: float = get_physics_process_delta_time()
			wait_t += dt
			if Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
				moved_once = true
			if moved_once:
				post_move_t += dt
				if post_move_t >= 0.38:
					break
		_hide_tutorial_note()
		if battle_over:
			return

	if phase_2_box_open:
		_enable_phase_2_sprite_target(true)

	var debuffed: bool = next_turn_debuffed
	var speed_override: float = next_turn_speed_mult
	next_turn_debuffed = false
	next_turn_speed_mult = -1.0
	var sub_patterns: PackedStringArray = current_attack.split("+", false)
	for p_i in range(sub_patterns.size()):
		if is_turn_ended():
			break
		await BossAttacks.run_pattern(self, sub_patterns[p_i].strip_edges(), debuffed, speed_override)
		if p_i < sub_patterns.size() - 1 and not is_turn_ended():
			_clear_bullets(true)
			await get_tree().create_timer(0.22).timeout

	is_first_tutorial_dodge = false
	_enable_phase_2_sprite_target(false)
	in_dodge_phase = false
	_clear_bullets()
	var was_no_box := no_box_mode
	await reset_dodge_box(0.22)
	if was_no_box:
		await ease_soul_into_box(0.2)

	if battle_over:
		return

	if GameState.player_hp <= 0:
		_on_player_defeated()
		return

	if turn_hit_cap_reached:
		var cap_lines: Array = enemy_data.get("hit_cap_dialogue", [])
		var cap_text: String = str(cap_lines[turn_index % cap_lines.size()]) if not cap_lines.is_empty() else "That's enough for one turn—pay attention!"
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Enemy"), "text": cap_text}])

	# If Phase 2/3 touch-slap happened during the dodge phase, resolve it or win
	if phase_2_slapped:
		if enemy_hp <= 0:
			_on_enemy_defeated()
		else:
			await _check_phase_transitions()
			_open_attack_menu()
		return

	_open_attack_menu()

func _show_tutorial_note(bb_text: String) -> void:
	if not box_tip_label:
		return
	box_tip_label.text = bb_text
	box_tip_label.visible = true

func _hide_tutorial_note() -> void:
	if box_tip_label:
		box_tip_label.visible = false

func _update_slap_meter_ui(animate: bool = true) -> void:
	if not slap_meter_bar or not slap_meter_label:
		return
	var target_val: float = float(clampi(slap_meter, 0, 100))
	if animate:
		var tw := create_tween()
		tw.tween_property(slap_meter_bar, "value", target_val, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		slap_meter_bar.value = target_val
	if slap_meter >= 100:
		slap_meter_label.text = "SLAP READY!"
		slap_meter_label.modulate = Color(1.0, 0.92, 0.35)
	else:
		slap_meter_label.text = "SLAP METER: %d%%" % slap_meter
		slap_meter_label.modulate = Color(0.96, 0.78, 0.28)

# Called by BossFX graze: brushing past a bullet without getting hit.
func on_graze() -> void:
	if use_slap_meter and in_dodge_phase and not battle_over:
		_add_slap_meter(GRAZE_SLAP_PCT, "", Color.WHITE)

func _add_slap_meter(delta_pct: int, toast_text: String, toast_color: Color, target_view: Control = null, toast_pos: Vector2 = Vector2.ZERO) -> void:
	slap_meter = clampi(slap_meter + delta_pct, 0, 100)
	_update_slap_meter_ui(true)
	BossPresentation.update_side_status(self)
	if toast_text != "":
		var view_ctrl: Control = target_view if target_view != null else undertale_view
		var pos: Vector2 = toast_pos if toast_pos != Vector2.ZERO else (slap_meter_box.position + Vector2(slap_meter_box.size.x * 0.5, -18.0) if slap_meter_box else Vector2(576.0, 520.0))
		_show_floating_toast(toast_text, pos, toast_color, 0.95, view_ctrl, 16)

func _stop_slap_pulse() -> void:
	if is_instance_valid(slap_pulse_tween):
		slap_pulse_tween.kill()
		slap_pulse_tween = null
	if slap_button:
		slap_button.modulate = Color.WHITE

func _start_slap_pulse() -> void:
	_stop_slap_pulse()
	slap_pulse_tween = create_tween().set_loops()
	slap_pulse_tween.tween_property(slap_button, "modulate", Color(1.15, 1.0, 0.65), 0.45)
	slap_pulse_tween.tween_property(slap_button, "modulate", Color.WHITE, 0.45)

func _open_attack_menu() -> void:
	BossPresentation.update_side_status(self)
	soul_player.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	if slap_meter_box:
		slap_meter_box.visible = use_slap_meter and not phase_2_box_open
	attack_menu.modulate = Color.WHITE
	talk_button.disabled = false
	attack_menu.visible = true
	if phase_2_box_open:
		_stop_slap_pulse()
		slap_button.disabled = true
		slap_button.text = "WALK TO HIM!"
		talk_button.grab_focus()
	elif use_slap_meter:
		if slap_meter >= 100:
			slap_button.disabled = false
			slap_button.text = "SLAP!"
			_start_slap_pulse()
			slap_button.grab_focus()
		else:
			_stop_slap_pulse()
			slap_button.disabled = true
			slap_button.text = "SLAP (%d%%)" % slap_meter
			talk_button.grab_focus()
		if tutorial_active:
			if turn_index == 0:
				_show_tutorial_note("* [color=#ffd84d]SLAP[/color] unlocks at [color=#ffd84d]100%[/color].\n\n* Choose [color=#ffd84d]TALK[/color] to rattle Carl and fill the meter.")
			elif slap_meter >= 100 and not tutorial_slap_shown:
				tutorial_slap_shown = true
				_show_tutorial_note("* Meter full! Carl's guard is down.\n\n* Hit [color=#ffd84d]SLAP![/color] to deal [color=#ff6b6b]20 DMG[/color].")
			else:
				_hide_tutorial_note()
	else:
		_stop_slap_pulse()
		slap_button.disabled = false
		slap_button.text = "SLAP"
		slap_button.grab_focus()

func _pick_turn_callout(attack_idx: int, attack_name: String) -> String:
	var attack_banter: Array = enemy_data.get("attack_banter", [])
	if current_phase == 1 and attack_idx < attack_banter.size() and str(attack_banter[attack_idx]) != "":
		return str(attack_banter[attack_idx])
	var first_move := attack_name.split("+")[0].strip_edges()
	match first_move:
		"infinity", "infinity_top", "infinity_bottom":
			return "CAN YOU DODGE INFINITE SYNERGY?!"
		"restructuring":
			return "Q3 RESTRUCTURING! TIME TO TRIM THE FAT!"
		"executive_review":
			return "COME SAY THAT TO MY FACE!"
		"wall_slam":
			return "MARGIN CALL! WATCH EVERY WALL!"
		"audit_waves":
			return "CYAN MEANS FREEZE! ORANGE MEANS KEEP MOVING!"
		"office_maze":
			return "GRAB THE KEYCARD AND BEAT THE CLOCK!"
		"blame_game":
			return "WAIT—READ MY EXCUSE CAREFULLY!"
		"scope_creep":
			return "SCOPE CREEP! ADJUST YOUR BANDWIDTH!"
	var banter_list: Array = enemy_data.get("banter", [])
	if turn_index > 0 and not banter_list.is_empty():
		return str(banter_list[(turn_index - 1) % banter_list.size()])
	return ""

# ==============================================================================
# 2. SOUL MOVEMENT, BOX RESIZE & DAMAGE CAP
# ==============================================================================
func _physics_process(delta: float) -> void:
	box_bullets.position = dodge_box.position
	_place_box_hp()
	if not in_dodge_phase:
		return

	if invuln_timer > 0.0:
		invuln_timer -= delta
		soul_player.modulate.a = 0.25 if fmod(invuln_timer, 0.12) > 0.06 else 1.0
	else:
		soul_player.modulate.a = 1.0

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	soul_player.velocity = dir * SOUL_SPEED
	soul_player.move_and_slide()
	_clamp_soul()

	var anim := soul_player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames:
		if dir == Vector2.ZERO:
			anim.stop()
			anim.frame = 0
		else:
			var anim_name := "walk_right" if dir.x > 0 else ("walk_left" if dir.x < 0 else ("walk_down" if dir.y > 0 else "walk_up"))
			if anim.sprite_frames.has_animation(anim_name) and (anim.animation != anim_name or not anim.is_playing()):
				anim.play(anim_name)

	# Continuous check for Cyan (stand still) / Orange (keep moving) beams
	var i := color_bullets.size() - 1
	while i >= 0:
		var b: Area2D = color_bullets[i]
		if not is_instance_valid(b):
			color_bullets.remove_at(i)
		elif b.monitoring and b.overlaps_body(soul_player) and is_bullet_hit_valid(b):
			damage_player(enemy_data.get("damage", 15))
		i -= 1

func register_color_bullet(area: Area2D) -> void:
	color_bullets.append(area)

func is_bullet_hit_valid(bullet: Area2D) -> bool:
	var mode: String = str(bullet.get_meta("color_mode", "red"))
	if mode == "cyan":
		return soul_player.velocity.length() > 12.0
	if mode == "orange":
		return soul_player.velocity.length() <= 12.0
	return true

func shake_box(strength: float = 5.0, duration: float = 0.14) -> void:
	var orig := undertale_view.position
	var tw := create_tween()
	var step := duration / 4.0
	tw.tween_property(undertale_view, "position", orig + Vector2(strength, -strength * 0.5), step)
	tw.tween_property(undertale_view, "position", orig + Vector2(-strength, strength * 0.5), step)
	tw.tween_property(undertale_view, "position", orig + Vector2(strength * 0.5, 0.0), step)
	tw.tween_property(undertale_view, "position", orig, step)

func _show_floating_toast(text: String, pos: Vector2, color: Color, life: float = 0.75, target_view: Control = null, font_sz: int = 16) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.modulate = color
	lbl.z_index = 20
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	lbl.position = pos - Vector2(36, 10)
	var parent_ctrl: Control = target_view if target_view != null else undertale_view
	parent_ctrl.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, life)
	tw.tween_property(lbl, "modulate:a", 0.0, life)
	tw.chain().tween_callback(lbl.queue_free)

func box_to_view(local_pos: Vector2) -> Vector2:
	return dodge_box.position + local_pos

func view_to_box(view_pos: Vector2) -> Vector2:
	return view_pos - dodge_box.position

func _clamp_soul() -> void:
	var vp := get_viewport_rect().size
	var pos := soul_player.position
	pos.x = clampf(pos.x, SOUL_RADIUS + 8.0, vp.x - SOUL_RADIUS - 8.0)
	pos.y = clampf(pos.y, 64.0 + SOUL_RADIUS, vp.y - 84.0 - SOUL_RADIUS)
	if not no_box_mode:
		var bx := dodge_box.position
		var bsz := dodge_box.size
		if box_sides.get("left", true):
			pos.x = maxf(pos.x, bx.x + SOUL_RADIUS)
		if box_sides.get("right", true):
			pos.x = minf(pos.x, bx.x + bsz.x - SOUL_RADIUS)
		if box_sides.get("top", true):
			pos.y = maxf(pos.y, bx.y + SOUL_RADIUS)
		if box_sides.get("bottom", true):
			pos.y = minf(pos.y, bx.y + bsz.y - SOUL_RADIUS)
	soul_player.position = pos

func set_no_box_mode(enabled: bool) -> void:
	no_box_mode = enabled
	dodge_box.visible = not enabled
	box_sides = {"left": not enabled, "right": not enabled, "top": not enabled and not phase_2_box_open, "bottom": not enabled}

func set_box_top_open(open: bool) -> void:
	box_sides["top"] = not open
	var sb := dodge_box.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_width_top = 0 if open else 3

func set_dodge_box_size(target_size: Vector2, duration: float = 0.3) -> void:
	await set_dodge_box(Vector2.ZERO, target_size, duration)

func set_dodge_box(center_offset: Vector2, target_size: Vector2, duration: float = 0.3) -> void:
	if is_instance_valid(box_tween):
		box_tween.kill()
		box_tween = null
	var half_w := target_size.x * 0.5
	var half_h := target_size.y * 0.5
	var target_l := center_offset.x - half_w
	var target_r := center_offset.x + half_w
	var target_t := BOX_CENTER_Y + center_offset.y - half_h
	var target_b := BOX_CENTER_Y + center_offset.y + half_h
	if duration <= 0.0:
		dodge_box.offset_left = target_l
		dodge_box.offset_right = target_r
		dodge_box.offset_top = target_t
		dodge_box.offset_bottom = target_b
		box_bullets.position = dodge_box.position
		_clamp_soul()
		return
	box_tween = create_tween().set_parallel(true)
	box_tween.tween_property(dodge_box, "offset_left", target_l, duration)
	box_tween.tween_property(dodge_box, "offset_right", target_r, duration)
	box_tween.tween_property(dodge_box, "offset_top", target_t, duration)
	box_tween.tween_property(dodge_box, "offset_bottom", target_b, duration)
	box_tween.tween_method(func(_v: float):
		box_bullets.position = dodge_box.position
		_clamp_soul()
	, 0.0, 1.0, duration)
	await box_tween.finished
	box_tween = null

func reset_dodge_box(duration: float = 0.2) -> void:
	set_no_box_mode(false)
	set_box_top_open(phase_2_box_open)
	await set_dodge_box(Vector2.ZERO, DEFAULT_BOX_SIZE, duration)

func ease_soul_into_box(duration: float = 0.2) -> void:
	var target := box_to_view(dodge_box.size * 0.5)
	var tw := create_tween()
	tw.tween_property(soul_player, "position", target, duration)
	await tw.finished

func is_turn_ended() -> bool:
	return battle_over or phase_2_slapped or turn_hit_cap_reached or not in_dodge_phase

func damage_player(amount: int) -> void:
	if invuln_timer > 0.0 or battle_over or turn_hit_cap_reached:
		return
	hits_this_turn += 1
	invuln_timer = 0.5
	_play_sfx(hurt_sfx)
	GameState.player_hp = max(GameState.player_hp - amount, 0)
	_update_hud()
	# Make the hit impossible to miss: flash, shake, number, HUD pulse
	FX.player_hit(self, undertale_view, soul_player, amount)
	shake_box(8.0, 0.2)
	player_hp_bar.modulate = Color(1.0, 0.3, 0.3)
	player_hp_bar.create_tween().tween_property(player_hp_bar, "modulate", Color.WHITE, 0.5)
	player_hp_label.pivot_offset = player_hp_label.size * 0.5
	player_hp_label.scale = Vector2(1.3, 1.3)
	player_hp_label.create_tween().tween_property(player_hp_label, "scale", Vector2.ONE, 0.25)
	if box_hp_root:
		box_hp_root.scale = Vector2(1.15, 1.15)
		box_hp_root.create_tween().tween_property(box_hp_root, "scale", Vector2.ONE, 0.2)

	if GameState.player_hp <= 0:
		battle_over = true
		in_dodge_phase = false
		_clear_bullets()
		_on_player_defeated()
		return

	if hits_this_turn >= 2:
		turn_hit_cap_reached = true
		FX.pop_text(undertale_view, dodge_box.position + dodge_box.size * 0.5, "2 HITS - TURN OVER!", Color(1.0, 0.85, 0.3), 22, 20.0, 1.1)

func _clear_bullets(keep_persistent: bool = false) -> void:
	color_bullets.clear()
	for child in box_bullets.get_children():
		if keep_persistent and child.is_in_group("ctrl_z_keep"):
			continue
		child.queue_free()
	for child in arena_bullets.get_children():
		if keep_persistent and child.is_in_group("ctrl_z_keep"):
			continue
		child.queue_free()

func _trigger_ctrl_z() -> void:
	if use_slap_meter or not in_dodge_phase or battle_over or turn_hit_cap_reached:
		return
	if enemy_data.get("undodgeable", false):
		if not janitor_undo_gag_shown:
			janitor_undo_gag_shown = true
			BossPresentation.show_banter_live(self, "Nice try. Can't Ctrl+Z a wet floor.")
		return
	if ctrl_z_charges <= 0:
		_show_floating_toast("CTRL+Z ALREADY USED", soul_player.position + Vector2(0, -24), Color(0.7, 0.7, 0.75), 0.55)
		return
	ctrl_z_charges -= 1
	undo_epoch += 1
	invuln_timer = maxf(invuln_timer, 0.75)
	_clear_bullets(true)
	if not no_box_mode:
		reset_dodge_box(0.18)
	_show_floating_toast("CTRL+Z UNDO!", soul_player.position + Vector2(0, -28), Color(0.3, 0.95, 1.0), 0.8)
	BossPresentation.update_side_status(self)

func _enable_phase_2_sprite_target(enabled: bool) -> void:
	if not enabled:
		if is_instance_valid(phase_2_touch_area):
			phase_2_touch_area.queue_free()
			phase_2_touch_area = null
		return
	if is_instance_valid(phase_2_touch_area):
		return
	phase_2_touch_area = Area2D.new()
	phase_2_touch_area.collision_layer = 2
	phase_2_touch_area.collision_mask = 1
	phase_2_touch_area.position = enemy_top_sprite.size * 0.5
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = enemy_top_sprite.size * 0.75
	col.shape = rect
	phase_2_touch_area.add_child(col)
	phase_2_touch_area.body_entered.connect(func(body: Node2D):
		if body == soul_player and not phase_2_slapped and not battle_over:
			phase_2_slapped = true
			enemy_hp -= SLAP_DAMAGE
			_update_hud()
			_show_floating_toast("-%d" % SLAP_DAMAGE, enemy_top_sprite.position + Vector2(enemy_top_sprite.size.x * 0.5, 24.0), Color(1.0, 0.3, 0.3), 0.85, undertale_view, 22)
			_play_top_hit_flash()
	)
	enemy_top_sprite.add_child(phase_2_touch_area)

func _play_top_hit_flash() -> void:
	var hurt_tex: Texture2D = enemy_data.get("fight_hurt_texture")
	var normal_tex: Texture2D = enemy_data.get("fight_texture")
	if hurt_tex:
		enemy_top_sprite.texture = hurt_tex
	enemy_top_sprite.modulate = Color(1.0, 0.25, 0.25)
	await get_tree().create_timer(0.22).timeout
	if is_instance_valid(enemy_top_sprite):
		enemy_top_sprite.modulate = Color.WHITE
		if enemy_hp > 0 and normal_tex:
			enemy_top_sprite.texture = normal_tex

# ==============================================================================
# 3. PLAYER TURN (SLAP vs. MULTI-SEQUENCE TALK)
# ==============================================================================
func _on_slap_pressed() -> void:
	attack_menu.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	_stop_slap_pulse()
	if tutorial_active and tutorial_slap_shown:
		tutorial_active = false
		var eid: String = str(enemy_data.get("id", ""))
		if eid != "" and not (eid in GameState.seen_tutorials):
			GameState.seen_tutorials.append(eid)
	if enemy_data.get("undodgeable", false):
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Janitor"), "text": "I just waxed this floor."}])
		_start_enemy_turn()
		return

	if is_muted:
		failed_slap_count += 1
		var msg := "Sorry, you're on mute."
		if failed_slap_count >= 2:
			msg += " (Try TALKING to get him to unmute!)"
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "C.E.O."), "text": msg}])
		_start_enemy_turn()
		return

	undertale_view.visible = false
	pokemon_view.visible = true

	slap_anim.visible = true
	if slap_anim.sprite_frames and slap_anim.sprite_frames.has_animation("slap"):
		slap_anim.play("slap")
		await slap_anim.animation_finished
	else:
		var fallback := create_tween()
		slap_anim.position.y -= 40
		fallback.tween_property(slap_anim, "position:y", slap_anim.position.y + 40, 0.15)
		await fallback.finished
	slap_anim.visible = false
	if outcome_played:
		return

	if enemy_data.get("dodges_first_slap", false) and not dodged_first_slap:
		dodged_first_slap = true
		var orig_x: float = enemy_far_sprite.position.x
		var dodge_tw := create_tween()
		dodge_tw.tween_property(enemy_far_sprite, "position:x", orig_x + 115.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await dodge_tw.finished
		_show_floating_toast("MISS!", enemy_far_sprite.position + Vector2(20, 8), Color(1.0, 0.85, 0.25), 0.75, pokemon_view, 20)
		await get_tree().create_timer(0.32).timeout
		var back_tw := create_tween()
		back_tw.tween_property(enemy_far_sprite, "position:x", orig_x, 0.14)
		await back_tw.finished
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Finance Guy"), "text": "Missed! Hedge fund reflexes, baby."}])
		_start_enemy_turn()
		return

	enemy_hp -= SLAP_DAMAGE
	slap_count += 1
	if use_slap_meter:
		slap_meter = 0
		_update_slap_meter_ui(true)
	_play_sfx(slap_sfx)
	_update_hud()
	_show_floating_toast("-%d" % SLAP_DAMAGE, enemy_far_sprite.position + Vector2(20, 8), Color(1.0, 0.3, 0.3), 0.8, pokemon_view, 22)
	await BossPresentation.play_hit_effect(self, enemy_far_sprite)
	if outcome_played:
		return

	if enemy_hp <= 0:
		_on_enemy_defeated()
		return

	# Story dialogue tied to SLAP progress so SLAP-only players still get the story
	var story_lines: Array = enemy_data.get("slap_story_dialogue", [])
	if slap_count - 1 < story_lines.size() and str(story_lines[slap_count - 1]) != "":
		await DialogueBox.start_dialogue(_parse_talk_sequence(str(story_lines[slap_count - 1])))

	# Optional low-HP dialogue beat
	var low_lines: Array = enemy_data.get("low_hp_dialogue", [])
	if not low_hp_played and enemy_hp <= enemy_max_hp * 0.5 and not low_lines.is_empty():
		low_hp_played = true
		await DialogueBox.start_dialogue(_format_lines(low_lines))

	await _check_phase_transitions()
	_start_enemy_turn()

func _check_phase_transitions() -> void:
	var p2_thresh: int = enemy_data.get("phase_2_hp_threshold", 0)
	if p2_thresh > 0 and current_phase < 2 and enemy_hp <= p2_thresh:
		current_phase = 2
		in_phase_2 = true
		if enemy_data.get("break_box_in_phase_2", false) or enemy_data.get("personality_style", "") == "ceo":
			await DialogueBox.start_dialogue([{"speaker": "", "text": "Reconnecting..."}])
		var p2_lines: Array = enemy_data.get("phase_2_dialogue", [])
		if not p2_lines.is_empty():
			await DialogueBox.start_dialogue(_format_lines(p2_lines))
		if enemy_data.get("break_box_in_phase_2", false):
			phase_2_box_open = true
			set_box_top_open(true)

	var p3_thresh: int = enemy_data.get("phase_3_hp_threshold", 0)
	if p3_thresh > 0 and current_phase < 3 and enemy_hp <= p3_thresh:
		current_phase = 3
		in_phase_2 = true
		if enemy_data.get("personality_style", "") == "ceo":
			await DialogueBox.start_dialogue([{"speaker": "", "text": "Reconnecting..."}])
		var p3_lines: Array = enemy_data.get("phase_3_dialogue", [])
		if not p3_lines.is_empty():
			await DialogueBox.start_dialogue(_format_lines(p3_lines))
		if enemy_data.get("break_box_in_phase_3", false):
			phase_2_box_open = true
			set_box_top_open(true)

func _on_talk_pressed() -> void:
	if use_slap_meter and talk_choice_menu:
		_hide_tutorial_note()
		_stop_slap_pulse()
		slap_button.disabled = true
		talk_button.disabled = true
		attack_menu.modulate = Color(1, 1, 1, 0.45)
		talk_choice_menu.visible = true
		var safe_labels: Array = enemy_data.get("safe_talk_labels", [])
		var spicy_labels: Array = enemy_data.get("spicy_talk_labels", [])
		var safe_quote: String = str(safe_labels[clampi(talk_index, 0, safe_labels.size() - 1)]) if not safe_labels.is_empty() else "Reason with him"
		var spicy_quote: String = str(spicy_labels[clampi(spicy_talk_index, 0, spicy_labels.size() - 1)]) if not spicy_labels.is_empty() else "Provoke him"
		if safe_talk_button:
			safe_talk_button.text = "* \"%s\"\n   SAFE  •  +50%% Meter  •  Calmer attack" % safe_quote
		if spicy_talk_button:
			spicy_talk_button.text = "* \"%s\"\n   SPICY  •  +100%% Meter  •  Faster attack" % spicy_quote
		if safe_talk_button:
			safe_talk_button.grab_focus()
		return

	attack_menu.visible = false
	undertale_view.visible = false
	pokemon_view.visible = true

	var responses: Array = enemy_data.get("talk_responses", ["They ignore you completely."])
	var seq_idx: int = min(talk_index, responses.size() - 1)
	var parsed := _parse_talk_sequence(str(responses[seq_idx]))
	await DialogueBox.start_dialogue(parsed)

	var debuff_step: int = enemy_data.get("talk_debuff_step", 0)
	if not debuff_applied and talk_index == debuff_step:
		debuff_applied = true
		next_turn_debuffed = true
		if is_muted:
			is_muted = false
			if is_instance_valid(muted_badge):
				muted_badge.queue_free()

	talk_index = min(talk_index + 1, responses.size() - 1)
	_start_enemy_turn()

func _on_back_talk_pressed() -> void:
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_open_attack_menu()
	talk_button.grab_focus()

func _on_safe_talk_pressed() -> void:
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	undertale_view.visible = false
	pokemon_view.visible = true

	var responses: Array = enemy_data.get("talk_responses", [])
	if responses.is_empty():
		responses = ["They shift awkwardly."]
	var seq_idx: int = clampi(talk_index, 0, responses.size() - 1)
	await DialogueBox.start_dialogue(_parse_talk_sequence(str(responses[seq_idx])))
	talk_index = min(talk_index + 1, responses.size() - 1)

	debuff_applied = true
	next_turn_debuffed = true
	next_turn_speed_mult = 0.80
	if is_muted:
		is_muted = false
		if is_instance_valid(muted_badge):
			muted_badge.queue_free()
	_add_slap_meter(50, "+50% RATTLED!", Color(0.45, 0.92, 1.0), pokemon_view, Vector2(520.0, 445.0))
	await get_tree().create_timer(0.38).timeout
	_start_enemy_turn()

func _on_spicy_talk_pressed() -> void:
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	undertale_view.visible = false
	pokemon_view.visible = true

	var responses: Array = enemy_data.get("spicy_talk_responses", [])
	if responses.is_empty():
		responses = enemy_data.get("talk_responses", [])
	if responses.is_empty():
		responses = ["They glare at you!"]
	var seq_idx: int = clampi(spicy_talk_index, 0, responses.size() - 1)
	await DialogueBox.start_dialogue(_parse_talk_sequence(str(responses[seq_idx])))
	spicy_talk_index = min(spicy_talk_index + 1, responses.size() - 1)

	next_turn_debuffed = false
	next_turn_speed_mult = 1.28
	if is_muted:
		is_muted = false
		if is_instance_valid(muted_badge):
			muted_badge.queue_free()
	_add_slap_meter(100, "+100% FIRED UP!", Color(1.0, 0.55, 0.22), pokemon_view, Vector2(520.0, 445.0))
	await get_tree().create_timer(0.38).timeout
	_start_enemy_turn()

func _parse_talk_sequence(raw: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var default_speaker: String = enemy_data.get("name", "Enemy")
	for chunk in raw.split("|"):
		var s := chunk.strip_edges()
		if s == "":
			continue
		if s.begins_with(":"):
			out.append({"speaker": "", "text": s.substr(1).strip_edges()})
		elif ":" in s:
			var parts := s.split(":", true, 1)
			out.append({"speaker": parts[0].strip_edges(), "text": parts[1].strip_edges()})
		else:
			out.append({"speaker": default_speaker, "text": s})
	return out

# ==============================================================================
# 4. WIN / LOSS OUTCOMES
# ==============================================================================
func _on_enemy_defeated() -> void:
	if outcome_played:
		return
	outcome_played = true
	battle_over = true
	if music_player:
		music_player.stop()
	if enemy_data.get("personality_style", "") == "ceo":
		await BossPresentation.play_ceo_slap_payoff(self)
	var lines := _format_lines(enemy_data.get("defeat_dialogue", ["You defeated me..."]))
	await DialogueBox.start_dialogue(lines)
	_finish_win_cleanup()

func _finish_win_cleanup() -> void:
	GameState.defeated_enemies.append(enemy_data.get("id", ""))
	GameState.just_defeated = enemy_data.get("id", "")

	var victory_scene: String = enemy_data.get("victory_scene", "")
	if victory_scene != "":
		GameState.has_return_position = false
		GameState.change_room(victory_scene, "default")
		return

	if GameState.return_scene_path != "":
		get_tree().change_scene_to_file(GameState.return_scene_path)

func _on_player_defeated() -> void:
	if outcome_played:
		return
	outcome_played = true
	battle_over = true
	if music_player:
		music_player.stop()
	var lines := _format_lines(enemy_data.get("loss_dialogue", ["Get out of here!"]))
	await DialogueBox.start_dialogue(lines)

	GameState.player_hp = GameState.player_max_hp

	var enemy_id: String = enemy_data.get("id", "")
	if enemy_data.get("loss_counts_as_cleared", false) and enemy_id != "" and not (enemy_id in GameState.defeated_enemies):
		GameState.defeated_enemies.append(enemy_id)

	var loss_scene: String = enemy_data.get("loss_scene", "")
	if loss_scene != "":
		GameState.has_return_position = false
		GameState.change_room(loss_scene, enemy_data.get("loss_spawn_id", "default"),
			enemy_data.get("loss_stair_text", ""), enemy_data.get("loss_start_floor", 0), enemy_data.get("loss_end_floor", 0))
		return

	if GameState.return_scene_path != "":
		get_tree().change_scene_to_file(GameState.return_scene_path)

func _format_lines(raw_lines: Array) -> Array[Dictionary]:
	var formatted: Array[Dictionary] = []
	var speaker: String = enemy_data.get("name", "Enemy")
	for t in raw_lines:
		formatted.append({"speaker": speaker, "text": str(t)})
	return formatted

# ==============================================================================
# 5. ADMIN TESTING KEYS ([K] = win fight, [L] = lose fight)
# ==============================================================================
func _admin_keys_active() -> bool:
	return ADMIN_KEYS_ENABLED and OS.is_debug_build()

func _add_admin_hint() -> void:
	if not _admin_keys_active():
		return
	var hint := Label.new()
	hint.text = "ADMIN: [K] win fight   [L] lose fight"
	hint.modulate = Color(1.0, 0.9, 0.2)
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)

func _unhandled_input(event: InputEvent) -> void:
	if outcome_played:
		return
	if talk_choice_menu and talk_choice_menu.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_talk_pressed()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Z and in_dodge_phase:
			_trigger_ctrl_z()
			return
		if not _admin_keys_active():
			return
		if event.keycode == KEY_K:
			_admin_end_fight(true)
		elif event.keycode == KEY_L:
			_admin_end_fight(false)

func _admin_end_fight(win: bool) -> void:
	battle_over = true
	in_dodge_phase = false
	_clear_bullets()
	attack_menu.visible = false
	banter_bubble.visible = false
	if DialogueBox.is_active:
		DialogueBox.queue.clear()
		DialogueBox._end_dialogue()
	if win:
		enemy_hp = 0
		_update_hud()
		_on_enemy_defeated()
	else:
		GameState.player_hp = 0
		_update_hud()
		_on_player_defeated()
