# res://scripts/EnemyNPC.gd
extends StaticBody2D

@export var enemy_id: String = "security_guard"
@export var display_name: String = "Security Guard"
@export var overworld_texture: Texture2D
@export var fight_texture: Texture2D
@export var fight_hurt_texture: Texture2D
@export var max_hp: int = 60
@export var attack_damage: int = 15
@export var undodgeable_wipe: bool = false # Check ON for the Hallway Janitor!

@export_group("Attacks (2 Unique Patterns)")
@export_enum("horizontal_wave", "falling_objects", "coffee_orders", "spreadsheet_rain", "ceo_synergy") var attack_1: String = "horizontal_wave"
@export_enum("horizontal_wave", "falling_objects", "coffee_orders", "spreadsheet_rain", "ceo_synergy") var attack_2: String = "falling_objects"

@export_group("Dialogue")
@export_multiline var starter_dialogue: Array[String] = ["Halt! Show your badge!"]
@export_multiline var mid_fight_banter: Array[String] = ["Not bad...", "Stop slapping me!"]
@export_multiline var talk_responses: Array[String] = ["You try to reason with him. He just stares."]
@export_multiline var defeat_dialogue: Array[String] = ["Ugh... fine, go ahead."]
@export_multiline var player_loss_dialogue: Array[String] = ["Back to the lobby with you!"]

@export_file("*.tscn") var battle_scene_path: String = "res://scenes/BossBattle.tscn"

@onready var sprite: Sprite2D = $Sprite2D
var triggered: bool = false

func _ready() -> void:
	if overworld_texture:
		sprite.texture = overworld_texture
	if enemy_id in GameState.defeated_enemies:
		queue_free()

func interact(player: CharacterBody2D) -> void:
	if triggered:
		return
	triggered = true
	player.can_move = false

	# Save current room path so BossBattle knows where to return
	GameState.return_scene_path = get_tree().current_scene.scene_file_path
	GameState.active_enemy = {
		"id": enemy_id,
		"name": display_name,
		"fight_texture": fight_texture,
		"fight_hurt_texture": fight_hurt_texture,
		"max_hp": max_hp,
		"damage": attack_damage,
		"undodgeable": undodgeable_wipe,
		"attacks": [attack_1, attack_2],
		"starter_dialogue": starter_dialogue,
		"banter": mid_fight_banter,
		"talk_responses": talk_responses,
		"defeat_dialogue": defeat_dialogue,
		"loss_dialogue": player_loss_dialogue
	}

	get_tree().change_scene_to_file(battle_scene_path)
