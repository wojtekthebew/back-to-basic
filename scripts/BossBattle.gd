# res://scripts/BossBattle.gd
extends Control
const BossAttacks = preload("res://scripts/BossAttacks.gd")
const BossPresentation = preload("res://scripts/BossPresentation.gd")
const FX = preload("res://scripts/BossFX.gd")
const DodgeArena = preload("res://scripts/DodgeArena.gd")
const MetaStore = preload("res://scripts/MetaStore.gd")
const StakeholderAttacks = preload("res://scripts/attacks/stakeholder_attacks.gd")

# --- UI & View References ---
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
@onready var coffee_button: Button = get_node_or_null("AttackMenu/CoffeeButton")
@onready var slap_meter_box: Control = get_node_or_null("SlapMeterBox")
@onready var slap_meter_label: Label = get_node_or_null("SlapMeterBox/SlapMeterLabel")
@onready var slap_meter_bar: ProgressBar = get_node_or_null("SlapMeterBox/SlapMeterBar")
@onready var talk_choice_menu: Control = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu")
@onready var talk_choice_header: Label = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/Header")
@onready var safe_talk_button: Button = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/CardsRow/SafeTalkButton")
@onready var spicy_talk_button: Button = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/CardsRow/SpicyTalkButton")
@onready var back_talk_button: Button = get_node_or_null("UndertaleView/DodgeBox/TalkChoiceMenu/BackButton")
@onready var box_tip_label: RichTextLabel = get_node_or_null("UndertaleView/DodgeBox/BoxTipLabel")
@onready var screen_flash: ColorRect = get_node_or_null("ScreenFlash")
@onready var phase_banner: PanelContainer = get_node_or_null("PhaseBanner")
@onready var phase_title_label: Label = get_node_or_null("PhaseBanner/VBox/PhaseTitleLabel")
@onready var phase_sub_label: Label = get_node_or_null("PhaseBanner/VBox/PhaseSubLabel")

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
var phase_turn_index: int = 0
var talk_index: int = 0
var debuff_applied: bool = false
var next_turn_debuffed: bool = false
var is_muted: bool = false
var dodged_first_slap: bool = false
var low_hp_played: bool = false
var current_phase: int = 1
var in_phase_2: bool = false
var phase_2_box_open: bool = false
var phase_2_slapped: bool = false
var maze_cleared: bool = false
var maze_retry_pending: bool = false
var coffee_used_this_turn: bool = false
var use_slap_meter: bool = true
var is_tutorial_fight: bool = false
var tutorial_active: bool = false
var tutorial_dodge_shown: bool = false
var tutorial_slap_shown: bool = false
var is_first_tutorial_dodge: bool = false
var slap_meter: int = 0
var spicy_talk_index: int = 0
var safe_talks_used: int = 0
var spicy_talks_used: int = 0
var thermos_available: bool = false
var coffee_sips_left: int = 0
var next_turn_speed_mult: float = -1.0
var slap_pulse_tween: Tween = null

var color_bullets: Array[Area2D] = []

var in_dodge_phase: bool = false
var invuln_timer: float = 0.0
var soul_facing: Vector2 = Vector2.DOWN
var hits_this_turn: int = 0
var turn_hit_cap_reached: bool = false
var hit_cap_dialogue_shown: bool = false
var slap_count: int = 0
var battle_over: bool = false
var outcome_played: bool = false
var _leaving: bool = false
var _menu_action_locked: bool = false
var _baton_active: bool = false
var _baton_clicked: bool = false

var base_enemy_top_pos: Vector2
var box_home_center: Vector2 = Vector2(576.0, 419.0)
var enemy_act_offset: Vector2 = Vector2.ZERO
var intro_animating: bool = false
var shake_tween: Tween = null
var idle_time: float = 0.0
var muted_badge: Label = null
var phase_2_touch_area: Area2D = null

# --- Player HP Bar (side-by-side with S.L.A.P. Meter) + Enemy HP FX + Low-HP Vignette ---
const BOX_HP_W: float = 165.0
const HP_RED := Color(0.94, 0.27, 0.27)
const HP_PLAYER_GOLD := Color(0.96, 0.78, 0.24)
var box_hp_root: Control = null
var box_hp_fill: ColorRect = null
var box_hp_ghost: ColorRect = null
var box_hp_label: Label = null
var box_hp_shown: int = -1
var _box_hp_ghost_tween: Tween = null
var _box_hp_color_tween: Tween = null
var enemy_hp_ghost: ColorRect = null
var enemy_hp_fill: ColorRect = null
var enemy_hp_shown: int = -1
var _enemy_hp_fill_tween: Tween = null
var _enemy_hp_color_tween: Tween = null
var _enemy_hp_ghost_tween: Tween = null
var low_hp_fx: Array[ColorRect] = []
var low_hp_tween: Tween = null
static var _bust_cache: Dictionary = {}
var _top_bust_tex: Texture2D = null
var _top_bust_hurt_tex: Texture2D = null

const ADMIN_KEYS_ENABLED: bool = false
const SOUL_SPEED: float = 180.0
const SOUL_RADIUS: float = 17.0
const SLAP_DAMAGE: int = 20
# Per-boss, per-phase speed ramp: each turn inside a phase gets a bit faster ("slow progress").
const INTENSITY_RAMP: Dictionary = {
	"finance": {1: [0.88, 0.92, 0.96, 1.0], 2: [0.98, 1.02, 1.06, 1.1, 1.12]},
	"manager": {1: [0.8, 0.85, 0.9, 0.95, 1.0], 2: [0.95, 1.0, 1.05, 1.1, 1.15]},
}
const COFFEE_HEAL: int = 30
const DEFAULT_BOX_SIZE := Vector2(420.0, 260.0)

var box_sides: Dictionary = {"left": true, "right": true, "top": true, "bottom": true}
var no_box_mode: bool = false
signal _box_tween_resolved(id: int)
var box_tween: Tween = null
var _box_tween_id: int = 0

func _exit_tree() -> void:
	_leaving = true
	_baton_active = false
	_baton_clicked = false
	Engine.time_scale = 1.0
	DodgeArena.cancel_box_tween(self)

func _ready() -> void:
	GameState.seen_tutorials.erase("demo_ceo_p3")
	if slap_sfx == null and ResourceLoader.exists("res://assets/audio/sfx/Slap.wav"):
		slap_sfx = load("res://assets/audio/sfx/Slap.wav") as AudioStream
	if hurt_sfx == null and ResourceLoader.exists("res://assets/audio/sfx/Hit.wav"):
		hurt_sfx = load("res://assets/audio/sfx/Hit.wav") as AudioStream
	enemy_data = GameState.active_enemy.duplicate()
	enemy_max_hp = enemy_data.get("max_hp", 60)
	enemy_hp = enemy_max_hp
	is_muted = enemy_data.get("requires_talk_to_damage", false)
	use_slap_meter = bool(enemy_data.get("use_slap_meter", true)) and not bool(enemy_data.get("undodgeable", false)) and not bool(enemy_data.get("forfeit_immediately", false))
	is_tutorial_fight = bool(enemy_data.get("is_tutorial_fight", false))
	var eid: String = str(enemy_data.get("id", ""))
	tutorial_active = is_tutorial_fight and not (eid in GameState.seen_tutorials)
	thermos_available = GameState.has_coffee_thermos and not bool(enemy_data.get("undodgeable", false)) and not bool(enemy_data.get("forfeit_immediately", false))
	coffee_sips_left = (3 if GameState.has_flag("srv_extra_espresso") else 2) if thermos_available else 0

	var tex: Texture2D = enemy_data.get("fight_texture")
	var hurt_tex: Texture2D = enemy_data.get("fight_hurt_texture")
	if str(enemy_data.get("personality_style", "")).to_lower() == "stakeholder":
		tex = _build_stakeholder_texture(tex, false)
		hurt_tex = _build_stakeholder_texture(hurt_tex, true)
		enemy_data["fight_texture"] = tex
		enemy_data["fight_hurt_texture"] = hurt_tex
	if tex:
		_top_bust_tex = _to_bust_texture(tex)
		enemy_top_sprite.texture = _top_bust_tex
		enemy_far_sprite.texture = tex
	if hurt_tex:
		_top_bust_hurt_tex = _to_bust_texture(hurt_tex)

	slap_button.pressed.connect(_on_slap_pressed)
	talk_button.pressed.connect(_on_talk_pressed)
	if coffee_button:
		coffee_button.pressed.connect(_on_coffee_pressed)
	if safe_talk_button:
		safe_talk_button.pressed.connect(_on_safe_talk_pressed)
	if spicy_talk_button:
		spicy_talk_button.pressed.connect(_on_spicy_talk_pressed)
	if back_talk_button:
		back_talk_button.pressed.connect(_on_back_talk_pressed)
	for ui_btn in [slap_button, safe_talk_button, spicy_talk_button]:
		if ui_btn:
			GameState.wire_ui_sfx(ui_btn)
	for ui_btn in [talk_button, coffee_button, back_talk_button]:
		if ui_btn:
			GameState.wire_ui_sfx(ui_btn, false)
	if slap_meter_box:
		slap_meter_box.visible = use_slap_meter
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	_update_slap_meter_ui(false)

	resized.connect(_center_undertale_layout)
	_build_box_hp()
	_build_enemy_hp_fx()
	_center_undertale_layout()
	BossPresentation.apply_theme(self)
	BossPresentation.update_side_status(self)
	_update_hud()
	_add_admin_hint()
	_start_boss_music()
	_run_battle_start()

const BOSS_MUSIC_1 := "res://assets/audio/Jeremy Blake - Powerup! (Boss Music #1).mp3"
const BOSS_MUSIC_2 := "res://assets/audio/Kevin MacLeod - 8bit Dungeon Boss (Boss Music #2).mp3"

func _get_default_boss_music() -> AudioStream:
	var eid: String = str(enemy_data.get("id", "")).to_lower()
	var style: String = str(enemy_data.get("personality_style", "")).to_lower()
	var path: String = BOSS_MUSIC_1
	if eid in ["accountant", "finance", "manager", "ceo", "stakeholder"] or style in ["finance", "manager", "ceo", "stakeholder"]:
		path = BOSS_MUSIC_2
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	return null

