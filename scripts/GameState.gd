# res://scripts/GameState.gd
extends Node

# --- Player & Progression State ---
var player_max_hp: int = 100
var player_hp: int = 100
var next_spawn_id: String = "default"
var return_scene_path: String = ""

# --- Inventory & Puzzle Flags ---
var cracked_keycards: int = 0
var has_tape_gun: bool = false
var has_baton: bool = false
var has_fixed_keycard: bool = false

var collected_items: Array[String] = []
var defeated_enemies: Array[String] = []
var active_enemy: Dictionary = {}

@onready var fade_rect: ColorRect = $TransitionLayer/UIRoot/FadeRect
@onready var stair_label: Label = $TransitionLayer/UIRoot/StairLabel

func collect_item(unique_id: String, item_type: String) -> String:
	if unique_id in collected_items:
		return ""
	collected_items.append(unique_id)

	var pickup_msg: String = ""
	match item_type:
		"keycard":
			cracked_keycards += 1
			pickup_msg = "Obtained Cracked Keycard (%d/3)." % cracked_keycards
		"tape_gun":
			has_tape_gun = true
			pickup_msg = "Obtained the Heavy-Duty Tape Gun!"
		"baton":
			has_baton = true
			pickup_msg = "Obtained the Security Baton!"
		"security_keycard":
			pickup_msg = "Obtained the Security Keycard!"
		"physical_bitcoin":
			pickup_msg = "Obtained a Physical Bitcoin!"
		"manager_access":
			pickup_msg = "Obtained Manager's Office Clearance!"

	# Auto-combine once all 3 cracked keycards + tape gun are found
	if cracked_keycards >= 3 and has_tape_gun and not has_fixed_keycard:
		has_fixed_keycard = true
		return "Combined 3 Cracked Keycards + Tape Gun -> Repaired CEO Keycard!"

	return pickup_msg

func change_room(scene_path: String, spawn_id: String, show_text: String = "", start_floor: int = 0, end_floor: int = 0) -> void:
	next_spawn_id = spawn_id
	get_tree().paused = true

	# Fade to black
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "color:a", 1.0, 0.35)
	if show_text != "" and end_floor <= start_floor:
		stair_label.text = show_text
		tween.parallel().tween_property(stair_label, "modulate:a", 1.0, 0.35)
	await tween.finished

	# Tick floor counter (e.g., 2..15 or 16..30) while screen is black
	if end_floor > start_floor and start_floor > 0:
		stair_label.modulate.a = 1.0
		for f in range(start_floor, end_floor + 1):
			stair_label.text = "FLOOR %d" % f
			await get_tree().create_timer(0.08, true).timeout
		await get_tree().create_timer(0.35, true).timeout
	elif show_text != "":
		await get_tree().create_timer(1.0, true).timeout

	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame

	# Fade back in
	var fade_in := create_tween()
	fade_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_in.tween_property(fade_rect, "color:a", 0.0, 0.35)
	fade_in.parallel().tween_property(stair_label, "modulate:a", 0.0, 0.25)
	await fade_in.finished
	get_tree().paused = false
