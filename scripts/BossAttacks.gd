
# res://scripts/BossAttacks.gd
# Pattern builders for BossBattle.gd. Keeps all 28+ bullet/maze/shrink patterns modular.
extends RefCounted

const TextStylizer = preload("res://scripts/TextStylizer.gd")
const BossPresentation = preload("res://scripts/BossPresentation.gd")
const BATON_TEX: Texture2D = preload("res://assets/Baton 16.png")
const FX = preload("res://scripts/BossFX.gd")
# Bull / bear sprites: the first file that exists is used (see _beast_skin).
const BEAST_ART := {
	"bull": ["res://assets/bull.png"],
	"bear": ["res://assets/bear.png"],
}

# Attack coroutines can resume after the battle scene is gone (Game Over / win scene change).
static func _dead(battle) -> bool:
	return not is_instance_valid(battle) or battle.is_turn_ended()

static var _last_alert_ms: int = 0

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _wait(dur: float) -> Signal:
	return _tree().create_timer(dur, false).timeout

static func run_pattern(battle: Control, pattern: String, debuffed: bool, custom_speed_mult: float = -1.0) -> void:
	var box: Panel = battle.dodge_box
	var container: Node2D = battle.bullet_container
	var speed_mult: float = custom_speed_mult if custom_speed_mult > 0.0 else (0.80 if debuffed else 1.0)
	boss_act(battle, "taunt")

	match pattern:
		"janitor_wipe":
			await _run_janitor_wipe(battle, box)
			if _dead(battle): return

		"tutorial_cone":
			await _run_tutorial_cone(battle, box, speed_mult, debuffed)

		"flashlight_sweep":
			await _run_flashlight_sweep(battle, box, speed_mult, debuffed)

		"spinning_baton":
			await _run_spinning_baton(battle, box, speed_mult)
			if _dead(battle): return

		"baton_sweep":
			for i in range(3):
				await _baton_sweep_pass(battle, box, speed_mult, i % 2 == 0)
				if _dead(battle): return

		"coffee_orders", "rush_orders":
			var rush_mode := pattern == "rush_orders"
			var orders := ["ICED LATTE!", "NO FOAM!", "EXTRA HOT!", "DECAF!", "2x VANILLA!"]
			var lane_h: float = box.size.y / 4.0
			var waves := 4 if rush_mode else 5
			for i in range(waves):
				if _dead(battle): break
				var lanes := [0, 1, 2, 3]
				lanes.shuffle()
				var count := 1 if (i < 2 or debuffed) else 2 # Rush hour after the 2nd order
				for n in range(count):
					_flash_warning_lane(battle, Vector2(box.size.x * 0.5, (lanes[n] + 0.5) * lane_h), Vector2(box.size.x, lane_h - 8.0), 0.55)
				await _wait(0.6)
				if _dead(battle): break
				for n in range(count):
					var y_pos: float = (lanes[n] + 0.5) * lane_h
					var from_left := (i + n) % 2 == 1
					var start_x: float = -80.0 if from_left else box.size.x + 80.0
					var end_x: float = box.size.x + 80.0 if from_left else -80.0
					_spawn_coffee_order(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), 2.0 / speed_mult, orders[(i + n) % orders.size()], lane_h)
				FX.sfx("res://assets/audio/sfx/Manager_Coffee-attacks.wav", -5.0)
				if rush_mode and (i == 1 or i == 3):
					var is_cyan := i == 1
					var sweep_dur := 1.55 / speed_mult
					var col := Color(0.18, 0.90, 1.0, 0.86) if is_cyan else Color(1.0, 0.56, 0.14, 0.86)
					var sx := -22.0 if is_cyan else box.size.x + 22.0
					var ex := box.size.x + 22.0 if is_cyan else -22.0
					var bar := _create_bullet_area(battle, Vector2(sx, box.size.y * 0.5), Vector2(32.0, box.size.y), col)
					bar.set_meta("color_mode", "cyan" if is_cyan else "orange")
					if battle.has_method("register_color_bullet"):
						battle.register_color_bullet(bar)
					var clbl := FX.outlined_label("ON HOLD! FREEZE" if is_cyan else "STAND-UP! MOVE!", 11, col.lightened(0.45))
					clbl.position = Vector2(-50, -10)
					bar.add_child(clbl)
					await _telegraph_and_sweep(battle, bar, Vector2(ex, box.size.y * 0.5), sweep_dur)
					if _dead(battle): return
				await _wait((1.05 if rush_mode else 0.8) / speed_mult)
			if _dead(battle): return
			await _wait(1.4 / speed_mult)

		"paper_jam", "paper_pile":
			await _run_paper_printer(battle, box, speed_mult, pattern == "paper_pile", debuffed)
			if _dead(battle): return

		"blame_game":
			await _run_blame_game(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"audit_blasters", "insider_trading":
			await _run_audit_blasters(battle, box, speed_mult, debuffed, pattern == "insider_trading")

		"wall_slam", "margin_call":
			await _run_wall_slam(battle, box, speed_mult, debuffed, pattern == "margin_call")
			if _dead(battle): return

		"audit_waves":
			await _run_audit_waves(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"candlestick_waves":
			await _run_candlestick_waves(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"stock_line", "market_crash":
			await _run_stock_line(battle, box, speed_mult, 2, true, pattern == "market_crash")
			if _dead(battle): return

		"bear_and_bull":
			var order: Array = [
				["bull", "bull", "bear", "bull"],
				["bear", "bull", "bear", "bear"],
				["bull", "bear", "bear", "bull"],
			].pick_random()
			for kind: String in order:
				if _dead(battle): break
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
				if _dead(battle): return
				await _wait(0.22 / speed_mult)
				if _dead(battle): return

		"spreadsheet_rain":
			await _run_spreadsheet_rain(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"micromanage_shrink", "calendar_blocks":
			var is_calendar := pattern == "calendar_blocks"
			FX.sfx("res://assets/audio/sfx/Manager_Shelf-attack.wav", -5.0)
			var cal_labels := ["15m SYNC", "1-on-1", "OVERBOOKED", "QUICK CHECK", "KPI ALIGN", "SYNC!"]
			var base_sz := Vector2(420, 260) * (0.82 if debuffed else 0.68)
			var small_sz := Vector2(420, 260) * (0.74 if debuffed else 0.56)
			var offsets := [Vector2(-105, -24), Vector2(105, 22), Vector2(-90, 26), Vector2(95, -22)]
			var cur_sz := base_sz
			battle.set_dodge_box(offsets[0], cur_sz, 0.3)
			await _wait(0.3)
			if _dead(battle): return
			var checks := (4 if debuffed else 5) if is_calendar else 6
			for i in range(checks):
				if i == 3:
					cur_sz = small_sz
				battle.set_dodge_box(offsets[i % offsets.size()], cur_sz, 0.28)
				await _wait(0.28)
				if _dead(battle): return
				var aim := Node2D.new()
				container.add_child(aim)
				var b_lbl: String = cal_labels[i % cal_labels.size()] if is_calendar else ""
				await _micromanage_strike(battle, aim, i, debuffed, speed_mult, b_lbl)
				if is_instance_valid(aim): aim.queue_free()
				if _dead(battle): return
				await _wait(0.42 / speed_mult)
				if _dead(battle): return
			await _wait(0.8 / speed_mult)
			if _dead(battle): return

		"scope_creep":
			await _run_scope_creep(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"corner_push", "double_booked":
			var labeled_blocks := pattern == "double_booked"
			var target_sz := Vector2(420, 260) * (0.86 if debuffed else 0.75)
			await battle.set_dodge_box_size(target_sz, 0.3)
			if _dead(battle) or not is_instance_valid(box): return
			var w := box.size.x
			var h := box.size.y
			var bar_sz := Vector2(w * 0.47, h * 0.47)
			var gap_half := 48.0 if debuffed else 40.0
			var pockets: Array[Vector2] = [Vector2(-38.0, -22.0), Vector2(38.0, 22.0), Vector2(-30.0, 24.0)]
			var block_tags := ["SYNC", "RETRO", "1-on-1", "ALIGN"]
			var waves := (2 if debuffed else 3) if labeled_blocks else 2
			var push_dur := 1.22 / speed_mult
			for wave_idx in range(waves):
				if _dead(battle): break
				var pc: Vector2 = Vector2(w * 0.5, h * 0.5) + pockets[wave_idx % pockets.size()]
				if labeled_blocks:
					var slot_lbl := FX.outlined_label("FREE SLOT", 11, Color(0.35, 1.0, 0.55))
					slot_lbl.position = pc + Vector2(-34, -10)
					battle.bullet_container.add_child(slot_lbl)
					_free_after(slot_lbl, push_dur + 0.3)
				_flash_warning_lane(battle, pc, Vector2(gap_half * 2.0, gap_half * 2.0), 0.35, Color(0.25, 0.95, 0.45))
				var corners := [
					[Vector2(-bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
					[Vector2(w + bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
					[Vector2(-bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
					[Vector2(w + bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
				]
				for c_idx in range(corners.size()):
					var c: Array = corners[c_idx]
					var b := _create_bullet_area(battle, c[0] as Vector2, bar_sz, Color(0.95, 0.25, 0.25, 0.9))
					_binder_stack(b, bar_sz)
					if labeled_blocks:
						var cl := FX.outlined_label(block_tags[c_idx], 13, Color(1.0, 0.94, 0.72))
						cl.position = -bar_sz * 0.5
						cl.size = bar_sz
						cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
						cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
						b.add_child(cl)
					var tw := b.create_tween()
					tw.tween_property(b, "position", c[1] as Vector2, push_dur)
					tw.tween_interval(0.32)
					tw.tween_callback(b.queue_free)
				await _wait(push_dur + 0.45)
			if _dead(battle): return
			if labeled_blocks:
				FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)

		"office_maze":
			await _run_office_maze(battle, box, container, speed_mult, debuffed)
			if _dead(battle): return

		"round_of_layoffs":
			await _run_layoffs(battle, box, speed_mult, debuffed)

		"restructuring", "screen_share_crop":
			await _run_restructuring(battle, box, speed_mult, debuffed, pattern == "screen_share_crop")
			if _dead(battle): return

		"mute_all":
			await _run_mute_all(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"cursor_drag":
			await _run_cursor_drag(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"hotel_wifi":
			await _run_hotel_wifi(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"ceo_synergy":
			# Pinwheel: orbs skim past an "eye" instead of all meeting on one point
			var center: Vector2 = box.size * 0.5
			var offsets := [Vector2(-80, 0), Vector2(80, 20), Vector2(0, -25)]
			offsets.shuffle()
			for wave in range(3):
				if _dead(battle): break
				var eye: Vector2 = center + offsets[wave]
				_flash_warning_lane(battle, eye, Vector2(52, 52), 1.0, Color(0.3, 1.0, 0.5))
				await _wait(1.0)
				if _dead(battle): break
				var count := 6 if debuffed else 8
				var dur: float = 2.4 / speed_mult
				for i in range(count):
					var dir := Vector2.from_angle((float(i) / count) * TAU + wave * 0.4)
					var side := dir.orthogonal() * 70.0 # Miss distance: raise = easier
					var coin_b := _spawn_rect_bullet_to(battle, eye + side + dir * 260.0, eye + side - dir * 260.0, Vector2(22, 22), dur, Color(0.35, 0.72, 1.0))
					if FX.skin(coin_b, "res://assets/Bitcoin 32.png", Vector2(26, 26)) == null:
						_round_bullet(coin_b, 11.0, Color(0.35, 0.72, 1.0))
				await _wait(dur * 0.85)

		"stock_shrink":
			await _run_stock_shrink(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"infinity":
			await _run_infinity(battle, box, 0.25 if randf() < 0.5 else 0.75, speed_mult)

		"infinity_top":
			await _run_infinity(battle, box, 0.25, speed_mult, true)
			if _dead(battle): return

		"infinity_bottom":
			await _run_infinity(battle, box, 0.75, speed_mult, true)
			if _dead(battle): return

		"double_infinity":
			await _run_double_infinity(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"executive_review":
			await _run_executive_review(battle, box, speed_mult, debuffed)
			if _dead(battle): return

		"falling_objects":
			for i in range(10):
				if _dead(battle): break
				var x_pos := randf_range(20.0, box.size.x - 20.0)
				_boss_cue(battle, Vector2(x_pos, -10), "throw")
				var item := _spawn_rect_bullet(battle, Vector2(x_pos, -10), Vector2(0, 190 * speed_mult), Vector2(18, 18), 2.0, Color(1.0, 0.35, 0.35))
				_office_item_skin(item)
				await _wait(0.55 / maxf(speed_mult, 0.1))

		_: # "horizontal_wave" default
			for i in range(8):
				if _dead(battle): break
				var y_pos := randf_range(20.0, box.size.y - 20.0)
				var from_left := i % 2 == 0
				var start_x := -10.0 if from_left else box.size.x + 10.0
				var vel_x := (180.0 if from_left else -180.0) * speed_mult
				_boss_cue(battle, Vector2(start_x, y_pos), "throw")
				var life := (box.size.x + 40.0) / maxf(absf(vel_x), 1.0)
				var note := _spawn_rect_bullet(battle, Vector2(start_x, y_pos), Vector2(vel_x, 0), Vector2(24, 14), life, Color(1.0, 0.35, 0.35))
				FX.skin(note, ["res://assets/sprites/sticky_note_yellow.png", "res://assets/sprites/sticky_note_red.png", "res://assets/sprites/sticky_note_green.png"][i % 3], Vector2(28, 18), "stretch")
				await _wait(0.65 / maxf(speed_mult, 0.1))

# ==============================================================================
# HELPERS & NEW REWORKED PATTERNS
# ==============================================================================
static func _micromanage_strike(battle: Control, aim: Node2D, index: int, debuffed: bool, speed_mult: float, block_label: String = "") -> void:
	var box_size: Vector2 = battle.dodge_box.size
	var horizontal := index % 2 == 0
	var lane_sz := Vector2(box_size.x, 34.0) if horizontal else Vector2(34.0, box_size.y)
	var half_lane := lane_sz * 0.5
	var tint := Color(1.0, 0.3, 0.35)
	var dot := FX.circle(9.0, Color(1.0, 0.12, 0.18))
	dot.add_child(FX.circle(15.0, Color(1.0, 0.16, 0.2, 0.25)))
	dot.modulate.a = 0.65
	dot.z_index = 7 # Keep the pointer visible over the soul.
	dot.position = battle.view_to_box(battle.soul_player.position)
	aim.add_child(dot)

	var outline := Node2D.new()
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(lane_sz.x, 0), lane_sz, Vector2(0, lane_sz.y)])
	outline.draw.connect(func():
		for edge in range(corners.size()):
			outline.draw_dashed_line(corners[edge], corners[(edge + 1) % corners.size()], Color(tint, 0.45), 1.0, 6.0)
	)
	aim.add_child(outline)
	outline.position = dot.position.clamp(half_lane, box_size - half_lane) - half_lane
	var track_left := 0.6 / speed_mult
	while track_left > 0.0:
		await _tree().process_frame
		if _dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
		var dt := minf(battle.get_process_delta_time(), track_left)
		var soul_pos: Vector2 = battle.view_to_box(battle.soul_player.position)
		dot.position = dot.position.lerp(soul_pos, 1.0 - exp(-10.0 * speed_mult * dt))
		outline.position = dot.position.clamp(half_lane, box_size - half_lane) - half_lane
		track_left -= dt
	outline.hide()

	var can_override := index == 2 or (index == 5 and not debuffed)
	var lane_pos := Vector2.ZERO
	for lock_index in range(2 if can_override else 1):
		var change_target := can_override and lock_index == 0
		# Give the first click a beat before the Manager takes it back.
		var warning_time := (0.1 if change_target else 0.45) / speed_mult
		lane_pos = dot.position.clamp(half_lane, box_size - half_lane)
		boss_act(battle, "point")
		dot.modulate.a = 1.0
		dot.create_tween().tween_property(dot, "scale", Vector2.ONE * 0.65, 0.08 / speed_mult)
		FX.ping(aim, dot.position, tint, 26.0, warning_time, 3.0)
		FX.pop_text(aim, dot.position + Vector2(0, -21), block_label if block_label != "" else "LOCKED", tint.lightened(0.5), 12, 8.0, warning_time * 0.5)
		await _flash_warning_lane(battle, lane_pos, lane_sz, warning_time, tint)
		if _dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
		if change_target:
			boss_act(battle, "windup")
			FX.pop_text(battle.bullet_container, Vector2(box_size.x * 0.5, -24), "Actually... THIS one.", tint.lightened(0.5), 16, 12.0, 0.6 / speed_mult)
			var new_target: Vector2 = battle.view_to_box(battle.soul_player.position)
			var jump_time := 0.15 / speed_mult
			dot.modulate.a = 0.65
			var jump := dot.create_tween().set_parallel(true)
			jump.tween_property(dot, "position", new_target, jump_time).set_trans(Tween.TRANS_SINE)
			jump.tween_property(dot, "scale", Vector2.ONE, jump_time)
			await _wait(jump_time)
			if _dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
			dot.position = new_target

	var strike := _create_bullet_area(battle, lane_pos, lane_sz, Color(1.0, 0.35, 0.35))
	var half_len: float = half_lane.x if horizontal else half_lane.y
	var la := Vector2(-half_len, 0) if horizontal else Vector2(0, -half_len)
	_laser_skin(strike, la, -la, 28.0, Color(1.0, 0.12, 0.18), 0.25)
	if block_label != "":
		var bl := FX.outlined_label(block_label, 12, Color(1.0, 0.94, 0.6))
		bl.position = -lane_sz * 0.5
		bl.size = lane_sz
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		strike.add_child(bl)
	FX.burst(battle.bullet_container, lane_pos + la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
	FX.burst(battle.bullet_container, lane_pos - la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
	_free_after(strike, 0.25)

static func _run_spinning_baton(battle: Control, box: Panel, speed_mult: float) -> void:
	var start := Vector2(-60.0, box.size.y * 0.38)
	var turn := Vector2(box.size.x + 60.0, start.y)
	var baton_size := Vector2(120, 20)
	var flight := 2.2 / speed_mult
	var pause := 0.35 / speed_mult
	_boss_cue(battle, start, "throw")
	var baton := _create_bullet_area(battle, start, baton_size, Color(0.75, 0.8, 0.88))
	_skin_bullet_as_baton(baton, baton_size)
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
		await _tree().physics_frame
		if _dead(battle): return

static func _baton_sweep_pass(battle: Control, box: Panel, speed_mult: float, from_left: bool) -> void:
	var aim := Node2D.new()
	var lane := Rect2(0.0, -9.0, box.size.x, 18.0)
	var gold := Color(1.0, 0.83, 0.3)
	aim.draw.connect(func():
		for y: float in [lane.position.y, lane.end.y]:
			aim.draw_dashed_line(Vector2(0, y), Vector2(lane.size.x, y), gold, 1.0, 7.0)
	)
	battle.bullet_container.add_child(aim)
	boss_act(battle, "point")
	var track_left := 0.5 / speed_mult
	aim.position.y = battle.view_to_box(battle.soul_player.position).y
	while track_left > 0.0:
		await _tree().physics_frame
		if _dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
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
	_boss_cue(battle, lock.position + edge, "throw", red)
	await _wait(0.35 / speed_mult)
	if _dead(battle) or not is_instance_valid(lock) or lock.is_queued_for_deletion(): return
	lock.queue_free()
	var start := Vector2(-55.0 if from_left else box.size.x + 55.0, y_pos)
	var finish := Vector2(box.size.x - start.x, y_pos)
	var baton_size := Vector2(104, 18)
	var baton := _spawn_rect_bullet_to(battle, start, finish, baton_size, 0.75 / speed_mult, red)
	_skin_bullet_as_baton(baton, baton_size, not from_left)
	FX.trail(baton, Color(1.0, 0.55, 0.5, 0.5), 22, 4.0, 0.22, 10.0)
	await _wait(0.85 / speed_mult)
	if _dead(battle): return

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
		if _dead(battle): break
		var first_tut: bool = battle.get("is_first_tutorial_dodge") == true
		var warn_dur: float = (0.9 if first_tut else 0.72) / speed_mult
		var pivot_pos: Vector2 = p["pivot"]
		var start_a: float = p["start"]
		var end_a: float = p["end"]

		# Telegraph: faint wedge over the whole area the beam will cover,
		# plus the beam "clicking on" a few times at its starting angle.
		await _flashlight_telegraph(battle, pivot_pos, start_a, end_a, beam_len, tip_width, warn_dur)
		if _dead(battle): break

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
			if is_instance_valid(beam) and not _dead(battle):
				tw.pause()
				beam.set_meta("grace", true)
				beam.set_deferred("monitoring", false)
				await _flashlight_low_battery(battle, beam, pivot_pos, w)
				if _dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				_set_cone_mode(battle, beam, "orange")
				FX.pop_text(battle.bullet_container, Vector2(clampf(pivot_pos.x, 60.0, w - 60.0), pivot_pos.y + 60.0), "MOVE!", Color(1.0, 0.6, 0.2), 20, 18.0, 0.8)
				await _wait(0.35) # read the colour change first
				if _dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				beam.remove_meta("grace")
				beam.set_deferred("monitoring", true)
				if is_instance_valid(pivot):
					tw.play()
			# Use timers, not tw.finished: if the turn ends and the pivot is freed, the tween dies and would never finish.
			await _wait(sweep_dur * 0.6)
		else:
			await _watch_still_player(battle, beam, sweep_dur, state)
		if is_instance_valid(pivot):
			pivot.queue_free()
		await _wait(0.25)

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
	boss_act(battle, "windup", 0.4)
	for step: Dictionary in steps:
		if _dead(battle): return
		var mode: String = step["mode"]
		var col := Color(0.5, 0.92, 1.0) if mode == "cyan" else Color(1.0, 0.6, 0.2)
		if step["text"] != "":
			# Big rule card first, then the beam
			FX.pop_text(battle.bullet_container, label_pos, step["text"], col, 30, 22.0, 1.5)
			var sub := "stand still in the light" if mode == "cyan" else "keep moving in the light"
			FX.pop_text(battle.bullet_container, label_pos + Vector2(0, 34), sub, col.lightened(0.4), 15, 10.0, 1.5)
			boss_act(battle, "point")
			await _wait(1.0)
			if _dead(battle): return
		await _flashlight_telegraph(battle, pivot_pos, step["from"], step["to"], beam_len, tip_width, 0.8 / speed_mult, mode)
		if _dead(battle): return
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
			if is_instance_valid(beam) and not _dead(battle):
				tw.pause()
				beam.set_meta("grace", true)
				beam.set_deferred("monitoring", false)
				_set_cone_mode(battle, beam, "orange")
				FX.pop_text(battle.bullet_container, label_pos, "ORANGE! MOVE!", Color(1.0, 0.6, 0.2), 26, 20.0, 0.9)
				boss_act(battle, "taunt")
				await _wait(0.45)
				if _dead(battle) or not is_instance_valid(beam):
					if is_instance_valid(pivot): pivot.queue_free()
					return
				beam.remove_meta("grace")
				beam.set_deferred("monitoring", true)
				if is_instance_valid(pivot):
					tw.play()
			await _wait(sweep * 0.55)
		else:
			await _watch_still_player(battle, beam, sweep, state)
		if is_instance_valid(pivot):
			var fade := pivot.create_tween()
			fade.tween_property(pivot, "modulate:a", 0.0, 0.2)
			fade.tween_callback(pivot.queue_free)
		await _wait(0.45)
	if not _dead(battle):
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
	while t < seconds and not _dead(battle):
		await _tree().physics_frame
		if _dead(battle): return
		t += battle.get_physics_process_delta_time()
		if state["puzzled"] or not is_instance_valid(beam) or not beam.monitoring:
			continue
		if str(beam.get_meta("color_mode", "")) == "cyan" and beam.overlaps_body(battle.soul_player) and battle.soul_player.velocity.length() <= 12.0:
			state["puzzled"] = true
			FX.pop_text(battle.bullet_container, battle.view_to_box(battle.soul_player.position) + Vector2(0, -30), "?", Color(0.6, 0.95, 1.0), 26, 20.0, 0.7)
			var spr := _boss_sprite(battle)
			if spr:
				FX.pop_text(spr.get_parent(), spr.position + Vector2(spr.size.x * 0.92, 40.0), "...huh?", Color(1.0, 0.9, 0.5), 18, 16.0, 0.9)
				boss_act(battle, "point")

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
	await _wait(duration)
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
		await _wait(0.07)
		if not is_instance_valid(beam): break
		beam.visible = true
		await _wait(0.07)
		if not is_instance_valid(beam): break
	if is_instance_valid(beam):
		beam.visible = false
		beam.set_deferred("monitoring", false)
	await _wait(0.45)
	if is_instance_valid(lbl):
		lbl.text = "*smack* ...ok it works"
	if is_instance_valid(beam) and not _dead(battle):
		beam.visible = true
	await _wait(0.15)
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
	boss_act(battle, "slam")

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
	await _wait(0.75)
	if _dead(battle) or not is_instance_valid(root): return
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
		await _tree().physics_frame
		if _dead(battle) or not is_instance_valid(root): return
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
					if _dead(battle): return
		if t > sweep_dur and not said_more:
			said_more = true
			lbl.show()
			lbl.text = "...it just keeps coming"
	if not hit_done and not _dead(battle):
		battle.damage_player(battle.enemy_data.get("damage", 15))
	if is_instance_valid(root):
		var fade := root.create_tween()
		fade.tween_property(root, "modulate:a", 0.0, 0.3)
		fade.tween_callback(root.queue_free)
	await _wait(0.35)
	if _dead(battle): return

static func _run_paper_printer(battle: Control, box: Panel, speed_mult: float, pile: bool, debuffed: bool) -> void:
	var sheets: Array[Dictionary] = []
	var printer_pos := Vector2(box.size.x * 0.5, -22.0)
	var radius := 13.0
	var nozzle := Vector2(printer_pos.x, radius)
	var printer := FX.sprite("res://assets/printer 32.png", Vector2(64, 64))
	if printer:
		printer.position = printer_pos
		battle.bullet_container.add_child(printer)
	_boss_cue(battle, printer_pos, "throw")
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
			var sheet := _create_bullet_area(battle, nozzle, paper_size, Color(0.96, 0.96, 0.92))
			FX.skin(sheet, "res://assets/sprites/document_%d.png" % (1 + sheets.size() % 2), paper_size + Vector2(4, 4))
			sheets.append({"node": sheet, "vel": dir * randf_range(180.0, 240.0) * speed_mult, "spin": randf_range(-3.0, 3.0), "settled": false})
		await _tree().physics_frame
		if _dead(battle): return
		var dt: float = battle.get_physics_process_delta_time()
		elapsed += dt * speed_mult
		if telegraphing:
			telegraph_t -= dt
		for paper in sheets:
			var sheet: Area2D = paper["node"]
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
	var first: Area2D = a["node"]
	var second: Area2D = b["node"]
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
		BossPresentation.show_banter_live(battle, msg, shake_bubble)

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
		await _wait(1.5 / speed_mult)
		if _dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		clue_lbl.text = ""

	for r in range(3):
		if _dead(battle): break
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
		boss_act(battle, "point", 0.85 / speed_mult, (hit_idx - 1) * 28.0)
		var spr := _boss_sprite(battle)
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
		await _wait(read_time / speed_mult)
		if _dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return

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
		await _wait(warn_dur)
		if _dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		if icon: icon.modulate.a = 0.65

		var tint: Color = zone_tints[zones[hit_idx]]
		var blast := _create_bullet_area(battle, center, Vector2(col_w - 8, h - 8), Color(tint.lerp(Color.ORANGE_RED, 0.5), 0.58))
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
		_free_after(blast, 0.45 / speed_mult)
		await _wait(0.55 / speed_mult)
		if _dead(battle) or not is_instance_valid(ui_root) or ui_root.is_queued_for_deletion(): return
		if icon: icon.show()

static func _run_audit_blasters(battle: Control, box: Panel, speed_mult: float, debuffed: bool, mix_cyan: bool = false) -> void:
	# The Accountant's tape gun (assets/tape gun 32.png) pops up at the edge, aims at you
	# and fires a strip of RED (or CYAN FREEZE on Insider Trading) TAPE right across the box.
	var shots := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var tape_w := 26.0
	var last_side := -1
	for s in range(shots):
		if _dead(battle): break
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
			gun = _circle(14.0, Color(0.95, 0.55, 0.3))
		if is_cyan:
			gun.modulate = Color(0.45, 0.95, 1.0)
		gun.rotation = dir.angle()
		if dir.x < -0.01:
			gun.scale.y = -absf(gun.scale.y) # keep the handle pointing down
		gun.z_index = 3
		var gun_rest: Vector2 = anchor - dir * 28.0 # nozzle tip is ~9.5px right of centre at 1x
		gun.position = gun_rest - dir * 34.0
		battle.bullet_container.add_child(gun)
		_boss_cue(battle, anchor, "point")
		gun.create_tween().tween_property(gun, "position", gun_rest, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		var tag_lbl: Label = null
		if is_cyan:
			tag_lbl = FX.outlined_label("FREEZE!", 12, Color(0.35, 0.95, 1.0))
			tag_lbl.position = (target + anchor) * 0.5 - Vector2(24, 22)
			battle.bullet_container.add_child(tag_lbl)

		var lock_t := 0.8 / speed_mult
		await _wait(lock_t * 0.7)
		# LOCKED: last moment to step out, band turns red (or bright cyan) and the gun shakes
		if is_instance_valid(aim): aim.default_color = Color(0.18, 0.90, 1.0, 0.34) if is_cyan else Color(1.0, 0.3, 0.3, 0.28)
		if is_instance_valid(core): core.default_color = Color(0.18, 0.90, 1.0, 0.98) if is_cyan else Color(1.0, 0.3, 0.3, 0.95)
		if is_instance_valid(gun):
			var shake := gun.create_tween().set_loops(3)
			shake.tween_property(gun, "position", gun_rest + dir.orthogonal() * 2.0, 0.04)
			shake.tween_property(gun, "position", gun_rest - dir.orthogonal() * 2.0, 0.04)
		await _wait(lock_t * 0.3)
		if is_instance_valid(aim): aim.queue_free()
		if is_instance_valid(core): core.queue_free()
		if is_instance_valid(tag_lbl): tag_lbl.queue_free()
		if _dead(battle):
			if is_instance_valid(gun): gun.queue_free()
			continue

		if is_cyan:
			FX.sfx("res://assets/audio/sfx/Finance_Gun-Freeze.wav", -4.0)
			# Same unrolling tape as the red shots, just cyan (only hurts if you're moving)
			_fire_red_tape(battle, anchor, dir, length, tape_w, true)
		else:
			FX.sfx("res://assets/audio/sfx/Finance_Gun-Move.wav", -4.0)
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
		FX.burst(battle.bullet_container, anchor, (Color(0.35, 0.95, 1.0) if is_cyan else Color(1.0, 0.35, 0.35)), 10, 180.0, 4.0, 0.3, dir, 35.0)
		if battle.has_method("shake_box"):
			battle.shake_box(3.5, 0.12)
		await _wait(0.62)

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
				_flash_warning_lane(battle, pos, Vector2(col_w - 4.0, box.size.y), warn_t, Color(0.3, 1.0, 0.45), "SAFE")
			else:
				_flash_warning_lane(battle, pos, Vector2(cell_sz.x, box.size.y), warn_t)
		await _wait(warn_t)
		if _dead(battle): return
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
			var cell := _create_bullet_area(battle, start, cell_sz, Color(0.95, 0.28, 0.28))
			_spreadsheet_cell(cell, cell_sz)
			var fall := cell.create_tween()
			fall.tween_property(cell, "position:y", floor_y, fall_t)
			if depth < 2:
				piles[c].append(cell)
			else:
				fall.tween_callback(cell.queue_free)
		await _wait(longest + 0.3 / speed_mult)
		if _dead(battle): return
	grid.queue_free()

static func _run_wall_slam(battle: Control, box: Panel, speed_mult: float, debuffed: bool, add_color_sweep: bool = false) -> void:
	var slams := 2 if debuffed else 3
	var arrows := ["<", ">", "^", "v"]
	var prev := -1
	var w: float = box.size.x
	var h: float = box.size.y
	var r := 18.0

	for s in range(slams):
		if _dead(battle): break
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

		_flash_edge_arrow(battle, Vector2(w * 0.5, h * 0.5), arrows[wall], Color(1.0, 0.85, 0.2), 0.36 / speed_mult)
		await _flash_warning_lane(battle, warn_pos, warn_sz, maxf(0.40 / speed_mult, 0.30), Color(1.0, 0.85, 0.2))
		if _dead(battle): break

		var cur: Vector2 = battle.view_to_box(battle.soul_player.position)
		var slam_local := cur
		match wall:
			0: slam_local.x = r
			1: slam_local.x = w - r
			2: slam_local.y = r
			3: slam_local.y = h - r

		# The fling supplies the impact shake at contact.
		FX.sfx("res://assets/audio/sfx/Finance_Pull-Attack.wav", -4.0)
		boss_act(battle, "slam", 0.3, 0.0, false)
		var fling := battle.create_tween()
		fling.tween_property(battle.soul_player, "position", battle.box_to_view(slam_local), 0.16 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await fling.finished
		if _dead(battle): return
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
			_flash_warning_lane(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, warn_wait, Color(1.0, 0.25, 0.25))
		await _wait(warn_wait)
		if _dead(battle): return

		for sp in strike_specs:
			var spike := _create_bullet_area(battle, sp["pos"] as Vector2, sp["sz"] as Vector2, Color(0.96, 0.24, 0.28, 0.92))
			_binder_stack(spike, sp["sz"] as Vector2)
			var inward: Vector2 = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP][wall]
			var tip := spike.position + inward * reach * 0.5
			FX.burst(battle.bullet_container, tip, Color(1.0, 0.85, 0.6), 18, 225.0, 4.0, 0.32, inward, 65.0)
			_free_after(spike, 0.24 / speed_mult)
		FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)
		await _wait(0.32 / speed_mult)
		if _dead(battle): return
		if add_color_sweep:
			var is_cyan := s % 2 == 0
			var sweep_dur := 1.55 / speed_mult
			var col := Color(0.18, 0.90, 1.0, 0.88) if is_cyan else Color(1.0, 0.56, 0.14, 0.88)
			var from_right: bool = true if wall == 0 else (false if wall == 1 else not is_cyan)
			var sx := w + 22.0 if from_right else -22.0
			var ex := -22.0 if from_right else w + 22.0
			var bar := _create_bullet_area(battle, Vector2(sx, h * 0.5), Vector2(32.0, h), col)
			bar.set_meta("color_mode", "cyan" if is_cyan else "orange")
			if battle.has_method("register_color_bullet"):
				battle.register_color_bullet(bar)
			var lbl := FX.outlined_label("AUDIT FREEZE" if is_cyan else "LIQUIDATE! MOVE!", 11, col.lightened(0.45))
			lbl.position = Vector2(-46, -10)
			bar.add_child(lbl)
			await _telegraph_and_sweep(battle, bar, Vector2(ex, h * 0.5), sweep_dur)
			if _dead(battle): return
			await _wait(0.85 / speed_mult)
			if _dead(battle): return

static func _run_audit_waves(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var waves := 3 if debuffed else 4
	var w: float = box.size.x
	var h: float = box.size.y
	var sweep_spd: float = 210.0 * speed_mult
	var crossing := (w + 48.0) / sweep_spd

	for i in range(waves):
		if _dead(battle): break
		var is_cyan := i % 2 == 0
		var col := Color(0.18, 0.90, 1.0, 0.88) if is_cyan else Color(1.0, 0.56, 0.14, 0.88)
		var tag := "FREEZE" if is_cyan else "MOVE!"
		var from_left := (i >> 1) % 2 == 0
		var start_x := -24.0 if from_left else w + 24.0
		var end_x := w + 24.0 if from_left else -24.0

		_boss_cue(battle, Vector2(start_x, h * 0.5), "point", col)
		FX.sfx("res://assets/audio/sfx/Finance_Gun-Freeze.wav" if is_cyan else "res://assets/audio/sfx/Finance_Gun-Move.wav", -5.0)
		var dur := crossing * (1.55 if i == 0 else 1.0)
		var beam := _create_bullet_area(battle, Vector2(start_x, h * 0.5), Vector2(36.0, h), col)
		beam.set_meta("color_mode", "cyan" if is_cyan else "orange")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(beam)
		_laser_skin(beam, Vector2(0, -h * 0.5 - 6.0), Vector2(0, h * 0.5 + 6.0), 24.0, Color(col.r, col.g, col.b), -1.0, false)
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
		await _telegraph_and_sweep(battle, beam, Vector2(end_x, h * 0.5), dur)
		if _dead(battle): return
		if is_instance_valid(beam):
			FX.trail(beam, Color(col.r, col.g, col.b, 0.5), 30, 4.0, 0.3, 15.0)

		# Let the reminder and any reversing scan clear before the next rule.
		var gap := 0.92 / speed_mult
		var wait_t := dur if i == 0 or i % 2 == 1 or i == waves - 1 else gap
		await _wait(wait_t)
		if _dead(battle): return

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
		if _dead(battle) or not is_instance_valid(holder): break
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
		var next_t := interval
		# Lead with the halt so a double-speed candle never overtakes another lane.
		if i == 0:
			var edge := w - body_w * 0.5
			var approach := (w + 30.0 - edge) / scroll
			var halt_t := 0.5 / speed_mult
			tw.tween_property(candle, "position:x", edge, approach)
			tw.tween_callback(func():
				if not _dead(battle):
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
		await _wait(next_t)
		if _dead(battle) or not is_instance_valid(holder): return
	await _wait(maxf((w + 60.0) / scroll - interval, 0.0))
	if _dead(battle): return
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
	var shortcut: StaticBody2D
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
		var divider := Vector2(0.48 * w, h * 0.5)
		for offset in [-50.0, 50.0]:
			_spawn_maze_wall(container, divider + Vector2(0, offset), Vector2(16, 28))
		shortcut = _spawn_maze_wall(container, divider, Vector2(16, 72))
		shortcut.modulate = Color(1.0, 0.84, 0.45)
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
	var gold := Color(1.0, 0.87, 0.3)
	var halo := FX.circle(24.0, Color(gold, 0.22))
	halo.show_behind_parent = true
	card.add_child(halo)
	card.move_child(halo, 0)
	var proximity := Area2D.new()
	proximity.collision_layer = 0
	proximity.collision_mask = 1
	var sensor := CollisionShape2D.new()
	var radius := CircleShape2D.new()
	radius.radius = 58.0
	sensor.shape = radius
	proximity.add_child(sensor)
	card.add_child(proximity)
	proximity.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and not _dead(battle) and not state["keycard_got"]:
			FX.ping(card, Vector2.ZERO, gold, 40.0, 0.45 / speed_mult)
	)
	var bob := card.create_tween().set_loops()
	bob.tween_property(card, "position:y", card_pos.y - 5.0, 0.4 / speed_mult).set_trans(Tween.TRANS_SINE)
	bob.tween_property(card, "position:y", card_pos.y + 5.0, 0.4 / speed_mult).set_trans(Tween.TRANS_SINE)
	FX.trail(card, Color(1.0, 0.95, 0.5, 0.8), 10, 3.0, 0.5, 25.0) # sparkle
	container.add_child(card)

	card.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and not _dead(battle) and not state["keycard_got"]:
			state["keycard_got"] = true
			if is_instance_valid(card): card.queue_free()
			if is_instance_valid(g_vis): g_vis.color = Color(0.2, 0.88, 0.42, 0.9)
			if is_instance_valid(g_lbl): g_lbl.text = "GO!"
			if is_instance_valid(door):
				door.modulate = Color(0.7, 1.0, 0.75)
			FX.burst(container, goal_pos, Color(0.4, 1.0, 0.55), 20, 180.0, 4.0, 0.5)
			FX.ping(container, goal_pos, Color(0.4, 1.0, 0.55), 42.0)
			if is_instance_valid(shortcut):
				FX.burst(container, shortcut.position, gold, 12)
				shortcut.queue_free()
			FX.sfx("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -6.0, 1.2)
			FX.pop_text(container, card_pos, "KEYCARD!", Color(1.0, 0.92, 0.4), 16)
	)
	goal.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player and state["keycard_got"] and not battle.maze_cleared:
			FX.sfx("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -6.0, 1.1)
			battle.maze_cleared = true
	)

	if battle.has_method("should_play_demo") and battle.should_play_demo("demo_manager_p2"):
		var cues := Node2D.new()
		cues.z_index = 20
		container.add_child(cues)
		var tag1 := FX.outlined_label("1. GRAB KEY", 13, Color(1.0, 0.9, 0.25))
		tag1.position = card_pos + Vector2(-42, -28)
		cues.add_child(tag1)
		var tag2 := FX.outlined_label("2. REACH EXIT", 13, Color(0.35, 1.0, 0.55))
		tag2.position = goal_pos + Vector2(-48, -36)
		cues.add_child(tag2)
		var tag3 := FX.outlined_label("3. OUTRUN OVERTIME!", 14, Color(1.0, 0.4, 0.4))
		tag3.position = Vector2(box.size.x * 0.5 - 86.0, -26.0)
		cues.add_child(tag3)
		await _wait(1.65)
		if is_instance_valid(cues):
			cues.queue_free()
		if _dead(battle): return

	var delay := 1.5
	var spd := 42.0 * speed_mult
	if wall_dir == "bottom":
		spd *= box.size.y / maxf(box.size.x, 1.0)
	await _run_death_wall(battle, box, spd, delay / speed_mult, 10.5 / speed_mult, wall_dir)
	if _dead(battle): return

# Each dock follows its box edge as Scope Creep reshapes the box.
class TaskDock extends Node2D:
	var battle: Control
	var column: int
	var top: bool
	var card_size: Vector2

	func fit_box() -> void:
		var size: Vector2 = battle.dodge_box.size
		var max_height := minf(size.y * 0.22, maxf(0.0, (size.y - 60.0) * 0.5))
		var fit := minf(size.x / 5.0 / card_size.x, max_height / card_size.y)
		scale = Vector2.ONE * fit
		var half_h := card_size.y * fit * 0.5
		position = Vector2(size.x * (column + 0.5) / 5.0, half_h if top else size.y - half_h)

static func _run_scope_creep(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	FX.sfx("res://assets/audio/sfx/Manager_Shelf-attack.wav", -5.0)
	var shaft := Vector2(160 if debuffed else 130, 260)
	var strip := Vector2(440, 132 if debuffed else 110)
	var square := Vector2.ONE * (205.0 if debuffed else 175.0)
	var shapes: Array[Vector2] = [shaft, strip, square, shaft]
	var starts: Array[Vector2] = [Vector2(-120, 0), Vector2(0, -48), Vector2(115, -28), Vector2(120, 0)]
	var ends: Array[Vector2] = [Vector2(120, 0), Vector2(0, 48), Vector2(-115, 28), Vector2.ZERO]
	var kinds: Array[String] = ["h", "urgent", "v"]
	var card_sizes := {"h": Vector2(48, 26), "urgent": Vector2(56, 36), "v": Vector2(28, 44)}
	var columns := [0, 1, 2, 3, 4]
	columns.shuffle()
	var docks: Array[TaskDock] = []
	var index := 0
	for phase in range(shapes.size()):
		var resize_t := 0.34 / speed_mult
		for dock in docks:
			if is_instance_valid(dock) and not dock.is_queued_for_deletion():
				dock.modulate.a = 0.45
				for ch in dock.get_children():
					if is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch is Area2D:
						ch.set_meta("grace", true)
						ch.set_deferred("monitoring", false)
		battle.set_dodge_box(starts[phase], shapes[phase], resize_t)
		await _wait(resize_t)
		if _dead(battle): return
		if not docks.is_empty():
			for dock in docks:
				if is_instance_valid(dock) and not dock.is_queued_for_deletion():
					var pulse := dock.create_tween()
					pulse.tween_property(dock, "modulate:a", 0.85, 0.35)
			await _wait(0.35)
			if _dead(battle): return
			for dock in docks:
				if is_instance_valid(dock) and not dock.is_queued_for_deletion():
					dock.modulate.a = 1.0
					for ch in dock.get_children():
						if is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch is Area2D:
							ch.remove_meta("grace")
							ch.set_deferred("monitoring", true)
		var count := 2 if debuffed or phase >= 2 else 3
		battle.set_dodge_box(ends[phase], shapes[phase], maxf(count * 0.86 / speed_mult, 1.55))
		for i in range(count):
			# Five slots per edge, at most 22% deep. Slides never cross the aisle.
			var dock := TaskDock.new()
			dock.battle = battle
			dock.top = index % 2 == 0
			dock.column = columns[(floori(index * 0.5) + (0 if dock.top else 2)) % 5]
			var kind := kinds[index % kinds.size()]
			dock.card_size = card_sizes[kind]
			index += 1
			battle.bullet_container.add_child(dock)
			docks.append(dock)
			box.resized.connect(dock.fit_box)
			dock.fit_box()
			var warn_t := 0.38 / speed_mult
			_flash_warning_lane(battle, dock.position, dock.card_size * dock.scale, warn_t)
			await _wait(warn_t)
			if _dead(battle): return
			if not is_instance_valid(dock) or dock.is_queued_for_deletion(): continue
			var start := Vector2.UP * dock.card_size.y if dock.top else Vector2.DOWN * dock.card_size.y
			var task := _create_bullet_area(battle, start, dock.card_size, Color(0.96, 0.28, 0.28), dock)
			_task_card(task, kind)
			var slide := task.create_tween()
			slide.tween_property(task, "position", Vector2.ZERO, 0.44 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await _wait(0.48 / speed_mult)
			if _dead(battle): return
			if is_instance_valid(dock) and not dock.is_queued_for_deletion():
				FX.pop_text(battle.bullet_container, dock.position, "+1 TASK", Color(1.0, 0.86, 0.3), 14)
	await _wait(0.65 / speed_mult)
	if _dead(battle): return
	var fade_t := 0.3 / speed_mult
	for dock in docks:
		if is_instance_valid(dock) and not dock.is_queued_for_deletion():
			var dt := dock.create_tween()
			dt.tween_property(dock, "modulate:a", 0.0, fade_t)
			dt.tween_callback(dock.queue_free)
	await _wait(fade_t)
	if _dead(battle): return
	await _tree().process_frame # Flush queued docks before the next move.
	if _dead(battle): return

static func _run_layoffs(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var waves := 2 if debuffed else 3
	var col_w := box.size.x / 3.0
	var prev_safe := clampi(int(battle.view_to_box(battle.soul_player.position).x / col_w), 0, 2)
	for wave in range(waves):
		if _dead(battle): return
		var safe := clampi(prev_safe + randi_range(-1, 1), 0, 2)
		prev_safe = safe
		col_w = box.size.x / 3.0
		var safe_lane := ColorRect.new()
		safe_lane.position = Vector2(safe * col_w + 3.0, 0)
		safe_lane.size = Vector2(col_w - 6.0, box.size.y)
		safe_lane.color = Color(0.3, 1.0, 0.45, 0.28)
		safe_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		battle.bullet_container.add_child(safe_lane)
		await _rain_layoff_banks(battle, box.size, safe, speed_mult, debuffed)
		if is_instance_valid(safe_lane): safe_lane.queue_free()
		if _dead(battle): return

static func _run_restructuring(battle: Control, box: Panel, speed_mult: float, debuffed: bool, show_crop_cursor: bool = false) -> void:
	var waves := 3 if debuffed else 4
	var safe_left := randf() < 0.5
	# set_dodge_box() takes an offset from the box's home centre, not a screen position
	var offset_x: float = (box.offset_left + box.offset_right) * 0.5 - battle.box_home_center.x
	for wave in range(waves):
		var count := 4 if box.size.x >= 300.0 else 3
		var col_w := box.size.x / count
		var safe := 0 if safe_left else count - 1
		var safe_x := (safe + 0.5) * col_w
		var soul: Vector2 = battle.view_to_box(battle.soul_player.position)
		var warn_t := (0.45 + absf(soul.x - safe_x) / 135.0) / speed_mult
		var row_gap := 0.11 / speed_mult
		var fall_t := (box.size.y + 50.0) / (300.0 * speed_mult)
		var rows := 5
		for c in range(count):
			var pos := Vector2((c + 0.5) * col_w, box.size.y * 0.5)
			var sz := Vector2(col_w - 6.0, box.size.y)
			if c == safe:
				_flash_warning_lane(battle, pos, sz, warn_t + (rows - 1) * row_gap + fall_t, Color(0.3, 1.0, 0.45), "SAFE")
			else:
				_flash_warning_lane(battle, pos, sz, warn_t, Color(1.0, 0.4, 0.65))
		await _wait(warn_t)
		if _dead(battle): return

		for row in range(rows):
			if row > 0:
				await _wait(row_gap)
				if _dead(battle): return
			for c in range(count):
				if c == safe: continue
				for k in range(3):
					var x := (c + (k + randf_range(0.15, 0.85)) / 3.0) * col_w
					_spawn_pink_slip(battle, x, false, false, box.size.x, box.size.y, fall_t)
		await _wait(fall_t)
		if _dead(battle): return
		for c in range(count):
			if c != safe:
				FX.pop_text(battle.bullet_container, Vector2((c + 0.5) * col_w, box.size.y - 30), "FIRED!", Color(1.0, 0.55, 0.75), 18, 16.0, 0.5 / speed_mult)
		if wave + 1 < waves:
			if show_crop_cursor:
				var strip := ColorRect.new()
				strip.size = Vector2(col_w, box.size.y)
				strip.position = Vector2(0.0 if safe_left else box.size.x - col_w, 0.0)
				strip.color = Color(0.98, 0.28, 0.32, 0.30)
				strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				battle.bullet_container.add_child(strip)
				var crop_lbl := FX.outlined_label("CROP", 11, Color(1.0, 0.9, 0.9))
				crop_lbl.position = Vector2(strip.position.x + 12.0, box.size.y * 0.46)
				battle.bullet_container.add_child(crop_lbl)
				var cut_x: float = col_w if safe_left else box.size.x - col_w
				var ptr := Polygon2D.new()
				ptr.polygon = PackedVector2Array([Vector2(0, 0), Vector2(-16, -8), Vector2(-11, -2), Vector2(-20, -2), Vector2(-20, 2), Vector2(-11, 2), Vector2(-16, 8)])
				ptr.color = Color.WHITE
				ptr.rotation = PI * 0.5
				ptr.position = Vector2(cut_x, -6.0)
				battle.bullet_container.add_child(ptr)
				var ptr_t := 0.26 / speed_mult
				var ptw := ptr.create_tween()
				ptw.tween_property(ptr, "position:y", box.size.y + 4.0, ptr_t)
				await _wait(ptr_t)
				if is_instance_valid(strip): strip.queue_free()
				if is_instance_valid(crop_lbl): crop_lbl.queue_free()
				if is_instance_valid(ptr): ptr.queue_free()
				if _dead(battle): return
			# Keep the far wall fixed while the old SAFE column disappears.
			offset_x += col_w * (0.5 if safe_left else -0.5)
			FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -7.0)
			FX.pop_text(battle.bullet_container, box.size * 0.5, "CROPPED!" if show_crop_cursor else "RESTRUCTURED!", Color(1.0, 0.6, 0.8), 18)
			var cut_t := 0.24 / speed_mult
			battle.set_dodge_box(Vector2(offset_x, 0.0), box.size - Vector2(col_w, 0), cut_t)
			await _wait(cut_t)
			if _dead(battle): return
			safe_left = not safe_left

static func _rain_layoff_banks(battle: Control, box_size: Vector2, safe: int, speed_mult: float, debuffed: bool) -> void:
	var banks: Array[int] = [0, 1, 2]
	banks.erase(safe)
	banks.shuffle()
	var col_w := box_size.x / 3.0
	var lane_size := Vector2(col_w - 6.0, box_size.y)
	var warn_t := 0.72 / speed_mult
	var fall_t := 0.52 / speed_mult
	var row_gap := 0.08 / speed_mult
	var bank_gap := 0.45 / speed_mult
	var pink := Color(1.0, 0.4, 0.65)
	var first_text: String = ["LEFT side first", "MIDDLE first", "RIGHT side first"][banks[0]]
	FX.pop_text(battle.bullet_container, Vector2(box_size.x * 0.5, -32), first_text, pink.lightened(0.4), 22, 12.0, warn_t)
	for c: int in banks:
		var pos := Vector2((c + 0.5) * col_w, box_size.y * 0.5)
		if c == banks[0]:
			_flash_warning_lane(battle, pos, lane_size, warn_t, pink, "FIRST")
		else:
			_flash_warning_lane(battle, pos, lane_size, warn_t + 2.0 * row_gap + fall_t + bank_gap, pink.darkened(0.42))
	await _wait(warn_t)
	if _dead(battle): return

	for c: int in banks:
		for row in range(3):
			if row > 0:
				await _wait(row_gap)
				if _dead(battle): return
			for k in range(3):
				var along := c * col_w + 8.0 + (k + randf_range(0.15, 0.85)) * (col_w - 16.0) / 3.0
				_spawn_pink_slip(battle, along, false, false, box_size.x, box_size.y, fall_t)
		# Start the crossing window once the last row has cleared the box.
		await _wait(fall_t)
		if _dead(battle): return
		FX.pop_text(battle.bullet_container, Vector2((c + 0.5) * col_w, box_size.y - 30), "FIRED!", pink, 18, 16.0, 0.5 / speed_mult)
		if c == banks[0]:
			await _wait(bank_gap)
			if _dead(battle): return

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
	var show_wifi_cue: bool = battle.has_method("should_play_demo") and battle.should_play_demo("demo_ceo_wifi")
	for wave in range(waves):
		if _dead(battle): break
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
		# A single lit arc stops at the dots on either side of the gap.
		var arc := Line2D.new()
		var spans := count - gap - 1
		for k in range(spans * 6 + 1):
			var angle := (gap_start + gap + k / 6.0) * TAU / count
			arc.add_point(Vector2.from_angle(angle) * ring_r)
		arc.width = 5.0
		arc.default_color = Color(0.26, 0.75, 1.0, 0.32)
		arc.material = FX.additive()
		pivot.add_child(arc)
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
		var freeze_t := (1.6 + (0.55 if (wave == 0 and show_wifi_cue) else 0.0)) / speed_mult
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
		var wifi_cue: Label = null
		if wave == 0 and show_wifi_cue:
			wifi_cue = FX.outlined_label("TOUCH WiFi TO CANCEL LAG!", 12, Color(0.35, 1.0, 0.65))
			wifi_cue.position = Vector2(clampf(wifi.position.x - 95.0, 4.0, w - 205.0), wifi.position.y + (22.0 if wifi.position.y < h * 0.5 else -34.0))
			battle.bullet_container.add_child(wifi_cue)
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
				if is_instance_valid(wifi_cue):
					wifi_cue.queue_free()
				if is_instance_valid(buf):
					buf.text = "SIGNAL FIXED!"
					buf.modulate = Color(0.5, 1.0, 0.7)
		)

		var t := 0.0
		var ping_t := 0.0
		while t < freeze_t and not _dead(battle) and not state["cancelled"]:
			await _tree().process_frame
			if _dead(battle): return
			if state["cancelled"]: break
			var dt: float = battle.get_process_delta_time()
			t += dt
			ping_t -= dt
			if is_instance_valid(wifi):
				wifi.position = wifi_at.call()
				if is_instance_valid(wifi_cue):
					wifi_cue.position = Vector2(clampf(wifi.position.x - 95.0, 4.0, w - 205.0), wifi.position.y + (22.0 if wifi.position.y < h * 0.5 else -34.0))
				if ping_t <= 0.0:
					ping_t = 0.65 / speed_mult
					FX.ping(wifi, Vector2.ZERO, Color(0.65, 1.0, 0.9), 26.0, 0.24 / speed_mult, 2.0)
					FX.ping(wifi, Vector2.ZERO, Color(0.4, 1.0, 0.8, 0.8), 40.0, 0.52 / speed_mult, 3.0)
			if is_instance_valid(buf):
				buf.text = "BUFFERING... %d%%" % mini(int(t / freeze_t * 99.0), 99)
		if is_instance_valid(wifi): wifi.queue_free()
		if is_instance_valid(wifi_cue): wifi_cue.queue_free()
		if _dead(battle): return
		if state["cancelled"]:
			await _wait(0.5 / speed_mult)
			if _dead(battle): return
			if is_instance_valid(buf): buf.queue_free()
			continue

		# Collapse: every dot rushes into the middle
		if is_instance_valid(buf):
			buf.text = "CONNECTION LOST"
			buf.modulate = Color(1.0, 0.5, 0.5)
		var collapse_t := 0.35 / speed_mult
		if is_instance_valid(arc): arc.queue_free()
		for d in dots:
			if is_instance_valid(d):
				d.create_tween().tween_property(d, "position", Vector2.ZERO, collapse_t).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await _wait(collapse_t)
		if _dead(battle): return
		if is_instance_valid(pivot):
			FX.burst(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 18, 200.0, 5.0, 0.4)
			FX.ping(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 60.0, 0.35, 4.0)
		await _wait(0.25 / speed_mult)
		if _dead(battle): return
		if is_instance_valid(pivot): pivot.queue_free()
		if is_instance_valid(buf): buf.queue_free()
		await _wait(0.3 / speed_mult)
		if _dead(battle): return

static func _run_executive_review(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	battle.set_no_box_mode(true)
	var holder := Node2D.new()
	battle.arena_bullets.add_child(holder)

	# Fairness: both beams start side-on to you (90 degrees away) and only switch on after
	# a harmless warm-up where they just blink as thin aim lines, so the first sweep can
	# always be dodged.
	var boss_center: Vector2 = _exec_boss_center(battle, box)
	var base_ang: float = (battle.soul_player.position - boss_center).angle() + PI * 0.5
	var warm_up := 1.0 / speed_mult
	var beams: Array[Area2D] = []
	var looks: Array[Node2D] = []
	for b in range(2):
		var beam := _create_bullet_area(battle, Vector2.ZERO, Vector2(280.0, 16.0), Color(0.98, 0.32, 0.28, 0.92), holder)
		beam.monitoring = false
		var look := _laser_skin(beam, Vector2(-140, 0), Vector2(140, 0), 14.0, Color(1.0, 0.22, 0.2))
		look.modulate.a = 0.2
		beams.append(beam)
		looks.append(look)

	var endless_finale: bool = bool(battle.get("phase_2_box_open"))
	var slap_hint := FX.outlined_label("^ SLAP HIM! ^", 14, Color(1.0, 0.92, 0.35))
	slap_hint.visible = endless_finale
	holder.add_child(slap_hint)

	var buzzwords := ["SYNERGY", "Q4 KPI", "ALIGNMENT", "LAYOFFS", "PIVOT"]
	var elapsed := 0.0
	var next_drop := warm_up + 0.3 / speed_mult
	var duration := 6.8 / speed_mult + warm_up
	var drop_gap := 0.72 / speed_mult
	var live := false

	while (endless_finale or elapsed < duration) and not _dead(battle) and is_instance_valid(holder):
		await _tree().physics_frame
		if _dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
		var dt := battle.get_physics_process_delta_time()
		elapsed += dt
		boss_center = _exec_boss_center(battle, box)
		slap_hint.position = boss_center + Vector2(-46.0, 92.0)
		slap_hint.modulate.a = 0.55 + 0.45 * absf(sin(elapsed * 4.5))

		if not live and elapsed >= warm_up:
			live = true
			FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -6.0)
			for k in range(2):
				if is_instance_valid(beams[k]): beams[k].monitoring = true
				if is_instance_valid(looks[k]): looks[k].create_tween().tween_property(looks[k], "modulate:a", 1.0, 0.08)
			if battle.has_method("shake_box"):
				battle.shake_box(4.0, 0.12)
		elif not live:
			for k in range(2): # blinking aim lines while warming up
				if is_instance_valid(looks[k]):
					looks[k].modulate.a = 0.14 + 0.16 * absf(sin(elapsed * 11.0))

		# Beams start 120px outside the boss to clear the 112.5px touch-slap hitbox half-width
		var spin_t: float = maxf(elapsed - warm_up, 0.0)
		for b in range(2):
			var ang := base_ang + spin_t * (1.85 if b == 0 else -1.5) * speed_mult + float(b) * PI
			var dir := Vector2.from_angle(ang)
			beams[b].position = boss_center + dir * (120.0 + 140.0)
			beams[b].rotation = ang

		if elapsed >= next_drop:
			next_drop += drop_gap
			var sx := clampf(boss_center.x + randf_range(-210.0, 210.0), 300.0, 850.0)
			# Falling presentation slides (the team's whiteboard chart sprite)
			if randf() < 0.5:
				boss_act(battle, "point")
			var slide := _spawn_rect_bullet_to(battle, Vector2(sx, 80.0), Vector2(sx, 540.0), Vector2(54.0, 34.0), 2.5 / speed_mult, Color(0.95, 0.95, 0.9, 0.95), holder)
			FX.skin(slide, "res://assets/whiteboard company 32.png", Vector2(64, 64))
			FX.trail(slide, Color(0.6, 0.82, 1.0, 0.65), 14, 3.0, 0.32 / speed_mult)
			slide.rotation = randf_range(-0.1, 0.1)
			var wob := slide.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			wob.tween_property(slide, "rotation", 0.1, 0.28 / speed_mult)
			wob.tween_property(slide, "rotation", -0.1, 0.28 / speed_mult)
			var bl := FX.outlined_label(buzzwords[randi() % buzzwords.size()], 11, Color(1.0, 0.95, 0.6))
			bl.size = Vector2(90, 16)
			bl.position = Vector2(-45, 20)
			slide.add_child(bl)

	if _dead(battle) or not is_instance_valid(holder): return
	holder.queue_free()
	boss_act(battle, "slam", 0.3, 0.0, true, 1.6)
	await _wait(0.19) # slam lands
	if _dead(battle): return
	FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -6.0)
	FX.pop_text(battle.arena_bullets, _exec_boss_center(battle, box) + Vector2(0, 55), "...meeting adjourned", Color(0.82, 0.92, 1.0), 20, 16.0, 0.7 / speed_mult)
	await _wait(0.85 / speed_mult)
	if _dead(battle): return

static func _exec_boss_center(battle: Control, box: Panel) -> Vector2:
	var c: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, -110.0))
	var top_sp = battle.get("enemy_top_sprite")
	if top_sp is TextureRect:
		c = (top_sp as TextureRect).position + (top_sp as TextureRect).size * 0.5
	return c

static func _run_stock_shrink(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var shrink_t := 0.3 / speed_mult
	battle.set_dodge_box_size(box.size * 0.75, shrink_t)
	await _wait(shrink_t)
	if _dead(battle): return

	# Both nibs share a clock. The red line falls and the gold line rises.
	var upper := PackedFloat32Array([0.08, 0.20, 0.22, 0.39, 0.41, 0.55])
	var lower := PackedFloat32Array([0.94, 0.93, 0.87, 0.86, 0.82, 0.81])
	var extra_gap := 0.05 if debuffed else 0.0
	for wave in range(2):
		var holder := Node2D.new()
		if wave == 1: # Draw back across the box with the corridor mirrored.
			holder.position = box.size
			holder.rotation = PI
		battle.bullet_container.add_child(holder)
		_boss_cue(battle, Vector2(holder.position.x, box.size.y * 0.5), "point")
		var lines: Array[Line2D] = []
		var nibs: Array[Polygon2D] = []
		for pen in range(2):
			var ink := Color(1.0, 0.35, 0.43) if pen == wave else Color(1.0, 0.75, 0.28)
			var line := Line2D.new()
			line.width = 6.0
			line.default_color = ink
			line.joint_mode = Line2D.LINE_JOINT_ROUND
			line.antialiased = true
			var start_y := (upper[0] - extra_gap if pen == 0 else lower[0] + extra_gap) * box.size.y
			line.add_point(Vector2(0.0, start_y))
			holder.add_child(line)
			var nib := FX.circle(5.0, ink.lightened(0.75))
			nib.position = line.get_point_position(0)
			line.add_child(nib)
			FX.trail(nib, ink, 12, 2.5, 0.2 / speed_mult)
			lines.append(line)
			nibs.append(nib)

		var legs := upper.size() - 1
		var leg_t := box.size.x / (legs * 150.0 * speed_mult)
		for k in range(1, legs + 1):
			var x := box.size.x * k / legs
			var upper_stroke := _stock_stroke(battle, lines[0], nibs[0], Vector2(x, (upper[k] - extra_gap) * box.size.y))
			var lower_stroke := _stock_stroke(battle, lines[1], nibs[1], Vector2(x, (lower[k] + extra_gap) * box.size.y))
			var t := 0.0
			while t < leg_t:
				await _tree().physics_frame
				if _dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
				t += battle.get_physics_process_delta_time()
				var progress := minf(t / leg_t, 1.0)
				upper_stroke.call(progress)
				lower_stroke.call(progress)
		await _wait(0.55 / speed_mult)
		if _dead(battle): return
		holder.queue_free()

static func _stock_stroke(battle: Control, line: Line2D, nib: Polygon2D, end: Vector2) -> Callable:
	var start := nib.position
	var idx := line.get_point_count()
	line.add_point(start)
	var seg := _create_bullet_area(battle, start, Vector2(1.0, line.width), line.default_color, line)
	seg.rotation = (end - start).angle()
	var rect: RectangleShape2D
	for child in seg.get_children():
		if child is ColorRect: child.hide()
		if child is CollisionShape2D: rect = child.shape as RectangleShape2D
	return func(progress: float):
		var tip := start.lerp(end, progress)
		line.set_point_position(idx, tip)
		nib.position = tip
		rect.size.x = maxf(start.distance_to(tip), 1.0)
		seg.position = (start + tip) * 0.5

static func _run_stock_line(battle: Control, box: Panel, speed_mult: float, waves: int, preview_legs: bool = false, bull_run_twist: bool = false) -> void:
	FX.sfx("res://assets/audio/sfx/Finance_Graph-Attack.wav", -5.0)
	for w in range(waves):
		if _dead(battle): break
		if bull_run_twist and w == 1:
			var bw: float = box.size.x
			var bh: float = box.size.y
			var rush_dur: float = 1.65 / speed_mult
			var rush := _create_bullet_area(battle, Vector2(-24.0, bh * 0.5), Vector2(36.0, bh), Color(1.0, 0.56, 0.14, 0.88))
			rush.set_meta("color_mode", "orange")
			if battle.has_method("register_color_bullet"):
				battle.register_color_bullet(rush)
			var rlbl := FX.outlined_label("BULL RUN! MOVE!", 11, Color(1.0, 0.82, 0.45))
			rlbl.position = Vector2(-44, -10)
			rush.add_child(rlbl)
			await _telegraph_and_sweep(battle, rush, Vector2(bw + 24.0, bh * 0.5), rush_dur)
			if _dead(battle): return
			await _wait(0.85 / speed_mult)
			if _dead(battle): break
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
			if _dead(battle) or not is_instance_valid(holder): break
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
				await _wait(maxf(0.40 / speed_mult, 0.30))
				if _dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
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
				var seg := _create_bullet_area(battle, Vector2.ZERO, Vector2(1.0, 8.0), ink, holder)
				for child in seg.get_children():
					if child is ColorRect: child.hide()
					if child is CollisionShape2D: col = child
				rect = col.shape as RectangleShape2D
				col.position = a
				col.rotation = (b - a).angle()

			var dur: float = a.distance_to(b) / (260.0 * speed_mult) # Pen speed
			var t := 0.0
			while t < dur and not _dead(battle) and is_instance_valid(holder):
				await _tree().physics_frame
				if _dead(battle) or not is_instance_valid(holder): return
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

		if _dead(battle) or not is_instance_valid(holder): return
		await _wait(0.6 / speed_mult if preview_legs else 0.6)
		if _dead(battle): return
		if is_instance_valid(holder):
			holder.queue_free()
		await _wait(0.3 / speed_mult if preview_legs else 0.3)
		if _dead(battle): return

static func _telegraph_charge(battle: Control, warn_pos: Vector2, warn_size: Vector2, start: Vector2, finish: Vector2, size: Vector2, color: Color, charge_time: float, kind: String, speed_mult: float) -> void:
	boss_act(battle, "point")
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
	await _wait(warn_dur)
	if _dead(battle): return
	var beast := _create_bullet_area(battle, start, size, color)
	_beast_skin(beast, kind, size, finish.x < start.x)
	FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)
	FX.trail(beast, Color(color.lightened(0.4), 0.6), 30, 6.0, 0.4, 40.0)
	var tw := beast.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(beast, "position", finish, charge_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(beast.queue_free)
	await _wait(charge_time)
	if _dead(battle): return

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
	var dl := FX.outlined_label("OVERTIME!", 12, Color(1.0, 0.5, 0.5))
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
	while elapsed < time_limit and not battle.maze_cleared and not _dead(battle):
		await _tree().physics_frame
		if _dead(battle) or not is_instance_valid(zone): return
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

static func _run_infinity(battle: Control, box: Panel, y_frac: float, speed_mult: float = 1.0, dash_coins: bool = false) -> void:
	var center: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * y_frac))
	for step in range(28):
		if _dead(battle): break
		var t := float(step) * 0.38
		var start := center + _infinity_offset(t)
		var orb := _create_bullet_area(battle, start, Vector2(20, 20), Color(0.45, 0.85, 1.0), battle.arena_bullets)
		var coin := FX.skin(orb, "res://assets/Bitcoin 32.png", Vector2(24, 24))
		if coin: # coin spins
			var spin := coin.create_tween().set_loops()
			spin.tween_property(coin, "scale:x", -coin.scale.x, 0.25 / speed_mult)
			spin.tween_property(coin, "scale:x", coin.scale.x, 0.25 / speed_mult)
		orb.monitoring = false # Faint and harmless for 0.25s, then live
		orb.modulate.a = 0.3
		var tw := orb.create_tween()
		var dash := dash_coins and (step + 1) % 7 == 0
		if dash:
			var glow := FX.circle(20.0, Color(1.0, 0.8, 0.28, 0.6))
			glow.material = FX.additive()
			glow.show_behind_parent = true
			orb.add_child(glow)
			orb.modulate.a = 0.85
			tw.tween_property(glow, "scale", Vector2.ONE * 1.45, 0.4 / speed_mult)
			tw.tween_callback(glow.queue_free)
		else:
			tw.tween_interval(maxf(0.32 / speed_mult, 0.28))
		tw.tween_callback(func():
			orb.monitoring = true
			orb.modulate.a = 1.0
		)
		if dash:
			var forward := _infinity_offset(t + 0.001) - _infinity_offset(t - 0.001)
			tw.tween_property(orb, "position", start + forward.normalized() * 60.0, 0.14 / speed_mult)
		tw.tween_interval(1.0 / speed_mult)
		tw.tween_property(orb, "modulate:a", 0.0, 0.25 / speed_mult)
		tw.tween_callback(orb.queue_free)
		await _wait(0.16 / speed_mult)
		if _dead(battle): return
	await _wait(0.75 / speed_mult)
	if _dead(battle): return

static func _infinity_offset(t: float) -> Vector2:
	var denom := 1.0 + sin(t) * sin(t)
	return Vector2(195.0 * cos(t), 78.0 * sin(t) * cos(t)) / denom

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
static func boss_act(battle: Control, kind: String, dur: float = 0.3, point_x: float = 0.0, shake_on_slam: bool = true, slam_strength: float = 1.0) -> void:
	var spr := _boss_sprite(battle)
	if spr == null or not (battle.get("base_enemy_top_pos") is Vector2):
		return
	var uses_offset: bool = "enemy_act_offset" in battle
	var old = spr.get_meta("act_tw") if spr.has_meta("act_tw") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
		if not uses_offset and spr.has_meta("act_home"):
			battle.set("base_enemy_top_pos", spr.get_meta("act_home"))
	if uses_offset:
		battle.set("enemy_act_offset", Vector2.ZERO)
	else:
		var home: Vector2 = battle.get("base_enemy_top_pos")
		spr.set_meta("act_home", home)
	spr.pivot_offset = Vector2(spr.size.x * 0.5, spr.size.y) # squash from the feet
	spr.scale = Vector2.ONE
	spr.rotation = 0.0
	var move := func(v: Vector2):
		if uses_offset:
			battle.set("enemy_act_offset", v)
		else:
			var h: Vector2 = spr.get_meta("act_home")
			battle.set("base_enemy_top_pos", h + v)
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
			tw.tween_method(move, Vector2.ZERO, Vector2(0, -24 * slam_strength), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(spr, "scale", Vector2(0.94, 1.08), 0.12)
			tw.tween_method(move, Vector2(0, -24 * slam_strength), Vector2(0, 6 * slam_strength), 0.07).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(spr, "scale", Vector2(1.16, 0.84), 0.07)
			tw.tween_callback(func():
				if shake_on_slam and battle.has_method("shake_box"):
					battle.shake_box(3.0 * slam_strength, 0.1)
			)
			tw.tween_method(move, Vector2(0, 6 * slam_strength), Vector2.ZERO, 0.18)
			tw.parallel().tween_property(spr, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"point":
			tw.tween_property(spr, "rotation", 0.07, 0.08)
			tw.parallel().tween_method(move, Vector2.ZERO, Vector2(point_x, 10), 0.08)
			tw.parallel().tween_property(spr, "modulate", Color(1.3, 1.3, 1.3), 0.08)
			tw.tween_interval(dur * 0.5)
			tw.tween_property(spr, "rotation", 0.0, 0.16)
			tw.parallel().tween_method(move, Vector2(point_x, 10), Vector2.ZERO, 0.16)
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

static func _telegraph_and_sweep(battle: Control, bar: Area2D, end_pos: Vector2, sweep_dur: float, telegraph_dur: float = 0.38) -> void:
	bar.monitoring = false
	bar.modulate.a = 0.35
	var warn_tw := bar.create_tween()
	warn_tw.tween_property(bar, "modulate:a", 0.72, telegraph_dur)
	await _wait(telegraph_dur)
	if _dead(battle): return
	if not is_instance_valid(bar): return
	bar.monitoring = true
	bar.modulate.a = 1.0
	var sweep_tw := bar.create_tween()
	sweep_tw.tween_property(bar, "position", end_pos, sweep_dur)
	sweep_tw.tween_callback(bar.queue_free)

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
static func _spawn_coffee_order(battle: Control, start_pos: Vector2, end_pos: Vector2, duration: float, order_text: String, lane_h: float = 65.0) -> void:
	var holder := Node2D.new()
	holder.position = start_pos
	battle.bullet_container.add_child(holder)
	var cup_h: float = maxf(minf(50.0, lane_h - 6.0), 12.0)
	var cup := _create_bullet_area(battle, Vector2.ZERO, Vector2(42, cup_h), Color(0.42, 0.27, 0.16), holder)
	var spr := FX.skin(cup, "res://assets/Coffee 32.png", Vector2(96, 96))
	if spr:
		spr.position = Vector2(6.0, 3.0) # centers opaque cup art over hitbox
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

static func _flash_warning_lane(battle: Control, pos: Vector2, box_size: Vector2, duration: float, tint: Color = Color(1.0, 0.85, 0.2), mark_text: String = "!") -> void:
	if not (tint.g > tint.r + 0.3): # green = safe zone, no cast
		_boss_cue(battle, pos, "point", tint)
		var now_ms := Time.get_ticks_msec()
		if now_ms - _last_alert_ms >= 150:
			_last_alert_ms = now_ms
			FX.sfx("res://assets/audio/sfx/Finance_danger-attack-alert.wav", -8.0)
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
		var mark := FX.outlined_label(mark_text, 18, Color(tint.r, tint.g, tint.b))
		mark.set_anchors_preset(Control.PRESET_FULL_RECT)
		warn.add_child(mark)
	battle.bullet_container.add_child(warn)
	var tw := warn.create_tween()
	tw.tween_property(warn, "color:a", 0.38, duration * 0.55).set_trans(Tween.TRANS_SINE)
	var blink: float = duration * 0.45 / 4.0
	for i in range(2):
		tw.tween_property(warn, "modulate:a", 0.35, blink)
		tw.tween_property(warn, "modulate:a", 1.0, blink)
	await _wait(duration)
	if is_instance_valid(warn):
		warn.queue_free()

static func _flash_edge_arrow(battle: Control, pos: Vector2, arrow: String, color: Color, duration: float) -> void:
	var lbl := Label.new()
	lbl.text = arrow
	lbl.modulate = color
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	lbl.position = pos - Vector2(12, 16)
	battle.bullet_container.add_child(lbl)
	await _wait(duration)
	if is_instance_valid(lbl):
		lbl.queue_free()

static func _spawn_maze_wall(container: Node2D, pos: Vector2, box_size: Vector2) -> StaticBody2D:
	var wall := StaticBody2D.new()
	wall.position = pos
	wall.collision_layer = 2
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
	return wall

static func _run_mute_all(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var waves := 2 if debuffed else 3
	for wave in range(waves):
		if _dead(battle): break
		var sweep_dur := 1.55 / speed_mult
		var from_left := wave % 2 == 0
		var bar := _create_bullet_area(battle, Vector2(-24.0 if from_left else w + 24.0, h * 0.5), Vector2(38.0, h), Color(0.18, 0.90, 1.0, 0.88))
		bar.set_meta("color_mode", "cyan")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(bar)
		var mlbl := FX.outlined_label("[MUTED] FREEZE!", 11, Color(0.6, 0.98, 1.0))
		mlbl.position = Vector2(-46, -10)
		bar.add_child(mlbl)
		await _telegraph_and_sweep(battle, bar, Vector2(w + 24.0 if from_left else -24.0, h * 0.5), sweep_dur)
		if _dead(battle): return
		await _wait(sweep_dur)
		if _dead(battle): return

		var target: Vector2 = battle.view_to_box(battle.soul_player.position).clamp(Vector2(24, 24), box.size - Vector2(24, 24))
		var warn_t := 0.70 / speed_mult
		_flash_warning_lane(battle, Vector2(w * 0.5, target.y), Vector2(w, 34.0), warn_t, Color(1.0, 0.3, 0.3))
		_flash_warning_lane(battle, Vector2(target.x, h * 0.5), Vector2(34.0, h), warn_t, Color(1.0, 0.3, 0.3))
		await _wait(warn_t)
		if _dead(battle): return
		var hb := _create_bullet_area(battle, Vector2(w * 0.5, target.y), Vector2(w, 32.0), Color(0.96, 0.24, 0.28, 0.9))
		var vb := _create_bullet_area(battle, Vector2(target.x, h * 0.5), Vector2(32.0, h), Color(0.96, 0.24, 0.28, 0.9))
		_laser_skin(hb, Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), 22.0, Color(1.0, 0.22, 0.28), 0.24)
		_laser_skin(vb, Vector2(0, -h * 0.5), Vector2(0, h * 0.5), 22.0, Color(1.0, 0.22, 0.28), 0.24)
		_free_after(hb, 0.24)
		_free_after(vb, 0.24)
		FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -6.0)
		if battle.has_method("shake_box"):
			battle.shake_box(4.5, 0.14)
		await _wait(0.45 / speed_mult)
		if _dead(battle): return

static func _run_cursor_drag(battle: Control, _box: Panel, speed_mult: float, debuffed: bool) -> void:
	var sz := Vector2(310.0, 210.0) if debuffed else Vector2(270.0, 190.0)
	var cursor := Polygon2D.new()
	cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(20, 10), Vector2(10, 13), Vector2(16, 25), Vector2(11, 27), Vector2(5, 15), Vector2(0, 21)])
	cursor.color = Color.WHITE
	cursor.z_index = 18
	cursor.position = Vector2(sz.x * 0.5, -14.0)
	battle.bullet_container.add_child(cursor)

	var popups := ["UPDATE NOW", "Q4 DECK", "SYNERGY.EXE", "COOKIES"]
	var stops := [Vector2(-115.0, -10.0), Vector2(115.0, 16.0), Vector2(0.0, -16.0)]
	await battle.set_dodge_box(stops[0], sz, 0.35)
	if _dead(battle):
		if is_instance_valid(cursor): cursor.queue_free()
		return
	for i in range(stops.size()):
		if _dead(battle): break
		var next_off: Vector2 = stops[(i + 1) % stops.size()]
		var drag_t := 1.85 / speed_mult
		battle.set_dodge_box(next_off, sz, drag_t, true)
		for p in range(2):
			if _dead(battle): break
			var x_pos := randf_range(44.0, sz.x - 44.0)
			var warn_t := maxf(0.55 / speed_mult, 0.45)
			_flash_warning_lane(battle, Vector2(x_pos, sz.y * 0.5), Vector2(78.0, sz.y), warn_t, Color(1.0, 0.85, 0.25))
			await _wait(warn_t)
			if _dead(battle): break
			var pop := _spawn_rect_bullet_to(battle, Vector2(x_pos, -40.0), Vector2(x_pos, sz.y + 40.0), Vector2(78.0, 28.0), 1.3 / speed_mult, Color(0.28, 0.52, 0.88, 0.94))
			var pl := FX.outlined_label(popups[(i * 2 + p) % popups.size()], 10, Color.WHITE)
			pl.position = Vector2(-38, -10)
			pl.size = Vector2(76, 20)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pop.add_child(pl)
			await _wait(0.55 / speed_mult)
	if is_instance_valid(cursor):
		cursor.queue_free()
	if _dead(battle): return
	await _wait(0.5 / speed_mult)
	if _dead(battle): return

static func _run_double_infinity(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var centers: Array[Vector2] = [
		battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * 0.27)),
		battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * 0.73)),
	]
	var steps := 18 if debuffed else 22
	var step_dt := 0.16 / speed_mult
	for step in range(steps):
		if _dead(battle): break
		var t := float(step) * 0.44
		var denom := 1.0 + sin(t) * sin(t)
		var x: float = 190.0 * cos(t) / denom
		var y: float = 52.0 * sin(t) * cos(t) / denom
		for c_idx in range(2):
			var off := Vector2(x if c_idx == 0 else -x, y)
			var orb := _create_bullet_area(battle, centers[c_idx] + off, Vector2(18, 18), Color(0.45, 0.85, 1.0), battle.arena_bullets)
			if FX.skin(orb, "res://assets/Bitcoin 32.png", Vector2(22, 22)) == null:
				_round_bullet(orb, 9.0, Color(0.45, 0.85, 1.0))
			orb.monitoring = false
			orb.modulate.a = 0.3
			var tw := orb.create_tween()
			tw.tween_interval(0.42)
			tw.tween_callback(func():
				orb.monitoring = true
				orb.modulate.a = 1.0
			)
			tw.tween_interval(0.9 / speed_mult)
			tw.tween_property(orb, "modulate:a", 0.0, 0.22)
			tw.tween_callback(orb.queue_free)
		await _wait(step_dt)
	if _dead(battle): return
	await _wait(0.65 / speed_mult)
	if _dead(battle): return