func _start_boss_music() -> void:
	if GameState.has_method("stop_bgm"):
		GameState.stop_bgm()
	if not music_player:
		return
	var track: AudioStream = enemy_data.get("boss_music")
	if track == null:
		track = _get_default_boss_music()
	if track == null:
		track = default_boss_music
	if track:
		if track is AudioStreamMP3:
			track.loop = true
		music_player.stream = track
		music_player.play()

func _play_sfx(stream: AudioStream) -> void:
	if stream:
		GameState.play_sfx(stream)

func _update_hud() -> void:
	_update_box_hp()
	_update_enemy_hp_fx()

	var clamped_hp: int = max(enemy_hp, 0)
	var phase_tag: String = "[P%d] " % current_phase if current_phase >= 2 else ""
	enemy_hp_label.text = "%s%s   %d / %d HP" % [phase_tag, str(enemy_data.get("name", "Enemy")).to_upper(), clamped_hp, enemy_max_hp]
	enemy_hp_bar.max_value = enemy_max_hp
	enemy_hp_bar.value = 0.0

func _build_enemy_hp_fx() -> void:
	if not enemy_hp_bar:
		return
	enemy_hp_bar.clip_contents = true
	enemy_hp_ghost = ColorRect.new()
	enemy_hp_ghost.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	enemy_hp_ghost.anchor_right = 1.0
	enemy_hp_ghost.offset_left = 2.0
	enemy_hp_ghost.offset_right = -2.0
	enemy_hp_ghost.offset_top = 2.0
	enemy_hp_ghost.offset_bottom = -2.0
	enemy_hp_ghost.color = Color(1.0, 0.92, 0.72)
	enemy_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_hp_bar.add_child(enemy_hp_ghost)

	enemy_hp_fill = ColorRect.new()
	enemy_hp_fill.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	enemy_hp_fill.anchor_right = 1.0
	enemy_hp_fill.offset_left = 2.0
	enemy_hp_fill.offset_right = -2.0
	enemy_hp_fill.offset_top = 2.0
	enemy_hp_fill.offset_bottom = -2.0
	enemy_hp_fill.color = HP_RED
	enemy_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_hp_bar.add_child(enemy_hp_fill)

	var sheen := ColorRect.new()
	sheen.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sheen.offset_bottom = 5.0
	sheen.color = Color(1.0, 1.0, 1.0, 0.20)
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_hp_fill.add_child(sheen)

	for thresh_key in ["phase_2_hp_threshold", "phase_3_hp_threshold"]:
		var thresh: int = int(enemy_data.get(thresh_key, 0))
		if thresh > 0 and thresh < enemy_max_hp:
			var frac: float = float(thresh) / float(maxi(enemy_max_hp, 1))
			var tick := ColorRect.new()
			tick.anchor_left = frac
			tick.anchor_right = frac
			tick.anchor_top = 0.0
			tick.anchor_bottom = 1.0
			tick.offset_left = -1.0
			tick.offset_right = 1.0
			tick.offset_top = 2.0
			tick.offset_bottom = -2.0
			tick.color = Color(1.0, 0.94, 0.75, 0.78)
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tick.z_index = 2
			enemy_hp_bar.add_child(tick)

func _kill_tween(tw: Tween) -> void:
	if is_instance_valid(tw):
		tw.kill()

