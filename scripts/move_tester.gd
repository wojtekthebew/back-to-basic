# res://scripts/move_tester.gd
# Standalone test arena to preview and verify every attack pattern in BossAttacks.gd.
extends Control

const BossAttacks = preload("res://scripts/BossAttacks.gd")
const FX = preload("res://scripts/BossFX.gd")
const BossPresentation = preload("res://scripts/BossPresentation.gd")

const MOVES: Array[String] = [
	"tutorial_cone",
	"flashlight_sweep",
	"spinning_baton",
	"baton_sweep",
	"janitor_wipe",
	"blame_game",
	"coffee_orders",
	"rush_orders",
	"paper_jam",
	"paper_pile",
	"stock_line",
	"market_crash",
	"bear_and_bull",
	"spreadsheet_rain",
	"audit_blasters",
	"insider_trading",
	"wall_slam",
	"margin_call",
	"audit_waves",
	"candlestick_waves",
	"micromanage_shrink",
	"calendar_blocks",
	"scope_creep",
	"corner_push",
	"double_booked",
	"office_maze",
	"round_of_layoffs",
	"mute_all",
	"hotel_wifi",
	"restructuring",
	"screen_share_crop",
	"cursor_drag",
	"ceo_synergy",
	"stock_shrink",
	"infinity",
	"infinity_top",
	"infinity_bottom",
	"double_infinity",
	"executive_review",
	"horizontal_wave",
	"falling_objects",
]

# Which character uses which attack (copied from the room scenes' EnemyNPC settings).
# "a+b" = the game plays a, then b, in the same turn. Update this if a boss's attacks change.
const GROUPS: Array = [
	{"name": "Security Guard (Outside)", "boss": "security", "style": "guard", "moves": ["tutorial_cone", "baton_sweep", "spinning_baton+baton_sweep", "flashlight_sweep", "spinning_baton"]},
	{"name": "Hallway Janitor (Lobby)", "boss": "janitor", "style": "default", "moves": ["janitor_wipe"]},
	{"name": "Intern Sara (Cubicles)", "boss": "intern1", "style": "intern", "moves": ["blame_game", "paper_jam", "blame_game+paper_pile", "coffee_orders"]},
	{"name": "Intern Sam", "boss": "intern2", "style": "intern", "moves": ["paper_pile"]},
	{"name": "Manager", "boss": "manager", "style": "manager", "moves": ["calendar_blocks", "coffee_orders", "scope_creep", "rush_orders", "double_booked", "P2: micromanage_shrink", "P2: office_maze", "P2: calendar_blocks+rush_orders", "P2: scope_creep", "P2: double_booked+coffee_orders"]},
	{"name": "Accountant (Fund Office)", "boss": "finance", "style": "finance", "moves": ["stock_line", "bear_and_bull", "market_crash", "bear_and_bull+spreadsheet_rain", "P2: margin_call", "P2: candlestick_waves+insider_trading", "P2: audit_waves", "P2: insider_trading", "P2: spreadsheet_rain+audit_waves"]},
	{"name": "C.E.O.", "boss": "CEO", "style": "ceo", "moves": ["hotel_wifi", "mute_all", "round_of_layoffs", "P2: ceo_synergy", "P2: double_infinity", "P2: screen_share_crop", "P2: cursor_drag", "P3: executive_review"]},
]

# Talk modes from the real battle: Safe talk = debuffed next turn, Spicy talk = 1.28x speed.
enum TalkMode { NORMAL, DEBUFFED, BUFFED }
const SPICY_SPEED_MULT: float = 1.28

const SOUL_SPEED: float = 180.0
const SOUL_RADIUS: float = 17.0
const DEFAULT_BOX_SIZE := Vector2(420.0, 260.0)
const BOX_CENTER_Y := -190.0

