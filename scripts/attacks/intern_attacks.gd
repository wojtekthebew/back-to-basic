# res://scripts/attacks/intern_attacks.gd
# Attack builders for Intern Sara and Intern Sam fights.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

static func _run_paper_printer(battle: Control, box: Panel, speed_mult: float, pile: bool, debuffed: bool) -> void:
	var sheets: Array[Dictionary] = []
	var printer_pos := Vector2(box.size.x * 0.5, -22.0)
	var radius := 13.0
	var nozzle := Vector2(printer_pos.x, radius)
	var printer := FX.sprite("res://assets/printer 32.png", Vector2(64, 64))
	if printer:
		printer.position = printer_pos
		battle.bullet_container.add_child(printer)
	H._boss_cue(battle, printer_pos, "throw")
	var line := "...eh, someone else will clean it" if pile else "FOR THE TEAM!"
	FX.pop_text(battle.bullet_container, printer_pos + Vector2(0, -32), line, Color(0.96, 0.94, 1.0), 16, 12.0, 1.1 / speed_mult)

	var count := (5 if debuffed else 7) if pile else (4 if debuffed else 5)
	var interval := 0.66 if pile else 0.48
	var duration := (count - 1) * interval + 2.8
	var elapsed := 0.0
	var telegraphing := false
	var telegraph_t := 0.0
	while elapsed < duration:
		if not telegraphing and sheets.size() < count and elapsed >= sheets.size() * interval:
			if is_instance_valid(printer):
				var shake := printer.create_tween().set_loops(3)
				shake.tween_property(printer, "position:x", printer_pos.x - 7.0, 0.03)
				shake.tween_property(printer, "position:x", printer_pos.x + 7.0, 0.03)
				shake.tween_property(printer, "position:x", printer_pos.x, 0.023)
			telegraphing = true
			telegraph_t = 0.25
		elif telegraphing and telegraph_t <= 0.0:
			telegraphing = false
			var target: Vector2 = battle.view_to_box(battle.soul_player.position)
			var dir := nozzle.direction_to(target)
			if dir == Vector2.ZERO: dir = Vector2.DOWN
			var paper_size := Vector2(18, 24)
			var sheet := H._create_bullet_area(battle, nozzle, paper_size, Color(0.96, 0.96, 0.92))
			FX.skin(sheet, "res://assets/sprites/document_%d.png" % (1 + sheets.size() % 2), paper_size + Vector2(4, 4))
			sheets.append({"node": sheet, "vel": dir * randf_range(180.0, 240.0) * speed_mult, "spin": randf_range(-3.0, 3.0), "settled": false})
		await H._tree().physics_frame
		if H._dead(battle): return
		var dt: float = battle.get_physics_process_delta_time()
		elapsed += dt * speed_mult
		if telegraphing:
			telegraph_t -= dt
		for paper in sheets:
			if not is_instance_valid(paper["node"]): continue
			var sheet: Area2D = paper["node"] as Area2D
			var vel: Vector2 = paper["vel"]
			if paper["settled"]: continue
			if pile:
				vel = vel.move_toward(Vector2.ZERO, 105.0 * speed_mult * speed_mult * dt)
				if vel.length() < 40.0:
					paper["vel"] = Vector2.ZERO
					paper["settled"] = true
					sheet.modulate = Color(0.74, 0.76, 0.82)
					continue
			sheet.position += vel * dt
			sheet.rotation += paper["spin"] * dt * speed_mult
			if sheet.position.x < radius: vel.x = absf(vel.x)
			if sheet.position.x > box.size.x - radius: vel.x = -absf(vel.x)
			if sheet.position.y < radius: vel.y = absf(vel.y)
			if sheet.position.y > box.size.y - radius: vel.y = -absf(vel.y)
			sheet.position = sheet.position.clamp(Vector2.ONE * radius, box.size - Vector2.ONE * radius)
			paper["vel"] = vel
		for i in range(sheets.size()):
			for j in range(i + 1, sheets.size()):
				_bounce_paper_pair(battle, sheets[i], sheets[j], radius)

