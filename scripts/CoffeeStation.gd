# res://scripts/CoffeeStation.gd
extends StaticBody2D

@export var station_id: String = "coffee_station"
@export var station_texture: Texture2D
@export var one_time_use: bool = false
@export var heal_message: String = "You chugged burnt breakroom coffee. HP restored to 100!"
@export var full_hp_message: String = "The coffee pot is warm, but you're already at full HP."

@export_group("Manager's Coffee")
# ON = the first interaction pops the Manager's coffee onto the floor (needed in the Manager's office)
@export var gives_manager_coffee: bool = true
@export var manager_coffee_message: String = "A lone cup labelled MANAGER rattles off the counter onto the floor!"
@export var drop_offset: Vector2 = Vector2(0, 48) # Where the cup lands, relative to the machine
# The cup only pops out once Intern Sara (in the Manager's office) has told you the Manager is missing her latte
@export var requires_flag: String = "manager_latte_hint"

@export_group("Story Expansion")
@export var grants_extra_espresso: bool = false
@export_multiline var first_use_lines: Array[String] = []
@export_multiline var repeat_use_lines: Array[String] = []

@onready var sprite: Sprite2D = $Sprite2D
var display_name: String = "Coffee Machine"

func _ready() -> void:
	if station_texture:
		sprite.texture = station_texture

	# If already dispensed earlier in this run, leave the uncollected cup lying on the floor
	if gives_manager_coffee and _was_dispensed():
		ItemDrops.spawn_drops(get_parent(), global_position, station_id, ["manager_coffee"], drop_offset, false)

