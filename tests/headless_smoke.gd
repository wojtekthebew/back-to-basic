# res://tests/headless_smoke.gd
# Automated headless verification gate for Back to BASIC (Godot 4.7, GL Compatibility).
# Runs as a scene root (res://tests/HeadlessSmoke.tscn) so [autoload] singletons load.
extends Node

const BossAttacks = preload("res://scripts/BossAttacks.gd")
const StakeholderAttacks = preload("res://scripts/attacks/stakeholder_attacks.gd")
const MetaStore = preload("res://scripts/MetaStore.gd")
const TextStylizer = preload("res://scripts/TextStylizer.gd")
const DodgeArena = preload("res://scripts/DodgeArena.gd")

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
	var meta_backup_path: String = MetaStore.META_PATH
	var had_meta: bool = FileAccess.file_exists(meta_backup_path)
	var meta_backup: String = FileAccess.get_file_as_string(meta_backup_path) if had_meta else ""
	MetaStore.delete_meta(meta_backup_path)
	await _test_story_expansion_wave3()
	await _test_floor31_and_hardening()
	_test_phase3_regressions()
	if had_meta:
		_write_text_file(meta_backup_path, meta_backup)
	else:
		MetaStore.delete_meta(meta_backup_path)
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

		# Verify @onready $... node paths resolve on root and child scripted nodes (without adding to tree)
		var onready_re := RegEx.new()
		onready_re.compile("@onready\\s+var\\s+(\\w+)\\s*[^=]*=\\s*\\$([A-Za-z0-9_/]+)")
		var check_stack: Array[Node] = [inst]
		while not check_stack.is_empty():
			var cnode: Node = check_stack.pop_back()
			_check_onready_paths_on_node(cnode, onready_re, issues, "" if cnode == inst else str(cnode.name))
			for ch: Node in cnode.get_children():
				check_stack.append(ch)

		if issues.is_empty():
			_ok("Scene %s (%d nodes, %d conns)" % [sp, state.get_node_count(), state.get_connection_count()])
		else:
			_fail("Scene " + sp, "; ".join(issues))

		inst.free()

func _check_onready_paths_on_node(node: Node, onready_re: RegEx, issues: Array[String], label: String) -> void:
	var scr: Variant = node.get_script()
	if not (scr is GDScript):
		return
	var src_text: String = (scr as GDScript).source_code
	for m in onready_re.search_all(src_text):
		var vname: String = m.get_string(1)
		var path_str: String = m.get_string(2)
		if node.get_node_or_null(path_str) == null:
			var prefix: String = (label + " ") if label != "" else ""
			issues.append("%s@onready %s -> $%s missing" % [prefix, vname, path_str])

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
						if pn in StakeholderAttacks.PATTERNS:
							patterns.append(pn)
						else:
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
			if pat.begins_with("stakeholder_"):
				await StakeholderAttacks.run_pattern(bb, pat, false, 1.5)
			else:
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

func _compute_room_inner_bounds(room: Node) -> Rect2:
	var body: StaticBody2D = null
	for candidate: String in ["RoomBounds", "Walls", "StaticBody2D"]:
		var n: Node = room.get_node_or_null(candidate)
		if n is StaticBody2D:
			body = n as StaticBody2D
			break
	if body == null:
		return Rect2(0.0, 0.0, 1152.0, 720.0)
	var left_edge: float = -100000.0
	var right_edge: float = 100000.0
	var top_edge: float = -100000.0
	var bottom_edge: float = 100000.0
	var body_pos: Vector2 = body.position
	var body_scale: Vector2 = body.scale
	for ch: Node in body.get_children():
		if not (ch is CollisionShape2D):
			continue
		var cs := ch as CollisionShape2D
		if cs.disabled or not (cs.shape is RectangleShape2D):
			continue
		var rect_shape := cs.shape as RectangleShape2D
		var center: Vector2 = body_pos + cs.position * body_scale
		var half: Vector2 = rect_shape.size * 0.5 * Vector2(absf(cs.scale.x * body_scale.x), absf(cs.scale.y * body_scale.y))
		var full_w: float = half.x * 2.0
		var full_h: float = half.y * 2.0
		if full_w >= full_h:
			# Horizontal wall segment
			if center.y < 220.0:
				top_edge = maxf(top_edge, center.y + half.y)
			elif center.y > 320.0:
				bottom_edge = minf(bottom_edge, center.y - half.y)
		else:
			# Vertical wall segment
			if center.x < 480.0:
				left_edge = maxf(left_edge, center.x + half.x)
			elif center.x > 640.0:
				right_edge = minf(right_edge, center.x - half.x)
	if left_edge < -9999.0:
		left_edge = 0.0
	if right_edge > 9999.0:
		right_edge = 1152.0
	if top_edge < -9999.0:
		top_edge = 0.0
	if bottom_edge > 9999.0:
		bottom_edge = 720.0
	return Rect2(Vector2(left_edge, top_edge), Vector2(right_edge - left_edge, bottom_edge - top_edge))

func _node_pos_in_room(node: Node2D, room: Node) -> Vector2:
	var pos: Vector2 = Vector2.ZERO
	var cur: Node = node
	while cur != null and cur != room:
		if cur is Node2D:
			var n2 := cur as Node2D
			pos = n2.transform * pos
		cur = cur.get_parent()
	return pos

func _resolve_scene_path(raw_target: String) -> String:
	if raw_target.begins_with("uid://"):
		var id: int = ResourceUID.text_to_id(raw_target)
		if ResourceUID.has_id(id):
			return ResourceUID.get_id_path(id)
	return raw_target

func _has_non_ascii_code(text: String, skip_gd_comments: bool) -> String:
	var line_no: int = 0
	for line: String in text.split("\n"):
		line_no += 1
		if skip_gd_comments and line.strip_edges().begins_with("#"):
			continue
		for i: int in range(line.length()):
			var code: int = line.unicode_at(i)
			if code > 127:
				return "L%d code=0x%x" % [line_no, code]
	return ""

func _check_gameboy_safe(text: String) -> String:
	var forbidden: String = "#$%&+/=@\\^_`{}"
	var bad: Array[String] = []
	for i: int in range(text.length()):
		var ch: String = text.substr(i, 1)
		if ch in forbidden and not (ch in bad):
			bad.append(ch)
	return "".join(bad)

