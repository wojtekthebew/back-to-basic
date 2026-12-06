# res://scripts/BossFX.gd
# Shared visual helpers for BossAttacks.gd.
# Everything here is code-made polish (outlines, highlights, glows, particles made of
# plain squares, tweens). No drawn art: any sprite comes from the team's assets/ folder.
extends RefCounted

static var _tex_cache: Dictionary = {}

# Loads a team texture once; returns null (and the caller keeps its placeholder) if missing.
static func tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = t
	return t

# Makes a Sprite2D from a team texture, sized to fit `fit` (pixel-crisp).
# mode "fit" keeps the aspect ratio, "stretch" fills `fit` exactly (good for walls).
static func sprite(path: String, fit: Vector2, mode: String = "fit") -> Sprite2D:
	var t := tex(path)
	if t == null:
		return null
	var spr := Sprite2D.new()
	spr.texture = t
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ts := Vector2(maxf(t.get_width(), 1), maxf(t.get_height(), 1))
	if mode == "stretch":
		spr.scale = fit / ts
	else:
		var s: float = minf(fit.x / ts.x, fit.y / ts.y)
		if s >= 2.0:
			s = floorf(s) # whole-number scale keeps every pixel the same size
		spr.scale = Vector2(s, s)
	return spr

# Swaps a bullet's placeholder block for a team sprite. Returns the sprite (or null if the
# file is missing, in which case the styled block stays visible).
static func skin(area: Node2D, path: String, fit: Vector2, mode: String = "fit", rot: float = 0.0) -> Sprite2D:
	var spr := sprite(path, fit, mode)
	if spr == null:
		return null
	for child in area.get_children():
		if child is ColorRect:
			child.visible = false
	spr.rotation = rot
	area.add_child(spr)
	return spr

# Gives a plain ColorRect block a "bullet" look: bright outline + top highlight + spawn pop.
static func style_block(rect: ColorRect, color: Color, pop: bool = true) -> void:
	var border := ReferenceRect.new()
	border.editor_only = false
	border.border_color = Color(color.lightened(0.55), minf(color.a + 0.1, 1.0))
	border.border_width = 2.0
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.add_child(border)
	if rect.size.y >= 10.0 and rect.size.x >= 10.0:
		var hi := ColorRect.new()
		hi.color = Color(1, 1, 1, 0.2 * color.a)
		hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hi.anchor_right = 1.0
		hi.offset_left = 3.0
		hi.offset_right = -3.0
		hi.offset_top = 3.0
		hi.offset_bottom = 5.0
		rect.add_child(hi)
	if pop:
		rect.pivot_offset = rect.size * 0.5
		rect.scale = Vector2(0.55, 0.55)
		rect.create_tween().tween_property(rect, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# One-shot burst of little squares (impacts, slams, splashes).
static func burst(parent: Node, pos: Vector2, color: Color, amount: int = 12, speed: float = 150.0,
		size: float = 4.0, lifetime: float = 0.45, dir: Vector2 = Vector2.UP, spread_deg: float = 180.0,
		gravity: float = 0.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(amount, 1)
	p.lifetime = lifetime
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector2(0.0, gravity)
	p.damping_min = speed * 0.6
	p.damping_max = speed * 1.2
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color = color
	p.color_ramp = _fade_ramp()
	p.z_index = 4
	parent.add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(lifetime + 0.15)
	tw.tween_callback(p.queue_free)

# Continuous trail of little squares left behind a moving node (in world space).
static func trail(node: Node2D, color: Color, amount: int = 18, size: float = 4.0, lifetime: float = 0.35,
		jitter: float = 20.0) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.local_coords = false
	p.amount = amount
	p.lifetime = lifetime
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = jitter
	p.gravity = Vector2.ZERO
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.color_ramp = _fade_ramp()
	p.show_behind_parent = true
	node.add_child(p)
	p.emitting = true
	return p

# Laser / beam line with a soft glow (two stacked Line2Ds).
static func glow_line(parent: Node, a: Vector2, b: Vector2, color: Color, width: float) -> Node2D:
	var root := Node2D.new()
	var outer := Line2D.new()
	outer.points = PackedVector2Array([a, b])
	outer.width = width * 2.6
	outer.default_color = Color(color.r, color.g, color.b, color.a * 0.25)
	outer.begin_cap_mode = Line2D.LINE_CAP_ROUND
	outer.end_cap_mode = Line2D.LINE_CAP_ROUND
	root.add_child(outer)
	var inner := Line2D.new()
	inner.points = outer.points
	inner.width = width
	inner.default_color = color
	inner.begin_cap_mode = Line2D.LINE_CAP_ROUND
	inner.end_cap_mode = Line2D.LINE_CAP_ROUND
	root.add_child(inner)
	var core := Line2D.new()
	core.points = outer.points
	core.width = maxf(width * 0.35, 1.0)
	core.default_color = Color(1, 1, 1, color.a)
	root.add_child(core)
	parent.add_child(root)
	return root

# Floating text that pops in, drifts up and fades (e.g. "FIRED!", "#REF!").
static func pop_text(parent: Node, pos: Vector2, text: String, color: Color, font_size: int = 16, rise: float = 26.0, life: float = 0.7) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.modulate = color
	lbl.z_index = 6
	lbl.size = Vector2(200, font_size + 8)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = pos - Vector2(100, (font_size + 8) * 0.5)
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2(1.6, 1.6)
	parent.add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "position:y", lbl.position.y - rise, life)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.2)
	tw.tween_callback(lbl.queue_free)

