# res://scripts/BossAttacks.gd
# Thin facade dispatching all boss attack patterns to scripts/attacks/*_attacks.gd.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const Guard = preload("res://scripts/attacks/guard_attacks.gd")
const Intern = preload("res://scripts/attacks/intern_attacks.gd")
const Finance = preload("res://scripts/attacks/finance_attacks.gd")
const Manager = preload("res://scripts/attacks/manager_attacks.gd")
const CEO = preload("res://scripts/attacks/ceo_attacks.gd")
const FX = preload("res://scripts/BossFX.gd")
const BATON_TEX: Texture2D = H.BATON_TEX
const BEAST_ART := H.BEAST_ART

static func boss_act(battle: Control, kind: String, dur: float = 0.3, point_x: float = 0.0, shake_on_slam: bool = true, slam_strength: float = 1.0) -> void:
	H.boss_act(battle, kind, dur, point_x, shake_on_slam, slam_strength)

static func run_pattern(battle: Control, pattern: String, debuffed: bool, custom_speed_mult: float = -1.0) -> void:
	var box: Panel = battle.dodge_box
	var container: Node2D = battle.bullet_container
	var speed_mult: float = custom_speed_mult if custom_speed_mult > 0.0 else (0.80 if debuffed else 1.0)
	H.boss_act(battle, "taunt")

	match pattern:
		"janitor_wipe":
			await Guard._run_janitor_wipe(battle, box)
			if H._dead(battle): return

		"tutorial_cone":
			await Guard._run_tutorial_cone(battle, box, speed_mult, debuffed)

		"flashlight_sweep":
			await Guard._run_flashlight_sweep(battle, box, speed_mult, debuffed)

		"spinning_baton":
			await Guard._run_spinning_baton(battle, box, speed_mult)
			if H._dead(battle): return

		"baton_sweep":
			for i in range(3):
				await Guard._baton_sweep_pass(battle, box, speed_mult, i % 2 == 0)
				if H._dead(battle): return

		"coffee_orders", "rush_orders":
			await Manager.run_coffee_orders(battle, box, speed_mult, debuffed, pattern == "rush_orders")

		"paper_jam", "paper_pile":
			await Intern._run_paper_printer(battle, box, speed_mult, pattern == "paper_pile", debuffed)
			if H._dead(battle): return

		"blame_game":
			await Intern._run_blame_game(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"audit_blasters", "insider_trading":
			await Finance._run_audit_blasters(battle, box, speed_mult, debuffed, pattern == "insider_trading")

		"wall_slam", "margin_call":
			await Finance._run_wall_slam(battle, box, speed_mult, debuffed, pattern == "margin_call")
			if H._dead(battle): return

		"audit_waves":
			await Finance._run_audit_waves(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"candlestick_waves":
			await Finance._run_candlestick_waves(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"stock_line", "market_crash":
			await Finance._run_stock_line(battle, box, speed_mult, 2, true, pattern == "market_crash")
			if H._dead(battle): return

		"bear_and_bull":
			await Finance.run_bear_and_bull(battle, box, speed_mult)

		"spreadsheet_rain":
			await Finance._run_spreadsheet_rain(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"micromanage_shrink", "calendar_blocks":
			await Manager.run_micromanage_shrink(battle, box, container, speed_mult, debuffed, pattern == "calendar_blocks")

		"scope_creep":
			await Manager._run_scope_creep(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"corner_push", "double_booked":
			await Manager.run_corner_push(battle, box, speed_mult, debuffed, pattern == "double_booked")

		"office_maze":
			await Manager._run_office_maze(battle, box, container, speed_mult, debuffed)
			if H._dead(battle): return

		"round_of_layoffs":
			await CEO._run_layoffs(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"restructuring", "screen_share_crop":
			await CEO._run_restructuring(battle, box, speed_mult, debuffed, pattern == "screen_share_crop")
			if H._dead(battle): return

		"mute_all":
			await CEO._run_mute_all(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"cursor_drag":
			await CEO._run_cursor_drag(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"hotel_wifi":
			await CEO._run_hotel_wifi(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"ceo_synergy":
			await CEO.run_ceo_synergy(battle, box, speed_mult, debuffed)

		"stock_shrink":
			await CEO._run_stock_shrink(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"infinity":
			await CEO._run_infinity(battle, box, 0.25 if randf() < 0.5 else 0.75, speed_mult)

		"infinity_top":
			await CEO._run_infinity(battle, box, 0.25, speed_mult, true)
			if H._dead(battle): return

		"infinity_bottom":
			await CEO._run_infinity(battle, box, 0.75, speed_mult, true)
			if H._dead(battle): return

		"double_infinity":
			await CEO._run_double_infinity(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"executive_review":
			await CEO._run_executive_review(battle, box, speed_mult, debuffed)
			if H._dead(battle): return

		"falling_objects":
			for i in range(10):
				if H._dead(battle): break
				var x_pos := randf_range(20.0, box.size.x - 20.0)
				H._boss_cue(battle, Vector2(x_pos, -10), "throw")
				var item := H._spawn_rect_bullet(battle, Vector2(x_pos, -10), Vector2(0, 190 * speed_mult), Vector2(18, 18), 2.0, Color(1.0, 0.35, 0.35))
				H._office_item_skin(item)
				await H._wait(0.55 / maxf(speed_mult, 0.1))

		_: # "horizontal_wave" default
			if pattern != "horizontal_wave":
				push_warning("BossAttacks: unknown pattern '%s'" % pattern)
			for i in range(8):
				if H._dead(battle): break
				var y_pos := randf_range(20.0, box.size.y - 20.0)
				var from_left := i % 2 == 0
				var start_x := -10.0 if from_left else box.size.x + 10.0
				var vel_x := (180.0 if from_left else -180.0) * speed_mult
				H._boss_cue(battle, Vector2(start_x, y_pos), "throw")
				var life := (box.size.x + 40.0) / maxf(absf(vel_x), 1.0)
				var note := H._spawn_rect_bullet(battle, Vector2(start_x, y_pos), Vector2(vel_x, 0), Vector2(24, 14), life, Color(1.0, 0.35, 0.35))
				FX.skin(note, ["res://assets/sprites/sticky_note_yellow.png", "res://assets/sprites/sticky_note_red.png", "res://assets/sprites/sticky_note_green.png"][i % 3], Vector2(28, 18), "stretch")
				await H._wait(0.65 / maxf(speed_mult, 0.1))

# ==============================================================================
# HELPERS & NEW REWORKED PATTERNS
# ==============================================================================
