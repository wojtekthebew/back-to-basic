# res://scripts/Player.gd
extends CharacterBody2D

@export var speed: float = 160.0
var can_move: bool = true

@onready var interact_pivot: Marker2D = $InteractPivot
@onready var interact_zone: Area2D = $InteractPivot/InteractZone

func _ready() -> void:
	# Snap player to the matching spawn Marker2D when entering a room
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

	# Snap facing direction to crisp 90-degree angles for 4-dir sprites & interaction
	if input_dir != Vector2.ZERO:
		if abs(input_dir.x) > abs(input_dir.y):
			interact_pivot.rotation = 0.0 if input_dir.x > 0 else PI
		else:
			interact_pivot.rotation = PI / 2.0 if input_dir.y > 0 else -PI / 2.0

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
