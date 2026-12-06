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
	interact_pivot.rotation = facing_dir.angle()
	update_movement_visuals(Vector2.ZERO)

	# Coming back from a fight in this same room: stand exactly where you were
	if GameState.has_return_position and get_tree().current_scene and get_tree().current_scene.scene_file_path == GameState.return_scene_path:
		GameState.has_return_position = false
		global_position = GameState.return_position
		return
	GameState.has_return_position = false

	for marker in get_tree().get_nodes_in_group("spawn_points"):
		if marker.name == GameState.next_spawn_id:
			global_position = marker.global_position
			break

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
		interact_prompt.visible = _get_closest_interactable() != null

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
		_try_interact()

func _try_interact() -> void:
	var target := _get_closest_interactable()
	if target:
		target.interact(self)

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
