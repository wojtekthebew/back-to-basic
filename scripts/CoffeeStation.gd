# res://scripts/CoffeeStation.gd
extends StaticBody2D

@export var station_texture: Texture2D
@export var one_time_use: bool = false
@export var heal_message: String = "You chugged burnt breakroom coffee. HP restored to 100!"
@export var full_hp_message: String = "The coffee pot is warm, but you're already at full HP."

@onready var sprite: Sprite2D = $Sprite2D
var used: bool = false

func _ready() -> void:
	if station_texture:
		sprite.texture = station_texture

func interact(player: CharacterBody2D) -> void:
	if used:
		await DialogueBox.start_dialogue([{"speaker": "", "text": "The coffee pot is completely empty."}], player)
		return

	if GameState.player_hp >= GameState.player_max_hp:
		await DialogueBox.start_dialogue([{"speaker": "", "text": full_hp_message}], player)
		return

	GameState.player_hp = GameState.player_max_hp
	if one_time_use:
		used = true

	await DialogueBox.start_dialogue([{"speaker": "", "text": heal_message}], player)