@onready var move_list: VBoxContainer = $LeftPanel/VBox/Scroll/MoveList
@onready var debuff_toggle: CheckButton = $LeftPanel/VBox/DebuffCheck
@onready var run_all_btn: Button = $LeftPanel/VBox/RunAllButton
@onready var status_label: Label = $StatusLabel
@onready var dodge_box: Panel = $DodgeBox
@onready var soul_player: CharacterBody2D = $SoulPlayer
@onready var box_bullets: Node2D = $BoxBullets
@onready var bullet_container: Node2D = $BoxBullets
@onready var arena_bullets: Node2D = $ArenaBullets

var enemy_data: Dictionary = {"damage": 15}
var maze_cleared: bool = false
var in_dodge_phase: bool = false
var invuln_timer: float = 0.0
var soul_facing: Vector2 = Vector2.DOWN
var hits_taken: int = 0
var run_token: int = 0
var color_bullets: Array[Area2D] = []
var box_sides: Dictionary = {"left": true, "right": true, "top": true, "bottom": true}
var no_box_mode: bool = false
signal _box_tween_resolved(id: int)
var box_tween: Tween = null
var _box_tween_id: int = 0
var _shake_tween: Tween = null
var box_home_center: Vector2 = Vector2.ZERO
var talk_mode: int = TalkMode.NORMAL
var mode_select: OptionButton = null
var running_move_token: int = -1 # run_token of the move whose script is still playing, -1 = none

# Boss shown above the box, like the real fight (same sprite, idle motion and box colour).
# BossAttacks/BossPresentation read these names, so they match BossBattle.gd.
var enemy_top_sprite: TextureRect = null
var base_enemy_top_pos: Vector2 = Vector2.ZERO
var enemy_act_offset: Vector2 = Vector2.ZERO
var enemy_hp: int = 100
var enemy_max_hp: int = 100
var phase_2_box_open: bool = false
var boss_name_label: Label = null
var current_boss: String = "?"
var idle_time: float = 0.0
const BOSS_SIZE := Vector2(210, 210)
const BOX_BORDER := {"guard": Color(0.95, 0.82, 0.25), "intern": Color(0.85, 0.68, 0.48), "finance": Color(0.25, 0.9, 0.45), "manager": Color(0.95, 0.28, 0.28), "ceo": Color(0.32, 0.68, 1.0)}

func _ready() -> void:
	var vbox: VBoxContainer = debuff_toggle.get_parent()
	# Talk mode picker replaces the old Debuffed checkbox
	debuff_toggle.visible = false
	mode_select = OptionButton.new()
	mode_select.add_item("Normal", TalkMode.NORMAL)
	mode_select.add_item("Debuffed (Safe Talk)", TalkMode.DEBUFFED)
	mode_select.add_item("Buffed (Spicy Talk, 1.28x)", TalkMode.BUFFED)
	mode_select.focus_mode = Control.FOCUS_NONE
	mode_select.item_selected.connect(func(i: int): talk_mode = mode_select.get_item_id(i))
	vbox.add_child(mode_select)
	vbox.move_child(mode_select, debuff_toggle.get_index())

	run_all_btn.focus_mode = Control.FOCUS_NONE
	run_all_btn.pressed.connect(_on_run_all)
	var stop_btn := Button.new()
	stop_btn.text = "STOP"
	stop_btn.focus_mode = Control.FOCUS_NONE
	stop_btn.modulate = Color(1.0, 0.55, 0.55)
	stop_btn.pressed.connect(_on_stop)
	vbox.add_child(stop_btn)
	vbox.move_child(stop_btn, run_all_btn.get_index() + 1)

	enemy_top_sprite = TextureRect.new()
	enemy_top_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_top_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_top_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	enemy_top_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enemy_top_sprite.size = BOSS_SIZE
	enemy_top_sprite.visible = false
	add_child(enemy_top_sprite)
	move_child(enemy_top_sprite, dodge_box.get_index()) # behind the box and the bullets
	boss_name_label = FX.outlined_label("", 15, Color(1.0, 0.9, 0.6))
	boss_name_label.size = Vector2(300, 20)
	boss_name_label.visible = false
	add_child(boss_name_label)

	var scroll: ScrollContainer = move_list.get_parent()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED # keep the per-character Run buttons visible
	var groups: Array = GROUPS.duplicate(true)
	groups.append({"name": "Other / not used by a boss", "moves": _unassigned_moves()})
	for g in groups:
		var header := HBoxContainer.new()
		var lbl := Label.new()
		lbl.text = str(g["name"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.38))
		lbl.add_theme_font_size_override("font_size", 13)
		header.add_child(lbl)
		var group_moves: Array = g["moves"]
		var run_group := Button.new()
		run_group.text = "Run all"
		run_group.focus_mode = Control.FOCUS_NONE
		var group_ref: Dictionary = g
		run_group.pressed.connect(func(): _run_list(_with_boss(group_moves, group_ref), str(g["name"])))
		header.add_child(run_group)
		move_list.add_child(header)
		for entry in group_moves:
			var btn := Button.new()
			btn.text = "   " + str(entry)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.focus_mode = Control.FOCUS_NONE
			btn.clip_text = true
			btn.add_theme_font_size_override("font_size", 13)
			btn.tooltip_text = str(entry)
			var move_name: String = str(entry)
			btn.pressed.connect(func(): _run_single(move_name, group_ref))
			move_list.add_child(btn)
	_update_status("Pick a move on the left (or Run All)")

