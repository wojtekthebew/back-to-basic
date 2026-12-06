# res://scripts/SaraOfficeTalk.gd
# Talk to Intern Sara while the Manager is yelling at her: she whispers that the Manager's
# oat latte never arrived. That sets the flag that makes the breakroom Coffee Station
# pop out the Manager's cup, so the player learns the latte order is the way in.
extends Area2D

const HINT_FLAG := "manager_latte_hint"
@export var talk_size: Vector2 = Vector2(36, 48)

func _ready() -> void:
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = talk_size
	col.shape = rect
	add_child(col)

func interact(player: CharacterBody2D) -> void:
	if GameState.has_manager_coffee:
		await DialogueBox.start_dialogue([
			{"speaker": "Intern Sara", "text": "Is that... the oat latte?! Quick, give it to her before she schedules my funeral!"},
		], player)
		return
	if HINT_FLAG in GameState.collected_items:
		await DialogueBox.start_dialogue([
			{"speaker": "Intern Sara", "text": "Please. The oat latte. The breakroom machine is out by the cubicles. I'm begging you."},
		], player)
		return
	GameState.collected_items.append(HINT_FLAG)
	await DialogueBox.start_dialogue([
		{"speaker": "Intern Sara", "text": "*whispering* Don't make eye contact. She hasn't had her latte yet."},
		{"speaker": "Intern Sara", "text": "Oat milk, extra hot. The breakroom machine jammed and she won't let me leave her sight."},
		{"speaker": "Intern Sara", "text": "If somebody brought it to her... she might actually stop yelling. For like four minutes."},
	], player)
