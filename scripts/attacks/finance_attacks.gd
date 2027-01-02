# res://scripts/attacks/finance_attacks.gd
# Attack builders for Finance Guy (Accountant) fight.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

static func run_bear_and_bull(battle: Control, box: Panel, speed_mult: float) -> void:
	var order: Array = [
		["bull", "bull", "bear", "bull"],
		["bear", "bull", "bear", "bear"],
		["bull", "bear", "bear", "bull"],
	].pick_random()
	for kind: String in order:
		if H._dead(battle): break
		var is_bull := kind == "bull"
		var tint := Color(0.25, 0.85, 0.4) if is_bull else Color(0.95, 0.25, 0.25)
		if is_bull:
			# BULL: owns the top or bottom half, charges sideways
			var half_y: float = box.size.y * (0.25 if randf() < 0.5 else 0.75)
			var sz := Vector2(96.0, 86.0)
			var from_left := randf() < 0.5
			var start := Vector2(-sz.x * 0.5 - 12.0 if from_left else box.size.x + sz.x * 0.5 + 12.0, half_y)
			var finish := Vector2(box.size.x + sz.x if from_left else -sz.x, half_y)
			await _telegraph_charge(battle, Vector2(box.size.x * 0.5, half_y), Vector2(box.size.x, sz.y), start, finish, sz, tint, 0.36 / speed_mult, kind, speed_mult)
		else:
			# BEAR: owns the left or right half, slams down
			var half_x: float = box.size.x * (0.25 if randf() < 0.5 else 0.75)
			var sz := Vector2(84.0, 96.0)
			var start := Vector2(half_x, -sz.y * 0.5 - 12.0)
			var finish := Vector2(half_x, box.size.y + sz.y)
			await _telegraph_charge(battle, Vector2(half_x, box.size.y * 0.5), Vector2(sz.x, box.size.y), start, finish, sz, tint, 0.32 / speed_mult, kind, speed_mult)
		if H._dead(battle): return
		await H._wait(0.22 / speed_mult)
		if H._dead(battle): return