func interact(player: CharacterBody2D) -> void:
	var lines: Array[Dictionary] = []

	# 1. Heal to full, unlock thermos, and optionally grant extra espresso shot
	var did_heal: bool = false
	var unlocked_thermos: bool = false
	var granted_espresso: bool = false
	var story_seen_flag: String = station_id + "_story_seen"
	var is_first_story: bool = not GameState.has_flag(story_seen_flag)

	if grants_extra_espresso and not GameState.has_flag("srv_extra_espresso"):
		GameState.set_flag("srv_extra_espresso")
		granted_espresso = true
		is_first_story = true

	var use_custom_first: bool = is_first_story and not first_use_lines.is_empty()
	var use_custom_repeat: bool = (not is_first_story) and not repeat_use_lines.is_empty()

	if use_custom_first or use_custom_repeat:
		if GameState.player_hp < GameState.player_max_hp:
			GameState.player_hp = GameState.player_max_hp
			did_heal = true
		if not GameState.has_coffee_thermos:
			GameState.has_coffee_thermos = true
			unlocked_thermos = true
		var chosen_lines: Array[String] = first_use_lines if use_custom_first else repeat_use_lines
		for txt: String in chosen_lines:
			lines.append({"speaker": "", "text": txt})
		if unlocked_thermos:
			var already_mentions_thermos: bool = false
			for entry: Dictionary in lines:
				var entry_low: String = str(entry.get("text", "")).to_lower()
				if "thermos" in entry_low or "3 sips" in entry_low:
					already_mentions_thermos = true
					break
			if not already_mentions_thermos:
				var sips: int = 3 if GameState.has_flag("srv_extra_espresso") else 2
				lines.append({"speaker": "", "text": "You also filled a Breakroom Thermos! (Unlocks COFFEE in battle: +30 HP, %d sips per fight!)" % sips})
		if is_first_story:
			GameState.set_flag(story_seen_flag)
	else:
		if one_time_use and _was_used():
			lines.append({"speaker": "", "text": "The coffee pot is completely empty."})
		elif GameState.player_hp >= GameState.player_max_hp:
			lines.append({"speaker": "", "text": full_hp_message})
		else:
			GameState.player_hp = GameState.player_max_hp
			did_heal = true
			if one_time_use and not _was_used():
				GameState.set_flag(_used_flag())
			lines.append({"speaker": "", "text": heal_message})

		# 2. Unlock the Breakroom Thermos battle heal once per run
		if not GameState.has_coffee_thermos:
			GameState.has_coffee_thermos = true
			unlocked_thermos = true
			var sips: int = 3 if GameState.has_flag("srv_extra_espresso") else 2
			lines.append({"speaker": "", "text": "You also filled a Breakroom Thermos! (Unlocks COFFEE in battle: +30 HP, %d sips per fight!)" % sips})
		elif granted_espresso:
			lines.append({"speaker": "", "text": "(+1 Extra Espresso Shot: Thermos now holds 3 sips per fight!)"})

	if did_heal:
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -7.0, 1.0)
		_spawn_float_label("+HP", Color(0.45, 0.96, 0.55), player)
	elif granted_espresso:
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -7.0, 1.18)
		_spawn_float_label("+1 SIP", Color(0.98, 0.86, 0.36), player)
	elif unlocked_thermos:
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev5.wav", -7.0, 1.12)
		_spawn_float_label("+THERMOS", Color(0.98, 0.86, 0.36), player)

	# 3. Dispense the Manager's coffee once per run (or remind player if it's still on the floor)
	var has_coffee_hint: bool = (requires_flag == "") or GameState.has_flag(requires_flag) or GameState.has_flag("manager_latte_hint") or GameState.has_flag("manager_yelled") or GameState.has_flag("coffee_rumor_heard")
	var should_drop_coffee: bool = gives_manager_coffee and not _was_dispensed() and has_coffee_hint
	var drop_id: String = "%s_drop_0" % station_id
	if should_drop_coffee:
		GameState.set_flag(_dispensed_flag())
		lines.append({"speaker": "", "text": manager_coffee_message})
	elif gives_manager_coffee and _was_dispensed() and not (drop_id in GameState.collected_items) and not GameState.has_manager_coffee and not GameState.has_flag("manager_coffee_delivered"):
		lines.append({"speaker": "", "text": "The oat latte is sitting right next to the machine!"})

	# 4. Log a Coffee Break save (avoid duplicating line if custom copy already includes it)
	var cur_scene: Node = get_tree().current_scene if get_tree() else null
	var cur_scene_path: String = cur_scene.scene_file_path if cur_scene != null else ""
	var save_pos: Vector2 = player.global_position if is_instance_valid(player) else global_position
	var saved: bool = cur_scene_path != "" and GameState.save_game(cur_scene_path, save_pos)
	var already_mentions_break: bool = false
	for entry: Dictionary in lines:
		if "Coffee Break" in str(entry.get("text", "")):
			already_mentions_break = true
			break
	if saved and not already_mentions_break:
		lines.append({"speaker": "", "text": "You logged a Coffee Break. (Progress saved - HR won't pay for it.)"})

	await DialogueBox.start_dialogue(lines, player)
	if DialogueBox.last_closed_by_force or not is_inside_tree():
		return

	# Pop the physical pickup onto the floor after the dialogue closes
	if should_drop_coffee:
		GameState.play_sfx_path("res://assets/audio/sfx/SFX_RetroSinglev3.wav", -8.0, 1.05)
		ItemDrops.spawn_drops(get_parent(), global_position, station_id, ["manager_coffee"], drop_offset, true)

func _spawn_float_label(txt: String, col: Color, player: Node2D) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var lbl := Label.new()
	lbl.text = txt
	lbl.z_index = 35
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	var anchor := player.global_position if is_instance_valid(player) else global_position
	lbl.global_position = anchor + Vector2(-18.0, -36.0)
	parent_node.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 26.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)

func _used_flag() -> String:
	return station_id + "_used"

func _was_used() -> bool:
	return GameState.has_flag(_used_flag())

func _dispensed_flag() -> String:
	return station_id + "_dispensed"

func _was_dispensed() -> bool:
	return GameState.has_flag(_dispensed_flag())