static func _bounce_paper_pair(battle: Control, a: Dictionary, b: Dictionary, radius: float) -> void:
	if not is_instance_valid(a["node"]) or not is_instance_valid(b["node"]): return
	var first: Area2D = a["node"] as Area2D
	var second: Area2D = b["node"] as Area2D
	var offset := second.position - first.position
	var distance := offset.length()
	if distance >= 2.0 * radius: return
	var va: Vector2 = a["vel"]
	var vb: Vector2 = b["vel"]
	# A settled sheet acts like a wall. It never slides or spins again.
	var moving_a := 0.0 if a["settled"] else 1.0
	var moving_b := 0.0 if b["settled"] else 1.0
	var weight := moving_a + moving_b
	if weight == 0.0: return
	var normal := offset / distance if distance > 0.001 else Vector2.RIGHT
	var push := normal * (2.0 * radius - distance) / weight
	first.position -= push * moving_a
	second.position += push * moving_b
	var closing := (va - vb).dot(normal)
	if closing <= 0.0: return
	var impulse := normal * (2.0 * closing / weight)
	a["vel"] = va - impulse * moving_a
	b["vel"] = vb + impulse * moving_b
	a["spin"] = -a["spin"]
	b["spin"] = -b["spin"]
	FX.burst(battle.bullet_container, (first.position + second.position) * 0.5, Color(1, 1, 0.95), 6, 90.0, 3.0, 0.3)

static func _set_blame_text(battle: Control, msg: String, shake_bubble: bool, fallback: Label) -> void:
	if is_instance_valid(fallback):
		fallback.text = msg
	var bb: Control = battle.get("banter_bubble")
	var bl: Control = battle.get("banter_label")
	if bb and bl:
		H.BossPresentation.show_banter_live(battle, msg, shake_bubble)

