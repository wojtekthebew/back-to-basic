
# res://scripts/BossAttacks.gd
# Pattern builders for BossBattle.gd. Keeps all 28+ bullet/maze/shrink patterns modular.
extends RefCounted

const TextStylizer = preload("res://scripts/TextStylizer.gd")
const BATON_TEX: Texture2D = preload("res://assets/Baton 16.png")

static func run_pattern(battle: Control, pattern: String, debuffed: bool, custom_speed_mult: float = -1.0) -> void:
	var box: Panel = battle.dodge_box
	var container: Node2D = battle.bullet_container
	var speed_mult: float = custom_speed_mult if custom_speed_mult > 0.0 else (0.75 if debuffed else 1.0)

	match pattern:
		"janitor_wipe":
			await _run_janitor_wipe(battle, box)

		"flashlight_sweep":
			await _run_flashlight_sweep(battle, box, speed_mult, debuffed)

		"spinning_baton":
			for pass_idx in range(2):
				if battle.is_turn_ended(): break
				var from_left := pass_idx % 2 == 0
				var start_x := -60.0 if from_left else box.size.x + 60.0
				var end_x := box.size.x + 60.0 if from_left else -60.0
				var y_pos := box.size.y * (0.38 if pass_idx == 0 else 0.65)
				var baton := _spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(120, 20), 2.2 / speed_mult, Color(0.75, 0.8, 0.88))
				_skin_bullet_as_baton(baton, Vector2(120, 20), not from_left)
				var spin := battle.create_tween()
				spin.tween_property(baton, "rotation", TAU * 3.0 * (1.0 if from_left else -1.0), 2.2 / speed_mult)
				await battle.get_tree().create_timer(2.35 / speed_mult).timeout

		"baton_sweep":
			for i in range(3):
				if battle.is_turn_ended(): break
				var y_pos := randf_range(40.0, box.size.y - 40.0)
				await _flash_warning_lane(battle, Vector2(box.size.x * 0.5, y_pos), Vector2(box.size.x, 38.0), 0.5)
				if battle.is_turn_ended(): break
				var from_left := i % 2 == 0
				var start_x := -55.0 if from_left else box.size.x + 55.0
				var end_x := box.size.x + 55.0 if from_left else -55.0
				var sweep_baton := _spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(104, 28), 0.75 / speed_mult, Color(0.95, 0.35, 0.35))
				_skin_bullet_as_baton(sweep_baton, Vector2(104, 28), not from_left)
				await battle.get_tree().create_timer(0.85 / speed_mult).timeout

		"coffee_orders":
			var orders := ["ICED LATTE!", "NO FOAM!", "EXTRA HOT!", "DECAF!", "2x VANILLA!"]
			var lane_h: float = box.size.y / 4.0
			for i in range(5):
				if battle.is_turn_ended(): break
				var lanes := [0, 1, 2, 3]
				lanes.shuffle()
				var count := 1 if (i < 2 or debuffed) else 2 # Rush hour after the 2nd order
				for n in range(count):
					_flash_warning_lane(battle, Vector2(box.size.x * 0.5, (lanes[n] + 0.5) * lane_h), Vector2(box.size.x, lane_h - 8.0), 0.55)
				await battle.get_tree().create_timer(0.6).timeout
				if battle.is_turn_ended(): break
				for n in range(count):
					var y_pos: float = (lanes[n] + 0.5) * lane_h
					var from_left := (i + n) % 2 == 1
					var start_x: float = -80.0 if from_left else box.size.x + 80.0
					var end_x: float = box.size.x + 80.0 if from_left else -80.0
					_spawn_coffee_order(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), 2.0 / speed_mult, orders[(i + n) % orders.size()])
				await battle.get_tree().create_timer(0.8 / speed_mult).timeout
			await battle.get_tree().create_timer(1.4 / speed_mult).timeout

		"paper_jam":
			# Sheets of paper (portrait rectangles) bounce around the box AND off each other.
			var papers: Array[Dictionary] = []
			var paper_sz := Vector2(20, 28)
			var paper_r := 14.0 # collision radius between sheets
			for i in range(5):
				var p_area := _create_bullet_area(battle, Vector2(40.0 + i * (box.size.x - 80.0) / 4.0, randf_range(30, 70)), paper_sz, Color(0.96, 0.96, 0.92))
				for k in range(3): # greybox "text lines" on the sheet
					var ln := ColorRect.new()
					ln.size = Vector2(12, 2)
					ln.position = Vector2(-6, -8 + k * 6)
					ln.color = Color(0.55, 0.55, 0.6)
					ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
					p_area.add_child(ln)
				var vx := (145.0 if i % 2 == 0 else -145.0) * speed_mult
				var vy := randf_range(115.0, 165.0) * speed_mult
				papers.append({"node": p_area, "vel": Vector2(vx, vy), "spin": randf_range(-3.0, 3.0)})
			var elapsed := 0.0
			while elapsed < 4.8 and not battle.is_turn_ended():
				var dt: float = battle.get_process_delta_time()
				elapsed += dt
				for p in papers:
					if not is_instance_valid(p["node"]): continue
					var n: Area2D = p["node"]
					n.position += p["vel"] * dt
					n.rotation += p["spin"] * dt
					if n.position.x < paper_r or n.position.x > box.size.x - paper_r:
						p["vel"].x *= -1.0
						n.position.x = clampf(n.position.x, paper_r, box.size.x - paper_r)
					if n.position.y < paper_r or n.position.y > box.size.y - paper_r:
						p["vel"].y *= -1.0
						n.position.y = clampf(n.position.y, paper_r, box.size.y - paper_r)
				# Paper-on-paper bounces (equal-mass elastic collision)
				for a_i in range(papers.size()):
					for b_i in range(a_i + 1, papers.size()):
						var pa: Dictionary = papers[a_i]
						var pb: Dictionary = papers[b_i]
						if not is_instance_valid(pa["node"]) or not is_instance_valid(pb["node"]): continue
						var na: Area2D = pa["node"]
						var nb: Area2D = pb["node"]
						var delta: Vector2 = nb.position - na.position
						var dist: float = delta.length()
						if dist < paper_r * 2.0 and dist > 0.01:
							var nrm: Vector2 = delta / dist
							var rel: float = (pa["vel"] - pb["vel"]).dot(nrm)
							if rel > 0.0: # only if moving toward each other
								pa["vel"] -= nrm * rel
								pb["vel"] += nrm * rel
								pa["spin"] = -pa["spin"]
								pb["spin"] = -pb["spin"]
							var push: Vector2 = nrm * (paper_r * 2.0 - dist) * 0.5
							na.position -= push
							nb.position += push
				await battle.get_tree().process_frame

		"blame_game":
			await _run_blame_game(battle, box, speed_mult, debuffed)

		"audit_blasters":
			await _run_audit_blasters(battle, box, speed_mult, debuffed)

		"wall_slam":
			await _run_wall_slam(battle, box, speed_mult, debuffed)

		"audit_waves":
			await _run_audit_waves(battle, box, speed_mult, debuffed)

		"candlestick_waves":
			await _run_candlestick_waves(battle, box, speed_mult, debuffed)

		"stock_line":
			await _run_stock_line(battle, box, speed_mult, 2)

		"bear_and_bull":
			for wave in range(4):
				if battle.is_turn_ended(): break
				if wave % 2 == 0:
					# BULL: owns the top or bottom half, charges sideways
					var half_y: float = box.size.y * (0.25 if randf() < 0.5 else 0.75)
					var sz := Vector2(box.size.x * 0.36, box.size.y * 0.46)
					var from_left := randf() < 0.5
					var start := Vector2(-sz.x * 0.5 - 12.0 if from_left else box.size.x + sz.x * 0.5 + 12.0, half_y)
					var finish := Vector2(box.size.x + sz.x if from_left else -sz.x, half_y)
					await _telegraph_charge(battle, Vector2(box.size.x * 0.5, half_y), Vector2(box.size.x, sz.y), start, finish, sz, Color(0.25, 0.85, 0.4), 0.36 / speed_mult)
				else:
					# BEAR: owns the left or right half, slams down
					var half_x: float = box.size.x * (0.25 if randf() < 0.5 else 0.75)
					var sz := Vector2(box.size.x * 0.46, box.size.y * 0.48)
					var start := Vector2(half_x, -sz.y * 0.5 - 12.0)
					var finish := Vector2(half_x, box.size.y + sz.y)
					await _telegraph_charge(battle, Vector2(half_x, box.size.y * 0.5), Vector2(sz.x, box.size.y), start, finish, sz, Color(0.95, 0.25, 0.25), 0.32 / speed_mult)
				await battle.get_tree().create_timer(0.22).timeout

		"spreadsheet_rain":
			# Always dodgeable: the safe column only moves one column per wave,
			# is highlighted green, and the falling cells are narrower than a column.
			var cols := 7
			var col_w: float = box.size.x / float(cols)
			var cell_w: float = col_w * 0.68
			var safe_col := randi() % cols
			for wave in range(4):
				if battle.is_turn_ended(): break
				if wave > 0:
					safe_col = clampi(safe_col + randi_range(-1, 1), 0, cols - 1)
				var safe_cols: Array[int] = [safe_col]
				if debuffed:
					safe_cols.append(safe_col + 1 if safe_col < cols - 1 else safe_col - 1)
				var tele_t := 1.0
				for c in range(cols):
					if safe_cols.has(c):
						_flash_warning_lane(battle, Vector2((c + 0.5) * col_w, box.size.y * 0.5), Vector2(col_w - 4.0, box.size.y), tele_t, Color(0.3, 1.0, 0.45))
					else:
						_flash_warning_lane(battle, Vector2((c + 0.5) * col_w, box.size.y * 0.5), Vector2(cell_w, box.size.y), tele_t)
				await battle.get_tree().create_timer(tele_t).timeout
				if battle.is_turn_ended(): break
				var fall_time: float = (box.size.y + 40.0) / (170.0 * speed_mult)
				for c in range(cols):
					if safe_cols.has(c): continue
					var x_pos: float = (c + 0.5) * col_w
					_spawn_rect_bullet_to(battle, Vector2(x_pos, -14.0), Vector2(x_pos, box.size.y + 26.0), Vector2(cell_w, 26), fall_time, Color(0.95, 0.28, 0.28))
				await battle.get_tree().create_timer(fall_time + 0.3).timeout

		"micromanage_shrink":
			var base_sz := Vector2(420, 260) * (0.82 if debuffed else 0.68)
			var small_sz := Vector2(420, 260) * (0.74 if debuffed else 0.56)
			var offsets := [Vector2(-105, -24), Vector2(105, 22), Vector2(-90, 26), Vector2(95, -22)]
			var cur_sz := base_sz
			await battle.set_dodge_box(offsets[0], cur_sz, 0.3)
			for i in range(6):
				if battle.is_turn_ended(): break
				if i == 3:
					cur_sz = small_sz
				await battle.set_dodge_box(offsets[i % offsets.size()], cur_sz, 0.28)
				if battle.is_turn_ended(): break
				# Boss "checks on you": marks the lane you are standing in, then slams through it
				var target: Vector2 = battle.view_to_box(battle.soul_player.position)
				var horizontal := i % 2 == 0
				var lane_pos := Vector2(box.size.x * 0.5, clampf(target.y, 22.0, box.size.y - 22.0))
				var lane_sz := Vector2(box.size.x, 44.0)
				if not horizontal:
					lane_pos = Vector2(clampf(target.x, 22.0, box.size.x - 22.0), box.size.y * 0.5)
					lane_sz = Vector2(44.0, box.size.y)
				await _flash_warning_lane(battle, lane_pos, lane_sz, 0.55 / speed_mult)
				if battle.is_turn_ended(): break
				var strike := _create_bullet_area(battle, lane_pos, lane_sz, Color(1.0, 0.35, 0.35))
				_free_after(strike, 0.25)
				await battle.get_tree().create_timer(0.42).timeout
			await battle.get_tree().create_timer(0.8).timeout

		"scope_creep":
			await _run_scope_creep(battle, box, speed_mult, debuffed)

		"corner_push":
			var target_sz := Vector2(420, 260) * (0.86 if debuffed else 0.75)
			await battle.set_dodge_box_size(target_sz, 0.3)
			var w := box.size.x
			var h := box.size.y
			var bar_sz := Vector2(w * 0.47, h * 0.47)
			var gap_half := 48.0 if debuffed else 40.0
			var pockets: Array[Vector2] = [Vector2(-38.0, -22.0), Vector2(38.0, 22.0)]
			var push_dur := (1.5 if debuffed else 1.22) / speed_mult
			for wave_idx in range(2):
				if battle.is_turn_ended(): break
				var pc: Vector2 = Vector2(w * 0.5, h * 0.5) + pockets[wave_idx]
				_flash_warning_lane(battle, pc, Vector2(gap_half * 2.0, gap_half * 2.0), 0.35, Color(0.25, 0.95, 0.45))
				var corners := [
					[Vector2(-bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
					[Vector2(w + bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
					[Vector2(-bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
					[Vector2(w + bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
				]
				for c in corners:
					var b := _create_bullet_area(battle, c[0] as Vector2, bar_sz, Color(0.95, 0.25, 0.25, 0.9))
					var tw := b.create_tween()
					tw.tween_property(b, "position", c[1] as Vector2, push_dur)
					tw.tween_interval(0.32)
					tw.tween_callback(b.queue_free)
				await battle.get_tree().create_timer(push_dur + 0.45).timeout

		"office_maze":
			await _run_office_maze(battle, box, container, speed_mult, debuffed)

		"round_of_layoffs":
			await _run_layoffs(battle, box, speed_mult, debuffed, false)

		"restructuring":
			await _run_layoffs(battle, box, speed_mult, debuffed, true)

		"hotel_wifi":
			await _run_hotel_wifi(battle, box, speed_mult, debuffed)

		"ceo_synergy":
			# Pinwheel: orbs skim past an "eye" instead of all meeting on one point
			var center: Vector2 = box.size * 0.5
			var offsets := [Vector2(-80, 0), Vector2(80, 20), Vector2(0, -25)]
			offsets.shuffle()
			for wave in range(3):
				if battle.is_turn_ended(): break
				var eye: Vector2 = center + offsets[wave]
				_flash_warning_lane(battle, eye, Vector2(52, 52), 1.0, Color(0.3, 1.0, 0.5))
				await battle.get_tree().create_timer(1.0).timeout
				if battle.is_turn_ended(): break
				var count := 6 if debuffed else 8
				var dur: float = 2.4 / speed_mult
				for i in range(count):
					var dir := Vector2.from_angle((float(i) / count) * TAU + wave * 0.4)
					var side := dir.orthogonal() * 70.0 # Miss distance: raise = easier
					_spawn_rect_bullet_to(battle, eye + side + dir * 260.0, eye + side - dir * 260.0, Vector2(22, 22), dur, Color(0.35, 0.72, 1.0))
				await battle.get_tree().create_timer(dur * 0.85).timeout

		"stock_shrink":
			await battle.set_dodge_box_size(Vector2(420, 260) * 0.75, 0.3)
			await _run_stock_line(battle, box, speed_mult * 1.15, 2)

		"infinity":
			await _run_infinity(battle, box, 0.25 if randf() < 0.5 else 0.75)

		"infinity_top":
			await _run_infinity(battle, box, 0.25)

		"infinity_bottom":
			await _run_infinity(battle, box, 0.75)

		"executive_review":
			await _run_executive_review(battle, box, speed_mult, debuffed)

		"falling_objects":
			for i in range(10):
				if battle.is_turn_ended(): break
				var x_pos := randf_range(20.0, box.size.x - 20.0)
				_spawn_rect_bullet(battle, Vector2(x_pos, -10), Vector2(0, 190 * speed_mult), Vector2(18, 18), 2.0, Color(1.0, 0.35, 0.35))
				await battle.get_tree().create_timer(0.55).timeout

		_: # "horizontal_wave" default
			for i in range(8):
				if battle.is_turn_ended(): break
				var y_pos := randf_range(20.0, box.size.y - 20.0)
				var from_left := i % 2 == 0
				var start_x := -10.0 if from_left else box.size.x + 10.0
				var vel_x := (180.0 if from_left else -180.0) * speed_mult
				_spawn_rect_bullet(battle, Vector2(start_x, y_pos), Vector2(vel_x, 0), Vector2(24, 14), 2.2, Color(1.0, 0.35, 0.35))
				await battle.get_tree().create_timer(0.65).timeout

# ==============================================================================
# HELPERS & NEW REWORKED PATTERNS
# ==============================================================================
static func _run_flashlight_sweep(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var beam_len := 200.0 if debuffed else 215.0
	var tip_width := 70.0 if debuffed else 80.0 # cone width at the far end of the beam
	var beam_color := Color(1.0, 0.92, 0.3, 0.8)
	var passes := [
		{"pivot": Vector2(0.0, 0.0), "start": 0.12, "end": 1.65},
		{"pivot": Vector2(w, h), "start": PI + 0.12, "end": PI + 1.65},
		{"pivot": Vector2(w * 0.5, 0.0), "start": 0.45, "end": PI - 0.45},
	]
	for pass_idx in range(passes.size()):
		var p: Dictionary = passes[pass_idx]
		if battle.is_turn_ended(): break
		var first_tut: bool = battle.get("is_first_tutorial_dodge") == true
		var warn_dur: float = (0.9 if first_tut else 0.72) / speed_mult
		var pivot_pos: Vector2 = p["pivot"]
		var start_a: float = p["start"]
		var end_a: float = p["end"]

		# Telegraph: faint wedge over the whole area the beam will cover,
		# plus the beam "clicking on" a few times at its starting angle.
		await _flashlight_telegraph(battle, pivot_pos, start_a, end_a, beam_len, tip_width, warn_dur)
		if battle.is_turn_ended(): break

		var pivot := Node2D.new()
		pivot.position = pivot_pos
		pivot.rotation = start_a
		battle.bullet_container.add_child(pivot)
		var beam := _create_cone_bullet(battle, pivot, beam_len, 12.0, tip_width, beam_color)
		var sweep_dur := (0.68 if debuffed else 0.54) / speed_mult
		var tw := pivot.create_tween()
		tw.tween_property(pivot, "rotation", end_a, sweep_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		# Last pass: the flashlight's batteries die mid-sweep, giving a short safe gap.
		if pass_idx == passes.size() - 1:
			await battle.get_tree().create_timer(sweep_dur * 0.4).timeout
			if is_instance_valid(beam) and not battle.is_turn_ended():
				tw.pause()
				await _flashlight_low_battery(battle, beam, pivot_pos, w)
				if is_instance_valid(pivot):
					tw.play()
			# Use timers, not tw.finished: if the turn ends and the pivot is freed, the tween dies and would never finish.
			await battle.get_tree().create_timer(sweep_dur * 0.6).timeout
		else:
			await battle.get_tree().create_timer(sweep_dur).timeout
		if is_instance_valid(pivot):
			pivot.queue_free()
		await battle.get_tree().create_timer(0.25).timeout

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
	area.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
			if battle.has_method("is_bullet_hit_valid") and not battle.is_bullet_hit_valid(area):
				return
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	parent_node.add_child(area)
	return area

static func _flashlight_telegraph(battle: Control, pivot_pos: Vector2, start_a: float, end_a: float, length: float, tip_width: float, duration: float) -> void:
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
	wedge.color = Color(1.0, 0.92, 0.3, 0.1)
	holder.add_child(wedge)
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
	await battle.get_tree().create_timer(duration).timeout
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
		await battle.get_tree().create_timer(0.07).timeout
		if not is_instance_valid(beam): break
		beam.visible = true
		await battle.get_tree().create_timer(0.07).timeout
		if not is_instance_valid(beam): break
	if is_instance_valid(beam):
		beam.visible = false
		beam.set_deferred("monitoring", false)
	await battle.get_tree().create_timer(0.45).timeout
	if is_instance_valid(lbl):
		lbl.text = "*smack* ...ok it works"
	if is_instance_valid(beam) and not battle.is_turn_ended():
		beam.visible = true
		beam.set_deferred("monitoring", true)
	await battle.get_tree().create_timer(0.15).timeout
	if is_instance_valid(lbl):
		var tw := lbl.create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(lbl.queue_free)

# Janitor's mop wave (undodgeable on purpose: the Hallway Janitor can't be beaten).
# The mop flings water from the janitor (above the box) down to one side of the box,
# then a full-height wave of mop water rolls in from that side and shoves the player
# across the box into the opposite wall.
# Janitor's mop flood (undodgeable on purpose: the Hallway Janitor can't be beaten).
# The mop sits above the middle of the box and pours a ridiculous, never-ending amount
# of water. It fans out from the mop and rolls down the box as a wave, pushing the
# player into the bottom wall, then just... keeps pouring.
static func _run_janitor_wipe(battle: Control, box: Panel) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var cx: float = w * 0.5
	var mop_y := -70.0 # mop head, just above the box (the janitor is up there)
	var water := Color(0.3, 0.65, 0.95, 0.85)

	var root := Node2D.new()
	battle.bullet_container.add_child(root)

	# --- Telegraph: mop shakes above the middle, drips start falling ---
	var mop := ColorRect.new() # greybox mop head
	mop.size = Vector2(70.0, 16.0)
	mop.position = Vector2(cx - 35.0, mop_y - 8.0)
	mop.color = Color(0.85, 0.85, 0.75)
	mop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mop)
	var mt := mop.create_tween().set_loops(6)
	mt.tween_property(mop, "position:x", cx - 43.0, 0.06)
	mt.tween_property(mop, "position:x", cx - 27.0, 0.06)
	var lbl := Label.new()
	lbl.text = "*squeak squeak*"
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.modulate = Color(0.6, 0.95, 1.0)
	lbl.position = Vector2(cx + 45.0, mop_y - 14.0)
	root.add_child(lbl)
	for i in range(6):
		var drop := ColorRect.new()
		drop.size = Vector2(6, 9)
		drop.color = Color(0.6, 0.9, 1.0, 0.95)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drop.position = Vector2(cx + randf_range(-30.0, 30.0), mop_y + 6.0)
		root.add_child(drop)
		var dt := drop.create_tween()
		dt.tween_interval(i * 0.1)
		dt.tween_property(drop, "position:y", h * randf_range(0.2, 0.5), 0.3).set_ease(Tween.EASE_IN)
		dt.tween_property(drop, "modulate:a", 0.0, 0.1)
	await battle.get_tree().create_timer(0.75).timeout
	if battle.is_turn_ended() or not is_instance_valid(root): return
	lbl.text = "*SPLOOOOSH*"

	# --- The flood ---
	var poly := Polygon2D.new()
	poly.color = water
	root.add_child(poly)
	var foam := Line2D.new() # white foam on the wave's front
	foam.width = 10.0
	foam.default_color = Color(0.92, 0.98, 1.0, 0.95)
	root.add_child(foam)
	var area := Area2D.new()
	area.collision_layer = 2
	area.collision_mask = 1
	area.set_meta("is_bullet", true)
	var col := CollisionPolygon2D.new()
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	root.add_child(area)

	var soul: Node2D = battle.soul_player
	var r := 17.0
	var fall_dur := 1.15
	var pour_dur := 1.3 # the "it just keeps coming" part
	var spread_y := 45.0 # by this depth the water already covers the full width
	var t := 0.0
	var shook := false
	var said_more := false
	while t < fall_dur + pour_dur:
		await battle.get_tree().physics_frame
		if battle.is_turn_ended() or not is_instance_valid(root): break
		t += battle.get_physics_process_delta_time()
		var f: float = clampf(t / fall_dur, 0.0, 1.0)
		var front_y: float = lerpf(mop_y + 10.0, h + 30.0, f * f) # accelerates like a real wave
		var wob: float = sin(t * 25.0) * 6.0
		var side_y: float = minf(front_y, spread_y)
		var spread: float = clampf((front_y - mop_y) / (spread_y - mop_y), 0.0, 1.0)
		var half: float = lerpf(30.0, w * 0.5, spread)
		var pts := PackedVector2Array([
			Vector2(cx - 26.0 + wob, mop_y), Vector2(cx + 26.0 + wob, mop_y),
			Vector2(cx + half, side_y), Vector2(cx + half, front_y),
			Vector2(cx - half, front_y), Vector2(cx - half, side_y),
		])
		poly.polygon = pts
		col.polygon = pts
		foam.points = PackedVector2Array([Vector2(cx - half, front_y), Vector2(cx, front_y + wob), Vector2(cx + half, front_y)])
		# Push the soul down in front of the wave
		var front_view: float = battle.box_to_view(Vector2(0.0, front_y)).y
		if soul.position.y - r < front_view:
			soul.position.y = front_view + r
			if battle.has_method("_clamp_soul"):
				battle._clamp_soul()
			var floor_view: float = battle.box_to_view(Vector2(0.0, h)).y
			if not shook and absf(floor_view - soul.position.y) <= r + 2.0 and battle.has_method("shake_box"):
				shook = true
				battle.shake_box(7.0, 0.18) # SPLAT into the floor
		if t > fall_dur and not said_more:
			said_more = true
			lbl.text = "...it just keeps coming"
	if is_instance_valid(root):
		var fade := root.create_tween()
		fade.tween_property(root, "modulate:a", 0.0, 0.3)
		fade.tween_callback(root.queue_free)
	await battle.get_tree().create_timer(0.35).timeout

static func _set_blame_text(battle: Control, msg: String, shake_bubble: bool, fallback: Label) -> void:
	if is_instance_valid(fallback):
		fallback.text = msg
	var bb: Control = battle.get("banter_bubble")
	var bl: Control = battle.get("banter_label")
	if bb and bl:
		bl.set("bbcode_enabled", true)
		bl.set("text", TextStylizer.stylize(msg, false))
		bb.visible = true
		if bl.has_method("get_parsed_text"):
			bl.set("visible_ratio", 0.0)
			var tw: Tween = bl.create_tween()
			tw.tween_property(bl, "visible_ratio", 1.0, 0.25)
		if shake_bubble:
			var ox: float = bb.position.x
			var shake: Tween = bb.create_tween().set_loops(10)
			shake.tween_property(bb, "position:x", ox + 6.0, 0.035)
			shake.tween_property(bb, "position:x", ox - 6.0, 0.035)
			shake.tween_callback(func(): bb.position.x = ox)

static func _run_blame_game(battle: Control, box: Panel, _speed_mult: float, debuffed: bool) -> void:
	var zones := ["PRINTER", "COFFEE", "SERVERS"]
	# Team art for each zone (missing files just fall back to the text label)
	var zone_icons := {"PRINTER": "res://assets/printer 32.png", "COFFEE": "res://assets/Coffee machine.png", "SERVERS": "res://assets/sprites/desktop_pc.png"}
	var zone_tints := {"PRINTER": Color(0.55, 0.6, 0.75), "COFFEE": Color(0.6, 0.42, 0.28), "SERVERS": Color(0.3, 0.7, 0.5)}
	zones.shuffle()
	var w: float = box.size.x
	var h: float = box.size.y
	var col_w: float = w / 3.0

	var ui_root := Node2D.new()
	ui_root.add_to_group("ctrl_z_keep")
	battle.bullet_container.add_child(ui_root)

	var zone_bgs: Array[ColorRect] = []
	for c in range(3):
		var tint: Color = zone_tints[zones[c]]
		var bg := ColorRect.new() # tinted floor for each zone
		bg.size = Vector2(col_w - 6.0, h - 6.0)
		bg.position = Vector2(float(c) * col_w + 3.0, 3.0)
		bg.color = Color(tint.r, tint.g, tint.b, 0.14)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_root.add_child(bg)
		zone_bgs.append(bg)
		if c > 0:
			var div := ColorRect.new()
			div.size = Vector2(2, h)
			div.position = Vector2(float(c) * col_w - 1.0, 0)
			div.color = Color(1, 1, 1, 0.28)
			div.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ui_root.add_child(div)
		var icon_path: String = zone_icons[zones[c]]
		if ResourceLoader.exists(icon_path):
			var icon := Sprite2D.new()
			icon.texture = load(icon_path)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var tex_h: float = maxf(icon.texture.get_height(), 1.0)
			var sc: float = 44.0 / tex_h # about 44px tall whatever the source size
			icon.scale = Vector2(sc, sc)
			icon.position = Vector2((c + 0.5) * col_w, h * 0.5)
			icon.modulate = Color(1, 1, 1, 0.55)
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
	clue_lbl.modulate = Color(1.0, 0.95, 0.7)
	ui_root.add_child(clue_lbl)

	for r in range(3):
		if battle.is_turn_ended(): break
		var safe_idx := randi() % 3
		var bads: Array[int] = []
		for idx in range(3):
			if idx != safe_idx:
				bads.append(idx)

		var msg := ""
		var shake := false
		var read_time := 1.75
		if r == 0:
			msg = "I haven't touched the %s all day!" % zones[safe_idx]
			read_time = 2.9 if debuffed else 2.5
		elif r == 1:
			msg = "Wasn't %s, and %s is literally on fire!" % [zones[bads[0]], zones[bads[1]]]
			read_time = 3.3 if debuffed else 2.9
		else:
			msg = "STAY OUT OF %s! Definitely DON'T stand there!!" % zones[safe_idx]
			shake = true
			read_time = 3.6 if debuffed else 3.2

		_set_blame_text(battle, msg, shake, clue_lbl)
		await battle.get_tree().create_timer(read_time).timeout
		if battle.is_turn_ended(): break

		var epoch_before: int = int(battle.get("undo_epoch"))
		var soul_local_x: float = battle.view_to_box(battle.soul_player.position).x
		var soul_zone := clampi(int(soul_local_x / col_w), 0, 2)
		if soul_zone != safe_idx:
			_set_blame_text(battle, "IT WAS YOUR FAULT?! (Press [Z] CTRL+Z!)", false, clue_lbl)

		var warn_dur := 0.95 if debuffed else 0.75
		for b_idx in bads:
			_flash_warning_lane(battle, Vector2((b_idx + 0.5) * col_w, h * 0.5), Vector2(col_w - 6.0, h - 6.0), warn_dur, Color(1.0, 0.25, 0.25))
		await battle.get_tree().create_timer(warn_dur).timeout
		if battle.is_turn_ended(): break

		if int(battle.get("undo_epoch")) != epoch_before:
			_set_blame_text(battle, "CTRL+Z UNDONE! Blame erased!", false, clue_lbl)
			await battle.get_tree().create_timer(0.5).timeout
			continue

		# Safe zone glows green for a moment
		var safe_bg: ColorRect = zone_bgs[safe_idx]
		var base_col: Color = safe_bg.color
		var gt := safe_bg.create_tween()
		gt.tween_property(safe_bg, "color", Color(0.3, 1.0, 0.45, 0.35), 0.08)
		gt.tween_interval(0.35)
		gt.tween_property(safe_bg, "color", base_col, 0.2)

		for b_idx in bads:
			# Red blame block slams down from the top of the zone
			var blk := _create_bullet_area(battle, Vector2((b_idx + 0.5) * col_w, h * 0.5), Vector2(col_w - 8.0, h - 8.0), Color(0.95, 0.22, 0.22, 0.88))
			blk.scale = Vector2(1.0, 0.05)
			blk.position.y = 4.0
			var st := blk.create_tween().set_parallel(true)
			st.tween_property(blk, "scale:y", 1.0, 0.09).set_ease(Tween.EASE_IN)
			st.tween_property(blk, "position:y", h * 0.5, 0.09).set_ease(Tween.EASE_IN)
			var stamp := Label.new() # rubber-stamp style "BLAME!"
			stamp.text = "BLAME!"
			stamp.add_theme_font_size_override("font_size", 26)
			stamp.modulate = Color(1.0, 0.95, 0.85)
			stamp.position = Vector2((b_idx + 0.5) * col_w - 48.0, h * 0.5 - 18.0)
			stamp.rotation = -0.18
			stamp.pivot_offset = Vector2(48, 18)
			stamp.scale = Vector2(1.8, 1.8)
			ui_root.add_child(stamp)
			var pt := stamp.create_tween()
			pt.tween_property(stamp, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			pt.tween_interval(0.3)
			pt.tween_callback(stamp.queue_free)
			_free_after(blk, 0.45)
		if battle.has_method("shake_box"):
			battle.shake_box(5.0, 0.14)
		await battle.get_tree().create_timer(0.55).timeout

static func _run_audit_blasters(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# Fairness: the aim shows the beam's REAL width, locks (turns red) before firing,
	# the hitbox is a bit thinner than the drawn beam, and shots never come from the
	# same side twice in a row.
	var shots := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var beam_w := 26.0
	var last_side := -1
	for s in range(shots):
		if battle.is_turn_ended(): break
		var side := randi() % 4
		if side == last_side:
			side = (side + 1 + randi() % 3) % 4
		last_side = side
		var anchor := Vector2.ZERO
		match side:
			0: anchor = Vector2(randf_range(30.0, w - 30.0), -26.0)
			1: anchor = Vector2(randf_range(30.0, w - 30.0), h + 26.0)
			2: anchor = Vector2(-26.0, randf_range(24.0, h - 24.0))
			3: anchor = Vector2(w + 26.0, randf_range(24.0, h - 24.0))

		var target: Vector2 = battle.view_to_box(battle.soul_player.position).clamp(Vector2(18, 18), box.size - Vector2(18, 18))
		var dir: Vector2 = (target - anchor).normalized()
		var length := 680.0

		var aim := Line2D.new() # faint band = exactly where the beam will hit
		aim.points = PackedVector2Array([anchor, anchor + dir * length])
		aim.width = beam_w
		aim.default_color = Color(1.0, 0.92, 0.28, 0.18)
		battle.bullet_container.add_child(aim)
		var core := Line2D.new() # thin centre line
		core.points = aim.points
		core.width = 2.0
		core.default_color = Color(1.0, 0.92, 0.28, 0.85)
		battle.bullet_container.add_child(core)

		var head := ColorRect.new()
		head.size = Vector2(28, 28)
		head.position = anchor - Vector2(14, 14)
		head.color = Color(0.95, 0.95, 0.95)
		battle.bullet_container.add_child(head)

		var epoch_before: int = int(battle.get("undo_epoch"))
		var lock_t := (0.95 if debuffed else 0.8) / speed_mult
		await battle.get_tree().create_timer(lock_t * 0.7).timeout
		# LOCKED: last moment to step out, band turns red
		if is_instance_valid(aim): aim.default_color = Color(1.0, 0.3, 0.3, 0.3)
		if is_instance_valid(core): core.default_color = Color(1.0, 0.3, 0.3, 0.95)
		await battle.get_tree().create_timer(lock_t * 0.3).timeout
		if is_instance_valid(aim): aim.queue_free()
		if is_instance_valid(core): core.queue_free()
		if is_instance_valid(head): head.queue_free()
		if battle.is_turn_ended() or int(battle.get("undo_epoch")) != epoch_before:
			continue

		var beam := _create_bullet_area(battle, anchor + dir * (length * 0.5), Vector2(length, beam_w - 6.0), Color(0.98, 0.25, 0.3, 0.92))
		for child in beam.get_children(): # draw full width, hit a bit thinner (forgiving)
			if child is ColorRect:
				child.size = Vector2(length, beam_w)
				child.position = -child.size * 0.5
		beam.rotation = dir.angle()
		_free_after(beam, 0.24)
		if battle.has_method("shake_box"):
			battle.shake_box(4.5, 0.14)
		await battle.get_tree().create_timer(0.45).timeout

static func _run_wall_slam(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var slams := 2 if debuffed else 3
	var arrows := ["←", "→", "↑", "↓"]
	var prev := -1
	var w: float = box.size.x
	var h: float = box.size.y
	var r := 18.0

	for s in range(slams):
		if battle.is_turn_ended(): break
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

		_flash_edge_arrow(battle, Vector2(w * 0.5, h * 0.5), arrows[wall], Color(1.0, 0.85, 0.2), 0.36)
		await _flash_warning_lane(battle, warn_pos, warn_sz, 0.44 if debuffed else 0.34, Color(1.0, 0.85, 0.2))
		if battle.is_turn_ended(): break

		var cur: Vector2 = battle.view_to_box(battle.soul_player.position)
		var slam_local := cur
		match wall:
			0: slam_local.x = r
			1: slam_local.x = w - r
			2: slam_local.y = r
			3: slam_local.y = h - r

		var fling := battle.create_tween()
		fling.tween_property(battle.soul_player, "position", battle.box_to_view(slam_local), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await fling.finished
		if battle.has_method("shake_box"):
			battle.shake_box(4.5, 0.12)
		if battle.is_turn_ended(): break

		# Erupt spikes inward from THAT wall with 2 adjacent safe openings so player can always escape
		var segs := 4
		var soul_pos_along := slam_local.y / h if wall < 2 else slam_local.x / w
		var soul_seg := clampi(int(soul_pos_along * float(segs)), 0, segs - 1)
		var step_dir := -1 if soul_seg == segs - 1 else (1 if soul_seg == 0 else (-1 if randf() < 0.5 else 1))
		var safe_a := soul_seg
		var safe_b := clampi(safe_a + step_dir, 0, segs - 1)
		var epoch_before: int = int(battle.get("undo_epoch"))
		var warn_wait := (1.05 if debuffed else 0.88) / speed_mult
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
			_flash_warning_lane(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, warn_wait, Color(1.0, 0.25, 0.25))
		await battle.get_tree().create_timer(warn_wait).timeout
		if battle.is_turn_ended() or int(battle.get("undo_epoch")) != epoch_before:
			continue

		for sp in strike_specs:
			var spike := _create_bullet_area(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, Color(0.96, 0.24, 0.28, 0.92))
			_free_after(spike, 0.24)
		await battle.get_tree().create_timer(0.32).timeout

static func _run_audit_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var waves := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var sweep_spd: float = (165.0 if debuffed else 210.0) * speed_mult
	var dur: float = (w + 64.0) / sweep_spd

	for i in range(waves):
		if battle.is_turn_ended(): break
		var is_cyan := i % 2 == 0
		var col := Color(0.18, 0.90, 1.0, 0.88) if is_cyan else Color(1.0, 0.56, 0.14, 0.88)
		var tag := "FREEZE" if is_cyan else "MOVE!"
		var from_left := (i >> 1) % 2 == 0
		var start_x := -24.0 if from_left else w + 24.0
		var end_x := w + 24.0 if from_left else -24.0

		var beam := _spawn_rect_bullet_to(battle, Vector2(start_x, h * 0.5), Vector2(end_x, h * 0.5), Vector2(36.0, h), dur, col)
		beam.set_meta("color_mode", "cyan" if is_cyan else "orange")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(beam)
		var lbl := Label.new()
		lbl.text = tag
		lbl.position = Vector2(-28, -10)
		lbl.add_theme_font_size_override("font_size", 12)
		beam.add_child(lbl)

		await battle.get_tree().create_timer(0.92 if not debuffed else 1.12).timeout
	await battle.get_tree().create_timer(dur * 0.7).timeout

static func _run_candlestick_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# Bigger gaps and a slower base speed than before; still wiggles up and down.
	var w: float = box.size.x
	var h: float = box.size.y
	var gap_h := 140.0 if debuffed else 118.0
	var count := 7 if debuffed else 9
	var dur := 3.2 / speed_mult
	var candle_w := 30.0
	for i in range(count):
		if battle.is_turn_ended(): break
		var center_y := h * (0.5 + 0.22 * sin(float(i) * 0.8))
		var top_h := maxf(center_y - gap_h * 0.5, 16.0)
		var bot_y := minf(center_y + gap_h * 0.5, h - 16.0)
		var bot_h := maxf(h - bot_y, 16.0)

		_spawn_rect_bullet_to(battle, Vector2(w + 24.0, top_h * 0.5), Vector2(-24.0, top_h * 0.5), Vector2(candle_w, top_h), dur, Color(0.22, 0.85, 0.42, 0.92))
		_spawn_rect_bullet_to(battle, Vector2(w + 24.0, bot_y + bot_h * 0.5), Vector2(-24.0, bot_y + bot_h * 0.5), Vector2(candle_w, bot_h), dur, Color(0.95, 0.26, 0.28, 0.92))
		await battle.get_tree().create_timer(0.5 / speed_mult).timeout
	await battle.get_tree().create_timer(dur * 0.75).timeout

static func _run_office_maze(battle: Control, box: Panel, container: Node2D, speed_mult: float, debuffed: bool) -> void:
	battle.maze_cleared = false
	var w: float = box.size.x
	var h: float = box.size.y
	var layout_idx := randi() % 4
	var state := {"keycard_got": false}
	var start_pos := Vector2(36.0, 48.0)
	var card_pos := Vector2(w * 0.84, h * 0.82)
	var goal_pos := Vector2(w - 38.0, 46.0)
	var wall_dir := "left" # "left", "right", "bottom", "none"

	if layout_idx == 0:
		# Left -> Right S-Curve
		start_pos = Vector2(34.0, 46.0)
		_spawn_maze_wall(container, Vector2(0.32 * w, 0.31 * h), Vector2(18.0, 0.62 * h))
		_spawn_maze_wall(container, Vector2(0.64 * w, 0.69 * h), Vector2(18.0, 0.62 * h))
		card_pos = Vector2(0.84 * w, 0.82 * h)
		goal_pos = Vector2(w - 38.0, 44.0)
		wall_dir = "left"
	elif layout_idx == 1:
		# Reverse Run Right -> Left
		start_pos = Vector2(w - 34.0, h - 46.0)
		_spawn_maze_wall(container, Vector2(0.68 * w, 0.69 * h), Vector2(18.0, 0.62 * h))
		_spawn_maze_wall(container, Vector2(0.34 * w, 0.31 * h), Vector2(18.0, 0.62 * h))
		card_pos = Vector2(0.16 * w, 0.82 * h)
		goal_pos = Vector2(38.0, 44.0)
		wall_dir = "right"
	elif layout_idx == 2:
		# Bottom -> Top Ascent
		start_pos = Vector2(0.16 * w, h - 32.0)
		_spawn_maze_wall(container, Vector2(0.325 * w, 0.66 * h), Vector2(0.65 * w, 16.0))
		_spawn_maze_wall(container, Vector2(0.675 * w, 0.34 * h), Vector2(0.65 * w, 16.0))
		card_pos = Vector2(0.86 * w, 34.0)
		goal_pos = Vector2(44.0, 34.0)
		wall_dir = "bottom"
	else:
		# Center Blockade (thin divider, no projectiles)
		start_pos = Vector2(36.0, h * 0.5)
		_spawn_maze_wall(container, Vector2(0.48 * w, h * 0.5), Vector2(16.0, 128.0))
		_spawn_maze_wall(container, Vector2(0.24 * w, 0.18 * h), Vector2(16.0, 0.36 * h))
		_spawn_maze_wall(container, Vector2(0.74 * w, 0.82 * h), Vector2(16.0, 0.36 * h))
		card_pos = Vector2(0.50 * w, 30.0)
		goal_pos = Vector2(w - 40.0, h * 0.5)
		wall_dir = "left"

	battle.soul_player.position = battle.box_to_view(start_pos)

	var goal := Area2D.new()
	goal.position = goal_pos
	goal.collision_layer = 2
	goal.collision_mask = 1
	goal.add_to_group("ctrl_z_keep")
	var g_col := CollisionShape2D.new()
	var g_rect := RectangleShape2D.new()
	g_rect.size = Vector2(44, 50)
	g_col.shape = g_rect
	goal.add_child(g_col)
	var g_vis := ColorRect.new()
	g_vis.size = Vector2(44, 50)
	g_vis.position = -g_vis.size * 0.5
	g_vis.color = Color(0.45, 0.45, 0.5, 0.8)
	goal.add_child(g_vis)
	var g_lbl := Label.new()
	g_lbl.text = "LOCKED"
	g_lbl.position = Vector2(-24, -10)
	g_lbl.add_theme_font_size_override("font_size", 11)
	goal.add_child(g_lbl)
	container.add_child(goal)

	var card := Area2D.new()
	card.position = card_pos
	card.collision_layer = 2
	card.collision_mask = 1
	card.add_to_group("ctrl_z_keep")
	var c_col := CollisionShape2D.new()
	var c_rect := RectangleShape2D.new()
	c_rect.size = Vector2(28, 22)
	c_col.shape = c_rect
	card.add_child(c_col)
	var c_vis := ColorRect.new()
	c_vis.size = Vector2(28, 22)
	c_vis.position = -c_vis.size * 0.5
	c_vis.color = Color(1.0, 0.86, 0.18)
	card.add_child(c_vis)
	var c_lbl := Label.new()
	c_lbl.text = "KEY"
	c_lbl.position = Vector2(-12, -9)
	c_lbl.add_theme_font_size_override("font_size", 10)
	c_lbl.modulate = Color(0.1, 0.1, 0.1)
	card.add_child(c_lbl)
	container.add_child(card)

	card.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and not state["keycard_got"]:
			state["keycard_got"] = true
			if is_instance_valid(card): card.queue_free()
			if is_instance_valid(g_vis): g_vis.color = Color(0.2, 0.88, 0.42, 0.9)
			if is_instance_valid(g_lbl): g_lbl.text = "GOAL"
	)
	goal.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and state["keycard_got"]:
			battle.maze_cleared = true
	)

	var delay := 1.9 if debuffed else 1.5
	var spd := (34.0 if debuffed else 42.0) * speed_mult
	await _run_death_wall(battle, box, spd, delay, 10.5, wall_dir)

static func _run_scope_creep(battle: Control, _box: Panel, speed_mult: float, debuffed: bool) -> void:
	var warn_t := 0.46 / speed_mult
	var beat_t := 0.38 / speed_mult
	var travel_t := 1.05 / speed_mult
	var shaft_w := 160.0 if debuffed else 130.0
	var strip_h := 132.0 if debuffed else 110.0
	var sq_sz := 205.0 if debuffed else 175.0
	var slide_dur := 2.25 / speed_mult

	# Shape 1: Vertical Shaft (-120 -> +120) with outside-spawned horizontal projectiles
	await battle.set_dodge_box(Vector2(-120.0, 0.0), Vector2(shaft_w, 260.0), 0.32)
	if battle.is_turn_ended(): return
	battle.set_dodge_box(Vector2(120.0, 0.0), Vector2(shaft_w, 260.0), slide_dur)
	for i in range(3):
		if battle.is_turn_ended(): break
		var y_lane := 55.0 + float(i % 3) * 75.0
		var from_left := i % 2 == 0
		var start_x := -130.0 if from_left else shaft_w + 130.0
		var end_x := shaft_w + 130.0 if from_left else -130.0
		_flash_warning_lane(battle, Vector2(shaft_w * 0.5, y_lane), Vector2(shaft_w, 22.0), warn_t, Color(1.0, 0.82, 0.25))
		await battle.get_tree().create_timer(beat_t).timeout
		if battle.is_turn_ended(): break
		_spawn_rect_bullet_to(battle, Vector2(start_x, y_lane), Vector2(end_x, y_lane), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28))
		await battle.get_tree().create_timer(beat_t).timeout

	# Shape 2: Flat Pancake (0, -48 -> 0, +48) with outside-spawned "URGENT" drops
	if battle.is_turn_ended(): return
	await battle.set_dodge_box(Vector2(0.0, -48.0), Vector2(440.0, strip_h), 0.34)
	if battle.is_turn_ended(): return
	battle.set_dodge_box(Vector2(0.0, 48.0), Vector2(440.0, strip_h), slide_dur)
	for i in range(3):
		if battle.is_turn_ended(): break
		var x_pos := randf_range(58.0, 382.0)
		_flash_warning_lane(battle, Vector2(x_pos, strip_h * 0.5), Vector2(54.0, strip_h), warn_t, Color(1.0, 0.82, 0.25))
		await battle.get_tree().create_timer(beat_t).timeout
		if battle.is_turn_ended(): break
		var blk := _spawn_rect_bullet_to(battle, Vector2(x_pos, -120.0), Vector2(x_pos, strip_h + 120.0), Vector2(52.0, 32.0), travel_t, Color(0.95, 0.25, 0.3))
		var lbl := Label.new()
		lbl.text = "URGENT"
		lbl.position = Vector2(-24, -10)
		lbl.add_theme_font_size_override("font_size", 10)
		blk.add_child(lbl)
		await battle.get_tree().create_timer(beat_t).timeout

	# Shape 3: Compact Square (+115, -28 -> -115, +28) with outside alternating bars
	if battle.is_turn_ended(): return
	await battle.set_dodge_box(Vector2(115.0, -28.0), Vector2(sq_sz, sq_sz), 0.34)
	if battle.is_turn_ended(): return
	battle.set_dodge_box(Vector2(-115.0, 28.0), Vector2(sq_sz, sq_sz), slide_dur)
	for i in range(3):
		if battle.is_turn_ended(): break
		if i % 2 == 0:
			var y_pos := sq_sz * (0.28 if i == 0 else 0.72)
			_flash_warning_lane(battle, Vector2(sq_sz * 0.5, y_pos), Vector2(sq_sz, 24.0), warn_t, Color(1.0, 0.82, 0.25))
			await battle.get_tree().create_timer(beat_t).timeout
			if battle.is_turn_ended(): break
			_spawn_rect_bullet_to(battle, Vector2(-125.0, y_pos), Vector2(sq_sz + 125.0, y_pos), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28))
		else:
			var x_pos := sq_sz * 0.5
			_flash_warning_lane(battle, Vector2(x_pos, sq_sz * 0.5), Vector2(28.0, sq_sz), warn_t, Color(1.0, 0.82, 0.25))
			await battle.get_tree().create_timer(beat_t).timeout
			if battle.is_turn_ended(): break
			_spawn_rect_bullet_to(battle, Vector2(x_pos, -120.0), Vector2(x_pos, sq_sz + 120.0), Vector2(28.0, 44.0), travel_t, Color(0.96, 0.28, 0.28))
		await battle.get_tree().create_timer(beat_t).timeout

	# Shape 4: Vertical Shaft (+120 -> center) finishing pass
	if battle.is_turn_ended(): return
	await battle.set_dodge_box(Vector2(120.0, 0.0), Vector2(shaft_w, 260.0), 0.34)
	if battle.is_turn_ended(): return
	battle.set_dodge_box(Vector2.ZERO, Vector2(shaft_w, 260.0), 1.65 / speed_mult)
	for i in range(2):
		if battle.is_turn_ended(): break
		var y_lane := 82.0 + float(i) * 96.0
		_flash_warning_lane(battle, Vector2(shaft_w * 0.5, y_lane), Vector2(shaft_w, 22.0), warn_t, Color(1.0, 0.82, 0.25))
		await battle.get_tree().create_timer(beat_t).timeout
		if battle.is_turn_ended(): break
		_spawn_rect_bullet_to(battle, Vector2(shaft_w + 130.0, y_lane), Vector2(-130.0, y_lane), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28))
		await battle.get_tree().create_timer(beat_t).timeout

	if not battle.is_turn_ended():
		await battle.get_tree().create_timer(0.65).timeout

static func _run_layoffs(battle: Control, _box: Panel, speed_mult: float, debuffed: bool, is_restructuring: bool) -> void:
	var waves := (3 if debuffed else 4)
	var cur_w := 420.0
	var cur_h := 260.0
	var cur_offset_x := 0.0
	var epoch_before: int = int(battle.get("undo_epoch"))
	var prev_safe := clampi(int(battle.view_to_box(battle.soul_player.position).x / (cur_w / 3.0)), 0, 2)
	var flipped_horiz := false

	for wave in range(waves):
		if battle.is_turn_ended(): break
		if int(battle.get("undo_epoch")) != epoch_before:
			epoch_before = int(battle.get("undo_epoch"))
			cur_w = 420.0
			cur_h = 260.0
			cur_offset_x = 0.0

		var horizontal := is_restructuring and wave >= 2
		if horizontal and not flipped_horiz:
			flipped_horiz = true
			prev_safe = clampi(int(battle.view_to_box(battle.soul_player.position).y / (cur_h / 3.0)), 0, 2)

		var count := 3
		var safe := clampi(prev_safe + randi_range(-1, 1), 0, count - 1)
		prev_safe = safe
		var warn_t := (1.40 if debuffed else 1.20) / speed_mult

		if not horizontal:
			var col_w := cur_w / float(count)
			for c in range(count):
				if c != safe:
					_flash_warning_lane(battle, Vector2((float(c) + 0.5) * col_w, cur_h * 0.5), Vector2(col_w - 6.0, cur_h), warn_t, Color(1.0, 0.25, 0.25))
			await battle.get_tree().create_timer(warn_t).timeout
			if battle.is_turn_ended(): break
			if int(battle.get("undo_epoch")) != epoch_before:
				epoch_before = int(battle.get("undo_epoch"))
				cur_w = 420.0
				cur_h = 260.0
				cur_offset_x = 0.0
				continue
			for c in range(count):
				if c != safe:
					var beam := _create_bullet_area(battle, Vector2((float(c) + 0.5) * col_w, cur_h * 0.5), Vector2(col_w - 8.0, cur_h), Color(0.95, 0.2, 0.26, 0.92))
					_free_after(beam, 0.26)
			await battle.get_tree().create_timer(0.42).timeout
			if is_restructuring and cur_w > 240.0 and not battle.is_turn_ended():
				var cut := 64.0
				cur_w -= cut
				cur_offset_x += cut * 0.5 if wave % 2 == 0 else -cut * 0.5
				await battle.set_dodge_box(Vector2(cur_offset_x, 0.0), Vector2(cur_w, cur_h), 0.24)
		else:
			var row_h := cur_h / float(count)
			for r in range(count):
				if r != safe:
					_flash_warning_lane(battle, Vector2(cur_w * 0.5, (float(r) + 0.5) * row_h), Vector2(cur_w, row_h - 6.0), warn_t, Color(1.0, 0.25, 0.25))
			await battle.get_tree().create_timer(warn_t).timeout
			if battle.is_turn_ended(): break
			if int(battle.get("undo_epoch")) != epoch_before:
				epoch_before = int(battle.get("undo_epoch"))
				cur_w = 420.0
				cur_h = 260.0
				cur_offset_x = 0.0
				continue
			for r in range(count):
				if r != safe:
					var beam := _create_bullet_area(battle, Vector2(cur_w * 0.5, (float(r) + 0.5) * row_h), Vector2(cur_w, row_h - 8.0), Color(0.95, 0.2, 0.26, 0.92))
					_free_after(beam, 0.26)
			await battle.get_tree().create_timer(0.42).timeout

static func _run_hotel_wifi(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# A "buffering" spinner of dots appears around you, fully inside the box.
	# Two dots are missing: slip out through the gap before the spinner collapses
	# onto the middle, or touch the WiFi icon to fix the signal and cancel it.
	var waves := 2 if debuffed else 3
	var w: float = box.size.x
	var h: float = box.size.y
	var ring_r := 92.0
	var dot := 20.0
	var count := 10
	var gap := 3 if debuffed else 2 # missing dots = the way out
	for wave in range(waves):
		if battle.is_turn_ended(): break
		var margin := ring_r + dot * 0.5 + 4.0
		var soul_box: Vector2 = battle.view_to_box(battle.soul_player.position)
		var center := Vector2(clampf(soul_box.x, margin, w - margin), clampf(soul_box.y, minf(margin, h * 0.5), maxf(h - margin, h * 0.5)))
		var pivot := Node2D.new()
		pivot.position = center
		battle.bullet_container.add_child(pivot)
		var gap_start := randi() % count
		# If you're near where the ring would be, the gap opens right where you are (no cheap spawn hits)
		var rel: Vector2 = soul_box - center
		if absf(rel.length() - ring_r) < dot + 24.0:
			var idx := int(round(fposmod(rel.angle(), TAU) / TAU * count)) % count
			gap_start = (idx - gap / 2 + count) % count
		var dots: Array[Area2D] = []
		for i in range(count):
			if (i - gap_start + count) % count < gap: continue
			var ang := (float(i) / count) * TAU
			var d := _create_bullet_area(battle, Vector2.from_angle(ang) * ring_r, Vector2(dot, dot), Color(0.38, 0.78, 1.0), pivot)
			# spinner "tail": dots fade around the ring
			d.modulate.a = lerpf(1.0, 0.45, float((i - gap_start - gap + count) % count) / count)
			d.scale = Vector2(0.1, 0.1)
			d.create_tween().tween_property(d, "scale", Vector2.ONE, 0.25)
			dots.append(d)
		var spin_dir := 1.0 if wave % 2 == 0 else -1.0
		var freeze_t := (2.0 if debuffed else 1.6) / speed_mult
		var spin := pivot.create_tween() # short pause, then the spinner turns
		spin.tween_interval(0.45)
		spin.tween_property(pivot, "rotation", spin_dir * TAU * 0.55, freeze_t + 0.4).as_relative()

		var buf := Label.new()
		buf.text = "BUFFERING... 0%"
		buf.modulate = Color(0.65, 0.9, 1.0)
		buf.size = Vector2(160, 20)
		buf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		buf.position = Vector2(clampf(center.x - 80.0, 0.0, w - 160.0), -26.0)
		battle.bullet_container.add_child(buf)

		# WiFi icon: inside the box, outside the ring (as far from the ring as fits)
		var state := {"cancelled": false}
		var corners := [Vector2(30, 30), Vector2(w - 30, 30), Vector2(30, h - 30), Vector2(w - 30, h - 30)]
		var wifi_pos: Vector2 = corners[0]
		for cpos in corners:
			if (cpos as Vector2).distance_to(center) > wifi_pos.distance_to(center):
				wifi_pos = cpos
		var wifi := Area2D.new()
		wifi.collision_layer = 2
		wifi.collision_mask = 1
		wifi.position = wifi_pos
		var wc := CollisionShape2D.new()
		var wr := RectangleShape2D.new()
		wr.size = Vector2(28, 28)
		wc.shape = wr
		wifi.add_child(wc)
		var wv := ColorRect.new()
		wv.size = Vector2(28, 28)
		wv.position = Vector2(-14, -14)
		wv.color = Color(0.25, 0.95, 0.72, 0.9)
		wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wifi.add_child(wv)
		var wl := Label.new()
		wl.text = "WiFi"
		wl.position = Vector2(-13, -9)
		wl.add_theme_font_size_override("font_size", 10)
		wl.modulate = Color(0.05, 0.15, 0.15)
		wifi.add_child(wl)
		var pulse := wifi.create_tween().set_loops()
		pulse.tween_property(wifi, "scale", Vector2(1.15, 1.15), 0.25)
		pulse.tween_property(wifi, "scale", Vector2.ONE, 0.25)
		battle.bullet_container.add_child(wifi)
		wifi.body_entered.connect(func(body: Node2D):
			if body == battle.soul_player and not state["cancelled"]:
				state["cancelled"] = true
				if is_instance_valid(pivot): pivot.queue_free()
				if is_instance_valid(wifi): wifi.queue_free()
				if is_instance_valid(buf): buf.text = "SIGNAL FIXED!"
		)

		var t := 0.0
		while t < freeze_t and not battle.is_turn_ended() and not state["cancelled"]:
			await battle.get_tree().process_frame
			t += battle.get_process_delta_time()
			if is_instance_valid(buf):
				buf.text = "BUFFERING... %d%%" % mini(int(t / freeze_t * 99.0), 99)
		if is_instance_valid(wifi): wifi.queue_free()
		if battle.is_turn_ended() or state["cancelled"]:
			await battle.get_tree().create_timer(0.5).timeout
			if is_instance_valid(buf): buf.queue_free()
			continue

		# Collapse: every dot rushes into the middle
		if is_instance_valid(buf): buf.text = "CONNECTION LOST"
		var collapse_t := 0.35 / speed_mult
		for d in dots:
			if is_instance_valid(d):
				d.create_tween().tween_property(d, "position", Vector2.ZERO, collapse_t).set_ease(Tween.EASE_IN)
		await battle.get_tree().create_timer(collapse_t + 0.25).timeout
		if is_instance_valid(pivot): pivot.queue_free()
		if is_instance_valid(buf): buf.queue_free()
		await battle.get_tree().create_timer(0.3).timeout

static func _run_executive_review(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	battle.set_no_box_mode(true)
	var holder := Node2D.new()
	battle.arena_bullets.add_child(holder)

	var beams: Array[Area2D] = []
	for b in range(2):
		var beam := _create_bullet_area(battle, Vector2.ZERO, Vector2(280.0, 16.0), Color(0.98, 0.32, 0.28, 0.92), holder)
		beams.append(beam)

	var buzzwords := ["SYNERGY", "Q4 KPI", "ALIGNMENT", "LAYOFFS", "PIVOT"]
	var elapsed := 0.0
	var next_drop := 0.5
	var duration := 6.8
	var drop_gap := 0.95 if debuffed else 0.72

	while elapsed < duration and not battle.is_turn_ended() and is_instance_valid(holder):
		await battle.get_tree().physics_frame
		if not is_instance_valid(holder) or battle.is_turn_ended(): break
		var dt := battle.get_physics_process_delta_time()
		elapsed += dt

		var boss_center: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, -110.0))
		var top_sp: TextureRect = battle.get("enemy_top_sprite")
		if top_sp:
			boss_center = top_sp.position + top_sp.size * 0.5

		# Start beams 78px outside boss center so a clear Slap Window stays open around him!
		for b in range(2):
			var ang := elapsed * (1.85 if b == 0 else -1.5) * speed_mult + float(b) * PI
			var dir := Vector2.from_angle(ang)
			beams[b].position = boss_center + dir * (78.0 + 140.0)
			beams[b].rotation = ang

		if elapsed >= next_drop:
			next_drop += drop_gap
			var sx := clampf(boss_center.x + randf_range(-210.0, 210.0), 300.0, 850.0)
			var orb := _spawn_rect_bullet_to(battle, Vector2(sx, 80.0), Vector2(sx, 540.0), Vector2(74.0, 22.0), 2.5 / speed_mult, Color(0.32, 0.52, 0.85, 0.9), battle.arena_bullets)
			var bl := Label.new()
			bl.text = buzzwords[randi() % buzzwords.size()]
			bl.position = Vector2(-36, -10)
			bl.size = Vector2(72, 20)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.add_theme_font_size_override("font_size", 11)
			orb.add_child(bl)

static func _run_stock_line(battle: Control, box: Panel, speed_mult: float, waves: int) -> void:
	for w in range(waves):
		if battle.is_turn_ended(): break
		var h: float = box.size.y
		var holder := Node2D.new()
		battle.bullet_container.add_child(holder)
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
		for k in range(legs):
			if battle.is_turn_ended() or not is_instance_valid(holder): break
			var a := pts[k]
			var b := pts[k + 1]
			var falling := b.y > a.y # Higher y = lower on screen

			var line := Line2D.new()
			line.points = PackedVector2Array([a, a])
			line.width = 5.0
			line.default_color = Color(1.0, 0.28, 0.28) if falling else Color(0.22, 0.85, 0.42)
			line.begin_cap_mode = Line2D.LINE_CAP_ROUND
			line.end_cap_mode = Line2D.LINE_CAP_ROUND
			line.antialiased = true
			holder.add_child(line)

			var rect: RectangleShape2D = null
			var col: CollisionShape2D = null
			if falling: # Only red strokes hurt
				var seg := Area2D.new()
				seg.collision_layer = 2
				seg.collision_mask = 1
				seg.set_meta("is_bullet", true)
				col = CollisionShape2D.new()
				rect = RectangleShape2D.new()
				rect.size = Vector2(1.0, 8.0)
				col.shape = rect
				col.position = a
				col.rotation = (b - a).angle()
				seg.add_child(col)
				seg.body_entered.connect(func(body: Node2D):
					if body == battle.soul_player:
						battle.damage_player(battle.enemy_data.get("damage", 15))
				)
				holder.add_child(seg)

			cursor.rotation = (b - a).angle()
			var dur: float = a.distance_to(b) / (260.0 * speed_mult) # Pen speed
			var t := 0.0
			while t < dur and not battle.is_turn_ended() and is_instance_valid(holder):
				await battle.get_tree().physics_frame
				if not is_instance_valid(holder): return
				t += battle.get_physics_process_delta_time()
				var tip := a.lerp(b, minf(t / dur, 1.0))
				line.set_point_position(1, tip)
				cursor.position = tip
				price += (-1.0 if falling else 1.0) * 37.0 * battle.get_physics_process_delta_time() * 10.0
				ticker.text = "$BASIC %.2f %s" % [price, "v" if falling else "^"]
				ticker.modulate = Color(1.0, 0.4, 0.4) if falling else Color(0.4, 1.0, 0.55)
				ticker.position = tip + Vector2(-40.0, -30.0 if tip.y > 40.0 else 12.0)
				if rect:
					rect.size.x = maxf(a.distance_to(tip), 1.0)
					col.position = (a + tip) * 0.5

		if not is_instance_valid(holder): return
		await battle.get_tree().create_timer(0.6).timeout
		if is_instance_valid(holder):
			holder.queue_free()
		await battle.get_tree().create_timer(0.3).timeout

static func _telegraph_charge(battle: Control, warn_pos: Vector2, warn_size: Vector2, start: Vector2, finish: Vector2, size: Vector2, color: Color, charge_time: float) -> void:
	await _flash_warning_lane(battle, warn_pos, warn_size, 0.55, color)
	if battle.is_turn_ended(): return
	var beast := _create_bullet_area(battle, start, size, color) # Waits just outside the box
	beast.monitoring = false
	_flash_warning_lane(battle, warn_pos, warn_size, 0.45, color)
	await battle.get_tree().create_timer(0.45).timeout
	if battle.is_turn_ended() or not is_instance_valid(beast): return
	beast.monitoring = true
	var tw := beast.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(beast, "position", finish, charge_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(beast.queue_free)
	await battle.get_tree().create_timer(charge_time).timeout

static func _run_death_wall(battle: Control, box: Panel, speed: float, delay: float, time_limit: float, wall_dir: String = "left") -> void:
	var zone := Area2D.new()
	zone.collision_layer = 2
	zone.collision_mask = 1
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	col.shape = rect
	zone.add_child(col)
	var vis := ColorRect.new()
	vis.color = Color(0.8, 0.05, 0.1, 0.6)
	vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(vis)
	battle.bullet_container.add_child(zone)

	var elapsed := 0.0
	var cooldown := 0.0
	var epoch_before: int = int(battle.get("undo_epoch"))
	while elapsed < time_limit and not battle.maze_cleared and not battle.is_turn_ended():
		await battle.get_tree().physics_frame
		if not is_instance_valid(zone): return
		if int(battle.get("undo_epoch")) != epoch_before:
			epoch_before = int(battle.get("undo_epoch"))
			elapsed = 0.0
		var dt: float = battle.get_physics_process_delta_time()
		elapsed += dt
		cooldown -= dt
		var reach: float = maxf((elapsed - delay) * speed, 0.0)
		if wall_dir == "left":
			var rw := clampf(reach, 0.0, box.size.x)
			rect.size = Vector2(maxf(rw, 1.0), box.size.y)
			col.position = Vector2(rw * 0.5, box.size.y * 0.5)
			col.disabled = rw <= 0.0
			vis.position = Vector2.ZERO
			vis.size = Vector2(rw, box.size.y)
		elif wall_dir == "right":
			var rw := clampf(reach, 0.0, box.size.x)
			rect.size = Vector2(maxf(rw, 1.0), box.size.y)
			col.position = Vector2(box.size.x - rw * 0.5, box.size.y * 0.5)
			col.disabled = rw <= 0.0
			vis.position = Vector2(box.size.x - rw, 0.0)
			vis.size = Vector2(rw, box.size.y)
		else: # "bottom"
			var rh := clampf(reach, 0.0, box.size.y)
			rect.size = Vector2(box.size.x, maxf(rh, 1.0))
			col.position = Vector2(box.size.x * 0.5, box.size.y - rh * 0.5)
			col.disabled = rh <= 0.0
			vis.position = Vector2(0.0, box.size.y - rh)
			vis.size = Vector2(box.size.x, rh)
		if cooldown <= 0.0 and zone.overlaps_body(battle.soul_player):
			battle.damage_player(battle.enemy_data.get("damage", 15))
			cooldown = 0.7

static func _run_infinity(battle: Control, box: Panel, y_frac: float) -> void:
	var center: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * y_frac))
	for step in range(28):
		if battle.is_turn_ended(): break
		var t := float(step) * 0.38
		var denom := 1.0 + sin(t) * sin(t)
		var x: float = 195.0 * cos(t) / denom
		var y: float = 78.0 * sin(t) * cos(t) / denom
		var orb := _create_bullet_area(battle, center + Vector2(x, y), Vector2(20, 20), Color(0.45, 0.85, 1.0), battle.arena_bullets)
		orb.monitoring = false # Faint and harmless for 0.25s, then live
		orb.modulate.a = 0.3
		var tw := orb.create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func():
			orb.monitoring = true
			orb.modulate.a = 1.0
		)
		tw.tween_interval(1.0)
		tw.tween_property(orb, "modulate:a", 0.0, 0.25)
		tw.tween_callback(orb.queue_free)
		await battle.get_tree().create_timer(0.16).timeout
	await battle.get_tree().create_timer(0.75).timeout

static func _free_after(node: Node, seconds: float) -> void:
	var tw := node.create_tween() # Bound to the node, so it dies with it
	tw.tween_interval(seconds)
	tw.tween_callback(node.queue_free)

static func _create_bullet_area(battle: Control, pos: Vector2, box_size: Vector2, color: Color, parent_node: Node2D = null) -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 1
	area.set_meta("is_bullet", true)

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	area.add_child(col)

	var visual := ColorRect.new()
	visual.size = box_size
	visual.position = -box_size / 2.0
	visual.color = color
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(visual)

	area.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
			if battle.has_method("is_bullet_hit_valid") and not battle.is_bullet_hit_valid(area):
				return
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	var target_parent: Node2D = parent_node if parent_node != null else battle.bullet_container
	target_parent.add_child(area)
	return area

static func _spawn_rect_bullet(battle: Control, pos: Vector2, vel: Vector2, box_size: Vector2, lifetime: float, color: Color, parent_node: Node2D = null) -> Area2D:
	var area := _create_bullet_area(battle, pos, box_size, color, parent_node)
	var tw := area.create_tween()
	tw.tween_property(area, "position", pos + vel * lifetime, lifetime)
	tw.tween_callback(area.queue_free)
	return area

static func _spawn_rect_bullet_to(battle: Control, start_pos: Vector2, end_pos: Vector2, box_size: Vector2, duration: float, color: Color, parent_node: Node2D = null) -> Area2D:
	var area := _create_bullet_area(battle, start_pos, box_size, color, parent_node)
	var tw := area.create_tween()
	tw.tween_property(area, "position", end_pos, duration)
	tw.tween_callback(area.queue_free)
	return area

# Swaps a bullet's placeholder block for the team's baton sprite (assets/Baton 16.png).
# The sprite is drawn diagonally (bottom-left to top-right), so it is turned 45 degrees
# to lie flat along the bullet's hitbox and scaled up to the hitbox length.
static func _skin_bullet_as_baton(area: Area2D, box_size: Vector2, moving_left: bool = false) -> void:
	for child in area.get_children():
		if child is ColorRect:
			child.visible = false
	var spr := Sprite2D.new()
	spr.texture = BATON_TEX
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST # keep pixel art crisp
	spr.rotation = PI / 4.0
	# Baton spans ~15.5px along its diagonal. Whole-number scale keeps every pixel the same size.
	var s: float = maxf(1.0, roundf(box_size.x / 15.5))
	spr.scale = Vector2(s, s)
	# The art's tip points right once turned. Mirror it when flying right-to-left
	# so the tip always leads and the side handle stays on top.
	var holder := Node2D.new()
	holder.scale = Vector2(-1.0 if moving_left else 1.0, 1.0)
	holder.add_child(spr)
	area.add_child(holder)

# A coffee order: a little row of the team's coffee cups (assets/Coffee 32.png) with the
# order shouted above it. Falls back to plain brown blocks if the sprite is missing.
static func _spawn_coffee_order(battle: Control, start_pos: Vector2, end_pos: Vector2, duration: float, order_text: String) -> void:
	var holder := Node2D.new()
	holder.position = start_pos
	battle.bullet_container.add_child(holder)
	var tex_path := "res://assets/Coffee 32.png"
	var tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null
	for k in range(3):
		var off := Vector2((k - 1) * 34.0, 0.0)
		var cup := _create_bullet_area(battle, off, Vector2(24, 30), Color(0.42, 0.27, 0.16), holder)
		if tex:
			for child in cup.get_children():
				if child is ColorRect:
					child.visible = false
			var spr := Sprite2D.new()
			spr.texture = tex
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(1.5, 1.5) # 32px art -> 48px, cup body ~ 24x30
			spr.position = Vector2(-1.5, -4.0) # cup isn't centred in its 32x32 canvas
			cup.add_child(spr)
		var bob := cup.create_tween().set_loops(8) # cups jiggle on the tray
		bob.tween_property(cup, "rotation", 0.12, 0.12 + k * 0.02)
		bob.tween_property(cup, "rotation", -0.12, 0.12 + k * 0.02)
	var lbl := Label.new()
	lbl.text = order_text
	lbl.size = Vector2(110, 16)
	lbl.position = Vector2(-55, -34)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.modulate = Color(1.0, 0.92, 0.75)
	holder.add_child(lbl)
	var tw := holder.create_tween()
	tw.tween_property(holder, "position", end_pos, duration)
	tw.tween_callback(holder.queue_free)

static func _spawn_text_bullet(battle: Control, start_pos: Vector2, end_pos: Vector2, box_size: Vector2, duration: float, text_label: String) -> void:
	var area := _spawn_rect_bullet_to(battle, start_pos, end_pos, box_size, duration, Color(0.42, 0.27, 0.16))
	var lbl := Label.new()
	lbl.text = text_label
	lbl.position = -box_size / 2.0
	lbl.size = box_size
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 13)
	area.add_child(lbl)

static func _flash_warning_lane(battle: Control, pos: Vector2, box_size: Vector2, duration: float, tint: Color = Color(1.0, 0.85, 0.2)) -> void:
	var warn := ColorRect.new()
	warn.size = box_size
	warn.position = pos - box_size * 0.5
	warn.color = Color(tint.r, tint.g, tint.b, 0.2)
	warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.bullet_container.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "color:a", 0.55, duration * 0.5)
	tw.tween_property(warn, "color:a", 0.2, duration * 0.5)
	await battle.get_tree().create_timer(duration).timeout
	if is_instance_valid(warn):
		warn.queue_free()

static func _flash_edge_arrow(battle: Control, pos: Vector2, arrow: String, color: Color, duration: float) -> void:
	var lbl := Label.new()
	lbl.text = arrow
	lbl.modulate = color
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.position = pos - Vector2(12, 16)
	battle.bullet_container.add_child(lbl)
	await battle.get_tree().create_timer(duration).timeout
	if is_instance_valid(lbl):
		lbl.queue_free()

static func _spawn_maze_wall(container: Node2D, pos: Vector2, box_size: Vector2) -> void:
	var wall := StaticBody2D.new()
	wall.position = pos
	wall.collision_layer = 2
	wall.add_to_group("ctrl_z_keep")
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	wall.add_child(col)
	var vis := ColorRect.new()
	vis.size = box_size
	vis.position = -box_size * 0.5
	vis.color = Color(0.85, 0.28, 0.28)
	wall.add_child(vis)
	container.add_child(wall)
