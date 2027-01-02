# res://scripts/attacks/ceo_attacks.gd
# Attack builders for C.E.O. fight.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

static func run_ceo_synergy(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	# Pinwheel: orbs skim past an "eye" instead of all meeting on one point
	var center: Vector2 = box.size * 0.5
	var offsets := [Vector2(-80, 0), Vector2(80, 20), Vector2(0, -25)]
	offsets.shuffle()
	for wave in range(3):
		if H._dead(battle): break
		var eye: Vector2 = center + offsets[wave]
		H._flash_warning_lane(battle, eye, Vector2(52, 52), 1.0, Color(0.3, 1.0, 0.5))
		await H._wait(1.0)
		if H._dead(battle): break
		var count := 6 if debuffed else 8
		var dur: float = 2.4 / speed_mult
		for i in range(count):
			var dir := Vector2.from_angle((float(i) / count) * TAU + wave * 0.4)
			var side := dir.orthogonal() * 70.0 # Miss distance: raise = easier
			var coin_b := H._spawn_rect_bullet_to(battle, eye + side + dir * 260.0, eye + side - dir * 260.0, Vector2(22, 22), dur, Color(0.35, 0.72, 1.0))
			if FX.skin(coin_b, "res://assets/Bitcoin 32.png", Vector2(26, 26)) == null:
				H._round_bullet(coin_b, 11.0, Color(0.35, 0.72, 1.0))
		await H._wait(dur * 0.85)

static func _run_layoffs(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var waves := 2 if debuffed else 3
	var col_w := box.size.x / 3.0
	var prev_safe := clampi(int(battle.view_to_box(battle.soul_player.position).x / col_w), 0, 2)
	for wave in range(waves):
		if H._dead(battle): return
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
		if H._dead(battle): return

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
				H._flash_warning_lane(battle, pos, sz, warn_t + (rows - 1) * row_gap + fall_t, Color(0.3, 1.0, 0.45), "SAFE")
			else:
				H._flash_warning_lane(battle, pos, sz, warn_t, Color(1.0, 0.4, 0.65))
		await H._wait(warn_t)
		if H._dead(battle): return

		for row in range(rows):
			if row > 0:
				await H._wait(row_gap)
				if H._dead(battle): return
			for c in range(count):
				if c == safe: continue
				for k in range(3):
					var x := (c + (k + randf_range(0.15, 0.85)) / 3.0) * col_w
					_spawn_pink_slip(battle, x, false, false, box.size.x, box.size.y, fall_t)
		await H._wait(fall_t)
		if H._dead(battle): return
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
				await H._wait(ptr_t)
				if is_instance_valid(strip): strip.queue_free()
				if is_instance_valid(crop_lbl): crop_lbl.queue_free()
				if is_instance_valid(ptr): ptr.queue_free()
				if H._dead(battle): return
			# Keep the far wall fixed while the old SAFE column disappears.
			offset_x += col_w * (0.5 if safe_left else -0.5)
			FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -7.0)
			FX.pop_text(battle.bullet_container, box.size * 0.5, "CROPPED!" if show_crop_cursor else "RESTRUCTURED!", Color(1.0, 0.6, 0.8), 18)
			var cut_t := 0.24 / speed_mult
			await battle.set_dodge_box(Vector2(offset_x, 0.0), box.size - Vector2(col_w, 0), cut_t)
			if H._dead(battle) or not is_instance_valid(box): return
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
			H._flash_warning_lane(battle, pos, lane_size, warn_t, pink, "FIRST")
		else:
			H._flash_warning_lane(battle, pos, lane_size, warn_t + 2.0 * row_gap + fall_t + bank_gap, pink.darkened(0.42))
	await H._wait(warn_t)
	if H._dead(battle): return

	for c: int in banks:
		for row in range(3):
			if row > 0:
				await H._wait(row_gap)
				if H._dead(battle): return
			for k in range(3):
				var along := c * col_w + 8.0 + (k + randf_range(0.15, 0.85)) * (col_w - 16.0) / 3.0
				_spawn_pink_slip(battle, along, false, false, box_size.x, box_size.y, fall_t)
		# Start the crossing window once the last row has cleared the box.
		await H._wait(fall_t)
		if H._dead(battle): return
		FX.pop_text(battle.bullet_container, Vector2((c + 0.5) * col_w, box_size.y - 30), "FIRED!", pink, 18, 16.0, 0.5 / speed_mult)
		if c == banks[0]:
			await H._wait(bank_gap)
			if H._dead(battle): return

# One pink slip (team document sprite, tinted pink) fluttering down (or sideways).
static func _spawn_pink_slip(battle: Control, along: float, horizontal: bool, from_right: bool, bw: float, bh: float, fall_t: float) -> void:
	var start := Vector2(along, -22.0)
	var finish := Vector2(along, bh + 22.0)
	if horizontal:
		start = Vector2(bw + 22.0 if from_right else -22.0, along)
		finish = Vector2(-22.0 if from_right else bw + 22.0, along)
	var slip := H._spawn_rect_bullet_to(battle, start, finish, Vector2(16, 20), fall_t, Color(1.0, 0.55, 0.75))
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
		if H._dead(battle): break
		var margin := ring_r + dot * 0.5 + 4.0
		var soul_box: Vector2 = battle.view_to_box(battle.soul_player.position)
		var center := Vector2(clampf(soul_box.x, margin, w - margin), clampf(soul_box.y, minf(margin, h * 0.5), maxf(h - margin, h * 0.5)))
		var pivot := Node2D.new()
		pivot.position = center
		battle.bullet_container.add_child(pivot)
		H._boss_cue(battle, center, "windup")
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
			var d := H._create_bullet_area(battle, Vector2.from_angle(ang) * ring_r, Vector2(dot, dot), Color(0.38, 0.78, 1.0), pivot)
			H._round_bullet(d, dot * 0.5, Color(0.4, 0.78, 1.0))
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
			if not is_instance_valid(battle) or not is_instance_valid(wifi):
				return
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
		while t < freeze_t and not H._dead(battle) and not state["cancelled"]:
			await H._tree().process_frame
			if H._dead(battle): return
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
		if H._dead(battle): return
		if state["cancelled"]:
			await H._wait(0.5 / speed_mult)
			if H._dead(battle): return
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
		await H._wait(collapse_t)
		if H._dead(battle): return
		if is_instance_valid(pivot):
			FX.burst(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 18, 200.0, 5.0, 0.4)
			FX.ping(battle.bullet_container, pivot.position, Color(0.45, 0.8, 1.0), 60.0, 0.35, 4.0)
		await H._wait(0.25 / speed_mult)
		if H._dead(battle): return
		if is_instance_valid(pivot): pivot.queue_free()
		if is_instance_valid(buf): buf.queue_free()
		await H._wait(0.3 / speed_mult)
		if H._dead(battle): return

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
		var beam := H._create_bullet_area(battle, Vector2.ZERO, Vector2(280.0, 16.0), Color(0.98, 0.32, 0.28, 0.92), holder)
		beam.monitoring = false
		var look := H._laser_skin(beam, Vector2(-140, 0), Vector2(140, 0), 14.0, Color(1.0, 0.22, 0.2))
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

	while (endless_finale or elapsed < duration) and not H._dead(battle) and is_instance_valid(holder):
		await H._tree().physics_frame
		if H._dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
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
				H.boss_act(battle, "point")
			var slide := H._spawn_rect_bullet_to(battle, Vector2(sx, 80.0), Vector2(sx, 540.0), Vector2(54.0, 34.0), 2.5 / speed_mult, Color(0.95, 0.95, 0.9, 0.95), holder)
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

	if H._dead(battle) or not is_instance_valid(holder): return
	holder.queue_free()
	H.boss_act(battle, "slam", 0.3, 0.0, true, 1.6)
	await H._wait(0.19) # slam lands
	if H._dead(battle): return
	FX.sfx("res://assets/audio/sfx/Hit_Critical.wav", -6.0)
	FX.pop_text(battle.arena_bullets, _exec_boss_center(battle, box) + Vector2(0, 55), "...meeting adjourned", Color(0.82, 0.92, 1.0), 20, 16.0, 0.7 / speed_mult)
	await H._wait(0.85 / speed_mult)
	if H._dead(battle): return

static func _exec_boss_center(battle: Control, box: Panel) -> Vector2:
	var c: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, -110.0))
	var top_sp = battle.get("enemy_top_sprite")
	if top_sp is TextureRect:
		c = (top_sp as TextureRect).position + (top_sp as TextureRect).size * 0.5
	return c