static func _run_audit_blasters(battle: Control, box: Panel, speed_mult: float, debuffed: bool, mix_cyan: bool = false) -> void:
	# The Accountant's tape gun (assets/tape gun 32.png) pops up at the edge, aims at you
	# and fires a strip of RED (or CYAN FREEZE on Insider Trading) TAPE right across the box.
	var shots := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var tape_w := 26.0
	var last_side := -1
	for s in range(shots):
		if H._dead(battle): break
		var is_cyan := mix_cyan and (s % 2 == 1)
		var side := randi() % 4
		if side == last_side:
			side = (side + 1 + randi() % 3) % 4
		last_side = side
		var anchor := Vector2.ZERO
		match side:
			0: anchor = Vector2(randf_range(30.0, w - 30.0), -22.0)
			1: anchor = Vector2(randf_range(30.0, w - 30.0), h + 22.0)
			2: anchor = Vector2(-22.0, randf_range(24.0, h - 24.0))
			3: anchor = Vector2(w + 22.0, randf_range(24.0, h - 24.0))

		var target: Vector2 = battle.view_to_box(battle.soul_player.position).clamp(Vector2(18, 18), box.size - Vector2(18, 18))
		var dir: Vector2 = (target - anchor).normalized()
		# The tape runs from the gun to just past the far wall of the box
		var t_exit := 2000.0
		if absf(dir.x) > 0.001:
			t_exit = minf(t_exit, ((w if dir.x > 0.0 else 0.0) - anchor.x) / dir.x)
		if absf(dir.y) > 0.001:
			t_exit = minf(t_exit, ((h if dir.y > 0.0 else 0.0) - anchor.y) / dir.y)
		var length: float = clampf(t_exit + 24.0, 120.0, 700.0)

		var aim := Line2D.new() # faint band = exactly where the tape will land
		aim.points = PackedVector2Array([anchor, anchor + dir * length])
		aim.width = tape_w
		aim.default_color = Color(0.22, 0.90, 1.0, 0.20) if is_cyan else Color(1.0, 0.92, 0.28, 0.16)
		battle.bullet_container.add_child(aim)
		var core := Line2D.new() # dashed-looking centre line
		core.points = aim.points
		core.width = 2.0
		core.default_color = Color(0.22, 0.90, 1.0, 0.90) if is_cyan else Color(1.0, 0.92, 0.28, 0.8)
		battle.bullet_container.add_child(core)

		# The gun slides in from outside the box; its nozzle ends at the anchor
		var gun: Node2D = FX.sprite("res://assets/tape gun 32.png", Vector2(96, 96))
		if gun == null:
			gun = H._circle(14.0, Color(0.95, 0.55, 0.3))
		if is_cyan:
			gun.modulate = Color(0.45, 0.95, 1.0)
		gun.rotation = dir.angle()
		if dir.x < -0.01:
			gun.scale.y = -absf(gun.scale.y) # keep the handle pointing down
		gun.z_index = 3
		var gun_rest: Vector2 = anchor - dir * 28.0 # nozzle tip is ~9.5px right of centre at 1x
		gun.position = gun_rest - dir * 34.0
		battle.bullet_container.add_child(gun)
		H._boss_cue(battle, anchor, "point")
		gun.create_tween().tween_property(gun, "position", gun_rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		var tag_lbl: Label = null
		if is_cyan:
			tag_lbl = FX.outlined_label("FREEZE!", 12, Color(0.35, 0.95, 1.0))
			tag_lbl.position = (target + anchor) * 0.5 - Vector2(24, 22)
			battle.bullet_container.add_child(tag_lbl)

		var lock_t := 0.8 / speed_mult
		await H._wait(lock_t * 0.7)
		# LOCKED: last moment to step out, band turns red (or bright cyan) and the gun shakes
		if is_instance_valid(aim): aim.default_color = Color(0.18, 0.90, 1.0, 0.34) if is_cyan else Color(1.0, 0.3, 0.3, 0.28)
		if is_instance_valid(core): core.default_color = Color(0.18, 0.90, 1.0, 0.98) if is_cyan else Color(1.0, 0.3, 0.3, 0.95)
		if is_instance_valid(gun):
			var shake := gun.create_tween().set_loops(3)
			shake.tween_property(gun, "position", gun_rest + dir.orthogonal() * 2.0, 0.04)
			shake.tween_property(gun, "position", gun_rest - dir.orthogonal() * 2.0, 0.04)
		await H._wait(lock_t * 0.3)
		if is_instance_valid(aim): aim.queue_free()
		if is_instance_valid(core): core.queue_free()
		if is_instance_valid(tag_lbl): tag_lbl.queue_free()
		if H._dead(battle):
			if is_instance_valid(gun): gun.queue_free()
			continue

		if is_cyan:
			FX.sfx("res://assets/audio/sfx/Finance_Gun-Freeze.wav", -4.0)
			# Same unrolling tape as the red shots, just cyan (only hurts if you're moving)
			_fire_red_tape(battle, anchor, dir, length, tape_w, true)
		else:
			FX.sfx("res://assets/audio/sfx/Finance_Gun-Move.wav", -4.0)
			_fire_red_tape(battle, anchor, dir, length, tape_w)
		H.boss_act(battle, "lunge")
		if is_instance_valid(gun): # recoil, then the gun ducks back out
			var rc := gun.create_tween()
			rc.tween_property(gun, "position", gun_rest - dir * 12.0, 0.06)
			rc.tween_property(gun, "position", gun_rest, 0.12)
			rc.tween_interval(0.25)
			rc.tween_property(gun, "position", gun_rest - dir * 40.0, 0.15)
			rc.parallel().tween_property(gun, "modulate:a", 0.0, 0.15)
			rc.tween_callback(gun.queue_free)
		FX.burst(battle.bullet_container, anchor, (Color(0.35, 0.95, 1.0) if is_cyan else Color(1.0, 0.35, 0.35)), 10, 180.0, 4.0, 0.3, dir, 35.0)
		if battle.has_method("shake_box"):
			battle.shake_box(3.5, 0.12)
		await H._wait(0.62)

# A strip of red tape that shoots out of the gun (unrolls in ~0.15s), sticks for a
# moment, then gets ripped off. "RED TAPE" is printed along it.
static func _fire_red_tape(battle: Control, from: Vector2, dir: Vector2, length: float, tape_w: float, cyan: bool = false) -> void:
	var tape := Area2D.new()
	tape.collision_layer = 2
	tape.collision_mask = 1
	tape.set_meta("is_bullet", true)
	if cyan:
		tape.set_meta("color_mode", "cyan")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(tape)
	tape.position = from
	tape.rotation = dir.angle()
	var tc := CollisionShape2D.new()
	var tr := RectangleShape2D.new()
	tr.size = Vector2(1.0, tape_w - 6.0) # a bit thinner than the drawn tape
	tc.shape = tr
	tape.add_child(tc)
	var strip := ColorRect.new()
	strip.color = Color(0.10, 0.62, 0.80, 0.96) if cyan else Color(0.85, 0.09, 0.13, 0.96)
	strip.size = Vector2(0.0, tape_w)
	strip.position = Vector2(0.0, -tape_w * 0.5)
	strip.clip_contents = true
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.add_child(strip)
	var shine := ColorRect.new() # glossy top edge
	shine.color = Color(0.7, 1.0, 1.0, 0.7) if cyan else Color(1.0, 0.6, 0.6, 0.7)
	shine.size = Vector2(length, 2.0)
	shine.position = Vector2(0.0, 3.0)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shine)
	var shade := ColorRect.new() # darker bottom edge
	shade.color = Color(0.0, 0.22, 0.34, 0.7) if cyan else Color(0.4, 0.0, 0.04, 0.7)
	shade.size = Vector2(length, 3.0)
	shade.position = Vector2(0.0, tape_w - 3.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shade)
	var upside_down: bool = cos(tape.rotation) < -0.01
	var x := 12.0
	while x < length:
		var t := FX.outlined_label("FREEZE" if cyan else "RED TAPE", 12, Color(1.0, 0.95, 0.88))
		t.size = Vector2(84.0, tape_w)
		t.position = Vector2(x, 0.0)
		if upside_down: # keep the words readable
			t.pivot_offset = t.size * 0.5
			t.rotation = PI
		strip.add_child(t)
		x += 100.0
	tape.body_entered.connect(func(body: Node2D):
		if not is_instance_valid(battle) or not is_instance_valid(tape):
			return
		if body == battle.soul_player:
			if battle.has_method("is_bullet_hit_valid") and not battle.is_bullet_hit_valid(tape):
				return
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	battle.bullet_container.add_child(tape)
	var tw := tape.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_method(func(v: float):
		strip.size.x = v
		tr.size.x = maxf(v, 1.0)
		tc.position.x = v * 0.5
	, 0.0, length, 0.15)
	tw.tween_interval(0.32)
	tw.tween_callback(func(): tc.set_deferred("disabled", true)) # ripped off: harmless now
	tw.tween_property(tape, "scale:y", 0.15, 0.14).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(tape, "modulate:a", 0.0, 0.14)
	tw.tween_callback(tape.queue_free)

static func _run_spreadsheet_rain(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	FX.sfx("res://assets/audio/sfx/Finance_Shelfdrop-attack.wav", -6.0)
	var cols := 7
	var col_w := box.size.x / cols
	var cell_sz := Vector2(col_w * 0.68, 26.0)
	var grid := Node2D.new()
	battle.bullet_container.add_child(grid)
	var grid_size := box.size
	grid.draw.connect(func():
		var ink := Color(0.75, 0.95, 0.82, 0.16)
		for c in range(1, cols):
			grid.draw_line(Vector2(c * col_w, 0), Vector2(c * col_w, grid_size.y), ink)
		for row in range(1, ceili(grid_size.y / cell_sz.y)):
			var y := grid_size.y - row * cell_sz.y
			grid.draw_line(Vector2(0, y), Vector2(grid_size.x, y), ink)
	)
	var piles: Array[Array] = []
	for c in range(cols):
		piles.append([])
		var letter := FX.outlined_label(String.chr(65 + c), 13, Color(0.76, 0.94, 0.83))
		letter.size = Vector2(col_w, 20)
		letter.position = Vector2(c * col_w, -21)
		grid.add_child(letter)

	var safe_col := randi() % cols
	var safe_band := ColorRect.new()
	safe_band.color = Color(0.3, 1.0, 0.45, 0.10)
	safe_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_child(safe_band)
	for wave in range(4):
		if wave > 0:
			safe_col = clampi(safe_col + randi_range(-1, 1), 0, cols - 1)
		var safe_cols: Array[int] = [safe_col]
		if debuffed:
			safe_cols.append(safe_col + 1 if safe_col < cols - 1 else safe_col - 1)
		safe_band.position.x = safe_cols.min() * col_w
		safe_band.size = Vector2(col_w * safe_cols.size(), box.size.y)
		var warn_t := 1.0 / speed_mult
		for c in range(cols):
			var pos := Vector2((c + 0.5) * col_w, box.size.y * 0.5)
			if c in safe_cols:
				for cell in piles[c]:
					if is_instance_valid(cell): cell.queue_free()
				piles[c].clear()
				H._flash_warning_lane(battle, pos, Vector2(col_w - 4.0, box.size.y), warn_t, Color(0.3, 1.0, 0.45), "SAFE")
			else:
				H._flash_warning_lane(battle, pos, Vector2(cell_sz.x, box.size.y), warn_t)
		await H._wait(warn_t)
		if H._dead(battle): return
		var longest := 0.0
		for c in range(cols):
			if c in safe_cols: continue
			# Undo may have cleared the cells since the previous wave.
			piles[c] = piles[c].filter(is_instance_valid)
			var depth := piles[c].size()
			var x := (c + 0.5) * col_w
			var start := Vector2(x, -cell_sz.y * 0.5)
			var floor_y := box.size.y - (depth + 0.5) * cell_sz.y
			var fall_t := (floor_y - start.y) / (170.0 * speed_mult)
			longest = maxf(longest, fall_t)
			var cell := H._create_bullet_area(battle, start, cell_sz, Color(0.95, 0.28, 0.28))
			H._spreadsheet_cell(cell, cell_sz)
			var fall := cell.create_tween()
			fall.tween_property(cell, "position:y", floor_y, fall_t)
			if depth < 2:
				piles[c].append(cell)
			else:
				fall.tween_callback(cell.queue_free)
		await H._wait(longest + 0.3 / speed_mult)
		if H._dead(battle): return
	grid.queue_free()

static func _run_wall_slam(battle: Control, box: Panel, speed_mult: float, debuffed: bool, add_color_sweep: bool = false) -> void:
	var slams := 2 if debuffed else 3
	var arrows := ["<", ">", "^", "v"]
	var prev := -1
	var w: float = box.size.x
	var h: float = box.size.y
	var r := 18.0

	for s in range(slams):
		if H._dead(battle): break
		var wall := randi() % 4
		while wall == prev:
			wall = randi() % 4
		prev = wall

		var warn_pos := Vector2(w * 0.5, h * 0.5)
		var warn_sz := Vector2(20, h)
		match wall:
			0:
				warn_pos = Vector2(10, h * 0.5)
				warn_sz = Vector2(20, h)
			1:
				warn_pos = Vector2(w - 10, h * 0.5)
				warn_sz = Vector2(20, h)
			2:
				warn_pos = Vector2(w * 0.5, 10)
				warn_sz = Vector2(w, 20)
			3:
				warn_pos = Vector2(w * 0.5, h - 10)
				warn_sz = Vector2(w, 20)

		H._flash_edge_arrow(battle, Vector2(w * 0.5, h * 0.5), arrows[wall], Color(1.0, 0.85, 0.2), 0.36 / speed_mult)
		await H._flash_warning_lane(battle, warn_pos, warn_sz, maxf(0.40 / speed_mult, 0.30), Color(1.0, 0.85, 0.2))
		if H._dead(battle): break

		var cur: Vector2 = battle.view_to_box(battle.soul_player.position)
		var slam_local := cur
		match wall:
			0: slam_local.x = r
			1: slam_local.x = w - r
			2: slam_local.y = r
			3: slam_local.y = h - r

		# The fling supplies the impact shake at contact.
		FX.sfx("res://assets/audio/sfx/Finance_Pull-Attack.wav", -4.0)
		H.boss_act(battle, "slam", 0.3, 0.0, false)
		var fling := battle.create_tween()
		fling.tween_property(battle.soul_player, "position", battle.box_to_view(slam_local), 0.16 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await fling.finished
		if H._dead(battle): return
		FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -4.0)
		if battle.has_method("shake_box"):
			battle.shake_box(8.0, 0.18)
		FX.burst(battle.bullet_container, slam_local, Color(1.0, 0.95, 0.7), 12, 160.0, 4.0, 0.35)

		# Erupt spikes inward from THAT wall with 2 adjacent safe openings so player can always escape
		var segs := 4
		var soul_pos_along := slam_local.y / h if wall < 2 else slam_local.x / w
		var soul_seg := clampi(int(soul_pos_along * float(segs)), 0, segs - 1)
		var step_dir := -1 if soul_seg == segs - 1 else (1 if soul_seg == 0 else (-1 if randf() < 0.5 else 1))
		var safe_a := soul_seg
		var safe_b := clampi(safe_a + step_dir, 0, segs - 1)
		var warn_wait := 0.88 / speed_mult
		var reach := 0.40 * (w if wall < 2 else h)
		var strike_specs: Array[Dictionary] = []

		for k in range(segs):
			if k == safe_a or k == safe_b:
				continue
			if wall < 2:
				var seg_h := h / float(segs)
				var cy := (float(k) + 0.5) * seg_h
				var cx := reach * 0.5 if wall == 0 else w - reach * 0.5
				strike_specs.append({"pos": Vector2(cx, cy), "sz": Vector2(reach, seg_h - 8.0)})
			else:
				var seg_w := w / float(segs)
				var cx := (float(k) + 0.5) * seg_w
				var cy := reach * 0.5 if wall == 2 else h - reach * 0.5
				strike_specs.append({"pos": Vector2(cx, cy), "sz": Vector2(seg_w - 8.0, reach)})

		for sp in strike_specs:
			H._flash_warning_lane(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, warn_wait, Color(1.0, 0.25, 0.25))
		await H._wait(warn_wait)
		if H._dead(battle): return

		for sp in strike_specs:
			var spike := H._create_bullet_area(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, Color(0.96, 0.24, 0.28, 0.92))
			H._binder_stack(spike, sp["sz"] as Vector2)
			var inward: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][wall]
			var tip := spike.position + inward * reach * 0.5
			FX.burst(battle.bullet_container, tip, Color(1.0, 0.85, 0.6), 18, 225.0, 4.0, 0.32, inward, 65.0)
			H._free_after(spike, 0.24 / speed_mult)
		FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)
		await H._wait(0.32 / speed_mult)
		if H._dead(battle): return
		if add_color_sweep:
			var is_cyan := s % 2 == 0
			var sweep_dur := 1.55 / speed_mult
			var col := Color(0.18, 0.90, 1.0, 0.88) if is_cyan else Color(1.0, 0.56, 0.14, 0.88)
			var from_right: bool = true if wall == 0 else (false if wall == 1 else not is_cyan)
			var sx := w + 22.0 if from_right else -22.0
			var ex := -22.0 if from_right else w + 22.0
			var bar := H._create_bullet_area(battle, Vector2(sx, h * 0.5), Vector2(32.0, h), col)
			bar.set_meta("color_mode", "cyan" if is_cyan else "orange")
			if battle.has_method("register_color_bullet"):
				battle.register_color_bullet(bar)
			var lbl := FX.outlined_label("AUDIT FREEZE" if is_cyan else "LIQUIDATE! MOVE!", 11, col.lightened(0.45))
			lbl.position = Vector2(-46, -10)
			bar.add_child(lbl)
			await H._telegraph_and_sweep(battle, bar, Vector2(ex, h * 0.5), sweep_dur)
			if H._dead(battle): return
			await H._wait(0.85 / speed_mult)
			if H._dead(battle): return

