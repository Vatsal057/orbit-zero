extends Node
## SaveSystem autoload (Module D). JSON-only save at user://orbit_zero_save.json.
## Contents per CONTRACTS.md: GameState vars, mission progress (via
## MissionManager when present), shuttle system states, secured/stored physics
## object states (registered via register_object_state), settings, photo_log.
## Corrupt files: returns false, never crashes, backs the bad file up to
## user://orbit_zero_save.corrupt.json and leaves GameState untouched.
## Works standalone when GameState / MissionManager are absent (saves what
## it can: object states + locally cached settings).
## M6: the save format stays version 1 (a version-2 file is still
## rejected by the compatibility policy). M6 adds OPTIONAL sections
## that older saves simply lack: "session_state" (player transform /
## velocity / view, held + stored objects, docked + station flags,
## sunrise phase, EVA/airlock/passage/NPC state), "event_state"
## (EventDirector cooldowns), and linear/angular velocity fields on
## object entries. A save without them loads exactly as before:
## the player spawns at the shuttle spawn and session state is
## whatever the fresh scene provides. Nothing in the old format
## was renamed or removed.

const SAVE_PATH: String = "user://orbit_zero_save.json"
const CORRUPT_PATH: String = "user://orbit_zero_save.corrupt.json"
const SAVE_VERSION: int = 1

var _object_states: Dictionary = {}
var _session_state: Dictionary = {}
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
		# M6: drifting objects keep their velocities. Frozen states
		# (held/secured/stored) are recorded at rest; the restore
		# zeroes them again, so a saved velocity can never launch
		# a secured object.
		if node is RigidBody3D:
			var entry: Dictionary = _object_states.get(oid, {})
			entry["linear_velocity"] = _serialise_vec3((node as RigidBody3D).linear_velocity)
			entry["angular_velocity"] = _serialise_vec3((node as RigidBody3D).angular_velocity)
			_object_states[oid] = entry
		count += 1
	return count


static func _serialise_vec3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


static func deserialise_vec3(data: Variant) -> Vector3:
	if not (data is Array) or (data as Array).size() < 3:
		return Vector3.ZERO
	var arr: Array = data as Array
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func get_session_state() -> Dictionary:
	# The session state from the last successful load_game(), for
	# main to apply (player position, docked flags, doors, EVA...).
	# Empty when no save was loaded or the save had no session
	# section (pre-M6 saves).
	return _session_state.duplicate(true)