static func _run_stock_shrink(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var shrink_t := 0.3 / speed_mult
	await battle.set_dodge_box_size(box.size * 0.75, shrink_t)
	if H._dead(battle) or not is_instance_valid(box): return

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
		H._boss_cue(battle, Vector2(holder.position.x, box.size.y * 0.5), "point")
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
				await H._tree().physics_frame
				if H._dead(battle) or not is_instance_valid(holder) or holder.is_queued_for_deletion(): return
				t += battle.get_physics_process_delta_time()
				var progress := minf(t / leg_t, 1.0)
				upper_stroke.call(progress)
				lower_stroke.call(progress)
		await H._wait(0.55 / speed_mult)
		if H._dead(battle): return
		holder.queue_free()

static func _stock_stroke(battle: Control, line: Line2D, nib: Polygon2D, end: Vector2) -> Callable:
	var start := nib.position
	var idx := line.get_point_count()
	line.add_point(start)
	var seg := H._create_bullet_area(battle, start, Vector2(1.0, line.width), line.default_color, line)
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

static func _run_infinity(battle: Control, box: Panel, y_frac: float, speed_mult: float = 1.0, dash_coins: bool = false) -> void:
	var center: Vector2 = battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * y_frac))
	for step in range(28):
		if H._dead(battle): break
		var t := float(step) * 0.38
		var start := center + _infinity_offset(t)
		var orb := H._create_bullet_area(battle, start, Vector2(20, 20), Color(0.45, 0.85, 1.0), battle.arena_bullets)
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
		await H._wait(0.16 / speed_mult)
		if H._dead(battle): return
	await H._wait(0.75 / speed_mult)
	if H._dead(battle): return

