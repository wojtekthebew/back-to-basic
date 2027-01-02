# res://scripts/EnemyNPC.gd
extends StaticBody2D

@export var enemy_id: String = "security_guard"
@export var display_name: String = "Security Guard"
@export var overworld_texture: Texture2D
@export var fight_texture: Texture2D
@export var fight_hurt_texture: Texture2D
@export var boss_music: AudioStream
@export var max_hp: int = 60
@export var attack_damage: int = 15
@export var undodgeable_wipe: bool = false # Check ON for the Hallway Janitor!
@export var intro_slide_in: bool = false # Slide sprite up from below at battle start
@export var forfeit_immediately: bool = false # Intern Sam fake-out fight
@export var requires_talk_to_damage: bool = false # ON = Slap deals 0 until Talk is used
@export var dodges_first_slap: bool = false # Finance Guy Sans-style first-slap sidestep
@export var player_acts_first: bool = true # Undertale pacing: open AttackMenu before Turn 1
@export var use_slap_meter: bool = true # ON = TALK fills Slap Meter to unlock SLAP
@export var is_tutorial_fight: bool = false # ON = Show in-box tutorial cues on first play
@export_enum("default", "guard", "intern", "finance", "manager", "ceo", "stakeholder") var personality_style: String = "default"

@export_group("Attacks")
# Supports single patterns or "+"-separated back-to-back combos (e.g. "stock_line+audit_blasters").
# Available: horizontal_wave, falling_objects, coffee_orders, rush_orders, paper_jam, paper_pile, blame_game,
# tutorial_cone, flashlight_sweep, spinning_baton, baton_sweep, stock_line, market_crash, bear_and_bull, spreadsheet_rain,
# audit_blasters, insider_trading, wall_slam, margin_call, audit_waves, candlestick_waves,
# micromanage_shrink, calendar_blocks, scope_creep, corner_push, double_booked, office_maze,
# round_of_layoffs, mute_all, hotel_wifi, restructuring, screen_share_crop, cursor_drag, ceo_synergy,
# stock_shrink, infinity, infinity_top, infinity_bottom, double_infinity, executive_review, janitor_wipe
@export var attacks: Array[String] = ["horizontal_wave", "falling_objects"]
@export_multiline var attack_banter: Array[String] = [] # Shown in BanterBubble BEFORE each attack

@export_group("Phase 2 (Optional)")
@export var phase_2_hp_threshold: int = 0 # > 0 triggers Phase 2 when HP <= threshold
@export var phase_2_attacks: Array[String] = []
@export_multiline var phase_2_dialogue: Array[String] = []
@export_multiline var phase_2_dialogue_spicy: Array[String] = []
@export var break_box_in_phase_2: bool = false

@export_group("Phase 3 (Optional)")
@export var phase_3_hp_threshold: int = 0 # > 0 triggers Phase 3 when HP <= threshold
@export var phase_3_attacks: Array[String] = []
@export_multiline var phase_3_dialogue: Array[String] = []
@export var break_box_in_phase_3: bool = false

@export_group("Dialogue")
@export_multiline var pre_fight_dialogue: Array[String] = [] # Plays in the room before the flash & battle transition
@export_multiline var starter_dialogue: Array[String] = ["Halt! Show your badge!"]
@export_multiline var slap_story_dialogue: Array[String] = [] # Story lines played after each SLAP (so SLAP-only players still get the story!)
@export_multiline var hit_cap_dialogue: Array[String] = [] # Spoken if the player hits the 4-hit turn cap and the attack cuts short
@export_multiline var mid_fight_banter: Array[String] = ["Not bad...", "Stop slapping me!"]
@export_multiline var low_hp_dialogue: Array[String] = [] # Plays once when boss drops <= 50% HP
# Separate multi-line TALK exchanges with " | " (e.g. "You: Hey! | Guard: What? | : Narration")
@export_multiline var talk_responses: Array[String] = ["You try to reason with him. He just stares."]
@export var talk_debuff_step: int = 0 # Which talk index triggers the one-time debuff
@export var safe_talk_labels: Array[String] = [] # Button captions for Safe Talk (+50%)
@export var spicy_talk_labels: Array[String] = [] # Button captions for Spicy Talk (+100%)
@export_multiline var spicy_talk_responses: Array[String] = []
@export_multiline var defeat_dialogue: Array[String] = ["Ugh... fine, go ahead."]
@export_multiline var defeat_dialogue_spicy: Array[String] = []
@export var coffee_reaction: String = ""
@export_multiline var player_loss_dialogue: Array[String] = ["Back to the lobby with you!"]
@export var stay_after_defeat: bool = false
@export_multiline var post_defeat_dialogue: Array[String] = ["..."]

@export_group("Drops")
# Items that fall on the floor where this enemy stood once beaten. Each slot is a dropdown.
# Keep this list in sync with the items in GameState.ITEM_INFO (and ItemPickup.gd).
@export_enum("keycard", "tape_gun", "baton", "physical_bitcoin", "manager_coffee") var drops: Array[String] = []
@export var drop_offset: Vector2 = Vector2(0, 48) # Where the pile lands, relative to the enemy

@export_group("When The Player Loses")
# ON = losing still gets you past this enemy: it won't block you or re-trigger when you come back,
# so the room isn't "reset" (use for the unwinnable Janitor).
@export var loss_counts_as_cleared: bool = false
# Where losing sends you. Leave empty to go back to this room, standing where you were before the fight.
@export_file("*.tscn") var loss_scene: String = ""
@export var loss_spawn_id: String = "default" # Spawn marker name in loss_scene
@export var loss_stair_text: String = "" # Optional text on the black transition screen
@export var loss_start_floor: int = 0 # Set both floors to play the stairs counter (e.g. 2 -> 15)
@export var loss_end_floor: int = 0

