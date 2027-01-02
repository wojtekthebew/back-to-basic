# res://scripts/Player.gd
extends CharacterBody2D

@export var speed: float = 125.0
var can_move: bool = true
var facing_dir: Vector2 = Vector2.DOWN

@onready var interact_pivot: Marker2D = $InteractPivot
@onready var interact_zone: Area2D = $InteractPivot/InteractZone
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var interact_prompt: Control = get_node_or_null("InteractPrompt")

func _ready() -> void:
	add_to_group("player") # Lets cutscene scripts (e.g. Intern Sam) find the player
	_apply_room_camera_limits()
	interact_pivot.rotation = facing_dir.angle()
	update_movement_visuals(Vector2.ZERO)

	# Coming back from a fight in this same room: stand exactly where you were
	if GameState.has_return_position and get_tree().current_scene and get_tree().current_scene.scene_file_path == GameState.return_scene_path:
		GameState.has_return_position = false
		global_position = GameState.return_position
		return
	GameState.has_return_position = false

	var found_spawn: bool = false
	for marker in get_tree().get_nodes_in_group("spawn_points"):
		if marker.name == GameState.next_spawn_id:
			global_position = marker.global_position
			found_spawn = true
			break
	if not found_spawn and GameState.next_spawn_id != "" and GameState.next_spawn_id != "default":
		var scene_path: String = get_tree().current_scene.scene_file_path if get_tree().current_scene else "<unknown>"
		push_warning("Player: spawn marker '%s' not found in %s" % [GameState.next_spawn_id, scene_path])

func _apply_room_camera_limits() -> void:
	var cam := get_node_or_null("Camera2D") as Camera2D
	var room := get_tree().current_scene
	if cam == null or room == null:
		return
	var border := room.get_node_or_null("Background/WallBorder") as Control
	if border == null:
		return
	var top_bound: float = border.position.y - 64.0
	var sky := room.get_node_or_null("SkylineGlass/SkyBand") as Control
	if sky != null:
		top_bound = minf(top_bound, sky.position.y - 24.0)
	var left_l: int = maxi(0, int(floor(border.position.x - 16.0)))
	var right_l: int = mini(1152, int(ceil(border.position.x + border.size.x + 16.0)))
	var top_l: int = maxi(0, int(floor(top_bound)))
	var bottom_l: int = mini(648, int(ceil(border.position.y + border.size.y + 16.0)))
	var raw_vp: Vector2 = get_viewport_rect().size
	var zoom_vec: Vector2 = cam.zoom if (cam.zoom.x > 0.0 and cam.zoom.y > 0.0) else Vector2(2.0, 2.0)
	var vp_size: Vector2 = (raw_vp / zoom_vec) if (raw_vp.x > 0.0 and raw_vp.y > 0.0) else Vector2(576.0, 324.0)
	if float(right_l - left_l) >= vp_size.x:
		cam.limit_left = left_l
		cam.limit_right = right_l
	if float(bottom_l - top_l) >= vp_size.y:
		cam.limit_top = top_l
		cam.limit_bottom = bottom_l

func _physics_process(_delta: float) -> void:
	if not can_move:
		velocity = Vector2.ZERO
		if interact_prompt:
			interact_prompt.visible = false
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * speed
	move_and_slide()
	update_movement_visuals(input_dir)
	if interact_prompt:
		var near := _get_closest_interactable()
		interact_prompt.visible = near != null
		if near:
			_update_prompt_text(near)