# Moves in MOVES that no boss uses on their own
func _unassigned_moves() -> Array:
	var used := {}
	for g in GROUPS:
		for entry in g["moves"]:
			for part in _strip_phase(str(entry)).split("+", false):
				used[part.strip_edges()] = true
	var out: Array = []
	for m in MOVES:
		if not used.has(m):
			out.append(m)
	return out

func _strip_phase(entry: String) -> String:
	var i := entry.find(": ")
	return entry.substr(i + 2) if i != -1 else entry

func _on_stop() -> void:
	run_token += 1 # cancels Run All / any running move
	in_dodge_phase = false
	_clear_bullets()
	await reset_dodge_box(0.15)
	_update_status("Stopped.  |  Hits: %d" % hits_taken)

func _physics_process(delta: float) -> void:
	box_bullets.position = dodge_box.position
	if invuln_timer > 0.0:
		invuln_timer -= delta
		soul_player.modulate.a = 0.4 if fmod(invuln_timer, 0.12) > 0.06 else 1.0
	else:
		soul_player.modulate.a = 1.0

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	soul_player.velocity = dir * SOUL_SPEED
	soul_player.move_and_slide()
	_clamp_soul()
	_update_soul_anim(dir)

	var i := color_bullets.size() - 1
	while i >= 0:
		var b: Area2D = color_bullets[i]
		if not is_instance_valid(b):
			color_bullets.remove_at(i)
		elif b.monitoring and b.overlaps_body(soul_player) and is_bullet_hit_valid(b):
			damage_player(enemy_data.get("damage", 15))
		i -= 1

func _update_soul_anim(dir: Vector2) -> void:
	var anim := soul_player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if not anim or not anim.sprite_frames:
		return
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			soul_facing = Vector2.RIGHT if dir.x > 0.0 else Vector2.LEFT
		else:
			soul_facing = Vector2.DOWN if dir.y > 0.0 else Vector2.UP
	var suffix: String = "side"
	if soul_facing == Vector2.UP:
		suffix = "up"
	elif soul_facing == Vector2.DOWN:
		suffix = "down"
	var anim_name: String = ("walk_" if dir != Vector2.ZERO else "idle_") + suffix
	anim.flip_h = soul_facing == Vector2.RIGHT # side frames face left
	if anim.sprite_frames.has_animation(anim_name) and (anim.animation != anim_name or not anim.is_playing()):
		anim.play(anim_name)

