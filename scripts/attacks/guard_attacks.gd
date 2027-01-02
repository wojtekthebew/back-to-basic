# res://scripts/attacks/guard_attacks.gd
# Attack builders for Security Guard and Hallway Janitor intro fights.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

static func _run_spinning_baton(battle: Control, box: Panel, speed_mult: float) -> void:
	var start := Vector2(-60.0, box.size.y * 0.38)
	var turn := Vector2(box.size.x + 60.0, start.y)
	var baton_size := Vector2(120, 20)
	var flight := 2.2 / speed_mult
	var pause := 0.35 / speed_mult
	H._boss_cue(battle, start, "throw")
	var baton := H._create_bullet_area(battle, start, baton_size, Color(0.75, 0.8, 0.88))
	H._skin_bullet_as_baton(baton, baton_size)
	FX.trail(baton, Color(0.75, 0.82, 0.95, 0.55), 26, 5.0, 0.3, 30.0)
	var tw := baton.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(baton, "position", turn, flight)
	tw.parallel().tween_property(baton, "rotation", TAU * 3.0, flight)
	tw.tween_callback(func():
		FX.pop_text(battle.bullet_container, turn + Vector2(-62, -24), "*clang*", Color(1.0, 0.88, 0.42), 18, 10.0, pause)
	)
	# Rattle outside the edge, then unwind along the original row.
	for i in range(3):
		tw.tween_property(baton, "position:y", turn.y - 4.0, pause / 9.0)
		tw.tween_property(baton, "position:y", turn.y + 4.0, pause / 9.0)
		tw.tween_property(baton, "position:y", turn.y, pause / 9.0)
	tw.tween_property(baton, "position", start, flight)
	tw.parallel().tween_property(baton, "rotation", 0.0, flight)
	tw.tween_callback(baton.queue_free)
	# Undo can free the baton and kill its tween before it emits finished.
	while is_instance_valid(baton) and not baton.is_queued_for_deletion():
		await H._tree().physics_frame
		if H._dead(battle): return

static func _baton_sweep_pass(battle: Control, box: Panel, speed_mult: float, from_left: bool) -> void:
	var aim := Node2D.new()
	var lane := Rect2(0.0, -9.0, box.size.x, 18.0)
	var gold := Color(1.0, 0.83, 0.3)
	aim.draw.connect(func():
		for y: float in [lane.position.y, lane.end.y]:
			aim.draw_dashed_line(Vector2(0, y), Vector2(lane.size.x, y), gold, 1.0, 7.0)
	)
	battle.bullet_container.add_child(aim)
	H.boss_act(battle, "point")
	var track_left := 0.5 / speed_mult
	aim.position.y = battle.view_to_box(battle.soul_player.position).y
	while track_left > 0.0:
		await H._tree().physics_frame
		if H._dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
		aim.position.y = battle.view_to_box(battle.soul_player.position).y
		track_left -= battle.get_physics_process_delta_time()

	var y_pos := aim.position.y
	aim.queue_free()
	var lock := Node2D.new()
	lock.position.y = y_pos
	var red := Color(1.0, 0.35, 0.3)
	lock.draw.connect(func():
		lock.draw_rect(lane, Color(red, 0.18))
		lock.draw_rect(lane, red, false, 2.0)
	)
	battle.bullet_container.add_child(lock)
	var edge := Vector2(0.0 if from_left else box.size.x, 0.0)
	FX.ping(lock, edge, red, 26.0, 0.35 / speed_mult)
	H._boss_cue(battle, lock.position + edge, "throw", red)
	await H._wait(0.35 / speed_mult)
	if H._dead(battle) or not is_instance_valid(lock) or lock.is_queued_for_deletion(): return
	lock.queue_free()
	var start := Vector2(-55.0 if from_left else box.size.x + 55.0, y_pos)
	var finish := Vector2(box.size.x - start.x, y_pos)
	var baton_size := Vector2(104, 18)
	var baton := H._spawn_rect_bullet_to(battle, start, finish, baton_size, 0.75 / speed_mult, red)
	H._skin_bullet_as_baton(baton, baton_size, not from_left)
	FX.trail(baton, Color(1.0, 0.55, 0.5, 0.5), 22, 4.0, 0.22, 10.0)
	await H._wait(0.85 / speed_mult)
	if H._dead(battle): return

