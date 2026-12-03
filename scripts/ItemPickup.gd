# res://scripts/ItemPickup.gd
extends Area2D

@export var unique_id: String = "keycard_1" # Must be unique per item in the world
@export_enum("keycard", "tape_gun", "baton") var item_type: String = "keycard"

func _ready() -> void:
	if unique_id in GameState.collected_items:
		queue_free()

func interact(_player: CharacterBody2D) -> void:
	GameState.collect_item(unique_id, item_type)
	queue_free()