static func _run_audit_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var waves := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var sweep_spd: float = 210.0 * speed_mult
	var crossing := (w + 48.0) / sweep_spd

	for i in range(waves):
		if H._dead(battle): break
		var is_cyan := i % 2 == 0
		var col := Color(0.18, 0.90, 1.0, 0.88) if is_cyan else Color(1.0, 0.56, 0.14, 0.88)
		var tag := "FREEZE" if is_cyan else "MOVE!"
		var from_left := (i >> 1) % 2 == 0
		var start_x := -24.0 if from_left else w + 24.0
		var end_x := w + 24.0 if from_left else -24.0

		H._boss_cue(battle, Vector2(start_x, h * 0.5), "point", col)
		FX.sfx("res://assets/audio/sfx/Finance_Gun-Freeze.wav" if is_cyan else "res://assets/audio/sfx/Finance_Gun-Move.wav", -5.0)
		var dur := crossing * (1.55 if i == 0 else 1.0)
		var beam := H._create_bullet_area(battle, Vector2(start_x, h * 0.5), Vector2(36.0, h), col)
		beam.set_meta("color_mode", "cyan" if is_cyan else "orange")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(beam)
		H._laser_skin(beam, Vector2(0, -h * 0.5 - 6.0), Vector2(0, h * 0.5 + 6.0), 24.0, Color(col.r, col.g, col.b), -1.0, false)
		var scan := Node2D.new()
		var lead := 16.0 if from_left else -16.0
		scan.draw.connect(func():
			scan.draw_line(Vector2(lead, -h * 0.5), Vector2(lead, h * 0.5), col.lightened(0.5), 2.0)
			for y in range(0, int(h), 8):
				var line_y := y - h * 0.5
				scan.draw_line(Vector2(-lead, line_y), Vector2(lead, line_y), Color(col, 0.55))
		)
		beam.add_child(scan)
		var lbl := FX.outlined_label("AUDIT  /  " + tag, 14)
		lbl.size = Vector2(132, 22)
		lbl.position = -lbl.size * 0.5
		lbl.pivot_offset = lbl.size * 0.5
		lbl.rotation = -PI * 0.5
		beam.add_child(lbl)
		await H._telegraph_and_sweep(battle, beam, Vector2(end_x, h * 0.5), dur)
		if H._dead(battle): return
		if is_instance_valid(beam):
			FX.trail(beam, Color(col.r, col.g, col.b, 0.5), 30, 4.0, 0.3, 15.0)

		# Let the reminder and any reversing scan clear before the next rule.
		var gap := 0.92 / speed_mult
		var wait_t := dur if i == 0 or i % 2 == 1 or i == waves - 1 else gap
		await H._wait(wait_t)
		if H._dead(battle): return

