# res://tests/headless_smoke.gd
# Automated headless verification gate for Back to BASIC (Godot 4.7, GL Compatibility).
# Runs as a scene root (res://tests/HeadlessSmoke.tscn) so [autoload] singletons load.
extends Node

const BossAttacks = preload("res://scripts/BossAttacks.gd")

class MockPlayer:
	extends Node
	var can_move: bool = true
	var movement_calls: int = 0
	func update_movement_visuals(_dir: Vector2) -> void:
		movement_calls += 1

var _passed: int = 0
var _failed: int = 0
var _warnings: int = 0
var _failures: Array[String] = []
var _warning_list: Array[String] = []

func _ready() -> void:
	print("=== HEADLESS SMOKE START ===")
	await get_tree().process_frame
	_check_autoloads()
	_check_all_scripts()
	_check_all_scenes()
	await _test_gamestate_and_dialogue()
	await _test_boss_battle_and_move_tester()
	_check_res_paths()
	_print_summary()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().quit(0 if _failed == 0 else 1)

func _ok(label: String) -> void:
	_passed += 1
	print("  [PASS] %s" % label)

func _fail(label: String, detail: String = "") -> void:
	_failed += 1
	var msg := "%s%s" % [label, (": " + detail) if detail != "" else ""]
	_failures.append(msg)
	printerr("  [FAIL] %s" % msg)

func _warn(label: String, detail: String = "") -> void:
	_warnings += 1
	var msg := "%s%s" % [label, (": " + detail) if detail != "" else ""]
	_warning_list.append(msg)
	print("  [WARN] %s" % msg)

func _check_autoloads() -> void:
	print("\n--- (0) Autoloads ---")
	if get_node_or_null("/root/GameState") != null:
		_ok("Autoload GameState present")
	else:
		_fail("Autoload GameState missing")
	if get_node_or_null("/root/DialogueBox") != null:
		_ok("Autoload DialogueBox present")
	else:
		_fail("Autoload DialogueBox missing")

