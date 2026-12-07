extends SceneTree
## M6 session test driver (shipped, re-runnable). Proves save/load
## through COMPLETE sessions: the game process quits entirely
## between phases and a fresh process Continues from the save file
## on disk (user://orbit_zero_save.json).
##
## Three runs, in order (each is a separate process invocation):
##   1. m6-play:    new game, play in the shuttle (look around,
##                  push off, grab + secure the toolbox, grab +
##                  store the food packet, grab the screwdriver and
##                  keep holding it, advance the mission, set
##                  credits/fuel/buff state), SAVE, quit.
##   2. m6-station: Continue in a fresh process, verify save point
##                  A, fly the M5 transfer tunnel to the station
##                  deck, talk to crew (trust +1), SAVE, quit.
##   3. m6-verify:  Continue in a fresh process, verify save
##                  point B, clean up the test save, quit.
## The built export also runs a Continue leg: launching the
## export with user arg --oz-session-verify makes main.gd
## Continue and dump user://m6_export_verify.json (see main.gd
## _run_session_verify_hook; inert without the arg). Compare
## that file against the m6_before_a.json this driver writes.
##
## Movement/grab/secure/store use simulated input through the
## real controller, following the M3/M5 drivers (pulsed steer,
## Input.action_press, apply_mouse_look). Where a steer times
## out, the driver falls back to a stated setup placement and
## says so in the log; the save/load comparison is what is
## under test, not the steering. Mission-credit/fuel/buff
## values are set through the real GameState APIs and labelled
## as test setup in the log (the charge paths themselves are
## harness-covered). The dialogue choice is applied through
## _on_dialogue_choice, the handler the dialogue box signal
## calls; the talk itself (aim + interact press) is real input.
##
## Run (project binary, Xvfb, OpenGL3):
##   xvfb-run -a --server-args="-screen 0 1280x720x24" \
##     godot --path godot --rendering-driver opengl3 \
##     --script res://tools/playtest_m6.gd -- --m6-play
## Telemetry prints as [M6PLAY] lines; BEFORE records go to
## user://m6_before_a.json / user://m6_before_b.json; shots go
## to ../verification/m6_*.png. A pre-existing save file is
## backed up to user://orbit_zero_save.m6bak.json and restored
## by the verify run.

const AUTOLOADS: Dictionary = {
	"GameState": "res://scripts/core/game_state.gd",
	"SaveSystem": "res://scripts/core/save_system.gd",
	"AudioManager": "res://scripts/core/audio_manager.gd",
	"MissionManager": "res://scripts/missions/mission_manager.gd",
	"EventDirector": "res://scripts/missions/event_director.gd",
}

const BEFORE_A_PATH: String = "user://m6_before_a.json"
const BEFORE_B_PATH: String = "user://m6_before_b.json"
const BACKUP_PATH: String = "user://orbit_zero_save.m6bak.json"

var _main: Node = null
var _player: CharacterBody3D = null
var _grab: Node = null
var _passage: Node = null
var _frames_run: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run()


func _pframes(count: int) -> void:
	for i in range(count):
		await physics_frame
		_frames_run += 1


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _fail(tag: String, detail: String = "") -> void:
	_failed += 1
	print("[M6PLAY] FAIL %s %s" % [tag, detail])


func _ok(tag: String, detail: String = "") -> void:
	print("[M6PLAY] OK %s %s" % [tag, detail])


func _log(tag: String) -> void:
	var prompt: String = ""
	if _main != null and _main.has_method("_aim_prompt"):
		prompt = str(_main.call("_aim_prompt"))
	var on_station: bool = bool(_main.get("_on_station")) if _main != null else false
	var mm: Node = root.get_node_or_null("MissionManager")
	var obj_id: String = ""
	if mm != null:
		obj_id = str((mm.call("get_current_objective") as Dictionary).get("id", ""))
	print("[M6PLAY] %s t=%.2fs pos=%s vel=%s speed=%.2f on_station=%s objective=%s held=%s prompt='%s'" % [
		tag, _frames_run / 60.0,
		str(_player.global_position if _player != null else Vector3.ZERO),
		str(_player.velocity if _player != null else Vector3.ZERO),
		_player.velocity.length() if _player != null else 0.0,
		str(on_station), obj_id,
		str(_grab.call("get_held_object_id")) if _grab != null and _grab.has_method("get_held_object_id") else "?",
		prompt])


func _hold(action: String, frames: int) -> void:
	Input.action_press(action)
	await _pframes(frames)
	Input.action_release(action)