static func _run_blame_game(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var zones := ["PRINTER", "COFFEE", "SERVERS"]
	# Team art for each zone (missing files just fall back to the text label)
	var zone_icons := {"PRINTER": "res://assets/printer 32.png", "COFFEE": "res://assets/Coffee machine.png", "SERVERS": "res://assets/sprites/desktop_pc.png"}
	var zone_tints := {"PRINTER": Color(0.55, 0.6, 0.75), "COFFEE": Color(0.6, 0.42, 0.28), "SERVERS": Color(0.3, 0.7, 0.5)}
	zones.shuffle()
	var w: float = box.size.x
	var h: float = box.size.y
	var col_w: float = w / 3.0

	var ui_root := Node2D.new()
	battle.bullet_container.add_child(ui_root)

	var icons: Array[Sprite2D] = []
	for c in range(3):
		var tint: Color = zone_tints[zones[c]]
		var bg := ColorRect.new() # tinted floor for each zone
		bg.size = Vector2(col_w - 6.0, h - 6.0)
		bg.position = Vector2(float(c) * col_w + 3.0, 3.0)
		bg.color = Color(tint.r, tint.g, tint.b, 0.14)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(bg)
		if c > 0:
			var div := ColorRect.new()
			div.size = Vector2(2, h)
			div.position = Vector2(float(c) * col_w - 1.0, 0)
			div.color = Color(1, 1, 1, 0.28)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui_root.add_child(div)
		var icon_path: String = zone_icons[zones[c]]
		var icon := FX.sprite(icon_path, Vector2(58, 44))
		icons.append(icon)
		if icon:
			icon.position = Vector2((c + 0.5) * col_w, h * 0.5)
			icon.modulate.a = 0.65
			ui_root.add_child(icon)
		var hdr := Label.new()
		hdr.text = zones[c]
		hdr.position = Vector2(float(c) * col_w, 6.0)
		hdr.size = Vector2(col_w, 22.0)
		hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hdr.modulate = Color(tint.r + 0.3, tint.g + 0.3, tint.b + 0.3, 0.95)
		hdr.add_theme_font_size_override("font_size", 14)
		ui_root.add_child(hdr)

	var clue_lbl := Label.new()
	clue_lbl.position = Vector2(0, -28)
	clue_lbl.size = Vector2(w, 22)
	clue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clue_lbl.add_theme_font_size_override("font_size", 13)
	clue_lbl.modulate = Color(1.0, 0.95, 0.7)
	ui_root.add_child(clue_lbl)

	if battle.has_method("should_play_demo") and battle.should_play_demo("demo_intern_blame"):
		clue_lbl.text = "TIP: DON'T TRUST HER EXCUSES - SHE TARGETS WHAT SHE DENIES!"
		await H._wait(1.5 / speed_mult)
		if H._dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		clue_lbl.text = ""

	for r in range(3):
		if H._dead(battle): break
		var hit_idx := randi_range(0, 2)
		var other_idx := (hit_idx + randi_range(1, 2)) % 3
		var msg := ""
		var shake := false
		var read_time := 1.75
		if r == 0:
			msg = "I haven't touched the %s all day!" % zones[hit_idx]
			read_time = 2.5
		elif r == 1:
			msg = "Wasn't %s, and %s is literally on fire!" % [zones[hit_idx], zones[other_idx]]
			read_time = 2.9
		else:
			if randf() < 0.5:
				msg = "STAY OUT OF %s! Definitely DON'T stand there!!" % zones[other_idx]
				shake = true
			else:
				msg = "I swear %s is safe! Trust me!" % zones[hit_idx]
				shake = false
			read_time = 3.2

		_set_blame_text(battle, msg, shake, clue_lbl)
		var center := Vector2((hit_idx + 0.5) * col_w, h * 0.5)
		H.boss_act(battle, "point", 0.85 / speed_mult, (hit_idx - 1) * 28.0)
		var spr := H._boss_sprite(battle)
		if spr:
			var drop := Polygon2D.new()
			drop.color = Color(0.56, 0.88, 1.0)
			drop.polygon = PackedVector2Array([Vector2(0, -9), Vector2(4, 0), Vector2(3, 4), Vector2(0, 5), Vector2(-3, 4), Vector2(-4, 1)])
			drop.position = spr.size * Vector2(0.64, 0.34)
			spr.add_child(drop)
			var drip := drop.create_tween().set_parallel(true)
			drip.tween_property(drop, "position:y", drop.position.y + 24.0, 0.65 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			drip.tween_property(drop, "modulate:a", 0.0, 0.25 / speed_mult).set_delay(0.4 / speed_mult)
			drip.chain().tween_callback(drop.queue_free)
		await H._wait(read_time / speed_mult)
		if H._dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return

		var soul_pos: Vector2 = battle.view_to_box(battle.soul_player.position)
		if clampi(int(soul_pos.x / col_w), 0, 2) == hit_idx:
			_set_blame_text(battle, "BUSTED! BLAME INCOMING!", false, clue_lbl)
		var warn_dur := 0.75 / speed_mult
		var icon := icons[hit_idx]
		if icon:
			icon.modulate.a = 1.0
			var rattle := icon.create_tween().set_loops(4)
			rattle.tween_property(icon, "rotation", -0.14, warn_dur / 16.0)
			rattle.tween_property(icon, "rotation", 0.14, warn_dur / 8.0)
			rattle.tween_property(icon, "rotation", 0.0, warn_dur / 16.0)
		FX.ping(ui_root, center, Color(1.0, 0.5, 0.3), 42.0, warn_dur)
		await H._wait(warn_dur)
		if H._dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		if icon: icon.modulate.a = 0.65

		var tint: Color = zone_tints[zones[hit_idx]]
		var blast := H._create_bullet_area(battle, center, Vector2(col_w - 8, h - 8), Color(tint.lerp(Color.ORANGE_RED, 0.5), 0.58))
		if icon:
			icon.hide()
			# Blow the four quarters of the actual item out from its centre.
			var quadrant := icon.texture.get_size() * 0.5
			for x in range(2):
				for y in range(2):
					var shard := Sprite2D.new()
					shard.texture = icon.texture
					shard.texture_filter = icon.texture_filter
					shard.region_enabled = true
					shard.region_rect = Rect2(Vector2(x, y) * quadrant, quadrant)
					shard.scale = icon.scale
					var dir := Vector2(x - 0.5, y - 0.5)
					shard.position = dir * quadrant * icon.scale
					blast.add_child(shard)
					var fly := shard.create_tween().set_parallel(true)
					fly.tween_property(shard, "position", dir * Vector2(col_w * 0.8, h * 0.65), 0.42 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					fly.tween_property(shard, "rotation", dir.x * 2.4, 0.42 / speed_mult)
					fly.tween_property(shard, "modulate:a", 0.0, 0.15 / speed_mult).set_delay(0.27 / speed_mult)
		FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -7.0)
		FX.burst(blast, Vector2.ZERO, tint.lightened(0.4), 24, 215.0 * speed_mult, 5.0, 0.4 / speed_mult)
		battle.shake_box(6.0, 0.16)
		H._free_after(blast, 0.45 / speed_mult)
		await H._wait(0.55 / speed_mult)
		if H._dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		if icon: icon.show()
