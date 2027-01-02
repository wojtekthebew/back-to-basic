# res://scripts/SaraOfficeTalk.gd
# Talk to Intern Sara while the Manager is yelling at her: she whispers that the Manager's
# oat latte never arrived. That sets the flag that makes the breakroom Coffee Station
# pop out the Manager's cup, so the player learns the latte order is the way in.
extends Area2D

const HINT_FLAG := "manager_latte_hint"
@export var talk_size: Vector2 = Vector2(36, 48)
@export var body_size: Vector2 = Vector2(22, 28) # Solid hitbox so you can't walk through her
var display_name: String = "Intern Sara" # Shown on the [SPACE] prompt

func _ready() -> void:
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = talk_size
	col.shape = rect
	add_child(col)
	var body := StaticBody2D.new()
	var body_col := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = body_size
	body_col.shape = body_rect
	body.add_child(body_col)
	add_child(body)

func interact(player: CharacterBody2D) -> void:
	if GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	if GameState.has_manager_coffee:
		await DialogueBox.start_dialogue([
			{"speaker": "Intern Sara", "text": "Is that... the oat latte?! Quick, give it to her before she schedules my funeral!"},
		], player)
		return
	if GameState.has_flag(HINT_FLAG):
		await DialogueBox.start_dialogue([
			{"speaker": "Intern Sara", "text": "Please. The oat latte. The breakroom machine is out by the cubicles. I'm begging you."},
		], player)
		return
	GameState.set_flag(HINT_FLAG)
	await DialogueBox.start_dialogue([
		{"speaker": "Intern Sara", "text": "*whispering* Don't make eye contact. She hasn't had her latte yet."},
		{"speaker": "Intern Sara", "text": "Welcome to M.G.M.T. Missed Goals, Moved Timelines. She had it printed on the door."},
		{"speaker": "Intern Sara", "text": "Oat milk, extra hot. The breakroom machine jammed and she won't let me leave her sight."},
		{"speaker": "Intern Sara", "text": "If somebody brought it to her... she might actually stop yelling. For like four minutes."},
	], player)
