# res://scripts/BossAttacks.gd
# Pattern builders for BossBattle.gd. Keeps all 15+ bullet/maze/shrink patterns modular.
class_name BossAttacks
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
			var orders := ["ICED OAT LATTE!", "NO FOAM!", "EXTRA HOT!", "DECAF ESPRESSO!", "2 PUMPS VANILLA!"]
			for i in range(6):
				if battle.is_turn_ended(): break
				var y_pos := randf_range(24.0, box.size.y - 36.0)
				_spawn_text_bullet(battle, Vector2(box.size.x, y_pos), Vector2(-170.0 * speed_mult, 0), Vector2(115, 22), 2.8, orders[i % orders.size()])
				await battle.get_tree().create_timer(0.82).timeout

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
			for wave in range(3):
				if battle.is_turn_ended(): break
				var bull_y := box.size.y * 0.72
				var bear_x := randf_range(70.0, box.size.x - 70.0)
				_flash_edge_arrow(battle, Vector2(18.0, bull_y), "▶", Color(0.25, 0.9, 0.45), 0.5)
				await _flash_edge_arrow(battle, Vector2(bear_x, 18.0), "▼", Color(1.0, 0.3, 0.3), 0.5)
				if battle.is_turn_ended(): break
				# Green Bull charges horizontally across bottom, Red Bear slams down from top
				_spawn_rect_bullet_to(battle, Vector2(-40, bull_y), Vector2(box.size.x + 40, bull_y), Vector2(68, 34), 1.35 / speed_mult, Color(0.25, 0.85, 0.4))
				_spawn_rect_bullet_to(battle, Vector2(bear_x, -30), Vector2(bear_x, box.size.y + 30), Vector2(46, 56), 1.25 / speed_mult, Color(0.95, 0.25, 0.25))
				await battle.get_tree().create_timer(1.5 / speed_mult).timeout

		"spreadsheet_rain":
			var cols := 7
			var col_w := box.size.x / float(cols)
			for wave in range(4):
				if battle.is_turn_ended(): break
				var safe_col := randi() % cols
				for c in range(cols):
					if c == safe_col or (debuffed and c == (safe_col + 1) % cols):
						continue
					var x_pos := (c + 0.5) * col_w
					_spawn_rect_bullet(battle, Vector2(x_pos, -14.0), Vector2(0, 185.0 * speed_mult), Vector2(col_w * 0.76, 26), 1.9, Color(0.95, 0.28, 0.28))
				await battle.get_tree().create_timer(1.05 / speed_mult).timeout

		"micromanage_shrink":
			var target_sz := Vector2(420, 260) * (0.82 if debuffed else 0.65)
			await battle.set_dodge_box_size(target_sz, 0.35)
			for i in range(6):
				if battle.is_turn_ended(): break
				var from_left := i % 2 == 0
				var start_pos := Vector2(0.0 if from_left else box.size.x, randf_range(20.0, box.size.y - 20.0))
				var end_pos := Vector2(box.size.x if from_left else 0.0, randf_range(20.0, box.size.y - 20.0))
				_spawn_rect_bullet_to(battle, start_pos, end_pos, Vector2(18, 18), 1.4 / speed_mult, Color(1.0, 0.35, 0.35))
				await battle.get_tree().create_timer(0.7).timeout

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
				var b := _spawn_rect_bullet_to(battle, c[0], c[1], bar_sz, 2.2 / speed_mult, Color(0.95, 0.25, 0.25, 0.9))
				var hold := battle.create_tween()
				hold.tween_interval(3.4)
				hold.tween_callback(b.queue_free)
			await battle.get_tree().create_timer(3.5).timeout

		"office_maze":
			battle.maze_cleared = false
			battle.soul_player.position = Vector2(38.0, box.size.y * 0.5)
			# Two vertical maze dividers with >= 68px vertical corridors for the 36px Soul
			_spawn_maze_wall(container, Vector2(140.0, 75.0), Vector2(18.0, 150.0))
			_spawn_maze_wall(container, Vector2(280.0, box.size.y - 75.0), Vector2(18.0, 150.0))

			var goal := Area2D.new()
			goal.position = Vector2(box.size.x - 42.0, box.size.y * 0.5)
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

			var elapsed := 0.0
			while elapsed < 7.0 and not battle.maze_cleared and not battle.is_turn_ended():
				elapsed += battle.get_process_delta_time()
				await battle.get_tree().process_frame

		"ceo_synergy":
			var center := box.size * 0.5
			for wave in range(3):
				if battle.is_turn_ended(): break
				var count := 6 if debuffed else 8
				for i in range(count):
					if i == wave % count: continue # Weave gap
					var ang := (float(i) / count) * TAU + wave * 0.4
					var start_pos := center + Vector2(cos(ang), sin(ang)) * 210.0
					var end_pos := center - Vector2(cos(ang), sin(ang)) * 180.0
					_spawn_rect_bullet_to(battle, start_pos, end_pos, Vector2(22, 22), 2.4 / speed_mult, Color(0.35, 0.72, 1.0))
				await battle.get_tree().create_timer(1.45).timeout

		"stock_shrink":
			await battle.set_dodge_box_size(Vector2(420, 260) * 0.75, 0.3)
			await _run_stock_line(battle, box, speed_mult * 1.15, 2)

		"infinity":
			# Continuous figure-8 (∞) lemniscate across the arena while player can leave the open top
			var center := Vector2(box.size.x * 0.5, box.size.y * 0.32)
			for step in range(28):
				if battle.is_turn_ended(): break
				var t := float(step) * 0.38
				var denom := 1.0 + sin(t) * sin(t)
				var x := 190.0 * cos(t) / denom
				var y := 130.0 * sin(t) * cos(t) / denom
				var orb := _create_bullet_area(battle, center + Vector2(x, y), Vector2(20, 20), Color(0.45, 0.8, 1.0))
				var fade := battle.create_tween()
				fade.tween_interval(1.35)
				fade.tween_property(orb, "modulate:a", 0.0, 0.25)
				fade.tween_callback(orb.queue_free)
				await battle.get_tree().create_timer(0.18).timeout
			await battle.get_tree().create_timer(0.8).timeout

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
		var holder := Node2D.new()
		var start_x := box.size.x + 20.0
		holder.position = Vector2(start_x, 0.0)
		battle.bullet_container.add_child(holder)

		var pts: Array[Vector2] = [
			Vector2(0, box.size.y * 0.72),
			Vector2(70, box.size.y * 0.25), # Rising (GREEN - safe)
			Vector2(140, box.size.y * 0.78), # Falling (RED - hurts)
			Vector2(210, box.size.y * 0.30), # Rising (GREEN - safe)
			Vector2(280, box.size.y * 0.75), # Falling (RED - hurts)
		]

		for i in range(pts.size() - 1):
			var p1 := pts[i]
			var p2 := pts[i + 1]
			var rising := p2.y < p1.y # Lower y = higher on screen
			var line := Line2D.new()
			line.points = PackedVector2Array([p1, p2])
			line.width = 8.0
			line.default_color = Color(0.22, 0.85, 0.42) if rising else Color(1.0, 0.28, 0.28)
			holder.add_child(line)

			# Only red falling segments have hitboxes!
			if not rising:
				var seg := Area2D.new()
				seg.collision_layer = 2
				seg.collision_mask = 1
				seg.position = (p1 + p2) * 0.5
				seg.rotation = (p2 - p1).angle()
				var col := CollisionShape2D.new()
				var rect := RectangleShape2D.new()
				rect.size = Vector2(p1.distance_to(p2), 10.0)
				col.shape = rect
				seg.add_child(col)
				seg.body_entered.connect(func(body: Node2D):
					if body == battle.soul_player:
						battle.damage_player(battle.enemy_data.get("damage", 15))
				)
				holder.add_child(seg)

		var dur := 2.4 / speed_mult
		var tw := battle.create_tween()
		tw.tween_property(holder, "position:x", -310.0, dur)
		tw.tween_callback(holder.queue_free)
		await battle.get_tree().create_timer(dur * 0.85).timeout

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
	var tw := battle.create_tween()
	tw.tween_property(area, "position", pos + vel * lifetime, lifetime)
	tw.tween_callback(area.queue_free)
	return area

