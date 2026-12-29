# res://scripts/MailroomShredder.gd
extends StaticBody2D

const MEMO_ID: String = "memo_tuesday_auto"

const CHUTE_LABELS: Array[String] = [
	"Chute 1 (Green note)",
	"Chute 2 (Red note)",
	"Chute 3 (Yellow note)",
	"Step back",
]

var display_name: String = "Jammed Shredder"

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	var prompt: Array[Dictionary] = [
		{"speaker": "", "text": "An industrial shredder jammed thick with paper confetti. Three sticky notes mark the chutes."},
	]
	var choice: int = await DialogueBox.ask_choice(prompt, CHUTE_LABELS, player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return
	if choice < 0 or choice >= 3:
		return

	if choice == 0:
		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "Confetti. Still smells like somebody's notice period."},
		], player)
	elif choice == 1:
		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "Half a receipt for 'Team-Building Tacos (Qty: 1).' Expense rejected."},
		], player)
	else:
		await DialogueBox.start_dialogue([
			{"speaker": "", "text": "You tug a crinkled slip free. Behind it sits a torn yellow post-it: 'F22 - LEGACY. Bring patience. -M'"},
		], player)
		if DialogueBox.last_closed_by_force or not is_inside_tree():
			return
		if GameState.unlock_memo(MEMO_ID):
			var memo: Dictionary = GameState.MEMO_DATA.get(MEMO_ID, {}) as Dictionary
			var title: String = str(memo.get("title", MEMO_ID))
			var toast: String = "[INBOX UPDATED: %s (%d/%d)]" % [title, GameState.get_unlocked_memo_count(), GameState.MEMO_ORDER.size()]
			await DialogueBox.start_dialogue([{"speaker": "", "text": toast}], player)
