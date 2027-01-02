# res://scripts/BossPresentation.gd
# Handles BossBattle visual theming, side-panel placeholders, idle motion, and hit/speech VFX.
extends RefCounted

const TextStylizer = preload("res://scripts/TextStylizer.gd")

static func apply_theme(battle: Control) -> void:
	var style: String = battle.enemy_data.get("personality_style", "default")
	var border_color := Color(1, 1, 1, 0.85)
	var right_title := "OFFICE LOG"
	var right_text := "[WET FLOOR]\n- Mop: SOAKED\n- Elevator: LOCKED\n- Stairs: AROUND BACK"

	match style:
		"guard":
			border_color = Color(0.95, 0.82, 0.25)
			right_title = "PERIMETER CHECK"
			right_text = "[CAUTION]\n- Badge: MISSING\n- Box: CARDBOARD\n- Pants: OPTIONAL"
		"intern":
			border_color = Color(0.85, 0.68, 0.48)
			right_title = "BLAME LOG"
			right_text = "[INCIDENT REPORT]\n- Printer: JAMMED\n- Coffee: BURNT\n- Servers: WARM\n- Excuses: LOADED"
		"finance":
			border_color = Color(0.25, 0.9, 0.45)
			right_title = "LIVE TICKER"
			right_text = "BASIC  v -42.0%\nHYPE   ^ +900%\nCOFFEE ^ +999%\nAUDIT  [LOCKED]"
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
			right_title = "ZOOM CALL  * REC"
			right_text = "Participants (4):\n- C.E.O. (Beach)\n- Cardboard (Desk)\n- HR (AFK)\n- You (Uninvited)"
		"stakeholder":
			border_color = Color(0.96, 0.78, 0.24)
			right_title = "BOARD REVIEW"
			right_text = "[AGENDA: Q5]\n- Vote: PENDING\n- Equity: 51%\n- Decline: OFF"
			var s_bubble_sb := StyleBoxFlat.new()
			s_bubble_sb.bg_color = Color(0.08, 0.06, 0.10, 0.96)
			s_bubble_sb.border_color = Color(0.96, 0.78, 0.24)
			s_bubble_sb.set_border_width_all(2)
			s_bubble_sb.content_margin_left = 10
			s_bubble_sb.content_margin_top = 6
			s_bubble_sb.content_margin_right = 10
			s_bubble_sb.content_margin_bottom = 6
			battle.banter_bubble.add_theme_stylebox_override("panel", s_bubble_sb)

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
		ctrl_lbl.text = "WASD/Arrows: Dodge\nSpace/Enter: Select / Next\nESC: Pause / Back"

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
	if battle.use_slap_meter and not battle.phase_2_box_open:
		var meter_val: int = int(battle.get("slap_meter"))
		tags.append("S.L.A.P.: READY!" if meter_val >= 100 else "S.L.A.P. METER: %d%%" % meter_val)
		if GameState.has_baton:
			tags.append("WEAPON: SECURITY BATON")
		if float(battle.get("next_turn_speed_mult")) > 1.05:
			tags.append("EFFECT: FIRED UP (FAST)")
	if battle.next_turn_debuffed:
		tags.append("EFFECT: BOSS RATTLED")
	if bool(battle.get("thermos_available")) and not battle.enemy_data.get("undodgeable", false):
		var sips: int = int(battle.get("coffee_sips_left"))
		tags.append("THERMOS: %d sips" % sips)
	battle.left_side_status.text = "\n".join(tags)

