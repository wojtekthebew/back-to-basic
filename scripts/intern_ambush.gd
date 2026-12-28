# res://scripts/InternAmbush.gd
extends Area2D

@export var ambush_id: String = "cubicle_intern_ambush"
@export var target_enemy: StaticBody2D # Drag the Intern or Boss EnemyNPC here in Inspector

@export_group("Ambush Dialogue")
@export var speaker_name: String = "" # Leave blank to auto-use target_enemy's display_name
@export_multiline var ambush_dialogue: Array[String] = [
	"Hey! You're not cleared for this floor!",
	"Get over here right now!"
]

@export_group("Walk")
# ON = skip PathPoints: the player walks in one straight line (the hypotenuse) right up to the enemy,
# and the camera glides back to the player during the walk instead of before it.
@export var walk_straight_to_target: bool = false
@export var stop_distance: float = 40.0 # How far from the enemy the player stops

@onready var path_points: Node2D = $PathPoints
var triggered: bool = false

func _ready() -> void:
	if (ambush_id != "" and ambush_id in GameState.defeated_enemies) or not is_instance_valid(target_enemy):
		queue_free()
		return
	if "enemy_id" in target_enemy and target_enemy.enemy_id in GameState.defeated_enemies:
		queue_free()
		return
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if triggered or not body.is_in_group("player"):
		return
	triggered = true

	var player := body as CharacterBody2D
	if player == null:
		return
	player.can_move = false
	GameState.in_cutscene = true
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 1. Pan player's Camera2D over to the stationary enemy/boss
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	var cam_home: Vector2 = cam.position if cam else Vector2.ZERO
	if cam and is_instance_valid(target_enemy):
		var pan_in := create_tween()
		pan_in.tween_property(cam, "global_position", target_enemy.global_position, 0.6).set_trans(Tween.TRANS_SINE)
		await pan_in.finished
		if not is_inside_tree() or not is_instance_valid(player):
			GameState.in_cutscene = false
			return

	# 2. Build and play Inspector dialogue lines
	if not ambush_dialogue.is_empty():
		var resolved_speaker := speaker_name
		if resolved_speaker == "" and is_instance_valid(target_enemy) and "display_name" in target_enemy:
			resolved_speaker = target_enemy.display_name

		var lines: Array[Dictionary] = []
		for text_line in ambush_dialogue:
			lines.append({"speaker": resolved_speaker, "text": text_line})
		await DialogueBox.start_dialogue(lines)
		if not is_inside_tree() or not is_instance_valid(player):
			GameState.in_cutscene = false
			return

	if walk_straight_to_target and is_instance_valid(target_enemy):
		# 3+4. One straight walk to the enemy while the camera eases back onto the player
		if is_instance_valid(cam):
			var glide := create_tween()
			glide.tween_property(cam, "position", cam_home, 0.5).set_trans(Tween.TRANS_SINE)
		var to_enemy: Vector2 = target_enemy.global_position - player.global_position
		var walk_dist: float = to_enemy.length() - stop_distance
		if walk_dist > 1.0:
			var dest: Vector2 = player.global_position + to_enemy.normalized() * walk_dist
			if player.has_method("update_movement_visuals"):
				player.update_movement_visuals(to_enemy.normalized())
			var straight := create_tween()
			straight.tween_property(player, "global_position", dest, walk_dist / player.speed)
			await straight.finished
			if not is_inside_tree() or not is_instance_valid(player):
				GameState.in_cutscene = false
				return
	else:
		# 3. Return camera to player
		if is_instance_valid(cam):
			var pan_back := create_tween()
			pan_back.tween_property(cam, "position", cam_home, 0.4)
			await pan_back.finished
			if not is_inside_tree() or not is_instance_valid(player):
				GameState.in_cutscene = false
				return

		# 4. Walk player through every Marker2D inside PathPoints (skips automatically if none exist)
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
					if not is_inside_tree() or not is_instance_valid(player):
						GameState.in_cutscene = false
						return

	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 5. Trigger the fight (skip pre_fight_dialogue since ambush_dialogue just played)
	GameState.in_cutscene = false
	if is_instance_valid(target_enemy) and target_enemy.has_method("interact"):
		if "skip_next_pre_dialogue" in target_enemy:
			target_enemy.skip_next_pre_dialogue = true
		target_enemy.interact(player)
	else:
		player.can_move = true