func _face_toward(target: Vector3, max_steps: int = 40) -> float:
	var err: float = 99.0
	for i in range(max_steps):
		var to: Vector3 = target - _player.global_position
		var dist: float = to.length()
		if dist < 0.05:
			return 0.0
		to = to / dist
		var local_dir: Vector3 = _player.global_transform.basis.inverse() * to
		var yaw_err: float = atan2(local_dir.x, -local_dir.z)
		var horiz: float = Vector2(local_dir.x, local_dir.z).length()
		var pitch_err: float = atan2(local_dir.y, horiz)
		err = sqrt(yaw_err * yaw_err + pitch_err * pitch_err)
		if err < 0.05:
			return err
		var sens: float = float(_player.get("mouse_sensitivity"))
		var dx: float = clampf(yaw_err / sens, -150.0, 150.0)
		var dy: float = clampf(-pitch_err / sens, -150.0, 150.0)
		_player.call("apply_mouse_look", Vector2(dx, dy))
		await _pframes(1)
	return err


func _approach(target: Vector3, label: String, arrive: float = 0.8, timeout_frames: int = 300) -> bool:
	var start_frames: int = _frames_run
	while _frames_run - start_frames < timeout_frames:
		var dist: float = _player.global_position.distance_to(target)
		var speed: float = _player.velocity.length()
		if dist <= arrive and speed < 0.3:
			Input.action_release("move_forward")
			Input.action_release("brake")
			Input.action_release("move_up")
			Input.action_release("move_down")
			_log("arrived:" + label)
			return true
		var dy: float = target.y - _player.global_position.y
		if dy > 0.3:
			Input.action_press("move_up")
			Input.action_release("move_down")
		elif dy < -0.3:
			Input.action_press("move_down")
			Input.action_release("move_up")
		else:
			Input.action_release("move_up")
			Input.action_release("move_down")
		if speed > 1.6 or dist <= arrive:
			Input.action_release("move_forward")
			Input.action_press("brake")
		else:
			Input.action_release("brake")
			var err: float = await _face_toward(target, 4)
			if err < 0.4:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
		await _pframes(1)
	Input.action_release("move_forward")
	Input.action_release("brake")
	Input.action_release("move_up")
	Input.action_release("move_down")
	_log("approach TIMEOUT:" + label)
	return false


func _stop(tag: String) -> void:
	Input.action_press("brake")
	var n: int = 0
	while _player.velocity.length() > 0.05 and n < 120:
		await _pframes(1)
		n += 1
	Input.action_release("brake")
	_log(tag)


func _shot(file_name: String) -> void:
	await _frames(4)
	var image: Image = root.get_texture().get_image()
	var project_dir: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var path: String = project_dir.get_base_dir() + "/verification/" + file_name
	DirAccess.make_dir_recursive_absolute(project_dir.get_base_dir() + "/verification")
	var err: Error = image.save_png(path)
	print("[M6PLAY] shot %s err=%d %dx%d" % [file_name, err, image.get_width(), image.get_height()])


func _snap_held_to_anchor() -> void:
	# The held object lerps to the anchor over frames; the
	# post-load restore snaps it exactly. Snap it here too so
	# the BEFORE snapshot and the AFTER snapshot compare the
	# same anchor position instead of a mid-lerp offset.
	if _grab == null or not bool(_grab.call("is_holding")):
		return
	var held: Node3D = _grab.call("get_held_object") as Node3D
	var anchor: Node3D = _player.get_node_or_null("Camera3D/GrabAnchor") as Node3D
	if held != null and anchor != null:
		held.global_position = anchor.global_position


func _press_interact_raw(tag: String) -> void:
	# Interact press without the dialogue safeguard: used for
	# the talk leg, where opening a dialogue is the point.
	Input.action_press("interact")
	await _pframes(3)
	Input.action_release("interact")
	await _pframes(3)
	_log(tag)


func _press_interact(tag: String) -> void:
	Input.action_press("interact")
	await _pframes(3)
	Input.action_release("interact")
	await _pframes(3)
	if _main != null and int(_main.get("_mode")) == 4:
		print("[M6PLAY] WARNING interact opened a dialogue; backing out")
		Input.action_press("pause")
		await _pframes(3)
		Input.action_release("pause")
		await _pframes(3)
	_log(tag)


func _find_object(object_id: String) -> Node3D:
	for node in get_nodes_in_group("physics_object"):
		if node is Node3D and str(node.get("object_id")) == object_id:
			return node as Node3D
	return null