func register_color_bullet(area: Area2D) -> void:
	color_bullets.append(area)

func is_bullet_hit_valid(bullet: Area2D) -> bool:
	if bool(bullet.get_meta("grace", false)):
		return false
	var mode: String = str(bullet.get_meta("color_mode", "red"))
	if mode == "cyan":
		return soul_player.velocity.length() > 12.0
	if mode == "orange":
		return soul_player.velocity.length() <= 12.0
	return true

func shake_box(strength: float = 5.0, duration: float = 0.14) -> void:
	if is_instance_valid(_shake_tween):
		_shake_tween.kill()
	position = Vector2.ZERO
	_shake_tween = create_tween()
	var step := duration / 4.0
	_shake_tween.tween_property(self, "position", Vector2(strength, -strength * 0.5), step)
	_shake_tween.tween_property(self, "position", Vector2(-strength, strength * 0.5), step)
	_shake_tween.tween_property(self, "position", Vector2(strength * 0.5, 0.0), step)
	_shake_tween.tween_property(self, "position", Vector2.ZERO, step)

func box_to_view(local_pos: Vector2) -> Vector2:
	return dodge_box.position + local_pos

func view_to_box(view_pos: Vector2) -> Vector2:
	return view_pos - dodge_box.position

func _clamp_soul() -> void:
	var vp := get_viewport_rect().size
	var pos := soul_player.position
	pos.x = clampf(pos.x, 290.0 + SOUL_RADIUS, vp.x - SOUL_RADIUS - 8.0)
	pos.y = clampf(pos.y, 64.0 + SOUL_RADIUS, vp.y - 84.0 - SOUL_RADIUS)
	if not no_box_mode:
		var bx := dodge_box.position
		var bsz := dodge_box.size
		if box_sides.get("left", true):
			pos.x = maxf(pos.x, bx.x + SOUL_RADIUS)
		if box_sides.get("right", true):
			pos.x = minf(pos.x, bx.x + bsz.x - SOUL_RADIUS)
		if box_sides.get("top", true):
			pos.y = maxf(pos.y, bx.y + SOUL_RADIUS)
		if box_sides.get("bottom", true):
			pos.y = minf(pos.y, bx.y + bsz.y - SOUL_RADIUS)
	soul_player.position = pos

func set_no_box_mode(enabled: bool) -> void:
	no_box_mode = enabled
	dodge_box.visible = not enabled
	box_sides = {"left": not enabled, "right": not enabled, "top": not enabled, "bottom": not enabled}

func _run_single(move_name: String, group: Dictionary = {}) -> void:
	run_token += 1
	var my_token := run_token
	_show_boss(group)
	await _execute_move(move_name, my_token)

func _on_run_all() -> void:
	var everything: Array = []
	for g in GROUPS:
		everything.append_array(_with_boss(g["moves"], g))
	everything.append_array(_with_boss(_unassigned_moves(), {}))
	await _run_list(everything, "everything")

# Pairs each move with its character so Run All shows the right boss for every move.
func _with_boss(moves: Array, group: Dictionary) -> Array:
	var out: Array = []
	for m in moves:
		out.append([str(m), group])
	return out

