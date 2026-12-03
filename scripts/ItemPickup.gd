# res://scripts/ItemPickup.gd
extends Area2D

@export var unique_id: String = "keycard_1" # Must be unique per item in the world
@export_enum("keycard", "tape_gun", "baton") var item_type: String = "keycard"
@export var item_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	if unique_id in GameState.collected_items:
		queue_free()
		return
	if item_texture:
		sprite.texture = item_texture

func interact(player: CharacterBody2D) -> void:
	var msg := GameState.collect_item(unique_id, item_type)
	visible = false
	$CollisionShape2D.set_deferred("disabled", true)
	if msg != "":
		await DialogueBox.start_dialogue([{"speaker": "", "text": msg}], player)
	queue_free()