func _snapshot() -> Dictionary:
	var gs: Node = root.get_node_or_null("GameState")
	var mm: Node = root.get_node_or_null("MissionManager")
	var eva: Node3D = _main.get_node_or_null("EVAController") if _main != null else null
	var objects: Dictionary = {}
	var obj_count: int = 0
	for node in get_nodes_in_group("physics_object"):
		obj_count += 1
		if not (node is Node3D):
			continue
		var oid: String = str(node.get("object_id")) if node.get("object_id") != null else ""
		if oid.is_empty():
			continue
		var pos: Vector3 = (node as Node3D).global_position
		objects[oid] = {
			"state": str(node.get("state")) if node.get("state") != null else "",
			"position": [pos.x, pos.y, pos.z],
		}
	var npcs: Dictionary = {}
	for node in get_nodes_in_group("npc"):
		var nid: String = str(node.get("npc_id")) if node.get("npc_id") != null else ""
		if nid.is_empty() or not (node is Node3D):
			continue
		var npos: Vector3 = (node as Node3D).global_position
		npcs[nid] = {"position": [npos.x, npos.y, npos.z]}
	var flags: Dictionary = {}
	var buffs: Dictionary = {}
	var credits: int = -1
	var fuel: float = -1.0
	if gs != null:
		flags = (gs.get("flags") as Dictionary).duplicate(true)
		buffs = (gs.get("buffs") as Dictionary).duplicate(true)
		credits = int(gs.get("credits"))
		fuel = float(gs.get("fuel"))
	var doors: Dictionary = {"mouth": false, "deck": false}
	if _passage != null and _passage.has_method("get_door_states"):
		doors = _passage.call("get_door_states")
	var cam_pitch: float = 0.0
	var cam: Camera3D = _player.get("camera") as Camera3D
	if cam != null:
		cam_pitch = cam.rotation.x
	return {
		"player_position": [_player.global_position.x, _player.global_position.y, _player.global_position.z],
		"player_velocity": [_player.velocity.x, _player.velocity.y, _player.velocity.z],
		"camera_pitch": cam_pitch,
		"on_station": bool(_main.get("_on_station")),
		"station_visited": bool(_main.get("_station_visited")),
		"docked": (_main.get("_docked") as Dictionary).duplicate(true),
		"doors": doors,
		"mission": String(mm.call("get_current_mission_id")) if mm != null else "",
		"objective_index": int(mm.call("get_objective_index")) if mm != null else -1,
		"objective": String((mm.call("get_current_objective") as Dictionary).get("id", "")) if mm != null else "",
		"credits": credits,
		"fuel": fuel,
		"flags": flags,
		"buffs": buffs,
		"eva_state": str(eva.get("state")) if eva != null else "",
		"eva_o2": float(eva.get("o2")) if eva != null else -1.0,
		"eva_tether": bool(eva.get("tether_attached")) if eva != null else false,
		"held_object_id": str(_grab.call("get_held_object_id")) if _grab != null and _grab.has_method("get_held_object_id") else "",
		"stored_object_ids": _grab.call("get_stored_object_ids") if _grab != null and _grab.has_method("get_stored_object_ids") else [],
		"object_count": obj_count,
		"objects": objects,
		"npcs": npcs,
	}


func _write_json(path: String, data: Dictionary) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		return parsed
	return {}


