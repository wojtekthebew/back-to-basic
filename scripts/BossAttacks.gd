
# res://scripts/BossAttacks.gd
# Pattern builders for BossBattle.gd. Keeps all 28+ bullet/maze/shrink patterns modular.
extends RefCounted

const TextStylizer = preload("res://scripts/TextStylizer.gd")
const BATON_TEX: Texture2D = preload("res://assets/Baton 16.png")
const FX = preload("res://scripts/BossFX.gd")
# Bull / bear sprites: the first file that exists is used (see _beast_skin).
const BEAST_ART := {
	"bull": ["res://assets/bull.png", "res://assets/Bull.png", "res://assets/bull 32.png", "res://assets/Bull 32.png", "res://assets/sprites/bull.png", "res://assets/sprites/Bull.png"],
	"bear": ["res://assets/bear.png", "res://assets/Bear.png", "res://assets/bear 32.png", "res://assets/Bear 32.png", "res://assets/sprites/bear.png", "res://assets/sprites/Bear.png"],
}

static func run_pattern(battle: Control, pattern: String, debuffed: bool, custom_speed_mult: float = -1.0) -> void:
	var box: Panel = battle.dodge_box
	var container: Node2D = battle.bullet_container
	var speed_mult: float = custom_speed_mult if custom_speed_mult > 0.0 else (0.75 if debuffed else 1.0)
	boss_act(battle, "taunt")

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
				_boss_cue(battle, Vector2(start_x, y_pos), "throw")
				var baton := _spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(120, 20), 2.2 / speed_mult, Color(0.75, 0.8, 0.88))
				_skin_bullet_as_baton(baton, Vector2(120, 20), not from_left)
				FX.trail(baton, Color(0.75, 0.82, 0.95, 0.55), 26, 5.0, 0.3, 30.0) # spin blur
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
				FX.trail(sweep_baton, Color(1.0, 0.55, 0.5, 0.5), 22, 4.0, 0.22, 10.0) # whoosh streak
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
			var paper_sz := Vector2(18, 24)
			var paper_r := 13.0 # collision radius between sheets
			# The office printer sits at the top of the box and spits the sheets out
			var printer_pos := Vector2(box.size.x * 0.5, -22.0)
			var printer := FX.sprite("res://assets/printer 32.png", Vector2(64, 64))
			if printer:
				printer.position = printer_pos
				battle.bullet_container.add_child(printer)
				var pt := printer.create_tween().set_loops(10) # rattling while it prints
				pt.tween_property(printer, "position:x", printer_pos.x - 3.0, 0.05)
				pt.tween_property(printer, "position:x", printer_pos.x + 3.0, 0.05)
				var fade := printer.create_tween()
				fade.tween_interval(5.0)
				fade.tween_property(printer, "modulate:a", 0.0, 0.3)
				fade.tween_callback(printer.queue_free)
			_boss_cue(battle, printer_pos, "throw")
			FX.pop_text(battle.bullet_container, printer_pos + Vector2(70, 0), "*BRRRT*", Color(0.9, 0.9, 1.0), 14, 10.0, 0.8)
			for i in range(5):
				var p_area := _create_bullet_area(battle, printer_pos + Vector2(0, 18), paper_sz, Color(0.96, 0.96, 0.92))
				FX.skin(p_area, "res://assets/sprites/document_%d.png" % (1 + i % 2), paper_sz + Vector2(4, 4))
				var vx := (145.0 if i % 2 == 0 else -145.0) * speed_mult * randf_range(0.8, 1.15)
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
								FX.burst(battle.bullet_container, (na.position + nb.position) * 0.5, Color(1, 1, 0.95), 6, 90.0, 3.0, 0.3)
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
					await _telegraph_charge(battle, Vector2(box.size.x * 0.5, half_y), Vector2(box.size.x, sz.y), start, finish, sz, Color(0.25, 0.85, 0.4), 0.36 / speed_mult, "bull")
				else:
					# BEAR: owns the left or right half, slams down
					var half_x: float = box.size.x * (0.25 if randf() < 0.5 else 0.75)
					var sz := Vector2(box.size.x * 0.46, box.size.y * 0.48)
					var start := Vector2(half_x, -sz.y * 0.5 - 12.0)
					var finish := Vector2(half_x, box.size.y + sz.y)
					await _telegraph_charge(battle, Vector2(half_x, box.size.y * 0.5), Vector2(sz.x, box.size.y), start, finish, sz, Color(0.95, 0.25, 0.25), 0.32 / speed_mult, "bear")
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
					var cell := _spawn_rect_bullet_to(battle, Vector2(x_pos, -14.0), Vector2(x_pos, box.size.y + 26.0), Vector2(cell_w, 26), fall_time, Color(0.95, 0.28, 0.28))
					_spreadsheet_cell(cell, Vector2(cell_w, 26))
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
				# Manager's laser pointer: a red dot lands on you, then the laser fires along that lane
				var dot := Node2D.new()
				dot.position = Vector2(clampf(target.x, 0.0, box.size.x), clampf(target.y, 0.0, box.size.y))
				dot.add_child(_circle(16.0, Color(1.0, 0.1, 0.15, 0.25)))
				dot.add_child(_circle(6.0, Color(1.0, 0.2, 0.25, 1.0)))
				battle.bullet_container.add_child(dot)
				var dt_tw := dot.create_tween().set_loops()
				dt_tw.tween_property(dot, "scale", Vector2(1.4, 1.4), 0.12)
				dt_tw.tween_property(dot, "scale", Vector2.ONE, 0.12)
				await _flash_warning_lane(battle, lane_pos, lane_sz, 0.55 / speed_mult, Color(1.0, 0.3, 0.35))
				if is_instance_valid(dot): dot.queue_free()
				if battle.is_turn_ended(): break
				var strike := _create_bullet_area(battle, lane_pos, lane_sz, Color(1.0, 0.35, 0.35))
				var half_len: float = (lane_sz.x if horizontal else lane_sz.y) * 0.5
				var la := Vector2(-half_len, 0) if horizontal else Vector2(0, -half_len)
				_laser_skin(strike, la, -la, 28.0, Color(1.0, 0.12, 0.18), 0.25)
				FX.burst(battle.bullet_container, lane_pos + la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
				FX.burst(battle.bullet_container, lane_pos - la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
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
					_binder_stack(b, bar_sz)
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
					var coin_b := _spawn_rect_bullet_to(battle, eye + side + dir * 260.0, eye + side - dir * 260.0, Vector2(22, 22), dur, Color(0.35, 0.72, 1.0))
					if FX.skin(coin_b, "res://assets/Bitcoin 32.png", Vector2(26, 26)) == null:
						_round_bullet(coin_b, 11.0, Color(0.35, 0.72, 1.0))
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
				_boss_cue(battle, Vector2(x_pos, -10), "throw")
				var item := _spawn_rect_bullet(battle, Vector2(x_pos, -10), Vector2(0, 190 * speed_mult), Vector2(18, 18), 2.0, Color(1.0, 0.35, 0.35))
				_office_item_skin(item)
				await battle.get_tree().create_timer(0.55).timeout

		_: # "horizontal_wave" default
			for i in range(8):
				if battle.is_turn_ended(): break
				var y_pos := randf_range(20.0, box.size.y - 20.0)
				var from_left := i % 2 == 0
				var start_x := -10.0 if from_left else box.size.x + 10.0
				var vel_x := (180.0 if from_left else -180.0) * speed_mult
				_boss_cue(battle, Vector2(start_x, y_pos), "throw")
				var note := _spawn_rect_bullet(battle, Vector2(start_x, y_pos), Vector2(vel_x, 0), Vector2(24, 14), 2.2, Color(1.0, 0.35, 0.35))
				FX.skin(note, ["res://assets/sprites/sticky_note_yellow.png", "res://assets/sprites/sticky_note_red.png", "res://assets/sprites/sticky_note_green.png"][i % 3], Vector2(28, 18), "stretch")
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
	boss_act(battle, "windup", 0.4)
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
	boss_act(battle, "slam")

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
	# Spray flying off the front of the wave
	var spray := CPUParticles2D.new()
	spray.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spray.amount = 70
	spray.lifetime = 0.45
	spray.direction = Vector2.DOWN
	spray.spread = 55.0
	spray.initial_velocity_min = 60.0
	spray.initial_velocity_max = 170.0
	spray.gravity = Vector2(0, 260)
	spray.scale_amount_min = 2.0
	spray.scale_amount_max = 5.0
	spray.color = Color(0.85, 0.96, 1.0, 0.95)
	spray.color_ramp = FX._fade_ramp()
	spray.z_index = 3
	root.add_child(spray)
	spray.emitting = true
	# Bubbles rising inside the water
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
	# Endless stream gushing out of the mop
	var gush := CPUParticles2D.new()
	gush.position = Vector2(cx, mop_y + 6.0)
	gush.amount = 40
	gush.lifetime = 0.35
	gush.direction = Vector2.DOWN
	gush.spread = 35.0
	gush.initial_velocity_min = 120.0
	gush.initial_velocity_max = 240.0
	gush.gravity = Vector2(0, 300)
	gush.scale_amount_min = 3.0
	gush.scale_amount_max = 6.0
	gush.color = Color(0.55, 0.85, 1.0, 0.95)
	gush.color_ramp = FX._fade_ramp()
	root.add_child(gush)
	gush.emitting = true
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
		spray.position = Vector2(cx, front_y)
		spray.emission_rect_extents = Vector2(half, 3.0)
		spray.emitting = front_y < h + 10.0
		var water_top: float = maxf(side_y, 0.0)
		bubbles.position = Vector2(cx, (water_top + minf(front_y, h)) * 0.5)
		bubbles.emission_rect_extents = Vector2(half * 0.9, maxf((minf(front_y, h) - water_top) * 0.5, 1.0))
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
			blk.modulate.a = 0.7
			for n_i in range(9): # a pile of angry red sticky notes slapped onto the zone
				var note := FX.sprite("res://assets/sprites/sticky_note_red.png", Vector2(26, 39))
				if note == null: break
				var nx: float = randf_range(-col_w * 0.36, col_w * 0.36)
				var ny: float = randf_range(-h * 0.4, h * 0.4)
				note.rotation = randf_range(-0.5, 0.5)
				note.position = Vector2(nx, ny - 60.0)
				note.modulate.a = 0.0
				blk.add_child(note)
				var nt := note.create_tween().set_parallel(true)
				nt.tween_property(note, "position:y", ny, 0.1 + n_i * 0.012).set_ease(Tween.EASE_IN)
				nt.tween_property(note, "modulate:a", 1.0, 0.06)
			FX.burst(battle.bullet_container, Vector2((b_idx + 0.5) * col_w, h * 0.5), Color(1.0, 0.35, 0.35), 18, 200.0, 5.0, 0.4)
			_free_after(blk, 0.45)
		if battle.has_method("shake_box"):
			battle.shake_box(5.0, 0.14)
		await battle.get_tree().create_timer(0.55).timeout

static func _run_audit_blasters(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# The Accountant's tape gun (assets/tape gun 32.png) pops up at the edge, aims at you
	# and fires a strip of RED TAPE right across the box, then rips it off again.
	# Fairness: the aim band is the tape's REAL width, it turns red when it locks, the
	# hitbox is a bit thinner than the tape, and shots never come from the same side twice.
	var shots := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var tape_w := 26.0
	var last_side := -1
	for s in range(shots):
		if battle.is_turn_ended(): break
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
		aim.default_color = Color(1.0, 0.92, 0.28, 0.16)
		battle.bullet_container.add_child(aim)
		var core := Line2D.new() # dashed-looking centre line
		core.points = aim.points
		core.width = 2.0
		core.default_color = Color(1.0, 0.92, 0.28, 0.8)
		battle.bullet_container.add_child(core)

		# The gun slides in from outside the box; its nozzle ends at the anchor
		var gun: Node2D = FX.sprite("res://assets/tape gun 32.png", Vector2(96, 96))
		if gun == null:
			gun = _circle(14.0, Color(0.95, 0.55, 0.3))
		gun.rotation = dir.angle()
		if dir.x < -0.01:
			gun.scale.y = -absf(gun.scale.y) # keep the handle pointing down
		gun.z_index = 3
		var gun_rest: Vector2 = anchor - dir * 28.0 # nozzle tip is ~9.5px right of centre at 1x
		gun.position = gun_rest - dir * 34.0
		battle.bullet_container.add_child(gun)
		_boss_cue(battle, anchor, "point")
		gun.create_tween().tween_property(gun, "position", gun_rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		var epoch_before: int = int(battle.get("undo_epoch"))
		var lock_t := (0.95 if debuffed else 0.8) / speed_mult
		await battle.get_tree().create_timer(lock_t * 0.7).timeout
		# LOCKED: last moment to step out, band turns red and the gun shakes
		if is_instance_valid(aim): aim.default_color = Color(1.0, 0.3, 0.3, 0.28)
		if is_instance_valid(core): core.default_color = Color(1.0, 0.3, 0.3, 0.95)
		if is_instance_valid(gun):
			var shake := gun.create_tween().set_loops(3)
			shake.tween_property(gun, "position", gun_rest + dir.orthogonal() * 2.0, 0.04)
			shake.tween_property(gun, "position", gun_rest - dir.orthogonal() * 2.0, 0.04)
		await battle.get_tree().create_timer(lock_t * 0.3).timeout
		if is_instance_valid(aim): aim.queue_free()
		if is_instance_valid(core): core.queue_free()
		if battle.is_turn_ended() or int(battle.get("undo_epoch")) != epoch_before:
			if is_instance_valid(gun): gun.queue_free()
			continue

		_fire_red_tape(battle, anchor, dir, length, tape_w)
		boss_act(battle, "lunge")
		if is_instance_valid(gun): # recoil, then the gun ducks back out
			var rc := gun.create_tween()
			rc.tween_property(gun, "position", gun_rest - dir * 12.0, 0.06)
			rc.tween_property(gun, "position", gun_rest, 0.12)
			rc.tween_interval(0.25)
			rc.tween_property(gun, "position", gun_rest - dir * 40.0, 0.15)
			rc.parallel().tween_property(gun, "modulate:a", 0.0, 0.15)
			rc.tween_callback(gun.queue_free)
		FX.burst(battle.bullet_container, anchor, Color(1.0, 0.35, 0.35), 10, 180.0, 4.0, 0.3, dir, 35.0)
		if battle.has_method("shake_box"):
			battle.shake_box(3.5, 0.12)
		await battle.get_tree().create_timer(0.62).timeout

# A strip of red tape that shoots out of the gun (unrolls in ~0.15s), sticks for a
# moment, then gets ripped off. "RED TAPE" is printed along it.
static func _fire_red_tape(battle: Control, from: Vector2, dir: Vector2, length: float, tape_w: float) -> void:
	var tape := Area2D.new()
	tape.collision_layer = 2
	tape.collision_mask = 1
	tape.set_meta("is_bullet", true)
	tape.position = from
	tape.rotation = dir.angle()
	var tc := CollisionShape2D.new()
	var tr := RectangleShape2D.new()
	tr.size = Vector2(1.0, tape_w - 6.0) # a bit thinner than the drawn tape
	tc.shape = tr
	tape.add_child(tc)
	var strip := ColorRect.new()
	strip.color = Color(0.85, 0.09, 0.13, 0.96)
	strip.size = Vector2(0.0, tape_w)
	strip.position = Vector2(0.0, -tape_w * 0.5)
	strip.clip_contents = true
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.add_child(strip)
	var shine := ColorRect.new() # glossy top edge
	shine.color = Color(1.0, 0.6, 0.6, 0.7)
	shine.size = Vector2(length, 2.0)
	shine.position = Vector2(0.0, 3.0)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shine)
	var shade := ColorRect.new() # darker bottom edge
	shade.color = Color(0.4, 0.0, 0.04, 0.7)
	shade.size = Vector2(length, 3.0)
	shade.position = Vector2(0.0, tape_w - 3.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(shade)
	var upside_down: bool = cos(tape.rotation) < -0.01
	var x := 12.0
	while x < length:
		var t := FX.outlined_label("RED TAPE", 12, Color(1.0, 0.95, 0.88))
		t.size = Vector2(84.0, tape_w)
		t.position = Vector2(x, 0.0)
		if upside_down: # keep the words readable
			t.pivot_offset = t.size * 0.5
			t.rotation = PI
		strip.add_child(t)
		x += 100.0
	tape.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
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
		FX.burst(battle.bullet_container, slam_local, Color(1.0, 0.95, 0.7), 12, 160.0, 4.0, 0.35)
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
			_binder_stack(spike, sp["sz"] as Vector2)
			FX.burst(battle.bullet_container, sp["pos"] as Vector2, Color(1.0, 0.85, 0.6), 10, 170.0, 4.0, 0.3)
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

		_boss_cue(battle, Vector2(start_x, h * 0.5), "point", col)
		var beam := _spawn_rect_bullet_to(battle, Vector2(start_x, h * 0.5), Vector2(end_x, h * 0.5), Vector2(36.0, h), dur, col)
		beam.set_meta("color_mode", "cyan" if is_cyan else "orange")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(beam)
		_laser_skin(beam, Vector2(0, -h * 0.5 - 6.0), Vector2(0, h * 0.5 + 6.0), 24.0, Color(col.r, col.g, col.b), -1.0, false)
		var lbl := FX.outlined_label(tag, 13)
		lbl.size = Vector2(80, 20)
		lbl.position = Vector2(-40, -10)
		lbl.rotation = -PI * 0.5 # reads along the tall beam
		lbl.pivot_offset = lbl.size * 0.5
		beam.add_child(lbl)
		FX.trail(beam, Color(col.r, col.g, col.b, 0.5), 30, 4.0, 0.3, 15.0)

		await battle.get_tree().create_timer(0.92 if not debuffed else 1.12).timeout
	await battle.get_tree().create_timer(dur * 0.7).timeout

static func _run_candlestick_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# A live price chart scrolls in from the right. Every hazard is a real candlestick:
	# a body from open to close (green = price went up, red = went down) with thin wicks
	# to the high and low. Candles take turns above and below a smooth safe lane, so
	# there is always a way through; long wicks can reach the edges, so you can't just
	# hug the top or bottom.
	var w: float = box.size.x
	var h: float = box.size.y
	var count := 8 if debuffed else 10
	var scroll: float = (130.0 if debuffed else 160.0) * speed_mult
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
		if battle.is_turn_ended() or not is_instance_valid(holder): break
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
			_boss_cue(battle, Vector2(w + 10.0, (top_y + bot_y) * 0.5), "slam", col)
		var candle := _spawn_candle(battle, holder, w + 30.0, top_y, bot_y, body_top, body_bot, body_w, col)
		var tw := candle.create_tween()
		tw.tween_property(candle, "position:x", -30.0, (w + 60.0) / scroll)
		tw.tween_callback(candle.queue_free)
		var change: float = randf_range(0.6, 4.8) * (1.0 if green else -1.0)
		value *= 1.0 + change / 100.0
		tick.text = "$BSIC  %.2f  (%s%.1f%%)" % [value, "+" if change >= 0.0 else "", change]
		tick.modulate = col.lightened(0.35)
		await battle.get_tree().create_timer(interval).timeout
	await battle.get_tree().create_timer((w + 60.0) / scroll * 0.8).timeout
	if is_instance_valid(holder):
		holder.queue_free()

# One stock-chart candlestick: filled body + thin wick from the high to the low.
# Both the body and the wick hurt (the wick's hitbox is thin).
static func _spawn_candle(battle: Control, parent: Node2D, x: float, top_y: float, bot_y: float, body_top: float, body_bot: float, body_w: float, col: Color) -> Area2D:
	var body_h: float = maxf(body_bot - body_top, 8.0)
	var cy: float = (body_top + body_bot) * 0.5
	var area := _create_bullet_area(battle, Vector2(x, cy), Vector2(body_w, body_h), col, parent)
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
	var door := FX.skin(goal, "res://assets/sprites/door_blue.png", Vector2(44, 54))
	if door:
		door.modulate = Color(0.45, 0.45, 0.5)
	g_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	g_lbl.add_theme_constant_override("outline_size", 3)
	g_lbl.position = Vector2(-24, -44)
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
	if FX.skin(card, "res://assets/keycard 32.png", Vector2(40, 40)):
		c_lbl.visible = false
	var bob := card.create_tween().set_loops()
	bob.tween_property(card, "position:y", card_pos.y - 5.0, 0.4).set_trans(Tween.TRANS_SINE)
	bob.tween_property(card, "position:y", card_pos.y + 5.0, 0.4).set_trans(Tween.TRANS_SINE)
	FX.trail(card, Color(1.0, 0.95, 0.5, 0.8), 10, 3.0, 0.5, 25.0) # sparkle
	container.add_child(card)

	card.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and not state["keycard_got"]:
			state["keycard_got"] = true
			if is_instance_valid(card): card.queue_free()
			if is_instance_valid(g_vis): g_vis.color = Color(0.2, 0.88, 0.42, 0.9)
			if is_instance_valid(g_lbl): g_lbl.text = "GO!"
			if is_instance_valid(door):
				door.modulate = Color(0.7, 1.0, 0.75)
				FX.burst(container, goal_pos, Color(0.4, 1.0, 0.55), 20, 180.0, 4.0, 0.5)
			FX.pop_text(container, card_pos, "KEYCARD!", Color(1.0, 0.92, 0.4), 16)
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
		_task_card(_spawn_rect_bullet_to(battle, Vector2(start_x, y_lane), Vector2(end_x, y_lane), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28)), "h")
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
		_task_card(blk, "urgent")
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
			_task_card(_spawn_rect_bullet_to(battle, Vector2(-125.0, y_pos), Vector2(sq_sz + 125.0, y_pos), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28)), "h")
		else:
			var x_pos := sq_sz * 0.5
			_flash_warning_lane(battle, Vector2(x_pos, sq_sz * 0.5), Vector2(28.0, sq_sz), warn_t, Color(1.0, 0.82, 0.25))
			await battle.get_tree().create_timer(beat_t).timeout
			if battle.is_turn_ended(): break
			_task_card(_spawn_rect_bullet_to(battle, Vector2(x_pos, -120.0), Vector2(x_pos, sq_sz + 120.0), Vector2(28.0, 44.0), travel_t, Color(0.96, 0.28, 0.28)), "v")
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
		_task_card(_spawn_rect_bullet_to(battle, Vector2(shaft_w + 130.0, y_lane), Vector2(-130.0, y_lane), Vector2(44.0, 22.0), travel_t, Color(0.96, 0.28, 0.28)), "h")
		await battle.get_tree().create_timer(beat_t).timeout

	if not battle.is_turn_ended():
		await battle.get_tree().create_timer(0.65).timeout

static func _run_layoffs(battle: Control, _box: Panel, speed_mult: float, debuffed: bool, is_restructuring: bool) -> void:
	# A curtain of pink slips flutters down over every column except the safe one (green).
	# Restructuring: the box gets cut after each wave, then the slips blow in sideways.
	var waves := (4 if is_restructuring else 3) - (1 if debuffed else 0)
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
		var warn_t := (1.15 if debuffed else 0.95) / speed_mult
		var lane_w: float = (cur_h if horizontal else cur_w) / float(count)
		var lane_len: float = cur_w if horizontal else cur_h
		var rows := 5
		var row_gap: float = 0.11 / speed_mult
		var fall_t: float = (lane_len + 50.0) / ((260.0 if debuffed else 300.0) * speed_mult)
		var from_right := wave % 2 == 1
		for c in range(count):
			var mid: float = (float(c) + 0.5) * lane_w
			var pos := Vector2(cur_w * 0.5, mid) if horizontal else Vector2(mid, cur_h * 0.5)
			var sz := Vector2(cur_w, lane_w - 6.0) if horizontal else Vector2(lane_w - 6.0, cur_h)
			if c == safe: # stays lit until the last slip is gone
				_flash_warning_lane(battle, pos, sz, warn_t + rows * row_gap + fall_t, Color(0.3, 1.0, 0.45))
			else:
				_flash_warning_lane(battle, pos, sz, warn_t, Color(1.0, 0.4, 0.65))
		await battle.get_tree().create_timer(warn_t).timeout
		if battle.is_turn_ended(): break
		if int(battle.get("undo_epoch")) != epoch_before:
			epoch_before = int(battle.get("undo_epoch"))
			cur_w = 420.0
			cur_h = 260.0
			cur_offset_x = 0.0
			continue

		for r in range(rows):
			if battle.is_turn_ended(): break
			for c in range(count):
				if c == safe: continue
				for k in range(3): # three slips per lane per row, jittered
					var along: float = (float(c) + (float(k) + randf_range(0.15, 0.85)) / 3.0) * lane_w
					_spawn_pink_slip(battle, along, horizontal, from_right, cur_w, cur_h, fall_t * randf_range(0.92, 1.08))
			await battle.get_tree().create_timer(row_gap).timeout
		await battle.get_tree().create_timer(fall_t * 0.7).timeout
		if battle.is_turn_ended(): break
		for c in range(count):
			if c == safe: continue
			var mid: float = (float(c) + 0.5) * lane_w
			var stamp_pos := Vector2(cur_w - 40.0 if not from_right else 40.0, mid) if horizontal else Vector2(mid, cur_h - 30.0)
			FX.pop_text(battle.bullet_container, stamp_pos, "FIRED!", Color(1.0, 0.55, 0.75), 18, 16.0, 0.5)
		if is_restructuring and not horizontal and cur_w > 240.0:
			var cut := 64.0
			cur_w -= cut
			cur_offset_x += cut * 0.5 if wave % 2 == 0 else -cut * 0.5
			FX.pop_text(battle.bullet_container, Vector2(cur_w * 0.5, cur_h * 0.5), "RESTRUCTURED!", Color(1.0, 0.6, 0.8), 18)
			await battle.set_dodge_box(Vector2(cur_offset_x, 0.0), Vector2(cur_w, cur_h), 0.24)
		else:
			await battle.get_tree().create_timer(0.15).timeout

# One pink slip (team document sprite, tinted pink) fluttering down (or sideways).
static func _spawn_pink_slip(battle: Control, along: float, horizontal: bool, from_right: bool, bw: float, bh: float, fall_t: float) -> void:
	var start := Vector2(along, -22.0)
	var finish := Vector2(along, bh + 22.0)
	if horizontal:
		start = Vector2(bw + 22.0 if from_right else -22.0, along)
		finish = Vector2(-22.0 if from_right else bw + 22.0, along)
	var slip := _spawn_rect_bullet_to(battle, start, finish, Vector2(16, 20), fall_t, Color(1.0, 0.55, 0.75))
	var spr := FX.skin(slip, "res://assets/sprites/document_%d.png" % (1 + randi() % 2), Vector2(24, 32))
	if spr:
		spr.modulate = Color(1.0, 0.6, 0.8)
		spr.rotation = randf_range(-0.5, 0.5)
		var sw := spr.create_tween().set_loops()
		var half := randf_range(0.16, 0.26)
		sw.tween_property(spr, "rotation", 0.55, half).set_trans(Tween.TRANS_SINE)
		sw.parallel().tween_property(spr, "position:x", 4.0, half).set_trans(Tween.TRANS_SINE)
		sw.tween_property(spr, "rotation", -0.55, half).set_trans(Tween.TRANS_SINE)
		sw.parallel().tween_property(spr, "position:x", -4.0, half).set_trans(Tween.TRANS_SINE)

static func _run_hotel_wifi(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# A "buffering" spinner of dots appears around you, fully inside the box.
	# A few dots are missing: slip out through the gap before the spinner collapses
	# onto the middle. The WiFi signal floats just outside the gap (and follows it as the
	# spinner turns): grab it to fix the connection and cancel the spinner.
	var waves := 2 if debuffed else 3
	var w: float = box.size.x
	var h: float = box.size.y
	var ring_r := 92.0
	var dot := 20.0
	var count := 10
	var gap := 3 if debuffed else 2 # missing dots = the way out
	var wifi_r := ring_r + 34.0
	for wave in range(waves):
		if battle.is_turn_ended(): break
		var margin := ring_r + dot * 0.5 + 4.0
		var soul_box: Vector2 = battle.view_to_box(battle.soul_player.position)
		var center := Vector2(clampf(soul_box.x, margin, w - margin), clampf(soul_box.y, minf(margin, h * 0.5), maxf(h - margin, h * 0.5)))
		var pivot := Node2D.new()
		pivot.position = center
		battle.bullet_container.add_child(pivot)
		_boss_cue(battle, center, "windup")
		# Gap: right where you are if you're near the ring (no cheap spawn hits),
		# otherwise on a side that has room for the WiFi inside the box
		var rel: Vector2 = soul_box - center
		var gap_start := randi() % count
		if absf(rel.length() - ring_r) < dot + 24.0:
			var idx := int(round(fposmod(rel.angle(), TAU) / TAU * count)) % count
			gap_start = (idx - gap / 2 + count) % count
		else:
			var options: Array[int] = []
			for i in range(count):
				var mid := (float(i) + float(gap - 1) * 0.5) / count * TAU
				var p: Vector2 = center + Vector2.from_angle(mid) * wifi_r
				if p.x > 24.0 and p.x < w - 24.0 and p.y > 20.0 and p.y < h - 20.0:
					options.append(i)
			if not options.is_empty():
				gap_start = options[randi() % options.size()]
		var gap_ang: float = (float(gap_start) + float(gap - 1) * 0.5) / count * TAU
		var dots: Array[Area2D] = []
		for i in range(count):
			if (i - gap_start + count) % count < gap: continue
			var ang := (float(i) / count) * TAU
			var d := _create_bullet_area(battle, Vector2.from_angle(ang) * ring_r, Vector2(dot, dot), Color(0.38, 0.78, 1.0), pivot)
			_round_bullet(d, dot * 0.5, Color(0.4, 0.78, 1.0))
			# spinner "tail": dots fade around the ring
			d.modulate.a = lerpf(1.0, 0.45, float((i - gap_start - gap + count) % count) / count)
			d.scale = Vector2(0.1, 0.1)
			d.create_tween().tween_property(d, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			dots.append(d)
		var spin_dir := 1.0 if wave % 2 == 0 else -1.0
		var freeze_t := (2.0 if debuffed else 1.6) / speed_mult
		var spin := pivot.create_tween() # short pause, then the spinner turns
		spin.tween_interval(0.5)
		spin.tween_property(pivot, "rotation", spin_dir * TAU * 0.4, freeze_t + 0.4).as_relative()

		var buf := FX.outlined_label("BUFFERING... 0%", 14, Color(0.65, 0.9, 1.0))
		buf.size = Vector2(170, 20)
		buf.position = Vector2(clampf(center.x - 85.0, 0.0, w - 170.0), -26.0)
		battle.bullet_container.add_child(buf)

		# WiFi pickup: just outside the gap, inside the box
		var state := {"cancelled": false}
		var wifi := Area2D.new()
		wifi.collision_layer = 2
		wifi.collision_mask = 1
		wifi.z_index = 3
		var wc := CollisionShape2D.new()
		var wr := CircleShape2D.new()
		wr.radius = 18.0
		wc.shape = wr
		wifi.add_child(wc)
		var halo := FX.circle(22.0, Color(0.3, 1.0, 0.75, 0.25))
		halo.material = FX.additive()
		wifi.add_child(halo)
		var cloud := FX.sprite("res://assets/sprites/cloud_1.png", Vector2(52, 26))
		if cloud:
			wifi.add_child(cloud)
		else:
			wifi.add_child(FX.circle(13.0, Color(0.3, 1.0, 0.75, 0.9)))
		var wl := FX.outlined_label("WiFi", 12, Color(0.6, 1.0, 0.8))
		wl.size = Vector2(60, 16)
		wl.position = Vector2(-30, -8)
		wifi.add_child(wl)
		var wifi_at := func() -> Vector2:
			var a: float = gap_ang + (pivot.rotation if is_instance_valid(pivot) else 0.0)
			var p: Vector2 = center + Vector2.from_angle(a) * wifi_r
			return Vector2(clampf(p.x, 24.0, w - 24.0), clampf(p.y, 18.0, h - 18.0))
		wifi.position = wifi_at.call()
		wifi.scale = Vector2(0.2, 0.2)
		wifi.create_tween().tween_property(wifi, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		battle.bullet_container.add_child(wifi)
		wifi.body_entered.connect(func(body: Node2D):
			if body == battle.soul_player and not state["cancelled"]:
				state["cancelled"] = true
				if is_instance_valid(pivot):
					for d in dots:
						if is_instance_valid(d):
							FX.burst(battle.bullet_container, pivot.position + d.position.rotated(pivot.rotation), Color(0.5, 0.85, 1.0), 6, 140.0, 4.0, 0.35)
					pivot.queue_free()
				if is_instance_valid(wifi):
					FX.ping(battle.bullet_container, wifi.position, Color(0.4, 1.0, 0.8), 70.0, 0.5, 5.0)
					wifi.queue_free()
				if is_instance_valid(buf):
					buf.text = "SIGNAL FIXED!"
					buf.modulate = Color(0.5, 1.0, 0.7)
		)

		var t := 0.0
		var ping_t := 0.0
		while t < freeze_t and not battle.is_turn_ended() and not state["cancelled"]:
			await battle.get_tree().process_frame
			var dt: float = battle.get_process_delta_time()
			t += dt
			ping_t -= dt
			if is_instance_valid(wifi):
				wifi.position = wifi_at.call()
				if ping_t <= 0.0:
					ping_t = 0.35
					FX.ping(wifi, Vector2.ZERO, Color(0.4, 1.0, 0.8, 0.8), 34.0, 0.5, 3.0)
			if is_instance_valid(buf):
				buf.text = "BUFFERING... %d%%" % mini(int(t / freeze_t * 99.0), 99)
		if is_instance_valid(wifi): wifi.queue_free()
		if battle.is_turn_ended() or state["cancelled"]:
			await battle.get_tree().create_timer(0.5).timeout
			if is_instance_valid(buf): buf.queue_free()
			continue

		# Collapse: every dot rushes into the middle
		if is_instance_valid(buf):
			buf.text = "CONNECTION LOST"
			buf.modulate = Color(1.0, 0.5, 0.5)
		var collapse_t := 0.35 / speed_mult
		for d in dots:
			if is_instance_valid(d):
				d.create_tween().tween_property(d, "position", Vector2.ZERO, collapse_t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await battle.get_tree().create_timer(collapse_t).timeout
		if is_instance_valid(pivot):
			FX.burst(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 18, 200.0, 5.0, 0.4)
			FX.ping(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 60.0, 0.35, 4.0)
		await battle.get_tree().create_timer(0.25).timeout
		if is_instance_valid(pivot): pivot.queue_free()
		if is_instance_valid(buf): buf.queue_free()
		await battle.get_tree().create_timer(0.3).timeout

static func _run_executive_review(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	battle.set_no_box_mode(true)
	var holder := Node2D.new()
	battle.arena_bullets.add_child(holder)

	# Fairness: both beams start side-on to you (90 degrees away) and only switch on after
	# a harmless warm-up where they just blink as thin aim lines, so the first sweep can
	# always be dodged.
	var boss_center: Vector2 = _exec_boss_center(battle, box)
	var base_ang: float = (battle.soul_player.position - boss_center).angle() + PI * 0.5
	var warm_up := 1.25 if debuffed else 1.0
	var beams: Array[Area2D] = []
	var looks: Array[Node2D] = []
	for b in range(2):
		var beam := _create_bullet_area(battle, Vector2.ZERO, Vector2(280.0, 16.0), Color(0.98, 0.32, 0.28, 0.92), holder)
		beam.monitoring = false
		var look := _laser_skin(beam, Vector2(-140, 0), Vector2(140, 0), 14.0, Color(1.0, 0.22, 0.2))
		look.modulate.a = 0.2
		beams.append(beam)
		looks.append(look)

	var buzzwords := ["SYNERGY", "Q4 KPI", "ALIGNMENT", "LAYOFFS", "PIVOT"]
	var elapsed := 0.0
	var next_drop := warm_up + 0.3
	var duration := 6.8 + warm_up
	var drop_gap := 0.95 if debuffed else 0.72
	var live := false

	while elapsed < duration and not battle.is_turn_ended() and is_instance_valid(holder):
		await battle.get_tree().physics_frame
		if not is_instance_valid(holder) or battle.is_turn_ended(): break
		var dt := battle.get_physics_process_delta_time()
		elapsed += dt
		boss_center = _exec_boss_center(battle, box)

		if not live and elapsed >= warm_up:
			live = true
			for k in range(2):
				if is_instance_valid(beams[k]): beams[k].monitoring = true
				if is_instance_valid(looks[k]): looks[k].create_tween().tween_property(looks[k], "modulate:a", 1.0, 0.08)
			if battle.has_method("shake_box"):
				battle.shake_box(4.0, 0.12)
		elif not live:
			for k in range(2): # blinking aim lines while warming up
				if is_instance_valid(looks[k]):
					looks[k].modulate.a = 0.14 + 0.16 * absf(sin(elapsed * 11.0))

		# Beams start 78px outside the boss so a clear Slap Window stays open around him
		var spin_t: float = maxf(elapsed - warm_up, 0.0)
		for b in range(2):
			var ang := base_ang + spin_t * (1.85 if b == 0 else -1.5) * speed_mult + float(b) * PI
			var dir := Vector2.from_angle(ang)
			beams[b].position = boss_center + dir * (78.0 + 140.0)
			beams[b].rotation = ang

		if elapsed >= next_drop:
			next_drop += drop_gap
			var sx := clampf(boss_center.x + randf_range(-210.0, 210.0), 300.0, 850.0)
			# Falling presentation slides (the team's whiteboard chart sprite)
			if randf() < 0.5:
				boss_act(battle, "point")
			var slide := _spawn_rect_bullet_to(battle, Vector2(sx, 80.0), Vector2(sx, 540.0), Vector2(54.0, 34.0), 2.5 / speed_mult, Color(0.95, 0.95, 0.9, 0.95), battle.arena_bullets)
			var board := FX.skin(slide, "res://assets/whiteboard company 32.png", Vector2(64, 64))
			if board:
				board.rotation = randf_range(-0.15, 0.15)
				var wob := board.create_tween().set_loops(6)
				wob.tween_property(board, "rotation", 0.18, 0.2).set_trans(Tween.TRANS_SINE)
				wob.tween_property(board, "rotation", -0.18, 0.2).set_trans(Tween.TRANS_SINE)
			var bl := FX.outlined_label(buzzwords[randi() % buzzwords.size()], 11, Color(1.0, 0.95, 0.6))
			bl.size = Vector2(90, 16)
			bl.position = Vector2(-45, 20)
			slide.add_child(bl)

static func _exec_boss_center(battle: Control, box: Panel) -> Vector2:
	var c: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, -110.0))
	var top_sp = battle.get("enemy_top_sprite")
	if top_sp is TextureRect:
		c = (top_sp as TextureRect).position + (top_sp as TextureRect).size * 0.5
	return c

static func _run_stock_line(battle: Control, box: Panel, speed_mult: float, waves: int) -> void:
	for w in range(waves):
		if battle.is_turn_ended(): break
		var h: float = box.size.y
		var holder := Node2D.new()
		battle.bullet_container.add_child(holder)
		_boss_cue(battle, Vector2(0.0, h * 0.5), "point")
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

		if not is_instance_valid(holder): return
		await battle.get_tree().create_timer(0.6).timeout
		if is_instance_valid(holder):
			holder.queue_free()
		await battle.get_tree().create_timer(0.3).timeout

static func _telegraph_charge(battle: Control, warn_pos: Vector2, warn_size: Vector2, start: Vector2, finish: Vector2, size: Vector2, color: Color, charge_time: float, kind: String = "") -> void:
	await _flash_warning_lane(battle, warn_pos, warn_size, 0.55, color)
	if battle.is_turn_ended(): return
	var beast := _create_bullet_area(battle, start, size, color) # Waits just outside the box
	beast.monitoring = false
	if kind != "":
		_beast_skin(beast, kind, size, finish.x < start.x)
		var dust := FX.trail(beast, Color(color.lightened(0.4), 0.6), 30, 6.0, 0.4, 40.0)
		dust.position = Vector2.ZERO
	_flash_warning_lane(battle, warn_pos, warn_size, 0.45, color)
	await battle.get_tree().create_timer(0.45).timeout
	if battle.is_turn_ended() or not is_instance_valid(beast): return
	beast.monitoring = true
	var tw := beast.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(beast, "position", finish, charge_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(beast.queue_free)
	await battle.get_tree().create_timer(charge_time).timeout

# Bull / bear art: put the team's sprite at any of these paths and it is used automatically
# (draw it facing right; it gets mirrored when it charges to the left). Until then the
# charge stays a plain green (bull) or red (bear) block.
static func _beast_skin(area: Area2D, kind: String, sz: Vector2, moving_left: bool) -> void:
	var paths: Array = BEAST_ART.get(kind, [])
	for path in paths:
		if ResourceLoader.exists(path):
			var spr := FX.skin(area, path, sz * 1.1)
			if spr and moving_left:
				spr.scale.x = -spr.scale.x
			return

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
	# "DEADLINE" front: digital clock + label + embers riding the edge of the wall
	var front := Node2D.new()
	front.z_index = 3
	battle.bullet_container.add_child(front)
	var clock := FX.sprite("res://assets/sprites/digital_clock.png", Vector2(58, 20))
	if clock:
		front.add_child(clock)
	var dl := FX.outlined_label("DEADLINE", 12, Color(1.0, 0.5, 0.5))
	dl.size = Vector2(90, 16)
	dl.position = Vector2(-45, 12)
	front.add_child(dl)
	var embers := CPUParticles2D.new()
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.amount = 30
	embers.lifetime = 0.5
	embers.spread = 180.0
	embers.initial_velocity_min = 10.0
	embers.initial_velocity_max = 50.0
	embers.gravity = Vector2.ZERO
	embers.scale_amount_min = 2.0
	embers.scale_amount_max = 4.0
	embers.color = Color(1.0, 0.35, 0.25, 0.9)
	embers.color_ramp = FX._fade_ramp()
	battle.bullet_container.add_child(embers)
	embers.emitting = false
	zone.tree_exiting.connect(func():
		if is_instance_valid(front): front.queue_free()
		if is_instance_valid(embers): embers.queue_free()
	)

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
		# keep the clock/embers on the wall's moving edge
		var edge_on: bool = reach > 0.0
		if not is_instance_valid(embers) or not is_instance_valid(front):
			pass
		elif wall_dir == "left":
			embers.emitting = edge_on
			front.visible = edge_on
			front.position = Vector2(clampf(reach, 0.0, box.size.x) - 30.0, box.size.y * 0.5)
			embers.position = Vector2(clampf(reach, 0.0, box.size.x), box.size.y * 0.5)
			embers.emission_rect_extents = Vector2(3, box.size.y * 0.5)
		elif wall_dir == "right":
			embers.emitting = edge_on
			front.visible = edge_on
			front.position = Vector2(box.size.x - clampf(reach, 0.0, box.size.x) + 30.0, box.size.y * 0.5)
			embers.position = Vector2(box.size.x - clampf(reach, 0.0, box.size.x), box.size.y * 0.5)
			embers.emission_rect_extents = Vector2(3, box.size.y * 0.5)
		else:
			embers.emitting = edge_on
			front.visible = edge_on
			front.position = Vector2(box.size.x * 0.5, box.size.y - clampf(reach, 0.0, box.size.y) + 14.0)
			embers.position = Vector2(box.size.x * 0.5, box.size.y - clampf(reach, 0.0, box.size.y))
			embers.emission_rect_extents = Vector2(box.size.x * 0.5, 3)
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
		var coin := FX.skin(orb, "res://assets/Bitcoin 32.png", Vector2(24, 24))
		if coin: # coin spins
			var spin := coin.create_tween().set_loops()
			spin.tween_property(coin, "scale:x", -coin.scale.x, 0.25)
			spin.tween_property(coin, "scale:x", coin.scale.x, 0.25)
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

# ==============================================================================
# BOSS ACTING (Deltarune-style): the boss sprite reacts to its own attacks and a
# little glowing "cast" flies from the boss to where the attack lands.
# Works in BossBattle and MoveTester (both have enemy_top_sprite + base_enemy_top_pos).
# ==============================================================================
static func _boss_sprite(battle: Control) -> TextureRect:
	var s = battle.get("enemy_top_sprite")
	if s is TextureRect and (s as TextureRect).visible and (s as TextureRect).texture != null:
		return s
	return null

static func _boss_color(battle: Control) -> Color:
	var data = battle.get("enemy_data")
	var style: String = str(data.get("personality_style", "default")) if data is Dictionary else "default"
	match style:
		"guard": return Color(1.0, 0.85, 0.3)
		"intern": return Color(1.0, 0.75, 0.5)
		"finance": return Color(0.35, 1.0, 0.55)
		"manager": return Color(1.0, 0.35, 0.4)
		"ceo": return Color(0.4, 0.75, 1.0)
	return Color(0.6, 0.9, 1.0)

# kind: "windup" (crouch + glow), "throw", "lunge", "slam", "point", "taunt" (little hops)
static func boss_act(battle: Control, kind: String, dur: float = 0.3) -> void:
	var spr := _boss_sprite(battle)
	if spr == null or not (battle.get("base_enemy_top_pos") is Vector2):
		return
	var old = spr.get_meta("act_tw", null)
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
		battle.set("base_enemy_top_pos", spr.get_meta("act_home"))
	var home: Vector2 = battle.get("base_enemy_top_pos")
	spr.set_meta("act_home", home)
	spr.pivot_offset = Vector2(spr.size.x * 0.5, spr.size.y) # squash from the feet
	spr.scale = Vector2.ONE
	spr.rotation = 0.0
	var move := func(v: Vector2):
		battle.set("base_enemy_top_pos", home + v)
	var tw := spr.create_tween()
	spr.set_meta("act_tw", tw)
	match kind:
		"windup":
			tw.tween_property(spr, "scale", Vector2(1.1, 0.88), dur * 0.5).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(spr, "modulate", Color(1.5, 1.25, 1.25), dur * 0.5)
			tw.tween_property(spr, "scale", Vector2(0.93, 1.12), 0.07)
			tw.tween_property(spr, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "modulate", Color.WHITE, 0.14)
		"throw":
			tw.tween_property(spr, "rotation", -0.12, 0.1).set_trans(Tween.TRANS_SINE)
			tw.tween_property(spr, "rotation", 0.16, 0.07)
			tw.parallel().tween_property(spr, "scale", Vector2(1.06, 0.94), 0.07)
			tw.tween_property(spr, "rotation", 0.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", Vector2.ONE, 0.2)
		"lunge":
			tw.tween_method(move, Vector2.ZERO, Vector2(0, -8), 0.08)
			tw.tween_method(move, Vector2(0, -8), Vector2(0, 28), 0.08).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(spr, "scale", Vector2(0.92, 1.12), 0.08)
			tw.tween_method(move, Vector2(0, 28), Vector2.ZERO, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", Vector2.ONE, 0.25)
		"slam":
			tw.tween_method(move, Vector2.ZERO, Vector2(0, -24), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(spr, "scale", Vector2(0.94, 1.08), 0.12)
			tw.tween_method(move, Vector2(0, -24), Vector2(0, 6), 0.07).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(spr, "scale", Vector2(1.16, 0.84), 0.07)
			tw.tween_callback(func():
				if battle.has_method("shake_box"):
					battle.shake_box(3.0, 0.1)
			)
			tw.tween_method(move, Vector2(0, 6), Vector2.ZERO, 0.18)
			tw.parallel().tween_property(spr, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"point":
			tw.tween_property(spr, "rotation", 0.07, 0.08)
			tw.parallel().tween_method(move, Vector2.ZERO, Vector2(0, 10), 0.08)
			tw.parallel().tween_property(spr, "modulate", Color(1.3, 1.3, 1.3), 0.08)
			tw.tween_interval(dur * 0.5)
			tw.tween_property(spr, "rotation", 0.0, 0.16)
			tw.parallel().tween_method(move, Vector2(0, 10), Vector2.ZERO, 0.16)
			tw.parallel().tween_property(spr, "modulate", Color.WHITE, 0.16)
		_: # "taunt"
			tw.tween_method(move, Vector2.ZERO, Vector2(0, -14), 0.09).set_ease(Tween.EASE_OUT)
			tw.tween_method(move, Vector2(0, -14), Vector2.ZERO, 0.09).set_ease(Tween.EASE_IN)
			tw.tween_method(move, Vector2.ZERO, Vector2(0, -8), 0.07).set_ease(Tween.EASE_OUT)
			tw.tween_method(move, Vector2(0, -8), Vector2.ZERO, 0.07).set_ease(Tween.EASE_IN)

# The boss gestures and a glowing cast flies from the boss to `target` (box coords).
# Gestures are throttled so several warnings at once only make one gesture.
static func _boss_cue(battle: Control, target: Vector2, kind: String = "point", tint: Color = Color(-1, 0, 0)) -> void:
	var spr := _boss_sprite(battle)
	if spr == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(battle.get_meta("boss_act_ms", -100000)) > 260:
		battle.set_meta("boss_act_ms", now)
		boss_act(battle, kind)
	var from: Vector2 = battle.view_to_box(spr.position + Vector2(spr.size.x * 0.5, spr.size.y * 0.42))
	var col: Color = _boss_color(battle) if tint.r < 0.0 else _boss_color(battle).lerp(tint, 0.5)
	_comet(battle.bullet_container, from, target, col)

static func _comet(parent: Node2D, from: Vector2, to: Vector2, color: Color) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var c := Node2D.new()
	c.position = from
	c.z_index = 5
	var glow := FX.circle(13.0, Color(color.r, color.g, color.b, 0.35))
	glow.material = FX.additive()
	c.add_child(glow)
	var head := FX.circle(5.0, Color(1, 1, 1, 0.95), 12)
	head.material = FX.additive()
	c.add_child(head)
	FX.trail(c, Color(color.r, color.g, color.b, 0.85), 28, 4.5, 0.28, 10.0)
	parent.add_child(c)
	var mid: Vector2 = (from + to) * 0.5 + Vector2(randf_range(-70.0, 70.0), -30.0)
	var tw := c.create_tween()
	tw.tween_method(func(t: float):
		c.position = from.lerp(mid, t).lerp(mid.lerp(to, t), t)
	, 0.0, 1.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func():
		FX.burst(parent, to, color, 8, 120.0, 3.0, 0.25)
		FX.ping(parent, to, color, 22.0, 0.3, 2.0)
	)
	tw.tween_callback(c.queue_free)

# ==============================================================================
# VISUAL SKINS (team sprites + code effects, see BossFX.gd)
# ==============================================================================
static func _circle(radius: float, color: Color) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(18):
		pts.append(Vector2.from_angle(k * TAU / 18.0) * radius)
	poly.polygon = pts
	poly.color = color
	return poly

# Replaces a bullet's block with a glowing laser line (hitbox unchanged).
# Replaces a bullet's block with a glowing laser (hitbox unchanged).
# life > 0: the laser snaps on, shimmers and fades out by itself after `life` seconds.
static func _laser_skin(area: Area2D, a: Vector2, b: Vector2, width: float, color: Color = Color(1.0, 0.15, 0.2, 0.95), life: float = -1.0, flare: bool = true) -> Node2D:
	for child in area.get_children():
		if child is ColorRect:
			child.visible = false
	return FX.laser(area, a, b, color, width, life, flare)

# Random office junk from the team's sprite pack (falling_objects).
static func _office_item_skin(area: Area2D) -> void:
	var items := ["res://assets/sprites/keyboard.png", "res://assets/sprites/mouse.png", "res://assets/sprites/coffee_mug.png", "res://assets/sprites/document_1.png", "res://assets/Coffee 32.png", "res://assets/Bitcoin 32.png"]
	var spr := FX.skin(area, items[randi() % items.size()], Vector2(28, 28))
	if spr:
		var tw := spr.create_tween().set_loops()
		tw.tween_property(spr, "rotation", TAU, 1.2).as_relative()

# Round bullet: swaps the square block + hitbox for a glowing circle.
static func _round_bullet(area: Area2D, radius: float, color: Color) -> void:
	for child in area.get_children():
		if child is ColorRect:
			child.visible = false
		elif child is CollisionShape2D:
			var cs := CircleShape2D.new()
			cs.radius = radius * 0.9
			(child as CollisionShape2D).shape = cs
	var glow := FX.circle(radius * 1.9, Color(color.r, color.g, color.b, 0.22))
	glow.material = FX.additive()
	area.add_child(glow)
	area.add_child(FX.circle(radius + 2.0, color.lightened(0.6)))
	area.add_child(FX.circle(radius, color))
	var shine := FX.circle(radius * 0.35, Color(1, 1, 1, 0.75), 10)
	shine.position = Vector2(-radius * 0.35, -radius * 0.35)
	area.add_child(shine)

static func _task_card(area: Area2D, kind: String) -> Area2D:
	if not is_instance_valid(area):
		return area
	match kind:
		"h":
			var notes := ["res://assets/sprites/sticky_note_yellow.png", "res://assets/sprites/sticky_note_green.png"]
			if FX.skin(area, notes[randi() % notes.size()], Vector2(48, 26), "stretch"):
				var words := ["+1 TASK", "ALSO THIS", "QUICK FIX", "ASAP", "v2 FINAL"]
				var t := FX.outlined_label(words[randi() % words.size()], 10)
				t.size = Vector2(56, 16)
				t.position = Vector2(-28, -10)
				area.add_child(t)
		"v":
			FX.skin(area, "res://assets/sprites/binder_blue.png", Vector2(44, 28), "stretch", PI * 0.5)
		"urgent":
			FX.skin(area, "res://assets/sprites/sticky_note_red.png", Vector2(56, 36), "stretch")
			var u := FX.outlined_label("URGENT", 11, Color(1.0, 0.9, 0.9))
			u.size = Vector2(56, 16)
			u.position = Vector2(-28, -10)
			area.add_child(u)
			FX.trail(area, Color(1.0, 0.4, 0.4, 0.5), 12, 4.0, 0.25, 10.0)
	return area

# Spreadsheet-cell look for spreadsheet_rain: white cell, error text.
static func _spreadsheet_cell(area: Area2D, sz: Vector2) -> void:
	for child in area.get_children():
		if child is ColorRect:
			child.color = Color(0.97, 0.97, 0.95)
	var errs := ["#REF!", "#DIV/0!", "#N/A", "#VALUE!", "#NAME?"]
	var t := Label.new()
	t.text = errs[randi() % errs.size()]
	t.add_theme_font_size_override("font_size", 10)
	t.modulate = Color(0.85, 0.1, 0.12)
	t.size = sz
	t.position = -sz * 0.5
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	area.add_child(t)

# Wall-slam spikes become a stack of binders shooting out of the wall.
static func _binder_stack(area: Area2D, sz: Vector2) -> void:
	var paths := ["res://assets/sprites/binder_red.png", "res://assets/sprites/binder_blue.png", "res://assets/sprites/binder_green.png"]
	var cell := Vector2(33, 24)
	var nx: int = maxi(int(sz.x / cell.x), 1)
	var ny: int = maxi(int(sz.y / cell.y), 1)
	var placed := 0
	for ix in range(nx):
		for iy in range(ny):
			var spr := FX.sprite(paths[(ix + iy) % paths.size()], cell, "stretch")
			if spr == null:
				return
			spr.position = Vector2(-sz.x * 0.5 + (ix + 0.5) * sz.x / nx, -sz.y * 0.5 + (iy + 0.5) * sz.y / ny)
			area.add_child(spr)
			placed += 1
	if placed > 0:
		for child in area.get_children():
			if child is ColorRect:
				child.modulate.a = 0.45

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
	FX.style_block(visual, color) # outline + highlight + spawn pop (visual only, hitbox unchanged)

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
# A coffee order: ONE big cup (the team's assets/Coffee 32.png at 3x) with the order
# shouted above it. The hitbox is a bit smaller than the cup. Falls back to a brown block.
static func _spawn_coffee_order(battle: Control, start_pos: Vector2, end_pos: Vector2, duration: float, order_text: String) -> void:
	var holder := Node2D.new()
	holder.position = start_pos
	battle.bullet_container.add_child(holder)
	var cup := _create_bullet_area(battle, Vector2.ZERO, Vector2(42, 50), Color(0.42, 0.27, 0.16), holder)
	var spr := FX.skin(cup, "res://assets/Coffee 32.png", Vector2(96, 96))
	if spr:
		spr.position = Vector2(6.0, -6.0) # the cup isn't centred in its 32x32 canvas
	var bob := cup.create_tween().set_loops(10) # the cup sloshes as it flies
	bob.tween_property(cup, "rotation", 0.13, 0.15).set_trans(Tween.TRANS_SINE)
	bob.tween_property(cup, "rotation", -0.13, 0.15).set_trans(Tween.TRANS_SINE)
	var lbl := FX.outlined_label(order_text, 12, Color(1.0, 0.92, 0.75))
	lbl.size = Vector2(120, 16)
	lbl.position = Vector2(-60, -48)
	holder.add_child(lbl)
	var drips := FX.trail(holder, Color(0.55, 0.34, 0.18, 0.85), 26, 5.0, 0.5, 18.0) # spilled coffee
	drips.gravity = Vector2(0, 220)
	drips.position = Vector2(0, 22)
	var steam := FX.trail(holder, Color(1, 1, 1, 0.35), 14, 6.0, 0.6, 12.0)
	steam.gravity = Vector2(0, -60)
	steam.position = Vector2(0, -34)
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
	if not (tint.g > tint.r + 0.3): # green = safe zone, no cast
		_boss_cue(battle, pos, "point", tint)
	# Warning zone: soft fill + bright border, pulses, then blinks fast just before the hit.
	var warn := ColorRect.new()
	warn.size = box_size
	warn.position = pos - box_size * 0.5
	warn.color = Color(tint.r, tint.g, tint.b, 0.12)
	warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := ReferenceRect.new()
	border.editor_only = false
	border.border_color = Color(tint.r, tint.g, tint.b, 0.85)
	border.border_width = 2.0
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	warn.add_child(border)
	if box_size.x >= 34.0 and box_size.y >= 30.0:
		var mark := FX.outlined_label("!", 18, Color(tint.r, tint.g, tint.b))
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		warn.add_child(mark)
	battle.bullet_container.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "color:a", 0.38, duration * 0.55).set_trans(Tween.TRANS_SINE)
	var blink: float = duration * 0.45 / 4.0
	for i in range(2):
		tw.tween_property(warn, "modulate:a", 0.35, blink)
		tw.tween_property(warn, "modulate:a", 1.0, blink)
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
	var vertical := box_size.y >= box_size.x
	var part := FX.sprite("res://assets/sprites/partition_divider.png", box_size if vertical else Vector2(box_size.y, box_size.x), "stretch")
	if part: # office partition walls (they block you, they don't hurt)
		if not vertical:
			part.rotation = PI * 0.5
		vis.visible = false
		wall.add_child(part)
	container.add_child(wall)