func _test_story_expansion_wave3() -> void:
	print("\n--- (e) Wave 3 Canon v4 Expansion Checks ---")
	var gs := get_node("/root/GameState")
	var db := get_node("/root/DialogueBox")

	# 1. RoomDoor graph + spawn_points + RoomBounds containment across all 9 rooms
	var all_rooms: Array[String] = [
		"res://scenes/Rooms/Outside.tscn",
		"res://scenes/Rooms/Lobby.tscn",
		"res://scenes/Rooms/Mailroom.tscn",
		"res://scenes/Rooms/Office_Cubicles.tscn",
		"res://scenes/Rooms/FUND_office.tscn",
		"res://scenes/Rooms/ManagerRoom.tscn",
		"res://scenes/Rooms/LegacyServerRoom.tscn",
		"res://scenes/Rooms/AbandonedBoardroom.tscn",
		"res://scenes/Rooms/CEORoom.tscn",
	]
	var room_spawns: Dictionary = {}
	var room_doors: Array[Dictionary] = []
	var bounds_issues: Array[String] = []
	var room_roots: Dictionary = {}
	for rp: String in all_rooms:
		var ps: PackedScene = ResourceLoader.load(rp) as PackedScene
		if ps == null:
			bounds_issues.append("Failed to load %s" % rp)
			continue
		var inst: Node = ps.instantiate()
		room_roots[rp] = inst
		var bounds: Rect2 = _compute_room_inner_bounds(inst)
		var spawns: Dictionary = {}
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur.is_in_group("spawn_points") and cur is Node2D:
				var sname: String = str(cur.name)
				spawns[sname] = true
				var spos: Vector2 = _node_pos_in_room(cur as Node2D, inst)
				if not bounds.has_point(spos):
					bounds_issues.append("%s spawn '%s' at %s outside %s" % [rp.get_file(), sname, str(spos), str(bounds)])
			var scr: Variant = cur.get_script()
			if scr is GDScript and str((scr as GDScript).resource_path).ends_with("RoomDoor.gd"):
				var tgt: String = _resolve_scene_path(str(cur.get("target_scene")))
				var tsp: String = str(cur.get("target_spawn_id"))
				room_doors.append({"from": rp, "door": str(cur.name), "to": tgt, "spawn": tsp})
			for ch: Node in cur.get_children():
				stack.append(ch)
		room_spawns[rp] = spawns

	var door_issues: Array[String] = []
	for d: Dictionary in room_doors:
		var to_path: String = str(d["to"])
		var spawn_id: String = str(d["spawn"])
		if to_path == "" or not ResourceLoader.exists(to_path):
			door_issues.append("%s:%s -> missing target %s" % [str(d["from"]).get_file(), str(d["door"]), to_path])
		elif room_spawns.has(to_path) and spawn_id != "" and not (room_spawns[to_path] as Dictionary).has(spawn_id):
			door_issues.append("%s:%s -> missing spawn '%s' in %s" % [str(d["from"]).get_file(), str(d["door"]), spawn_id, to_path.get_file()])

	# Verify required elevator & room spawn markers from STORY_SPEC Section 5
	var req_spawns: Dictionary = {
		"res://scenes/Rooms/Lobby.tscn": ["from_outside", "from_cubicles", "from_elevator"],
		"res://scenes/Rooms/Mailroom.tscn": ["default", "from_lobby", "from_cubicles", "from_elevator"],
		"res://scenes/Rooms/Office_Cubicles.tscn": ["marker_stairs", "marker_ceo", "from_elevator"],
		"res://scenes/Rooms/LegacyServerRoom.tscn": ["default", "from_cubicles", "from_boardroom", "from_elevator"],
		"res://scenes/Rooms/AbandonedBoardroom.tscn": ["default", "from_legacy", "from_ceo", "from_elevator"],
		"res://scenes/Rooms/CEORoom.tscn": ["from_stairs", "from_elevator"],
	}
	for rp: String in req_spawns:
		var have: Dictionary = room_spawns.get(rp, {}) as Dictionary
		for req_s: String in req_spawns[rp]:
			if not have.has(req_s):
				door_issues.append("%s missing required spawn '%s'" % [rp.get_file(), req_s])

	# 5. (piggyback on already instantiated rooms) Verify all 6 memo pickup nodes + OfficeShredder2 trap
	var memo_node_issues: Array[String] = []
	var pin_checks: Array[Dictionary] = [
		{"scene": "res://scenes/Rooms/Outside.tscn", "path": "Props/SecurityBooth", "memo": "memo_carl_code_red"},
		{"scene": "res://scenes/Rooms/Office_Cubicles.tscn", "path": "OfficeDecor/OfficePrinter3", "memo": "memo_sara_equity"},
		{"scene": "res://scenes/Rooms/FUND_office.tscn", "path": "Props/PaperShredder", "memo": "memo_fund_customers"},
		{"scene": "res://scenes/Rooms/ManagerRoom.tscn", "path": "RoomDecor/OfficePrinter", "memo": "memo_mgmt_sync"},
		{"scene": "res://scenes/Rooms/LegacyServerRoom.tscn", "path": "Props/GaragePC", "memo": "memo_garage_readme"},
	]
	for pc: Dictionary in pin_checks:
		var rroot: Node = room_roots.get(str(pc["scene"]), null)
		var pnode: Node = rroot.get_node_or_null(str(pc["path"])) if rroot != null else null
		if pnode == null:
			memo_node_issues.append("Missing node %s:%s" % [str(pc["scene"]).get_file(), str(pc["path"])])
		elif str(pnode.get("unlocks_memo_id")) != str(pc["memo"]):
			memo_node_issues.append("%s:%s unlocks_memo_id='%s' expected '%s'" % [str(pc["scene"]).get_file(), str(pc["path"]), str(pnode.get("unlocks_memo_id")), str(pc["memo"])])
	var mail_root: Node = room_roots.get("res://scenes/Rooms/Mailroom.tscn", null)
	var shred_node: Node = mail_root.get_node_or_null("Props/JammedShredder") if mail_root != null else null
	if shred_node == null or not (shred_node.get_script() is GDScript) or not str((shred_node.get_script() as GDScript).resource_path).ends_with("MailroomShredder.gd"):
		memo_node_issues.append("Mailroom Props/JammedShredder missing MailroomShredder.gd")
	else:
		var ms_src: String = FileAccess.get_file_as_string("res://scripts/MailroomShredder.gd")
		if not ("memo_tuesday_auto" in ms_src):
			memo_node_issues.append("MailroomShredder.gd missing memo_tuesday_auto")
	var cub_root: Node = room_roots.get("res://scenes/Rooms/Office_Cubicles.tscn", null)
	var trap_node: Node = cub_root.get_node_or_null("OfficeDecor/OfficeShredder2") if cub_root != null else null
	if trap_node == null:
		memo_node_issues.append("Office_Cubicles OfficeDecor/OfficeShredder2 missing")
	elif str(trap_node.get("unlocks_memo_id")) != "":
		memo_node_issues.append("TRAP HIT: OfficeShredder2 must NOT have unlocks_memo_id")

	# Confirm zero TileMap/TileMapLayer in the 3 new rooms
	var tilemap_issues: Array[String] = []
	for new_rp: String in ["res://scenes/Rooms/Mailroom.tscn", "res://scenes/Rooms/LegacyServerRoom.tscn", "res://scenes/Rooms/AbandonedBoardroom.tscn"]:
		var txt: String = FileAccess.get_file_as_string(new_rp)
		if "TileMap" in txt:
			tilemap_issues.append("%s contains TileMap/TileMapLayer" % new_rp.get_file())
		if "uid://" in txt:
			tilemap_issues.append("%s contains uid://" % new_rp.get_file())
	var ec_txt: String = FileAccess.get_file_as_string("res://scenes/EndingChoice.tscn")
	if "uid://" in ec_txt:
		tilemap_issues.append("EndingChoice.tscn contains uid://")

	for rp: String in room_roots:
		var n: Node = room_roots[rp] as Node
		n.free()
	room_roots.clear()

	if door_issues.is_empty() and bounds_issues.is_empty():
		_ok("RoomDoor graph (%d doors), required spawn_points, and RoomBounds across all 9 rooms" % room_doors.size())
	else:
		_fail("RoomDoor/spawn/bounds", "; ".join(door_issues + bounds_issues))

	if tilemap_issues.is_empty():
		_ok("New rooms & EndingChoice.tscn free of TileMap/TileMapLayer and uid:// refs")
	else:
		_fail("New scene hygiene", "; ".join(tilemap_issues))

	# 2. _bgm_path_for_scene() & _compute_current_objective() across all 9 rooms + EndingChoice
	var bgm_map: Dictionary = {
		"res://scenes/Rooms/Outside.tscn": gs.BGM_LOBBY,
		"res://scenes/Rooms/Lobby.tscn": gs.BGM_LOBBY,
		"res://scenes/Rooms/Mailroom.tscn": gs.BGM_CUBICLES,
		"res://scenes/Rooms/Office_Cubicles.tscn": gs.BGM_CUBICLES,
		"res://scenes/Rooms/FUND_office.tscn": gs.BGM_CUBICLES,
		"res://scenes/Rooms/ManagerRoom.tscn": gs.BGM_CUBICLES,
		"res://scenes/Rooms/LegacyServerRoom.tscn": gs.BGM_LOBBY,
		"res://scenes/Rooms/AbandonedBoardroom.tscn": gs.BGM_CEO,
		"res://scenes/Rooms/CEORoom.tscn": gs.BGM_CEO,
		"res://scenes/EndingChoice.tscn": gs.BGM_MENU,
	}
	var bgm_issues: Array[String] = []
	for sp: String in bgm_map:
		var got: String = gs._bgm_path_for_scene(sp)
		if got != str(bgm_map[sp]):
			bgm_issues.append("%s got '%s' expected '%s'" % [sp.get_file(), got, str(bgm_map[sp])])
	var orig_scene: Node = get_tree().current_scene
	var probe := Node.new()
	get_tree().root.add_child(probe)
	get_tree().current_scene = probe
	gs.reset()
	probe.scene_file_path = "res://scenes/Rooms/Mailroom.tscn"
	var obj_mail: String = gs._compute_current_objective()
	probe.scene_file_path = "res://scenes/Rooms/LegacyServerRoom.tscn"
	var obj_leg: String = gs._compute_current_objective()
	probe.scene_file_path = "res://scenes/Rooms/AbandonedBoardroom.tscn"
	var obj_brd: String = gs._compute_current_objective()
	gs.has_fixed_keycard = true
	probe.scene_file_path = "res://scenes/Rooms/Office_Cubicles.tscn"
	var obj_cub_fixed: String = gs._compute_current_objective()
	probe.scene_file_path = "res://scenes/Rooms/LegacyServerRoom.tscn"
	var obj_leg_fixed: String = gs._compute_current_objective()
	probe.scene_file_path = "res://scenes/Rooms/AbandonedBoardroom.tscn"
	var obj_brd_fixed: String = gs._compute_current_objective()
	get_tree().current_scene = orig_scene
	get_tree().root.remove_child(probe)
	probe.free()
	gs.reset()
	if bgm_issues.is_empty() \
		and ("Toby" in obj_mail) \
		and ("Maya" in obj_leg) \
		and ("Boardroom" in obj_brd) \
		and ("Fl 22" in obj_cub_fixed) \
		and ("Floor 29" in obj_leg_fixed) \
		and ("Floor 30" in obj_brd_fixed):
		_ok("BGM mapping (9 rooms + EndingChoice) and Fl 8/22/29 + Fl 15->22 objectives")
	else:
		_fail("BGM/objectives", "bgm=%s mail='%s' leg='%s' brd='%s' cub_f='%s' leg_f='%s' brd_f='%s'" % [", ".join(bgm_issues), obj_mail, obj_leg, obj_brd, obj_cub_fixed, obj_leg_fixed, obj_brd_fixed])

	# 3. Temp save.json round-trip (primitives only, no active_enemy)
	var save_path: String = "user://smoke_save_test.json"
	gs.delete_save(save_path)
	gs.reset()
	gs.player_hp = 67
	gs.has_coffee_thermos = true
	gs.set_flag("srv_extra_espresso")
	gs.set_flag("srv_maya_usb_taken")
	gs.unlock_memo("memo_carl_code_red")
	gs.mark_floor_visited("res://scenes/Rooms/Lobby.tscn")
	gs.mark_floor_visited("res://scenes/Rooms/LegacyServerRoom.tscn")
	gs.record_boss_talks("accountant", 3, 1)
	gs.active_enemy = {"id": "fake"}
	var saved_ok: bool = gs.save_game("res://scenes/Rooms/LegacyServerRoom.tscn", Vector2(540.0, 445.0), save_path)
	var has_after_save: bool = gs.has_save(save_path)
	var raw_json: String = FileAccess.get_file_as_string(save_path) if has_after_save else ""
	var no_active_enemy: bool = not ("active_enemy" in raw_json)
	gs.reset()
	var loaded_ok: bool = gs.load_game(save_path, false)
	var restored_ok: bool = gs.player_hp == 67 \
		and gs.has_coffee_thermos \
		and gs.has_flag("srv_extra_espresso") \
		and gs.has_flag("srv_maya_usb_taken") \
		and gs.has_memo("memo_carl_code_red") \
		and ("lobby" in gs.visited_floors) \
		and ("legacy" in gs.visited_floors) \
		and gs.total_safe_talks == 3 \
		and gs.total_spicy_talks == 1 \
		and gs.return_scene_path == "res://scenes/Rooms/LegacyServerRoom.tscn" \
		and gs.has_return_position \
		and gs.return_position.is_equal_approx(Vector2(540.0, 445.0)) \
		and gs.active_enemy.is_empty()
	gs.delete_save(save_path)
	var deleted_ok: bool = not gs.has_save(save_path)
	gs.reset()
	if saved_ok and has_after_save and no_active_enemy and loaded_ok and restored_ok and deleted_ok:
		_ok("Save/load round-trip (user://smoke_save_test.json, no active_enemy, clean delete)")
	else:
		_fail("Save/load round-trip", "saved=%s has=%s no_ae=%s loaded=%s restored=%s deleted=%s" % [str(saved_ok), str(has_after_save), str(no_active_enemy), str(loaded_ok), str(restored_ok), str(deleted_ok)])

	# 4. Reputation tier tests + Janitor/"" ignored + BossBattle guards
	gs.reset()
	var t_zero: String = gs.get_reputation_tier()
	gs.record_boss_talks("Janitor", 5, 0)
	gs.record_boss_talks("", 0, 5)
	var ignored_ok: bool = gs.total_safe_talks == 0 and gs.total_spicy_talks == 0 and gs.boss_talk_style.is_empty()
	gs.record_boss_talks("security_guard", 2, 2)
	var t_even: String = gs.get_reputation_tier()
	gs.record_boss_talks("accountant", 3, 1)
	var t_safe: String = gs.get_reputation_tier()
	gs.record_boss_talks("manager", 0, 4)
	var t_spicy: String = gs.get_reputation_tier()
	var bb_src: String = FileAccess.get_file_as_string("res://scripts/BossBattle.gd")
	var cleanup_idx: int = bb_src.find("func _finish_win_cleanup()")
	var cleanup_snip: String = bb_src.substr(cleanup_idx, 500) if cleanup_idx != -1 else ""
	var bb_guarded: bool = ("undodgeable" in cleanup_snip) and ("forfeit_immediately" in cleanup_snip) and ("record_boss_talks" in cleanup_snip)
	gs.reset()
	if t_zero == "HR-Neutral" and ignored_ok and t_even == "HR-Neutral" and t_safe == "Empathetic (Safe)" and t_spicy == "Menace (Spicy)" and bb_guarded:
		_ok("Reputation tiers (0/0, 2/2, 3/1, 1/3), Janitor/'' ignored, BossBattle win guards")
	else:
		_fail("Reputation tiers", "zero=%s ign=%s even=%s safe=%s spicy=%s bb_guard=%s" % [t_zero, str(ignored_ok), t_even, t_safe, t_spicy, str(bb_guarded)])

	# 5. All 6 MEMO_ORDER / MEMO_DATA IDs unlock 0 -> 6 + dedup + pinned room nodes
	gs.reset()
	var memo_seq_ok: bool = gs.MEMO_ORDER.size() == 6 and gs.get_unlocked_memo_count() == 0
	var memo_ascii_issues: Array[String] = []
	for mid: String in gs.MEMO_ORDER:
		if not gs.MEMO_DATA.has(mid):
			memo_seq_ok = false
			continue
		var entry: Dictionary = gs.MEMO_DATA[mid] as Dictionary
		for field: String in ["title", "meta", "body"]:
			var fv: String = str(entry.get(field, ""))
			if fv == "":
				memo_seq_ok = false
			var bad_na: String = _has_non_ascii_code(fv, false)
			if bad_na != "":
				memo_ascii_issues.append("%s.%s %s" % [mid, field, bad_na])
		var first: bool = gs.unlock_memo(mid)
		var second: bool = gs.unlock_memo(mid)
		if not first or second or not gs.has_memo(mid):
			memo_seq_ok = false
	memo_seq_ok = memo_seq_ok and gs.get_unlocked_memo_count() == 6
	gs.reset()
	memo_seq_ok = memo_seq_ok and gs.get_unlocked_memo_count() == 0
	if memo_seq_ok and memo_node_issues.is_empty() and memo_ascii_issues.is_empty():
		_ok("All 6 MEMO_ORDER/MEMO_DATA IDs (0->6, dedup, reset, ASCII, room pins, OfficeShredder2 untouched)")
	else:
		_fail("Memos check", "seq_ok=%s node_issues=[%s] ascii=[%s]" % [str(memo_seq_ok), "; ".join(memo_node_issues), "; ".join(memo_ascii_issues)])

	# 6. DialogueBox.ask_choice() & show_image_popup() force_close()
	gs.reset()
	var mp2 := MockPlayer.new()
	add_child(mp2)
	var ch_state: Dictionary = {"picked": 99, "done": false}
	var prompt_empty: Array[Dictionary] = []
	var choice_opts: Array[String] = ["Opt A", "Opt B"]
	var run_choice := func() -> void:
		ch_state["picked"] = await db.ask_choice(prompt_empty, choice_opts, mp2)
		ch_state["done"] = true
	run_choice.call()
	await get_tree().process_frame
	var ch_opened: bool = db.is_choosing and db.is_active
	db.force_close()
	await get_tree().process_frame
	var ch_closed: bool = (int(ch_state["picked"]) == -1) and bool(ch_state["done"]) and (not db.is_choosing) and (not db.is_active)

	var pop_state: Dictionary = {"done": false}
	var run_pop := func() -> void:
		await db.show_image_popup("res://assets/intro/panel_1_garage.jpg", "Test caption", mp2)
		pop_state["done"] = true
	run_pop.call()
	await get_tree().process_frame
	var pop_opened: bool = db.is_popup_active and db.is_active
	db.force_close()
	await get_tree().process_frame
	var pop_closed: bool = bool(pop_state["done"]) and (not db.is_popup_active) and (not db.is_active)
	mp2.queue_free()
	if ch_opened and ch_closed and pop_opened and pop_closed:
		_ok("DialogueBox.ask_choice() & show_image_popup() force_close() reset cleanly (-1)")
	else:
		_fail("DialogueBox choice/popup force_close", "ch_open=%s ch_close=%s picked=%s pop_open=%s pop_close=%s" % [str(ch_opened), str(ch_closed), str(ch_state["picked"]), str(pop_opened), str(pop_closed)])

	# 7. Elevator destination filtering (meta is backed up/restored in _ready())
	MetaStore.delete_meta(MetaStore.META_PATH)
	gs.reset()
	gs.mark_floor_visited("res://scenes/Rooms/Lobby.tscn")
	gs.mark_floor_visited("res://scenes/Rooms/Mailroom.tscn")
	gs.mark_floor_visited("res://scenes/Rooms/Office_Cubicles.tscn")
	gs.mark_floor_visited("res://scenes/Rooms/CEORoom.tscn")
	var locked_keys: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		locked_keys.append(str(d["key"]))
	gs.has_fixed_keycard = true
	var keycard_only_keys: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		keycard_only_keys.append(str(d["key"]))
	gs.defeated_enemies.append("intern")
	var intern_keys: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		intern_keys.append(str(d["key"]))
	gs.mark_event("ceo_cardboard_reveal")
	var open_keys: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		open_keys.append(str(d["key"]))
	gs.reset()
	if locked_keys == ["mailroom"] and keycard_only_keys == ["mailroom"] and intern_keys == ["mailroom", "cubicles"] and open_keys == ["mailroom", "cubicles", "ceo"]:
		_ok("Elevator filtering (visited only, excludes current, cubicles gated on intern, ceo gated on fixed keycard + reveal)")
	else:
		_fail("Elevator filtering", "locked=%s kc_only=%s intern=%s open=%s" % [str(locked_keys), str(keycard_only_keys), str(intern_keys), str(open_keys)])

	# 8. Extra Espresso Shot (BossBattle coffee_sips_left 2 vs 3)
	var bb_ps: PackedScene = ResourceLoader.load("res://scenes/BossBattle.tscn") as PackedScene
	gs.reset()
	gs.has_coffee_thermos = true
	gs.seen_tutorials.append("intro_espresso_test")
	gs.active_enemy = {"id": "espresso_test", "name": "Espresso Test", "damage": 10, "max_hp": 50, "intro_slide_in": false, "player_acts_first": true, "undodgeable": false, "forfeit_immediately": false, "is_tutorial_fight": false}
	var bb2: Node = bb_ps.instantiate()
	add_child(bb2)
	await get_tree().process_frame
	var sips_base: int = int(bb2.get("coffee_sips_left"))
	bb2.queue_free()
	await get_tree().process_frame

	gs.reset()
	gs.has_coffee_thermos = true
	gs.set_flag("srv_extra_espresso")
	gs.seen_tutorials.append("intro_espresso_test")
	gs.active_enemy = {"id": "espresso_test", "name": "Espresso Test", "damage": 10, "max_hp": 50, "intro_slide_in": false, "player_acts_first": true, "undodgeable": false, "forfeit_immediately": false, "is_tutorial_fight": false}
	var bb3: Node = bb_ps.instantiate()
	add_child(bb3)
	await get_tree().process_frame
	var sips_extra: int = int(bb3.get("coffee_sips_left"))
	bb3.queue_free()
	await get_tree().process_frame
	gs.reset()
	if sips_base == 2 and sips_extra == 3:
		_ok("Extra Espresso Shot: BossBattle coffee_sips_left == 2 base, 3 with srv_extra_espresso")
	else:
		_fail("Extra Espresso Shot", "base=%d extra=%d" % [sips_base, sips_extra])

	# 9. EndingChoice & Credits (3 endings, stinger, Floor 31, PixAntiqua, GameBoy glyphs, ASCII, Fl 29 spoilers)
	var ec_ps: PackedScene = ResourceLoader.load("res://scenes/EndingChoice.tscn") as PackedScene
	var cr_ps: PackedScene = ResourceLoader.load("res://scenes/Credits.tscn") as PackedScene
	var ec_inst: Node = ec_ps.instantiate()
	add_child(ec_inst)
	await get_tree().process_frame
	var ec_ok: bool = ec_inst.get("ROLL_CALL_ORDER").size() == 9
	ec_inst.queue_free()
	await get_tree().process_frame

	var expected_subs: Dictionary = {
		"rebuild": "YOU BUILT IT. IT RUNS AGAIN.",
		"rebrand": "SYNERGY LIQUIDATED. NO REFUNDS.",
		"cardboard": "OUT OF OFFICE. DO NOT REPLY.",
	}
	var cr_issues: Array[String] = []
	for ekey: String in expected_subs:
		gs.reset()
		gs.selected_ending = ekey
		gs.ending_used_usb = (ekey == "rebuild")
		gs.unlock_memo("memo_carl_code_red")
		var cr: Node = cr_ps.instantiate()
		add_child(cr)
		await get_tree().process_frame
		var sub_lbl: Label = cr.get_node_or_null("ScrollRoot/SubTitle") as Label
		var sum_lbl: Label = cr.get_node_or_null("ScrollRoot/RunSummaryLabel") as Label
		var st_hdr: Label = cr.get_node_or_null("ScrollRoot/StakeholderStinger/InvitePanel/VBox/InviteHeader") as Label
		var st_whisp: Label = cr.get_node_or_null("ScrollRoot/StakeholderStinger/WhisperLabel") as Label
		if sub_lbl == null or sub_lbl.text != str(expected_subs[ekey]):
			cr_issues.append("%s subtitle mismatch" % ekey)
		elif _check_gameboy_safe(sub_lbl.text) != "":
			cr_issues.append("%s subtitle has GameBoy-missing glyph: %s" % [ekey, _check_gameboy_safe(sub_lbl.text)])
		if sum_lbl == null or not ("INBOX (1/6)" in sum_lbl.text):
			cr_issues.append("%s RunSummaryLabel missing INBOX (1/6)" % ekey)
		else:
			var fnt: Font = sum_lbl.get_theme_font("font")
			if fnt == null or not ("PixAntiqua" in fnt.resource_path):
				cr_issues.append("%s RunSummaryLabel not using PixAntiqua.ttf" % ekey)
		if st_hdr == null or st_hdr.text != "1 NEW CALENDAR INVITE" or _check_gameboy_safe(st_hdr.text) != "":
			cr_issues.append("%s StakeholderStinger header invalid" % ekey)
		if st_whisp == null or not ("Floor 31 button" in st_whisp.text):
			cr_issues.append("%s WhisperLabel missing 'Floor 31 button'" % ekey)
		cr.queue_free()
		await get_tree().process_frame
	gs.reset()

	var ascii_files: Array[String] = [
		"res://scripts/GameState.gd",
		"res://scenes/Prefabs/GameState.tscn",
		"res://scripts/dialogue_box.gd",
		"res://scenes/DialogueBox.tscn",
		"res://scripts/HintNPC.gd",
		"res://scripts/CoffeeStation.gd",
		"res://scripts/Elevator.gd",
		"res://scripts/main_menu.gd",
		"res://scenes/MainMenu.tscn",
		"res://scenes/EndingChoice.tscn",
		"res://scripts/ending_choice.gd",
		"res://scenes/Credits.tscn",
		"res://scripts/credits.gd",
		"res://scripts/MailroomShredder.gd",
		"res://scripts/ComplaintBox.gd",
		"res://scripts/MayaNPC.gd",
		"res://scenes/Rooms/Mailroom.tscn",
		"res://scenes/Rooms/LegacyServerRoom.tscn",
		"res://scenes/Rooms/AbandonedBoardroom.tscn",
	]
	var ascii_issues: Array[String] = []
	for af: String in ascii_files:
		var bad: String = _has_non_ascii_code(FileAccess.get_file_as_string(af), af.ends_with(".gd"))
		if bad != "":
			ascii_issues.append("%s %s" % [af.get_file(), bad])

	var brd_lower: String = FileAccess.get_file_as_string("res://scenes/Rooms/AbandonedBoardroom.tscn").to_lower()
	var spoiler_hits: Array[String] = []
	for sw: String in ["cardboard", "zoom", "laptop", "sunscreen", "beach", "resort"]:
		if sw in brd_lower:
			spoiler_hits.append(sw)

	if ec_ok and cr_issues.is_empty() and ascii_issues.is_empty() and spoiler_hits.is_empty():
		_ok("EndingChoice (9-char roll call), Credits (3 subtitles + stinger + Floor 31 + PixAntiqua), ASCII, Fl 29 zero-spoiler")
	else:
		_fail("Ending/Credits/ASCII/Spoiler", "ec_ok=%s cr=[%s] ascii=[%s] spoilers=%s" % [str(ec_ok), "; ".join(cr_issues), "; ".join(ascii_issues), str(spoiler_hits)])

	# 10. Fixed-anchor verification (intro_cutscene + attacks modules)
	var intro_txt: String = FileAccess.get_file_as_string("res://scripts/intro_cutscene.gd")
	var anchors_ok: bool = ("1 WEEK LATER" in intro_txt) and ("Tuesday" in intro_txt)
	for atk_file: String in [
		"res://scripts/BossAttacks.gd",
		"res://scripts/attacks/attack_helpers.gd",
		"res://scripts/attacks/guard_attacks.gd",
		"res://scripts/attacks/intern_attacks.gd",
		"res://scripts/attacks/finance_attacks.gd",
		"res://scripts/attacks/manager_attacks.gd",
		"res://scripts/attacks/ceo_attacks.gd",
	]:
		if not FileAccess.file_exists(atk_file):
			anchors_ok = false
	if anchors_ok:
		_ok("Hard fixed anchors present (intro_cutscene.gd Tuesday/1 WEEK LATER + BossAttacks + 6 attack modules)")
	else:
		_fail("Hard fixed anchors check failed")