func _update_enemy_hp_fx() -> void:
	if enemy_hp_fill == null or enemy_hp_ghost == null:
		return
	var clamped_hp: int = clampi(enemy_hp, 0, maxi(enemy_max_hp, 1))
	var frac: float = clampf(float(clamped_hp) / float(maxi(enemy_max_hp, 1)), 0.0, 1.0)
	if enemy_hp_shown == -1 or clamped_hp > enemy_hp_shown:
		_kill_tween(_enemy_hp_fill_tween)
		_kill_tween(_enemy_hp_color_tween)
		_kill_tween(_enemy_hp_ghost_tween)
		_enemy_hp_fill_tween = null
		_enemy_hp_color_tween = null
		_enemy_hp_ghost_tween = null
		enemy_hp_fill.anchor_right = frac
		enemy_hp_ghost.anchor_right = frac
		enemy_hp_fill.color = HP_RED
	elif clamped_hp < enemy_hp_shown:
		_kill_tween(_enemy_hp_fill_tween)
		_kill_tween(_enemy_hp_color_tween)
		_kill_tween(_enemy_hp_ghost_tween)
		_enemy_hp_fill_tween = create_tween()
		_enemy_hp_fill_tween.tween_property(enemy_hp_fill, "anchor_right", frac, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		enemy_hp_fill.color = Color.WHITE
		_enemy_hp_color_tween = create_tween()
		_enemy_hp_color_tween.tween_property(enemy_hp_fill, "color", HP_RED, 0.24)
		_enemy_hp_ghost_tween = create_tween()
		_enemy_hp_ghost_tween.tween_interval(0.26)
		_enemy_hp_ghost_tween.tween_property(enemy_hp_ghost, "anchor_right", frac, 0.42).set_ease(Tween.EASE_OUT)
		if enemy_hp_bar:
			if not enemy_hp_bar.has_meta("home_x"):
				enemy_hp_bar.set_meta("home_x", enemy_hp_bar.position.x)
			if enemy_hp_bar.has_meta("shake_tw"):
				var prev_shk = enemy_hp_bar.get_meta("shake_tw")
				if prev_shk is Tween and (prev_shk as Tween).is_valid():
					(prev_shk as Tween).kill()
			var orig_x: float = float(enemy_hp_bar.get_meta("home_x"))
			enemy_hp_bar.position.x = orig_x
			var shk := enemy_hp_bar.create_tween()
			enemy_hp_bar.set_meta("shake_tw", shk)
			for i in range(4):
				shk.tween_property(enemy_hp_bar, "position:x", orig_x + (6.0 if i % 2 == 0 else -6.0), 0.035)
			shk.tween_property(enemy_hp_bar, "position:x", orig_x, 0.035)
	enemy_hp_shown = clamped_hp

func _to_bust_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var tid := tex.get_instance_id()
	if _bust_cache.has(tid):
		return _bust_cache[tid] as Texture2D
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		_bust_cache[tid] = tex
		return tex
	var used: Rect2i = img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		_bust_cache[tid] = tex
		return tex
	var bust_h: int = maxi(int(round(float(used.size.y) * 0.54)), 1)
	var band := Rect2i(used.position.x, used.position.y, used.size.x, bust_h)
	var inner: Rect2i = img.get_region(band).get_used_rect()
	if inner.size.x <= 0 or inner.size.y <= 0:
		inner = Rect2i(0, 0, used.size.x, bust_h)
	var rx: int = maxi(used.position.x + inner.position.x - 4, 0)
	var ry: int = maxi(used.position.y + inner.position.y - 4, 0)
	var rw: int = mini(inner.size.x + 8, tex.get_width() - rx)
	var rh: int = mini(inner.size.y + 8, tex.get_height() - ry)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(float(rx), float(ry), float(maxi(rw, 1)), float(maxi(rh, 1)))
	_bust_cache[tid] = at
	return at

func _build_stakeholder_texture(base_tex: Texture2D, is_hurt: bool) -> Texture2D:
	if base_tex == null:
		return null
	var img: Image = base_tex.get_image()
	if img == null or img.is_empty():
		return base_tex
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	# Overwrite the inner laptop screen region (covering Devon's beach photo inside CEO.png)
	var sx: int = 190
	var sy: int = 203
	var sw: int = 132
	var sh: int = 84
	var obsidian := Color(0.051, 0.059, 0.090, 1.0)
	var scanline := Color(0.078, 0.094, 0.149, 1.0)
	var accent := Color(0.98, 0.26, 0.26, 1.0) if is_hurt else Color(0.96, 0.78, 0.24, 1.0)
	var inner_bg := Color(0.09, 0.10, 0.15, 1.0)
	var fig_col := Color(1.0, 0.44, 0.36, 1.0) if is_hurt else Color(0.92, 0.74, 0.26, 1.0)
	var bright_gold := Color(1.0, 0.56, 0.44, 1.0) if is_hurt else Color(1.0, 0.88, 0.36, 1.0)
	var cam_dot := Color(0.95, 0.28, 0.28, 1.0)
	var muted_bar := Color(0.55, 0.58, 0.68, 0.9)

	img.fill_rect(Rect2i(sx, sy, sw, sh), obsidian)
	for ly in range(205, 285, 4):
		img.fill_rect(Rect2i(sx, ly, sw, 1), scanline)

	# 2px inner frame border
	img.fill_rect(Rect2i(sx, sy, sw, 2), accent)
	img.fill_rect(Rect2i(sx, sy + sh - 2, sw, 2), accent)
	img.fill_rect(Rect2i(sx, sy, 2, sh), accent)
	img.fill_rect(Rect2i(sx + sw - 2, sy, 2, sh), accent)

	# Centered "Camera Off" executive avatar emblem (fully above y=278 for bust crop)
	var cx: float = 256.0
	var cy: float = 240.0
	for py in range(215, 266):
		for px in range(231, 282):
			var dx: float = float(px) - cx
			var dy: float = float(py) - cy
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist >= 21.0 and dist <= 24.0:
				img.set_pixel(px, py, accent)
			elif dist < 21.0:
				img.set_pixel(px, py, inner_bg)
				var hdx: float = float(px) - cx
				var hdy: float = float(py) - 232.0
				var in_head: bool = (hdx * hdx + hdy * hdy) <= 49.0
				var in_shoulders: bool = false
				if py >= 242 and py <= 260 and dist < 20.0:
					var sdx: float = (float(px) - cx) / 16.0
					var sdy: float = (float(py) - 258.0) / 16.0
					in_shoulders = (sdx * sdx + sdy * sdy) <= 1.0
				if in_head or in_shoulders:
					img.set_pixel(px, py, fig_col)
				if in_shoulders and py >= 242 and py <= 252:
					var half_v: float = (52.0 - float(py)) * 0.42
					if absf(float(px) - cx) <= half_v:
						img.set_pixel(px, py, inner_bg)
				if py >= 243 and py <= 256 and px >= 255 and px <= 257 and dist < 20.0:
					img.set_pixel(px, py, bright_gold)

	# Top-left "CAM OFF" indicator
	img.fill_rect(Rect2i(197, 209, 6, 6), cam_dot)
	img.fill_rect(Rect2i(206, 211, 18, 2), muted_bar)

	# Top-right crisp pixel "51%" glyph (3x5 bitmap at 2x scale)
	var glyphs: Array[Array] = [
		["111", "100", "111", "001", "111"],
		["010", "110", "010", "010", "111"],
		["101", "001", "010", "100", "101"],
	]
	var gx: int = 290
	var gy: int = 208
	for g in glyphs:
		_draw_pixel_glyph_3x5(img, gx, gy, g, 2, bright_gold)
		gx += 8

	if is_hurt:
		var bar_colors: Array[Color] = [
			Color(0.98, 0.24, 0.24, 1.0),
			Color(0.96, 0.94, 0.92, 1.0),
			Color(0.96, 0.78, 0.24, 1.0),
			Color(0.98, 0.24, 0.24, 1.0),
		]
		var bar_ys: Array[int] = [216, 232, 249, 266]
		for bi in range(bar_ys.size()):
			img.fill_rect(Rect2i(sx + 2, bar_ys[bi], sw - 4, 2), bar_colors[bi])

	return ImageTexture.create_from_image(img)

func _draw_pixel_glyph_3x5(img: Image, ox: int, oy: int, rows: Array, px_scale: int, col: Color) -> void:
	for r in range(rows.size()):
		var row_str: String = str(rows[r])
		for c in range(row_str.length()):
			if row_str[c] == "1":
				img.fill_rect(Rect2i(ox + c * px_scale, oy + r * px_scale, px_scale, px_scale), col)

func get_top_texture(hurt: bool = false) -> Texture2D:
	if hurt:
		if _top_bust_hurt_tex != null:
			return _top_bust_hurt_tex
		var raw_hurt: Texture2D = enemy_data.get("fight_hurt_texture")
		if raw_hurt:
			_top_bust_hurt_tex = _to_bust_texture(raw_hurt)
			return _top_bust_hurt_tex
	if _top_bust_tex != null:
		return _top_bust_tex
	return enemy_data.get("fight_texture")

func should_play_demo(demo_id: String) -> bool:
	if demo_id in GameState.seen_tutorials:
		return false
	GameState.seen_tutorials.append(demo_id)
	return true

func _center_undertale_layout() -> void:
	var vp: Vector2 = size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
	var usable_top: float = 52.0
	var usable_bottom: float = vp.y - 128.0 # room for slap meter + HP bar + buttons
	var usable_h: float = maxf(usable_bottom - usable_top, 420.0)

	var center_x: float = vp.x * 0.5
	var stack_gap: float = 10.0
	var enemy_h: float = clampf(usable_h - DEFAULT_BOX_SIZE.y - stack_gap, 185.0, 236.0)
	var enemy_sz := Vector2(300.0, enemy_h)
	var stack_h: float = enemy_sz.y + stack_gap + DEFAULT_BOX_SIZE.y
	var stack_top: float = usable_top + (usable_h - stack_h) * 0.5

	box_home_center = Vector2(center_x, stack_top + enemy_sz.y + stack_gap + DEFAULT_BOX_SIZE.y * 0.5)
	base_enemy_top_pos = Vector2(center_x - enemy_sz.x * 0.5, stack_top)

	enemy_top_sprite.anchor_left = 0.0
	enemy_top_sprite.anchor_right = 0.0
	enemy_top_sprite.anchor_top = 0.0
	enemy_top_sprite.anchor_bottom = 0.0
	enemy_top_sprite.size = enemy_sz
	enemy_top_sprite.pivot_offset = Vector2(enemy_sz.x * 0.5, enemy_sz.y)
	if not intro_animating:
		enemy_top_sprite.position = base_enemy_top_pos + enemy_act_offset

	if is_instance_valid(muted_badge):
		muted_badge.position = Vector2(enemy_top_sprite.size.x * 0.5 - 32.0, -24.0)

	banter_bubble.anchor_left = 0.0
	banter_bubble.anchor_right = 0.0
	banter_bubble.anchor_top = 0.0
	banter_bubble.anchor_bottom = 0.0
	banter_bubble.position = Vector2(minf(center_x + 118.0, vp.x - 282.0 - 180.0), stack_top + 20.0)
	banter_bubble.set_meta("orig_x", banter_bubble.position.x)

	dodge_box.anchor_left = 0.0
	dodge_box.anchor_right = 0.0
	dodge_box.anchor_top = 0.0
	dodge_box.anchor_bottom = 0.0
	if not in_dodge_phase and not is_instance_valid(box_tween):
		var half_sz: Vector2 = DEFAULT_BOX_SIZE * 0.5
		dodge_box.offset_left = box_home_center.x - half_sz.x
		dodge_box.offset_right = box_home_center.x + half_sz.x
		dodge_box.offset_top = box_home_center.y - half_sz.y
		dodge_box.offset_bottom = box_home_center.y + half_sz.y
		box_bullets.position = dodge_box.position
		if not soul_player.visible:
			soul_player.position = box_home_center

	_place_box_hp()

func reset_enemy_sprite_pose() -> void:
	if enemy_top_sprite.has_meta("act_tw"):
		var old_tw = enemy_top_sprite.get_meta("act_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	enemy_act_offset = Vector2.ZERO
	enemy_top_sprite.scale = Vector2.ONE
	enemy_top_sprite.rotation = 0.0
	enemy_top_sprite.modulate = Color.WHITE
	enemy_top_sprite.pivot_offset = Vector2(enemy_top_sprite.size.x * 0.5, enemy_top_sprite.size.y)
	enemy_top_sprite.position = base_enemy_top_pos

# Player HP bar: sits right above the Slap/Talk buttons so the MC's health is always obvious.
func _build_box_hp() -> void:
	box_hp_root = Control.new()
	box_hp_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.z_index = 8
	box_hp_root.pivot_offset = Vector2(BOX_HP_W * 0.5, 7.0)
	undertale_view.add_child(box_hp_root)
	box_hp_label = Label.new()
	box_hp_label.add_theme_font_size_override("font_size", 14)
	box_hp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	box_hp_label.add_theme_constant_override("outline_size", 3)
	box_hp_label.position = Vector2(-88, -3)
	box_hp_label.size = Vector2(82, 20)
	box_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box_hp_root.add_child(box_hp_label)
	var bg := ColorRect.new()
	bg.size = Vector2(BOX_HP_W, 14)
	bg.color = Color(0.12, 0.14, 0.2)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(bg)
	box_hp_ghost = ColorRect.new() # white chunk that drains after a hit = "how much you just lost"
	box_hp_ghost.size = Vector2(BOX_HP_W, 14)
	box_hp_ghost.color = Color(1.0, 0.95, 0.85)
	box_hp_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_hp_root.add_child(box_hp_ghost)
	box_hp_fill = ColorRect.new()
	box_hp_fill.size = Vector2(BOX_HP_W, 14)
	box_hp_fill.color = HP_PLAYER_GOLD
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
	box_hp_label.text = "HP %d/%d" % [hp, max_hp]
	var low: bool = frac <= 0.25
	_kill_tween(_box_hp_color_tween)
	_box_hp_color_tween = null
	box_hp_fill.color = HP_RED if low else HP_PLAYER_GOLD
	box_hp_label.modulate = Color(1.0, 0.4, 0.4) if low else Color(1, 1, 1)
	box_hp_fill.size.x = BOX_HP_W * frac
	if box_hp_shown == -1 or hp > box_hp_shown:
		_kill_tween(_box_hp_ghost_tween)
		_box_hp_ghost_tween = null
		box_hp_ghost.size.x = BOX_HP_W * frac # first show or healed: no drain
	elif hp < box_hp_shown:
		_kill_tween(_box_hp_ghost_tween)
		_box_hp_ghost_tween = box_hp_ghost.create_tween()
		_box_hp_ghost_tween.tween_interval(0.35)
		_box_hp_ghost_tween.tween_property(box_hp_ghost, "size:x", BOX_HP_W * frac, 0.45).set_ease(Tween.EASE_OUT)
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
		if box_hp_fill:
			box_hp_fill.modulate = Color.WHITE
	if on and box_hp_fill and not box_hp_fill.has_meta("pulse"):
		# Low HP: the bar itself throbs too, not just the screen edges
		var pt := box_hp_fill.create_tween().set_loops()
		pt.tween_property(box_hp_fill, "modulate", Color(1.6, 1.3, 1.3), 0.3)
		pt.tween_property(box_hp_fill, "modulate", Color.WHITE, 0.3)
		box_hp_fill.set_meta("pulse", pt)
	elif not on and box_hp_fill and box_hp_fill.has_meta("pulse"):
		var old_pt = box_hp_fill.get_meta("pulse")
		if old_pt is Tween and (old_pt as Tween).is_valid():
			(old_pt as Tween).kill()
		box_hp_fill.remove_meta("pulse")
		box_hp_fill.modulate = Color.WHITE

func _place_box_hp() -> void:
	if box_hp_root == null:
		return
	var slap_bar_showing: bool = slap_meter_box != null and slap_meter_box.visible
	box_hp_root.visible = true
	var vp: Vector2 = size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
	var cx: float = vp.x * 0.5
	var row_y: float = vp.y - 44.0 if (no_box_mode or not dodge_box.visible) else vp.y - 91.0
	if slap_bar_showing and not (no_box_mode or not dodge_box.visible):
		box_hp_root.position = Vector2(cx - 14.0 - BOX_HP_W, row_y)
		slap_meter_box.position = Vector2(cx + 14.0, row_y - 3.0)
	else:
		box_hp_root.position = Vector2(cx - 37.0, row_y)
	box_hp_root.set_meta("home", box_hp_root.position)

func _process(delta: float) -> void:
	if not undertale_view.visible or battle_over or intro_animating:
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
		intro_animating = true
		enemy_top_sprite.position = base_enemy_top_pos + Vector2(0, 220)
		var slide := create_tween()
		slide.tween_property(enemy_top_sprite, "position", base_enemy_top_pos, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await slide.finished
		intro_animating = false
		if _leaving or not is_inside_tree() or battle_over:
			return

	var intro_key: String = "intro_" + str(enemy_data.get("id", ""))
	if not (intro_key in GameState.seen_tutorials):
		var lines := _format_lines(enemy_data.get("starter_dialogue", ["Let's fight!"]))
		await DialogueBox.start_dialogue(lines)
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return
		if intro_key != "intro_":
			GameState.seen_tutorials.append(intro_key)

	# Intern Sam fake-out: forfeits right after starter dialogue
	if enemy_data.get("forfeit_immediately", false):
		await get_tree().create_timer(0.8, false).timeout
		if _leaving or not is_inside_tree() or battle_over:
			return
		await DialogueBox.start_dialogue([
			{"speaker": enemy_data.get("name", "Intern Sam"), "text": "Actually, I saw what you just did to Sara. I'm going on lunch."}
		])
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return
		intro_animating = true
		var leave := create_tween()
		leave.tween_property(enemy_top_sprite, "position:x", base_enemy_top_pos.x + 520.0, 0.55)
		leave.parallel().tween_property(enemy_top_sprite, "modulate:a", 0.0, 0.5)
		await leave.finished
		intro_animating = false
		if _leaving or not is_inside_tree() or battle_over:
			return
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

func _intensity_ramp(turn_in_phase: int) -> float:
	var style: String = str(enemy_data.get("personality_style", ""))
	if not INTENSITY_RAMP.has(style):
		return 1.0
	var by_phase: Dictionary = INTENSITY_RAMP[style]
	if not by_phase.has(current_phase):
		return 1.0
	var steps: Array = by_phase[current_phase]
	if steps.is_empty():
		return 1.0
	return float(steps[mini(turn_in_phase, steps.size() - 1)])

func _start_enemy_turn() -> void:
	if _leaving or not is_inside_tree() or battle_over:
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
	coffee_used_this_turn = false
	maze_retry_pending = false

	var active_attacks: Array = _get_active_attacks()
	if active_attacks.is_empty():
		active_attacks = ["horizontal_wave"]
	var idx: int = phase_turn_index % active_attacks.size()
	var turn_in_phase: int = phase_turn_index
	var current_attack: String = "janitor_wipe" if enemy_data.get("undodgeable", false) else str(active_attacks[idx])
	var is_maze_turn: bool = "office_maze" in current_attack

	# Talk-First-Then-Attack: show attack callout before bullets spawn
	BossPresentation.update_side_status(self)
	var callout: String = _pick_turn_callout(idx, current_attack)
	if callout != "":
		await BossPresentation.show_banter_and_wait(self, callout)
	else:
		banter_bubble.visible = false

	if _leaving or not is_inside_tree() or battle_over:
		return

	if not phase_2_box_open:
		await reset_dodge_box(0.0)
	else:
		set_no_box_mode(true)
	if _leaving or not is_inside_tree() or battle_over:
		return
	soul_player.position = box_to_view(dodge_box.size * 0.5)
	soul_player.visible = true
	in_dodge_phase = true

	var style: String = str(enemy_data.get("personality_style", ""))
	if current_phase == 1 and phase_turn_index == 0:
		if style == "finance":
			await BossPresentation.play_gimmick_demo(self, "demo_finance_p1")
		elif style == "manager":
			await BossPresentation.play_gimmick_demo(self, "demo_manager_p1")
		if _leaving or not is_inside_tree() or battle_over:
			return

	turn_index += 1
	phase_turn_index += 1
	BossPresentation.update_side_status(self)

	if tutorial_active and not tutorial_dodge_shown:
		tutorial_dodge_shown = true
		is_first_tutorial_dodge = true
		_show_tutorial_note("* Move with [color=#ffd84d]WASD / Arrows[/color] - [color=#7dd3fc]CYAN = FREEZE![/color]   [color=#fb923c]ORANGE = MOVE![/color]")
		var wait_t: float = 0.0
		var moved_once: bool = false
		var post_move_t: float = 0.0
		while wait_t < 2.2 and not _leaving and is_inside_tree() and not battle_over:
			await get_tree().physics_frame
			if _leaving or not is_inside_tree() or battle_over:
				return
			var dt: float = get_physics_process_delta_time()
			wait_t += dt
			if Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
				moved_once = true
			if moved_once:
				post_move_t += dt
				if post_move_t >= 0.38:
					break
		_hide_tutorial_note()
		if _leaving or not is_inside_tree() or battle_over:
			return

	if phase_2_box_open:
		_enable_phase_2_sprite_target(true)

	var debuffed: bool = next_turn_debuffed
	var speed_override: float = next_turn_speed_mult
	next_turn_debuffed = false
	next_turn_speed_mult = -1.0
	var ramp: float = _intensity_ramp(turn_in_phase)
	if is_maze_turn:
		ramp = minf(ramp, 1.0) # the maze's overtime wall stays fair
	if not is_equal_approx(ramp, 1.0):
		var base_speed: float = speed_override if speed_override > 0.0 else (0.80 if debuffed else 1.0)
		speed_override = clampf(base_speed * ramp, 0.6, 1.35)
	if is_maze_turn and speed_override > 0.0:
		speed_override = minf(speed_override, 1.0)
	var sub_patterns: PackedStringArray = current_attack.split("+", false)
	for p_i in range(sub_patterns.size()):
		if is_turn_ended():
			break
		var sub_pat: String = sub_patterns[p_i].strip_edges()
		if sub_pat.begins_with("stakeholder_"):
			await StakeholderAttacks.run_pattern(self, sub_pat, debuffed, speed_override)
		else:
			await BossAttacks.run_pattern(self, sub_pat, debuffed, speed_override)
		if _leaving or not is_inside_tree() or battle_over:
			return
		if p_i < sub_patterns.size() - 1 and not is_turn_ended():
			_clear_bullets()
			if not phase_2_box_open:
				await reset_dodge_box(0.22)
				if _leaving or not is_inside_tree() or battle_over or is_turn_ended():
					break
			else:
				await get_tree().create_timer(0.22, false).timeout
				if _leaving or not is_inside_tree() or battle_over:
					return

	is_first_tutorial_dodge = false
	_enable_phase_2_sprite_target(false)
	in_dodge_phase = false
	if _leaving or not is_inside_tree() or battle_over:
		return
	reset_enemy_sprite_pose()
	_clear_bullets()
	if enemy_hp > 0 and not battle_over:
		var was_no_box := no_box_mode
		await reset_dodge_box(0.22)
		if _leaving or not is_inside_tree() or battle_over:
			return
		if was_no_box and not battle_over:
			await ease_soul_into_box(0.2)

	if _leaving or not is_inside_tree() or battle_over:
		return

	if GameState.player_hp <= 0:
		_on_player_defeated()
		return

	if turn_hit_cap_reached and not hit_cap_dialogue_shown and not enemy_data.get("hit_cap_dialogue", []).is_empty():
		hit_cap_dialogue_shown = true
		await DialogueBox.start_dialogue(_format_lines(enemy_data["hit_cap_dialogue"]))
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return

	if use_slap_meter and not phase_2_box_open and hits_this_turn == 0 and slap_meter < 100 and not enemy_data.get("undodgeable", false) and not (is_maze_turn and not maze_cleared):
		_add_slap_meter(20, "CLEAN DODGE +20%!", Color(0.45, 0.95, 0.65))

	if is_maze_turn and not maze_cleared and not phase_2_slapped:
		maze_retry_pending = true
		phase_turn_index = max(phase_turn_index - 1, 0)
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Manager"), "text": "You didn't finish the Mandatory All-Hands! Back into the maze!"}])
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return

	# If Phase 2/3 touch-slap happened during the dodge phase, resolve it or win
	if phase_2_slapped:
		if enemy_hp <= 0:
			_on_enemy_defeated()
		else:
			await _check_phase_transitions()
			if _leaving or not is_inside_tree() or battle_over or outcome_played or DialogueBox.last_closed_by_force:
				return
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
		slap_meter_label.text = "S.L.A.P. READY!"
		slap_meter_label.modulate = Color(1.0, 0.9, 0.5)
	else:
		slap_meter_label.text = "S.L.A.P.: %d%%" % slap_meter
		slap_meter_label.modulate = Color(0.45, 0.90, 1.0) # cyan = meter, distinct from gold player HP & red enemy HP

func _add_slap_meter(delta_pct: int, toast_text: String, toast_color: Color, target_view: Control = null, toast_pos: Vector2 = Vector2.ZERO) -> void:
	if not phase_2_box_open:
		slap_meter = clampi(slap_meter + delta_pct, 0, 100)
		_update_slap_meter_ui(true)
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -7.0, 1.32 if slap_meter >= 100 else 1.05)
	BossPresentation.update_side_status(self)
	if toast_text != "":
		var final_toast: String = toast_text
		if phase_2_box_open:
			final_toast = "CALMED (0.80x)" if delta_pct <= 50 else "PROVOKED (1.28x)"
		var view_ctrl: Control = target_view if target_view != null else undertale_view
		var pos: Vector2 = toast_pos if toast_pos != Vector2.ZERO else (slap_meter_box.position + Vector2(slap_meter_box.size.x * 0.5, -18.0) if slap_meter_box else Vector2(576.0, 520.0))
		_show_floating_toast(final_toast, pos, toast_color, 0.95, view_ctrl, 16)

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
	_menu_action_locked = false
	GameState.suppress_ui_sfx_for()
	undertale_view.visible = true
	pokemon_view.visible = false
	BossPresentation.update_side_status(self)
	banter_bubble.visible = false
	soul_player.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	if slap_meter_box:
		slap_meter_box.visible = use_slap_meter and not phase_2_box_open
	attack_menu.modulate = Color.WHITE
	talk_button.disabled = false
	if coffee_button:
		coffee_button.visible = thermos_available
		if coffee_sips_left <= 0:
			coffee_button.text = "COFFEE (0)"
		elif coffee_used_this_turn:
			coffee_button.text = "USED"
		elif GameState.player_hp >= GameState.player_max_hp:
			coffee_button.text = "FULL HP"
		else:
			coffee_button.text = "COFFEE (%d)" % coffee_sips_left
		coffee_button.disabled = coffee_sips_left <= 0 or coffee_used_this_turn or GameState.player_hp >= GameState.player_max_hp
	attack_menu.visible = true
	if phase_2_box_open:
		_stop_slap_pulse()
		slap_button.disabled = true
		slap_button.text = "WALK UP & SLAP!"
		talk_button.grab_focus()
		_show_tutorial_note("* [color=#60a5fa]FULL SCREEN BREAKOUT![/color]\n* Hit [color=#ffd84d]TALK[/color], then walk up & SLAP HIS LAPTOP!")
	elif maze_retry_pending:
		_stop_slap_pulse()
		slap_button.disabled = true
		slap_button.text = "MAZE FIRST!"
		talk_button.grab_focus()
		_show_tutorial_note("* Mandatory All-Hands not cleared!\n* Drink [color=#4ade80]COFFEE[/color] if needed, then [color=#ffd84d]TALK[/color] to re-enter the maze.")
	elif use_slap_meter:
		if slap_meter >= 100:
			slap_button.disabled = false
			slap_button.text = "S.L.A.P.!"
			_start_slap_pulse()
			slap_button.grab_focus()
		else:
			_stop_slap_pulse()
			slap_button.disabled = true
			slap_button.text = "S.L.A.P. (%d%%)" % slap_meter
			talk_button.grab_focus()
		if tutorial_active:
			if turn_index == 0:
				_show_tutorial_note("* [color=#ffd84d]S.L.A.P.[/color] (Severance Leverage & Aggression Pulse) unlocks at [color=#ffd84d]100%[/color].\n\n* Choose [color=#ffd84d]TALK[/color] to fill the meter.")
			elif slap_meter >= 100 and not tutorial_slap_shown:
				tutorial_slap_shown = true
				_show_tutorial_note("* S.L.A.P. full! Guard is down.\n\n* Hit [color=#ffd84d]S.L.A.P.![/color] to deal [color=#ff6b6b]20 DMG[/color].")
			else:
				_hide_tutorial_note()
		elif thermos_available and not ("tut_thermos_battle" in GameState.seen_tutorials):
			GameState.seen_tutorials.append("tut_thermos_battle")
			var refill_sips: int = 3 if GameState.has_flag("srv_extra_espresso") else 2
			_show_tutorial_note("* [color=#4ade80]Breakroom Thermos[/color] equipped!\n\n* Use [color=#ffd84d]COFFEE[/color] anytime to heal +30 HP (auto-refills %d sips every fight)." % refill_sips)
		else:
			_hide_tutorial_note()
	else:
		_stop_slap_pulse()
		slap_button.disabled = false
		slap_button.text = "S.L.A.P."
		slap_button.grab_focus()

func _pick_turn_callout(attack_idx: int, attack_name: String) -> String:
	var attack_banter: Array = enemy_data.get("attack_banter", [])
	if attack_name == "tutorial_cone" and turn_index > 1:
		var fs_idx: int = enemy_data.get("attacks", []).find("flashlight_sweep")
		if fs_idx >= 0 and fs_idx < attack_banter.size() and str(attack_banter[fs_idx]) != "":
			return str(attack_banter[fs_idx])
	elif current_phase == 1 and attack_idx < attack_banter.size() and str(attack_banter[attack_idx]) != "":
		return str(attack_banter[attack_idx])
	var first_move := attack_name.split("+")[0].strip_edges()
	match first_move:
		"stock_line":
			return "GREEN IS SAFE - RED HURTS! WATCH THE PEN!"
		"bear_and_bull":
			return "BULLS CHARGE SIDEWAYS, BEARS SLAM DOWN!"
		"spreadsheet_rain":
			return "SPREADSHEET RAIN! STAND IN THE GREEN SAFE COLUMN!"
		"candlestick_waves":
			return "CANDLESTICKS INCOMING! FOLLOW THE SAFE LANE!"
		"micromanage_shrink":
			return "MICROMANAGEMENT! I'M WATCHING EVERY PIXEL!"
		"market_crash":
			return "WATCH THE LINE! GREEN IS SAFE - AND MOVE ON THE BULL RUN!"
		"insider_trading":
			return "INSIDER TRADING! STEP OUT OF THE TAPE LINE - FREEZE ON CYAN!"
		"margin_call":
			return "MARGIN CALL! WATCH THE WALLS AND COLOR SWEEPS!"
		"calendar_blocks":
			return "KEEP IT TIGHT! BLOCKING OFF YOUR CALENDAR!"
		"rush_orders":
			return "RUSH ORDERS! CYAN IS ON HOLD, ORANGE IS STAND-UP!"
		"double_booked":
			return "DOUBLE-BOOKED! FIND THE FREE SLOT!"
		"mute_all":
			return "MUTING ALL PARTICIPANTS! FREEZE ON CYAN!"
		"screen_share_crop":
			return "Q3 RESTRUCTURING! CROPPING YOUR SCREEN!"
		"cursor_drag":
			return "DRAGGING YOU INTO A QUICK ALIGNMENT CALL!"
		"double_infinity", "infinity", "infinity_top", "infinity_bottom":
			return "CAN YOU DODGE INFINITE SYNERGY?!"
		"ceo_synergy":
			return "STEP INTO THE SYNERGY EYE!"
		"restructuring":
			return "Q3 RESTRUCTURING! TIME TO TRIM THE FAT!"
		"executive_review":
			return "NO MORE SCREEN-SHARING! COME SAY THAT TO MY FACE!"
		"wall_slam":
			return "MARGIN CALL! WATCH EVERY WALL!"
		"audit_waves":
			return "CYAN MEANS FREEZE! ORANGE MEANS KEEP MOVING!"
		"office_maze":
			return "MANDATORY ALL-HANDS! GRAB THE KEY AND ESCAPE OVERTIME!"
		"blame_game":
			return "READ MY EXCUSE - OR CHECK IF I'M SHAKING!"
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
		soul_player.set_meta("real_speed", 0.0)
		_update_soul_anim(Vector2.ZERO)
		return

	var prev_pos: Vector2 = soul_player.position
	invuln_timer = DodgeArena.step_soul(soul_player, invuln_timer, delta, SOUL_SPEED, 0.25)
	_clamp_soul()
	soul_player.set_meta("real_speed", (soul_player.position - prev_pos).length() / maxf(delta, 0.0001))
	_update_soul_anim(Input.get_vector("move_left", "move_right", "move_up", "move_down"))
	# Continuous check for Cyan (stand still) / Orange (keep moving) beams
	DodgeArena.check_color_bullets(color_bullets, soul_player, enemy_data.get("damage", 15), self)

func _update_soul_anim(dir: Vector2) -> void:
	soul_facing = DodgeArena.update_soul_anim(soul_player, dir, soul_facing)

func register_color_bullet(area: Area2D) -> void:
	color_bullets.append(area)

func is_bullet_hit_valid(bullet: Area2D) -> bool:
	return DodgeArena.is_bullet_hit_valid(bullet, soul_player)

func shake_box(strength: float = 5.0, duration: float = 0.14) -> void:
	shake_tween = DodgeArena.shake_target(undertale_view, shake_tween, strength, duration)

func _show_floating_toast(text: String, pos: Vector2, color: Color, life: float = 0.75, target_view: Control = null, font_sz: int = 16) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.modulate = color
	lbl.z_index = 20
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var parent_ctrl: Control = target_view if target_view != null else undertale_view
	parent_ctrl.add_child(lbl)
	var lbl_w: float = maxf(lbl.get_minimum_size().x, 120.0)
	var lbl_h: float = float(font_sz + 8)
	lbl.size = Vector2(lbl_w, lbl_h)
	lbl.position = pos - Vector2(lbl_w * 0.5, lbl_h * 0.5)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, life)
	tw.tween_property(lbl, "modulate:a", 0.0, life)
	tw.chain().tween_callback(lbl.queue_free)

func box_to_view(local_pos: Vector2) -> Vector2:
	return dodge_box.position + local_pos

func view_to_box(view_pos: Vector2) -> Vector2:
	return view_pos - dodge_box.position

func _clamp_soul() -> void:
	DodgeArena.clamp_soul(soul_player, get_viewport_rect().size, dodge_box, no_box_mode, box_sides, SOUL_RADIUS, 8.0)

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

func set_dodge_box(center_offset: Vector2, target_size: Vector2, duration: float = 0.3, carry_soul: bool = false) -> void:
	await DodgeArena.set_dodge_box(self, center_offset, target_size, duration, carry_soul)

func reset_dodge_box(duration: float = 0.2) -> void:
	set_no_box_mode(false)
	# The box always comes back whole. The Phase 3 walk-up to the C.E.O. happens during
	# Executive Review, which drops the box entirely (no-box mode), so it doesn't need the top open.
	set_box_top_open(false)
	await set_dodge_box(Vector2.ZERO, DEFAULT_BOX_SIZE, duration)

func ease_soul_into_box(duration: float = 0.2) -> void:
	var target := box_to_view(dodge_box.size * 0.5)
	var tw := create_tween()
	tw.tween_property(soul_player, "position", target, duration)
	await tw.finished

func is_turn_ended() -> bool:
	return battle_over or phase_2_slapped or turn_hit_cap_reached or not in_dodge_phase

func damage_player(amount: int) -> void:
	if invuln_timer > 0.0 or battle_over or turn_hit_cap_reached or (phase_2_slapped and enemy_hp <= 0):
		return
	hits_this_turn += 1
	invuln_timer = 0.5
	_play_sfx(hurt_sfx)
	GameState.player_hp = max(GameState.player_hp - amount, 0)
	_update_hud()
	# Make the hit impossible to miss: flash, shake, number, HUD pulse
	FX.player_hit(self, undertale_view, soul_player, amount)
	shake_box(8.0, 0.2)
	if box_hp_root:
		# HP bar reacts: white flash, pop and a sideways shake (the lost chunk drains after)
		box_hp_root.scale = Vector2(1.12, 1.35)
		box_hp_root.create_tween().tween_property(box_hp_root, "scale", Vector2.ONE, 0.25)
		_kill_tween(_box_hp_color_tween)
		box_hp_fill.color = Color(1, 1, 1)
		_box_hp_color_tween = box_hp_fill.create_tween()
		_box_hp_color_tween.tween_property(box_hp_fill, "color", HP_RED, 0.25)
		var home: Vector2 = box_hp_root.get_meta("home", box_hp_root.position)
		var st := box_hp_root.create_tween()
		for i in range(4):
			st.tween_property(box_hp_root, "position", home + Vector2(7.0 if i % 2 == 0 else -7.0, 0), 0.04)
		st.tween_property(box_hp_root, "position", home, 0.04)

	if GameState.player_hp <= 0:
		battle_over = true
		in_dodge_phase = false
		if not enemy_data.get("undodgeable", false):
			_clear_bullets() # keep the Janitor's flood on screen so it flows into the Lobby wave
		_on_player_defeated()
		return

	if hits_this_turn >= 4 and not phase_2_box_open:
		turn_hit_cap_reached = true

func _clear_bullets() -> void:
	DodgeArena.clear_bullets(color_bullets, box_bullets, arena_bullets)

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
			invuln_timer = 1.0
			in_dodge_phase = false
			enemy_hp -= SLAP_DAMAGE # Matches C.E.O. phase_3_hp_threshold = 20; update if threshold rises.
			_play_sfx(slap_sfx)
			_update_hud()
			var hit_pos := enemy_top_sprite.position + enemy_top_sprite.size * 0.5
			FX.burst(undertale_view, hit_pos, Color(1.0, 0.85, 0.35), 22, 260.0, 6.0, 0.4)
			shake_box(9.0, 0.22)
			FX.hitstop(self, 0.08)
			_show_floating_toast("-%d" % SLAP_DAMAGE, enemy_top_sprite.position + Vector2(enemy_top_sprite.size.x * 0.5, 24.0), Color(1.0, 0.3, 0.3), 0.85, undertale_view, 22)
			_play_top_hit_flash()
	)
	enemy_top_sprite.add_child(phase_2_touch_area)