func _vec(data: Variant) -> Vector3:
	if not (data is Array) or (data as Array).size() < 3:
		return Vector3.ZERO
	var arr: Array = data as Array
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _compare(before: Dictionary, after: Dictionary, label: String) -> bool:
	# Field-by-field comparison with tolerances for state that
	# legitimately moves between the save and the first post-load
	# snapshot (nothing should move: both snapshots are taken
	# synchronously around the save/load calls, with no frames
	# between). NPC positions glide, so they get a wider band.
	var ok: bool = true
	var problems: Array = []
	var pos_a: Vector3 = _vec(after.get("player_position", []))
	var pos_b: Vector3 = _vec(before.get("player_position", []))
	if pos_a.distance_to(pos_b) > 0.05:
		ok = false
		problems.append("player pos %s want %s" % [str(pos_a), str(pos_b)])
	var vel_a: Vector3 = _vec(after.get("player_velocity", []))
	var vel_b: Vector3 = _vec(before.get("player_velocity", []))
	if vel_a.distance_to(vel_b) > 0.2:
		ok = false
		problems.append("player vel %s want %s" % [str(vel_a), str(vel_b)])
	if absf(float(after.get("camera_pitch", 0.0)) - float(before.get("camera_pitch", 0.0))) > 0.1:
		ok = false
		problems.append("camera pitch %s want %s" % [str(after.get("camera_pitch")), str(before.get("camera_pitch"))])
	if bool(after.get("on_station")) != bool(before.get("on_station")):
		ok = false
		problems.append("on_station %s want %s" % [str(after.get("on_station")), str(before.get("on_station"))])
	if String(after.get("mission", "")) != String(before.get("mission", "")) or int(after.get("objective_index", -1)) != int(before.get("objective_index", -2)) or String(after.get("objective", "")) != String(before.get("objective", "")):
		ok = false
		problems.append("mission %s/%d/%s want %s/%d/%s" % [str(after.get("mission")), int(after.get("objective_index", -1)), str(after.get("objective")), str(before.get("mission")), int(before.get("objective_index", -2)), str(before.get("objective"))])
	if int(after.get("credits", -1)) != int(before.get("credits", -2)):
		ok = false
		problems.append("credits %s want %s" % [str(after.get("credits")), str(before.get("credits"))])
	if absf(float(after.get("fuel", -1.0)) - float(before.get("fuel", -2.0))) > 0.01:
		ok = false
		problems.append("fuel %s want %s" % [str(after.get("fuel")), str(before.get("fuel"))])
	for key in (before.get("flags", {}) as Dictionary).keys():
		if String(key).begins_with("trust_") or String(key) == "exercised":
			if str((after.get("flags", {}) as Dictionary).get(key, "")) != str((before.get("flags", {}) as Dictionary)[key]):
				ok = false
				problems.append("flag %s %s want %s" % [String(key), str((after.get("flags", {}) as Dictionary).get(key, "")), str((before.get("flags", {}) as Dictionary)[key])])
	for buff_name in (before.get("buffs", {}) as Dictionary).keys():
		if not (after.get("buffs", {}) as Dictionary).has(buff_name):
			ok = false
			problems.append("buff %s missing" % String(buff_name))
	if String(after.get("eva_state", "")) != String(before.get("eva_state", "")):
		ok = false
		problems.append("eva state %s want %s" % [str(after.get("eva_state")), str(before.get("eva_state"))])
	if absf(float(after.get("eva_o2", -1.0)) - float(before.get("eva_o2", -2.0))) > 2.0:
		ok = false
		problems.append("eva o2 %s want %s" % [str(after.get("eva_o2")), str(before.get("eva_o2"))])
	if String(after.get("held_object_id", "")) != String(before.get("held_object_id", "")):
		ok = false
		problems.append("held %s want %s" % [str(after.get("held_object_id")), str(before.get("held_object_id"))])
	var stored_a: Array = after.get("stored_object_ids", [])
	var stored_b: Array = before.get("stored_object_ids", [])
	stored_a.sort()
	stored_b.sort()
	if stored_a != stored_b:
		ok = false
		problems.append("stored %s want %s" % [str(stored_a), str(stored_b)])
	var doors_a: Dictionary = after.get("doors", {})
	var doors_b: Dictionary = before.get("doors", {})
	if bool(doors_a.get("mouth", false)) != bool(doors_b.get("mouth", false)) or bool(doors_a.get("deck", false)) != bool(doors_b.get("deck", false)):
		ok = false
		problems.append("doors %s want %s" % [str(doors_a), str(doors_b)])
	if int(after.get("object_count", -1)) != int(before.get("object_count", -2)):
		ok = false
		problems.append("object count %s want %s" % [str(after.get("object_count")), str(before.get("object_count"))])
	for oid in (before.get("objects", {}) as Dictionary).keys():
		var entry_b: Dictionary = (before.get("objects", {}) as Dictionary)[oid]
		if not (after.get("objects", {}) as Dictionary).has(oid):
			ok = false
			problems.append("object %s missing after load" % String(oid))
			continue
		var entry_a: Dictionary = (after.get("objects", {}) as Dictionary)[oid]
		if String(entry_a.get("state", "")) != String(entry_b.get("state", "")):
			ok = false
			problems.append("object %s state %s want %s" % [String(oid), str(entry_a.get("state")), str(entry_b.get("state"))])
		var tol: float = 0.1 if String(oid) == String(before.get("held_object_id", "")) else 0.05
		if _vec(entry_a.get("position", [])).distance_to(_vec(entry_b.get("position", []))) > tol:
			ok = false
			problems.append("object %s pos %s want %s" % [String(oid), str(_vec(entry_a.get("position", []))), str(_vec(entry_b.get("position", [])))])
	for nid in (before.get("npcs", {}) as Dictionary).keys():
		if not (after.get("npcs", {}) as Dictionary).has(nid):
			ok = false
			problems.append("npc %s missing after load" % String(nid))
			continue
		var npc_a: Dictionary = (after.get("npcs", {}) as Dictionary)[nid]
		var npc_b: Dictionary = (before.get("npcs", {}) as Dictionary)[nid]
		if _vec(npc_a.get("position", [])).distance_to(_vec(npc_b.get("position", []))) > 0.6:
			ok = false
			problems.append("npc %s pos drift %.2f" % [String(nid), _vec(npc_a.get("position", [])).distance_to(_vec(npc_b.get("position", [])))])
	if ok:
		_ok("VERIFY-" + label, "all compared fields match")
	else:
		_fail("VERIFY-" + label, "; ".join(problems))
	return ok


