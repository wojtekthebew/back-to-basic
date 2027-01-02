# res://scripts/attacks/manager_attacks.gd
# Attack builders for Manager fight (includes TaskDock & Office Maze death wall).
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

static func run_coffee_orders(battle: Control, box: Panel, speed_mult: float, debuffed: bool, rush_mode: bool) -> void:
	var orders := ["ICED LATTE!", "NO FOAM!", "EXTRA HOT!", "DECAF!", "2x VANILLA!"]
	var lane_h: float = box.size.y / 4.0
	var waves := 4 if rush_mode else 5
	for i in range(waves):
		if H._dead(battle): break
		var lanes := [0, 1, 2, 3]
		lanes.shuffle()
		var count := 1 if (i < 2 or debuffed) else 2 # Rush hour after the 2nd order
		for n in range(count):
			H._flash_warning_lane(battle, Vector2(box.size.x * 0.5, (lanes[n] + 0.5) * lane_h), Vector2(box.size.x, lane_h - 8.0), 0.55)
		await H._wait(0.6)
		if H._dead(battle): break
		for n in range(count):
			var y_pos: float = (lanes[n] + 0.5) * lane_h
			var from_left := (i + n) % 2 == 1
			var start_x: float = -80.0 if from_left else box.size.x + 80.0
			var end_x: float = box.size.x + 80.0 if from_left else -80.0
			H._spawn_coffee_order(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), 2.0 / speed_mult, orders[(i + n) % orders.size()], lane_h)
		FX.sfx("res://assets/audio/sfx/Manager_Coffee-attacks.wav", -5.0)
		if rush_mode and (i == 1 or i == 3):
			var is_cyan := i == 1
			var sweep_dur := 1.55 / speed_mult
			var col := Color(0.18, 0.90, 1.0, 0.86) if is_cyan else Color(1.0, 0.56, 0.14, 0.86)
			var sx := -22.0 if is_cyan else box.size.x + 22.0
			var ex := box.size.x + 22.0 if is_cyan else -22.0
			var bar := H._create_bullet_area(battle, Vector2(sx, box.size.y * 0.5), Vector2(32.0, box.size.y), col)
			bar.set_meta("color_mode", "cyan" if is_cyan else "orange")
			if battle.has_method("register_color_bullet"):
				battle.register_color_bullet(bar)
			var clbl := FX.outlined_label("ON HOLD! FREEZE" if is_cyan else "STAND-UP! MOVE!", 11, col.lightened(0.45))
			clbl.position = Vector2(-50, -10)
			bar.add_child(clbl)
			await H._telegraph_and_sweep(battle, bar, Vector2(ex, box.size.y * 0.5), sweep_dur)
			if H._dead(battle): return
		await H._wait((1.05 if rush_mode else 0.8) / speed_mult)
	if H._dead(battle): return
	await H._wait(1.4 / speed_mult)

static func run_micromanage_shrink(battle: Control, box: Panel, container: Node2D, speed_mult: float, debuffed: bool, is_calendar: bool) -> void:
	FX.sfx("res://assets/audio/sfx/Manager_Shelf-attack.wav", -5.0)
	var cal_labels := ["15m SYNC", "1-on-1", "OVERBOOKED", "QUICK CHECK", "KPI ALIGN", "SYNC!"]
	var base_sz := Vector2(420, 260) * (0.82 if debuffed else 0.68)
	var small_sz := Vector2(420, 260) * (0.74 if debuffed else 0.56)
	var offsets := [Vector2(-105, -24), Vector2(105, 22), Vector2(-90, 26), Vector2(95, -22)]
	var cur_sz := base_sz
	await battle.set_dodge_box(offsets[0], cur_sz, 0.3)
	if H._dead(battle): return
	var checks := (4 if debuffed else 5) if is_calendar else 6
	for i in range(checks):
		if i == 3:
			cur_sz = small_sz
		await battle.set_dodge_box(offsets[i % offsets.size()], cur_sz, 0.28)
		if H._dead(battle): return
		var aim := Node2D.new()
		container.add_child(aim)
		var b_lbl: String = cal_labels[i % cal_labels.size()] if is_calendar else ""
		await _micromanage_strike(battle, aim, i, debuffed, speed_mult, b_lbl)
		if is_instance_valid(aim): aim.queue_free()
		if H._dead(battle): return
		await H._wait(0.42 / speed_mult)
		if H._dead(battle): return
	await H._wait(0.8 / speed_mult)
	if H._dead(battle): return

