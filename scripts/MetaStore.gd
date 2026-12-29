# res://scripts/MetaStore.gd
extends RefCounted

const META_PATH: String = "user://meta.json"
const META_VERSION: int = 1
const VALID_ENDINGS: Array[String] = ["rebuild", "rebrand", "cardboard", "stakeholder"]

static func _default_meta() -> Dictionary:
	return {
		"version": META_VERSION,
		"unlocked_endings": [] as Array[String],
		"unlocked_memos_ever": [] as Array[String],
		"floor31_unlocked": false,
		"stakeholder_defeated": false,
	}

static func _to_unique_string_array(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	var arr: Array = raw as Array
	for item: Variant in arr:
		var s: String = str(item)
		if s != "" and not (s in out):
			out.append(s)
	return out

static func load_meta(path: String = META_PATH) -> Dictionary:
	var defaults: Dictionary = _default_meta()
	if path == "" or not FileAccess.file_exists(path):
		return defaults
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return defaults
	var text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return defaults
	if typeof(json.data) != TYPE_DICTIONARY:
		return defaults
	var data: Dictionary = json.data as Dictionary
	var ver_raw: Variant = data.get("version", -1)
	if (typeof(ver_raw) != TYPE_INT and typeof(ver_raw) != TYPE_FLOAT) or int(ver_raw) != META_VERSION:
		return defaults
	var endings: Array[String] = []
	for e: String in _to_unique_string_array(data.get("unlocked_endings", [])):
		if e in VALID_ENDINGS:
			endings.append(e)
	var memos: Array[String] = _to_unique_string_array(data.get("unlocked_memos_ever", []))
	var f31_raw: Variant = data.get("floor31_unlocked", false)
	var f31: bool = bool(f31_raw) if typeof(f31_raw) == TYPE_BOOL else false
	var defeated_raw: Variant = data.get("stakeholder_defeated", false)
	var defeated: bool = bool(defeated_raw) if typeof(defeated_raw) == TYPE_BOOL else false
	return {
		"version": META_VERSION,
		"unlocked_endings": endings,
		"unlocked_memos_ever": memos,
		"floor31_unlocked": f31,
		"stakeholder_defeated": defeated,
	}

static func save_meta(data: Dictionary, path: String = META_PATH) -> bool:
	if path == "":
		return false
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("MetaStore.save_meta: failed to open temp file %s" % tmp_path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var write_err: Error = file.get_error()
	file.close()
	if write_err != OK:
		push_warning("MetaStore.save_meta: write error %d for %s" % [write_err, tmp_path])
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return false
	var rename_err: Error = DirAccess.rename_absolute(tmp_path, path)
	if rename_err != OK:
		push_warning("MetaStore.save_meta: rename error %d (%s -> %s)" % [rename_err, tmp_path, path])
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)
		return false
	return true

static func record_ending(key: String, path: String = META_PATH) -> Dictionary:
	var data: Dictionary = load_meta(path)
	if not (key in VALID_ENDINGS):
		return data
	var endings: Array[String] = _to_unique_string_array(data.get("unlocked_endings", []))
	var changed: bool = false
	if not (key in endings):
		endings.append(key)
		data["unlocked_endings"] = endings
		changed = true
	if not bool(data.get("floor31_unlocked", false)):
		data["floor31_unlocked"] = true
		changed = true
	if changed:
		save_meta(data, path)
	return data

static func record_memo_ever(memo_id: String, path: String = META_PATH) -> Dictionary:
	var data: Dictionary = load_meta(path)
	if memo_id == "":
		return data
	var memos: Array[String] = _to_unique_string_array(data.get("unlocked_memos_ever", []))
	var changed: bool = false
	if not (memo_id in memos):
		memos.append(memo_id)
		data["unlocked_memos_ever"] = memos
		changed = true
	if memos.size() >= 6 and not bool(data.get("floor31_unlocked", false)):
		data["floor31_unlocked"] = true
		changed = true
	if changed:
		save_meta(data, path)
	return data

static func is_floor31_unlocked(path: String = META_PATH) -> bool:
	var data: Dictionary = load_meta(path)
	return bool(data.get("floor31_unlocked", false))

static func mark_stakeholder_defeated(path: String = META_PATH) -> Dictionary:
	var data: Dictionary = load_meta(path)
	data["stakeholder_defeated"] = true
	var endings: Array[String] = _to_unique_string_array(data.get("unlocked_endings", []))
	if not ("stakeholder" in endings):
		endings.append("stakeholder")
	data["unlocked_endings"] = endings
	data["floor31_unlocked"] = true
	save_meta(data, path)
	return data

static func is_stakeholder_defeated(path: String = META_PATH) -> bool:
	var data: Dictionary = load_meta(path)
	return bool(data.get("stakeholder_defeated", false))

static func delete_meta(path: String = META_PATH) -> void:
	if path != "" and FileAccess.file_exists(path):
		var err: Error = DirAccess.remove_absolute(path)
		if err != OK:
			push_warning("MetaStore.delete_meta: failed to remove %s (%d)" % [path, err])