# Shows the character who uses this move above the box (hidden for unused moves).
func _show_boss(group: Dictionary) -> void:
	var key: String = str(group.get("boss", ""))
	if key == current_boss:
		return
	current_boss = key
	var style: String = str(group.get("style", "default"))
	enemy_data["personality_style"] = style
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.05, 0.96)
	sb.border_color = BOX_BORDER.get(style, Color(1, 1, 1, 0.85))
	sb.set_border_width_all(3)
	dodge_box.add_theme_stylebox_override("panel", sb)
	var tex: Texture2D = null
	var path := "res://assets/sprites/Boss guede/%s.png" % key
	if key != "" and ResourceLoader.exists(path):
		tex = load(path)
	enemy_top_sprite.visible = tex != null
	boss_name_label.visible = tex != null
	if tex == null:
		return
	enemy_top_sprite.texture = tex
	enemy_top_sprite.size = BOSS_SIZE
	var target := Vector2(_box_center_x() - BOSS_SIZE.x * 0.5, _box_top() - BOSS_SIZE.y - 6.0)
	boss_name_label.text = str(group.get("name", ""))
	boss_name_label.position = Vector2(_box_center_x() - 150.0, target.y - 16.0)
	# Slide in from below, like the battle intro
	base_enemy_top_pos = target + Vector2(0, 60)
	enemy_top_sprite.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "base_enemy_top_pos", target, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(enemy_top_sprite, "modulate:a", 1.0, 0.25)

func _box_center_x() -> float:
	return size.x * 0.5 if size.x > 0.0 else 576.0

func _box_top() -> float:
	var h: float = size.y if size.y > 0.0 else 648.0
	return h + BOX_CENTER_Y - DEFAULT_BOX_SIZE.y * 0.5

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	var prev_id := _box_tween_id
	_box_tween_id += 1
	if is_instance_valid(box_tween):
		box_tween.kill()
	box_tween = null
	_box_tween_resolved.emit(prev_id)

func _process(delta: float) -> void:
	box_home_center = Vector2(0.0, BOX_CENTER_Y)
	idle_time += delta
	if enemy_top_sprite and enemy_top_sprite.visible:
		BossPresentation.update_idle(self, idle_time)

func _run_list(entries: Array, label: String) -> void:
	run_token += 1
	var my_token := run_token
	for entry in entries:
		if my_token != run_token:
			return
		var move_name: String = str(entry)
		if entry is Array:
			move_name = str(entry[0])
			_show_boss(entry[1])
		await _execute_move(move_name, my_token)
		if my_token != run_token:
			return
		await get_tree().create_timer(0.45).timeout
	if my_token == run_token:
		_update_status("Finished %s (%d moves)! Hits taken: %d" % [label, entries.size(), hits_taken])

func _execute_move(move_name: String, my_token: int) -> void:
	in_dodge_phase = false # tells the move that's still playing to stop (is_turn_ended() -> true)
	_clear_bullets()
	# Wait (briefly) for the previous move's script to notice it should stop, so it
	# can't keep spawning bullets into the new move. Capped so a stuck move can't block us.
	var waited := 0.0
	if running_move_token != -1:
		_update_status("Stopping current move...")
	while running_move_token != -1 and waited < 3.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
		if my_token != run_token:
			return
	running_move_token = -1
	_clear_bullets()
	await reset_dodge_box(0.0)
	if my_token != run_token:
		return

	soul_player.position = box_to_view(dodge_box.size * 0.5)
	maze_cleared = false
	in_dodge_phase = true
	var mode_tag: String = ["", " (DEBUFFED)", " (BUFFED)"][talk_mode]
	_update_status("NOW TESTING: %s%s  |  Hits: %d" % [move_name, mode_tag, hits_taken])

	var debuffed: bool = talk_mode == TalkMode.DEBUFFED
	var speed: float = SPICY_SPEED_MULT if talk_mode == TalkMode.BUFFED else -1.0
	running_move_token = my_token
	# Same as the real battle: "a+b" plays a, clears, then plays b
	var parts: PackedStringArray = _strip_phase(move_name).split("+", false)
	for p_i in range(parts.size()):
		if is_turn_ended() or my_token != run_token:
			break
		await BossAttacks.run_pattern(self, parts[p_i].strip_edges(), debuffed, speed)
		if p_i < parts.size() - 1 and not is_turn_ended():
			_clear_bullets()
			if not phase_2_box_open:
				await reset_dodge_box(0.22)
				if my_token != run_token or is_turn_ended():
					break
			else:
				await get_tree().create_timer(0.22).timeout
	if running_move_token == my_token:
		running_move_token = -1
	if my_token != run_token:
		return

	in_dodge_phase = false
	_clear_bullets()
	var was_no_box := no_box_mode
	await reset_dodge_box(0.2)
	if was_no_box:
		var tw := create_tween()
		tw.tween_property(soul_player, "position", box_to_view(dodge_box.size * 0.5), 0.2)
		await tw.finished
	if my_token == run_token:
		_update_status("Done: %s  |  Hits: %d" % [move_name, hits_taken])

