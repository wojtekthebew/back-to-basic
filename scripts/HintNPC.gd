# res://scripts/HintNPC.gd
extends StaticBody2D

@export var npc_name: String = "Coworker"
@export_multiline var dialogue_lines: Array[String] = ["..."]
@export var sets_flag: String = ""
@export var after_flag: String = ""
@export_multiline var after_flag_lines: Array[String] = []
@export var unlocks_memo_id: String = ""
@export var inspect_image_path: String = ""
@export var inspect_image_caption: String = ""

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	var use_after: bool = after_flag != "" and not after_flag_lines.is_empty() and (GameState.has_flag(after_flag) or (after_flag == "has_fixed_keycard" and GameState.has_fixed_keycard))
	var chosen: Array[String] = after_flag_lines if use_after else dialogue_lines
	var formatted: Array[Dictionary] = []
	for text in chosen:
		formatted.append({"speaker": npc_name, "text": text})
	await DialogueBox.start_dialogue(formatted, player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return
	if sets_flag != "":
		GameState.set_flag(sets_flag)
	if inspect_image_path != "":
		await DialogueBox.show_image_popup(inspect_image_path, inspect_image_caption, player)
		if DialogueBox.last_closed_by_force or not is_inside_tree():
			return
	if unlocks_memo_id != "" and GameState.unlock_memo(unlocks_memo_id):
		var memo: Dictionary = GameState.MEMO_DATA.get(unlocks_memo_id, {}) as Dictionary
		var title: String = str(memo.get("title", unlocks_memo_id))
		var toast: String = "[INBOX UPDATED: %s (%d/%d)]" % [title, GameState.get_unlocked_memo_count(), GameState.MEMO_ORDER.size()]
		await DialogueBox.start_dialogue([{"speaker": "", "text": toast}], player)