func _write_text_file(path: String, content: String) -> bool:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(content)
	f.flush()
	f.close()
	return true

func _test_floor31_and_hardening() -> void:
	print("\n--- (f) Floor 31 & Hardening Checks ---")
	var gs: Node = get_node("/root/GameState")

	# 1. MetaStore unit & corruption tests (isolated temp file)
	var meta_path: String = "user://smoke_meta_test.json"
	MetaStore.delete_meta(meta_path)
	var m_def: Dictionary = MetaStore.load_meta(meta_path)
	var def_ok: bool = int(m_def.get("version", -1)) == 1 \
		and (m_def.get("unlocked_endings", []) as Array).is_empty() \
		and (m_def.get("unlocked_memos_ever", []) as Array).is_empty() \
		and not bool(m_def.get("floor31_unlocked", true)) \
		and not bool(m_def.get("stakeholder_defeated", true))

	var m_end: Dictionary = MetaStore.record_ending("rebuild", meta_path)
	var m_end_dup: Dictionary = MetaStore.record_ending("rebuild", meta_path)
	var end_ok: bool = bool(m_end.get("floor31_unlocked", false)) \
		and MetaStore.is_floor31_unlocked(meta_path) \
		and ("rebuild" in (m_end.get("unlocked_endings", []) as Array)) \
		and (m_end_dup.get("unlocked_endings", []) as Array).size() == 1

	# GameState.reset() must never wipe meta
	gs.reset()
	var reset_keeps_meta: bool = MetaStore.is_floor31_unlocked(meta_path)

	# 6 unique memos unlock floor31_unlocked (not 5, not duplicates)
	MetaStore.delete_meta(meta_path)
	for i: int in range(5):
		MetaStore.record_memo_ever("m_%d" % i, meta_path)
	MetaStore.record_memo_ever("m_0", meta_path)
	var still_locked_at_5: bool = not MetaStore.is_floor31_unlocked(meta_path)
	MetaStore.record_memo_ever("m_5", meta_path)
	var unlocked_at_6: bool = MetaStore.is_floor31_unlocked(meta_path)

	# mark_stakeholder_defeated()
	var m_boss: Dictionary = MetaStore.mark_stakeholder_defeated(meta_path)
	var boss_ok: bool = MetaStore.is_stakeholder_defeated(meta_path) \
		and bool(m_boss.get("stakeholder_defeated", false)) \
		and bool(m_boss.get("floor31_unlocked", false)) \
		and ("stakeholder" in (m_boss.get("unlocked_endings", []) as Array))

	# Corrupt/truncated JSON, non-Dict ([] / "str"), wrong version -> defaults
	var corrupt_cases: Array[String] = [
		"{bad json",
		"[]",
		"\"just a string\"",
		"{\"version\": 99, \"floor31_unlocked\": true}",
	]
	var corrupt_ok: bool = true
	for raw_case: String in corrupt_cases:
		if not _write_text_file(meta_path, raw_case):
			corrupt_ok = false
			break
		var m_bad: Dictionary = MetaStore.load_meta(meta_path)
		if int(m_bad.get("version", -1)) != 1 \
			or bool(m_bad.get("floor31_unlocked", true)) \
			or bool(m_bad.get("stakeholder_defeated", true)) \
			or not (m_bad.get("unlocked_endings", []) as Array).is_empty():
			corrupt_ok = false
	MetaStore.delete_meta(meta_path)
	var meta_cleaned: bool = not FileAccess.file_exists(meta_path)

	if def_ok and end_ok and reset_keeps_meta and still_locked_at_5 and unlocked_at_6 and boss_ok and corrupt_ok and meta_cleaned:
		_ok("MetaStore unit & corruption tests (defaults, ending unlock, 6-memo unlock, defeated, corrupt/non-Dict/version, reset safety)")
	else:
		_fail("MetaStore tests", "def=%s end=%s reset=%s lock5=%s unl6=%s boss=%s corrupt=%s clean=%s" % [str(def_ok), str(end_ok), str(reset_keeps_meta), str(still_locked_at_5), str(unlocked_at_6), str(boss_ok), str(corrupt_ok), str(meta_cleaned)])

	# 2. load_game() negative / hardening tests (bug-2 #2, #3, #4)
	var neg_path: String = "user://smoke_save_neg_test.json"
	gs.delete_save(neg_path)
	var bad_saves: Dictionary = {
		"truncated": "{\"version\": 1, \"scene_path\":",
		"non_dict": "[]",
		"wrong_version": "{\"version\": 99, \"scene_path\": \"res://scenes/Rooms/Lobby.tscn\"}",
		"non_room_scene": "{\"version\": 1, \"scene_path\": \"res://scenes/Credits.tscn\"}",
	}
	var neg_issues: Array[String] = []
	for label: String in bad_saves:
		if not _write_text_file(neg_path, str(bad_saves[label])):
			neg_issues.append("write failed: " + label)
			continue
		gs.reset()
		if gs.load_game(neg_path, false):
			neg_issues.append("accepted bad save: " + label)

	# Missing coords and (0,0) coords leave has_return_position == false
	var missing_coords_json: String = "{\"version\": 1, \"scene_path\": \"res://scenes/Rooms/Lobby.tscn\"}"
	_write_text_file(neg_path, missing_coords_json)
	gs.reset()
	var loaded_missing: bool = gs.load_game(neg_path, false)
	if not loaded_missing or gs.has_return_position:
		neg_issues.append("missing coords: loaded=%s has_ret=%s" % [str(loaded_missing), str(gs.has_return_position)])

	var zero_coords_json: String = "{\"version\": 1, \"scene_path\": \"res://scenes/Rooms/Lobby.tscn\", \"player_x\": 0.0, \"player_y\": 0.0}"
	_write_text_file(neg_path, zero_coords_json)
	gs.reset()
	var loaded_zero: bool = gs.load_game(neg_path, false)
	if not loaded_zero or gs.has_return_position:
		neg_issues.append("zero coords: loaded=%s has_ret=%s" % [str(loaded_zero), str(gs.has_return_position)])

	gs.delete_save(neg_path)
	if gs.has_save(neg_path):
		neg_issues.append("delete_save failed on " + neg_path)

	# reset() restores player_max_hp=100, _last_bgm_scene="", _last_hud_icons=[]
	gs.player_max_hp = 250
	gs.set("_last_bgm_scene", "res://scenes/Rooms/Lobby.tscn")
	var dirty_icons: Array[String] = ["keycard"]
	gs.set("_last_hud_icons", dirty_icons)
	gs.reset()
	var last_bgm: String = str(gs.get("_last_bgm_scene"))
	var last_icons: Array = gs.get("_last_hud_icons") as Array
	if gs.player_max_hp != 100 or last_bgm != "" or not last_icons.is_empty():
		neg_issues.append("reset leak: max_hp=%d bgm='%s' icons=%d" % [gs.player_max_hp, last_bgm, last_icons.size()])

	if neg_issues.is_empty():
		_ok("load_game() hardening (truncated, non-Dict, version, non-room, missing/(0,0) coords, delete_save, reset leaks)")
	else:
		_fail("load_game() hardening", "; ".join(neg_issues))

	# 3. Floor 31 StakeholderRoom.tscn + Elevator gating + StakeholderAttacks
	var f31_issues: Array[String] = []
	var sr_path: String = "res://scenes/Rooms/StakeholderRoom.tscn"
	if not ResourceLoader.exists(sr_path):
		f31_issues.append("StakeholderRoom.tscn missing")
	else:
		var sr_raw: String = FileAccess.get_file_as_string(sr_path)
		if "uid://" in sr_raw:
			f31_issues.append("StakeholderRoom.tscn contains uid://")
		if "TileMap" in sr_raw:
			f31_issues.append("StakeholderRoom.tscn contains TileMap/TileMapLayer")
		var sr_ps: PackedScene = ResourceLoader.load(sr_path) as PackedScene
		if sr_ps == null:
			f31_issues.append("StakeholderRoom.tscn failed to load")
		else:
			var sr_inst: Node = sr_ps.instantiate()
			var sr_bounds: Rect2 = _compute_room_inner_bounds(sr_inst)
			var sr_spawns: Dictionary = {}
			var has_lift: bool = false
			var found_stakeholder: bool = false
			var sr_stack: Array[Node] = [sr_inst]
			while not sr_stack.is_empty():
				var cur: Node = sr_stack.pop_back()
				if cur.is_in_group("spawn_points") and cur is Node2D:
					var sname: String = str(cur.name)
					sr_spawns[sname] = true
					var spos: Vector2 = _node_pos_in_room(cur as Node2D, sr_inst)
					if not sr_bounds.has_point(spos):
						f31_issues.append("spawn '%s' at %s outside %s" % [sname, str(spos), str(sr_bounds)])
				var scr: Variant = cur.get_script()
				if cur.name == "Lift" and scr is GDScript and str((scr as GDScript).resource_path).ends_with("Elevator.gd"):
					has_lift = true
				if str(cur.get("enemy_id")) == "stakeholder":
					found_stakeholder = true
					var ls: String = str(cur.get("loss_scene"))
					var lsp: String = str(cur.get("loss_spawn_id"))
					if ls != sr_path:
						f31_issues.append("loss_scene='%s' expected '%s'" % [ls, sr_path])
					if lsp != "from_elevator":
						f31_issues.append("loss_spawn_id='%s' expected 'from_elevator'" % lsp)
				for ch: Node in cur.get_children():
					sr_stack.append(ch)
			for req_sp: String in ["default", "from_elevator", "from_ceo"]:
				if not sr_spawns.has(req_sp):
					f31_issues.append("missing spawn '%s'" % req_sp)
			if not has_lift:
				f31_issues.append("missing Lift node with Elevator.gd")
			if not found_stakeholder:
				f31_issues.append("missing Stakeholder EnemyNPC (enemy_id='stakeholder')")
			sr_inst.free()

	# Elevator gating for "stakeholder" using backed-up user://meta.json
	var real_meta_path: String = MetaStore.META_PATH
	var had_real_meta: bool = FileAccess.file_exists(real_meta_path)
	var real_meta_backup: String = FileAccess.get_file_as_string(real_meta_path) if had_real_meta else ""
	MetaStore.delete_meta(real_meta_path)
	gs.reset()
	gs.mark_floor_visited("res://scenes/Rooms/Lobby.tscn")
	var locked_f31: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		locked_f31.append(str(d["key"]))
	if "stakeholder" in locked_f31:
		f31_issues.append("stakeholder offered in elevator while locked")
	MetaStore.record_ending("rebuild", real_meta_path)
	var unlocked_f31: Array[String] = []
	for d: Dictionary in gs.get_elevator_destinations("res://scenes/Rooms/Lobby.tscn"):
		unlocked_f31.append(str(d["key"]))
	if not ("stakeholder" in unlocked_f31):
		f31_issues.append("stakeholder missing from elevator when unlocked")
	if had_real_meta:
		_write_text_file(real_meta_path, real_meta_backup)
	else:
		MetaStore.delete_meta(real_meta_path)
	gs.reset()

	# StakeholderAttacks script + 4 PATTERNS
	var sa_res: Resource = ResourceLoader.load("res://scripts/attacks/stakeholder_attacks.gd")
	if not (sa_res is GDScript) or not (sa_res as GDScript).can_instantiate():
		f31_issues.append("stakeholder_attacks.gd failed to load/compile")
	else:
		var sa_gd: GDScript = sa_res as GDScript
		var sa_consts: Dictionary = sa_gd.get_script_constant_map()
		if not sa_consts.has("PATTERNS"):
			f31_issues.append("stakeholder_attacks.gd missing PATTERNS const")
		else:
			var pats: Array = sa_consts["PATTERNS"] as Array
			if pats.size() != 4:
				f31_issues.append("stakeholder_attacks.gd PATTERNS size=%d expected 4" % pats.size())

	if f31_issues.is_empty():
		_ok("Floor 31 (StakeholderRoom.tscn hygiene/spawns/Lift/loss_scene, Elevator gate, StakeholderAttacks 4 PATTERNS)")
	else:
		_fail("Floor 31 checks", "; ".join(f31_issues))

	# 4. MainMenu new nodes + Credits "stakeholder" subtitle + AudioServer buses
	var ui_issues: Array[String] = []
	var mm_ps: PackedScene = ResourceLoader.load("res://scenes/MainMenu.tscn") as PackedScene
	if mm_ps == null:
		ui_issues.append("MainMenu.tscn failed to load")
	else:
		var mm: Node = mm_ps.instantiate()
		for node_name: String in ["Floor31Button", "GalleryButton", "GalleryPanel"]:
			if mm.find_child(node_name, true, false) == null:
				ui_issues.append("MainMenu.tscn missing node '%s'" % node_name)
		mm.free()

	var cr_ps: PackedScene = ResourceLoader.load("res://scenes/Credits.tscn") as PackedScene
	if cr_ps == null:
		ui_issues.append("Credits.tscn failed to load")
	else:
		gs.reset()
		gs.selected_ending = "stakeholder"
		var cr: Node = cr_ps.instantiate()
		add_child(cr)
		await get_tree().process_frame
		var sub_lbl: Label = cr.get_node_or_null("ScrollRoot/SubTitle") as Label
		if sub_lbl == null or sub_lbl.text != "BOARD REVIEW ADJOURNED.":
			ui_issues.append("Credits stakeholder subtitle='%s'" % (sub_lbl.text if sub_lbl != null else "<null>"))
		else:
			var bad_glyphs: String = _check_gameboy_safe(sub_lbl.text)
			if bad_glyphs != "":
				ui_issues.append("Credits stakeholder subtitle missing glyphs: " + bad_glyphs)
		cr.queue_free()
		await get_tree().process_frame
		gs.reset()

	for bus_name: String in ["Master", "Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			ui_issues.append("AudioServer missing bus '%s'" % bus_name)

	if ui_issues.is_empty():
		_ok("MainMenu new nodes (Floor31Button, GalleryButton, GalleryPanel), Credits 'stakeholder' subtitle, AudioServer buses (Master/Music/SFX)")
	else:
		_fail("MainMenu/Credits/AudioServer", "; ".join(ui_issues))

func _test_phase3_regressions() -> void:
	print("\n--- (g) Phase 3 Hardening Regressions ---")
	var gs: Node = get_node("/root/GameState")

	# 1. bug-2 #9: load_game() recomputes total_safe_talks/total_spicy_talks from boss_talk_style
	var rep_path: String = "user://smoke_save_rep_test.json"
	gs.delete_save(rep_path)
	var tampered_json: String = JSON.stringify({
		"version": 1,
		"scene_path": "res://scenes/Rooms/Lobby.tscn",
		"total_safe_talks": 99,
		"total_spicy_talks": 88,
		"boss_talk_style": {"accountant": {"safe": 2, "spicy": 1}},
	})
	var rep_written: bool = _write_text_file(rep_path, tampered_json)
	gs.reset()
	var rep_loaded: bool = gs.load_game(rep_path, false) if rep_written else false
	var rep_ok: bool = rep_loaded and gs.total_safe_talks == 2 and gs.total_spicy_talks == 1
	var rep_detail: String = "written=%s loaded=%s safe=%d spicy=%d" % [str(rep_written), str(rep_loaded), gs.total_safe_talks, gs.total_spicy_talks]
	gs.delete_save(rep_path)
	var rep_cleaned: bool = not FileAccess.file_exists(rep_path)
	gs.reset()
	if rep_ok and rep_cleaned:
		_ok("bug-2 #9: load_game() recomputes talk totals from boss_talk_style (99/88 -> 2/1)")
	else:
		_fail("bug-2 #9: load_game() rep recompute", rep_detail + " cleaned=" + str(rep_cleaned))

	# 2. bug-1 #4 & #5: TextStylizer BBCode escaping + 0 non-ASCII bytes
	var ts_expected: String = "[lb]b]Hi[lb]/b] press [color=#ffd84d][lb]SPACE][/color]"
	var ts_actual: String = TextStylizer.stylize("[b]Hi[/b] press [SPACE]")
	var ts_bytes: PackedByteArray = FileAccess.get_file_as_bytes("res://scripts/TextStylizer.gd")
	var ts_non_ascii: String = ""
	for bi: int in range(ts_bytes.size()):
		if ts_bytes[bi] > 127:
			ts_non_ascii = "byte[%d]=0x%02x" % [bi, ts_bytes[bi]]
			break
	if ts_bytes.size() > 0 and ts_actual == ts_expected and ts_non_ascii == "":
		_ok("bug-1 #4/#5: TextStylizer escapes raw BBCode brackets and has 0 non-ASCII bytes")
	else:
		_fail("bug-1 #4/#5: TextStylizer", "actual='%s' expected='%s' bytes=%d non_ascii='%s'" % [ts_actual, ts_expected, ts_bytes.size(), ts_non_ascii])

	# 3. bug-3 #15: DodgeArena.is_bullet_hit_valid() honors soul real_speed meta
	var test_bullet := Area2D.new()
	var test_soul := CharacterBody2D.new()
	test_soul.velocity = Vector2(180.0, 0.0)
	test_soul.set_meta("real_speed", 0.0)
	test_bullet.set_meta("color_mode", "cyan")
	var cyan_hit: bool = DodgeArena.is_bullet_hit_valid(test_bullet, test_soul)
	test_bullet.set_meta("color_mode", "orange")
	var orange_hit: bool = DodgeArena.is_bullet_hit_valid(test_bullet, test_soul)
	test_bullet.free()
	test_soul.free()
	if (not cyan_hit) and orange_hit:
		_ok("bug-3 #15: DodgeArena.is_bullet_hit_valid() honors real_speed meta (cyan=false, orange=true when real_speed=0)")
	else:
		_fail("bug-3 #15: DodgeArena.is_bullet_hit_valid()", "cyan_hit=%s orange_hit=%s" % [str(cyan_hit), str(orange_hit)])

	# 4. bug-5 #5: export_presets.cfg hygiene
	var ep_raw: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var ep_cfg := ConfigFile.new()
	var ep_err: Error = ep_cfg.load("res://export_presets.cfg")
	var ep_issues: Array[String] = []
	if ep_err != OK or ep_raw == "":
		ep_issues.append("failed to load export_presets.cfg (err=%d)" % ep_err)
	else:
		if "TestRoom.tscn" in ep_raw:
			ep_issues.append("stale TestRoom.tscn reference present")
		for section: String in ["preset.0", "preset.1"]:
			var excl: String = str(ep_cfg.get_value(section, "exclude_filter", ""))
			if not ("tests/*" in excl):
				ep_issues.append("%s exclude_filter missing tests/*" % section)
		var thread_sup: Variant = ep_cfg.get_value("preset.1.options", "variant/thread_support", true)
		if typeof(thread_sup) != TYPE_BOOL or bool(thread_sup) != false:
			ep_issues.append("variant/thread_support=%s expected false" % str(thread_sup))
		var coep: Variant = ep_cfg.get_value("preset.1.options", "progressive_web_app/ensure_cross_origin_isolation_headers", true)
		if typeof(coep) != TYPE_BOOL or bool(coep) != false:
			ep_issues.append("ensure_cross_origin_isolation_headers=%s expected false" % str(coep))
	if ep_issues.is_empty():
		_ok("bug-5 #5: export_presets.cfg excludes tests/*, drops TestRoom.tscn, disables Web threads & COEP headers")
	else:
		_fail("bug-5 #5: export_presets.cfg", "; ".join(ep_issues))

	# 5. Mobile TouchControls unit test (deadzone, analog press, clean zero-stuck release)
	var tc = GameState.get("touch_controls")
	var tc_issues: Array[String] = []
	if tc == null:
		tc_issues.append("GameState.touch_controls is null")
	else:
		tc.set_force_enabled(true)
		if not bool(tc.is_touch_active()):
			tc_issues.append("is_touch_active() false after set_force_enabled(true)")
		tc.simulate_stick_vector(Vector2(0.8, 0.0))
		var right_on: float = Input.get_action_strength("move_right")
		if right_on <= 0.5:
			tc_issues.append("move_right strength=%f expected >0.5" % right_on)
		tc.simulate_stick_vector(Vector2(0.05, 0.0))
		var right_dz: float = Input.get_action_strength("move_right")
		if right_dz != 0.0:
			tc_issues.append("deadzone move_right strength=%f expected 0.0" % right_dz)
		tc.simulate_stick_vector(Vector2(0.0, -0.9))
		tc.release_all_inputs()
		tc.set_force_enabled(false)
		for act: String in ["move_left", "move_right", "move_up", "move_down", "interact", "ui_cancel"]:
			if Input.get_action_strength(act) != 0.0:
				tc_issues.append("stuck action '%s' after release_all_inputs()" % act)
	if tc_issues.is_empty():
		_ok("TouchControls: mounted, force-enable, analog press, deadzone release, zero stuck inputs")
	else:
		_fail("TouchControls", "; ".join(tc_issues))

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