func set_dodge_box_size(target_size: Vector2, duration: float = 0.3) -> void:
	await set_dodge_box(Vector2.ZERO, target_size, duration)

func set_dodge_box(center_offset: Vector2, target_size: Vector2, duration: float = 0.3, carry_soul: bool = false) -> void:
	var old_id := _box_tween_id
	_box_tween_id += 1
	var my_id := _box_tween_id
	if is_instance_valid(box_tween):
		box_tween.kill()
	box_tween = null
	_box_tween_resolved.emit(old_id)
	if _box_tween_id != my_id or not is_inside_tree():
		return
	var half_w := target_size.x * 0.5
	var half_h := target_size.y * 0.5
	var target_l := center_offset.x - half_w
	var target_r := center_offset.x + half_w
	var target_t := BOX_CENTER_Y + center_offset.y - half_h
	var target_b := BOX_CENTER_Y + center_offset.y + half_h
	if duration <= 0.0:
		var prev_box_pos := dodge_box.position
		dodge_box.offset_left = target_l
		dodge_box.offset_right = target_r
		dodge_box.offset_top = target_t
		dodge_box.offset_bottom = target_b
		box_bullets.position = dodge_box.position
		if carry_soul:
			soul_player.position += dodge_box.position - prev_box_pos
		_clamp_soul()
		return
	var prev_box_pos_ref := [dodge_box.position]
	var tw := create_tween().set_parallel(true)
	box_tween = tw
	tw.tween_property(dodge_box, "offset_left", target_l, duration)
	tw.tween_property(dodge_box, "offset_right", target_r, duration)
	tw.tween_property(dodge_box, "offset_top", target_t, duration)
	tw.tween_property(dodge_box, "offset_bottom", target_b, duration)
	tw.tween_method(func(_v: float):
		if not is_instance_valid(dodge_box) or not is_instance_valid(box_bullets) or not is_instance_valid(soul_player):
			return
		box_bullets.position = dodge_box.position
		if carry_soul:
			soul_player.position += dodge_box.position - prev_box_pos_ref[0]
		prev_box_pos_ref[0] = dodge_box.position
		_clamp_soul()
	, 0.0, 1.0, duration)
	tw.finished.connect(func(): _box_tween_resolved.emit(my_id), CONNECT_ONE_SHOT)
	while true:
		var resolved_id: int = await _box_tween_resolved
		if resolved_id == my_id:
			break
	if box_tween == tw:
		box_tween = null

func reset_dodge_box(duration: float = 0.2) -> void:
	set_no_box_mode(false)
	await set_dodge_box(Vector2.ZERO, DEFAULT_BOX_SIZE, duration)

func is_turn_ended() -> bool:
	return not in_dodge_phase

func damage_player(_amount: int) -> void:
	if invuln_timer > 0.0 or not in_dodge_phase:
		return
	invuln_timer = 0.5
	hits_taken += 1
	FX.player_hit(self, self, soul_player, _amount) # same hit feedback as the real battle
	shake_box(8.0, 0.2)
	_update_status("HIT!  |  Total Hits: %d" % hits_taken)

func _clear_bullets() -> void:
	color_bullets.clear()
	for child in box_bullets.get_children():
		child.queue_free()
	for child in arena_bullets.get_children():
		child.queue_free()

func _update_status(text: String) -> void:
	status_label.text = text
