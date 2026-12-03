# res://scripts/CoffeeStation.gd
extends StaticBody2D

func interact(_player: CharacterBody2D) -> void:
	GameState.player_hp = GameState.player_max_hp
	print("Breakroom Coffee! HP restored to %d/%d" % [GameState.player_hp, GameState.player_max_hp])
