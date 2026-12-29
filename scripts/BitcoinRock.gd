# res://scripts/BitcoinRock.gd
extends StaticBody2D

@export var rock_id: String = "lobby_bitcoin_rock"
@export var required_quest_id: String = "quest_bitcoin"
@export_multiline var locked_message: String = "A single BitCoin sits in a locked display case. The plaque says: CORPORATE ART. DO NOT TOUCH."
@export var hits_to_break: int = 3
@export var drop_type: String = "physical_bitcoin"
@export var drop_unique_id: String = "physical_bitcoin"
@export var drop_offset: Vector2 = Vector2(0, 28)
@export var rock_texture: Texture2D

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")
@onready var placeholder: ColorRect = get_node_or_null("Placeholder")
@onready var status_label: Label = get_node_or_null("Label")

var display_name: String = "Display Case"
var hits_left: int = 3
var breaking: bool = false
var _home_x: float = 0.0
var _shaking: bool = false

func _ready() -> void:
	_home_x = position.x
	hits_left = hits_to_break
	if rock_texture and sprite:
		sprite.texture = rock_texture
		sprite.visible = true
		if placeholder:
			placeholder.visible = false

	# Already smashed earlier in this run: keep uncollected coin on floor, remove rock
	if rock_id in GameState.collected_items or drop_unique_id in GameState.collected_items:
		if not (drop_unique_id in GameState.collected_items):
			ItemDrops.spawn_drop(get_parent(), global_position, global_position + drop_offset, drop_unique_id, drop_type, false)
		queue_free()

func interact(player: CharacterBody2D) -> void:
	if breaking or _shaking or hits_left <= 0:
		return

	if required_quest_id != "" and not (required_quest_id in GameState.started_quests):
		await DialogueBox.start_dialogue([{"speaker": "", "text": locked_message}], player)
		return

	hits_left -= 1
	GameState.play_sfx_path("res://assets/audio/sfx/Hit.wav", -4.0)
	await _play_hit_shake()
	if not is_inside_tree() or not is_instance_valid(player):
		return

	if hits_left > 0:
		if status_label:
			status_label.text = "*CRACK!* (%d)" % hits_left
			status_label.visible = true
		return

	breaking = true
	GameState.collected_items.append(rock_id)
	visible = false
	$CollisionShape2D.set_deferred("disabled", true)

	await DialogueBox.start_dialogue([
		{"speaker": "", "text": "*CRASH!* The display case shatters and the BitCoin rolls out!"}
	], player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return

	ItemDrops.spawn_drop(get_parent(), global_position, global_position + drop_offset, drop_unique_id, drop_type, true)
	queue_free()

func _play_hit_shake() -> void:
	_shaking = true
	modulate = Color(1.0, 0.75, 0.4)
	var tween := create_tween()
	tween.tween_property(self, "position:x", _home_x + 6.0, 0.04)
	tween.tween_property(self, "position:x", _home_x - 6.0, 0.04)
	tween.tween_property(self, "position:x", _home_x, 0.04)
	await tween.finished
	if is_inside_tree():
		position.x = _home_x
		modulate = Color.WHITE
	_shaking = false