static func _run_candlestick_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# A live price chart scrolls in from the right. Every hazard is a real candlestick:
	# a body from open to close (green = price went up, red = went down) with thin wicks
	# to the high and low. Candles take turns above and below a smooth safe lane, so
	# there is always a way through; long wicks can reach the edges, so you can't just
	# hug the top or bottom.
	var w: float = box.size.x
	var h: float = box.size.y
	var count := 8 if debuffed else 10
	var scroll: float = 160.0 * speed_mult
	var interval: float = 82.0 / scroll # candles ~82px apart
	var lane_half := 36.0 if debuffed else 30.0
	var body_w := 24.0
	var holder := Node2D.new()
	battle.bullet_container.add_child(holder)
	for gy in range(1, 4): # faint chart grid
		var g := ColorRect.new()
		g.size = Vector2(w, 1)
		g.position = Vector2(0, h * gy / 4.0)
		g.color = Color(0.6, 1.0, 0.7, 0.08)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(g)
	var tick := FX.outlined_label("", 13)
	tick.size = Vector2(190, 18)
	tick.position = Vector2(w - 190.0, -24.0)
	tick.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	holder.add_child(tick)
	var value := 100.0
	var phase := randf() * TAU
	var prev_lane := h * 0.5
	for i in range(count):
		if H._dead(battle) or not is_instance_valid(holder): break
		var lane: float = clampf(h * 0.5 + h * 0.27 * sin(float(i) * 0.75 + phase), lane_half + 8.0, h - lane_half - 8.0)
		var rising := lane < prev_lane # lane moving up the screen = price going up
		prev_lane = lane
		var room_above: float = lane - lane_half
		var room_below: float = h - (lane + lane_half)
		var above := i % 2 == 0
		if above and room_above < 50.0:
			above = false
		elif not above and room_below < 50.0:
			above = true
		var room: float = room_above if above else room_below
		var span: float = clampf(room * randf_range(0.65, 1.05), 46.0, 170.0)
		# The wick tip nearest the lane sits right on the lane's edge
		var near_end: float = (lane - lane_half - randf_range(0.0, 6.0)) if above else (lane + lane_half + randf_range(0.0, 6.0))
		var top_y: float = maxf(near_end - span, -6.0) if above else near_end
		var bot_y: float = near_end if above else minf(near_end + span, h + 6.0)
		var full: float = bot_y - top_y
		var body_top: float = top_y + full * randf_range(0.14, 0.3)
		var body_bot: float = bot_y - full * randf_range(0.14, 0.3)
		var green: bool = rising if randf() < 0.75 else not rising
		var col := Color(0.18, 0.84, 0.44) if green else Color(0.95, 0.26, 0.3)
		if i % 3 == 0:
			H._boss_cue(battle, Vector2(w + 10.0, (top_y + bot_y) * 0.5), "slam", col)
		var candle := _spawn_candle(battle, holder, w + 30.0, top_y, bot_y, body_top, body_bot, body_w, col)
		var tw := candle.create_tween()
		var next_t := interval
		# Lead with the halt so a double-speed candle never overtakes another lane.
		if i == 0:
			var edge := w - body_w * 0.5
			var approach := (w + 30.0 - edge) / scroll
			var halt_t := 0.5 / speed_mult
			tw.tween_property(candle, "position:x", edge, approach)
			tw.tween_callback(func() -> void:
				if not H._dead(battle) and is_instance_valid(holder) and is_instance_valid(candle):
					FX.sfx("res://assets/audio/sfx/Finance_Graph-Attack.wav", -7.0)
					FX.pop_text(holder, Vector2(edge - 22.0, candle.position.y), "HALTED", Color(1.0, 0.87, 0.32), 15, 10.0, halt_t)
			)
			for shake in range(4):
				tw.tween_property(candle, "position:x", edge + (2.5 if shake % 2 == 0 else -2.5), halt_t * 0.2)
			tw.tween_property(candle, "position:x", edge, halt_t * 0.2)
			tw.tween_property(candle, "position:x", -30.0, (edge + 30.0) / (2.0 * scroll))
			next_t += approach + halt_t
		else:
			tw.tween_property(candle, "position:x", -30.0, (w + 60.0) / scroll)
		tw.tween_callback(candle.queue_free)
		var change: float = randf_range(0.6, 4.8) * (1.0 if green else -1.0)
		value *= 1.0 + change / 100.0
		tick.text = "$BSIC  %.2f  (%s%.1f%%)" % [value, "+" if change >= 0.0 else "", change]
		tick.modulate = col.lightened(0.35)
		await H._wait(next_t)
		if H._dead(battle) or not is_instance_valid(holder): return
	await H._wait(maxf((w + 60.0) / scroll - interval, 0.0))
	if H._dead(battle): return
	if is_instance_valid(holder):
		holder.queue_free()