static func _spawn_rect_bullet_to(battle: Control, start_pos: Vector2, end_pos: Vector2, box_size: Vector2, duration: float, color: Color) -> Area2D:
	var area := _create_bullet_area(battle, start_pos, box_size, color)
	var tw := battle.create_tween()
	tw.tween_property(area, "position", end_pos, duration)
	tw.tween_callback(area.queue_free)
	return area

static func _spawn_text_bullet(battle: Control, pos: Vector2, vel: Vector2, box_size: Vector2, lifetime: float, text_label: String) -> void:
	var area := Area2D.new()
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 1

	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	area.add_child(col)

	var lbl := Label.new()
	lbl.text = text_label
	lbl.position = -box_size / 2.0
	area.add_child(lbl)

	area.body_entered.connect(func(body: Node2D):
		if body == battle.soul_player:
			battle.damage_player(battle.enemy_data.get("damage", 15))
	)
	battle.bullet_container.add_child(area)

	var tw := battle.create_tween()
	tw.tween_property(area, "position", pos + vel * lifetime, lifetime)
	tw.tween_callback(area.queue_free)

static func _flash_warning_lane(battle: Control, pos: Vector2, box_size: Vector2, duration: float) -> void:
	var warn := ColorRect.new()
	warn.size = box_size
	warn.position = pos - box_size * 0.5
	warn.color = Color(1.0, 0.85, 0.2, 0.35)
	warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.bullet_container.add_child(warn)
	var tw := battle.create_tween()
	tw.tween_property(warn, "color:a", 0.7, duration * 0.5)
	tw.tween_property(warn, "color:a", 0.2, duration * 0.5)
	await tw.finished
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
