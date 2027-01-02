# res://scripts/Elevator.gd
extends StaticBody2D

@export var locked_message: String = "The elevator is locked down by the Janitor. Better take the stairs."
var display_name: String = "Elevator"

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	if not ("Janitor" in GameState.defeated_enemies):
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -9.0, 0.72)
		await DialogueBox.start_dialogue([{"speaker": "", "text": locked_message}], player)
		return
	var cur_scene: Node = get_tree().current_scene if get_tree() else null
	var cur_path: String = cur_scene.scene_file_path if cur_scene != null else ""
	var destinations: Array[Dictionary] = GameState.get_elevator_destinations(cur_path)
	if destinations.is_empty():
		await DialogueBox.start_dialogue([{"speaker": "", "text": "No other floors unlocked yet. Try the stairs."}], player)
		return
	var labels: Array[String] = []
	for dest: Dictionary in destinations:
		labels.append(str(dest.get("label", "")))
	labels.append("Stay here")
	var prompt: Array[Dictionary] = [{"speaker": "", "text": "B.A.S.I.C. Lift - Select a floor:"}]
	var choice: int = await DialogueBox.ask_choice(prompt, labels, player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return
	if choice < 0 or choice >= destinations.size():
		return
	var target: Dictionary = destinations[choice]
	var target_scene: String = str(target.get("scene", ""))
	var target_spawn: String = str(target.get("spawn", "from_elevator"))
	var target_label: String = str(target.get("label", ""))
	if target_scene == "":
		return
	if is_instance_valid(player) and "can_move" in player:
		player.can_move = false
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev2.wav", -10.0, 1.0)
	GameState.change_room(target_scene, target_spawn, target_label)