static func _run_flashlight_sweep(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var beam_len := 200.0 if debuffed else 215.0
	var tip_width := 70.0 if debuffed else 80.0 # cone width at the far end of the beam
	var beam_color := Color(1.0, 0.92, 0.3, 0.8)
	H.boss_act(battle, "windup", 0.4)
	var passes := [
		{"pivot": Vector2(0.0, 0.0), "start": 0.12, "end": 1.65},
		{"pivot": Vector2(w, h), "start": PI + 0.12, "end": PI + 1.65},
		{"pivot": Vector2(w * 0.5, 0.0), "start": 0.45, "end": PI - 0.45},
	]
	for pass_idx in range(passes.size()):
		var p: Dictionary = passes[pass_idx]
		if H._dead(battle): break
		var first_tut: bool = battle.get("is_first_tutorial_dodge") == true
		var warn_dur: float = (0.9 if first_tut else 0.72) / speed_mult
		var pivot_pos: Vector2 = p["pivot"]
		var start_a: float = p["start"]
		var end_a: float = p["end"]

		# Telegraph: faint wedge over the whole area the beam will cover,
		# plus the beam "clicking on" a few times at its starting angle.
		await _flashlight_telegraph(battle, pivot_pos, start_a, end_a, beam_len, tip_width, warn_dur)
		if H._dead(battle): break

		var pivot := Node2D.new()
		pivot.position = pivot_pos
		pivot.rotation = start_a
		battle.bullet_container.add_child(pivot)
		var beam := _create_cone_bullet(battle, pivot, beam_len, 12.0, tip_width, beam_color)
		# "FREEZE!" (Undertale's Doggo): the guard only notices movement. Standing still in
		# the light is safe (cyan, same rule the Accountant's Audit Waves use later).
		_set_cone_mode(battle, beam, "cyan")
		var sweep_dur := 0.8 / speed_mult # slower: you have time to choose to stop
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation", end_a, sweep_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var state := {"puzzled": false}

		# Last pass: the batteries die mid-sweep, he smacks the flashlight, and it comes back
		# ORANGE: now he's waving it around blindly, so standing still gets you caught.
		if pass_idx == passes.size() - 1:
			await _watch_still_player(battle, beam, sweep_dur * 0.4, state)
			if is_instance_valid(beam) and not H._dead(battle):
				tw.pause()
				beam.set_meta("grace", true)
				beam.set_deferred("monitoring", false)
				await _flashlight_low_battery(battle, beam, pivot_pos, w)
				if H._dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				_set_cone_mode(battle, beam, "orange")
				FX.pop_text(battle.bullet_container, Vector2(clampf(pivot_pos.x, 60.0, w - 60.0), pivot_pos.y + 60.0), "MOVE!", Color(1.0, 0.6, 0.2), 20, 18.0, 0.8)
				await H._wait(0.35) # read the colour change first
				if H._dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				beam.remove_meta("grace")
				beam.set_deferred("monitoring", true)
				if is_instance_valid(pivot):
					tw.play()
			# Use timers, not tw.finished: if the turn ends and the pivot is freed, the tween dies and would never finish.
			await H._wait(sweep_dur * 0.6)
		else:
			await _watch_still_player(battle, beam, sweep_dur, state)
		if is_instance_valid(pivot):
			pivot.queue_free()
		await H._wait(0.25)

# Security Guard tutorial: one huge, slow flashlight cone that teaches the colour rule
# the rest of the game reuses. BLUE (cyan) = FREEZE (safe if you stand still in it),
# ORANGE = MOVE (safe if you keep moving in it). Pass 1 blue, pass 2 orange, pass 3 flips mid-sweep.
static func _run_tutorial_cone(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	if battle.get("turn_index") != null and int(battle.get("turn_index")) > 1:
		await _run_flashlight_sweep(battle, box, speed_mult, debuffed)
		return
	var w: float = box.size.x
	var h: float = box.size.y
	var pivot_pos := Vector2(w * 0.5, -18.0) # the guard holds the flashlight just above the box
	var beam_len: float = h + 90.0
	var tip_width: float = w * 0.62
	var left_a: float = PI * 0.5 + 0.62
	var right_a: float = PI * 0.5 - 0.62
	var label_pos := Vector2(w * 0.5, h * 0.5 - 40.0)
	var steps := [
		{"mode": "cyan", "text": "CYAN = FREEZE", "from": left_a, "to": right_a, "time": 2.6},
		{"mode": "orange", "text": "ORANGE = MOVE", "from": right_a, "to": left_a, "time": 2.6},
		{"mode": "cyan", "text": "", "from": left_a, "to": right_a, "time": 2.0, "flip": true},
	]
	H.boss_act(battle, "windup", 0.4)
	for step: Dictionary in steps:
		if H._dead(battle): return
		var mode: String = step["mode"]
		var col := Color(0.5, 0.92, 1.0) if mode == "cyan" else Color(1.0, 0.6, 0.2)
		if step["text"] != "":
			# Big rule card first, then the beam
			FX.pop_text(battle.bullet_container, label_pos, step["text"], col, 30, 22.0, 1.5)
			var sub := "stand still in the light" if mode == "cyan" else "keep moving in the light"
			FX.pop_text(battle.bullet_container, label_pos + Vector2(0, 34), sub, col.lightened(0.4), 15, 10.0, 1.5)
			H.boss_act(battle, "point")
			await H._wait(1.0)
			if H._dead(battle): return
		await _flashlight_telegraph(battle, pivot_pos, step["from"], step["to"], beam_len, tip_width, 0.8 / speed_mult, mode)
		if H._dead(battle): return
		var pivot := Node2D.new()
		pivot.position = pivot_pos
		pivot.rotation = step["from"]
		battle.bullet_container.add_child(pivot)
		var beam := _create_cone_bullet(battle, pivot, beam_len, 16.0, tip_width, Color(col.r, col.g, col.b, 0.75))
		_set_cone_mode(battle, beam, mode)
		var sweep: float = float(step["time"]) / speed_mult
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation", float(step["to"]), sweep).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var state := {"puzzled": false}
		if step.get("flip", false):
			# Final exam: the light changes colour halfway. The sweep pauses so you can read it.
			await _watch_still_player(battle, beam, sweep * 0.45, state)
			if is_instance_valid(beam) and not H._dead(battle):
				tw.pause()
				beam.set_meta("grace", true)
				beam.set_deferred("monitoring", false)
				_set_cone_mode(battle, beam, "orange")
				FX.pop_text(battle.bullet_container, label_pos, "ORANGE! MOVE!", Color(1.0, 0.6, 0.2), 26, 20.0, 0.9)
				H.boss_act(battle, "taunt")
				await H._wait(0.45)
				if H._dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				beam.remove_meta("grace")
				beam.set_deferred("monitoring", true)
				if is_instance_valid(pivot):
					tw.play()
			await H._wait(sweep * 0.55)
		else:
			await _watch_still_player(battle, beam, sweep, state)
		if is_instance_valid(pivot):
			var fade := pivot.create_tween()
			fade.tween_property(pivot, "modulate:a", 0.0, 0.2)
			fade.tween_callback(pivot.queue_free)
		await H._wait(0.45)
	if not H._dead(battle):
		FX.pop_text(battle.bullet_container, label_pos, "...you're a quick learner.", Color(1.0, 0.9, 0.5), 18, 14.0, 1.0)

# Flashlight "FREEZE!" rule: cyan = only hurts while you move, orange = only hurts while you stand still.
static func _set_cone_mode(battle: Control, beam: Area2D, mode: String) -> void:
	if not is_instance_valid(beam):
		return
	var was_registered: bool = beam.has_meta("color_mode")
	var prev_mode: String = str(beam.get_meta("color_mode", ""))
	beam.set_meta("color_mode", mode)
	if prev_mode != mode:
		FX.sfx("res://assets/audio/sfx/Finance_Gun-Freeze.wav" if mode == "cyan" else "res://assets/audio/sfx/Finance_Gun-Move.wav", -8.0)
	if not was_registered and battle.has_method("register_color_bullet"):
		battle.register_color_bullet(beam) # checked every frame while you're inside it
	var c := Color(0.5, 0.92, 1.0, 0.75) if mode == "cyan" else Color(1.0, 0.58, 0.18, 0.85)
	var polys: Array = []
	for child in beam.get_children():
		if child is Polygon2D:
			polys.append(child)
	if polys.size() >= 2:
		var visual: Polygon2D = polys[0]
		visual.color = c
		visual.vertex_colors = PackedColorArray([c, Color(c.r, c.g, c.b, c.a * 0.45), Color(c.r, c.g, c.b, c.a * 0.45), c])
		(polys[1] as Polygon2D).color = Color(c.r, c.g, c.b, 0.14)
	beam.modulate = Color(1.6, 1.6, 1.6)
	beam.create_tween().tween_property(beam, "modulate", Color.WHITE, 0.2)

# While the beam sweeps: if it passes over you while you hold still, the guard is
# puzzled ("?" over him and over you). That's the feedback that freezing worked.
static func _watch_still_player(battle: Control, beam: Area2D, seconds: float, state: Dictionary) -> void:
	var t := 0.0
	while t < seconds and not H._dead(battle):
		await H._tree().physics_frame
		if H._dead(battle): return
		t += battle.get_physics_process_delta_time()
		if state["puzzled"] or not is_instance_valid(beam) or not beam.monitoring:
			continue
		if str(beam.get_meta("color_mode", "")) == "cyan" and beam.overlaps_body(battle.soul_player) and battle.soul_player.velocity.length() <= 12.0:
			state["puzzled"] = true
			FX.pop_text(battle.bullet_container, battle.view_to_box(battle.soul_player.position) + Vector2(0, -30), "?", Color(0.6, 0.95, 1.0), 26, 20.0, 0.7)
			var spr := H._boss_sprite(battle)
			if spr:
				FX.pop_text(spr.get_parent(), spr.position + Vector2(spr.size.x * 0.92, 40.0), "...huh?", Color(1.0, 0.9, 0.5), 18, 16.0, 0.9)
				H.boss_act(battle, "point")

# Builds a flashlight-cone bullet: narrow at the pivot, wide at the tip. Hitbox matches the cone.
static func _create_cone_bullet(battle: Control, parent_node: Node2D, length: float, base_width: float, tip_width: float, color: Color) -> Area2D:
	var pts := PackedVector2Array([
		Vector2(0.0, -base_width * 0.5), Vector2(length, -tip_width * 0.5),
		Vector2(length, tip_width * 0.5), Vector2(0.0, base_width * 0.5),
	])
	var area := Area2D.new()
	area.collision_layer = 2
	area.collision_mask = 1
	area.set_meta("is_bullet", true)
	var col := CollisionPolygon2D.new()
	col.polygon = pts
	area.add_child(col)
	var visual := Polygon2D.new()
	visual.polygon = pts
	visual.color = color
	# Brighter near the flashlight, fading toward the tip
	visual.vertex_colors = PackedColorArray([color, Color(color.r, color.g, color.b, color.a * 0.45), Color(color.r, color.g, color.b, color.a * 0.45), color])
	area.add_child(visual)
	# Soft outer glow around the cone
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([
		Vector2(0.0, -base_width), Vector2(length + 10.0, -tip_width * 0.5 - 16.0),
		Vector2(length + 10.0, tip_width * 0.5 + 16.0), Vector2(0.0, base_width),
	])
	glow.color = Color(color.r, color.g, color.b, 0.12)
	glow.show_behind_parent = true
	area.add_child(glow)
	# Flashlight lens: bright dot at the pivot
	for ring in [[22.0, 0.22], [12.0, 0.9]]:
		var lens := Polygon2D.new()
		var circ := PackedVector2Array()
		for k in range(16):
			circ.append(Vector2.from_angle(k * TAU / 16.0) * float(ring[0]))
		lens.polygon = circ
		lens.color = Color(1.0, 0.98, 0.85, float(ring[1]))
		area.add_child(lens)
	# Dust specks floating in the light
	var dust := CPUParticles2D.new()
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(length * 0.45, tip_width * 0.3)
	dust.position = Vector2(length * 0.55, 0.0)
	dust.amount = 26
	dust.lifetime = 0.7
	dust.spread = 180.0
	dust.initial_velocity_min = 5.0
	dust.initial_velocity_max = 25.0
	dust.gravity = Vector2.ZERO
	dust.scale_amount_min = 1.5
	dust.scale_amount_max = 3.0
	dust.color = Color(1.0, 1.0, 0.85, 0.8)
	dust.color_ramp = FX._fade_ramp()
	area.add_child(dust)
	dust.emitting = true
	area.body_entered.connect(func(body: Node2D):
		if not is_instance_valid(battle) or not is_instance_valid(area):
			return
		if body == battle.soul_player:
			if battle.has_method("is_bullet_hit_valid") and not battle.is_bullet_hit_valid(area):
				return
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	parent_node.add_child(area)
	return area

static func _flashlight_telegraph(battle: Control, pivot_pos: Vector2, start_a: float, end_a: float, length: float, tip_width: float, duration: float, mode: String = "cyan") -> void:
	var is_orange := mode == "orange"
	var holder := Node2D.new()
	holder.position = pivot_pos
	battle.bullet_container.add_child(holder)
	# Danger wedge (pie slice) covering the full sweep
	var wedge := Polygon2D.new()
	var pts := PackedVector2Array([Vector2.ZERO])
	var steps := 16
	for i in range(steps + 1):
		var a: float = lerpf(start_a, end_a, float(i) / steps)
		pts.append(Vector2.from_angle(a) * length)
	wedge.polygon = pts
	wedge.color = Color(1.0, 0.6, 0.2, 0.1) if is_orange else Color(0.45, 0.9, 1.0, 0.1)
	holder.add_child(wedge)
	var mid_a: float = (start_a + end_a) * 0.5
	var tag := FX.outlined_label("MOVE!" if is_orange else "FREEZE!", 16, Color(1.0, 0.65, 0.3) if is_orange else Color(0.5, 0.95, 1.0))
	tag.size = Vector2(100, 22)
	tag.position = Vector2.from_angle(mid_a) * length * 0.6 - tag.size * 0.5
	holder.add_child(tag)
	# Ghost beam at the start angle that flickers on like a flashlight switch
	var ghost := Polygon2D.new()
	ghost.polygon = PackedVector2Array([
		Vector2(0.0, -6.0), Vector2(length, -tip_width * 0.5),
		Vector2(length, tip_width * 0.5), Vector2(0.0, 6.0),
	])
	ghost.rotation = start_a
	ghost.color = Color(1.0, 0.92, 0.3, 0.0)
	holder.add_child(ghost)
	var flick := ghost.create_tween()
	var blink := duration / 6.0
	for i in range(3):
		flick.tween_property(ghost, "color:a", 0.35, 0.0)
		flick.tween_interval(blink)
		flick.tween_property(ghost, "color:a", 0.0, 0.0)
		flick.tween_interval(blink)
	await H._wait(duration)
	if is_instance_valid(holder):
		holder.queue_free()

# Gag: beam sputters out for a moment ("low battery"), then comes back on.
static func _flashlight_low_battery(battle: Control, beam: Area2D, pivot_pos: Vector2, box_w: float) -> void:
	var lbl := Label.new()
	lbl.text = "*click click* ...LOW BATTERY?!"
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.modulate = Color(1.0, 0.92, 0.3)
	lbl.position = Vector2(clampf(pivot_pos.x - 110.0, 4.0, box_w - 224.0), pivot_pos.y + 8.0)
	battle.bullet_container.add_child(lbl)
	# Sputter: blink twice, then fully off (no hitbox) for a short safe window
	for i in range(2):
		beam.visible = false
		await H._wait(0.07)
		if not is_instance_valid(beam): break
		beam.visible = true
		await H._wait(0.07)
		if not is_instance_valid(beam): break
	if is_instance_valid(beam):
		beam.visible = false
		beam.set_deferred("monitoring", false)
	await H._wait(0.45)
	if is_instance_valid(lbl):
		lbl.text = "*smack* ...ok it works"
	if is_instance_valid(beam) and not H._dead(battle):
		beam.visible = true
	await H._wait(0.15)
	if is_instance_valid(lbl):
		var tw := lbl.create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(lbl.queue_free)

# Janitor's mop wave (undodgeable on purpose: the Hallway Janitor can't be beaten).
# The mop flings water from the janitor (above the box) down to one side of the box,
# then a full-height wave of mop water rolls in from that side and shoves the player
# across the box into the opposite wall.
# A full-height wall of mop water surges sideways from the left edge and shoves the
# player all the way across the box into the opposite wall, then keeps pouring.
static func _run_janitor_wipe(battle: Control, box: Panel) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var cy: float = h * 0.5
	var mop_x := -56.0
	var water := Color(0.3, 0.65, 0.95, 0.85)

	var root := Node2D.new()
	battle.bullet_container.add_child(root)
	H.boss_act(battle, "slam")

	# --- Telegraph: mop shakes on the left side, splashes begin ---
	var mop := ColorRect.new()
	mop.size = Vector2(18.0, 74.0)
	mop.position = Vector2(mop_x - 9.0, cy - 37.0)
	mop.color = Color(0.85, 0.85, 0.75)
	mop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mop)
	var mt := mop.create_tween().set_loops(6)
	mt.tween_property(mop, "position:y", cy - 45.0, 0.06)
	mt.tween_property(mop, "position:y", cy - 29.0, 0.06)
	var lbl := Label.new()
	lbl.text = "*squeak squeak*"
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.modulate = Color(0.6, 0.95, 1.0)
	lbl.position = Vector2(12.0, cy - 58.0)
	root.add_child(lbl)
	for i in range(6):
		var drop := ColorRect.new()
		drop.size = Vector2(9, 6)
		drop.color = Color(0.6, 0.9, 1.0, 0.95)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drop.position = Vector2(mop_x + 8.0, cy + randf_range(-30.0, 30.0))
		root.add_child(drop)
		var dt := drop.create_tween()
		dt.tween_interval(i * 0.1)
		dt.tween_property(drop, "position:x", w * randf_range(0.2, 0.5), 0.3).set_ease(Tween.EASE_IN)
		dt.tween_property(drop, "modulate:a", 0.0, 0.1)
	await H._wait(0.75)
	if H._dead(battle) or not is_instance_valid(root): return
	lbl.hide()

	# --- The horizontal flood ---
	var poly := Polygon2D.new()
	poly.color = water
	root.add_child(poly)
	var foam := Line2D.new() # white foam on the wave's leading edge
	foam.width = 10.0
	foam.default_color = Color(0.92, 0.98, 1.0, 0.95)
	root.add_child(foam)
	var spray := CPUParticles2D.new()
	spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spray.amount = 70
	spray.lifetime = 0.45
	spray.direction = Vector2.RIGHT
	spray.spread = 55.0
	spray.initial_velocity_min = 60.0
	spray.initial_velocity_max = 170.0
	spray.gravity = Vector2(0, 220)
	spray.scale_amount_min = 2.0
	spray.scale_amount_max = 5.0
	spray.color = Color(0.85, 0.96, 1.0, 0.95)
	spray.color_ramp = FX._fade_ramp()
	spray.z_index = 3
	root.add_child(spray)
	spray.emitting = true
	var bubbles := CPUParticles2D.new()
	bubbles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bubbles.amount = 40
	bubbles.lifetime = 0.9
	bubbles.direction = Vector2.UP
	bubbles.spread = 20.0
	bubbles.initial_velocity_min = 20.0
	bubbles.initial_velocity_max = 60.0
	bubbles.gravity = Vector2.ZERO
	bubbles.scale_amount_min = 2.0
	bubbles.scale_amount_max = 4.0
	bubbles.color = Color(0.75, 0.92, 1.0, 0.7)
	bubbles.color_ramp = FX._fade_ramp()
	root.add_child(bubbles)
	bubbles.emitting = true
	var gush := CPUParticles2D.new()
	gush.position = Vector2(mop_x + 8.0, cy)
	gush.amount = 40
	gush.lifetime = 0.35
	gush.direction = Vector2.RIGHT
	gush.spread = 35.0
	gush.initial_velocity_min = 120.0
	gush.initial_velocity_max = 240.0
	gush.gravity = Vector2(0, 260)
	gush.scale_amount_min = 3.0
	gush.scale_amount_max = 6.0
	gush.color = Color(0.55, 0.85, 1.0, 0.95)
	gush.color_ramp = FX._fade_ramp()
	root.add_child(gush)
	gush.emitting = true
	# No hitbox: the wave first shoves the soul across and pins it to the right wall,
	# THEN the lethal hit lands (touch = instant loss would hide the push).
	var pinned_t := 0.0
	var hit_done := false

	var soul: Node2D = battle.soul_player
	var r := 17.0
	var sweep_dur := 1.15
	var pour_dur := 1.3
	var spread_x := 48.0
	var t := 0.0
	var shook := false
	var said_more := false
	while t < sweep_dur + pour_dur:
		await H._tree().physics_frame
		if H._dead(battle) or not is_instance_valid(root): return
		t += battle.get_physics_process_delta_time()
		var f: float = clampf(t / sweep_dur, 0.0, 1.0)
		var front_x: float = lerpf(mop_x + 12.0, w + 30.0, f * f)
		var wob: float = sin(t * 25.0) * 6.0
		var side_x: float = minf(front_x, spread_x)
		var spread: float = clampf((front_x - mop_x) / (spread_x - mop_x), 0.0, 1.0)
		var half_h: float = lerpf(34.0, h * 0.5, spread)
		var pts := PackedVector2Array([
			Vector2(mop_x, cy - 28.0 + wob), Vector2(side_x, cy - half_h),
			Vector2(front_x, cy - half_h), Vector2(front_x, cy + half_h),
			Vector2(side_x, cy + half_h), Vector2(mop_x, cy + 28.0 + wob),
		])
		poly.polygon = pts
		foam.points = PackedVector2Array([Vector2(front_x, cy - half_h), Vector2(front_x + wob, cy), Vector2(front_x, cy + half_h)])
		spray.position = Vector2(front_x, cy)
		spray.emission_rect_extents = Vector2(3.0, half_h)
		spray.emitting = front_x < w + 10.0
		var water_left: float = maxf(side_x, 0.0)
		bubbles.position = Vector2((water_left + minf(front_x, w)) * 0.5, cy)
		bubbles.emission_rect_extents = Vector2(maxf((minf(front_x, w) - water_left) * 0.5, 1.0), half_h * 0.9)
		# Shove the soul sideways into the opposite right wall
		var front_view: float = battle.box_to_view(Vector2(front_x, 0.0)).x
		if soul.position.x - r < front_view:
			soul.position.x = front_view + r
			if battle.has_method("_clamp_soul"):
				battle._clamp_soul()
			var right_wall_view: float = battle.box_to_view(Vector2(w, 0.0)).x
			if absf(right_wall_view - soul.position.x) <= r + 2.0:
				pinned_t += battle.get_physics_process_delta_time()
				if not shook and battle.has_method("shake_box"):
					shook = true
					battle.shake_box(11.0, 0.22)
					FX.pop_text(root, Vector2(w - 52.0, cy), "*SPLOOOSH*", Color(0.8, 0.97, 1.0), 32, 24.0, 0.55)
				if pinned_t >= 0.35 and not hit_done:
					hit_done = true
					battle.damage_player(battle.enemy_data.get("damage", 15))
					if H._dead(battle): return
		if t > sweep_dur and not said_more:
			said_more = true
			lbl.show()
			lbl.text = "...it just keeps coming"
	if not hit_done and not H._dead(battle):
		battle.damage_player(battle.enemy_data.get("damage", 15))
	if is_instance_valid(root):
		var fade := root.create_tween()
		fade.tween_property(root, "modulate:a", 0.0, 0.3)
		fade.tween_callback(root.queue_free)
	await H._wait(0.35)
	if H._dead(battle): return
