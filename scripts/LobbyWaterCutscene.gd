# res://scripts/LobbyWaterCutscene.gd
# After you lose to the Janitor, his mop water comes back with you to the Lobby once:
# he slams the mop down, a wave bursts out of him, scoops you up and carries you all the
# way to the Stairs, then crashes against the doorframe. Code-drawn only (Line2D,
# polygons, particles), no new assets.
extends Node2D

@export var janitor_path: NodePath = ^"../Janitor"
@export var push_target: Vector2 = Vector2(652, 99) # Where you get dropped: right at the Stairs doorway (door trigger starts at x~669)
@export var carry_speed: float = 250.0 # Wave carrying you to the Stairs
@export var wave_width: float = 84.0
const DONE_FLAG := "janitor_wave_done"

const DEEP := Color(0.13, 0.36, 0.72, 0.62)
const MID := Color(0.3, 0.6, 0.95, 0.75)
const LIGHT := Color(0.55, 0.82, 1.0, 0.9)
const FOAM := Color(0.93, 0.98, 1.0, 0.97)

var _trail_deep: Line2D
var _trail_mid: Line2D
var _trail_shine: Line2D
var _front: Polygon2D
var _front_light: Polygon2D
var _foam: Polygon2D
var _spray: CPUParticles2D
var _drips: CPUParticles2D
var _player: CharacterBody2D
var _sprite_home: Vector2
var _player_sprite: Node2D
var _front_pos: Vector2
var _dir: Vector2 = Vector2.RIGHT
var _t: float = 0.0
var _player_from: Vector2
var _ride: Polygon2D # the splash of water under the player while being carried
var _owns_cutscene: bool = false