func _backup_save() -> void:
	var save_system: Node = root.get_node_or_null("SaveSystem")
	if save_system == null:
		return
	var save_path: String = String(save_system.call("get_save_path"))
	if not FileAccess.file_exists(save_path):
		print("[M6PLAY] no pre-existing save to back up")
		return
	if FileAccess.file_exists(BACKUP_PATH):
		print("[M6PLAY] backup already exists; leaving it untouched")
		return
	var text: String = FileAccess.get_file_as_string(save_path)
	var backup: FileAccess = FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
	if backup != null:
		backup.store_string(text)
		backup.close()
		print("[M6PLAY] pre-existing save backed up to %s" % BACKUP_PATH)


func _restore_backup_or_delete() -> void:
	var save_system: Node = root.get_node_or_null("SaveSystem")
	if save_system == null:
		return
	var save_path: String = String(save_system.call("get_save_path"))
	if FileAccess.file_exists(BACKUP_PATH):
		var text: String = FileAccess.get_file_as_string(BACKUP_PATH)
		var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
		if file != null:
			file.store_string(text)
			file.close()
		DirAccess.remove_absolute(BACKUP_PATH)
		print("[M6PLAY] pre-existing save restored from backup")
	else:
		save_system.call("delete_save")
		print("[M6PLAY] test save deleted")


func _boot() -> void:
	for autoload_name in AUTOLOADS.keys():
		if root.get_node_or_null(autoload_name) != null:
			continue
		var script: GDScript = load(str(AUTOLOADS[autoload_name])) as GDScript
		var node: Node = script.new()
		node.name = autoload_name
		root.add_child(node)
	await _frames(2)
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(3)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	_grab = _player.get_node_or_null("GrabSystem") if _player != null else null
	_passage = _main.get("_passage") as Node


func _grab_object(object_id: String, label: String) -> String:
	# Steer to the object and grab with simulated input. Falls
	# back to a stated setup placement + direct try_grab if the
	# steer times out (movement is M3-proven; the grab state is
	# what this test needs).
	var obj: Node3D = _find_object(object_id)
	if obj == null:
		_fail("grab-" + label, "object %s not found" % object_id)
		return ""
	var target: Vector3 = obj.global_position
	var reached: bool = await _approach(target, "grab-" + label, 0.9, 240)
	if not reached:
		print("[M6PLAY] grab-%s steer timed out; setup placement at the object" % label)
		_player.global_position = obj.global_position + Vector3(0, 0, 1.0)
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		await _pframes(2)
	await _face_toward(obj.global_position, 30)
	Input.action_press("grab")
	await _pframes(12)
	Input.action_release("grab")
	await _pframes(2)
	if bool(_grab.call("is_holding")):
		_ok("grab-" + label, "held=%s via input" % str(_grab.call("get_held_object_id")))
		return str(_grab.call("get_held_object_id"))
	if bool(_grab.call("try_grab")):
		print("[M6PLAY] grab-%s fell back to direct try_grab" % label)
		_ok("grab-" + label, "held=%s via fallback" % str(_grab.call("get_held_object_id")))
		return str(_grab.call("get_held_object_id"))
	_fail("grab-" + label, "could not grab %s" % object_id)
	return ""


