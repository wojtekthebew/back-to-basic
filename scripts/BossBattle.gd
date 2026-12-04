# res://scripts/BossBattle.gd
extends Control

const BossAttacks = preload("res://scripts/BossAttacks.gd")
const BossPresentation = preload("res://scripts/BossPresentation.gd")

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
@onready var banter_label: Label = $UndertaleView/BanterBubble/BanterLabel
@onready var dodge_box: Panel = $UndertaleView/DodgeBox
@onready var soul_player: CharacterBody2D = $UndertaleView/SoulPlayer
@onready var box_bullets: Node2D = $UndertaleView/BoxBullets
@onready var bullet_container: Node2D = $UndertaleView/BoxBullets
@onready var arena_bullets: Node2D = $UndertaleView/ArenaBullets

@onready var attack_menu: HBoxContainer = $AttackMenu
@onready var slap_button: Button = $AttackMenu/SlapButton
@onready var talk_button: Button = $AttackMenu/TalkButton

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
var low_hp_played: bool = false
var in_phase_2: bool = false
var phase_2_box_open: bool = false
var phase_2_slapped: bool = false
var maze_cleared: bool = false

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

const ADMIN_KEYS_ENABLED: bool = true
const SOUL_SPEED: float = 155.0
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
	base_enemy_top_pos = enemy_top_sprite.position

	var tex: Texture2D = enemy_data.get("fight_texture")
	if tex:
		enemy_top_sprite.texture = tex
		enemy_far_sprite.texture = tex

	slap_button.pressed.connect(_on_slap_pressed)
	talk_button.pressed.connect(_on_talk_pressed)

	BossPresentation.apply_theme(self)
	BossPresentation.update_side_status(self)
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
	banter_bubble.visible = false

	if enemy_data.get("intro_slide_in", false):
		enemy_top_sprite.position = base_enemy_top_pos + Vector2(0, 220)
		var slide := create_tween()
		slide.tween_property(enemy_top_sprite, "position", base_enemy_top_pos, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await slide.finished

	var lines := _format_lines(enemy_data.get("starter_dialogue", ["Let's fight!"]))
	await DialogueBox.start_dialogue(lines)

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

	_start_enemy_turn()

func _start_enemy_turn() -> void:
	if battle_over:
		return

	undertale_view.visible = true
	pokemon_view.visible = false
	attack_menu.visible = false
	hits_this_turn = 0
	turn_hit_cap_reached = false
	phase_2_slapped = false

	var active_attacks: Array = enemy_data.get("phase_2_attacks", []) if (in_phase_2 and not enemy_data.get("phase_2_attacks", []).is_empty()) else enemy_data.get("attacks", ["horizontal_wave", "falling_objects"])
	var idx: int = turn_index % active_attacks.size()
	var current_attack: String = "janitor_wipe" if enemy_data.get("undodgeable", false) else active_attacks[idx]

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
	in_dodge_phase = true
	turn_index += 1

	if phase_2_box_open:
		_enable_phase_2_sprite_target(true)

	var debuffed: bool = next_turn_debuffed
	next_turn_debuffed = false
	await BossAttacks.run_pattern(self, current_attack, debuffed)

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

	# If Phase 2 touch-slap happened during the dodge phase, resolve it or win
	if phase_2_slapped:
		if enemy_hp <= 0:
			_on_enemy_defeated()
		else:
			_open_attack_menu()
		return

	_open_attack_menu()

func _open_attack_menu() -> void:
	attack_menu.visible = true
	if in_phase_2 and enemy_data.get("break_box_in_phase_2", false):
		slap_button.disabled = true
		slap_button.text = "WALK TO HIM!"
		talk_button.grab_focus()
	else:
		slap_button.disabled = false
		slap_button.text = "SLAP"
		slap_button.grab_focus()

func _pick_turn_callout(attack_idx: int, attack_name: String) -> String:
	var attack_banter: Array = enemy_data.get("attack_banter", [])
	if not in_phase_2 and attack_idx < attack_banter.size() and str(attack_banter[attack_idx]) != "":
		return str(attack_banter[attack_idx])
	if attack_name == "infinity":
		return "CAN YOU DODGE INFINITE SYNERGY?!"
	var banter_list: Array = enemy_data.get("banter", [])
	if turn_index > 0 and not banter_list.is_empty():
		return str(banter_list[(turn_index - 1) % banter_list.size()])
	return ""

# ==============================================================================
# 2. SOUL MOVEMENT, BOX RESIZE & DAMAGE CAP
# ==============================================================================
func _physics_process(delta: float) -> void:
	box_bullets.position = dodge_box.position
	if not in_dodge_phase:
		return

	if invuln_timer > 0.0:
		invuln_timer -= delta
		soul_player.modulate.a = 0.4 if fmod(invuln_timer, 0.12) > 0.06 else 1.0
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

	if GameState.player_hp <= 0:
		battle_over = true
		in_dodge_phase = false
		_clear_bullets()
		_on_player_defeated()
		return

	if hits_this_turn >= 2:
		turn_hit_cap_reached = true

func _clear_bullets() -> void:
	for child in box_bullets.get_children():
		child.queue_free()
	for child in arena_bullets.get_children():
		child.queue_free()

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

	enemy_hp -= SLAP_DAMAGE
	slap_count += 1
	_play_sfx(slap_sfx)
	_update_hud()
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

	# Optional Phase 2 transition (e.g. C.E.O. Full Screen)
	var p2_thresh: int = enemy_data.get("phase_2_hp_threshold", 0)
	if p2_thresh > 0 and not in_phase_2 and enemy_hp <= p2_thresh:
		in_phase_2 = true
		await DialogueBox.start_dialogue([{"speaker": "", "text": "Reconnecting..."}])
		var p2_lines: Array = enemy_data.get("phase_2_dialogue", [])
		if not p2_lines.is_empty():
			await DialogueBox.start_dialogue(_format_lines(p2_lines))
		if enemy_data.get("break_box_in_phase_2", false):
			phase_2_box_open = true
			set_box_top_open(true)

	_start_enemy_turn()

func _on_talk_pressed() -> void:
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
	if not _admin_keys_active() or outcome_played:
		return
	if event is InputEventKey and event.pressed and not event.echo:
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
