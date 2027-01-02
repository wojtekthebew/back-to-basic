# res://scripts/ItemDrops.gd
# One shared way to make items physically drop into the world.
# Anything can call it: a beaten boss, an NPC tossing you something, a broken vending machine...
#
#   ItemDrops.spawn_drops(get_parent(), global_position, "financier", ["keycard", "tape_gun"])
#
# Each dropped item becomes a normal ItemPickup the player walks up to and interacts with.
# Items already collected are skipped, so calling this again on room reload is safe.
class_name ItemDrops
extends RefCounted

const PICKUP_SCENE: PackedScene = preload("res://scenes/Prefabs/ItemPickup.tscn")
const SPREAD_X: float = 40.0 # Horizontal gap between items when several drop at once


# Drop several items around `origin`.
# - parent: the node the pickups get added to (usually the room, e.g. get_parent() of the boss)
# - origin: where the items come from (global position)
# - owner_id: a unique name for the dropper, used to build each item's unique id ("financier_drop_0")
# - item_types: item types from GameState.ITEM_INFO, e.g. ["keycard", "tape_gun"]
# - offset: where the pile lands relative to origin (default: a bit below the dropper)
# - animate: true = items pop out with a little hop, false = they are just lying there
static func spawn_drops(parent: Node, origin: Vector2, owner_id: String, item_types: Array, offset: Vector2 = Vector2(0, 48), animate: bool = true) -> Array[Node]:
	var spawned: Array[Node] = []
	var count := item_types.size()
	for i in range(count):
		var unique_id := "%s_drop_%d" % [owner_id, i]
		# Fan the items out left-to-right, centred under the dropper
		var spread := Vector2((i - (count - 1) / 2.0) * SPREAD_X, 0)
		var pickup := spawn_drop(parent, origin, origin + offset + spread, unique_id, str(item_types[i]), animate, i * 0.12)
		if pickup:
			spawned.append(pickup)
	return spawned


# Drop a single item. Returns the pickup node, or null if it was already collected.
static func spawn_drop(parent: Node, origin: Vector2, land_pos: Vector2, unique_id: String, item_type: String, animate: bool = true, delay: float = 0.0) -> Node:
	if parent == null or unique_id in GameState.collected_items:
		return null

	var pickup := PICKUP_SCENE.instantiate()
	pickup.unique_id = unique_id
	pickup.item_type = item_type
	# Deferred so this is safe to call from _ready() while the room is still being built
	var place := func() -> void:
		if not is_instance_valid(parent) or unique_id in GameState.collected_items:
			pickup.queue_free()
			return
		for sibling: Node in parent.get_children():
			if is_instance_valid(sibling) and not sibling.is_queued_for_deletion():
				if (sibling.has_meta("drop_unique_id") and str(sibling.get_meta("drop_unique_id")) == unique_id) or ("unique_id" in sibling and str(sibling.get("unique_id")) == unique_id):
					pickup.queue_free()
					return
		pickup.set_meta("drop_unique_id", unique_id)
		parent.add_child(pickup)
		pickup.global_position = land_pos
		if animate:
			pickup.pop_from(origin, delay)
	place.call_deferred()
	return pickup