static func update_idle(battle: Control, idle_time: float) -> void:
	var panic_mult: float = 1.8 if battle.enemy_hp <= battle.enemy_max_hp * 0.5 else 1.0
	var style: String = battle.enemy_data.get("personality_style", "default")
	var sprite: TextureRect = battle.enemy_top_sprite
	var act_val = battle.get("enemy_act_offset")
	var act_off: Vector2 = act_val if act_val is Vector2 else Vector2.ZERO
	var base: Vector2 = battle.base_enemy_top_pos + act_off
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
	battle.enemy_top_sprite.pivot_offset = Vector2(battle.enemy_top_sprite.size.x * 0.5, battle.enemy_top_sprite.size.y)
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2(1.08, 0.94), 0.08)
	pop.tween_property(battle.enemy_top_sprite, "scale", Vector2.ONE, 0.1)
	await battle.get_tree().create_timer(type_dur + 0.60, false).timeout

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

	if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over or not is_instance_valid(target):
		return
	target.modulate = Color.WHITE
	if battle.enemy_hp > 0 and normal_tex:
		target.texture = normal_tex

static func play_ceo_slap_payoff(battle: Control) -> void:
	battle.undertale_view.visible = true
	battle.pokemon_view.visible = false
	# Freeze-frame impact + screen shake + pointer flying off
	var hurt_tex: Texture2D = battle.enemy_data.get("fight_hurt_texture")
	var top_hurt: Texture2D = battle.get_top_texture(true) if battle.has_method("get_top_texture") else hurt_tex
	if top_hurt:
		battle.enemy_top_sprite.texture = top_hurt
	if hurt_tex:
		battle.enemy_far_sprite.texture = hurt_tex
	battle.enemy_top_sprite.modulate = Color(1.0, 0.35, 0.35)
	await battle.get_tree().create_timer(0.12, false).timeout
	if not is_instance_valid(battle) or not battle.is_inside_tree():
		return
	GameState.play_sfx_path("res://assets/audio/sfx/Slap.wav", -6.0)
	GameState.play_sfx_path("res://assets/audio/sfx/Hit_Critical.wav", -7.0)
	battle.position = Vector2.ZERO
	var sh := battle.create_tween()
	for _i in range(4):
		sh.tween_property(battle, "position", Vector2(randf_range(-10, 10), randf_range(-8, 8)), 0.04)
	sh.tween_property(battle, "position", Vector2.ZERO, 0.04)

	var ptr := Polygon2D.new()
	ptr.polygon = PackedVector2Array([Vector2(0, 0), Vector2(26, 12), Vector2(14, 16), Vector2(22, 30), Vector2(16, 33), Vector2(8, 19), Vector2(2, 26)])
	ptr.color = Color.WHITE
	ptr.z_index = 25
	ptr.position = battle.enemy_top_sprite.position + battle.enemy_top_sprite.size * 0.5
	battle.add_child(ptr)
	var fly := ptr.create_tween().set_parallel(true)
	fly.tween_property(ptr, "position", ptr.position + Vector2(360, -240), 0.45)
	fly.tween_property(ptr, "rotation", TAU * 2.5, 0.45)
	fly.tween_property(ptr, "modulate:a", 0.0, 0.45)
	await sh.finished
	if not is_instance_valid(battle) or not battle.is_inside_tree():
		if is_instance_valid(ptr):
			ptr.queue_free()
		return
	await battle.get_tree().create_timer(0.32, false).timeout
	if is_instance_valid(ptr):
		ptr.queue_free()