func update_movement_visuals(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		if abs(dir.x) > abs(dir.y):
			facing_dir = Vector2.RIGHT if dir.x > 0 else Vector2.LEFT
		else:
			facing_dir = Vector2.DOWN if dir.y > 0 else Vector2.UP
		interact_pivot.rotation = facing_dir.angle()
	var prefix: String = "walk_" if dir != Vector2.ZERO else "idle_"
	_play_anim(prefix + _facing_suffix())

func _facing_suffix() -> String:
	if facing_dir == Vector2.UP:
		return "up"
	if facing_dir == Vector2.DOWN:
		return "down"
	return "side"

func _play_anim(anim_name: String) -> void:
	if not anim_sprite or not anim_sprite.sprite_frames:
		return
	anim_sprite.flip_h = facing_dir == Vector2.RIGHT # side frames are drawn facing left
	if not anim_sprite.sprite_frames.has_animation(anim_name):
		return
	if anim_sprite.animation != anim_name or not anim_sprite.is_playing():
		anim_sprite.play(anim_name)

func _unhandled_input(event: InputEvent) -> void:
	if not can_move:
		return
	if event.is_action_pressed("interact"):
		if _try_interact():
			get_viewport().set_input_as_handled()

func _try_interact() -> bool:
	var target := _get_closest_interactable()
	if target:
		_nudge_npc(target)
		target.interact(self)
		return true
	return false

# NPCs you talk to hop up a little and flash a "!" over their head.
func _nudge_npc(target: Node2D) -> void:
	var script_path: String = str(target.get_script().resource_path) if target.get_script() else ""
	if not (script_path.ends_with("HintNPC.gd") or script_path.ends_with("QuestNPC.gd")):
		return
	if "npc_name" in target and str(target.npc_name) == "":
		return
	var spr := target.get_node_or_null("Sprite2D") as Node2D
	if spr == null:
		return
	if not spr.has_meta("home_y"):
		spr.set_meta("home_y", spr.position.y)
	var home_y: float = spr.get_meta("home_y")
	var hop := spr.create_tween()
	hop.tween_property(spr, "position:y", home_y - 7.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(spr, "position:y", home_y, 0.14).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	var old := target.get_node_or_null("InteractBang")
	if old:
		old.queue_free()
	var bang := Label.new()
	bang.name = "InteractBang"
	bang.text = "!"
	bang.z_index = 30
	bang.add_theme_font_size_override("font_size", 30)
	bang.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	bang.add_theme_color_override("font_outline_color", Color.BLACK)
	bang.add_theme_constant_override("outline_size", 5)
	var top_y: float = home_y - 30.0
	var spr2d := spr as Sprite2D
	if spr2d and spr2d.texture:
		top_y = home_y - spr2d.texture.get_height() * spr2d.scale.y * 0.5 - 26.0
	bang.position = Vector2(-5.0, top_y)
	bang.scale = Vector2(0.4, 0.4)
	target.add_child(bang)
	var tw := bang.create_tween()
	tw.tween_property(bang, "scale", Vector2(1.15, 1.15), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(bang, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(0.7)
	tw.tween_property(bang, "modulate:a", 0.0, 0.25)
	tw.tween_callback(bang.queue_free)

func _get_closest_interactable() -> Node2D:
	var candidates: Array[Node2D] = []

	for body in interact_zone.get_overlapping_bodies():
		if body != self and body.has_method("interact"):
			candidates.append(body)

	for area in interact_zone.get_overlapping_areas():
		if area.has_method("interact"):
			candidates.append(area)

	var closest: Node2D = null
	var best_dist: float = INF
	for target in candidates:
		var d := global_position.distance_squared_to(target.global_position)
		if d < best_dist:
			best_dist = d
			closest = target

	return closest


# "[SPACE] Intern Sara" instead of just "[SPACE]", so you always know who you're about to talk to.
var _prompt_target: Node = null
var _prompt_text: String = ""
func _update_prompt_text(target: Node) -> void:
	var who: String = ""
	for prop: String in ["display_name", "npc_name", "speaker_name"]:
		if prop in target and str(target.get(prop)) != "":
			who = str(target.get(prop))
			break
	if who == "" and "item_type" in target:
		who = GameState.get_item_name(str(target.item_type))
	var next_text: String = "[SPACE] " + who if who != "" else "[SPACE]"
	if is_instance_valid(_prompt_target) and target == _prompt_target and next_text == _prompt_text:
		return
	_prompt_target = target
	_prompt_text = next_text
	var label := interact_prompt.get_node_or_null("Label") as Label
	if label == null:
		return
	label.text = next_text
	# Keep the prompt centred over the player as its width changes
	interact_prompt.reset_size()
	interact_prompt.position.x = -interact_prompt.size.x * 0.5