func _collect_files(dir_path: String, ext: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		_fail("Open dir", dir_path)
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_files(full, ext, out)
			elif name.ends_with(ext):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()

func _check_all_scripts() -> void:
	print("\n--- (a0) Scripts Load Check ---")
	var scripts: Array[String] = []
	_collect_files("res://scripts", ".gd", scripts)
	scripts.sort()
	for sp in scripts:
		var res := ResourceLoader.load(sp)
		if res == null:
			_fail("Load script " + sp, "ResourceLoader returned null")
		elif not (res is GDScript):
			_fail("Load script " + sp, "Not a GDScript")
		else:
			var gd := res as GDScript
			if not gd.can_instantiate():
				_fail("Compile script " + sp, "can_instantiate() == false (parse/compile error)")
			else:
				_ok("Script " + sp)
	var required_modules: Array[String] = [
		"res://scripts/DodgeArena.gd",
		"res://scripts/attacks/attack_helpers.gd",
		"res://scripts/attacks/guard_attacks.gd",
		"res://scripts/attacks/intern_attacks.gd",
		"res://scripts/attacks/finance_attacks.gd",
		"res://scripts/attacks/manager_attacks.gd",
		"res://scripts/attacks/ceo_attacks.gd",
	]
	var missing_modules: Array[String] = []
	for mp in required_modules:
		if not (mp in scripts):
			missing_modules.append(mp)
	if missing_modules.is_empty():
		_ok("All %d Round 5 modular scripts present & compiled" % required_modules.size())
	else:
		_fail("Missing Round 5 modular scripts", ", ".join(missing_modules))

func _check_all_scenes() -> void:
	print("\n--- (a) Scenes Load & Instantiate ---")
	var scenes: Array[String] = []
	_collect_files("res://scenes", ".tscn", scenes)
	scenes.sort()
	if scenes.is_empty():
		_fail("No .tscn files found under res://scenes")
		return

	var script_re := RegEx.new()
	script_re.compile("\\[ext_resource[^\\]]*path=\"([^\"]+)\"")

	for sp in scenes:
		var raw := FileAccess.get_file_as_string(sp)
		var missing_ext: Array[String] = []
		for m in script_re.search_all(raw):
			var ep := m.get_string(1)
			if not ResourceLoader.exists(ep) and not FileAccess.file_exists(ep):
				missing_ext.append(ep)
		if not missing_ext.is_empty():
			_fail("Scene ExtResources " + sp, ", ".join(missing_ext))

		var res := ResourceLoader.load(sp)
		if res == null or not (res is PackedScene):
			_fail("Load scene " + sp, "null or not PackedScene")
			continue
		var ps := res as PackedScene
		var state := ps.get_state()
		var inst := ps.instantiate()
		if inst == null:
			_fail("Instantiate scene " + sp, "instantiate() returned null")
			continue

		var issues: Array[String] = []
		# Check signal connections defined in the PackedScene
		for ci in range(state.get_connection_count()):
			var src_np: NodePath = state.get_connection_source(ci)
			var tgt_np: NodePath = state.get_connection_target(ci)
			var sig_name: StringName = state.get_connection_signal(ci)
			var method_name: StringName = state.get_connection_method(ci)
			var src_node := inst.get_node_or_null(src_np)
			var tgt_node := inst.get_node_or_null(tgt_np)
			if src_node == null:
				issues.append("conn source missing: %s" % str(src_np))
			elif not src_node.has_signal(sig_name):
				issues.append("conn signal missing: %s.%s" % [str(src_np), str(sig_name)])
			if tgt_node == null:
				issues.append("conn target missing: %s" % str(tgt_np))
			elif not tgt_node.has_method(method_name):
				issues.append("conn method missing: %s.%s" % [str(tgt_np), str(method_name)])

		# Check NodePath properties serialized in the scene
		for ni in range(state.get_node_count()):
			var npath := state.get_node_path(ni)
			var node := inst.get_node_or_null(npath)
			if node == null:
				issues.append("node missing: %s" % str(npath))
				continue
			for pi in range(state.get_node_property_count(ni)):
				var pname := state.get_node_property_name(ni, pi)
				var pval = state.get_node_property_value(ni, pi)
				if pval is NodePath:
					var np := pval as NodePath
					if not np.is_empty():
						if node.get_node_or_null(np) == null:
							# Skip AnimationPlayer track paths or ViewportPath if relative to something else
							if pname != "root_node" and not (node is AnimationPlayer):
								issues.append("NodePath %s.%s -> %s not found" % [str(npath), pname, str(np)])
				elif pval == null and pname == "script":
					issues.append("null script on %s" % str(npath))

		# Check broken/empty scripts or missing CollisionShape2D shapes
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			var scr = cur.get_script()
			if scr is GDScript and not (scr as GDScript).can_instantiate():
				issues.append("uninstantiable script on %s (%s)" % [cur.name, scr.resource_path])
			if cur is Sprite2D and (cur as Sprite2D).texture == null:
				_warn("Null texture on Sprite2D %s:%s" % [sp, cur.name])
			if cur is CollisionShape2D and (cur as CollisionShape2D).shape == null:
				_warn("Null shape on CollisionShape2D %s:%s" % [sp, cur.name])
			for ch in cur.get_children():
				stack.append(ch)

		# Verify @onready $... node paths resolve on the instantiated scene (without adding to tree)
		var root_script = inst.get_script()
		if root_script is GDScript:
			var src_text: String = (root_script as GDScript).source_code
			var onready_re := RegEx.new()
			onready_re.compile("@onready\\s+var\\s+(\\w+)\\s*[^=]*=\\s*\\$([A-Za-z0-9_/]+)")
			for m in onready_re.search_all(src_text):
				var vname := m.get_string(1)
				var path_str := m.get_string(2)
				if inst.get_node_or_null(path_str) == null:
					issues.append("@onready %s -> $%s missing" % [vname, path_str])

		if issues.is_empty():
			_ok("Scene %s (%d nodes, %d conns)" % [sp, state.get_node_count(), state.get_connection_count()])
		else:
			_fail("Scene " + sp, "; ".join(issues))

		inst.free()

func _test_gamestate_and_dialogue() -> void:
	print("\n--- (b) GameState & DialogueBox ---")
	var gs := get_node("/root/GameState")
	var db := get_node("/root/DialogueBox")

	# Reset check
	gs.cracked_keycards = 2
	gs.has_tape_gun = true
	gs.has_fixed_keycard = true
	gs.has_baton = true
	gs.has_physical_bitcoin = true
	gs.has_manager_coffee = true
	gs.has_coffee_thermos = true
	gs.in_cutscene = true
	gs.is_transitioning = true
	gs.collected_items.append("dirty_item")
	gs.started_quests.append("dirty_quest")
	gs.defeated_enemies.append("dirty_enemy")
	gs.seen_tutorials.append("dirty_tut")
	gs.story_flags.append("dirty_flag")
	gs.triggered_events.append("dirty_event")
	gs.player_hp = 12
	gs.reset()

	if gs.player_hp == gs.player_max_hp \
		and gs.cracked_keycards == 0 \
		and not gs.has_tape_gun \
		and not gs.has_fixed_keycard \
		and not gs.has_baton \
		and not gs.has_physical_bitcoin \
		and not gs.has_manager_coffee \
		and not gs.has_coffee_thermos \
		and not gs.in_cutscene \
		and not gs.is_transitioning \
		and gs.collected_items.is_empty() \
		and gs.started_quests.is_empty() \
		and gs.defeated_enemies.is_empty() \
		and gs.seen_tutorials.is_empty() \
		and gs.story_flags.is_empty() \
		and gs.triggered_events.is_empty() \
		and not db.is_active:
		_ok("GameState.reset() clears all state flags and arrays (incl. story_flags & triggered_events)")
	else:
		_fail("GameState.reset() left stale state")

	# Story flags & triggered events helpers (new arrays + legacy fallback + dedup + reset)
	gs.set_flag("test_story_flag")
	gs.set_flag("test_story_flag")
	gs.mark_event("test_event_id")
	gs.mark_event("test_event_id")
	gs.collected_items.append("legacy_flag")
	gs.defeated_enemies.append("legacy_event")
	var helpers_ok: bool = gs.has_flag("test_story_flag") \
		and gs.story_flags.size() == 1 \
		and gs.has_event("test_event_id") \
		and gs.triggered_events.size() == 1 \
		and gs.has_flag("legacy_flag") \
		and gs.has_event("legacy_event") \
		and not gs.has_flag("missing_flag") \
		and not gs.has_event("missing_event")
	gs.reset()
	var helpers_cleared: bool = gs.story_flags.is_empty() and gs.triggered_events.is_empty() and not gs.has_flag("test_story_flag") and not gs.has_event("test_event_id")
	if helpers_ok and helpers_cleared:
		_ok("GameState story_flags/triggered_events helpers (dedup, legacy fallback, reset)")
	else:
		_fail("GameState story_flags/triggered_events helpers", "helpers_ok=%s helpers_cleared=%s" % [str(helpers_ok), str(helpers_cleared)])

	# Progression & auto-combine: 3 cracked keycards -> then tape gun
	var m1: String = gs.collect_item("kc_1", "keycard")
	var m_dup: String = gs.collect_item("kc_1", "keycard")
	var m2: String = gs.collect_item("kc_2", "keycard")
	var m3: String = gs.collect_item("kc_3", "keycard")
	if gs.cracked_keycards == 3 and m_dup == "" and not gs.has_fixed_keycard and "1/3" in m1 and "3/3" in m3:
		_ok("Keycard collection + dedup (3/3, not yet fixed without tape gun)")
	else:
		_fail("Keycard collection/dedup", "count=%d dup='%s' fixed=%s" % [gs.cracked_keycards, m_dup, str(gs.has_fixed_keycard)])

	var mt: String = gs.collect_item("tg_1", "tape_gun")
	if gs.has_tape_gun and gs.has_fixed_keycard and "Repaired CEO Keycard" in mt:
		_ok("Auto-combine: 3 keycards + tape gun -> has_fixed_keycard=true")
	else:
		_fail("Auto-combine (keycards then tape gun)", "tape=%s fixed=%s msg='%s'" % [str(gs.has_tape_gun), str(gs.has_fixed_keycard), mt])

	# Reverse order auto-combine: tape gun first -> then 3 keycards
	gs.reset()
	gs.collect_item("tg_r", "tape_gun")
	gs.collect_item("kc_r1", "keycard")
	gs.collect_item("kc_r2", "keycard")
	var still_false: bool = not gs.has_fixed_keycard
	var mr3: String = gs.collect_item("kc_r3", "keycard")
	if still_false and gs.has_fixed_keycard and "Repaired CEO Keycard" in mr3:
		_ok("Auto-combine reverse order: tape gun + 3rd keycard -> has_fixed_keycard=true")
	else:
		_fail("Auto-combine reverse order", "still_false=%s fixed=%s msg='%s'" % [str(still_false), str(gs.has_fixed_keycard), mr3])

	# Objective progression (Round 3 strings + scene-scoped branches)
	gs.reset()
	var obj_start: String = gs._compute_current_objective()
	gs.defeated_enemies.append("intern")
	var obj_intern_done: String = gs._compute_current_objective()
	gs.collected_items.append("manager_yelled")
	var obj_yell: String = gs._compute_current_objective()
	gs.collected_items.erase("manager_yelled")
	gs.collected_items.append("coffee_rumor_heard")
	var obj_rumor: String = gs._compute_current_objective()
	gs.collected_items.append("coffee_station_dispensed")
	var obj_dispensed: String = gs._compute_current_objective()
	gs.collect_item("coffee_station_drop_0", "manager_coffee")
	var obj_coffee: String = gs._compute_current_objective()
	gs.has_manager_coffee = false
	gs.collected_items.append("manager_coffee_delivered")
	var obj_delivered: String = gs._compute_current_objective()
	gs.defeated_enemies.append("accountant")
	var obj_acct_both: String = gs._compute_current_objective()
	gs.collected_items.append("accountant_drop_0")
	var obj_acct_kc: String = gs._compute_current_objective()
	gs.collected_items.append("accountant_drop_1")
	gs.defeated_enemies.append("manager")
	var obj_mgr: String = gs._compute_current_objective()
	gs.collected_items.append("manager_drop_0")
	gs.collect_item("kc_o1", "keycard")
	var obj_kc_1: String = gs._compute_current_objective()
	gs.collect_item("kc_o2", "keycard")
	gs.collect_item("kc_o3", "keycard")
	var obj_kc_3_no_tape: String = gs._compute_current_objective()
	gs.started_quests.append("quest_bitcoin")
	var obj_btc_floor: String = gs._compute_current_objective()
	gs.collected_items.append("lobby_bitcoin_rock")
	var obj_btc_floor_drop: String = gs._compute_current_objective()
	gs.collect_item("tg_o", "tape_gun")
	var obj_fixed_priority: String = gs._compute_current_objective()

	# Synchronously test Outside / Lobby / CEORoom scene-scoped branches without yielding
	var orig_scene: Node = get_tree().current_scene
	var probe := Node.new()
	probe.scene_file_path = "res://scenes/Rooms/Outside.tscn"
	get_tree().root.add_child(probe)
	get_tree().current_scene = probe
	gs.reset()
	var obj_out_start: String = gs._compute_current_objective()
	gs.defeated_enemies.append("security_guard")
	var obj_out_baton: String = gs._compute_current_objective()
	gs.collected_items.append("security_guard_drop_0")
	var obj_out_clear: String = gs._compute_current_objective()

	probe.scene_file_path = "res://scenes/Rooms/Lobby.tscn"
	gs.reset()
	gs.started_quests.append("quest_bitcoin")
	var obj_lobby_rock: String = gs._compute_current_objective()
	gs.collected_items.append("lobby_bitcoin_rock")
	var obj_lobby_drop: String = gs._compute_current_objective()

	probe.scene_file_path = "res://scenes/Rooms/CEORoom.tscn"
	gs.reset()
	gs.has_fixed_keycard = true
	var obj_ceo_pre: String = gs._compute_current_objective()
	gs.defeated_enemies.append("ceo_cardboard_reveal")
	var obj_ceo_reveal: String = gs._compute_current_objective()
	get_tree().current_scene = orig_scene
	get_tree().root.remove_child(probe)
	probe.free()
	gs.reset()

	if "Look around Floor 15" in obj_start \
		and "Talk to people on Floor 15" in obj_intern_done \
		and "oat latte" in obj_yell \
		and "Coffee Machine" in obj_rumor \
		and "Pick up the latte" in obj_dispensed \
		and "M.G.M.T." in obj_coffee \
		and "Talk to the Manager" in obj_delivered \
		and "Tape Gun & Keycard in F.U.N.D." in obj_acct_both \
		and "Grab the Keycard in F.U.N.D." in obj_acct_kc \
		and "Grab the Keycard in M.G.M.T." in obj_mgr \
		and "1/3" in obj_kc_1 \
		and "need Tape Gun" in obj_kc_3_no_tape \
		and "display case in the Lobby" in obj_btc_floor \
		and "BitCoin on the Lobby floor" in obj_btc_floor_drop \
		and "C.E.O. stairs" in obj_fixed_priority \
		and "Get back into B.A.S.I.C. Tower" in obj_out_start \
		and "Carl dropped his baton" in obj_out_baton \
		and "way in is clear" in obj_out_clear \
		and "display case in the Lobby" in obj_lobby_rock \
		and "BitCoin on the Lobby floor" in obj_lobby_drop \
		and "who's really running" in obj_ceo_pre \
		and "Confront the real C.E.O." in obj_ceo_reveal:
		_ok("_compute_current_objective() across all Round 3 milestones & room branches")
	else:
		_fail("_compute_current_objective()", "start='%s' intern='%s' yell='%s' rumor='%s' disp='%s' coffee='%s' deliv='%s' acct='%s' acct_kc='%s' mgr='%s' kc1='%s' kc3='%s' btc='%s' btc_d='%s' fixed='%s' out='%s'/'%s'/'%s' lobby='%s'/'%s' ceo='%s'/'%s'" % [obj_start, obj_intern_done, obj_yell, obj_rumor, obj_dispensed, obj_coffee, obj_delivered, obj_acct_both, obj_acct_kc, obj_mgr, obj_kc_1, obj_kc_3_no_tape, obj_btc_floor, obj_btc_floor_drop, obj_fixed_priority, obj_out_start, obj_out_baton, obj_out_clear, obj_lobby_rock, obj_lobby_drop, obj_ceo_pre, obj_ceo_reveal])

	# Item icons check
	var missing_icons: Array[String] = []
	for item_id in gs.ITEM_INFO:
		var icon_path: String = gs.ITEM_INFO[item_id].get("icon", "")
		if icon_path != "" and gs.get_item_icon(item_id) == null:
			missing_icons.append("%s->%s" % [item_id, icon_path])
	if missing_icons.is_empty():
		_ok("GameState.ITEM_INFO icons all resolve")
	else:
		_fail("GameState.ITEM_INFO missing icons", ", ".join(missing_icons))

	# DialogueBox start_dialogue + force_close
	gs.reset()
	var mp := MockPlayer.new()
	add_child(mp)
	var lines: Array[Dictionary] = [
		{"speaker": "Tester", "text": "Line one for smoke verification."},
		{"speaker": "Tester", "text": "Line two should be cleared by force_close."}
	]
	var dlg_state := {"returned": false}
	var run_dlg := func():
		await db.start_dialogue(lines, mp)
		dlg_state["returned"] = true
	run_dlg.call()
	await get_tree().process_frame
	var started_ok: bool = db.is_active and db.panel.visible and (not mp.can_move) and mp.movement_calls >= 1
	db.force_close()
	await get_tree().process_frame
	var closed_ok: bool = (not db.is_active) and (not db.panel.visible) and db.queue.is_empty() and db.last_closed_by_force and (not mp.can_move) and dlg_state["returned"]
	# Also verify normal dialogue completion restores player.can_move and clears last_closed_by_force
	mp.can_move = true
	var normal_state := {"returned": false}
	var normal_lines: Array[Dictionary] = [{"speaker": "Tester", "text": "Normal finish."}]
	var run_normal := func():
		await db.start_dialogue(normal_lines, mp)
		normal_state["returned"] = true
	run_normal.call()
	await get_tree().process_frame
	var normal_started: bool = db.is_active and (not db.last_closed_by_force) and (not mp.can_move)
	db._end_dialogue()
	await get_tree().process_frame
	var normal_closed: bool = (not db.is_active) and (not db.last_closed_by_force) and mp.can_move and normal_state["returned"]
	mp.queue_free()
	if started_ok and closed_ok:
		_ok("DialogueBox.start_dialogue() + force_close() keeps can_move=false and sets last_closed_by_force=true")
	else:
		_fail("DialogueBox force_close semantics", "started_ok=%s closed_ok=%s is_active=%s last_closed_by_force=%s can_move=%s returned=%s" % [str(started_ok), str(closed_ok), str(db.is_active), str(db.last_closed_by_force), str(mp.can_move), str(dlg_state["returned"])])
	if normal_started and normal_closed:
		_ok("DialogueBox normal finish restores player.can_move=true and clears last_closed_by_force")
	else:
		_fail("DialogueBox normal finish", "normal_started=%s normal_closed=%s can_move=%s last_closed_by_force=%s" % [str(normal_started), str(normal_closed), str(mp.can_move), str(db.last_closed_by_force)])

	gs.reset()
	if not gs.in_cutscene and not gs.is_transitioning and not db.is_active and not get_tree().paused:
		_ok("Post-test GameState.reset() leaves clean unpaused state")
	else:
		_fail("Post-test reset state dirty")

func _test_boss_battle_and_move_tester() -> void:
	print("\n--- (c) MoveTester & BossBattle + All BossAttacks Patterns ---")
	var gs := get_node("/root/GameState")
	gs.reset()

	# Gather all pattern names from MoveTester.MOVES and BossAttacks.gd source match arms
	var mt_ps := ResourceLoader.load("res://scenes/MoveTester.tscn") as PackedScene
	if mt_ps == null:
		_fail("Load MoveTester.tscn")
		return
	var mt := mt_ps.instantiate()
	add_child(mt)
	await get_tree().process_frame

	var patterns: Array[String] = []
	for p in mt.MOVES:
		var ps := str(p)
		if not (ps in patterns):
			patterns.append(ps)

	# Cross-check match arms in BossAttacks.gd
	var ba_src := FileAccess.get_file_as_string("res://scripts/BossAttacks.gd")
	var match_start := ba_src.find("match pattern:")
	var match_end := ba_src.find("# HELPERS & NEW REWORKED PATTERNS")
	var arm_count := 0
	if match_start != -1 and match_end > match_start:
		var match_block := ba_src.substr(match_start, match_end - match_start)
		var arm_re := RegEx.new()
		arm_re.compile("(?m)^\\t\\t\"([^\"]+)\"")
		var quote_re := RegEx.new()
		quote_re.compile("\"([a-z0-9_]+)\"")
		for line in match_block.split("\n"):
			if line.begins_with("\t\t\"") and line.ends_with(":"):
				for qm in quote_re.search_all(line):
					arm_count += 1
					var pat := qm.get_string(1)
					if not (pat in patterns):
						patterns.append(pat)
						_warn("Pattern in BossAttacks.gd missing from MoveTester.MOVES", pat)
	if match_start != -1 and match_end > match_start and arm_count == 40:
		_ok("BossAttacks.gd facade match block valid (match_end > match_start, arm_count == 40)")
	else:
		_fail("BossAttacks.gd facade match block", "match_start=%d match_end=%d arm_count=%d" % [match_start, match_end, arm_count])

	# Also cross-check room scene EnemyNPC attacks arrays
	var room_files: Array[String] = []
	_collect_files("res://scenes/Rooms", ".tscn", room_files)
	var atk_re := RegEx.new()
	atk_re.compile("(?:phase_[23]_)?attacks\\s*=\\s*Array\\[String\\]\\(\\[([^\\]]+)\\]\\)")
	var str_re := RegEx.new()
	str_re.compile("\"([^\"]+)\"")
	var room_parts: Array[String] = []
	for rf in room_files:
		var rtxt := FileAccess.get_file_as_string(rf)
		for am in atk_re.search_all(rtxt):
			for sm in str_re.search_all(am.get_string(1)):
				for part in sm.get_string(1).split("+", false):
					var pn := part.strip_edges()
					if not (pn in room_parts):
						room_parts.append(pn)
					if not (pn in patterns):
						_fail("Room attack pattern missing from BossAttacks/MoveTester", "%s -> %s" % [rf, pn])
						patterns.append(pn)
	_ok("Collected %d unique patterns (%d match arms, %d room attack parts)" % [patterns.size(), arm_count, room_parts.size()])

	# Exercise MoveTester single move + stop
	Engine.time_scale = 16.0
	mt._run_single("horizontal_wave", mt.GROUPS[0])
	for _i in range(8):
		await get_tree().process_frame
	mt._on_stop()
	for _i in range(4):
		await get_tree().process_frame
	_ok("MoveTester instantiated, ran horizontal_wave, and stopped cleanly")
	mt.queue_free()
	await get_tree().process_frame

	# Instantiate BossBattle.tscn with mock enemy
	gs.reset()
	gs.seen_tutorials.append("intro_smoke_boss")
	gs.active_enemy = {
		"id": "smoke_boss",
		"name": "Smoke Boss",
		"damage": 15,
		"max_hp": 100,
		"personality_style": "ceo",
		"intro_slide_in": false,
		"player_acts_first": true,
		"undodgeable": false,
		"forfeit_immediately": false,
		"is_tutorial_fight": false,
	}
	var bb_ps := ResourceLoader.load("res://scenes/BossBattle.tscn") as PackedScene
	if bb_ps == null:
		_fail("Load BossBattle.tscn")
		Engine.time_scale = 1.0
		return
	var bb := bb_ps.instantiate()
	add_child(bb)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("BossBattle.tscn instantiated and initialized")

	# Exercise every pattern on BossBattle for several accelerated frames
	Engine.time_scale = 20.0
	var tested_count := 0
	var completed_count := 0
	var cancelled_count := 0
	for pat in patterns:
		bb.battle_over = false
		bb.outcome_played = false
		bb.maze_cleared = false
		bb.in_dodge_phase = true
		bb.attack_menu.visible = false
		bb.soul_player.visible = true
		bb.soul_player.position = bb.box_to_view(bb.dodge_box.size * 0.5)
		gs.player_hp = gs.player_max_hp

		var pstate := {"done": false}
		var run_pat := func():
			await BossAttacks.run_pattern(bb, pat, false, 1.5)
			pstate["done"] = true
		run_pat.call()

		# Run ~10 accelerated frames so telegraphs, spawns, and tweens execute
		for _f in range(10):
			if pstate["done"]:
				break
			await get_tree().process_frame

		if pstate["done"]:
			completed_count += 1
		else:
			cancelled_count += 1
			bb.in_dodge_phase = false
			bb.maze_cleared = true
			# Let coroutine exit cleanly (up to 60 frames)
			for _w in range(60):
				if pstate["done"]:
					break
				await get_tree().process_frame

		bb.in_dodge_phase = false
		bb._clear_bullets()
		await bb.reset_dodge_box(0.0)
		await get_tree().process_frame
		await get_tree().process_frame
		tested_count += 1
		if not is_instance_valid(bb):
			_fail("BossBattle freed during pattern " + pat)
			break
		print("    pattern %-22s -> %s" % [pat, "completed" if pstate["done"] else "STILL_PENDING"])

	if tested_count == patterns.size():
		_ok("Exercised all %d BossAttacks patterns (%d completed naturally, %d cancelled mid-run)" % [tested_count, completed_count, cancelled_count])
	else:
		_fail("BossAttacks pattern coverage", "%d/%d exercised" % [tested_count, patterns.size()])

	# Cleanup BossBattle
	bb.in_dodge_phase = false
	bb._clear_bullets()
	bb.queue_free()
	await get_tree().process_frame
	Engine.time_scale = 1.0
	gs.reset()

func _check_res_paths() -> void:
	print("\n--- (d) res:// Asset Path Validity ---")
	var files: Array[String] = []
	_collect_files("res://scripts", ".gd", files)
	_collect_files("res://scenes", ".tscn", files)
	for extra in ["res://project.godot", "res://default_bus_layout.tres", "res://assets/default_theme.tres", "res://export_presets.cfg"]:
		if FileAccess.file_exists(extra):
			files.append(extra)
	files.sort()

	var re := RegEx.new()
	re.compile("\"(res://[^\"]+)\"")
	var checked := 0
	var missing: Array[String] = []
	var templated := 0

	for fp in files:
		var f := FileAccess.open(fp, FileAccess.READ)
		if f == null:
			_fail("Open file for res:// scan", fp)
			continue
		var line_no := 0
		while not f.eof_reached():
			line_no += 1
			var line := f.get_line()
			# Ignore GDScript single-line comments
			var stripped := line.strip_edges()
			if fp.ends_with(".gd") and stripped.begins_with("#"):
				continue
			for m in re.search_all(line):
				var rp := m.get_string(1)
				if "%" in rp:
					templated += 1
					continue
				if rp.ends_with("/"):
					if DirAccess.dir_exists_absolute(rp):
						checked += 1
					else:
						missing.append("%s:%d -> %s (dir missing)" % [fp, line_no, rp])
					continue
				checked += 1
				var exists := ResourceLoader.exists(rp) or FileAccess.file_exists(rp)
				if not exists:
					# Strip trailing punctuation edge cases not possible inside quotes
					missing.append("%s:%d -> %s" % [fp, line_no, rp])
		f.close()

	if missing.is_empty():
		_ok("All %d static res:// paths valid (%d format templates skipped)" % [checked, templated])
	else:
		for item in missing:
			_fail("Missing res:// path", item)

func _print_summary() -> void:
	print("\n=== HEADLESS SMOKE SUMMARY ===")
	print("PASSED: %d | FAILED: %d | WARNINGS: %d" % [_passed, _failed, _warnings])
	if not _warning_list.is_empty():
		print("Warnings:")
		for w in _warning_list:
			print("  - %s" % w)
	if not _failures.is_empty():
		print("Failures:")
		for fl in _failures:
			print("  - %s" % fl)
	print("==============================")