static func run_corner_push(battle: Control, box: Panel, speed_mult: float, debuffed: bool, labeled_blocks: bool) -> void:
	var target_sz := Vector2(420, 260) * (0.86 if debuffed else 0.75)
	await battle.set_dodge_box_size(target_sz, 0.3)
	if H._dead(battle) or not is_instance_valid(box): return
	var w := box.size.x
	var h := box.size.y
	var bar_sz := Vector2(w * 0.47, h * 0.47)
	var gap_half := 48.0 if debuffed else 40.0
	var pockets: Array[Vector2] = [Vector2(-38.0, -22.0), Vector2(38.0, 22.0), Vector2(-30.0, 24.0)]
	var block_tags := ["SYNC", "RETRO", "1-on-1", "ALIGN"]
	var waves := (2 if debuffed else 3) if labeled_blocks else 2
	var push_dur := 1.22 / speed_mult
	for wave_idx in range(waves):
		if H._dead(battle): break
		var pc: Vector2 = Vector2(w * 0.5, h * 0.5) + pockets[wave_idx % pockets.size()]
		if labeled_blocks:
			var slot_lbl := FX.outlined_label("FREE SLOT", 11, Color(0.35, 1.0, 0.55))
			slot_lbl.position = pc + Vector2(-34, -10)
			battle.bullet_container.add_child(slot_lbl)
			H._free_after(slot_lbl, push_dur + 0.3)
		H._flash_warning_lane(battle, pc, Vector2(gap_half * 2.0, gap_half * 2.0), 0.35, Color(0.25, 0.95, 0.45))
		var corners := [
			[Vector2(-bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
			[Vector2(w + bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y - gap_half - bar_sz.y * 0.5)],
			[Vector2(-bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x - gap_half - bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
			[Vector2(w + bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(pc.x + gap_half + bar_sz.x * 0.5, pc.y + gap_half + bar_sz.y * 0.5)],
		]
		for c_idx in range(corners.size()):
			var c: Array = corners[c_idx]
			var b := H._create_bullet_area(battle, c[0] as Vector2, bar_sz, Color(0.95, 0.25, 0.25, 0.9))
			H._binder_stack(b, bar_sz)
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
		await H._wait(push_dur + 0.45)
	if H._dead(battle): return
	if labeled_blocks:
		FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -5.0)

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
		await H._tree().process_frame
		if H._dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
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
		box_size = battle.dodge_box.size
		lane_sz = Vector2(box_size.x, 34.0) if horizontal else Vector2(34.0, box_size.y)
		half_lane = lane_sz * 0.5
		lane_pos = dot.position.clamp(half_lane, box_size - half_lane)
		H.boss_act(battle, "point")
		dot.modulate.a = 1.0
		dot.create_tween().tween_property(dot, "scale", Vector2.ONE * 0.65, 0.08 / speed_mult)
		FX.ping(aim, dot.position, tint, 26.0, warning_time, 3.0)
		FX.pop_text(aim, dot.position + Vector2(0, -21), block_label if block_label != "" else "LOCKED", tint.lightened(0.5), 12, 8.0, warning_time * 0.5)
		await H._flash_warning_lane(battle, lane_pos, lane_sz, warning_time, tint)
		if H._dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
		if change_target:
			box_size = battle.dodge_box.size
			H.boss_act(battle, "windup")
			FX.pop_text(battle.bullet_container, Vector2(box_size.x * 0.5, -24), "Actually... THIS one.", tint.lightened(0.5), 16, 12.0, 0.6 / speed_mult)
			var new_target: Vector2 = battle.view_to_box(battle.soul_player.position)
			var jump_time := 0.15 / speed_mult
			dot.modulate.a = 0.65
			var jump := dot.create_tween().set_parallel(true)
			jump.tween_property(dot, "position", new_target, jump_time).set_trans(Tween.TRANS_SINE)
			jump.tween_property(dot, "scale", Vector2.ONE, jump_time)
			await H._wait(jump_time)
			if H._dead(battle) or not is_instance_valid(aim) or aim.is_queued_for_deletion(): return
			dot.position = new_target

	box_size = battle.dodge_box.size
	lane_sz = Vector2(box_size.x, 34.0) if horizontal else Vector2(34.0, box_size.y)
	half_lane = lane_sz * 0.5
	lane_pos = lane_pos.clamp(half_lane, box_size - half_lane)
	var strike := H._create_bullet_area(battle, lane_pos, lane_sz, Color(1.0, 0.35, 0.35))
	var half_len: float = half_lane.x if horizontal else half_lane.y
	var la := Vector2(-half_len, 0) if horizontal else Vector2(0, -half_len)
	H._laser_skin(strike, la, -la, 28.0, Color(1.0, 0.12, 0.18), 0.25)
	if block_label != "":
		var bl := FX.outlined_label(block_label, 12, Color(1.0, 0.94, 0.6))
		bl.position = -lane_sz * 0.5
		bl.size = lane_sz
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		strike.add_child(bl)
	FX.burst(battle.bullet_container, lane_pos + la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
	FX.burst(battle.bullet_container, lane_pos - la, Color(1.0, 0.3, 0.3), 10, 160.0, 4.0, 0.3)
	H._free_after(strike, 0.25)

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
		H._spawn_maze_wall(container, Vector2(0.32 * w, 0.31 * h), Vector2(18.0, 0.62 * h))
		H._spawn_maze_wall(container, Vector2(0.64 * w, 0.69 * h), Vector2(18.0, 0.62 * h))
		card_pos = Vector2(0.84 * w, 0.82 * h)
		goal_pos = Vector2(w - 38.0, 44.0)
		wall_dir = "left"
	elif layout_idx == 1:
		# Reverse Run Right -> Left
		start_pos = Vector2(w - 34.0, h - 46.0)
		H._spawn_maze_wall(container, Vector2(0.68 * w, 0.69 * h), Vector2(18.0, 0.62 * h))
		H._spawn_maze_wall(container, Vector2(0.34 * w, 0.31 * h), Vector2(18.0, 0.62 * h))
		card_pos = Vector2(0.16 * w, 0.82 * h)
		goal_pos = Vector2(38.0, 44.0)
		wall_dir = "right"
	elif layout_idx == 2:
		# Bottom -> Top Ascent
		start_pos = Vector2(0.16 * w, h - 32.0)
		H._spawn_maze_wall(container, Vector2(0.325 * w, 0.66 * h), Vector2(0.65 * w, 16.0))
		H._spawn_maze_wall(container, Vector2(0.675 * w, 0.34 * h), Vector2(0.65 * w, 16.0))
		card_pos = Vector2(0.86 * w, 34.0)
		goal_pos = Vector2(44.0, 34.0)
		wall_dir = "bottom"
	else:
		# Center Blockade (thin divider, no projectiles)
		start_pos = Vector2(36.0, h * 0.5)
		var divider := Vector2(0.48 * w, h * 0.5)
		for offset in [-50.0, 50.0]:
			H._spawn_maze_wall(container, divider + Vector2(0, offset), Vector2(16, 28))
		shortcut = H._spawn_maze_wall(container, divider, Vector2(16, 72))
		shortcut.modulate = Color(1.0, 0.84, 0.45)
		H._spawn_maze_wall(container, Vector2(0.24 * w, 0.18 * h), Vector2(16.0, 0.36 * h))
		H._spawn_maze_wall(container, Vector2(0.74 * w, 0.82 * h), Vector2(16.0, 0.36 * h))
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
		if not is_instance_valid(battle) or not is_instance_valid(card):
			return
		if body == battle.soul_player and not H._dead(battle) and not state["keycard_got"]:
			FX.ping(card, Vector2.ZERO, gold, 40.0, 0.45 / speed_mult)
	)
	var bob := card.create_tween().set_loops()
	bob.tween_property(card, "position:y", card_pos.y - 5.0, 0.4 / speed_mult).set_trans(Tween.TRANS_SINE)
	bob.tween_property(card, "position:y", card_pos.y + 5.0, 0.4 / speed_mult).set_trans(Tween.TRANS_SINE)
	FX.trail(card, Color(1.0, 0.95, 0.5, 0.8), 10, 3.0, 0.5, 25.0) # sparkle
	container.add_child(card)

	card.body_entered.connect(func(body: Node2D):
		if not is_instance_valid(battle) or not is_instance_valid(container):
			return
		if body == battle.soul_player and not H._dead(battle) and not state["keycard_got"]:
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
		if not is_instance_valid(battle) or not is_instance_valid(goal):
			return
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
		await H._wait(1.65)
		if is_instance_valid(cues):
			cues.queue_free()
		if H._dead(battle): return

	var delay := 1.5
	var spd := 42.0 * speed_mult
	if wall_dir == "bottom":
		spd *= box.size.y / maxf(box.size.x, 1.0)
	await _run_death_wall(battle, box, spd, delay / speed_mult, 10.5 / speed_mult, wall_dir)
	if H._dead(battle): return

# Each dock follows its box edge as Scope Creep reshapes the box.
class TaskDock extends Node2D:
	var battle: Control
	var column: int
	var top: bool
	var card_size: Vector2

	func fit_box() -> void:
		if not is_instance_valid(battle) or not is_instance_valid(battle.dodge_box):
			return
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
		await H._wait(resize_t)
		if H._dead(battle): return
		if not docks.is_empty():
			for dock in docks:
				if is_instance_valid(dock) and not dock.is_queued_for_deletion():
					var pulse := dock.create_tween()
					pulse.tween_property(dock, "modulate:a", 0.85, 0.35)
			await H._wait(0.35)
			if H._dead(battle): return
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
			if is_instance_valid(box):
				box.resized.connect(dock.fit_box)
				dock.tree_exiting.connect(func() -> void:
					if is_instance_valid(box) and is_instance_valid(dock) and box.resized.is_connected(dock.fit_box):
						box.resized.disconnect(dock.fit_box)
				, CONNECT_ONE_SHOT)
			dock.fit_box()
			var warn_t := 0.38 / speed_mult
			H._flash_warning_lane(battle, dock.position, dock.card_size * dock.scale, warn_t)
			await H._wait(warn_t)
			if H._dead(battle): return
			if not is_instance_valid(dock) or dock.is_queued_for_deletion(): continue
			var start := Vector2.UP * dock.card_size.y if dock.top else Vector2.DOWN * dock.card_size.y
			var task := H._create_bullet_area(battle, start, dock.card_size, Color(0.96, 0.28, 0.28), dock)
			H._task_card(task, kind)
			var slide := task.create_tween()
			slide.tween_property(task, "position", Vector2.ZERO, 0.44 / speed_mult).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			await H._wait(0.48 / speed_mult)
			if H._dead(battle): return
			if is_instance_valid(dock) and not dock.is_queued_for_deletion():
				FX.pop_text(battle.bullet_container, dock.position, "+1 TASK", Color(1.0, 0.86, 0.3), 14)
	await H._wait(0.65 / speed_mult)
	if H._dead(battle): return
	var fade_t := 0.3 / speed_mult
	for dock in docks:
		if is_instance_valid(dock) and not dock.is_queued_for_deletion():
			var dt := dock.create_tween()
			dt.tween_property(dock, "modulate:a", 0.0, fade_t)
			dt.tween_callback(dock.queue_free)
	await H._wait(fade_t)
	if H._dead(battle): return
	await H._tree().process_frame # Flush queued docks before the next move.
	if H._dead(battle): return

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
	while elapsed < time_limit and not battle.maze_cleared and not H._dead(battle):
		await H._tree().physics_frame
		if H._dead(battle) or not is_instance_valid(zone): return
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
