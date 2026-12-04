# res://scripts/BossBattle.gd
extends Control

# --- UI & View References ---
@onready var player_hp_label: Label = $HUD/PlayerBox/PlayerHPLabel
@onready var player_hp_bar: ProgressBar = $HUD/PlayerBox/PlayerHPBar
@onready var enemy_hp_label: Label = $HUD/EnemyBox/EnemyHPLabel
@onready var enemy_hp_bar: ProgressBar = $HUD/EnemyBox/EnemyHPBar

@onready var undertale_view: Control = $UndertaleView
@onready var enemy_top_sprite: TextureRect = $UndertaleView/EnemyTopSprite
@onready var banter_bubble: PanelContainer = $UndertaleView/BanterBubble
@onready var banter_label: Label = $UndertaleView/BanterBubble/BanterLabel
@onready var dodge_box: Panel = $UndertaleView/DodgeBox
@onready var soul_player: CharacterBody2D = $UndertaleView/DodgeBox/SoulPlayer
@onready var bullet_container: Node2D = $UndertaleView/DodgeBox/BulletContainer
@onready var right_wall: CollisionShape2D = $UndertaleView/DodgeBox/Node2D/DodgeBoxBoundry/RightWall
@onready var top_wall: CollisionShape2D = $UndertaleView/DodgeBox/Node2D/DodgeBoxBoundry/TopWall
@onready var bottom_wall: CollisionShape2D = $UndertaleView/DodgeBox/Node2D/DodgeBoxBoundry/BottomWall

@onready var attack_menu: HBoxContainer = $AttackMenu
@onready var slap_button: Button = $AttackMenu/SlapButton
@onready var talk_button: Button = $AttackMenu/TalkButton

@onready var pokemon_view: Control = $PokemonView
@onready var enemy_far_sprite: TextureRect = $PokemonView/EnemyFarSprite
@onready var player_back_sprite: TextureRect = $PokemonView/PlayerBackSprite
@onready var slap_anim: AnimatedSprite2D = $PokemonView/SlapAnimSprite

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
const SLAP_DAMAGE: int = 20
const DEFAULT_BOX_SIZE := Vector2(420.0, 260.0)
const BOX_CENTER_Y := -229.0 # Midpoint of offset_top (-359) and offset_bottom (-99)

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

	_apply_personality_theme()
	_update_hud()
	_add_admin_hint()
	_run_battle_start()

func _apply_personality_theme() -> void:
	var style: String = enemy_data.get("personality_style", "default")
	var border_color := Color(1, 1, 1, 0.85)
	match style:
		"guard": border_color = Color(0.95, 0.82, 0.25)
		"intern": border_color = Color(0.85, 0.68, 0.48)
		"finance": border_color = Color(0.25, 0.9, 0.45)
		"manager":
			border_color = Color(0.95, 0.28, 0.28)
			var bubble_sb := StyleBoxFlat.new()
			bubble_sb.bg_color = Color(0.28, 0.06, 0.08, 0.95)
			bubble_sb.border_color = Color(1.0, 0.35, 0.35)
			bubble_sb.set_border_width_all(2)
			bubble_sb.set_content_margin_all(10)
			banter_bubble.add_theme_stylebox_override("panel", bubble_sb)
		"ceo": border_color = Color(0.32, 0.68, 1.0)

	var box_sb := StyleBoxFlat.new()
	box_sb.bg_color = Color(0.06, 0.06, 0.08, 0.92)
	box_sb.border_color = border_color
	box_sb.set_border_width_all(3)
	dodge_box.add_theme_stylebox_override("panel", box_sb)

	if is_muted:
		muted_badge = Label.new()
		muted_badge.text = "[MUTED]"
		muted_badge.modulate = Color(1.0, 0.35, 0.35)
		muted_badge.position = Vector2(enemy_top_sprite.size.x * 0.5 - 32.0, -24.0)
		enemy_top_sprite.add_child(muted_badge)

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
	var panic_mult: float = 1.8 if enemy_hp <= enemy_max_hp * 0.5 else 1.0
	var style: String = enemy_data.get("personality_style", "default")
	match style:
		"intern":
			enemy_top_sprite.position = base_enemy_top_pos + Vector2(sin(idle_time * 18.0) * 2.5, cos(idle_time * 14.0) * 2.0)
		"finance":
			enemy_top_sprite.position = base_enemy_top_pos + Vector2(0.0, sin(idle_time * 2.6 * panic_mult) * 6.0)
		"manager":
			enemy_top_sprite.position = base_enemy_top_pos + Vector2(0.0, abs(sin(idle_time * 6.0 * panic_mult)) * -5.0)
		"ceo":
			if fmod(idle_time, 2.4) < 0.14:
				enemy_top_sprite.position = base_enemy_top_pos + Vector2(randf_range(-3.0, 3.0), 0.0)
			else:
				enemy_top_sprite.position = base_enemy_top_pos + Vector2(0.0, sin(idle_time * 2.2) * 3.0)
		_:
			enemy_top_sprite.position = base_enemy_top_pos + Vector2(0.0, sin(idle_time * 3.0 * panic_mult) * 3.0)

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
	var callout: String = _pick_turn_callout(idx, current_attack)
	if callout != "":
		await _show_banter_and_wait(callout)
	else:
		banter_bubble.visible = false

	if battle_over:
		return

	await set_dodge_box_size(DEFAULT_BOX_SIZE, 0.0)
	soul_player.position = dodge_box.size * 0.5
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
	await set_dodge_box_size(DEFAULT_BOX_SIZE, 0.2)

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