func _exit_tree() -> void:
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _ready() -> void:
	var lost_to_janitor: bool = ("Janitor" in GameState.defeated_enemies) or GameState.has_event("janitor_ambush")
	if not lost_to_janitor or GameState.has_flag(DONE_FLAG):
		queue_free()
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	if _player == null:
		queue_free()
		return
	_player.can_move = false
	GameState.in_cutscene = true
	_owns_cutscene = true
	if _player.has_method("update_movement_visuals"):
		_player.update_movement_visuals(Vector2.ZERO)

	while GameState.is_transitioning:
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(_player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return
	await get_tree().create_timer(0.15, false).timeout # let the room settle after fade-in
	if not is_inside_tree() or not is_instance_valid(_player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		return

	var janitor := get_node_or_null(janitor_path) as Node2D
	GameState.set_flag(DONE_FLAG)
	_player_sprite = _player.get_node_or_null("AnimatedSprite2D") as Node2D
	if _player_sprite:
		_sprite_home = _player_sprite.position
	var start: Vector2 = janitor.global_position + Vector2(0, 18) if janitor else _player.global_position + Vector2(-160, 0)

	# 1. The Janitor winds up and slams the mop down
	if janitor:
		var jt := janitor.create_tween()
		jt.tween_property(janitor, "scale", Vector2(0.9, 1.15), 0.18).set_trans(Tween.TRANS_QUAD)
		jt.tween_property(janitor, "scale", Vector2(1.2, 0.8), 0.07)
		jt.tween_property(janitor, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree() or not is_instance_valid(_player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			return
	_build(start)
	_burst(start, 14, 0.5)
	_ripple(start, 34.0)
	_shake(3.0, 0.2)
	_pop("*SPLOOOSH*", start + Vector2(-50, -60), Color(0.8, 0.96, 1.0))
	await get_tree().create_timer(0.35, false).timeout
	if not is_inside_tree() or not is_instance_valid(_player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		return

	# 2. One wave goes from him all the way to the Stairs and sweeps you along with it
	_player_from = _player.global_position
	_build_ride()
	await _travel(push_target + Vector2(14, 6), carry_speed, true)
	if not is_inside_tree() or not is_instance_valid(_player):
		_owns_cutscene = false
		GameState.in_cutscene = false
		return

	# 3. It crashes into the doorframe and drops you right at the Stairs
	_burst(_front_pos, 16, 0.55)
	_ripple(_front_pos, 38.0)
	_ripple(_player.global_position + Vector2(0, 14), 26.0, 0.15)
	_shake(2.5, 0.18)
	_pop("*SPLASH!*", _front_pos + Vector2(-40, -50), FOAM)
	await _finish()

func _build(start: Vector2) -> void:
	_front_pos = start
	_trail_deep = _make_trail(wave_width, DEEP)            # the wet path the wave leaves behind
	_trail_mid = _make_trail(wave_width * 0.62, MID)       # brighter water in the middle
	_trail_shine = _make_trail(6.0, Color(1, 1, 1, 0.55))  # a thin glint down the centre
	_front = Polygon2D.new() # the wave's head
	_front.color = MID
	add_child(_front)
	_front_light = Polygon2D.new()
	_front_light.color = LIGHT
	add_child(_front_light)
	_foam = Polygon2D.new() # white curl on top of the head
	_foam.color = FOAM
	add_child(_foam)
	_spray = _make_particles(35, 0.4, 50.0, 120.0, Color(0.9, 0.97, 1.0, 0.95), 1.5, 3.0)
	_spray.spread = 55.0
	_spray.emitting = true
	_drips = _make_particles(40, 0.7, 10.0, 40.0, Color(0.5, 0.78, 1.0, 0.8), 2.0, 3.5)
	_drips.spread = 180.0
	_drips.gravity = Vector2(0, 60)
	_drips.emitting = true
	_draw_head()

func _make_trail(width: float, color: Color) -> Line2D:
	var l := Line2D.new()
	l.width = width
	l.default_color = color
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.points = PackedVector2Array([_front_pos, _front_pos])
	add_child(l)
	return l

func _make_particles(amount: int, life: float, vmin: float, vmax: float, color: Color, smin: float, smax: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = life
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector2(0, 260)
	p.scale_amount_min = smin
	p.scale_amount_max = smax
	p.color = color
	p.z_index = 6
	add_child(p)
	return p

func _build_ride() -> void:
	_ride = Polygon2D.new()
	_ride.color = LIGHT
	var pts := PackedVector2Array()
	for i in range(16):
		pts.append(Vector2.from_angle(i * TAU / 16.0) * Vector2(32.0, 12.0))
	_ride.polygon = pts
	add_child(_ride)

# Moves the wave head to `to`. While carrying, the player bobs along on a splash of water
# from where they stood to the Stairs, arriving together with the wave.
func _travel(to: Vector2, speed: float, carry: bool) -> void:
	var total: float = maxf(_front_pos.distance_to(to), 1.0)
	while _front_pos.distance_to(to) > 2.0:
		if not is_inside_tree():
			return
		if get_tree().paused:
			await get_tree().process_frame
			continue
		var dt: float = get_process_delta_time()
		_t += dt
		var step: Vector2 = _front_pos.move_toward(to, speed * dt) - _front_pos
		if step.length() > 0.01:
			_dir = step.normalized()
		_front_pos += step
		var wobble: Vector2 = _dir.orthogonal() * sin(_t * 9.0) * 3.0
		_trail_deep.add_point(_front_pos + wobble)
		_trail_mid.add_point(_front_pos + wobble * 0.6)
		_trail_shine.add_point(_front_pos + wobble * 0.3 + _dir.orthogonal() * 8.0)
		_draw_head()
		if carry and is_instance_valid(_player):
			var k: float = clampf(1.0 - _front_pos.distance_to(to) / total, 0.0, 1.0)
			var ride: Vector2 = _player_from.lerp(push_target, k)
			if _player.has_method("update_movement_visuals"):
				_player.update_movement_visuals((push_target - _player_from).normalized())
			_player.global_position = ride
			if _player_sprite: # bob and tilt like you're surfing on it
				_player_sprite.position = _sprite_home + Vector2(0, -6.0 - abs(sin(_t * 11.0)) * 5.0)
				_player_sprite.rotation = sin(_t * 7.0) * 0.12
			if _ride:
				_ride.global_position = ride + Vector2(0, 14) + Vector2(sin(_t * 18.0) * 2.0, 0)
				_ride.scale = Vector2(1.0 + sin(_t * 12.0) * 0.08, 1.0)
		await get_tree().process_frame

func _draw_head() -> void:
	var n: Vector2 = _dir.orthogonal()
	var half: float = wave_width * 0.5 + sin(_t * 14.0) * 3.0
	var pts := PackedVector2Array()
	for i in range(13): # rounded wave head, bulging forward with a lumpy edge
		var a: float = lerpf(-PI * 0.5, PI * 0.5, i / 12.0)
		var lump: float = 1.0 + sin(_t * 20.0 + i * 1.7) * 0.06
		pts.append(_front_pos + n * sin(a) * half * lump + _dir * cos(a) * 30.0 * lump)
	pts.append(_front_pos - _dir * 14.0 - n * half)
	pts.append(_front_pos - _dir * 14.0 + n * half)
	_front.polygon = pts
	var inner := PackedVector2Array()
	for i in range(9):
		var a2: float = lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
		inner.append(_front_pos + n * sin(a2) * half * 0.6 + _dir * (cos(a2) * 22.0 - 4.0))
	_front_light.polygon = inner
	var tip: Vector2 = _front_pos + _dir * 30.0
	var curl: float = sin(_t * 16.0) * 3.0
	_foam.polygon = PackedVector2Array([
		tip + n * 7.0 + _dir * curl, tip - _dir * 7.0 + n * (half - 4.0),
		tip - _dir * 12.0 + n * (half - 10.0), tip - _dir * 5.0,
		tip - _dir * 12.0 - n * (half - 10.0), tip - _dir * 7.0 - n * (half - 4.0), tip - n * 7.0 + _dir * curl,
	])
	_spray.position = tip
	_spray.direction = _dir + Vector2(0, -0.6)
	_drips.position = _front_pos - _dir * 20.0

# One-shot burst of droplets
func _burst(pos: Vector2, amount: int, power: float) -> void:
	var b := _make_particles(amount, 0.45, 90.0 * power, 220.0 * power, FOAM, 1.5, 3.0)
	b.one_shot = true
	b.explosiveness = 0.95
	b.spread = 180.0
	b.direction = Vector2.UP
	b.position = pos
	b.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(b.queue_free)

# Expanding ring on the floor (grows by moving its points, so the line stays thin)
func _ripple(pos: Vector2, radius: float, delay: float = 0.0) -> void:
	var ring := Line2D.new()
	ring.width = 3.0
	ring.default_color = Color(0.85, 0.95, 1.0, 0.85)
	ring.closed = true
	ring.position = pos
	ring.z_index = 4
	add_child(ring)
	var set_r := func(r: float) -> void:
		var pts := PackedVector2Array()
		for i in range(28):
			pts.append(Vector2.from_angle(i * TAU / 28.0) * Vector2(r, r * 0.45))
		ring.points = pts
	set_r.call(8.0)
	var tw := ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(set_r, 8.0, radius, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.6)
	tw.tween_callback(ring.queue_free)

func _shake(strength: float, duration: float) -> void:
	if not is_instance_valid(_player):
		return
	var cam := _player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var tw := cam.create_tween()
	var steps: int = int(duration / 0.04)
	for i in range(steps):
		var falloff: float = 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff, 0.04)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.04)

func _pop(text: String, pos: Vector2, color: Color) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.2))
	l.add_theme_constant_override("outline_size", 5)
	l.position = pos
	l.z_index = 20
	l.pivot_offset = Vector2(40, 12)
	l.scale = Vector2(0.5, 0.5)
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2(1.1, 1.1), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", pos.y - 26.0, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func _finish() -> void:
	if is_instance_valid(_player) and _player.has_method("update_movement_visuals"):
		_player.update_movement_visuals(Vector2.ZERO)
	if _player_sprite: # land back on your feet
		var land := _player_sprite.create_tween()
		land.tween_property(_player_sprite, "position", _sprite_home, 0.15).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		land.parallel().tween_property(_player_sprite, "rotation", 0.0, 0.15)
	_spray.emitting = false
	_drips.emitting = false
	var tw := create_tween().set_parallel(true) # water drains away
	tw.tween_property(_trail_deep, "modulate:a", 0.0, 1.4)
	tw.tween_property(_trail_mid, "modulate:a", 0.0, 1.0)
	tw.tween_property(_trail_shine, "modulate:a", 0.0, 0.6)
	tw.tween_property(_front, "modulate:a", 0.0, 0.5)
	tw.tween_property(_front_light, "modulate:a", 0.0, 0.5)
	tw.tween_property(_foam, "modulate:a", 0.0, 0.5)
	if _ride:
		tw.tween_property(_ride, "modulate:a", 0.0, 0.4)
	await get_tree().create_timer(0.6, false).timeout
	if not is_inside_tree():
		_owns_cutscene = false
		GameState.in_cutscene = false
		return
	await DialogueBox.start_dialogue([{"speaker": "You", "text": "...Guess I'm taking the stairs."}], _player)
	_owns_cutscene = false
	GameState.in_cutscene = false
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		if DialogueBox.last_closed_by_force and is_instance_valid(_player) and not GameState.is_transitioning:
			_player.can_move = true
		return
	if is_instance_valid(_player):
		_player.can_move = true
	queue_free()