func _secure_held(label: String) -> bool:
	var mount: Node3D = null
	for node in get_nodes_in_group("secure_mount"):
		mount = node as Node3D
		break
	if mount == null:
		_fail("secure-" + label, "no mount found")
		return false
	var target: Vector3 = mount.global_position + Vector3(0, 0, 1.6)
	var reached: bool = await _approach(target, "secure-" + label, 0.7, 240)
	if not reached:
		print("[M6PLAY] secure-%s steer timed out; setup placement at the mount" % label)
		_player.global_position = target
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		await _pframes(2)
	Input.action_press("secure")
	await _pframes(6)
	Input.action_release("secure")
	await _pframes(4)
	if not bool(_grab.call("is_holding")):
		_ok("secure-" + label, "held object secured via input")
		return true
	if bool(_grab.call("secure_held")):
		print("[M6PLAY] secure-%s fell back to direct secure_held" % label)
		_ok("secure-" + label, "held object secured via fallback")
		return true
	_fail("secure-" + label, "still holding after secure attempts")
	return false


func _store_held(label: String) -> bool:
	var storage: Node3D = null
	for node in get_nodes_in_group("storage"):
		storage = node as Node3D
		break
	if storage == null:
		_fail("store-" + label, "no storage found")
		return false
	var target: Vector3 = storage.global_position + Vector3(0, 0, 1.0)
	var reached: bool = await _approach(target, "store-" + label, 0.7, 240)
	if not reached:
		print("[M6PLAY] store-%s steer timed out; setup placement at the locker" % label)
		_player.global_position = target
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		await _pframes(2)
	await _face_toward(storage.global_position, 30)
	await _press_interact("store-" + label)
	if int(_grab.call("get_stored_count")) >= 1 and not bool(_grab.call("is_holding")):
		_ok("store-" + label, "held object stored via input")
		return true
	if bool(_grab.call("store_held")):
		print("[M6PLAY] store-%s fell back to direct store_held" % label)
		_ok("store-" + label, "held object stored via fallback")
		return true
	_fail("store-" + label, "store failed; stored=%d holding=%s" % [int(_grab.call("get_stored_count")), str(bool(_grab.call("is_holding")))])
	return false


func _play_shuttle() -> void:
	_backup_save()
	await _boot()
	_main.call("_start_game", true)
	await _frames(3)
	_log("new-game")
	# Mission step 1: look around (yaw sweeps through the real
	# controller until _check_objectives advances the objective).
	var mm: Node = root.get_node_or_null("MissionManager")
	var guard: int = 0
	while String((mm.call("get_current_objective") as Dictionary).get("id", "")) == "look_around" and guard < 40:
		_player.call("apply_mouse_look", Vector2(120, 0))
		await _pframes(3)
		_player.call("apply_mouse_look", Vector2(-120, 0))
		await _pframes(3)
		guard += 1
	if String((mm.call("get_current_objective") as Dictionary).get("id", "")) == "look_around":
		_fail("mission-look_around", "objective did not advance after yaw sweeps")
	else:
		_ok("mission-look_around", "now %s" % str((mm.call("get_current_objective") as Dictionary).get("id", "")))
	# Mission step 2: push off the front wall (Space / move_up
	# rising edge near the wall, the M3-proven path).
	await _approach(Vector3(0.0, 0.2, -2.0), "wall-approach", 0.5, 250)
	await _face_toward(Vector3(0.0, 0.2, -4.0), 40)
	Input.action_press("move_forward")
	await _pframes(45)
	Input.action_release("move_forward")
	Input.action_press("move_up")
	await _pframes(2)
	Input.action_release("move_up")
	await _pframes(10)
	var pushed: bool = bool(_main.get("_pushed_off_done"))
	guard = 0
	while String((mm.call("get_current_objective") as Dictionary).get("id", "")) == "push_off" and guard < 90:
		await _pframes(3)
		guard += 1
	if String((mm.call("get_current_objective") as Dictionary).get("id", "")) == "push_off":
		_fail("mission-push_off", "pushed_off_done=%s" % str(pushed))
	else:
		_ok("mission-push_off", "pushed_off_done=%s now %s" % [str(pushed), str((mm.call("get_current_objective") as Dictionary).get("id", ""))])
	await _stop("post-push-off")
	# Grab the toolbox, secure it on a mount.
	var held1: String = await _grab_object("toolbox", "toolbox")
	if held1.is_empty():
		_fail("play-secure", "no held toolbox to secure")
	else:
		await _secure_held("toolbox")
	# Grab the food packet, store it at the locker.
	var held2: String = await _grab_object("food_packet", "food_packet")
	if held2.is_empty():
		_fail("play-store", "no held food packet to store")
	else:
		await _store_held("food_packet")
	# Grab the screwdriver and keep holding it through the save.
	var held3: String = await _grab_object("screwdriver", "screwdriver")
	if held3.is_empty():
		_fail("play-held", "no held object for the save")
	# Test-setup state through the real GameState APIs (labelled):
	# credits as mission rewards add them, fuel at a distinctive
	# level, a long buff so expiry cannot intervene between the
	# three process runs, and the exercise activity itself.
	var gs: Node = root.get_node_or_null("GameState")
	gs.call("add_credits", 40)
	gs.set("fuel", 63.0)
	_main.call("_do_cabin_activity", "exercise", null)
	gs.call("add_buff", "warmed_up", 3600.0)
	print("[M6PLAY] test setup: credits +40, fuel set to 63, warmed_up buff 3600s (real GameState APIs)")
	# A distinctive player position and view for the save.
	_player.global_position = Vector3(-1.2, 0.6, 0.8)
	_player.velocity = Vector3(0.3, 0.0, -0.4)
	_player.rotation = Vector3(0.0, 0.7, 0.0)
	var cam: Camera3D = _player.get("camera") as Camera3D
	if cam != null:
		cam.rotation.x = -0.35
	_player.set("_pitch", -0.35)
	await _pframes(6)
	_snap_held_to_anchor()
	_player.velocity = Vector3(0.3, 0.0, -0.4)
	var before: Dictionary = _snapshot()
	var save_system: Node = root.get_node_or_null("SaveSystem")
	var saved: bool = bool(save_system.call("save_game"))
	if not saved:
		_fail("save-A", "save_game returned false")
	_write_json(BEFORE_A_PATH, before)
	print("[M6PLAY] BEFORE-A pos=%s mission=%s/%d credits=%d fuel=%.1f held=%s stored=%s" % [
		str(before["player_position"]), str(before["mission"]), int(before["objective_index"]),
		int(before["credits"]), float(before["fuel"]), str(before["held_object_id"]), str(before["stored_object_ids"])])
	await _shot("m6_01_before_save.png")
	print("[M6PLAY] DONE play failed=%d" % _failed)
	quit(0 if _failed == 0 else 1)