static func _infinity_offset(t: float) -> Vector2:
	var denom := 1.0 + sin(t) * sin(t)
	return Vector2(195.0 * cos(t), 78.0 * sin(t) * cos(t)) / denom

# ==============================================================================
# BOSS ACTING (Deltarune-style): the boss sprite reacts to its own attacks and a
# little glowing "cast" flies from the boss to where the attack lands.
# Works in BossBattle and MoveTester (both have enemy_top_sprite + base_enemy_top_pos).

static func _run_mute_all(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var waves := 2 if debuffed else 3
	for wave in range(waves):
		if H._dead(battle): break
		var sweep_dur := 1.55 / speed_mult
		var from_left := wave % 2 == 0
		var bar := H._create_bullet_area(battle, Vector2(-24.0 if from_left else w + 24.0, h * 0.5), Vector2(38.0, h), Color(0.18, 0.90, 1.0, 0.88))
		bar.set_meta("color_mode", "cyan")
		if battle.has_method("register_color_bullet"):
			battle.register_color_bullet(bar)
		var mlbl := FX.outlined_label("[MUTED] FREEZE!", 11, Color(0.6, 0.98, 1.0))
		mlbl.position = Vector2(-46, -10)
		bar.add_child(mlbl)
		await H._telegraph_and_sweep(battle, bar, Vector2(w + 24.0 if from_left else -24.0, h * 0.5), sweep_dur)
		if H._dead(battle): return
		await H._wait(sweep_dur)
		if H._dead(battle): return

		var target: Vector2 = battle.view_to_box(battle.soul_player.position).clamp(Vector2(24, 24), box.size - Vector2(24, 24))
		var warn_t := 0.70 / speed_mult
		H._flash_warning_lane(battle, Vector2(w * 0.5, target.y), Vector2(w, 34.0), warn_t, Color(1.0, 0.3, 0.3))
		H._flash_warning_lane(battle, Vector2(target.x, h * 0.5), Vector2(34.0, h), warn_t, Color(1.0, 0.3, 0.3))
		await H._wait(warn_t)
		if H._dead(battle): return
		var hb := H._create_bullet_area(battle, Vector2(w * 0.5, target.y), Vector2(w, 32.0), Color(0.96, 0.24, 0.28, 0.9))
		var vb := H._create_bullet_area(battle, Vector2(target.x, h * 0.5), Vector2(32.0, h), Color(0.96, 0.24, 0.28, 0.9))
		H._laser_skin(hb, Vector2(-w * 0.5, 0), Vector2(w * 0.5, 0), 22.0, Color(1.0, 0.22, 0.28), 0.24)
		H._laser_skin(vb, Vector2(0, -h * 0.5), Vector2(0, h * 0.5), 22.0, Color(1.0, 0.22, 0.28), 0.24)
		H._free_after(hb, 0.24)
		H._free_after(vb, 0.24)
		FX.sfx("res://assets/audio/sfx/Finance_Block-attack.wav", -6.0)
		if battle.has_method("shake_box"):
			battle.shake_box(4.5, 0.14)
		await H._wait(0.45 / speed_mult)
		if H._dead(battle): return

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
	if H._dead(battle):
		if is_instance_valid(cursor): cursor.queue_free()
		return
	for i in range(stops.size()):
		if H._dead(battle): break
		var next_off: Vector2 = stops[(i + 1) % stops.size()]
		var drag_t := 1.85 / speed_mult
		battle.set_dodge_box(next_off, sz, drag_t, true)
		for p in range(2):
			if H._dead(battle): break
			var x_pos := randf_range(44.0, sz.x - 44.0)
			var warn_t := maxf(0.55 / speed_mult, 0.45)
			H._flash_warning_lane(battle, Vector2(x_pos, sz.y * 0.5), Vector2(78.0, sz.y), warn_t, Color(1.0, 0.85, 0.25))
			await H._wait(warn_t)
			if H._dead(battle): break
			var pop := H._spawn_rect_bullet_to(battle, Vector2(x_pos, -40.0), Vector2(x_pos, sz.y + 40.0), Vector2(78.0, 28.0), 1.3 / speed_mult, Color(0.28, 0.52, 0.88, 0.94))
			var pl := FX.outlined_label(popups[(i * 2 + p) % popups.size()], 10, Color.WHITE)
			pl.position = Vector2(-38, -10)
			pl.size = Vector2(76, 20)
			pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pop.add_child(pl)
			await H._wait(0.55 / speed_mult)
	if is_instance_valid(cursor):
		cursor.queue_free()
	if H._dead(battle): return
	await H._wait(0.5 / speed_mult)
	if H._dead(battle): return

static func _run_double_infinity(battle: Control, box: Panel, speed_mult: float, debuffed: bool) -> void:
	var centers: Array[Vector2] = [
		battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * 0.27)),
		battle.box_to_view(Vector2(box.size.x * 0.5, box.size.y * 0.73)),
	]
	var steps := 18 if debuffed else 22
	var step_dt := 0.16 / speed_mult
	for step in range(steps):
		if H._dead(battle): break
		var t := float(step) * 0.44
		var denom := 1.0 + sin(t) * sin(t)
		var x: float = 190.0 * cos(t) / denom
		var y: float = 52.0 * sin(t) * cos(t) / denom
		for c_idx in range(2):
			var off := Vector2(x if c_idx == 0 else -x, y)
			var orb := H._create_bullet_area(battle, centers[c_idx] + off, Vector2(18, 18), Color(0.45, 0.85, 1.0), battle.arena_bullets)
			if FX.skin(orb, "res://assets/Bitcoin 32.png", Vector2(22, 22)) == null:
				H._round_bullet(orb, 9.0, Color(0.45, 0.85, 1.0))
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
		await H._wait(step_dt)
	if H._dead(battle): return
	await H._wait(0.65 / speed_mult)
	if H._dead(battle): return