func _play_top_hit_flash() -> void:
	var hurt_tex: Texture2D = get_top_texture(true)
	var normal_tex: Texture2D = get_top_texture(false)
	if hurt_tex:
		enemy_top_sprite.texture = hurt_tex
	enemy_top_sprite.modulate = Color(1.0, 0.25, 0.25)
	await get_tree().create_timer(0.22, false).timeout
	if _leaving or not is_inside_tree():
		return
	if is_instance_valid(enemy_top_sprite):
		enemy_top_sprite.modulate = Color.WHITE
		if enemy_hp > 0 and normal_tex:
			enemy_top_sprite.texture = normal_tex

# ==============================================================================
# 3. PLAYER TURN (SLAP vs. MULTI-SEQUENCE TALK)
# ==============================================================================
func _on_slap_pressed() -> void:
	if _menu_action_locked or battle_over or outcome_played:
		return
	_menu_action_locked = true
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
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return
		_start_enemy_turn()
		return

	undertale_view.visible = false
	pokemon_view.visible = true

	var dealt_damage: int = SLAP_DAMAGE
	var used_baton_crit: bool = false
	if GameState.has_baton and not (enemy_data.get("dodges_first_slap", false) and not dodged_first_slap):
		if not ("tut_baton" in GameState.seen_tutorials):
			# First S.L.A.P. with the Security Baton: explain the timing bar once
			GameState.seen_tutorials.append("tut_baton")
			await DialogueBox.start_dialogue([
				{"speaker": "", "text": "You grip Carl's Security Baton. Time to make this S.L.A.P. count."},
				{"speaker": "", "text": "A timing bar will slide across. Press SPACE while the cursor is inside the [color=#ffd84d]GOLD[/color] zone for a [color=#ffd84d]BATON CRIT[/color] (extra damage)."},
				{"speaker": "", "text": "The [color=#60a5fa]BLUE[/color] zone is a solid hit. Too early, too late or no press at all still lands a standard slap. It's quick, so watch closely!"},
			])
			if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
				return
			await get_tree().create_timer(0.3, false).timeout
			if _leaving or not is_inside_tree() or battle_over:
				return
		var bat_res := await _run_baton_timing_bar()
		if _leaving or not is_inside_tree() or battle_over:
			return
		dealt_damage = int(bat_res["damage"])
		used_baton_crit = bool(bat_res["crit"])
	else:
		if slap_anim.sprite_frames and slap_anim.sprite_frames.has_animation("slap"):
			slap_anim.visible = true
			slap_anim.play("slap")
			if not slap_anim.sprite_frames.get_animation_loop("slap"):
				await slap_anim.animation_finished
			else:
				await get_tree().create_timer(0.25, false).timeout
			if _leaving or not is_inside_tree() or battle_over:
				return
			slap_anim.visible = false
		else:
			var impact_pos: Vector2 = enemy_far_sprite.position + (enemy_far_sprite.size * enemy_far_sprite.scale) * 0.5
			FX.burst(pokemon_view, impact_pos, Color(1.0, 0.92, 0.4), 18, 260.0, 6.0, 0.32)
			FX.ping(pokemon_view, impact_pos, Color(1.0, 0.95, 0.7), 64.0, 0.24, 4.0)
			if screen_flash:
				screen_flash.color = Color(1.0, 1.0, 1.0, 0.28)
				screen_flash.visible = true
				var ftw := screen_flash.create_tween()
				ftw.tween_property(screen_flash, "color:a", 0.0, 0.14)
				ftw.tween_callback(func(): screen_flash.visible = false)
			await get_tree().create_timer(0.14, false).timeout
	if _leaving or not is_inside_tree() or battle_over or outcome_played:
		return

	if enemy_data.get("dodges_first_slap", false) and not dodged_first_slap:
		dodged_first_slap = true
		var orig_x: float = enemy_far_sprite.position.x
		GameState.play_sfx_path("res://assets/audio/sfx/Finance_Pull-Attack.wav", -8.0)
		var dodge_tw := create_tween()
		dodge_tw.tween_property(enemy_far_sprite, "position:x", orig_x + 115.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await dodge_tw.finished
		if _leaving or not is_inside_tree() or battle_over:
			return
		_show_floating_toast("MISS!", enemy_far_sprite.position + enemy_far_sprite.size * 0.5 + Vector2(0, -30), Color(1.0, 0.85, 0.25), 0.75, pokemon_view, 20)
		await get_tree().create_timer(0.32, false).timeout
		if _leaving or not is_inside_tree() or battle_over:
			return
		var back_tw := create_tween()
		back_tw.tween_property(enemy_far_sprite, "position:x", orig_x, 0.14)
		await back_tw.finished
		if _leaving or not is_inside_tree() or battle_over:
			return
		await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Finance Guy"), "text": "Missed! Hedge fund reflexes, baby."}])
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return
		_start_enemy_turn()
		return

	if enemy_data.get("break_box_in_phase_3", false) and current_phase < 3:
		enemy_hp = maxi(enemy_hp - dealt_damage, 1)
	else:
		enemy_hp -= dealt_damage
	slap_count += 1
	if use_slap_meter:
		slap_meter = 0
		_update_slap_meter_ui(true)
	_play_sfx(slap_sfx)
	_update_hud()
	var toast_txt: String = "BATON CRIT! -%d" % dealt_damage if used_baton_crit else "-%d" % dealt_damage
	var toast_col: Color = Color(1.0, 0.9, 0.3) if used_baton_crit else Color(1.0, 0.3, 0.3)
	_show_floating_toast(toast_txt, enemy_far_sprite.position + enemy_far_sprite.size * 0.5 + Vector2(0, -30), toast_col, 0.85, pokemon_view, 24 if used_baton_crit else 22)
	if used_baton_crit:
		GameState.play_sfx_path("res://assets/audio/sfx/Hit_Critical.wav", -6.0)
		FX.burst(pokemon_view, enemy_far_sprite.position + enemy_far_sprite.size * 0.5, Color(1.0, 0.92, 0.32), 26, 300.0, 7.0, 0.42)
		if screen_flash:
			screen_flash.color = Color(1.0, 0.92, 0.45, 0.34)
			screen_flash.visible = true
			var cftw := screen_flash.create_tween()
			cftw.tween_property(screen_flash, "color:a", 0.0, 0.18)
			cftw.tween_callback(func(): screen_flash.visible = false)
		FX.hitstop(self, 0.08)
	await BossPresentation.play_hit_effect(self, enemy_far_sprite)
	if _leaving or not is_inside_tree() or battle_over or outcome_played:
		return

	if enemy_hp <= 0:
		_on_enemy_defeated()
		return

	# Story dialogue tied to SLAP progress so SLAP-only players still get the story
	var story_lines: Array = enemy_data.get("slap_story_dialogue", [])
	if slap_count - 1 < story_lines.size() and str(story_lines[slap_count - 1]) != "":
		await DialogueBox.start_dialogue(_parse_talk_sequence(str(story_lines[slap_count - 1])))
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return

	# Optional low-HP dialogue beat
	var low_lines: Array = enemy_data.get("low_hp_dialogue", [])
	if not low_hp_played and enemy_hp <= enemy_max_hp * 0.5 and not low_lines.is_empty():
		low_hp_played = true
		await DialogueBox.start_dialogue(_format_lines(low_lines))
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return

	await _check_phase_transitions()
	if _leaving or not is_inside_tree() or battle_over or outcome_played or DialogueBox.last_closed_by_force:
		return
	_start_enemy_turn()

func _check_phase_transitions() -> void:
	if _leaving or not is_inside_tree() or battle_over:
		return
	var style: String = str(enemy_data.get("personality_style", ""))
	var p2_thresh: int = enemy_data.get("phase_2_hp_threshold", 0)
	var p3_thresh: int = enemy_data.get("phase_3_hp_threshold", 0)
	if p2_thresh > 0 and current_phase < 2 and enemy_hp <= p2_thresh:
		current_phase = 2
		phase_turn_index = 0
		in_phase_2 = true
		_update_hud()
		var sub_p2 := "SECOND WIND"
		var acc_p2 := Color(1.0, 0.78, 0.25)
		match style:
			"finance":
				sub_p2 = "AFTER-HOURS TRADING"
				acc_p2 = Color(0.25, 0.95, 0.45)
			"manager":
				sub_p2 = "BACK-TO-BACK MEETINGS"
				acc_p2 = Color(1.0, 0.30, 0.30)
			"ceo":
				sub_p2 = "Q3 RESTRUCTURING"
				acc_p2 = Color(0.35, 0.78, 1.0)
			"stakeholder":
				sub_p2 = "Q5 BOARD REVIEW"
				acc_p2 = Color(0.96, 0.78, 0.24)
		undertale_view.visible = true
		pokemon_view.visible = false
		FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -2.0)
		await BossPresentation.play_phase_cut_in(self, 2, sub_p2, acc_p2)
		if _leaving or not is_inside_tree() or battle_over:
			return
		if style == "ceo":
			await DialogueBox.start_dialogue([{"speaker": "", "text": "Reconnecting..."}])
			if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
				return
		var p2_spicy: Array = enemy_data.get("phase_2_dialogue_spicy", [])
		var p2_lines: Array = p2_spicy if (spicy_talks_used > safe_talks_used and not p2_spicy.is_empty()) else enemy_data.get("phase_2_dialogue", [])
		if not p2_lines.is_empty():
			await DialogueBox.start_dialogue(_format_lines(p2_lines))
			if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
				return
		if enemy_data.get("break_box_in_phase_2", false):
			phase_2_box_open = true
			set_box_top_open(true)
		if style == "finance":
			await BossPresentation.play_gimmick_demo(self, "demo_finance_p2")
		elif style == "ceo":
			await BossPresentation.play_gimmick_demo(self, "demo_ceo_p2")
		if _leaving or not is_inside_tree() or battle_over:
			return
	elif p3_thresh > 0 and current_phase < 3 and enemy_hp <= p3_thresh:
		current_phase = 3
		phase_turn_index = 0
		in_phase_2 = true
		_update_hud()
		if enemy_data.get("break_box_in_phase_3", false):
			phase_2_box_open = true
		undertale_view.visible = true
		pokemon_view.visible = false
		FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -2.0)
		await BossPresentation.play_phase_cut_in(self, 3, "FULL SCREEN BREAKOUT", Color(0.35, 0.88, 1.0))
		if _leaving or not is_inside_tree() or battle_over:
			return
		if style == "ceo":
			await DialogueBox.start_dialogue([{"speaker": "", "text": "Reconnecting..."}])
			if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
				return
		var p3_lines: Array = enemy_data.get("phase_3_dialogue", [])
		if not p3_lines.is_empty():
			await DialogueBox.start_dialogue(_format_lines(p3_lines))
			if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
				return
		if enemy_data.get("break_box_in_phase_3", false):
			await BossPresentation.play_gimmick_demo(self, "demo_ceo_p3")
			if _leaving or not is_inside_tree() or battle_over:
				return