func collect_session_state() -> Dictionary:
	# M6: gather the live session state that GameState/mission
	# progress do not cover. Every lookup is guarded: with no
	# game scene loaded this returns {} and the save is a
	# GameState-only save, as before. The integrator (main) owns
	# applying this dict; SaveSystem only stores it.
	if not is_inside_tree() or get_tree() == null:
		return {}
	var session: Dictionary = {}
	var players: Array = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return session
	var player: Node = players[0] as Node
	if not (player is Node3D):
		return session
	var player_state: Dictionary = {
		"transform": _serialise_transform((player as Node3D).global_transform),
		"velocity": _serialise_vec3((player as CharacterBody3D).velocity) if player is CharacterBody3D else [0.0, 0.0, 0.0],
	}
	var camera: Node = player.get("camera") as Node
	if camera is Node3D:
		player_state["camera_pitch"] = float((camera as Node3D).rotation.x)
	session["player"] = player_state
	var grab_nodes: Array = get_tree().get_nodes_in_group("grab_system")
	if not grab_nodes.is_empty():
		var grab_node: Node = grab_nodes[0] as Node
		var grab_state: Dictionary = {}
		if grab_node.has_method("get_held_object_id"):
			grab_state["held_object_id"] = String(grab_node.call("get_held_object_id"))
		if grab_node.has_method("get_stored_object_ids"):
			grab_state["stored_object_ids"] = (grab_node.call("get_stored_object_ids") as Array).duplicate()
		session["grab"] = grab_state
	var eva_nodes: Array = get_tree().get_nodes_in_group("eva_controller")
	if not eva_nodes.is_empty() and eva_nodes[0].has_method("get_session_state"):
		session["eva"] = eva_nodes[0].call("get_session_state")
	var airlock_nodes: Array = get_tree().get_nodes_in_group("airlock")
	if not airlock_nodes.is_empty() and airlock_nodes[0].has_method("get_session_state"):
		session["airlock"] = airlock_nodes[0].call("get_session_state")
	var passage_nodes: Array = get_tree().get_nodes_in_group("station_passage")
	if not passage_nodes.is_empty() and passage_nodes[0].has_method("get_door_states"):
		session["passage"] = passage_nodes[0].call("get_door_states")
	var dw_nodes: Array = get_tree().get_nodes_in_group("dynamic_world")
	if not dw_nodes.is_empty() and dw_nodes[0].has_method("get_session_state"):
		session["dynamic_world"] = dw_nodes[0].call("get_session_state")
	var npc_states: Dictionary = {}
	for npc_node in get_tree().get_nodes_in_group("npc"):
		if npc_node.has_method("get_session_state"):
			var npc_state: Variant = npc_node.call("get_session_state")
			if npc_state is Dictionary and not String((npc_state as Dictionary).get("npc_id", "")).is_empty():
				npc_states[String((npc_state as Dictionary)["npc_id"])] = npc_state
	if not npc_states.is_empty():
		session["npcs"] = npc_states
	var main_nodes: Array = get_tree().get_nodes_in_group("orbit_zero_main")
	if not main_nodes.is_empty():
		var main_node: Node = main_nodes[0] as Node
		var docked: Dictionary = (main_node.get("_docked") as Dictionary).duplicate(true) if main_node.get("_docked") is Dictionary else {}
		var latched: Dictionary = (main_node.get("_docked_latched") as Dictionary).duplicate(true) if main_node.get("_docked_latched") is Dictionary else {}
		session["main"] = {
			"on_station": bool(main_node.get("_on_station")),
			"station_visited": bool(main_node.get("_station_visited")),
			"was_in_passage": bool(main_node.get("_was_in_passage")),
			"docked": docked,
			"docked_latched": latched,
			"sunrise_t": float(main_node.get("_sunrise_t")),
			"event_timer": float(main_node.get("_event_timer")),
			"arm_active": bool(main_node.get("_arm_active")),
		}
	return session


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
	# M6: session + event state ride along in the same file.
	_session_state = collect_session_state()
	data["session_state"] = _session_state.duplicate(true)
	data["event_state"] = _collect_event_state()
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
		_session_state = {}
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
	_apply_event_state(data.get("event_state", {}))
	# M6: cached for main to apply (player position, doors, EVA...).
	# A save without the section leaves the cache empty, so a
	# Continue falls back to the shuttle spawn, as before.
	_session_state = (data.get("session_state", {}) as Dictionary).duplicate(true)
	return true


func _collect_event_state() -> Dictionary:
	var director: Node = get_node_or_null("/root/EventDirector")
	if director != null and director.has_method("get_save_state"):
		var saved: Variant = director.call("get_save_state")
		if saved is Dictionary:
			return saved
	return {}


func _apply_event_state(state: Variant) -> void:
	if not (state is Dictionary) or (state as Dictionary).is_empty():
		return
	var director: Node = get_node_or_null("/root/EventDirector")
	if director == null:
		return
	if director.has_method("apply_save_state"):
		director.call("apply_save_state", state)
	if director.has_method("restore_world_effects"):
		director.call("restore_world_effects")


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
	# M6: deleting the file also clears the cached session state,
	# so a later Continue cannot resurrect a deleted session.
	_session_state = {}
	_object_states.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return true
	var err: Error = DirAccess.remove_absolute(SAVE_PATH)
	return err == OK
