# res://scripts/BossBattle.gd
extends Control

# --- UI & View References ---
@onready var player_hp_label: Label = $HUD/PlayerHPLabel
@onready var enemy_hp_label: Label = $HUD/EnemyHPLabel

@onready var undertale_view: Control = $UndertaleView
@onready var enemy_top_sprite: TextureRect = $UndertaleView/EnemyTopSprite
@onready var banter_bubble: PanelContainer = $UndertaleView/BanterBubble
@onready var banter_label: Label = $UndertaleView/BanterBubble/BanterLabel
@onready var dodge_box: Panel = $UndertaleView/DodgeBox
@onready var soul_player: CharacterBody2D = $UndertaleView/DodgeBox/SoulPlayer
@onready var bullet_container: Node2D = $UndertaleView/DodgeBox/BulletContainer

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
var in_dodge_phase: bool = false
var invuln_timer: float = 0.0
var battle_over: bool = false
var outcome_played: bool = false # Guards against the win/loss sequence running twice

# --- Admin testing keys (only in editor / debug runs, never in a release export) ---
const ADMIN_KEYS_ENABLED: bool = true

const SOUL_SPEED: float = 140.0
const SLAP_DAMAGE: int = 20

func _ready() -> void:
	enemy_data = GameState.active_enemy
	enemy_max_hp = enemy_data.get("max_hp", 60)
	enemy_hp = enemy_max_hp

	var tex: Texture2D = enemy_data.get("fight_texture")
	if tex:
		enemy_top_sprite.texture = tex
		enemy_far_sprite.texture = tex

	slap_button.pressed.connect(_on_slap_pressed)
	talk_button.pressed.connect(_on_talk_pressed)

	_update_hud()
	_add_admin_hint()
	_run_battle_start()

func _update_hud() -> void:
	player_hp_label.text = "YOU HP: %d/%d" % [GameState.player_hp, GameState.player_max_hp]
	enemy_hp_label.text = "%s HP: %d/%d" % [enemy_data.get("name", "Enemy"), max(enemy_hp, 0), enemy_max_hp]

# ==============================================================================
# 1. START -> UNDERTALE DODGE PHASE
# ==============================================================================
func _run_battle_start() -> void:
	undertale_view.visible = true
	pokemon_view.visible = false
	attack_menu.visible = false
	banter_bubble.visible = false

	# Play starter dialogue
	var lines := _format_lines(enemy_data.get("starter_dialogue", ["Let's fight!"]))
	await DialogueBox.start_dialogue(lines)

	_start_enemy_turn()

func _start_enemy_turn() -> void:
	if battle_over:
		return

	undertale_view.visible = true
	pokemon_view.visible = false
	attack_menu.visible = false

	# Show mid-fight banter above the box on turn 2+
	var banter_list: Array = enemy_data.get("banter", [])
	if turn_index > 0 and not banter_list.is_empty():
		banter_label.text = banter_list[(turn_index - 1) % banter_list.size()]
		banter_bubble.visible = true
	else:
		banter_bubble.visible = false

	# Center soul inside the 260x260 DodgeBox
	soul_player.position = dodge_box.size / 2.0
	in_dodge_phase = true

	var attacks: Array = enemy_data.get("attacks", ["horizontal_wave", "falling_objects"])
	var current_attack: String = "janitor_wipe" if enemy_data.get("undodgeable", false) else attacks[turn_index % attacks.size()]
	turn_index += 1

	await _run_attack_pattern(current_attack)

	if battle_over:
		return # Fight was already decided (win, loss or admin skip) while the attack was playing

	in_dodge_phase = false
	_clear_bullets()

	if GameState.player_hp <= 0:
		_on_player_defeated()
		return

	# Open player's 2-option Attack Menu
	attack_menu.visible = true
	slap_button.grab_focus()

# ==============================================================================
# 2. SOUL MOVEMENT & BULLET PATTERNS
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

	# Drive tiny walking sprite animation inside the dodge box
	var anim := soul_player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim and anim.sprite_frames:
		if dir == Vector2.ZERO:
			anim.stop()
			anim.frame = 0
		else:
			var anim_name := "walk_right" if dir.x > 0 else ("walk_left" if dir.x < 0 else ("walk_down" if dir.y > 0 else "walk_up"))
			if anim.sprite_frames.has_animation(anim_name) and (anim.animation != anim_name or not anim.is_playing()):
				anim.play(anim_name)

func _run_attack_pattern(pattern: String) -> void:
	match pattern:
		"janitor_wipe":
			# Full-box undodgeable mop sweep for the Floor 1 blocker
			await get_tree().create_timer(0.6).timeout
			_spawn_bullet(Vector2(0, 0), Vector2(0, 220), dodge_box.size, 1.5, "")
			await get_tree().create_timer(1.6).timeout

		"coffee_orders":
			# Words listing people's coffee orders flying across the box (for the Intern!)
			var orders := ["ICED OAT LATTE!", "NO FOAM!", "EXTRA HOT!", "DECAF ESPRESSO!", "2 PUMPS VANILLA!"]
			for i in range(6):
				if battle_over: break
				var y_pos := randf_range(24.0, dodge_box.size.y - 36.0)
				_spawn_bullet(Vector2(dodge_box.size.x, y_pos), Vector2(-170, 0), Vector2(110, 22), 2.5, orders[i % orders.size()])
				await get_tree().create_timer(0.85).timeout

		"falling_objects":
			for i in range(10):
				if battle_over: break
				var x_pos := randf_range(20.0, dodge_box.size.x - 20.0)
				_spawn_bullet(Vector2(x_pos, -10), Vector2(0, 190), Vector2(18, 18), 2.0, "")
				await get_tree().create_timer(0.55).timeout

		_: # "horizontal_wave" default
			for i in range(8):
				if battle_over: break
				var y_pos := randf_range(20.0, dodge_box.size.y - 20.0)
				var from_left := i % 2 == 0
				var start_x := -10.0 if from_left else dodge_box.size.x + 10.0
				var vel_x := 180.0 if from_left else -180.0
				_spawn_bullet(Vector2(start_x, y_pos), Vector2(vel_x, 0), Vector2(24, 14), 2.2, "")
				await get_tree().create_timer(0.65).timeout