func _on_coffee_pressed() -> void:
	if _menu_action_locked or battle_over or outcome_played or coffee_sips_left <= 0 or coffee_used_this_turn:
		return
	_menu_action_locked = true
	coffee_used_this_turn = true
	FX.sfx("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -4.0)
	attack_menu.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	_stop_slap_pulse()
	coffee_sips_left = max(coffee_sips_left - 1, 0)
	var healed: int = mini(COFFEE_HEAL, GameState.player_max_hp - GameState.player_hp)
	GameState.player_hp += healed
	_update_hud()
	BossPresentation.update_side_status(self)

	undertale_view.visible = false
	pokemon_view.visible = true
	var heal_pos: Vector2 = player_back_sprite.position + player_back_sprite.size * player_back_sprite.scale * 0.5
	_show_floating_toast("+%d HP" % healed, heal_pos + Vector2(0, -36), Color(0.35, 1.0, 0.55), 0.9, pokemon_view, 20)
	FX.burst(pokemon_view, heal_pos, Color(0.35, 1.0, 0.55), 14, 180.0, 5.0, 0.45)
	player_back_sprite.modulate = Color(0.55, 1.45, 0.72)
	player_back_sprite.create_tween().tween_property(player_back_sprite, "modulate", Color.WHITE, 0.35)

	var lines: Array[Dictionary] = [{"speaker": "", "text": "You chug burnt coffee from your Breakroom Thermos. (+%d HP)" % healed}]
	var reaction: String = str(enemy_data.get("coffee_reaction", ""))
	if reaction != "":
		lines.append({"speaker": str(enemy_data.get("name", "Enemy")), "text": reaction})
	await DialogueBox.start_dialogue(lines)
	if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
		return
	_open_attack_menu()

func _on_talk_pressed() -> void:
	if _menu_action_locked or battle_over or outcome_played:
		return
	FX.sfx("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -6.0)
	if use_slap_meter and talk_choice_menu:
		_hide_tutorial_note()
		_stop_slap_pulse()
		slap_button.disabled = true
		talk_button.disabled = true
		if coffee_button:
			coffee_button.disabled = true
		attack_menu.modulate = Color(1, 1, 1, 0.45)
		GameState.suppress_ui_sfx_for()
		talk_choice_menu.visible = true
		if talk_choice_header:
			if is_muted:
				talk_choice_header.text = "LINE BLOCKED - UNMUTE FIRST"
			elif tutorial_active and not ("tut_talk_choices" in GameState.seen_tutorials):
				GameState.seen_tutorials.append("tut_talk_choices")
				talk_choice_header.text = "SAFE (+40% meter, calmer)  vs  SPICY (+100%, faster attack!)"
			else:
				talk_choice_header.text = "CHOOSE YOUR LINE"
		if is_muted:
			if spicy_talk_button:
				spicy_talk_button.visible = false
			if safe_talk_button:
				safe_talk_button.text = "[SPECIAL  *  0%]\n\"UNMUTE YOUR MIC!\"\nBreaks his Zoom mute"
				safe_talk_button.grab_focus()
			return
		if spicy_talk_button:
			spicy_talk_button.visible = true
		var safe_labels: Array = enemy_data.get("safe_talk_labels", [])
		var spicy_labels: Array = enemy_data.get("spicy_talk_labels", [])
		var safe_quote: String = str(safe_labels[clampi(talk_index, 0, safe_labels.size() - 1)]) if not safe_labels.is_empty() else "Reason with him"
		var spicy_quote: String = str(spicy_labels[clampi(spicy_talk_index, 0, spicy_labels.size() - 1)]) if not spicy_labels.is_empty() else "Provoke him"
		if phase_2_box_open:
			if safe_talk_button:
				safe_talk_button.text = "[CALM  *  0.80x]\n\"%s\"\nCalmer enemy attack" % safe_quote
			if spicy_talk_button:
				spicy_talk_button.text = "[PROVOKE  *  1.28x]\n\"%s\"\nFaster attack (hard mode!)" % spicy_quote
		else:
			if safe_talk_button:
				safe_talk_button.text = "[SAFE  *  +40%%]\n\"%s\"\nCalmer enemy attack" % safe_quote
			if spicy_talk_button:
				spicy_talk_button.text = "[SPICY  *  +100%%]\n\"%s\"\nFaster attack!" % spicy_quote
		if safe_talk_button:
			safe_talk_button.grab_focus()
		return

	_menu_action_locked = true
	attack_menu.visible = false
	undertale_view.visible = false
	pokemon_view.visible = true

	var responses: Array = enemy_data.get("talk_responses", ["They ignore you completely."])
	var seq_idx: int = min(talk_index, responses.size() - 1)
	var parsed := _parse_talk_sequence(str(responses[seq_idx]))
	await DialogueBox.start_dialogue(parsed)
	if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
		return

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
	if _menu_action_locked or battle_over or outcome_played or not talk_choice_menu or not talk_choice_menu.visible:
		return
	FX.sfx("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -6.0)
	talk_choice_menu.visible = false
	_open_attack_menu()
	talk_button.grab_focus()

func _on_safe_talk_pressed() -> void:
	if _menu_action_locked or battle_over or outcome_played or not talk_choice_menu or not talk_choice_menu.visible:
		return
	_menu_action_locked = true
	attack_menu.visible = false
	if talk_choice_menu:
		talk_choice_menu.visible = false
	_hide_tutorial_note()
	undertale_view.visible = false
	pokemon_view.visible = true

	if is_muted:
		var boss_name: String = str(enemy_data.get("name", "C.E.O."))
		await DialogueBox.start_dialogue([
			{"speaker": "You", "text": "UNMUTE YOUR MIC! You stole the company we built in a garage!"},
			{"speaker": "", "text": "*silence* - His ON MUTE badge flashes red. Zero audio went through."},
			{"speaker": boss_name, "text": "Wait... were you talking? Hold on... clicking Unmute now."},
			{"speaker": "", "text": "He's unmuted! Now your roasts will actually rattle him."}
		])
		if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
			return
		is_muted = false
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -6.0, 1.15)
		if is_instance_valid(muted_badge):
			FX.burst(undertale_view, enemy_top_sprite.position + Vector2(enemy_top_sprite.size.x * 0.5, -12.0), Color(0.45, 0.92, 1.0), 16, 190.0, 5.0, 0.4)
			muted_badge.queue_free()
		next_turn_debuffed = false
		next_turn_speed_mult = -1.0
		BossPresentation.update_side_status(self)
		_start_enemy_turn()
		return

	var responses: Array = enemy_data.get("talk_responses", [])
	if responses.is_empty():
		responses = ["They shift awkwardly."]
	var seq_idx: int = clampi(talk_index, 0, responses.size() - 1)
	await DialogueBox.start_dialogue(_parse_talk_sequence(str(responses[seq_idx])))
	if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
		return
	talk_index = min(talk_index + 1, responses.size() - 1)
	safe_talks_used += 1

	debuff_applied = true
	next_turn_debuffed = true
	next_turn_speed_mult = 0.80
	_add_slap_meter(40, "+40% RATTLED!", Color(0.45, 0.92, 1.0), pokemon_view, Vector2(520.0, 445.0))
	await get_tree().create_timer(0.38, false).timeout
	if _leaving or not is_inside_tree() or battle_over:
		return
	_start_enemy_turn()

func _on_spicy_talk_pressed() -> void:
	if _menu_action_locked or battle_over or outcome_played or not talk_choice_menu or not talk_choice_menu.visible:
		return
	_menu_action_locked = true
	attack_menu.visible = false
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
	if _leaving or not is_inside_tree() or battle_over or DialogueBox.last_closed_by_force:
		return
	spicy_talk_index = min(spicy_talk_index + 1, responses.size() - 1)
	spicy_talks_used += 1

	next_turn_debuffed = false
	next_turn_speed_mult = 1.28
	_add_slap_meter(100, "+100% FIRED UP!", Color(1.0, 0.55, 0.22), pokemon_view, Vector2(520.0, 445.0))
	await get_tree().create_timer(0.38, false).timeout
	if _leaving or not is_inside_tree() or battle_over:
		return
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
		if _leaving or not is_inside_tree():
			return
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -6.0, 1.15)
	await get_tree().create_timer(0.14, false).timeout
	if _leaving or not is_inside_tree():
		return
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -5.0, 1.35)
	var spicy_defeat: Array = enemy_data.get("defeat_dialogue_spicy", [])
	var raw_defeat: Array = spicy_defeat if (spicy_talks_used > safe_talks_used and not spicy_defeat.is_empty()) else enemy_data.get("defeat_dialogue", ["You defeated me..."])
	var lines := _format_lines(raw_defeat)
	await DialogueBox.start_dialogue(lines)
	if _leaving or not is_inside_tree() or DialogueBox.last_closed_by_force:
		return
	_finish_win_cleanup()

