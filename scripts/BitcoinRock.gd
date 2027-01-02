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
@onready var shine: ColorRect = get_node_or_null("Shine")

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
	if GameState.has_flag(rock_id) or drop_unique_id in GameState.collected_items:
		if not (drop_unique_id in GameState.collected_items):
			ItemDrops.spawn_drop(get_parent(), global_position, global_position + drop_offset, drop_unique_id, drop_type, false)
		queue_free()
		return

	if shine:
		shine.modulate.a = 0.25
		var pulse := create_tween().set_loops()
		pulse.tween_property(shine, "modulate:a", 0.65, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse.tween_property(shine, "modulate:a", 0.25, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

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
			status_label.pivot_offset = status_label.size * 0.5
			status_label.scale = Vector2(1.25, 1.25)
			var pop := create_tween()
			pop.tween_property(status_label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	breaking = true
	GameState.set_flag(rock_id)
	GameState.play_sfx_path("res://assets/audio/sfx/Hit_Critical.wav", -6.0, 1.0)
	_spawn_shatter_burst()
	visible = false
	$CollisionShape2D.set_deferred("disabled", true)

	await DialogueBox.start_dialogue([
		{"speaker": "", "text": "*CRASH!* The display case shatters and the BitCoin rolls out!"}
	], player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		if DialogueBox.last_closed_by_force and is_inside_tree() and get_parent() != null:
			ItemDrops.spawn_drop(get_parent(), global_position, global_position + drop_offset, drop_unique_id, drop_type, false)
			queue_free()
		return

	ItemDrops.spawn_drop(get_parent(), global_position, global_position + drop_offset, drop_unique_id, drop_type, true)
	queue_free()

func _spawn_shatter_burst() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var burst := CPUParticles2D.new()
	burst.global_position = global_position
	burst.z_index = 25
	burst.emitting = false
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 18
	burst.lifetime = 0.45
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 60.0
	burst.initial_velocity_max = 160.0
	burst.gravity = Vector2(0.0, 320.0)
	burst.scale_amount_min = 3.0
	burst.scale_amount_max = 6.0
	burst.color = Color(0.65, 0.90, 1.0, 0.95)
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.88, 0.35, 1.0))
	grad.set_color(1, Color(0.55, 0.90, 1.0, 0.0))
	burst.color_ramp = grad
	parent_node.add_child(burst)
	burst.emitting = true
	get_tree().create_timer(0.5, false).timeout.connect(Callable(burst, "queue_free"))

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