static func play_phase_cut_in(battle: Control, phase_num: int, subtitle: String, accent: Color) -> void:
	var flash: ColorRect = battle.get("screen_flash")
	if flash:
		if flash.has_meta("flash_tw"):
			var old_ftw: Variant = flash.get_meta("flash_tw")
			if old_ftw is Tween and (old_ftw as Tween).is_valid():
				(old_ftw as Tween).kill()
		flash.color = Color(accent.r, accent.g, accent.b, 0.38)
		flash.visible = true
		var ftw := flash.create_tween()
		flash.set_meta("flash_tw", ftw)
		ftw.tween_property(flash, "color:a", 0.0, 0.28)
		ftw.tween_callback(func() -> void:
			if is_instance_valid(flash) and flash.has_meta("flash_tw") and flash.get_meta("flash_tw") == ftw:
				flash.visible = false
		)

	if battle.has_method("shake_box"):
		battle.shake_box(8.0, 0.22)

	var sb := battle.dodge_box.get_theme_stylebox("panel") as StyleBoxFlat
	if sb:
		sb.border_color = accent
		sb.set_border_width_all(4)
		if battle.phase_2_box_open:
			sb.border_width_top = 0

	var banner: PanelContainer = battle.get("phase_banner")
	var title_lbl: Label = battle.get("phase_title_label")
	var sub_lbl: Label = battle.get("phase_sub_label")
	if not banner or not title_lbl or not sub_lbl:
		return

	var b_sb := banner.get_theme_stylebox("panel") as StyleBoxFlat
	if b_sb:
		b_sb.border_color = accent

	if banner.has_meta("banner_tw"):
		var old_tw: Variant = banner.get_meta("banner_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	title_lbl.text = "PHASE %d" % phase_num
	title_lbl.modulate = accent
	sub_lbl.text = subtitle
	banner.modulate.a = 0.0
	banner.visible = true

	var tw := banner.create_tween()
	banner.set_meta("banner_tw", tw)
	tw.tween_property(banner, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.05)
	tw.tween_property(banner, "modulate:a", 0.0, 0.25)
	await tw.finished
	if is_instance_valid(banner) and banner.has_meta("banner_tw") and banner.get_meta("banner_tw") == tw:
		banner.visible = false

static func _spawn_demo_tag(parent_node: Node, pos: Vector2, text: String, col: Color, font_sz: int = 15) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = pos
	lbl.modulate = col
	lbl.z_index = 22
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	parent_node.add_child(lbl)
	return lbl

static func play_gimmick_demo(battle: Control, demo_id: String) -> void:
	if not battle.has_method("should_play_demo") or not battle.should_play_demo(demo_id):
		return
	if battle.battle_over:
		return

	battle.undertale_view.visible = true
	battle.pokemon_view.visible = false
	battle.attack_menu.visible = false
	var box: Panel = battle.dodge_box
	battle.soul_player.visible = true
	battle.soul_player.position = battle.box_to_view(box.size * 0.5)

	match demo_id:
		"demo_finance_p1":
			var holder := Node2D.new()
			battle.bullet_container.add_child(holder)
			var mid_y: float = box.size.y * 0.5
			var w: float = box.size.x
			var h: float = box.size.y
			var ptr := Polygon2D.new()
			ptr.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-16, -8), Vector2(-11, -2), Vector2(-20, -2), Vector2(-20, 2), Vector2(-11, 2), Vector2(-16, 8)])
			ptr.color = Color.WHITE
			ptr.z_index = 4
			holder.add_child(ptr)

			var green_line := Line2D.new()
			green_line.width = 5.0
			green_line.default_color = Color(0.22, 0.88, 0.45)
			var g_a := Vector2(36.0, h * 0.72)
			var g_b := Vector2(w * 0.62, h * 0.28)
			green_line.points = PackedVector2Array([g_a, g_a])
			holder.add_child(green_line)
			_spawn_demo_tag(holder, Vector2(46.0, 18.0), "GREEN = SAFE", Color(0.35, 0.98, 0.5))
			ptr.rotation = (g_b - g_a).angle()
			var t := 0.0
			while t < 0.55 and is_instance_valid(battle) and battle.is_inside_tree() and is_instance_valid(holder) and not battle.battle_over:
				await battle.get_tree().physics_frame
				if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
					if is_instance_valid(holder): holder.queue_free()
					return
				t += battle.get_physics_process_delta_time()
				var tip := g_a.lerp(g_b, minf(t / 0.55, 1.0))
				green_line.set_point_position(1, tip)
				ptr.position = tip

			if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return
			await battle.get_tree().create_timer(0.45, false).timeout
			if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return

			var red_line := Line2D.new()
			red_line.width = 5.0
			red_line.default_color = Color(1.0, 0.28, 0.28)
			var r_a := Vector2(g_b.x, g_b.y)
			var r_b := Vector2(w - 36.0, mid_y + 72.0)
			red_line.points = PackedVector2Array([r_a, r_a])
			holder.add_child(red_line)
			_spawn_demo_tag(holder, Vector2(w * 0.58, h * 0.68), "RED = HURTS!", Color(1.0, 0.42, 0.42))
			ptr.rotation = (r_b - r_a).angle()
			t = 0.0
			while t < 0.5 and is_instance_valid(battle) and battle.is_inside_tree() and is_instance_valid(holder) and not battle.battle_over:
				await battle.get_tree().physics_frame
				if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
					if is_instance_valid(holder): holder.queue_free()
					return
				t += battle.get_physics_process_delta_time()
				var tip := r_a.lerp(r_b, minf(t / 0.5, 1.0))
				red_line.set_point_position(1, tip)
				ptr.position = tip

			if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return
			await battle.get_tree().create_timer(0.75, false).timeout
			if is_instance_valid(holder):
				holder.queue_free()

		"demo_finance_p2":
			var holder := Node2D.new()
			battle.bullet_container.add_child(holder)
			var w: float = box.size.x
			var h: float = box.size.y
			_spawn_demo_tag(holder, Vector2(28.0, 10.0), "MARGIN CALL: DODGE WALL SPIKES + CYAN/ORANGE!", Color(1.0, 0.95, 0.65), 13)
			var arrow_lbl := _spawn_demo_tag(holder, Vector2(w * 0.5 - 14.0, h * 0.5 - 16.0), "->", Color(1.0, 0.85, 0.2), 28)
			var wall_warn := ColorRect.new()
			wall_warn.size = Vector2(22.0, h)
			wall_warn.position = Vector2(w - 22.0, 0.0)
			wall_warn.color = Color(1.0, 0.25, 0.25, 0.55)
			wall_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(wall_warn)
			await battle.get_tree().create_timer(0.75, false).timeout
			if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return
			arrow_lbl.queue_free()
			wall_warn.queue_free()

			var cyan_bar := ColorRect.new()
			cyan_bar.size = Vector2(30.0, h - 36.0)
			cyan_bar.position = Vector2(-30.0, 36.0)
			cyan_bar.color = Color(0.18, 0.90, 1.0, 0.72)
			cyan_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(cyan_bar)
			var c_lbl := _spawn_demo_tag(cyan_bar, Vector2(-10.0, h * 0.35), "FREEZE", Color(0.85, 0.98, 1.0), 13)
			c_lbl.z_index = 23
			var ctw := cyan_bar.create_tween()
			ctw.tween_property(cyan_bar, "position:x", w + 10.0, 0.82)
			await battle.get_tree().create_timer(0.82, false).timeout
			if not is_instance_valid(battle) or not battle.is_inside_tree() or not is_instance_valid(holder) or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return

			var org_bar := ColorRect.new()
			org_bar.size = Vector2(30.0, h - 36.0)
			org_bar.position = Vector2(w + 10.0, 36.0)
			org_bar.color = Color(1.0, 0.56, 0.14, 0.78)
			org_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(org_bar)
			var o_lbl := _spawn_demo_tag(org_bar, Vector2(-8.0, h * 0.35), "MOVE!", Color(1.0, 0.95, 0.8), 13)
			o_lbl.z_index = 23
			var otw := org_bar.create_tween()
			otw.tween_property(org_bar, "position:x", -40.0, 0.82)
			await battle.get_tree().create_timer(0.82, false).timeout
			if is_instance_valid(holder):
				holder.queue_free()
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				return

		"demo_manager_p1":
			var tag := _spawn_demo_tag(battle.undertale_view, battle.box_to_view(Vector2(65.0, -34.0)), "MY CALENDAR. MY MARGINS.", Color(1.0, 0.42, 0.42), 16)
			await battle.set_dodge_box(Vector2(-95.0, -16.0), Vector2(270.0, 185.0), 0.35)
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				if is_instance_valid(tag): tag.queue_free()
				return
			await battle.get_tree().create_timer(0.4, false).timeout
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				if is_instance_valid(tag): tag.queue_free()
				return
			await battle.set_dodge_box(Vector2(95.0, 16.0), Vector2(270.0, 185.0), 0.35)
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				if is_instance_valid(tag): tag.queue_free()
				return
			await battle.get_tree().create_timer(0.35, false).timeout
			if is_instance_valid(tag):
				tag.queue_free()
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				return
			await battle.reset_dodge_box(0.24)

		"demo_ceo_p2":
			var holder := Node2D.new()
			battle.bullet_container.add_child(holder)
			var h: float = box.size.y
			var w: float = box.size.x
			var crop := ColorRect.new()
			crop.size = Vector2(64.0, h)
			crop.position = Vector2(w - 64.0, 0.0)
			crop.color = Color(0.95, 0.25, 0.28, 0.35)
			crop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(crop)
			_spawn_demo_tag(holder, Vector2(w - 62.0, h * 0.45), "TRIM 20%", Color(1.0, 0.9, 0.9), 12)
			var ptr := Polygon2D.new()
			ptr.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-16, -8), Vector2(-11, -2), Vector2(-20, -2), Vector2(-20, 2), Vector2(-11, 2), Vector2(-16, 8)])
			ptr.color = Color.WHITE
			ptr.rotation = PI * 0.5
			ptr.position = Vector2(w - 64.0, -10.0)
			holder.add_child(ptr)
			var tw := ptr.create_tween()
			tw.tween_property(ptr, "position:y", h + 6.0, 0.48)
			await battle.get_tree().create_timer(0.48, false).timeout
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return
			if battle.has_method("shake_box"):
				battle.shake_box(6.0, 0.16)
			await battle.set_dodge_box(Vector2(-32.0, 0.0), Vector2(w - 64.0, h), 0.24)
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				if is_instance_valid(holder): holder.queue_free()
				return
			await battle.get_tree().create_timer(0.45, false).timeout
			if is_instance_valid(holder):
				holder.queue_free()
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				return
			await battle.reset_dodge_box(0.2)

		"demo_ceo_p3":
			var icon_lbl := _spawn_demo_tag(battle.undertale_view, battle.box_to_view(Vector2(box.size.x - 125.0, -28.0)), "[  ] FULL SCREEN", Color(0.45, 0.92, 1.0), 14)
			await battle.get_tree().create_timer(0.45, false).timeout
			if is_instance_valid(icon_lbl):
				icon_lbl.queue_free()
			if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.battle_over:
				return
			var bx := box.position
			var bsz := box.size
			var specs := [
				[bx, Vector2(bsz.x, 4.0), Vector2(0.0, -140.0)],
				[bx + Vector2(0.0, bsz.y - 4.0), Vector2(bsz.x, 4.0), Vector2(0.0, 140.0)],
				[bx, Vector2(4.0, bsz.y), Vector2(-160.0, 0.0)],
				[bx + Vector2(bsz.x - 4.0, 0.0), Vector2(4.0, bsz.y), Vector2(160.0, 0.0)],
			]
			battle.set_no_box_mode(true)
			if battle.has_method("shake_box"):
				battle.shake_box(9.0, 0.24)
			for sp in specs:
				var shard := ColorRect.new()
				shard.position = sp[0] as Vector2
				shard.size = sp[1] as Vector2
				shard.color = Color(0.45, 0.92, 1.0, 0.95)
				shard.mouse_filter = Control.MOUSE_FILTER_IGNORE
				shard.z_index = 25
				battle.undertale_view.add_child(shard)
				var stw := shard.create_tween().set_parallel(true)
				stw.tween_property(shard, "position", shard.position + (sp[2] as Vector2), 0.45)
				stw.tween_property(shard, "modulate:a", 0.0, 0.45)
				stw.chain().tween_callback(shard.queue_free)
			var cue := _spawn_demo_tag(battle.undertale_view, battle.enemy_top_sprite.position + Vector2(-30.0, battle.enemy_top_sprite.size.y + 8.0), "^ WALK UP & SLAP HIS LAPTOP! ^", Color(1.0, 0.92, 0.35), 16)
			await battle.get_tree().create_timer(1.15, false).timeout
			if is_instance_valid(cue):
				cue.queue_free()
