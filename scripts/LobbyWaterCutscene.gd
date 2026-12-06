# res://scripts/LobbyWaterCutscene.gd
# After you lose to the Janitor, his mop water comes back with you to the Lobby once:
# a wave bursts out of the Janitor, rushes to you, and physically carries you to the
# Stairs. Code-drawn only (Line2D, polygons, particles), no new assets.
extends Node2D

@export var janitor_path: NodePath = ^"../Janitor"
@export var push_target: Vector2 = Vector2(615, 110) # Right in front of the Stairs (door is just to the right)
@export var carry_speed: float = 230.0 # Wave carrying you to the Stairs
@export var wave_width: float = 74.0
const DONE_FLAG := "janitor_wave_done"

var _trail: Line2D
var _front: Polygon2D
var _foam: Polygon2D
var _spray: CPUParticles2D
var _player: CharacterBody2D
var _front_pos: Vector2
var _dir: Vector2 = Vector2.RIGHT
var _t: float = 0.0
var _player_from: Vector2
var _ride: Polygon2D # the splash of water under the player while being carried

func _ready() -> void:
	var lost_to_janitor: bool = ("Janitor" in GameState.defeated_enemies) or ("janitor_ambush" in GameState.defeated_enemies)
	if not lost_to_janitor or DONE_FLAG in GameState.collected_items:
		queue_free()
		return
	await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout # let the room fade in
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	var janitor := get_node_or_null(janitor_path) as Node2D
	if _player == null:
		queue_free()
		return
	GameState.collected_items.append(DONE_FLAG)
	_player.can_move = false
	if _player.has_method("update_movement_visuals"):
		_player.update_movement_visuals(Vector2.ZERO)
	var start: Vector2 = janitor.global_position if janitor else _player.global_position + Vector2(-160, 0)
	_build(start)
	# 1. The Janitor winds up and slaps the mop down
	if janitor:
		var jt := janitor.create_tween()
		jt.tween_property(janitor, "scale", Vector2(1.15, 0.85), 0.15)
		jt.tween_property(janitor, "scale", Vector2.ONE, 0.15)
	_pop("*SPLOOOSH*", start + Vector2(-50, -60))
	await get_tree().create_timer(0.3).timeout
	# 2. One wave goes straight from him to the Stairs and sweeps you along with it
	_player_from = _player.global_position
	_build_ride()
	await _travel(push_target + Vector2(0, 10), carry_speed, true)
	_finish()

func _build(start: Vector2) -> void:
	_front_pos = start
	_trail = Line2D.new() # the wet path the wave leaves behind
	_trail.width = wave_width
	_trail.default_color = Color(0.32, 0.62, 0.9, 0.5)
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail.points = PackedVector2Array([start, start])
	add_child(_trail)
	_front = Polygon2D.new() # the wave's head
	_front.color = Color(0.4, 0.7, 0.98, 0.85)
	add_child(_front)
	_foam = Polygon2D.new() # white curl on top of the head
	_foam.color = Color(0.92, 0.98, 1.0, 0.95)
	add_child(_foam)
	_spray = CPUParticles2D.new()
	_spray.amount = 50
	_spray.lifetime = 0.45
	_spray.spread = 60.0
	_spray.initial_velocity_min = 60.0
	_spray.initial_velocity_max = 150.0
	_spray.gravity = Vector2(0, 220)
	_spray.scale_amount_min = 2.0
	_spray.scale_amount_max = 4.0
	_spray.color = Color(0.9, 0.97, 1.0, 0.9)
	add_child(_spray)
	_spray.emitting = true
	_draw_head()

func _build_ride() -> void:
	_ride = Polygon2D.new()
	_ride.color = Color(0.45, 0.75, 1.0, 0.8)
	var pts := PackedVector2Array()
	for i in range(14):
		pts.append(Vector2.from_angle(i * TAU / 14.0) * Vector2(30.0, 12.0))
	_ride.polygon = pts
	add_child(_ride)

# Moves the wave head to `to`. While carrying, the player slides straight from where
# they stood to the Stairs on a splash of water, arriving together with the wave.
func _travel(to: Vector2, speed: float, carry: bool) -> void:
	var from: Vector2 = _front_pos
	var total: float = maxf(from.distance_to(to), 1.0)
	while _front_pos.distance_to(to) > 2.0:
		var dt: float = get_process_delta_time()
		_t += dt
		var step: Vector2 = _front_pos.move_toward(to, speed * dt) - _front_pos
		if step.length() > 0.01:
			_dir = step.normalized()
		_front_pos += step
		_trail.add_point(_front_pos)
		_draw_head()
		if carry and is_instance_valid(_player):
			var k: float = clampf(1.0 - _front_pos.distance_to(to) / total, 0.0, 1.0)
			var ride: Vector2 = _player_from.lerp(push_target, k)
			if _player.has_method("update_movement_visuals"):
				_player.update_movement_visuals((push_target - _player_from).normalized())
			_player.global_position = ride
			if _ride:
				_ride.global_position = ride + Vector2(0, 14) + Vector2(sin(_t * 18.0) * 2.0, 0)
		await get_tree().process_frame

func _draw_head() -> void:
	var n: Vector2 = _dir.orthogonal()
	var half: float = wave_width * 0.5 + sin(_t * 14.0) * 3.0
	var tip: Vector2 = _front_pos + _dir * 26.0
	var pts := PackedVector2Array()
	for i in range(9): # rounded wave head, bulging forward
		var a: float = lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
		pts.append(_front_pos + n * sin(a) * half + _dir * cos(a) * 26.0)
	pts.append(_front_pos - _dir * 12.0 + n * half)
	_front.polygon = pts
	_foam.polygon = PackedVector2Array([
		tip + n * 6.0, tip - _dir * 6.0 + n * (half - 4.0),
		tip - _dir * 10.0 + n * (half - 8.0), tip - _dir * 4.0,
		tip - _dir * 10.0 - n * (half - 8.0), tip - _dir * 6.0 - n * (half - 4.0), tip - n * 6.0,
	])
	_spray.position = tip
	_spray.direction = _dir

func _pop(text: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.8, 0.96, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	l.position = pos
	l.z_index = 20
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", pos.y - 24.0, 0.8)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func _finish() -> void:
	if is_instance_valid(_player) and _player.has_method("update_movement_visuals"):
		_player.update_movement_visuals(Vector2.ZERO)
	_spray.emitting = false
	var tw := create_tween().set_parallel(true) # water drains away
	tw.tween_property(_trail, "modulate:a", 0.0, 1.0)
	tw.tween_property(_front, "modulate:a", 0.0, 0.6)
	tw.tween_property(_foam, "modulate:a", 0.0, 0.6)
	if _ride:
		tw.tween_property(_ride, "modulate:a", 0.0, 0.5)
	await DialogueBox.start_dialogue([{"speaker": "You", "text": "...Guess I should take the stairs."}], _player)
	if is_instance_valid(_player):
		_player.can_move = true
	queue_free()
