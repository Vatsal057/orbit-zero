extends Node
## SaveSystem autoload (Module D). JSON-only save at user://orbit_zero_save.json.
## Contents per CONTRACTS.md: GameState vars, mission progress (via
## MissionManager when present), shuttle system states, secured/stored physics
## object states (registered via register_object_state), settings, photo_log.
## Corrupt files: returns false, never crashes, backs the bad file up to
## user://orbit_zero_save.corrupt.json and leaves GameState untouched.
## Works standalone when GameState / MissionManager are absent (saves what
## it can: object states + locally cached settings).

const SAVE_PATH: String = "user://orbit_zero_save.json"
const CORRUPT_PATH: String = "user://orbit_zero_save.corrupt.json"
const SAVE_VERSION: int = 1

var _object_states: Dictionary = {}
var _cached_settings: Dictionary = {
	"sensitivity": 1.0, "thrust_accel": 6.0, "auto_brake": true,
	"reduced_motion": false, "volume_db": -6.0, "touch_controls_enabled": false,
}


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func get_save_path() -> String:
	return SAVE_PATH


func register_object_state(id: String, state: String, object_transform: Variant) -> void:
	_object_states[id] = {
		"state": state,
		"transform": _serialise_transform(object_transform),
	}


func get_object_states() -> Dictionary:
	return _object_states.duplicate(true)


func clear_object_states() -> void:
	_object_states.clear()


func scan_scene_states() -> int:
	# Walk the live scene so objects that never called
	# register_object_state still persist (Doc 14.4/14.7). Only nodes
	# in group "physics_object" with an object_id and a state are
	# recorded; decorative nodes are skipped by design.
	if not is_inside_tree() or get_tree() == null:
		return 0
	var count: int = 0
	for node in get_tree().get_nodes_in_group("physics_object"):
		if not (node is Node3D):
			continue
		var oid: String = ""
		if node.get("object_id") != null:
			oid = String(node.get("object_id"))
		elif node.has_method("get_object_id"):
			oid = String(node.call("get_object_id"))
		elif node.has_meta("object_id"):
			oid = String(node.get_meta("object_id"))
		if oid.is_empty():
			continue
		var state: String = str(node.get("state")) if node.get("state") != null else "loose"
		register_object_state(oid, state, (node as Node3D).global_transform)
		count += 1
	return count


static func deserialise_transform(data: Variant) -> Transform3D:
	if not (data is Dictionary):
		return Transform3D.IDENTITY
	var d: Dictionary = data as Dictionary
	var origin_arr: Array = d.get("origin", [0.0, 0.0, 0.0])
	var basis_arr: Array = d.get("basis", [])
	if origin_arr.size() < 3 or basis_arr.size() < 3:
		return Transform3D.IDENTITY
	var b := Basis(
		Vector3(float(basis_arr[0][0]), float(basis_arr[0][1]), float(basis_arr[0][2])),
		Vector3(float(basis_arr[1][0]), float(basis_arr[1][1]), float(basis_arr[1][2])),
		Vector3(float(basis_arr[2][0]), float(basis_arr[2][1]), float(basis_arr[2][2])))
	return Transform3D(b, Vector3(float(origin_arr[0]), float(origin_arr[1]), float(origin_arr[2])))


func _serialise_transform(object_transform: Variant) -> Variant:
	if object_transform is Transform3D:
		var t: Transform3D = object_transform
		var b: Basis = t.basis
		return {
			"origin": [t.origin.x, t.origin.y, t.origin.z],
			"basis": [
				[b.x.x, b.x.y, b.x.z],
				[b.y.x, b.y.y, b.y.z],
				[b.z.x, b.z.y, b.z.z],
			],
		}
	if object_transform is Dictionary:
		return (object_transform as Dictionary).duplicate(true)
	if object_transform is String:
		return object_transform
	return str(object_transform)


func _game_state_node() -> Node:
	return get_node_or_null("/root/GameState")


func _mission_manager_node() -> Node:
	return get_node_or_null("/root/MissionManager")


