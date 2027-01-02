# res://scripts/DodgeArena.gd
# Shared static dodge-arena helpers used by both BossBattle.gd and move_tester.gd.
extends RefCounted

static func step_soul(soul_player: CharacterBody2D, invuln_timer: float, delta: float, speed: float, invuln_alpha: float) -> float:
	if invuln_timer > 0.0:
		invuln_timer -= delta
		soul_player.modulate.a = invuln_alpha if fmod(invuln_timer, 0.12) > 0.06 else 1.0
	else:
		soul_player.modulate.a = 1.0
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	soul_player.velocity = dir * speed
	soul_player.move_and_slide()
	return invuln_timer

static func update_soul_anim(soul_player: CharacterBody2D, dir: Vector2, soul_facing: Vector2) -> Vector2:
	var anim := soul_player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if not anim or not anim.sprite_frames:
		return soul_facing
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
	return soul_facing

static func is_bullet_hit_valid(bullet: Area2D, soul_player: CharacterBody2D) -> bool:
	if bool(bullet.get_meta("grace", false)):
		return false
	var mode: String = str(bullet.get_meta("color_mode", "red"))
	var speed: float = float(soul_player.get_meta("real_speed", soul_player.velocity.length()))
	if mode == "cyan":
		return speed > 12.0
	if mode == "orange":
		return speed <= 12.0
	return true

static func check_color_bullets(color_bullets: Array[Area2D], soul_player: CharacterBody2D, damage: int, arena: Object) -> void:
	if not is_instance_valid(arena) or not is_instance_valid(soul_player):
		return
	var i := color_bullets.size() - 1
	while i >= 0:
		if not is_instance_valid(arena) or arena.get("battle_over") == true or arena.get("in_dodge_phase") == false:
			break
		if i >= color_bullets.size():
			i = color_bullets.size() - 1
			continue
		var b: Area2D = color_bullets[i]
		if not is_instance_valid(b):
			color_bullets.remove_at(i)
		elif b.monitoring and b.overlaps_body(soul_player) and is_bullet_hit_valid(b, soul_player):
			arena.damage_player(damage)
			if not is_instance_valid(arena) or arena.get("battle_over") == true or arena.get("in_dodge_phase") == false:
				break
		i -= 1

static func clamp_soul(soul_player: CharacterBody2D, vp_size: Vector2, dodge_box: Panel, no_box_mode: bool, box_sides: Dictionary, soul_radius: float, left_margin: float) -> void:
	var pos := soul_player.position
	pos.x = clampf(pos.x, left_margin + soul_radius, vp_size.x - soul_radius - 8.0)
	pos.y = clampf(pos.y, 64.0 + soul_radius, vp_size.y - 84.0 - soul_radius)
	if not no_box_mode:
		var bx := dodge_box.position
		var bsz := dodge_box.size
		if box_sides.get("left", true):
			pos.x = maxf(pos.x, bx.x + soul_radius)
		if box_sides.get("right", true):
			pos.x = minf(pos.x, bx.x + bsz.x - soul_radius)
		if box_sides.get("top", true):
			pos.y = maxf(pos.y, bx.y + soul_radius)
		if box_sides.get("bottom", true):
			pos.y = minf(pos.y, bx.y + bsz.y - soul_radius)
	soul_player.position = pos

static func cancel_box_tween(host: Control) -> void:
	var prev_id: int = host._box_tween_id
	host._box_tween_id += 1
	if is_instance_valid(host.box_tween):
		host.box_tween.kill()
	host.box_tween = null
	host._box_tween_resolved.emit(prev_id)

static func set_dodge_box(host: Control, center_offset: Vector2, target_size: Vector2, duration: float = 0.3, carry_soul: bool = false) -> void:
	if not is_instance_valid(host):
		return
	var old_id: int = host._box_tween_id
	host._box_tween_id += 1
	var my_id: int = host._box_tween_id
	if is_instance_valid(host.box_tween):
		host.box_tween.kill()
	host.box_tween = null
	host._box_tween_resolved.emit(old_id)
	if not is_instance_valid(host) or host._box_tween_id != my_id or host.get("_leaving") == true or not host.is_inside_tree():
		return
	var half_w := target_size.x * 0.5
	var half_h := target_size.y * 0.5
	var home: Vector2 = host.box_home_center
	var target_l := home.x + center_offset.x - half_w
	var target_r := home.x + center_offset.x + half_w
	var target_t := home.y + center_offset.y - half_h
	var target_b := home.y + center_offset.y + half_h
	var box: Panel = host.dodge_box
	var bullets: Node2D = host.box_bullets
	var soul: CharacterBody2D = host.soul_player
	if duration <= 0.0:
		var prev_box_pos := box.position
		box.offset_left = target_l
		box.offset_right = target_r
		box.offset_top = target_t
		box.offset_bottom = target_b
		bullets.position = box.position
		if carry_soul:
			soul.position += box.position - prev_box_pos
		host._clamp_soul()
		return
	var prev_box_pos_ref := [box.position]
	var tw: Tween = host.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel(true)
	host.box_tween = tw
	tw.tween_property(box, "offset_left", target_l, duration)
	tw.tween_property(box, "offset_right", target_r, duration)
	tw.tween_property(box, "offset_top", target_t, duration)
	tw.tween_property(box, "offset_bottom", target_b, duration)
	tw.tween_method(func(_v: float):
		if not is_instance_valid(host) or host.get("_leaving") == true or not host.is_inside_tree():
			return
		if not is_instance_valid(box) or not is_instance_valid(bullets) or not is_instance_valid(soul):
			return
		bullets.position = box.position
		if carry_soul:
			soul.position += box.position - prev_box_pos_ref[0]
		prev_box_pos_ref[0] = box.position
		host._clamp_soul()
	, 0.0, 1.0, duration)
	tw.finished.connect(func():
		if is_instance_valid(host):
			host._box_tween_resolved.emit(my_id)
	, CONNECT_ONE_SHOT)
	while true:
		var resolved_id: int = await host._box_tween_resolved
		if resolved_id == my_id:
			break
	if is_instance_valid(host) and host.box_tween == tw:
		host.box_tween = null

static func clear_bullets(color_bullets: Array[Area2D], box_bullets: Node2D, arena_bullets: Node2D) -> void:
	color_bullets.clear()
	if is_instance_valid(box_bullets):
		for child in box_bullets.get_children():
			child.queue_free()
	if is_instance_valid(arena_bullets):
		for child in arena_bullets.get_children():
			child.queue_free()

static func shake_target(target: Control, prev_tween: Tween, strength: float = 5.0, duration: float = 0.14) -> Tween:
	if not is_instance_valid(target):
		return null
	if is_instance_valid(prev_tween):
		prev_tween.kill()
	target.position = Vector2.ZERO
	var tw := target.create_tween()
	var step := duration / 4.0
	tw.tween_property(target, "position", Vector2(strength, -strength * 0.5), step)
	tw.tween_property(target, "position", Vector2(-strength, strength * 0.5), step)
	tw.tween_property(target, "position", Vector2(strength * 0.5, 0.0), step)
	tw.tween_property(target, "position", Vector2.ZERO, step)
	return tw
