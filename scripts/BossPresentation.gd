# res://scripts/BossPresentation.gd
# Handles BossBattle visual theming, side-panel placeholders, idle motion, and hit/speech VFX.
extends RefCounted

static func apply_theme(battle: Control) -> void:
	var style: String = battle.enemy_data.get("personality_style", "default")
	var border_color := Color(1, 1, 1, 0.85)
	var right_title := "OFFICE LOG"
	var right_text := "(Placeholder side prop area)"

	match style:
		"guard":
			border_color = Color(0.95, 0.82, 0.25)
			right_title = "PERIMETER CHECK"
			right_text = "[CAUTION]\n- Badge: MISSING\n- Box: CARDBOARD\n- Pants: OPTIONAL"
		"intern":
			border_color = Color(0.85, 0.68, 0.48)
			right_title = "ORDER QUEUE"
			right_text = "#141 ICED OAT LATTE\n#142 NO FOAM\n#143 EXTRA HOT\n#144 DECAF"
		"finance":
			border_color = Color(0.25, 0.9, 0.45)
			right_title = "LIVE TICKER"
			right_text = "BASIC  ▼ -42.0%\nHYPE   ▲ +900%\nCOFFEE ▲ +999%\nAUDIT  [LOCKED]"
		"manager":
			border_color = Color(0.95, 0.28, 0.28)
			right_title = "CALENDAR (URGENT)"
			right_text = "09:00 SYNC\n09:30 PRE-SYNC\n10:00 ALIGNMENT\n10:30 POST-SYNC"
			var bubble_sb := StyleBoxFlat.new()
			bubble_sb.bg_color = Color(0.28, 0.06, 0.08, 0.95)
			bubble_sb.border_color = Color(1.0, 0.35, 0.35)
			bubble_sb.set_border_width_all(2)
			bubble_sb.content_margin_left = 14
			bubble_sb.content_margin_top = 10
			bubble_sb.content_margin_right = 14
			bubble_sb.content_margin_bottom = 10
			battle.banter_bubble.add_theme_stylebox_override("panel", bubble_sb)
		"ceo":
			border_color = Color(0.32, 0.68, 1.0)
			right_title = "ZOOM CALL  ● REC"
			right_text = "Participants (4):\n- C.E.O. (Beach)\n- Cardboard (Desk)\n- HR (AFK)\n- You (Uninvited)"

	var box_sb := StyleBoxFlat.new()
	box_sb.bg_color = Color(0.03, 0.035, 0.05, 0.96)
	box_sb.border_color = border_color
	box_sb.set_border_width_all(3)
	battle.dodge_box.add_theme_stylebox_override("panel", box_sb)

	if battle.right_side_title:
		battle.right_side_title.text = right_title
	if battle.right_side_prop:
		battle.right_side_prop.text = right_text

	if battle.is_muted:
		battle.muted_badge = Label.new()
		battle.muted_badge.text = "[MUTED]"
		battle.muted_badge.modulate = Color(1.0, 0.35, 0.35)
		battle.muted_badge.position = Vector2(battle.enemy_top_sprite.size.x * 0.5 - 32.0, -24.0)
		battle.enemy_top_sprite.add_child(battle.muted_badge)

static func update_side_status(battle: Control) -> void:
	if not battle.left_side_status:
		return
	var tags: Array[String] = ["TURN %d" % max(battle.turn_index, 1)]
	if battle.is_muted:
		tags.append("STATUS: ON MUTE (Use TALK)")
	if battle.in_phase_2:
		tags.append("PHASE 2: FULL SCREEN")
	if battle.next_turn_debuffed:
		tags.append("EFFECT: BOSS RATTLED")
	battle.left_side_status.text = "\n".join(tags)

static func update_idle(battle: Control, idle_time: float) -> void:
	var panic_mult: float = 1.8 if battle.enemy_hp <= battle.enemy_max_hp * 0.5 else 1.0
	var style: String = battle.enemy_data.get("personality_style", "default")
	var sprite: TextureRect = battle.enemy_top_sprite
	var base: Vector2 = battle.base_enemy_top_pos
	match style:
		"intern":
			sprite.position = base + Vector2(sin(idle_time * 18.0) * 2.5, cos(idle_time * 14.0) * 2.0)
		"finance":
			sprite.position = base + Vector2(0.0, sin(idle_time * 2.6 * panic_mult) * 6.0)
		"manager":
			sprite.position = base + Vector2(0.0, abs(sin(idle_time * 6.0 * panic_mult)) * -5.0)
		"ceo":
			if battle.in_phase_2:
				sprite.position = base + Vector2(sin(idle_time * 1.9) * 140.0, sin(idle_time * 3.8) * 32.0)
			elif fmod(idle_time, 2.4) < 0.14:
				sprite.position = base + Vector2(randf_range(-3.0, 3.0), 0.0)
			else:
				sprite.position = base + Vector2(0.0, sin(idle_time * 2.2) * 3.0)
		_:
			sprite.position = base + Vector2(0.0, sin(idle_time * 3.0 * panic_mult) * 3.0)

static func show_banter_and_wait(battle: Control, text: String) -> void:
	battle.banter_label.text = text
	battle.banter_bubble.visible = true
	var pop := battle.create_tween()
	battle.enemy_top_sprite.pivot_offset = battle.enemy_top_sprite.size * 0.5
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2(1.08, 0.94), 0.08)
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2.ONE, 0.1)
	if battle.enemy_data.get("personality_style", "") == "manager" and text == text.to_upper():
		var shake := battle.create_tween()
		var ox: float = battle.banter_bubble.position.x
		shake.tween_property(battle.banter_bubble, "position:x", ox + 6.0, 0.04)
		shake.tween_property(battle.banter_bubble, "position:x", ox - 6.0, 0.04)
		shake.tween_property(battle.banter_bubble, "position:x", ox, 0.04)
	await battle.get_tree().create_timer(1.05).timeout

static func play_hit_effect(battle: Control, target: TextureRect) -> void:
	var orig_pos := target.position
	var hurt_tex: Texture2D = battle.enemy_data.get("fight_hurt_texture")
	var normal_tex: Texture2D = battle.enemy_data.get("fight_texture")
	if hurt_tex:
		target.texture = hurt_tex

	target.modulate = Color(1.0, 0.25, 0.25)
	var shake := battle.create_tween()
	shake.tween_property(target, "position:x", orig_pos.x + 12, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x - 12, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x + 8, 0.05)
	shake.tween_property(target, "position:x", orig_pos.x, 0.05)
	await shake.finished

	target.modulate = Color.WHITE
	if battle.enemy_hp > 0 and normal_tex:
		target.texture = normal_tex