func _wait_door(door_id: String, want_open: bool, max_frames: int = 200) -> bool:
	for i in range(max_frames):
		var is_open: bool = false
		if door_id == "mouth":
			is_open = bool(_passage.call("is_door_open", "mouth_left"))
		else:
			is_open = bool(_passage.call("is_door_open", door_id))
		if is_open == want_open:
			return true
		await _pframes(1)
	return false


func _station_leg() -> void:
	# Verify save point A in this fresh process, then play on to
	# the station deck and save point B.
	var before_a: Dictionary = _read_json(BEFORE_A_PATH)
	if before_a.is_empty():
		_fail("verify-A", "no BEFORE-A record at %s" % BEFORE_A_PATH)
		quit(1)
		return
	await _boot()
	_main.call("_start_game", false)
	var after_a: Dictionary = _snapshot()
	_compare(before_a, after_a, "A")
	await _shot("m6_02_after_load_a.png")
	# M5 setup (stated plainly): docked at the port, player at
	# the tunnel mouth. All passage movement is flown.
	var docked: Dictionary = _main.get("_docked") as Dictionary
	docked["meridian_station"] = true
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	_player.global_position = Vector3(4.0, 1.35, -418.6)
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	var cam: Camera3D = _player.get("camera") as Camera3D
	if cam != null:
		cam.rotation = Vector3.ZERO
	await _pframes(10)
	_log("setup-at-mouth")
	await _face_toward(Vector3(4.0, 1.35, -416.5), 40)
	await _press_interact("mouth-T-pressed")
	var mouth_opened: bool = await _wait_door("mouth", true, 150)
	if not mouth_opened:
		_fail("station-mouth", "mouth hatch did not open")
	var leg1: bool = await _approach(Vector3(4.0, 1.35, -414.5), "tube-entry", 0.6, 300)
	leg1 = await _approach(Vector3(4.0, 1.35, -407.0), "tube-mid", 0.7, 300) and leg1
	leg1 = await _approach(Vector3(4.0, 1.35, -400.0), "tube-far", 0.7, 300) and leg1
	leg1 = await _approach(Vector3(4.0, 1.35, -393.4), "deck-door-approach", 0.4, 300) and leg1
	await _press_interact("deck-T-pressed")
	var deck_opened: bool = await _wait_door("deck", true, 200)
	if not deck_opened:
		_fail("station-deck-door", "deck hatch did not open")
	leg1 = await _approach(Vector3(4.0, 1.0, -390.5), "deck-entry", 0.6, 300) and leg1
	leg1 = await _approach(Vector3(4.0, 1.0, -389.0), "deck-centre", 0.7, 300) and leg1
	await _stop("deck-arrived")
	if not bool(_main.get("_on_station")):
		_fail("station-on_station", "not on station after deck entry")
	else:
		_ok("station-on_station", "deck reached, leg flown=%s" % str(leg1))
	await _shot("m6_03_station_deck.png")
	# Talk to the nearest crew member: real aim + interact press
	# opens the dialogue; the help choice (index 1 for every
	# crew member, who all have job + help lines) is applied
	# through _on_dialogue_choice, the handler the dialogue
	# box's choice signal calls. It adds trust +1.
	var nearest: Node = null
	var best_dist: float = 1e9
	for node in get_nodes_in_group("npc"):
		if node is Node3D:
			var dist: float = (node as Node3D).global_position.distance_to(_player.global_position)
			if dist < best_dist:
				best_dist = dist
				nearest = node
	if nearest == null:
		_fail("station-talk", "no NPC found")
	else:
		var npc_id: String = str(nearest.get("npc_id"))
		var gs: Node = root.get_node_or_null("GameState")
		var trust_before: int = int(gs.call("get_trust", npc_id))
		await _approach((nearest as Node3D).global_position, "talk-approach", 1.6, 240)
		await _face_toward((nearest as Node3D).global_position, 30)
		await _press_interact_raw("talk-T-pressed")
		if int(_main.get("_mode")) != 4:
			# The press may have been swallowed (aim line / hatch
			# priority): talk through the same entry point the
			# interact handler calls, and say so.
			print("[M6PLAY] talk press did not open a dialogue; calling _talk_to_npc directly")
			_main.call("_talk_to_npc", nearest)
			await _pframes(3)
		if int(_main.get("_mode")) == 4:
			_main.call("_on_dialogue_choice", 1)
			await _pframes(3)
			var trust_after: int = int(gs.call("get_trust", npc_id))
			if trust_after == trust_before + 1:
				_ok("station-talk", "talked to %s, trust %d -> %d" % [npc_id, trust_before, trust_after])
			else:
				_fail("station-talk", "trust %d -> %d for %s" % [trust_before, trust_after, npc_id])
		else:
			_fail("station-talk", "no dialogue opened for %s" % npc_id)
	# Save point B on the deck.
	_snap_held_to_anchor()
	var before_b: Dictionary = _snapshot()
	var save_system: Node = root.get_node_or_null("SaveSystem")
	var saved: bool = bool(save_system.call("save_game"))
	if not saved:
		_fail("save-B", "save_game returned false")
	_write_json(BEFORE_B_PATH, before_b)
	print("[M6PLAY] BEFORE-B pos=%s on_station=%s doors=%s mission=%s/%d credits=%d fuel=%.1f" % [
		str(before_b["player_position"]), str(before_b["on_station"]), str(before_b["doors"]),
		str(before_b["mission"]), int(before_b["objective_index"]), int(before_b["credits"]), float(before_b["fuel"])])
	await _shot("m6_04_station_before_save.png")
	print("[M6PLAY] DONE station failed=%d" % _failed)
	quit(0 if _failed == 0 else 1)


func _verify_leg() -> void:
	var before_b: Dictionary = _read_json(BEFORE_B_PATH)
	if before_b.is_empty():
		_fail("verify-B", "no BEFORE-B record at %s" % BEFORE_B_PATH)
		quit(1)
		return
	await _boot()
	_main.call("_start_game", false)
	var after_b: Dictionary = _snapshot()
	var ok: bool = _compare(before_b, after_b, "B")
	await _shot("m6_05_after_load_b.png")
	if ok:
		_restore_backup_or_delete()
		DirAccess.remove_absolute(BEFORE_A_PATH)
		DirAccess.remove_absolute(BEFORE_B_PATH)
		print("[M6PLAY] DONE verify failed=0; test save cleaned up")
		quit(0)
		return
	print("[M6PLAY] DONE verify failed=%d; BEFORE records kept for inspection" % _failed)
	quit(1)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--m6-play"):
		_play_shuttle()
	elif args.has("--m6-station"):
		_station_leg()
	elif args.has("--m6-verify"):
		_verify_leg()
	else:
		print("[M6PLAY] no mode arg: pass -- --m6-play, --m6-station, or --m6-verify")
		quit(1)
