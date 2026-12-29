# res://scripts/ItemPickup.gd
extends Area2D

@export var unique_id: String = "keycard_1" # Must be unique per item in the world
@export_enum("keycard", "tape_gun", "baton", "physical_bitcoin", "manager_coffee") var item_type: String = "keycard"
@export var item_texture: Texture2D # Leave empty to use the item's default icon from GameState.ITEM_INFO

@onready var sprite: Sprite2D = $Sprite2D
var landing: bool = false # True while the drop hop is playing
var _collected: bool = false
var _pop_tw: Tween = null
var _bob_tw: Tween = null
var _base_sprite_y: float = 0.0
var _base_sprite_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	if unique_id in GameState.collected_items:
		queue_free()
		return
	var tex: Texture2D = item_texture if item_texture else GameState.get_item_icon(item_type)
	if tex:
		sprite.texture = tex
		var s: float = 36.0 / maxf(float(tex.get_width()), float(tex.get_height()))
		sprite.scale = Vector2(s, s)
	_base_sprite_y = sprite.position.y
	_base_sprite_scale = sprite.scale
	_start_idle_bob()

func _start_idle_bob() -> void:
	if is_instance_valid(_bob_tw):
		_bob_tw.kill()
	if not is_inside_tree() or _collected:
		return
	sprite.position.y = _base_sprite_y
	_bob_tw = create_tween().set_loops()
	_bob_tw.tween_property(sprite, "position:y", _base_sprite_y - 4.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob_tw.tween_property(sprite, "position:y", _base_sprite_y, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func interact(player: CharacterBody2D) -> void:
	if _collected or not visible:
		return
	_collected = true
	landing = false
	if is_instance_valid(_pop_tw):
		_pop_tw.kill()
		_pop_tw = null
	if is_instance_valid(_bob_tw):
		_bob_tw.kill()
		_bob_tw = null
	var msg: String = GameState.collect_item(unique_id, item_type)
	visible = false
	$CollisionShape2D.set_deferred("disabled", true)
	if msg != "":
		await DialogueBox.start_dialogue([{"speaker": "", "text": msg}], player)
	queue_free()

# Little "pop out and land" hop, used when the item is dropped by something (see ItemDrops.gd).
# Call after the pickup is placed at its landing spot.
func pop_from(origin: Vector2, delay: float = 0.0) -> void:
	if _collected:
		return
	landing = true
	if is_instance_valid(_bob_tw):
		_bob_tw.kill()
		_bob_tw = null
	if is_instance_valid(_pop_tw):
		_pop_tw.kill()
	var land_pos := global_position
	global_position = origin
	visible = delay <= 0.0

	var tween := create_tween()
	_pop_tw = tween
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(show)
	# Slide to the landing spot while hopping up and back down
	tween.tween_property(self, "global_position:x", land_pos.x, 0.45)
	tween.parallel().tween_method(func(t: float):
		if _collected or not is_inside_tree():
			return
		var arc := -36.0 * sin(t * PI) # 36 px high hop
		global_position.y = lerpf(origin.y, land_pos.y, t) + arc
	, 0.0, 1.0, 0.45)
	# Small squash on landing
	tween.tween_property(sprite, "scale", _base_sprite_scale * Vector2(1.2, 0.8), 0.06)
	tween.tween_property(sprite, "scale", _base_sprite_scale, 0.08)
	await tween.finished
	if _pop_tw == tween:
		_pop_tw = null
	if _collected or not is_inside_tree():
		return
	landing = false
	_start_idle_bob()