# One stock-chart candlestick: filled body + thin wick from the high to the low.
# Both the body and the wick hurt (the wick's hitbox is thin).
static func _spawn_candle(battle: Control, parent: Node2D, x: float, top_y: float, bot_y: float, body_top: float, body_bot: float, body_w: float, col: Color) -> Area2D:
	var body_h: float = maxf(body_bot - body_top, 8.0)
	var cy: float = (body_top + body_bot) * 0.5
	var area := H._create_bullet_area(battle, Vector2(x, cy), Vector2(body_w, body_h), col, parent)
	for child in area.get_children():
		if child is CollisionShape2D:
			((child as CollisionShape2D).shape as RectangleShape2D).size = Vector2(body_w - 4.0, body_h - 2.0)
	var wick := ColorRect.new()
	wick.size = Vector2(4.0, bot_y - top_y)
	wick.position = Vector2(-2.0, top_y - cy)
	wick.color = col.darkened(0.1)
	wick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(wick)
	area.move_child(wick, 1) # behind the body
	var wc := CollisionShape2D.new()
	var wr := RectangleShape2D.new()
	wr.size = Vector2(3.0, maxf(bot_y - top_y - 4.0, 1.0))
	wc.shape = wr
	wc.position = Vector2(0.0, (top_y + bot_y) * 0.5 - cy)
	area.add_child(wc)
	return area

