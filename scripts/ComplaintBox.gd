# res://scripts/ComplaintBox.gd
extends StaticBody2D

const FILED_FLAG: String = "mailroom_complaint_filed"

var display_name: String = "HR Complaint Box"

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	if GameState.has_flag(FILED_FLAG):
		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "Still listening. Still chewing."},
		], player)
		return

	var prompt: Array[Dictionary] = [
		{"speaker": "", "text": "A brass slot labeled: ANONYMOUS HR COMPLAINTS. The chute goes straight into the shredder."},
	]
	var choice: int = await DialogueBox.ask_choice(prompt, ["File Complaint", "File Complaint (Urgent)"], player)
	if DialogueBox.last_closed_by_force or not is_inside_tree() or choice < 0:
		return

	GameState.set_flag(FILED_FLAG)
	GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev4.wav", -12.0, 0.85)
	await DialogueBox.start_dialogue([
		{"speaker": "", "text": "Your feedback is very important to us. It is now mulch."},
	], player)