func _spawn_bullet(pos: Vector2, vel: Vector2, box_size: Vector2, lifetime: float, text_label: String) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 1

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	area.add_child(col)

	if text_label != "":
		var lbl := Label.new()
		lbl.text = text_label
		lbl.position = -box_size / 2.0
		area.add_child(lbl)
	else:
		var visual := ColorRect.new()
		visual.size = box_size
		visual.position = -box_size / 2.0
		visual.color = Color(1.0, 0.35, 0.35)
		area.add_child(visual)

	area.body_entered.connect(func(body: Node2D):
		if body == soul_player:
			_damage_player(enemy_data.get("damage", 15))
	)

	bullet_container.add_child(area)

	var move_tween := create_tween()
	move_tween.tween_property(area, "position", pos + vel * lifetime, lifetime)
	move_tween.tween_callback(area.queue_free)

func _clear_bullets() -> void:
	for child in bullet_container.get_children():
		child.queue_free()

func _damage_player(amount: int) -> void:
	if invuln_timer > 0.0 or battle_over:
		return
	invuln_timer = 0.75
	GameState.player_hp = max(GameState.player_hp - amount, 0)
	_update_hud()

	if GameState.player_hp <= 0:
		battle_over = true
		in_dodge_phase = false
		_clear_bullets()
		_on_player_defeated()

# ==============================================================================
# 3. POKEMON PERSPECTIVE PHASE (SLAP vs. TALK)
# ==============================================================================
func _on_slap_pressed() -> void:
	attack_menu.visible = false
	undertale_view.visible = false
	pokemon_view.visible = true

	# Top-down Slap animation over the enemy
	slap_anim.visible = true
	if slap_anim.sprite_frames and slap_anim.sprite_frames.has_animation("slap"):
		slap_anim.play("slap")
		await slap_anim.animation_finished
	else:
		# Fallback visual sweep if slap frames aren't plugged in yet
		var fallback := create_tween()
		slap_anim.position.y -= 40
		fallback.tween_property(slap_anim, "position:y", slap_anim.position.y + 40, 0.15)
		await fallback.finished
	slap_anim.visible = false
	if outcome_played:
		return # Admin skip happened during the slap animation

	# Pokémon-style Red Flash + Horizontal Shake Tween on EnemyFarSprite
	enemy_hp -= SLAP_DAMAGE
	_update_hud()
	await _play_pokemon_hit_effect(enemy_far_sprite)
	if outcome_played:
		return

	if enemy_hp <= 0:
		_on_enemy_defeated()
	else:
		_start_enemy_turn()

func _on_talk_pressed() -> void:
	attack_menu.visible = false
	undertale_view.visible = false
	pokemon_view.visible = true

	# Extra dialogue bubble, 0 damage, skips player's attack turn
	var responses: Array = enemy_data.get("talk_responses", ["They ignore you completely."])
	var line: String = responses[(turn_index - 1) % responses.size()]
	await DialogueBox.start_dialogue([{"speaker": enemy_data.get("name", "Enemy"), "text": line}])

	_start_enemy_turn()

func _play_pokemon_hit_effect(target: TextureRect) -> void:
	var orig_pos := target.position
	var hurt_tex: Texture2D = enemy_data.get("fight_hurt_texture")
	var normal_tex: Texture2D = enemy_data.get("fight_texture")

	if hurt_tex:
		target.texture = hurt_tex

	target.modulate = Color(1.0, 0.25, 0.25) # Red hit tint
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

	GameState.defeated_enemies.append(enemy_data.get("id", ""))
	GameState.just_defeated = enemy_data.get("id", "") # Lets the enemy's drops pop out when the room reloads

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

	# Restore HP on retry/knockout so you aren't softlocked
	GameState.player_hp = GameState.player_max_hp

	# Optional: losing still counts as getting past this enemy (e.g. the unwinnable Janitor)
	var enemy_id: String = enemy_data.get("id", "")
	if enemy_data.get("loss_counts_as_cleared", false) and enemy_id != "" and not (enemy_id in GameState.defeated_enemies):
		GameState.defeated_enemies.append(enemy_id)

	# Optional: losing sends you somewhere else (e.g. Janitor washes you up the stairs to floor 15)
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
# 5. ADMIN TESTING KEYS  ([K] = win the fight now, [L] = lose the fight now)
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
	# Stop whatever is happening, then run the normal win/loss sequence (dialogue, drops, return to room)
	battle_over = true
	in_dodge_phase = false
	_clear_bullets()
	attack_menu.visible = false
	banter_bubble.visible = false
	if DialogueBox.is_active:
		DialogueBox.queue.clear() # Drop any line still waiting so the outcome dialogue can start
		DialogueBox._end_dialogue()
	if win:
		enemy_hp = 0
		_update_hud()
		_on_enemy_defeated()
	else:
		GameState.player_hp = 0
		_update_hud()
		_on_player_defeated()