func _finish_win_cleanup() -> void:
	if _leaving or not is_inside_tree() or DialogueBox.last_closed_by_force:
		return
	GameState.player_hp = GameState.player_max_hp
	GameState.defeated_enemies.append(enemy_data.get("id", ""))
	GameState.just_defeated = enemy_data.get("id", "")
	if not bool(enemy_data.get("undodgeable", false)) and not bool(enemy_data.get("forfeit_immediately", false)):
		GameState.record_boss_talks(str(enemy_data.get("id", "")), safe_talks_used, spicy_talks_used)

	if str(enemy_data.get("id", "")) == "stakeholder":
		MetaStore.mark_stakeholder_defeated()
		GameState.selected_ending = "stakeholder"

	var victory_scene: String = enemy_data.get("victory_scene", "")
	if victory_scene != "":
		GameState.has_return_position = false
		get_tree().paused = false
		GameState.change_room(victory_scene, "default")
		return

	var return_path: String = GameState.return_scene_path
	if return_path == "":
		return_path = "res://scenes/MainMenu.tscn"
	var fr: ColorRect = GameState.fade_rect
	if is_instance_valid(fr):
		fr.visible = true
		fr.color = Color(0, 0, 0, 0)
		var fout := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fout.tween_property(fr, "color:a", 1.0, 0.22)
		await fout.finished
		if _leaving or not is_inside_tree():
			if is_instance_valid(fr):
				fr.color.a = 0.0
				fr.visible = false
			return
	get_tree().paused = false
	var err: Error = get_tree().change_scene_to_file(return_path)
	if err != OK:
		if is_instance_valid(fr):
			fr.color.a = 0.0
			fr.visible = false
		push_error("BossBattle: failed to change scene to %s (err=%d)" % [return_path, err])
		return
	if is_instance_valid(fr):
		var fin := fr.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		fin.tween_interval(0.05)
		fin.tween_property(fr, "color:a", 0.0, 0.16)
		fin.tween_callback(func():
			if is_instance_valid(fr):
				fr.visible = false
		)

