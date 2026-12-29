# res://scripts/MayaNPC.gd
extends StaticBody2D

const MET_FLAG: String = "srv_maya_met"
const USB_FLAG: String = "srv_maya_usb_taken"

var display_name: String = "Maya"

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return

	if not GameState.has_flag(MET_FLAG):
		var lines: Array[Dictionary] = []
		var rep_tier: String = GameState.get_reputation_tier()
		if rep_tier == "Empathetic (Safe)":
			lines.append({"speaker": "Maya", "text": "Wait. You talked Carl into a break AND kept Finance Guy breathing?"})
			lines.append({"speaker": "Maya", "text": "Hate to admit it, but I missed having someone up there who remembers people's names."})
		elif rep_tier == "Menace (Spicy)":
			lines.append({"speaker": "Maya", "text": "Manager just declined her own 1-on-1s and Finance Guy listed his monitors as emotional support assets."})
			lines.append({"speaker": "Maya", "text": "...Good to see you kept your touch."})
		else:
			lines.append({"speaker": "Maya", "text": "Nobody upstairs can agree if you gave them a pep talk or a threat. Half of HR is still staring at a blank form."})
			lines.append({"speaker": "Maya", "text": "Honestly? Impressive."})

		lines.append({"speaker": "Maya", "text": "Sit down a second. My back hurts from carrying a 30-story building on a beige mini-PC."})
		lines.append({"speaker": "Maya", "text": "I voted NO last Tuesday. They tried firing me too - turns out payroll still runs off a cron job under my desk."})
		lines.append({"speaker": "Maya", "text": "So they shoved me onto an unlisted floor and hoped I'd get bored."})
		lines.append({"speaker": "Maya", "text": "I jammed Floor 8 with fish tickets to buy you a week, and slipped your third keycard piece behind Sara's lanyard before her shift. HR never checks an unpaid intern."})
		lines.append({"speaker": "Maya", "text": "...And before you ask: yes, I'm still furious at Devon. Mostly I'm just sad he stopped calling."})

		await DialogueBox.start_dialogue(lines, player)
		if DialogueBox.last_closed_by_force or not is_inside_tree():
			return
		GameState.set_flag(MET_FLAG)
		await _offer_usb(player)
		return

	if not GameState.has_flag(USB_FLAG):
		await _offer_usb(player)
		return

	await DialogueBox.start_dialogue([
		{"speaker": "Maya", "text": "Go get our stupid little company back."},
	], player)

func _offer_usb(player: CharacterBody2D) -> void:
	var prompt: Array[Dictionary] = [
		{"speaker": "", "text": "Maya slides a chipped flash drive across the desk. 'v0.9. 140 lines. Zero dashboards. Want it?'"},
	]
	var choice: int = await DialogueBox.ask_choice(prompt, ["Take the Backup USB", "Leave it safe here"], player)
	if DialogueBox.last_closed_by_force or not is_inside_tree() or choice < 0:
		return

	if choice == 0:
		GameState.set_flag(USB_FLAG)
		GameState.play_sfx(GameState.pickup_sfx)
		await DialogueBox.start_dialogue([
			{"speaker": "Maya", "text": "Keep it away from anything with a slide deck installed."},
			{"speaker": "Maya", "text": "If you plug it in upstairs, maybe it remembers what this place was supposed to be."},
		], player)
	elif choice == 1:
		await DialogueBox.start_dialogue([
			{"speaker": "Maya", "text": "Fair. Safer taped under my desk with payroll anyway."},
			{"speaker": "Maya", "text": "Go get our stupid little company back."},
		], player)