@export_group("When The Player Wins")
@export_file("*.tscn") var victory_scene: String = "" # Optional: go here instead of back to the room (e.g. EndingCutscene)

@export_group("")
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/BossBattle.tscn"

@onready var sprite: Sprite2D = $Sprite2D
var triggered: bool = false
var skip_next_pre_dialogue: bool = false

func _ready() -> void:
	if overworld_texture:
		sprite.texture = overworld_texture
	if enemy_id in GameState.defeated_enemies:
		GameState.bypassed_ambushes.erase(enemy_id)
		# Beaten: leave the drops behind (uncollected ones only).
		# They pop out with a hop only right after the fight; on later visits they're just lying there.
		var fresh_win: bool = GameState.just_defeated == enemy_id
		if fresh_win:
			GameState.just_defeated = ""
		if not drops.is_empty():
			ItemDrops.spawn_drops(get_parent(), global_position, enemy_id, drops, drop_offset, fresh_win)
		if not stay_after_defeat:
			queue_free()

func interact(player: CharacterBody2D) -> void:
	if triggered or GameState.is_transitioning or GameState.in_cutscene or DialogueBox.is_active:
		return
	if enemy_id in GameState.defeated_enemies and stay_after_defeat:
		var post_lines: Array[Dictionary] = []
		for line in post_defeat_dialogue:
			post_lines.append({"speaker": display_name, "text": line})
		await DialogueBox.start_dialogue(post_lines, player)
		return
	var should_skip := skip_next_pre_dialogue
	skip_next_pre_dialogue = false

	triggered = true
	player.can_move = false
	if player.has_method("update_movement_visuals"):
		player.update_movement_visuals(Vector2.ZERO)

	if not should_skip and not pre_fight_dialogue.is_empty():
		var pre_lines: Array[Dictionary] = []
		for line in pre_fight_dialogue:
			pre_lines.append({"speaker": display_name, "text": line})
		await DialogueBox.start_dialogue(pre_lines)
		if DialogueBox.last_closed_by_force or not is_instance_valid(self) or not is_inside_tree() or not is_instance_valid(player):
			triggered = false
			if is_instance_valid(player) and not DialogueBox.last_closed_by_force and not GameState.is_transitioning and not GameState.in_cutscene:
				player.can_move = true
			return

	# Save current room + where the player stands, so BossBattle can put them back exactly there
	var cur := get_tree().current_scene
	if cur == null:
		triggered = false
		if is_instance_valid(player):
			player.can_move = true
		return
	GameState.return_scene_path = cur.scene_file_path
	GameState.return_position = player.global_position
	GameState.has_return_position = true
	GameState.active_enemy = {
		"id": enemy_id,
		"name": display_name,
		"fight_texture": fight_texture,
		"fight_hurt_texture": fight_hurt_texture,
		"boss_music": boss_music,
		"max_hp": max_hp,
		"damage": attack_damage,
		"undodgeable": undodgeable_wipe,
		"intro_slide_in": intro_slide_in,
		"forfeit_immediately": forfeit_immediately,
		"requires_talk_to_damage": requires_talk_to_damage,
		"dodges_first_slap": dodges_first_slap,
		"player_acts_first": player_acts_first,
		"use_slap_meter": use_slap_meter,
		"is_tutorial_fight": is_tutorial_fight,
		"personality_style": personality_style,
		"attacks": attacks.duplicate(),
		"attack_banter": attack_banter.duplicate(),
		"phase_2_hp_threshold": phase_2_hp_threshold,
		"phase_2_attacks": phase_2_attacks.duplicate(),
		"phase_2_dialogue": phase_2_dialogue.duplicate(),
		"phase_2_dialogue_spicy": phase_2_dialogue_spicy.duplicate(),
		"break_box_in_phase_2": break_box_in_phase_2,
		"phase_3_hp_threshold": phase_3_hp_threshold,
		"phase_3_attacks": phase_3_attacks.duplicate(),
		"phase_3_dialogue": phase_3_dialogue.duplicate(),
		"break_box_in_phase_3": break_box_in_phase_3,
		"starter_dialogue": starter_dialogue,
		"slap_story_dialogue": slap_story_dialogue,
		"hit_cap_dialogue": hit_cap_dialogue,
		"banter": mid_fight_banter,
		"low_hp_dialogue": low_hp_dialogue,
		"talk_responses": talk_responses,
		"talk_debuff_step": talk_debuff_step,
		"safe_talk_labels": safe_talk_labels,
		"spicy_talk_labels": spicy_talk_labels,
		"spicy_talk_responses": spicy_talk_responses,
		"defeat_dialogue": defeat_dialogue,
		"defeat_dialogue_spicy": defeat_dialogue_spicy,
		"coffee_reaction": coffee_reaction,
		"loss_dialogue": player_loss_dialogue,
		"loss_counts_as_cleared": loss_counts_as_cleared,
		"loss_scene": loss_scene,
		"loss_spawn_id": loss_spawn_id,
		"loss_stair_text": loss_stair_text,
		"loss_start_floor": loss_start_floor,
		"loss_end_floor": loss_end_floor,
		"victory_scene": victory_scene
	}

	GameState.start_battle_transition(battle_scene_path)
	if not GameState.is_transitioning:
		triggered = false
		if is_instance_valid(player):
			player.can_move = true
