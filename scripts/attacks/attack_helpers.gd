# res://scripts/attacks/attack_helpers.gd
# Shared combat helpers, skins, cues, timers, and alert throttle for BossAttacks modules.
extends RefCounted

const BossPresentation = preload("res://scripts/BossPresentation.gd")
const BATON_TEX: Texture2D = preload("res://assets/Baton 16.png")
const FX = preload("res://scripts/BossFX.gd")
# Bull / bear sprites: the first file that exists is used (see _beast_skin).
const BEAST_ART := {
	"bull": ["res://assets/bull.png"],
	"bear": ["res://assets/bear.png"],
}

static var _last_alert_ms: int = 0

# Attack coroutines can resume after the battle scene is gone (Game Over / win scene change).
static func _dead(battle) -> bool:
	return not is_instance_valid(battle) or battle.is_turn_ended()

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _wait(dur: float) -> Signal:
	return _tree().create_timer(dur, false).timeout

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

static func clear_boss_act(battle: Control, reset_modulate: bool = true) -> void:
	if not is_instance_valid(battle):
		return
	var uses_offset: bool = "enemy_act_offset" in battle
	var s: Variant = battle.get("enemy_top_sprite")
	if s is TextureRect and is_instance_valid(s):
		var spr: TextureRect = s as TextureRect
		if spr.has_meta("act_tw"):
			var old: Variant = spr.get_meta("act_tw")
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
			spr.remove_meta("act_tw")
			if not uses_offset and spr.has_meta("act_home"):
				battle.set("base_enemy_top_pos", spr.get_meta("act_home"))
		spr.scale = Vector2.ONE
		spr.rotation = 0.0
		if reset_modulate:
			spr.modulate = Color.WHITE
	if uses_offset:
		battle.set("enemy_act_offset", Vector2.ZERO)

# kind: "windup" (crouch + glow), "throw", "lunge", "slam", "point", "taunt" (little hops)
static func boss_act(battle: Control, kind: String, dur: float = 0.3, point_x: float = 0.0, shake_on_slam: bool = true, slam_strength: float = 1.0) -> void:
	var spr := _boss_sprite(battle)
	if spr == null or not (battle.get("base_enemy_top_pos") is Vector2):
		return
	var uses_offset: bool = "enemy_act_offset" in battle
	clear_boss_act(battle, false)
	if not uses_offset:
		var home: Vector2 = battle.get("base_enemy_top_pos")
		spr.set_meta("act_home", home)
	spr.pivot_offset = Vector2(spr.size.x * 0.5, spr.size.y) # squash from the feet
	spr.scale = Vector2.ONE
	spr.rotation = 0.0
	var move := func(v: Vector2) -> void:
		if not is_instance_valid(battle) or not is_instance_valid(spr):
			return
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
			tw.tween_callback(func() -> void:
				if shake_on_slam and is_instance_valid(battle) and battle.has_method("shake_box"):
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
		if not is_instance_valid(battle) or not is_instance_valid(area):
			return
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