func _run_baton_timing_bar() -> Dictionary:
	var vp: Vector2 = size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
	var bar_w: float = 320.0
	var bar_h: float = 26.0
	var panel := Control.new()
	panel.position = Vector2(vp.x * 0.5 - bar_w * 0.5, vp.y - 140.0)
	panel.size = Vector2(bar_w, bar_h)
	panel.z_index = 25
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pokemon_view.add_child(panel)

	var hint := FX.outlined_label("SPACE / CLICK: BATON!", 14, Color(1.0, 0.9, 0.35))
	hint.position = Vector2(0.0, -24.0)
	hint.size = Vector2(bar_w, 20.0)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hint)

	var bg := ColorRect.new()
	bg.size = Vector2(bar_w, bar_h)
	bg.color = Color(0.07, 0.08, 0.13, 0.96)
	panel.add_child(bg)

	var good_zone := ColorRect.new()
	good_zone.position = Vector2(bar_w * 0.16, 3.0)
	good_zone.size = Vector2(bar_w * 0.68, bar_h - 6.0)
	good_zone.color = Color(0.24, 0.65, 0.92, 0.38)
	panel.add_child(good_zone)

	var crit_zone := ColorRect.new()
	crit_zone.position = Vector2(bar_w * 0.38, 2.0)
	crit_zone.size = Vector2(bar_w * 0.24, bar_h - 4.0)
	crit_zone.color = Color(1.0, 0.85, 0.25, 0.82)
	panel.add_child(crit_zone)

	var border := ReferenceRect.new()
	border.editor_only = false
	border.border_color = Color(0.95, 0.96, 1.0, 0.9)
	border.border_width = 2.0
	border.size = Vector2(bar_w, bar_h)
	panel.add_child(border)

	var cursor := ColorRect.new()
	cursor.size = Vector2(8.0, bar_h + 6.0)
	cursor.position = Vector2(-4.0, -3.0)
	cursor.color = Color.WHITE
	panel.add_child(cursor)

	var t: float = 0.0
	var dur: float = 0.82
	var frac: float = 0.0
	var pressed: bool = false
	_baton_active = false
	_baton_clicked = false
	await get_tree().physics_frame
	if _leaving or not is_inside_tree() or battle_over:
		if is_instance_valid(panel):
			panel.queue_free()
		return {"damage": SLAP_DAMAGE, "crit": false}
	await get_tree().physics_frame # Avoid consuming the button press that opened the strike (high-Hz safe)
	if _leaving or not is_inside_tree() or battle_over:
		if is_instance_valid(panel):
			panel.queue_free()
		return {"damage": SLAP_DAMAGE, "crit": false}
	_baton_clicked = false
	_baton_active = true
	while t < dur and not _leaving and is_inside_tree() and not battle_over and is_instance_valid(panel):
		await get_tree().physics_frame
		if _leaving or not is_inside_tree() or battle_over or not is_instance_valid(panel):
			break
		t += get_physics_process_delta_time()
		frac = clampf(t / dur, 0.0, 1.0)
		cursor.position.x = frac * bar_w - 4.0
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept") or _baton_clicked:
			pressed = true
			break
	_baton_active = false
	_baton_clicked = false

	var dist: float = absf(frac - 0.5)
	var dmg: int = SLAP_DAMAGE
	var is_crit: bool = false
	if pressed:
		if dist <= 0.12:
			dmg = SLAP_DAMAGE + 8
			is_crit = true
			hint.text = "DIRECT BATON CRIT!"
			hint.modulate = Color(1.0, 0.92, 0.3)
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -8.0, 1.35)
		elif dist <= 0.34:
			dmg = SLAP_DAMAGE + 2
			hint.text = "SOLID HIT!"
			hint.modulate = Color(0.45, 0.95, 1.0)
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -8.0, 1.0)
		else:
			dmg = SLAP_DAMAGE
			hint.text = "GLANCING..."
			GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -9.0, 0.72)
	else:
		hint.text = "TOO SLOW..."
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev1.wav", -9.0, 0.72)
	if _leaving or not is_inside_tree() or battle_over:
		if is_instance_valid(panel):
			panel.queue_free()
		return {"damage": dmg, "crit": is_crit}
	await get_tree().create_timer(0.18, false).timeout
	if is_instance_valid(panel):
		panel.queue_free()
	return {"damage": dmg, "crit": is_crit}

