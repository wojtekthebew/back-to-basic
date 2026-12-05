# res://scripts/BossPresentation.gd
# Handles BossBattle visual theming, side-panel placeholders, idle motion, and hit/speech VFX.
extends RefCounted

const TextStylizer = preload("res://scripts/TextStylizer.gd")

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
			right_title = "BLAME LOG"
			right_text = "[INCIDENT REPORT]\n- Printer: JAMMED\n- Coffee: BURNT\n- Servers: WARM\nTIP: Press [Z] to CTRL+Z!"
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
			bubble_sb.content_margin_left = 10
			bubble_sb.content_margin_top = 6
			bubble_sb.content_margin_right = 10
			bubble_sb.content_margin_bottom = 6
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
	var ctrl_lbl: Label = battle.get_node_or_null("UndertaleView/LeftSidePanel/VBox/ControlsLabel")
	if ctrl_lbl:
		if battle.enemy_data.get("use_slap_meter", false):
			ctrl_lbl.text = "WASD: Dodge\nSPACE: Select / Next"
		else:
			ctrl_lbl.text = "WASD: Dodge\nSPACE: Select / Next\nZ / CTRL+Z: Undo (1x)"

static func update_side_status(battle: Control) -> void:
	if not battle.left_side_status:
		return
	var tags: Array[String] = ["TURN %d" % max(battle.turn_index, 1)]
	if battle.is_muted:
		tags.append("STATUS: ON MUTE (Use TALK)")
	if battle.current_phase >= 3:
		tags.append("PHASE 3: FULL SCREEN" if battle.phase_2_box_open else "PHASE 3")
	elif battle.current_phase == 2:
		tags.append("PHASE 2: FULL SCREEN" if battle.phase_2_box_open else "PHASE 2")
	if battle.enemy_data.get("use_slap_meter", false):
		var meter_val: int = int(battle.get("slap_meter"))
		tags.append("SLAP: READY!" if meter_val >= 100 else "SLAP METER: %d%%" % meter_val)
		if float(battle.get("next_turn_speed_mult")) > 1.05:
			tags.append("EFFECT: FIRED UP (FAST)")
	if battle.next_turn_debuffed:
		tags.append("EFFECT: BOSS RATTLED")
	if not battle.enemy_data.get("undodgeable", false) and not battle.enemy_data.get("use_slap_meter", false):
		var z_state := "READY [Z]" if battle.ctrl_z_charges > 0 else "USED"
		tags.append("CTRL+Z: %s" % z_state)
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
			if battle.phase_2_box_open:
				sprite.position = base + Vector2(sin(idle_time * 1.9) * 145.0, sin(idle_time * 3.8) * 32.0)
			elif fmod(idle_time, 2.4) < 0.14:
				sprite.position = base + Vector2(randf_range(-3.0, 3.0), 0.0)
			else:
				sprite.position = base + Vector2(0.0, sin(idle_time * 2.2) * 3.0)
		_:
			sprite.position = base + Vector2(0.0, sin(idle_time * 3.0 * panic_mult) * 3.0)

static func show_banter_live(battle: Control, text: String, shake_bubble: bool = false, instant: bool = false) -> float:
	var bl: RichTextLabel = battle.banter_label
	var bb: Control = battle.banter_bubble
	bl.bbcode_enabled = true
	bl.text = TextStylizer.stylize(text, false)
	bb.visible = true

	if bl.has_meta("type_tw"):
		var old_tw = bl.get_meta("type_tw")
		if is_instance_valid(old_tw):
			old_tw.kill()

	var speaker: String = str(battle.enemy_data.get("name", "Enemy"))
	var type_dur: float = TextStylizer.estimate_banter_duration(speaker, bl.get_parsed_text(), int(battle.turn_index))
	if instant or text == "":
		bl.visible_ratio = 1.0
		type_dur = 0.0
	else:
		bl.visible_ratio = 0.0
		var tw: Tween = bl.create_tween()
		bl.set_meta("type_tw", tw)
		tw.tween_property(bl, "visible_ratio", 1.0, type_dur)

	if not bb.has_meta("orig_x"):
		bb.set_meta("orig_x", bb.position.x)
	if bb.has_meta("shake_tw"):
		var prev_tw = bb.get_meta("shake_tw")
		if is_instance_valid(prev_tw):
			prev_tw.kill()
	var ox: float = float(bb.get_meta("orig_x"))
	bb.position.x = ox
	if shake_bubble:
		var shake: Tween = bb.create_tween().set_loops(8)
		bb.set_meta("shake_tw", shake)
		shake.tween_property(bb, "position:x", ox + 5.0, 0.04)
		shake.tween_property(bb, "position:x", ox - 5.0, 0.04)
		shake.tween_callback(func(): bb.position.x = ox)
	return type_dur

static func show_banter_and_wait(battle: Control, text: String) -> void:
	var type_dur: float = show_banter_live(battle, text, battle.enemy_data.get("personality_style", "") == "manager" and text == text.to_upper())
	var pop := battle.create_tween()
	battle.enemy_top_sprite.pivot_offset = battle.enemy_top_sprite.size * 0.5
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2(1.08, 0.94), 0.08)
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2.ONE, 0.1)
	await battle.get_tree().create_timer(type_dur + 0.68).timeout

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

static func play_ceo_slap_payoff(battle: Control) -> void:
	# Freeze-frame impact + screen shake + pointer flying off
	var hurt_tex: Texture2D = battle.enemy_data.get("fight_hurt_texture")
	if hurt_tex:
		battle.enemy_top_sprite.texture = hurt_tex
		battle.enemy_far_sprite.texture = hurt_tex
	battle.enemy_top_sprite.modulate = Color(1.0, 0.35, 0.35)
	await battle.get_tree().create_timer(0.12).timeout
	if not is_instance_valid(battle):
		return
	var orig := battle.position
	var sh := battle.create_tween()
	for _i in range(4):
		sh.tween_property(battle, "position", orig + Vector2(randf_range(-10, 10), randf_range(-8, 8)), 0.04)
	sh.tween_property(battle, "position", orig, 0.04)

	var ptr := Polygon2D.new()
	ptr.polygon = PackedVector2Array([Vector2(0, 0), Vector2(26, 12), Vector2(14, 16), Vector2(22, 30), Vector2(16, 33), Vector2(8, 19), Vector2(2, 26)])
	ptr.color = Color.WHITE
	ptr.z_index = 25
	ptr.position = battle.get_viewport_rect().size * Vector2(0.5, 0.28)
	battle.add_child(ptr)
	var fly := ptr.create_tween().set_parallel(true)
	fly.tween_property(ptr, "position", ptr.position + Vector2(360, -240), 0.45)
	fly.tween_property(ptr, "rotation", TAU * 2.5, 0.45)
	fly.tween_property(ptr, "modulate:a", 0.0, 0.45)
	await sh.finished
	await battle.get_tree().create_timer(0.32).timeout
	if is_instance_valid(ptr):
		ptr.queue_free()