static func _run_stock_line(battle: Control, box: Panel, speed_mult: float, waves: int, preview_legs: bool = false, bull_run_twist: bool = false) -> void:
	FX.sfx("res://assets/audio/sfx/Finance_Graph-Attack.wav", -5.0)
	for w in range(waves):
		if H._dead(battle): break
		if bull_run_twist and w == 1:
			var bw: float = box.size.x
			var bh: float = box.size.y
			var rush_dur: float = 1.65 / speed_mult
			var rush := H._create_bullet_area(battle, Vector2(-24.0, bh * 0.5), Vector2(36.0, bh), Color(1.0, 0.56, 0.14, 0.88))
			rush.set_meta("color_mode", "orange")
			if battle.has_method("register_color_bullet"):
				battle.register_color_bullet(rush)
			var rlbl := FX.outlined_label("BULL RUN! MOVE!", 11, Color(1.0, 0.82, 0.45))
			rlbl.position = Vector2(-44, -10)
			rush.add_child(rlbl)
			await H._telegraph_and_sweep(battle, rush, Vector2(bw + 24.0, bh * 0.5), rush_dur)
			if H._dead(battle): return
			await H._wait(0.85 / speed_mult)
			if H._dead(battle): break
		var h: float = box.size.y
		var holder := Node2D.new()
		battle.bullet_container.add_child(holder)
		H._boss_cue(battle, Vector2(0.0, h * 0.5), "point")
		# Chart look: faint grid + a ticker that follows the pen
		for gx in range(1, 6):
			var vline := ColorRect.new()
			vline.size = Vector2(1, h)
			vline.position = Vector2(box.size.x * gx / 6.0, 0)
			vline.color = Color(1, 1, 1, 0.07)
			vline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(vline)
		for gy in range(1, 4):
			var hline := ColorRect.new()
			hline.size = Vector2(box.size.x, 1)
			hline.position = Vector2(0, h * gy / 4.0)
			hline.color = Color(1, 1, 1, 0.07)
			hline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(hline)
		var ticker := Label.new()
		ticker.add_theme_font_size_override("font_size", 12)
		ticker.z_index = 3
		holder.add_child(ticker)

		var cursor := Polygon2D.new() # Mouse-pointer shape, tip at (0, 0)
		cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-18, -9), Vector2(-13, -2), Vector2(-22, -2), Vector2(-22, 2), Vector2(-13, 2), Vector2(-18, 9)])
		cursor.color = Color.WHITE
		cursor.z_index = 2

		# Alternate up/down with random heights; every other wave starts by falling
		var pts: Array[Vector2] = [Vector2(0.0, h * 0.5)]
		var legs := 6
		for k in range(legs):
			var go_up := (k + w) % 2 == 0
			var y := randf_range(0.12, 0.35) * h if go_up else randf_range(0.65, 0.88) * h
			pts.append(Vector2(box.size.x * float(k + 1) / legs, y))
		cursor.position = pts[0]
		holder.add_child(cursor)

		var price := 420.69
		var pen_sparks := CPUParticles2D.new() # sparks flying off the pen tip
		pen_sparks.local_coords = false
		pen_sparks.amount = 24
		pen_sparks.lifetime = 0.35
		pen_sparks.spread = 180.0
		pen_sparks.initial_velocity_min = 20.0
		pen_sparks.initial_velocity_max = 70.0
		pen_sparks.gravity = Vector2(0, 120)
		pen_sparks.scale_amount_min = 2.0
		pen_sparks.scale_amount_max = 4.0
		pen_sparks.color_ramp = FX._fade_ramp()
		holder.add_child(pen_sparks)
		pen_sparks.emitting = true
		var ticker_up := FX.sprite("res://assets/Ticker panels 32.png", Vector2(64, 64))
		if ticker_up:
			ticker_up.position = Vector2(box.size.x - 40.0, 28.0)
			ticker_up.z_index = 3
			holder.add_child(ticker_up)
		for k in range(legs):
			if H._dead(battle) or not is_instance_valid(holder): break
			var a := pts[k]
			var b := pts[k + 1]
			var falling := b.y > a.y # Higher y = lower on screen

			var ink := Color(1.0, 0.28, 0.28) if falling else Color(0.22, 0.85, 0.42)
			cursor.rotation = (b - a).angle()
			if preview_legs:
				var guide := Node2D.new()
				guide.draw.connect(func():
					guide.draw_dashed_line(a, b, Color(ink, 0.48), 2.0, 3.0)
				)
				holder.add_child(guide)
				pen_sparks.emitting = false
				await H._wait(maxf(0.40 / speed_mult, 0.30))
				if H._dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
				guide.queue_free()
				pen_sparks.position = a
				pen_sparks.emitting = true

			var line := Line2D.new()
			line.points = PackedVector2Array([a, a])
			line.width = 5.0
			line.default_color = ink
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode = Line2D.LINE_CAP_ROUND
			line.antialiased = true
			var line_glow := Line2D.new() # soft glow under the stroke
			line_glow.points = line.points
			line_glow.width = 16.0
			line_glow.default_color = Color(line.default_color.r, line.default_color.g, line.default_color.b, 0.22)
			line_glow.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line_glow.end_cap_mode = Line2D.LINE_CAP_ROUND
			holder.add_child(line_glow)
			holder.add_child(line)
			pen_sparks.color = line.default_color

			var rect: RectangleShape2D = null
			var col: CollisionShape2D = null
			if falling: # Only red strokes hurt
				var seg := H._create_bullet_area(battle, Vector2.ZERO, Vector2(1.0, 8.0), ink, holder)
				for child in seg.get_children():
					if child is ColorRect: child.hide()
					if child is CollisionShape2D: col = child
				rect = col.shape as RectangleShape2D
				col.position = a
				col.rotation = (b - a).angle()

			var dur: float = a.distance_to(b) / (260.0 * speed_mult) # Pen speed
			var t := 0.0
			while t < dur and not H._dead(battle) and is_instance_valid(holder):
				await H._tree().physics_frame
				if H._dead(battle) or not is_instance_valid(holder): return
				t += battle.get_physics_process_delta_time()
				var tip := a.lerp(b, minf(t / dur, 1.0))
				line.set_point_position(1, tip)
				line_glow.set_point_position(1, tip)
				cursor.position = tip
				pen_sparks.position = tip
				price += (-1.0 if falling else 1.0) * 37.0 * battle.get_physics_process_delta_time() * 10.0
				ticker.text = "$BASIC %.2f %s" % [price, "v" if falling else "^"]
				ticker.modulate = Color(1.0, 0.4, 0.4) if falling else Color(0.4, 1.0, 0.55)
				ticker.position = tip + Vector2(-40.0, -30.0 if tip.y > 40.0 else 12.0)
				if ticker_up:
					ticker_up.visible = not falling # "UP!" board only while it's going up
				if rect:
					rect.size.x = maxf(a.distance_to(tip), 1.0)
					col.position = (a + tip) * 0.5

		if H._dead(battle) or not is_instance_valid(holder): return
		await H._wait(0.6 / speed_mult if preview_legs else 0.6)
		if H._dead(battle): return
		if is_instance_valid(holder):
			holder.queue_free()
		await H._wait(0.3 / speed_mult if preview_legs else 0.3)
		if H._dead(battle): return