func save_game() -> bool:
	var game_state: Node = _game_state_node()
	var data: Dictionary = {"version": SAVE_VERSION}
	if game_state != null and game_state.has_method("to_dict"):
		data["game_state"] = game_state.call("to_dict")
		_cached_settings = game_state.call("get_settings_dict")
	else:
		data["game_state"] = {}
	data["settings"] = _cached_settings.duplicate(true)
	if game_state != null:
		data["shuttle_systems"] = (game_state.get("shuttle_systems") as Dictionary).duplicate(true)
		data["photo_log"] = (game_state.get("photo_log") as Array).duplicate(true)
	else:
		data["shuttle_systems"] = {}
		data["photo_log"] = []
	scan_scene_states()
	data["object_states"] = _object_states.duplicate(true)
	data["mission_progress"] = _collect_mission_progress()
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("SaveSystem: could not open %s for writing" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true


func _collect_mission_progress() -> Dictionary:
	var manager: Node = _mission_manager_node()
	if manager == null:
		return {}
	if manager.has_method("get_save_data"):
		var saved: Variant = manager.call("get_save_data")
		if saved is Dictionary:
			return saved
	if manager.has_method("get_progress"):
		# MissionManager progress itself lives in GameState flags
		# ("mission_<id>_..."), which SaveSystem already saves; this copy
		# is informational for the integrator / debugging.
		var progress: Variant = manager.call("get_progress")
		if progress is Dictionary:
			return progress
	var progress: Dictionary = {}
	if manager.has_method("get_current_mission"):
		progress["current_mission"] = manager.call("get_current_mission")
	if manager.has_method("get_current_objective"):
		progress["current_objective"] = manager.call("get_current_objective")
	return progress


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("SaveSystem: could not open %s for reading" % SAVE_PATH)
		return false
	var raw: String = file.get_as_text()
	file.close()
	var parsed: JSON = JSON.new()
	var err: Error = parsed.parse(raw)
	if err != OK or not (parsed.data is Dictionary):
		_back_up_corrupt(raw)
		push_warning("SaveSystem: save file is corrupt (JSON error %d); backed up, GameState untouched" % err)
		return false
	var data: Dictionary = parsed.data
	# Save compatibility policy (T7, documented in README/GAP_AUDIT):
	# version 1 loads; a missing/version-0 save (pre-versioning format)
	# is migrated through from_dict, which preserves current values for
	# any key the save omits; a future version (>1) is rejected, backed
	# up, and GameState is left untouched.
	var version: int = int(data.get("version", 0))
	if version > SAVE_VERSION or version < 0:
		_back_up_corrupt(raw)
		push_warning("SaveSystem: unsupported save version %s; backed up, GameState untouched" % str(data.get("version", 0)))
		return false
	if version == 0:
		push_warning("SaveSystem: legacy save without a version key; migrating through from_dict")
	_object_states = (data.get("object_states", {}) as Dictionary).duplicate(true)
	var settings: Dictionary = (data.get("settings", {}) as Dictionary).duplicate(true)
	if not settings.is_empty():
		_cached_settings = settings
	var game_state: Node = _game_state_node()
	if game_state != null:
		var state_data: Dictionary = (data.get("game_state", {}) as Dictionary).duplicate(true)
		if state_data.is_empty():
			# Older/partial save: rebuild the GameState dict from top-level keys.
			state_data["shuttle_systems"] = data.get("shuttle_systems", {})
			state_data["photo_log"] = data.get("photo_log", [])
			state_data["settings"] = settings
		if game_state.has_method("from_dict"):
			game_state.call("from_dict", state_data)
		elif game_state.has_method("apply_settings_dict"):
			game_state.call("apply_settings_dict", settings)
	_apply_mission_progress(data.get("mission_progress", {}))
	return true


func _apply_mission_progress(progress: Variant) -> void:
	if not (progress is Dictionary) or (progress as Dictionary).is_empty():
		return
	var manager: Node = _mission_manager_node()
	if manager == null:
		return
	if manager.has_method("apply_save_data"):
		manager.call("apply_save_data", progress)


func _back_up_corrupt(raw: String) -> void:
	var backup: FileAccess = FileAccess.open(CORRUPT_PATH, FileAccess.WRITE)
	if backup == null:
		push_warning("SaveSystem: could not write corrupt-save backup to %s" % CORRUPT_PATH)
		return
	backup.store_string(raw)
	backup.close()


func delete_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return true
	var err: Error = DirAccess.remove_absolute(SAVE_PATH)
	return err == OK
