# res://scripts/attacks/stakeholder_attacks.gd
# Floor 31 secret boss ("The Stakeholder") attack patterns.
# Standalone module dispatched directly from BossBattle.gd so BossAttacks.gd keeps its 40-arm count.
extends RefCounted

const H = preload("res://scripts/attacks/attack_helpers.gd")
const FX = preload("res://scripts/BossFX.gd")

const PATTERNS: Array[String] = [
	"stakeholder_audit",
	"stakeholder_majority_vote",
	"stakeholder_decline_removed",
	"stakeholder_q5_review",
]

const GOLD := Color(0.96, 0.78, 0.24)
const CRIMSON := Color(0.95, 0.24, 0.28)
const OBSIDIAN := Color(0.14, 0.12, 0.18)
const CYAN := Color(0.18, 0.90, 1.0)
const ORANGE := Color(1.0, 0.56, 0.14)

static func run_pattern(battle: Control, pattern: String, debuffed: bool, speed_mult: float = -1.0) -> void:
	if H._dead(battle):
		return
	var box: Panel = battle.dodge_box
	var sm: float = speed_mult if speed_mult > 0.0 else (0.80 if debuffed else 1.0)
	sm = clampf(sm, 0.6, 1.35)
	H.boss_act(battle, "taunt")

	match pattern:
		"stakeholder_audit":
			await _run_audit(battle, box, sm, debuffed)
		"stakeholder_majority_vote":
			await _run_majority_vote(battle, box, sm, debuffed)
		"stakeholder_decline_removed":
			await _run_decline_removed(battle, box, sm, debuffed)
		"stakeholder_q5_review":
			await _run_q5_review(battle, box, sm, debuffed)
		_:
			push_warning("StakeholderAttacks: unknown pattern '%s'" % pattern)

static func _create_tagged_bullet(battle: Control, pos: Vector2, box_size: Vector2, color: Color, tag: String = "", color_mode: String = "red", parent_node: Node2D = null) -> Area2D:
	var area: Area2D = H._create_bullet_area(battle, pos, box_size, color, parent_node)
	area.set_meta("color_mode", color_mode)
	if color_mode == "cyan" or color_mode == "orange":
		battle.color_bullets.append(area)
	if tag != "":
		var lbl: Label = FX.outlined_label(tag, 12, Color(1.0, 0.98, 0.90))
		lbl.size = box_size
		lbl.position = -box_size * 0.5
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		area.add_child(lbl)
	return area