# Outlined Label used on bullets so text stays readable on any colour.
static func outlined_label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.modulate = color
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lbl

static func _fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	return g

# ------------------------------------------------------------------------------
# PLAYER HIT FEEDBACK (playtesters didn't notice taking damage)
# ------------------------------------------------------------------------------
# screen = full-screen Control to flash over, view = Control the soul lives in.
static func player_hit(screen: Control, view: Control, soul: Node2D, amount: int) -> void:
	soul.set_meta("hit_serial", int(soul.get_meta("hit_serial", 0)) + 1) # lets graze know you got hit
	# 1. Red screen flash
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.1, 0.12, 0.33)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.z_index = 50
	screen.add_child(flash)
	var ft := flash.create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.4)
	ft.tween_callback(flash.queue_free)
	# 2. Soul turns red and "punches" bigger (visual children only, hitbox unchanged)
	soul.modulate.g = 0.2
	soul.modulate.b = 0.2
	var ct := soul.create_tween().set_parallel(true)
	ct.tween_property(soul, "modulate:g", 1.0, 0.5)
	ct.tween_property(soul, "modulate:b", 1.0, 0.5)
	for child in soul.get_children():
		if child is Control:
			var c: Control = child
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2(1.7, 1.7)
			c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		elif child is Node2D and not (child is CollisionShape2D):
			var n: Node2D = child
			n.scale = Vector2(1.7, 1.7)
			n.create_tween().tween_property(n, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# 3. Particles + big damage number at the soul
	burst(view, soul.position, Color(1.0, 0.3, 0.3), 18, 240.0, 5.0, 0.5)
	pop_text(view, soul.position + Vector2(0, -34), "-%d" % amount, Color(1.0, 0.35, 0.35), 26, 36.0, 0.85)
	# 4. Tiny freeze-frame so the hit registers
	hitstop(screen, 0.07)

static func hitstop(node: Node, seconds: float) -> void:
	if not node.is_inside_tree():
		return
	Engine.time_scale = 0.05
	await node.get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0

# ------------------------------------------------------------------------------
# LASER (layered additive glow, white-hot core, flare at the source, sparks, shimmer)
# ------------------------------------------------------------------------------
static var _add_mat: CanvasItemMaterial = null

static func additive() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat

static func circle(radius: float, color: Color, points: int = 20) -> Polygon2D:
	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in range(points):
		pts.append(Vector2.from_angle(k * TAU / points) * radius)
	poly.polygon = pts
	poly.color = color
	return poly

# Draws a laser from a to b (in parent's space). life > 0: snaps on, shimmers, thins out
# and frees itself after `life` seconds. life <= 0: stays until the parent is freed.
static func laser(parent: Node, a: Vector2, b: Vector2, color: Color, width: float, life: float = -1.0, flare: bool = true) -> Node2D:
	var root := Node2D.new()
	root.position = a
	root.rotation = (b - a).angle()
	var length: float = a.distance_to(b)
	var layers := [[3.4, 0.07], [2.2, 0.16], [1.35, 0.38], [0.8, 0.95]]
	for l in layers:
		var ln := Line2D.new()
		ln.points = PackedVector2Array([Vector2.ZERO, Vector2(length, 0)])
		ln.width = width * float(l[0])
		ln.default_color = Color(color.r, color.g, color.b, float(l[1]))
		ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
		ln.end_cap_mode = Line2D.LINE_CAP_ROUND
		ln.material = additive()
		root.add_child(ln)
	var core := Line2D.new() # white-hot centre
	core.points = PackedVector2Array([Vector2.ZERO, Vector2(length, 0)])
	core.width = maxf(width * 0.28, 2.0)
	core.default_color = Color(1, 1, 1, 0.95)
	core.material = additive()
	root.add_child(core)
	if flare: # bright flare where the beam comes from
		var f1 := circle(width * 1.5, Color(color.r, color.g, color.b, 0.35))
		f1.material = additive()
		root.add_child(f1)
		var f2 := circle(width * 0.65, Color(1, 1, 1, 0.9))
		f2.material = additive()
		root.add_child(f2)
	var sparks := CPUParticles2D.new() # sparks crackling along the beam
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.position = Vector2(length * 0.5, 0)
	sparks.emission_rect_extents = Vector2(length * 0.5, width * 0.25)
	sparks.amount = clampi(int(length / 10.0), 8, 60)
	sparks.lifetime = 0.25
	sparks.direction = Vector2.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 30.0
	sparks.initial_velocity_max = 110.0
	sparks.gravity = Vector2.ZERO
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.5
	sparks.color = Color(color.lightened(0.5), 1.0)
	sparks.color_ramp = _fade_ramp()
	sparks.material = additive()
	root.add_child(sparks)
	sparks.emitting = true
	parent.add_child(root)
	# Snap on (thin -> fat -> settle), then shimmer
	root.scale = Vector2(1.0, 0.15)
	var tw := root.create_tween()
	tw.tween_property(root, "scale:y", 1.35, 0.05)
	tw.tween_property(root, "scale:y", 1.0, 0.06)
	if life > 0.0:
		var hold: float = maxf(life - 0.11 - 0.12, 0.0)
		var steps: int = maxi(int(hold / 0.06), 1)
		for i in range(steps):
			tw.tween_property(root, "scale:y", 0.88 if i % 2 == 0 else 1.08, hold / steps)
		tw.tween_property(root, "scale:y", 0.0, 0.12).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(root, "modulate:a", 0.0, 0.12)
		tw.tween_callback(root.queue_free)
	else:
		tw.tween_callback(func():
			if not is_instance_valid(root): return
			var sh := root.create_tween().set_loops()
			sh.tween_property(root, "scale:y", 0.88, 0.05)
			sh.tween_property(root, "scale:y", 1.08, 0.05)
		)
	return root

# Circle outline (Line2D).
static func ring(radius: float, color: Color, width: float = 2.0, points: int = 28) -> Line2D:
	var ln := Line2D.new()
	var pts := PackedVector2Array()
	for k in range(points + 1):
		pts.append(Vector2.from_angle(k * TAU / points) * radius)
	ln.points = pts
	ln.width = width
	ln.default_color = color
	return ln

# Expanding ring that fades out (signal pings, shockwaves).
static func ping(parent: Node, pos: Vector2, color: Color, radius: float = 30.0, life: float = 0.6, width: float = 3.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var r := ring(radius, color, width)
	r.position = pos
	r.scale = Vector2(0.2, 0.2)
	r.material = additive()
	parent.add_child(r)
	var tw := r.create_tween().set_parallel(true)
	tw.tween_property(r, "scale", Vector2.ONE, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(r, "modulate:a", 0.0, life)
	tw.chain().tween_callback(r.queue_free)

# ------------------------------------------------------------------------------
# GRAZE (Deltarune-style): brushing past a bullet without getting hit sparkles the
# soul and calls battle.on_graze(). A bullet counts once, when it leaves the graze ring.
# ------------------------------------------------------------------------------
static func setup_graze(battle: Node, soul: CharacterBody2D, radius: float = 32.0) -> Area2D:
	var g := Area2D.new()
	g.name = "GrazeZone"
	g.collision_layer = 0
	g.collision_mask = 2
	g.monitorable = false
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = radius
	cs.shape = c
	g.add_child(cs)
	soul.add_child(g)
	g.area_entered.connect(func(a: Area2D):
		if a.has_meta("is_bullet"):
			a.set_meta("graze_serial", int(soul.get_meta("hit_serial", 0)))
	)
	g.area_exited.connect(func(a: Area2D):
		if not is_instance_valid(a) or not a.has_meta("graze_serial") or a.is_queued_for_deletion():
			return
		var clean: bool = int(a.get_meta("graze_serial")) == int(soul.get_meta("hit_serial", 0))
		a.remove_meta("graze_serial")
		if not clean or a.get_meta("grazed", false):
			return
		if battle.has_method("is_turn_ended") and battle.is_turn_ended():
			return
		a.set_meta("grazed", true)
		graze_fx(soul, a.global_position)
		if battle.has_method("on_graze"):
			battle.on_graze()
	)
	return g

static func graze_fx(soul: Node2D, bullet_global: Vector2) -> void:
	var parent: Node = soul.get_parent()
	if parent == null:
		return
	var toward: Vector2 = (bullet_global - soul.global_position).normalized()
	var spark_pos: Vector2 = soul.position + toward * 20.0
	burst(parent, spark_pos, Color(1.0, 1.0, 0.75), 8, 160.0, 3.0, 0.25, toward, 70.0)
	ping(parent, soul.position, Color(1.0, 1.0, 0.8, 0.9), 30.0, 0.25, 2.0)
	var now := Time.get_ticks_msec()
	if now - int(soul.get_meta("graze_txt_ms", -100000)) > 450:
		soul.set_meta("graze_txt_ms", now)
		pop_text(parent, soul.position + Vector2(0, 28), "GRAZE", Color(1.0, 1.0, 0.7), 12, 14.0, 0.45)
	soul.modulate = Color(1.8, 1.8, 1.8, soul.modulate.a) # quick white flash
	soul.create_tween().tween_property(soul, "modulate", Color(1, 1, 1, soul.modulate.a), 0.15)