static func _telegraph_charge(battle: Control, warn_pos: Vector2, warn_size: Vector2, start: Vector2, finish: Vector2, size: Vector2, color: Color, charge_time: float, kind: String, speed_mult: float) -> void:
	H.boss_act(battle, "point")
	var flash := Node2D.new()
	flash.position = warn_pos
	var lane := Rect2(-warn_size * 0.5, warn_size)
	flash.draw.connect(func():
		flash.draw_rect(lane, Color(color, 0.3))
		flash.draw_rect(lane, color, false, 2.0)
	)
	battle.bullet_container.add_child(flash)
	var warn_dur: float = 0.78 / clampf(speed_mult, 0.75, 1.15)
	var fade := flash.create_tween()
	fade.tween_property(flash, "modulate:a", 0.0, warn_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade.tween_callback(flash.queue_free)
	await H._wait(warn_dur)
	if H._dead(battle): return
	var beast := H._create_bullet_area(battle, start, size, color)
	H._beast_skin(beast, kind, size, finish.x < start.x)
	FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)
	FX.trail(beast, Color(color.lightened(0.4), 0.6), 30, 6.0, 0.4, 40.0)
	var tw := beast.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(beast, "position", finish, charge_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(beast.queue_free)
	await H._wait(charge_time)
	if H._dead(battle): return
