# res://scripts/CoffeeStation.gd
extends StaticBody2D

@export var station_texture: Texture2D
@export var one_time_use: bool = false
@export var heal_message: String = "You chugged burnt breakroom coffee. HP restored to 100!"
@export var full_hp_message: String = "The coffee pot is warm, but you're already at full HP."

@export_group("Manager's Coffee")
# ON = the first interaction also hands you the Manager's forgotten coffee (needed in the Manager's office)
@export var gives_manager_coffee: bool = true
@export var manager_coffee_message: String = "There's a lone cup on the counter labelled MANAGER. You take it."

const MANAGER_COFFEE_ID: String = "managers_coffee" # ManagerBoss.gd checks for this id

@onready var sprite: Sprite2D = $Sprite2D
var used: bool = false

func _ready() -> void:
	if station_texture:
		sprite.texture = station_texture

func interact(player: CharacterBody2D) -> void:
	var lines: Array[Dictionary] = []

	# 1. Heal to full (or say you're already full / the pot is empty)
	if used:
		lines.append({"speaker": "", "text": "The coffee pot is completely empty."})
	elif GameState.player_hp >= GameState.player_max_hp:
		lines.append({"speaker": "", "text": full_hp_message})
	else:
		GameState.player_hp = GameState.player_max_hp
		if one_time_use:
			used = true
		lines.append({"speaker": "", "text": heal_message})

	# 2. Hand over the Manager's coffee, only once per run
	if gives_manager_coffee and not (MANAGER_COFFEE_ID in GameState.collected_items):
		var msg: String = GameState.collect_item(MANAGER_COFFEE_ID, "manager_coffee")
		lines.append({"speaker": "", "text": manager_coffee_message})
		if msg != "":
			lines.append({"speaker": "", "text": msg})

	await DialogueBox.start_dialogue(lines, player)
