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
var _owns_cutscene: bool = false

func _exit_tree() -> void:
	if _owns_cutscene:
		_owns_cutscene = false
		GameState.in_cutscene = false

func _ready() -> void:
	if (ambush_id != "" and GameState.has_event(ambush_id)) or not is_instance_valid(target_enemy):
		queue_free()
		return
	if "enemy_id" in target_enemy:
		var eid: String = str(target_enemy.enemy_id)
		if eid in GameState.defeated_enemies:
			queue_free()
			return
		if eid in GameState.bypassed_ambushes:
			if eid == "intern":
				GameState.bypassed_ambushes.erase("intern")
				_reposition_player_west.call_deferred()
				return
			queue_free()
			return
	body_entered.connect(_on_body_entered)

func _reposition_player_west() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if is_instance_valid(player):
		var new_y: float = 346.0 if (player.global_position.y >= 355.0 and player.global_position.y <= 435.0) else player.global_position.y
		player.global_position = Vector2(minf(player.global_position.x, 54.0), new_y)
	await get_tree().physics_frame
	if is_inside_tree():
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if triggered or not body.is_in_group("player"):
		return
	if GameState.in_cutscene or GameState.is_transitioning or DialogueBox.is_active:
		return
	if not is_instance_valid(target_enemy) or ("triggered" in target_enemy and target_enemy.triggered):
		return
	var player := body as CharacterBody2D
	if player == null:
		return
	triggered = true
	player.can_move = false
	GameState.in_cutscene = true
	_owns_cutscene = true
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 1. Pan player's Camera2D over to the stationary enemy/boss
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	var cam_home: Vector2 = cam.position if cam else Vector2.ZERO
	if is_instance_valid(cam) and is_instance_valid(target_enemy):
		var pan_in := cam.create_tween()
		pan_in.tween_property(cam, "global_position", target_enemy.global_position, 0.6).set_trans(Tween.TRANS_SINE)
		await pan_in.finished
		if not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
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
		if DialogueBox.last_closed_by_force or not is_inside_tree() or not is_instance_valid(player):
			_owns_cutscene = false
			GameState.in_cutscene = false
			if DialogueBox.last_closed_by_force and is_instance_valid(player) and not GameState.is_transitioning:
				player.can_move = true
				if is_instance_valid(cam):
					cam.position = cam_home
			return

	if walk_straight_to_target and is_instance_valid(target_enemy):
		# 3+4. One straight walk to the enemy while the camera eases back onto the player
		if is_instance_valid(cam):
			var glide := cam.create_tween()
			glide.tween_property(cam, "position", cam_home, 0.5).set_trans(Tween.TRANS_SINE)
		var to_enemy: Vector2 = target_enemy.global_position - player.global_position
		var walk_dist: float = to_enemy.length() - stop_distance
		if walk_dist > 1.0:
			var dest: Vector2 = player.global_position + to_enemy.normalized() * walk_dist
			if player.has_method("update_movement_visuals"):
				player.update_movement_visuals(to_enemy.normalized())
			var straight := player.create_tween()
			straight.tween_property(player, "global_position", dest, walk_dist / maxf(player.speed, 1.0))
			await straight.finished
			if not is_inside_tree() or not is_instance_valid(player):
				_owns_cutscene = false
				GameState.in_cutscene = false
				return
	else:
		# 3. Return camera to player
		if is_instance_valid(cam):
			var pan_back := cam.create_tween()
			pan_back.tween_property(cam, "position", cam_home, 0.4)
			await pan_back.finished
			if not is_inside_tree() or not is_instance_valid(player):
				_owns_cutscene = false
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
					var walk_tween := player.create_tween()
					walk_tween.tween_property(player, "global_position", marker.global_position, dist / maxf(player.speed, 1.0))
					await walk_tween.finished
					if not is_inside_tree() or not is_instance_valid(player):
						_owns_cutscene = false
						GameState.in_cutscene = false
						return

	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	# 5. Trigger the fight (skip pre_fight_dialogue since ambush_dialogue just played)
	_owns_cutscene = false
	GameState.in_cutscene = false
	if is_instance_valid(target_enemy) and target_enemy.has_method("interact"):
		if "triggered" in target_enemy and target_enemy.triggered:
			if not GameState.is_transitioning and not DialogueBox.is_active:
				player.can_move = true
			return
		if "skip_next_pre_dialogue" in target_enemy:
			target_enemy.skip_next_pre_dialogue = true
		target_enemy.interact(player)
		if is_instance_valid(target_enemy) and "triggered" in target_enemy and not target_enemy.triggered and not GameState.is_transitioning and not DialogueBox.is_active:
			player.can_move = true
	else:
		player.can_move = true
