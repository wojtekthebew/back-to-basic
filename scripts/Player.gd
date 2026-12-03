# res://scripts/Player.gd
extends CharacterBody2D

@export var speed: float = 160.0
var can_move: bool = true

@onready var interact_pivot: Marker2D = $InteractPivot
@onready var interact_zone: Area2D = $InteractPivot/InteractZone
@onready var anim_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")

func _ready() -> void:
	add_to_group("player") # Lets cutscene scripts (e.g. Intern 2) find the player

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
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * speed
	move_and_slide()
	update_movement_visuals(input_dir)

func update_movement_visuals(dir: Vector2) -> void:
	if dir == Vector2.ZERO:
		if anim_sprite and anim_sprite.is_playing():
			anim_sprite.stop()
			anim_sprite.frame = 0
		return

	var anim_name: String = "walk_down"
	if abs(dir.x) > abs(dir.y):
		if dir.x > 0:
			interact_pivot.rotation = 0.0
			anim_name = "walk_right"
		else:
			interact_pivot.rotation = PI
			anim_name = "walk_left"
	else:
		if dir.y > 0:
			interact_pivot.rotation = PI / 2.0
			anim_name = "walk_down"
		else:
			interact_pivot.rotation = -PI / 2.0
			anim_name = "walk_up"

	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation(anim_name):
		if anim_sprite.animation != anim_name or not anim_sprite.is_playing():
			anim_sprite.play(anim_name)

func _unhandled_input(event: InputEvent) -> void:
	if not can_move:
		return
	if event.is_action_pressed("interact"):
		_try_interact()

func _try_interact() -> void:
	for body in interact_zone.get_overlapping_bodies():
		if body.has_method("interact"):
			body.interact(self)
			return
	for area in interact_zone.get_overlapping_areas():
		if area.has_method("interact"):
			area.interact(self)
			return