# Pattern 1: Sweeping vertical gold/red audit columns with crisp lane warnings and clean safe gaps.
static func _run_audit(battle: Control, box: Panel, sm: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var cols: int = 6
	var col_w: float = w / float(cols)
	var waves: int = 3 if debuffed else 4

	for wave in range(waves):
		if H._dead(battle):
			return
		var safe_a: int = (wave * 2 + randi_range(0, 1)) % cols
		var safe_b: int = (safe_a + 1) % cols
		var warn_dur: float = (0.58 if debuffed else 0.50) / sm

		for c in range(cols):
			if c == safe_a or c == safe_b:
				continue
			var cx: float = (float(c) + 0.5) * col_w
			var tint: Color = GOLD if (c + wave) % 2 == 0 else CRIMSON
			H._flash_warning_lane(battle, Vector2(cx, h * 0.5), Vector2(col_w - 6.0, h), warn_dur, tint, "!")

		await H._wait(warn_dur)
		if H._dead(battle):
			return

		FX.sfx("res://assets/audio/sfx/Finance_danger-attack-alert.wav", -6.0, 0.9 + float(wave) * 0.08)
		var drop_dur: float = 0.52 / sm
		for c in range(cols):
			if c == safe_a or c == safe_b:
				continue
			var cx: float = (float(c) + 0.5) * col_w
			var col_color: Color = GOLD if (c + wave) % 2 == 0 else CRIMSON
			var bar: Area2D = _create_tagged_bullet(battle, Vector2(cx, -h * 0.5), Vector2(col_w - 10.0, h - 8.0), col_color, "AUDIT")
			var tw: Tween = bar.create_tween()
			tw.tween_property(bar, "position:y", h * 0.5, 0.14 / sm).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.24 / sm)
			tw.tween_property(bar, "position:y", h * 1.6, drop_dur * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(bar.queue_free)

		await H._wait(0.72 / sm)

# Pattern 2: Alternating horizontal YES / NO vote-block waves (Cyan freeze / Orange move).
static func _run_majority_vote(battle: Control, box: Panel, sm: float, debuffed: bool) -> void:
	var w: float = box.size.x
	var h: float = box.size.y
	var rounds: int = 4 if debuffed else 5

	for r in range(rounds):
		if H._dead(battle):
			return
		var is_cyan: bool = (r % 2 == 0)
		var mode: String = "cyan" if is_cyan else "orange"
		var tint: Color = CYAN if is_cyan else ORANGE
		var word: String = "YES" if is_cyan else "NO"
		var cue_text: String = "FREEZE" if is_cyan else "MOVE"
		var from_left: bool = (r % 2 == 0)

		var start_x: float = -34.0 if from_left else w + 34.0
		var end_x: float = w + 34.0 if from_left else -34.0
		var edge_pos: Vector2 = Vector2(20.0 if from_left else w - 20.0, h * 0.5)
		H._boss_cue(battle, edge_pos, "point", tint)
		H._flash_edge_arrow(battle, edge_pos, "->" if from_left else "<-", tint, 0.48 / sm)

		var cue_lbl: Label = FX.outlined_label("%s: %s!" % [word, cue_text], 14, tint)
		cue_lbl.position = Vector2(w * 0.5 - 64.0, 10.0)
		cue_lbl.size = Vector2(128.0, 22.0)
		cue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		battle.bullet_container.add_child(cue_lbl)

		await H._wait(0.50 / sm)
		if is_instance_valid(cue_lbl):
			cue_lbl.queue_free()
		if H._dead(battle):
			return

		var bar: Area2D = _create_tagged_bullet(
			battle,
			Vector2(start_x, h * 0.5),
			Vector2(38.0, h - 18.0),
			Color(tint.r, tint.g, tint.b, 0.88),
			word,
			mode
		)
		var sweep_dur: float = (1.15 if debuffed else 0.98) / sm
		var tw: Tween = bar.create_tween()
		tw.tween_property(bar, "position:x", end_x, sweep_dur)
		tw.tween_callback(bar.queue_free)

		# Small opposing gold ballot pip along top or bottom for spatial tension.
		var pip_y: float = 34.0 if (r % 2 == 0) else h - 34.0
		var pip: Area2D = _create_tagged_bullet(battle, Vector2(end_x, pip_y), Vector2(26.0, 18.0), GOLD, "51%")
		var ptw: Tween = pip.create_tween()
		ptw.tween_property(pip, "position:x", start_x, sweep_dur * 1.1)
		ptw.tween_callback(pip.queue_free)

		await H._wait(0.95 / sm)

	await H._wait(0.35 / sm)

# Pattern 3: Box shrinks slightly while crisp bouncing DECLINE hazard bars sweep edges.
static func _run_decline_removed(battle: Control, box: Panel, sm: float, debuffed: bool) -> void:
	await battle.set_dodge_box(Vector2.ZERO, Vector2(310.0, 196.0), 0.28)
	if H._dead(battle):
		return

	var w: float = box.size.x
	var h: float = box.size.y
	var passes: int = 3 if debuffed else 4

	var banner: Label = FX.outlined_label("DECLINE: REMOVED", 14, GOLD)
	banner.position = Vector2(w * 0.5 - 88.0, -24.0)
	banner.size = Vector2(176.0, 20.0)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle.bullet_container.add_child(banner)

	for p in range(passes):
		if H._dead(battle):
			if is_instance_valid(banner):
				banner.queue_free()
			await battle.reset_dodge_box(0.22)
			return
		var horizontal: bool = (p % 2 == 0)
		var bar_size: Vector2 = Vector2(w - 28.0, 26.0) if horizontal else Vector2(34.0, h - 28.0)
		var from_first: bool = ((p / 2) % 2 == 0)

		var start_pos: Vector2
		var bounce_pos: Vector2
		if horizontal:
			start_pos = Vector2(w * 0.5, 18.0 if from_first else h - 18.0)
			bounce_pos = Vector2(w * 0.5, h * 0.36 if from_first else h * 0.64)
		else:
			start_pos = Vector2(22.0 if from_first else w - 22.0, h * 0.5)
			bounce_pos = Vector2(w * 0.32 if from_first else w * 0.68, h * 0.5)

		H._flash_warning_lane(battle, start_pos, bar_size, 0.36 / sm, CRIMSON, "X")
		await H._wait(0.38 / sm)
		if H._dead(battle):
			break

		var bar: Area2D = _create_tagged_bullet(battle, start_pos, bar_size, CRIMSON, "DECLINE")
		var tw: Tween = bar.create_tween()
		tw.tween_property(bar, "position", bounce_pos, 0.36 / sm).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.10 / sm)
		tw.tween_property(bar, "position", start_pos, 0.34 / sm).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(bar.queue_free)

		# Diagonal corner gold shard pushing player gently toward the survivable center.
		var shard_x: float = 20.0 if p % 2 == 0 else w - 20.0
		var shard_y: float = 20.0 if from_first else h - 20.0
		var target_vec: Vector2 = (Vector2(w * 0.5, h * 0.5) - Vector2(shard_x, shard_y)).normalized()
		var shard: Area2D = H._spawn_rect_bullet(battle, Vector2(shard_x, shard_y), target_vec * (145.0 * sm), Vector2(14.0, 14.0), 1.6 / sm, GOLD)
		H._round_bullet(shard, 8.0, GOLD)

		await H._wait(0.86 / sm)

	if is_instance_valid(banner):
		banner.queue_free()
	if not H._dead(battle):
		await H._wait(0.25 / sm)
	await battle.reset_dodge_box(0.22)

