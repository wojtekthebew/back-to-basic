
# res://scripts/BossAttacks.gd
# Pattern builders for BossBattle.gd. Keeps all 15+ bullet/maze/shrink patterns modular.
extends RefCounted

static func run_pattern(battle: Control, pattern: String, debuffed: bool) -> void:
	var box: Panel = battle.dodge_box
	var container: Node2D = battle.bullet_container
	var speed_mult: float = 0.75 if debuffed else 1.0

	match pattern:
		"janitor_wipe":
			await battle.get_tree().create_timer(0.55).timeout
			_spawn_rect_bullet(battle, Vector2(box.size.x * 0.5, -10.0), Vector2(0, 240), box.size, 1.5, Color(0.55, 0.85, 1.0, 0.9))
			await battle.get_tree().create_timer(1.6).timeout

		"flashlight_sweep":
			for pass_idx in range(2):
				if battle.is_turn_ended(): break
				var from_left := pass_idx % 2 == 0
				var beam_w := 56.0
				var beam_h := box.size.y * 0.72
				var y_pos := (box.size.y * 0.5) if from_left else (box.size.y * 0.45)
				var start_x := -beam_w if from_left else box.size.x + beam_w
				var end_x := box.size.x + beam_w if from_left else -beam_w
				var dur := 2.1 / speed_mult
				_spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(beam_w, beam_h), dur, Color(1.0, 0.92, 0.3, 0.82))
				await battle.get_tree().create_timer(dur + 0.25).timeout

		"spinning_baton":
			for pass_idx in range(2):
				if battle.is_turn_ended(): break
				var from_left := pass_idx % 2 == 0
				var start_x := -30.0 if from_left else box.size.x + 30.0
				var end_x := box.size.x + 30.0 if from_left else -30.0
				var y_pos := box.size.y * (0.38 if pass_idx == 0 else 0.65)
				var baton := _spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(92, 16), 2.2 / speed_mult, Color(0.75, 0.8, 0.88))
				var spin := battle.create_tween()
				spin.tween_property(baton, "rotation", TAU * 3.0 * (1.0 if from_left else -1.0), 2.2 / speed_mult)
				await battle.get_tree().create_timer(2.35 / speed_mult).timeout

		"baton_sweep":
			for i in range(3):
				if battle.is_turn_ended(): break
				var y_pos := randf_range(36.0, box.size.y - 36.0)
				await _flash_warning_lane(battle, Vector2(box.size.x * 0.5, y_pos), Vector2(box.size.x, 32.0), 0.5)
				if battle.is_turn_ended(): break
				var from_left := i % 2 == 0
				var start_x := -40.0 if from_left else box.size.x + 40.0
				var end_x := box.size.x + 40.0 if from_left else -40.0
				_spawn_rect_bullet_to(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(76, 24), 0.75 / speed_mult, Color(0.95, 0.35, 0.35))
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
					var start_x: float = -60.0 if from_left else box.size.x + 60.0
					var end_x: float = box.size.x + 60.0 if from_left else -60.0
					_spawn_text_bullet(battle, Vector2(start_x, y_pos), Vector2(end_x, y_pos), Vector2(104, 34), 2.0 / speed_mult, orders[(i + n) % orders.size()])
				await battle.get_tree().create_timer(0.8 / speed_mult).timeout
			await battle.get_tree().create_timer(1.4 / speed_mult).timeout

		"paper_jam":
			var papers: Array[Dictionary] = []
			for i in range(5):
				var p_area := _create_bullet_area(battle, Vector2(randf_range(40, box.size.x - 40), randf_range(30, 80)), Vector2(22, 22), Color(0.94, 0.94, 0.9))
				var vx := (145.0 if i % 2 == 0 else -145.0) * speed_mult
				var vy := randf_range(115.0, 165.0) * speed_mult
				papers.append({"node": p_area, "vel": Vector2(vx, vy)})
			var elapsed := 0.0
			while elapsed < 4.8 and not battle.is_turn_ended():
				var dt: float = battle.get_process_delta_time()
				elapsed += dt
				for p in papers:
					var n: Area2D = p["node"]
					if not is_instance_valid(n): continue
					n.position += p["vel"] * dt
					n.rotation += 3.5 * dt
					if n.position.x < 12.0 or n.position.x > box.size.x - 12.0:
						p["vel"].x *= -1.0
						n.position.x = clampf(n.position.x, 12.0, box.size.x - 12.0)
					if n.position.y < 12.0 or n.position.y > box.size.y - 12.0:
						p["vel"].y *= -1.0
						n.position.y = clampf(n.position.y, 12.0, box.size.y - 12.0)
				await battle.get_tree().process_frame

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
					await _telegraph_charge(battle, Vector2(box.size.x * 0.5, half_y), Vector2(box.size.x, sz.y), start, finish, sz, Color(0.25, 0.85, 0.4), 0.45 / speed_mult)
				else:
					# BEAR: owns the left or right half, slams down
					var half_x: float = box.size.x * (0.25 if randf() < 0.5 else 0.75)
					var sz := Vector2(box.size.x * 0.46, box.size.y * 0.48)
					var start := Vector2(half_x, -sz.y * 0.5 - 12.0)
					var finish := Vector2(half_x, box.size.y + sz.y)
					await _telegraph_charge(battle, Vector2(half_x, box.size.y * 0.5), Vector2(sz.x, box.size.y), start, finish, sz, Color(0.95, 0.25, 0.25), 0.4 / speed_mult)
				await battle.get_tree().create_timer(0.35).timeout

		"spreadsheet_rain":
			var cols := 7
			var col_w: float = box.size.x / float(cols)
			var safe_col := randi() % cols
			for wave in range(4):
				if battle.is_turn_ended(): break
				safe_col = clampi(safe_col + randi_range(-2, 2), 0, cols - 1) # Never teleports across the box
				var safe_cols: Array[int] = [safe_col]
				if debuffed:
					safe_cols.append((safe_col + 1) % cols)
				for c in range(cols):
					if not safe_cols.has(c):
						_flash_warning_lane(battle, Vector2((c + 0.5) * col_w, box.size.y * 0.5), Vector2(col_w * 0.76, box.size.y), 0.8)
				await battle.get_tree().create_timer(0.85).timeout
				if battle.is_turn_ended(): break
				var fall_time: float = (box.size.y + 40.0) / (170.0 * speed_mult)
				for c in range(cols):
					if safe_cols.has(c): continue
					var x_pos: float = (c + 0.5) * col_w
					_spawn_rect_bullet_to(battle, Vector2(x_pos, -14.0), Vector2(x_pos, box.size.y + 26.0), Vector2(col_w * 0.76, 26), fall_time, Color(0.95, 0.28, 0.28))
				await battle.get_tree().create_timer(fall_time + 0.3).timeout

		"micromanage_shrink":
			await battle.set_dodge_box_size(Vector2(420, 260) * (0.82 if debuffed else 0.68), 0.35)
			for i in range(6):
				if battle.is_turn_ended(): break
				if i == 3:
					await battle.set_dodge_box_size(Vector2(420, 260) * (0.74 if debuffed else 0.56), 0.35)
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
				# Plus one drifting sticky note so standing still is never free
				var y_a := randf_range(20.0, box.size.y - 20.0)
				var y_b := randf_range(20.0, box.size.y - 20.0)
				_spawn_rect_bullet_to(battle, Vector2(0.0 if horizontal else box.size.x, y_a), Vector2(box.size.x if horizontal else 0.0, y_b), Vector2(18, 18), 1.4 / speed_mult, Color(1.0, 0.6, 0.2))
				await battle.get_tree().create_timer(0.5).timeout
			await battle.get_tree().create_timer(0.9).timeout

		"corner_push":
			var target_sz := Vector2(420, 260) * (0.86 if debuffed else 0.75)
			await battle.set_dodge_box_size(target_sz, 0.3)
			var w := box.size.x
			var h := box.size.y
			var bar_sz := Vector2(w * 0.42, h * 0.42)
			var corners := [
				[Vector2(-bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(bar_sz.x * 0.42, bar_sz.y * 0.42)],
				[Vector2(w + bar_sz.x * 0.5, -bar_sz.y * 0.5), Vector2(w - bar_sz.x * 0.42, bar_sz.y * 0.42)],
				[Vector2(-bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(bar_sz.x * 0.42, h - bar_sz.y * 0.42)],
				[Vector2(w + bar_sz.x * 0.5, h + bar_sz.y * 0.5), Vector2(w - bar_sz.x * 0.42, h - bar_sz.y * 0.42)],
			]
			for c in corners:
				var b := _create_bullet_area(battle, c[0] as Vector2, bar_sz, Color(0.95, 0.25, 0.25, 0.9))
				b.create_tween().tween_property(b, "position", c[1] as Vector2, 2.2 / speed_mult)
				_free_after(b, 3.4)
			await battle.get_tree().create_timer(3.5).timeout

		"office_maze":
			battle.maze_cleared = false
			var w: float = box.size.x
			var h: float = box.size.y
			battle.soul_player.position = battle.box_to_view(Vector2(38.0, h * 0.5))
			# Each wall is [x, top, bottom] as fractions of the box
			var layouts := [
				[[0.33, 0.0, 0.58], [0.67, 0.42, 1.0]], # Zigzag (your original)
				[[0.33, 0.42, 1.0], [0.67, 0.0, 0.58]], # Mirrored zigzag
				[[0.30, 0.0, 0.64], [0.52, 0.36, 1.0], [0.74, 0.0, 0.64]], # Triple weave
				[[0.33, 0.0, 0.08], [0.33, 0.38, 1.0], [0.67, 0.0, 0.62], [0.67, 0.92, 1.0]], # Doorways
				[[0.28, 0.0, 0.28], [0.28, 0.72, 1.0], [0.50, 0.25, 0.75], [0.72, 0.0, 0.28], [0.72, 0.72, 1.0]], # Cubicles
			]
			var layout: Array = layouts[randi() % layouts.size()]
			for wall in layout:
				var top: float = wall[1] * h
				var bottom: float = wall[2] * h
				_spawn_maze_wall(container, Vector2(wall[0] * w, (top + bottom) * 0.5), Vector2(18.0, bottom - top))

			var goal := Area2D.new()
			goal.position = Vector2(w - 42.0, h * 0.5)
			goal.collision_layer = 2
			goal.collision_mask = 1
			var g_col := CollisionShape2D.new()
			var g_rect := RectangleShape2D.new()
			g_rect.size = Vector2(44, 56)
			g_col.shape = g_rect
			goal.add_child(g_col)
			var g_vis := ColorRect.new()
			g_vis.size = Vector2(44, 56)
			g_vis.position = -g_vis.size * 0.5
			g_vis.color = Color(0.2, 0.88, 0.42, 0.85)
			goal.add_child(g_vis)
			var g_lbl := Label.new()
			g_lbl.text = "GOAL"
			g_lbl.position = Vector2(-18, -10)
			goal.add_child(g_lbl)
			goal.body_entered.connect(func(body: Node2D):
				if body == battle.soul_player:
					battle.maze_cleared = true
			)
			container.add_child(goal)

			await _run_death_wall(battle, box, 48.0 * speed_mult, 1.2, 8.0)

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
# HELPERS
# ==============================================================================
static func _run_stock_line(battle: Control, box: Panel, speed_mult: float, waves: int) -> void:
	for w in range(waves):
		if battle.is_turn_ended(): break
		var h: float = box.size.y
		var holder := Node2D.new()
		battle.bullet_container.add_child(holder)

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
				if rect:
					rect.size.x = maxf(a.distance_to(tip), 1.0)
					col.position = (a + tip) * 0.5

		if not is_instance_valid(holder): return
		await battle.get_tree().create_timer(0.6).timeout
		if is_instance_valid(holder):
			holder.queue_free()
		await battle.get_tree().create_timer(0.3).timeout

static func _telegraph_charge(battle: Control, warn_pos: Vector2, warn_size: Vector2, start: Vector2, finish: Vector2, size: Vector2, color: Color, charge_time: float) -> void:
	await _flash_warning_lane(battle, warn_pos, warn_size, 0.8, color)
	if battle.is_turn_ended(): return
	var beast := _create_bullet_area(battle, start, size, color) # Waits just outside the box
	beast.monitoring = false
	_flash_warning_lane(battle, warn_pos, warn_size, 0.7, color)
	await battle.get_tree().create_timer(0.7).timeout
	if battle.is_turn_ended() or not is_instance_valid(beast): return
	beast.monitoring = true
	var tw := beast.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(beast, "position", finish, charge_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(beast.queue_free)
	await battle.get_tree().create_timer(charge_time).timeout

static func _run_death_wall(battle: Control, box: Panel, speed: float, delay: float, time_limit: float) -> void:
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
	while elapsed < time_limit and not battle.maze_cleared and not battle.is_turn_ended():
		await battle.get_tree().physics_frame
		if not is_instance_valid(zone): return
		var dt: float = battle.get_physics_process_delta_time()
		elapsed += dt
		cooldown -= dt
		var width: float = clampf((elapsed - delay) * speed, 0.0, box.size.x)
		rect.size = Vector2(maxf(width, 1.0), box.size.y)
		col.position = Vector2(width * 0.5, box.size.y * 0.5)
		col.disabled = width <= 0.0
		vis.size = Vector2(width, box.size.y)
		# Standing inside keeps hurting, not just on entry
		if cooldown <= 0.0 and zone.overlaps_body(battle.soul_player):
			battle.damage_player(battle.enemy_data.get("damage", 15))
			cooldown = 0.7

static func _run_infinity(battle: Control, box: Panel, y_frac: float) -> void:
	var center := Vector2(box.size.x * 0.5, box.size.y * y_frac)
	for step in range(28):
		if battle.is_turn_ended(): break
		var t := float(step) * 0.38
		var denom := 1.0 + sin(t) * sin(t)
		var x: float = box.size.x * 0.45 * cos(t) / denom
		var y: float = box.size.y * 0.55 * sin(t) * cos(t) / denom
		var orb := _create_bullet_area(battle, center + Vector2(x, y), Vector2(20, 20), Color(0.45, 0.8, 1.0))
		orb.monitoring = false # Faint and harmless for 0.25s, then live
		orb.modulate.a = 0.3
		var tw := orb.create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func():
			orb.monitoring = true
			orb.modulate.a = 1.0
		)
		tw.tween_interval(1.1)
		tw.tween_property(orb, "modulate:a", 0.0, 0.25)
		tw.tween_callback(orb.queue_free)
		await battle.get_tree().create_timer(0.18).timeout
	await battle.get_tree().create_timer(0.8).timeout

static func _free_after(node: Node, seconds: float) -> void:
	var tw := node.create_tween() # Bound to the node, so it dies with it
	tw.tween_interval(seconds)
	tw.tween_callback(node.queue_free)

static func _create_bullet_area(battle: Control, pos: Vector2, box_size: Vector2, color: Color) -> Area2D:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 1

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	area.add_child(col)

	var visual := ColorRect.new()
	visual.size = box_size
	visual.position = -box_size / 2.0
	visual.color = color
	area.add_child(visual)

	area.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	battle.bullet_container.add_child(area)
	return area

static func _spawn_rect_bullet(battle: Control, pos: Vector2, vel: Vector2, box_size: Vector2, lifetime: float, color: Color) -> Area2D:
	var area := _create_bullet_area(battle, pos, box_size, color)
	var tw := area.create_tween()
	tw.tween_property(area, "position", pos + vel * lifetime, lifetime)
	tw.tween_callback(area.queue_free)
	return area

static func _spawn_rect_bullet_to(battle: Control, start_pos: Vector2, end_pos: Vector2, box_size: Vector2, duration: float, color: Color) -> Area2D:
	var area := _create_bullet_area(battle, start_pos, box_size, color)
	var tw := area.create_tween()
	tw.tween_property(area, "position", end_pos, duration)
	tw.tween_callback(area.queue_free)
	return area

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
	# Wait on a timer: if the turn cleanup frees the rect, this still resumes
	await battle.get_tree().create_timer(duration).timeout
	if is_instance_valid(warn):
		warn.queue_free()

static func _flash_edge_arrow(battle: Control, pos: Vector2, arrow: String, color: Color, duration: float) -> void:
	var lbl := Label.new()
	lbl.text = arrow
	lbl.modulate = color
	lbl.position = pos - Vector2(8, 12)
	battle.bullet_container.add_child(lbl)
	await battle.get_tree().create_timer(duration).timeout
	if is_instance_valid(lbl):
		lbl.queue_free()

static func _spawn_maze_wall(container: Node2D, pos: Vector2, box_size: Vector2) -> void:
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
	container.add_child(wall)