func _show_banter_and_wait(text: String) -> void:
	banter_label.text = text
	banter_bubble.visible = true
	var pop := create_tween()
	enemy_top_sprite.pivot_offset = enemy_top_sprite.size * 0.5
	pop.tween_property(enemy_top_sprite, "scale", Vector2(1.08, 0.94), 0.08)
	pop.tween_property(enemy_top_sprite, "scale", Vector2.ONE, 0.1)
	if enemy_data.get("personality_style", "") == "manager" and text == text.to_upper():
		var shake := create_tween()
		var ox := banter_bubble.position.x
		shake.tween_property(banter_bubble, "position:x", ox + 6.0, 0.04)
		shake.tween_property(banter_bubble, "position:x", ox - 6.0, 0.04)
		shake.tween_property(banter_bubble, "position:x", ox, 0.04)
	await get_tree().create_timer(1.05).timeout

# ==============================================================================
# 2. SOUL MOVEMENT, BOX RESIZE & DAMAGE CAP
# ==============================================================================
func _physics_process(delta: float) -> void:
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

	if phase_2_box_open:
		var vp := get_viewport_rect().size
		soul_player.global_position = soul_player.global_position.clamp(Vector2(20, 60), vp - Vector2(20, 20))

	var anim := soul_player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames:
		if dir == Vector2.ZERO:
			anim.stop()
			anim.frame = 0
		else:
			var anim_name := "walk_right" if dir.x > 0 else ("walk_left" if dir.x < 0 else ("walk_down" if dir.y > 0 else "walk_up"))
			if anim.sprite_frames.has_animation(anim_name) and (anim.animation != anim_name or not anim.is_playing()):
				anim.play(anim_name)

func set_dodge_box_size(target_size: Vector2, duration: float = 0.3) -> void:
	var half_w := target_size.x * 0.5
	var half_h := target_size.y * 0.5
	right_wall.position.x = target_size.x
	bottom_wall.position.y = target_size.y
	if duration <= 0.0:
		dodge_box.offset_left = -half_w
		dodge_box.offset_right = half_w
		dodge_box.offset_top = BOX_CENTER_Y - half_h
		dodge_box.offset_bottom = BOX_CENTER_Y + half_h
	else:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(dodge_box, "offset_left", -half_w, duration)
		tw.tween_property(dodge_box, "offset_right", half_w, duration)
		tw.tween_property(dodge_box, "offset_top", BOX_CENTER_Y - half_h, duration)
		tw.tween_property(dodge_box, "offset_bottom", BOX_CENTER_Y + half_h, duration)
		await tw.finished
	soul_player.position = soul_player.position.clamp(Vector2(20, 20), target_size - Vector2(20, 20))

func is_turn_ended() -> bool:
	return battle_over or phase_2_slapped or turn_hit_cap_reached or not in_dodge_phase

func damage_player(amount: int) -> void:
	if invuln_timer > 0.0 or battle_over or turn_hit_cap_reached:
		return
	hits_this_turn += 1
	invuln_timer = 0.5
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
	for child in bullet_container.get_children():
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
	_update_hud()
	await _play_pokemon_hit_effect(enemy_far_sprite)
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
			top_wall.set_deferred("disabled", true)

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

func _play_pokemon_hit_effect(target: TextureRect) -> void:
	var orig_pos := target.position
	var hurt_tex: Texture2D = enemy_data.get("fight_hurt_texture")
	var normal_tex: Texture2D = enemy_data.get("fight_texture")
	if hurt_tex:
		target.texture = hurt_tex

	target.modulate = Color(1.0, 0.25, 0.25)
	var shake := create_tween()
	shake.tween_property(target, "position:x", orig_pos.x + 12, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x - 12, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x + 8, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x, 0.05)
	await shake.finished

	target.modulate = Color.WHITE
	if enemy_hp > 0 and normal_tex:
		target.texture = normal_tex

# ==============================================================================
# 4. WIN / LOSS OUTCOMES
# ==============================================================================
func _on_enemy_defeated() -> void:
	if outcome_played:
		return
	outcome_played = true
	battle_over = true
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