# Pattern 4: Phase 2 finale combining rotating radial gold shards with telegraphed horizontal lanes.
static func _run_q5_review(battle: Control, box: Panel, sm: float, debuffed: bool) -> void:
	await battle.set_dodge_box(Vector2.ZERO, Vector2(400.0, 240.0), 0.25)
	if H._dead(battle):
		return

	var w: float = box.size.x
	var h: float = box.size.y
	var center: Vector2 = Vector2(w * 0.5, h * 0.5)
	var volleys: int = 3 if debuffed else 4
	var spokes: int = 6

	for v in range(volleys):
		if H._dead(battle):
			await battle.reset_dodge_box(0.22)
			return
		var lane_y: float = h * (0.28 if v % 2 == 0 else 0.72)
		var from_left: bool = (v % 2 == 0)
		H._flash_warning_lane(battle, Vector2(w * 0.5, lane_y), Vector2(w - 10.0, 28.0), 0.48 / sm, CRIMSON, "Q5")
		H._boss_cue(battle, center, "windup", GOLD)

		await H._wait(0.50 / sm)
		if H._dead(battle):
			await battle.reset_dodge_box(0.22)
			return

		# Radial rotating gold shard burst from center (with generous angular gaps).
		var base_angle: float = float(v) * (PI / float(spokes))
		var shard_speed: float = (130.0 if debuffed else 155.0) * sm
		var shard_life: float = 2.0 / sm
		for s in range(spokes):
			var ang: float = base_angle + float(s) * (TAU / float(spokes))
			var dir: Vector2 = Vector2.from_angle(ang)
			var shard: Area2D = H._spawn_rect_bullet(battle, center + dir * 24.0, dir * shard_speed, Vector2(14.0, 14.0), shard_life, GOLD)
			H._round_bullet(shard, 7.5, GOLD)

		# Sweeping horizontal crimson beam along the telegraphed lane.
		var beam_start_x: float = -70.0 if from_left else w + 70.0
		var beam_end_x: float = w + 70.0 if from_left else -70.0
		var beam: Area2D = _create_tagged_bullet(battle, Vector2(beam_start_x, lane_y), Vector2(120.0, 22.0), CRIMSON, "Q5")
		var btw: Tween = beam.create_tween()
		btw.tween_property(beam, "position:x", beam_end_x, 0.92 / sm)
		btw.tween_callback(beam.queue_free)

		await H._wait(0.96 / sm)

	if not H._dead(battle):
		await H._wait(0.35 / sm)
	await battle.reset_dodge_box(0.22)