func _on_player_defeated() -> void:
	if outcome_played:
		return
	outcome_played = true
	battle_over = true
	if music_player:
		music_player.stop()

	var enemy_id: String = str(enemy_data.get("id", ""))
	if enemy_data.get("loss_counts_as_cleared", false):
		var lines := _format_lines(enemy_data.get("loss_dialogue", ["Get out of here!"]))
		await DialogueBox.start_dialogue(lines)
		if _leaving or not is_inside_tree() or DialogueBox.last_closed_by_force:
			return
		GameState.player_hp = GameState.player_max_hp
		if enemy_id != "" and not (enemy_id in GameState.defeated_enemies):
			GameState.defeated_enemies.append(enemy_id)
		var loss_scene: String = enemy_data.get("loss_scene", "")
		if loss_scene != "":
			GameState.has_return_position = false
			GameState.change_room(loss_scene, enemy_data.get("loss_spawn_id", "default"),
				enemy_data.get("loss_stair_text", ""), enemy_data.get("loss_start_floor", 0), enemy_data.get("loss_end_floor", 0))
			return
		var return_path: String = GameState.return_scene_path
		if return_path == "":
			return_path = "res://scenes/MainMenu.tscn"
		GameState.change_room(return_path, GameState.next_spawn_id) # fade, then the Lobby wave cutscene
		return

	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -6.0, 0.65)
	var lines := _format_lines(enemy_data.get("loss_dialogue", ["Get out of here!"]))
	await DialogueBox.start_dialogue(lines)
	if _leaving or not is_inside_tree() or DialogueBox.last_closed_by_force:
		return

	var err: Error = get_tree().change_scene_to_file("res://scenes/GameOver.tscn")
	if err != OK:
		push_error("BossBattle: failed to change scene to GameOver.tscn (err=%d)" % err)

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
	return ADMIN_KEYS_ENABLED and OS.has_feature("editor")

func _add_admin_hint() -> void:
	if not _admin_keys_active():
		return
	var hint := Label.new()
	hint.text = "ADMIN: [K] win fight   [L] lose fight"
	hint.modulate = Color(1.0, 0.9, 0.2)
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 8)

func _input(event: InputEvent) -> void:
	if not _baton_active or battle_over or outcome_played or get_tree().paused:
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not event.echo) or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed):
		_baton_clicked = true

func _unhandled_input(event: InputEvent) -> void:
	if outcome_played:
		return
	if talk_choice_menu and talk_choice_menu.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_talk_pressed()
		return
	if event is InputEventKey and event.pressed and not event.echo:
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
