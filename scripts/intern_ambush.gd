# res://scripts/InternAmbush.gd
extends Area2D

@export var ambush_id: String = "cubicle_intern_ambush"
@export var intern_npc: StaticBody2D # Drag the Intern EnemyNPC here in Inspector
@onready var path_points: Node2D = $PathPoints

var triggered: bool = false

func _ready() -> void:
	if ambush_id in GameState.defeated_enemies:
		queue_free()
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if triggered or not (body is CharacterBody2D):
		return
	triggered = true

	var player := body as CharacterBody2D
	player.can_move = false
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 1. Pan player's Camera2D over to the stationary Intern
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam and intern_npc:
		var pan_in := create_tween()
		pan_in.tween_property(cam, "global_position", intern_npc.global_position, 0.6).set_trans(Tween.TRANS_SINE)
		await pan_in.finished

	# 2. Intern yells across the room
	var lines: Array[Dictionary] = [
		{"speaker": "Overworked Intern", "text": "Hey! You're not cleared for the cubicle floor!"},
		{"speaker": "Overworked Intern", "text": "I'm dragging you out—actually, walk over here first. I'm not leaving my desk."}
	]
	await DialogueBox.start_dialogue(lines)

	# 3. Return camera to player
	if cam:
		var pan_back := create_tween()
		pan_back.tween_property(cam, "position", Vector2.ZERO, 0.4)
		await pan_back.finished

	# 4. Walk player through every Marker2D inside PathPoints with proper directional animation
	for point in path_points.get_children():
		var marker := point as Marker2D
		if marker:
			var offset: Vector2 = marker.global_position - player.global_position
			var dist: float = offset.length()
			if dist > 1.0:
				if player.has_method("update_movement_visuals"):
					player.update_movement_visuals(offset.normalized())
				var walk_tween := create_tween()
				walk_tween.tween_property(player, "global_position", marker.global_position, dist / player.speed)
				await walk_tween.finished

	# Stop walk cycle at the destination
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 5. Trigger the Intern's fight
	GameState.defeated_enemies.append(ambush_id)
	if intern_npc and intern_npc.has_method("interact"):
		intern_npc.interact(player)
