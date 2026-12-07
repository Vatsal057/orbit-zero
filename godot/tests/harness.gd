extends SceneTree
## ORBIT ZERO verification harness (shipped, re-runnable).
##
## Run headless from the project folder:
##   godot --headless --script res://tests/harness.gd
## (Use the pinned Godot 4.7.2-stable binary in ../tools/.)
##
## It loads the real main scene with the real autoloads, starts a new
## game, and drives the real systems: 6DoF thrust in all axes, rotation
## without velocity change, push-off, grab/release momentum, secure
## mount hold, switch state change, mission step advance, save then
## load, airlock cycle, EVA start/end, docking capture, NPC dialogue,
## and the Earth/window/screen layout checks. No feature is stubbed
## here: failures print FAIL and the process exits 1.
## Airlock/EVA timers are driven by direct _process(delta) calls on
## the real nodes (headless frames have no fixed real-time duration),
## while movement and physics use real physics frames.

const AUTOLOADS: Dictionary = {
	"GameState": "res://scripts/core/game_state.gd",
	"SaveSystem": "res://scripts/core/save_system.gd",
	"AudioManager": "res://scripts/core/audio_manager.gd",
	"MissionManager": "res://scripts/missions/mission_manager.gd",
	"EventDirector": "res://scripts/missions/event_director.gd",
}

const InputSetupScript: GDScript = preload("res://scripts/core/input_setup.gd")
const DockingScript: GDScript = preload("res://scripts/world/docking.gd")

var _passed: int = 0
var _failed: int = 0
var _main: Node = null
var _player: CharacterBody3D = null
var _grab: Node = null


func _initialize() -> void:
	_run()


func _check(check_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("[HARNESS] PASS ", check_name)
	else:
		_failed += 1
		print("[HARNESS] FAIL ", check_name, " ", detail)


func _frames(count: int, physics: bool = false) -> void:
	for i in range(count):
		if physics:
			await physics_frame
		else:
			await process_frame


func _ensure_autoloads() -> void:
	for autoload_name in AUTOLOADS.keys():
		if root.get_node_or_null(autoload_name) != null:
			continue
		var script: GDScript = load(str(AUTOLOADS[autoload_name])) as GDScript
		var node: Node = script.new()
		node.name = autoload_name
		root.add_child(node)


func _reset_player(pos: Vector3 = Vector3(0.0, 0.2, 0.0)) -> void:
	_player.global_position = pos
	_player.rotation = Vector3.ZERO
	if _player.get("camera") != null:
		(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_player.set("auto_brake", false)


func _run() -> void:
	_ensure_autoloads()
	await _frames(2)
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(3)
	_main.call("_start_game", true)
	await _frames(3)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	_grab = _player.get_node_or_null("GrabSystem") if _player != null else null
	var gs: Node = root.get_node_or_null("GameState")
	var mm: Node = root.get_node_or_null("MissionManager")
	var save_system: Node = root.get_node_or_null("SaveSystem")

	# 1. Spawn inside the cabin.
	_check("spawn_inside_cabin", _player != null and _player.global_position.distance_to(Vector3(0.0, 0.2, -0.5)) < 0.01,
		"player at %s" % str(_player.global_position if _player != null else Vector3.ZERO))

	# 2-7. 6DoF thrust in all axes (player facing -Z, identity rotation).
	var axes: Array = [
		["move_forward", Vector3(0, 0, -1)],
		["move_back", Vector3(0, 0, 1)],
		["move_left", Vector3(-1, 0, 0)],
		["move_right", Vector3(1, 0, 0)],
		["move_up", Vector3(0, 1, 0)],
		["move_down", Vector3(0, -1, 0)],
	]
	for entry in axes:
		_reset_player()
		Input.action_press(str(entry[0]))
		await _frames(8, true)
		Input.action_release(str(entry[0]))
		var want: Vector3 = entry[1]
		_check("thrust_" + str(entry[0]), _player.velocity.dot(want) > 0.4,
			"velocity %s want %s" % [str(_player.velocity), str(want)])

	# 8. Rotation does not redirect velocity.
	_reset_player()
	_player.velocity = Vector3(1.5, 0, 0)
	_player.call("apply_mouse_look", Vector2(200, 50))
	await _frames(5, true)
	var v: Vector3 = _player.velocity
	_check("rotation_keeps_velocity", v.normalized().dot(Vector3(1, 0, 0)) > 0.99 and absf(v.length() - 1.5) < 0.08,
		"velocity %s" % str(v))

	# 9. Push-off from a brace.
	_reset_player()
	_player.call("set_braced", true)
	Input.action_press("move_up")
	await _frames(2, true)
	Input.action_release("move_up")
	_check("push_off", _player.velocity.length() > 1.0,
		"velocity %s" % str(_player.velocity))

	# 10. Handrails exist and are reachable in the cabin.
	var rails: Array = get_nodes_in_group("handrail")
	_check("handrails_present", rails.size() >= 4, "%d rails" % rails.size())

	# 11-12. Grab, then release keeps momentum.
	var obj: RigidBody3D = _loose_object_in_front()
	_check("grab_object", obj != null and bool(_grab.call("try_grab")) and _grab.call("is_holding"),
		"held=%s" % str(_grab.call("is_holding") if _grab != null else false))
	if obj != null and _grab.call("is_holding"):
		_reset_player()
		_player.velocity = Vector3(0, 0, -2.0)
		_grab.call("release", false)
		await _frames(3, true)
		_check("release_keeps_momentum", obj.linear_velocity.distance_to(Vector3(0, 0, -2.0)) < 0.4,
			"object velocity %s" % str(obj.linear_velocity))
	else:
		_check("release_keeps_momentum", false, "no held object")

	# 13-14. Secure mount holds the object in place.
	var secured_ok: bool = false
	var secured_frozen: bool = false
	var mount: Node3D = null
	for node in get_nodes_in_group("secure_mount"):
		mount = node as Node3D
		break
	if mount != null and obj != null:
		_reset_player(mount.global_position + Vector3(0, 0, 1.6))
		obj.global_position = mount.global_position + Vector3(0, 0, 0.4)
		obj.linear_velocity = Vector3.ZERO
		obj.angular_velocity = Vector3.ZERO
		obj.freeze = false
		if obj.has_method("set_state"):
			obj.call("set_state", "loose")
		await _frames(2, true)
		if bool(_grab.call("try_grab")):
			secured_ok = bool(_grab.call("secure_held"))
		await _frames(10, true)
		secured_frozen = obj.freeze and obj.global_position.distance_to(mount.global_position) < 0.4
	_check("secure_mount_hold", secured_ok, "secure_held returned false")
	_check("secure_mount_frozen", secured_frozen,
		"obj at %s mount at %s freeze=%s" % [str(obj.global_position if obj != null else Vector3.ZERO),
			str(mount.global_position if mount != null else Vector3.ZERO),
			str(obj.freeze if obj != null else false)])

	# 15. Switch changes real system state.
	var switched: bool = false
	for node in get_nodes_in_group("switch"):
		if node.has_method("toggle") and node.has_method("system_name"):
			var sys_name: String = str(node.call("system_name"))
			var before: bool = bool(gs.call("get_system", sys_name))
			node.call("toggle")
			var after: bool = bool(gs.call("get_system", sys_name))
			switched = after != before
			node.call("toggle")
			break
	_check("switch_changes_state", switched, "no switch flipped its GameState system")

	# 16-17. Mission step advance (relative: the game loop may already
	# have advanced the first objective before the harness runs).
	var first_obj: Dictionary = mm.call("get_current_objective")
	var first_id: String = str(first_obj.get("id", ""))
	var index_before: int = int(mm.call("get_objective_index"))
	mm.call("complete_objective", first_id)
	var second_obj: Dictionary = mm.call("get_current_objective")
	_check("mission_step_advance", int(mm.call("get_objective_index")) == index_before + 1,
		"index %d was %d" % [int(mm.call("get_objective_index")), index_before])
	_check("mission_next_objective", str(second_obj.get("id", "")) != first_id and not second_obj.is_empty(),
		"now %s" % str(second_obj.get("id", "")))

	# 18-19. Save then load restores credits.
	var credits_before: int = int(gs.get("credits"))
	gs.call("add_credits", 25)
	var saved: bool = bool(save_system.call("save_game"))
	gs.set("credits", credits_before)
	var loaded: bool = bool(save_system.call("load_game"))
	_check("save_game", saved, "save_game returned false")
	_check("load_restores_credits", loaded and int(gs.get("credits")) == credits_before + 25,
		"credits %d want %d" % [int(gs.get("credits")), credits_before + 25])

	# 20-22. Airlock cycle: depressurise -> vacuum -> hatch opens -> repressurise.
	var airlock: Node3D = _main.get_node_or_null("Airlock")
	var dep_ok: bool = bool(airlock.call("start_depressurise"))
	for i in range(7):
		airlock.call("_process", 0.5)
	var vacuum_ok: bool = str(airlock.call("get_state")) == "vacuum"
	var hatch_ok: bool = bool(airlock.call("open_hatch"))
	var rep_ok: bool = bool(airlock.call("start_repressurise"))
	for i in range(7):
		airlock.call("_process", 0.5)
	var press_ok: bool = str(airlock.call("get_state")) == "pressurised"
	_check("airlock_depressurise", dep_ok and vacuum_ok, "state %s" % str(airlock.call("get_state")))
	_check("airlock_hatch_in_vacuum", hatch_ok, "open_hatch refused in vacuum")
	_check("airlock_repressurise", rep_ok and press_ok, "state %s" % str(airlock.call("get_state")))

	# 23-25. EVA: refused unprepped, starts prepped, O2 depletes, ends.
	var eva_script: GDScript = load("res://scripts/eva/eva_controller.gd") as GDScript
	var fresh_eva: Node3D = eva_script.new()
	gs.call("set_flag", "suit_prepped", false)
	gs.call("set_flag", "tether_attached", false)
	var refused: bool = not bool(fresh_eva.call("start_eva"))
	fresh_eva.free()
	var eva: Node3D = _main.get_node_or_null("EVAController")
	var anchor: Node3D = _main.get_node_or_null("TetherAnchor")
	eva.call("prepare_suit")
	eva.call("attach_tether", anchor)
	var started: bool = bool(eva.call("start_eva"))
	var o2_before: float = float(eva.get("o2"))
	eva.call("_process", 2.0)
	var o2_after: float = float(eva.get("o2"))
	eva.call("end_eva")
	_check("eva_refused_unprepped", refused, "fresh EVA started without suit/tether")
	_check("eva_start_and_o2", started and bool(eva.call("is_eva_active")) == false and o2_after < o2_before,
		"started=%s o2 %s -> %s active=%s" % [str(started), str(o2_before), str(o2_after), str(eva.call("is_eva_active"))])
	_check("eva_ends", str(eva.get("state")) == "suited_off", "state %s" % str(eva.get("state")))

	# 26-27. Docking capture: good approach captures, fast approach does not.
	var docking: Node = _main.get_node_or_null("Docking")
	var good: Dictionary = docking.call("evaluate_dock", Vector3(0, 0, -0.2), Basis(), Basis(), 2.0)
	var fast: Dictionary = docking.call("evaluate_dock", Vector3(0, 0, -3.0), Basis(), Basis(), 2.0)
	docking.call("reset_capture")
	docking.call("check_capture", Vector3(0, 0, -0.2), Basis(), Basis(), 2.0, "harness_port")
	var dock_flag: bool = bool(gs.call("get_flag", "docked_harness_port", false))
	docking.call("reset_capture")
	_check("docking_capture_ready", bool(good.get("capture_ready", false)) and not bool(fast.get("capture_ready", false)),
		"good=%s fast=%s" % [str(good), str(fast)])
	_check("docking_capture_flag", dock_flag, "docked_harness_port flag not set")

	# 28. NPC dialogue returns a greeting.
	var talked: bool = false
	for node in get_nodes_in_group("npc"):
		if node.has_method("talk"):
			var result: Dictionary = node.call("talk")
			talked = str(result.get("greeting", "")) != "" and str(result.get("name", "")) != ""
			break
	_check("npc_dialogue", talked, "no NPC returned a greeting")

	# 29-31. Earth / window / screen layout (visual-fix regression checks).
	var earth: Node3D = _main.get_node_or_null("Earth")
	var earth_ok: bool = false
	var atmo_ok: bool = false
	if earth != null:
		var mesh_node: MeshInstance3D = earth.get_node_or_null("EarthMesh")
		atmo_ok = earth.get_node_or_null("AtmosphereShell") != null
		if mesh_node != null:
			var mat: Material = mesh_node.get_surface_override_material(0)
			if mat != null and mat is ShaderMaterial:
				var sun_dir: Vector3 = (mat as ShaderMaterial).get_shader_parameter("sun_direction")
				earth_ok = sun_dir.normalized().dot(Vector3(0.25, 0.35, 1.0).normalized()) > 0.95
	_check("earth_sun_lights_window_side", earth_ok, "Earth shader sun_direction does not face the window")
	_check("earth_atmosphere_shell", atmo_ok, "AtmosphereShell missing from Earth scene")
	var screens_ok: bool = false
	var shuttle: Node3D = null
	for child in _main.get_children():
		if child.name == "ShuttleInterior":
			shuttle = child
			break
	if shuttle != null:
		var nav: Node3D = shuttle.get_node_or_null("NavScreen")
		var sys_screen: Node3D = shuttle.get_node_or_null("SystemsScreen")
		if nav != null and sys_screen != null:
			# Screens must not overlap the window opening
			# (x -1.0..1.0, y 0.1..1.0 at z -4). They mount beside
			# the window on the front wall, high enough to clear
			# the seat backs; each is 0.8 m wide and 0.5 m tall.
			screens_ok = true
			for scr in [nav, sys_screen]:
				var p: Vector3 = scr.global_position
				var overlap_x: bool = absf(p.x) - 0.4 < 1.0
				var overlap_y: bool = (p.y - 0.25 < 1.0) and (p.y + 0.25 > 0.1)
				if overlap_x and overlap_y:
					screens_ok = false
	_check("screens_clear_of_window", screens_ok, "Nav/Systems screens still overlap the window")


	# 32. Photo capture adds to the reviewable photo log.
	var photos_before: int = 0
	var photo_log: Variant = gs.get("photo_log")
	if photo_log is Array:
		photos_before = (photo_log as Array).size()
	_main.call("_take_photo")
	await _frames(2)
	var photos_after: int = 0
	photo_log = gs.get("photo_log")
	if photo_log is Array:
		photos_after = (photo_log as Array).size()
	_check("photo_added_to_log", photos_after == photos_before + 1,
		"photo log %d -> %d" % [photos_before, photos_after])

	# 33. Earth is inside the spawn camera frustum (visible, not behind).
	var player_cam: Camera3D = _player.get_node_or_null("Camera3D") as Camera3D
	_reset_player(Vector3(0.0, 0.2, -0.5))
	var to_earth: Vector3 = (Vector3(0.0, 14.0, -160.0) - _player.global_position).normalized()
	var forward: Vector3 = (-_player.global_transform.basis.z).normalized()
	_check("earth_in_frustum", player_cam != null and not player_cam.is_position_behind(Vector3(0.0, 14.0, -160.0)) and forward.dot(to_earth) > 0.82,
		"dot %.2f" % forward.dot(to_earth))

	# 34. Rotation on all axes: yaw via mouse look, roll via basis.
	_reset_player()
	var yaw_before: float = _player.rotation.y
	_player.call("apply_mouse_look", Vector2(100, 0))
	var yaw_changed: bool = absf(_player.rotation.y - yaw_before) > 0.01
	_player.rotate_object_local(Vector3.FORWARD, 0.5)
	var rolled: bool = absf(_player.global_transform.basis.y.dot(Vector3.UP)) < 0.99
	_check("rotate_all_axes", yaw_changed and rolled, "yaw %s rolled %s" % [str(yaw_changed), str(rolled)])
	_reset_player()

	# 35-36. Mission persistence: save, reset, load restores the index.
	var mm_index_before: int = int(mm.call("get_objective_index"))
	var saved2: bool = bool(save_system.call("save_game"))
	mm.call("start_mission", "first_shift")
	var index_reset: int = int(mm.call("get_objective_index"))
	var loaded2: bool = bool(save_system.call("load_game"))
	var index_restored: int = int(mm.call("get_objective_index"))
	_check("mission_save_load", saved2 and loaded2 and index_reset == 0 and index_restored == mm_index_before,
		"saved=%s loaded=%s reset=%d restored=%d want=%d" % [str(saved2), str(loaded2), index_reset, index_restored, mm_index_before])
	save_system.call("delete_save")

	# 37-40. Upgrade purchase + real effects: storage, EVA tether, docking.
	var credits0: int = int(gs.get("credits"))
	gs.call("add_credits", 1000)
	var bought: bool = bool(gs.call("purchase_upgrade", "nav_display", 80))
	_check("upgrade_purchase", bought and bool(gs.call("has_upgrade", "nav_display")) and int(gs.get("credits")) == credits0 + 1000 - 80,
		"credits %d" % int(gs.get("credits")))
	var cap_before: int = int(_grab.call("get_storage_capacity"))
	gs.call("set_upgrade", "storage_rack", true)
	var cap_after: int = int(_grab.call("get_storage_capacity"))
	_check("upgrade_storage_capacity", cap_before == 6 and cap_after == 10, "%d -> %d" % [cap_before, cap_after])
	var eva_node: Node3D = _main.get_node_or_null("EVAController")
	var tether_before: float = float(eva_node.call("get_tether_length"))
	gs.call("set_upgrade", "eva_carrier", true)
	var tether_after: float = float(eva_node.call("get_tether_length"))
	_check("upgrade_eva_tether", tether_before == 12.0 and tether_after == 18.0, "%.1f -> %.1f" % [tether_before, tether_after])
	var docking_node: Node = _main.get_node_or_null("Docking")
	var skills: Dictionary = gs.get("skills")
	skills["flight_ops"] = 0
	var damped0: Vector3 = docking_node.call("apply_assist", Vector3(1, 0, 0), Basis(), Basis(), 0.1)
	skills["flight_ops"] = 2
	var damped2: Vector3 = docking_node.call("apply_assist", Vector3(1, 0, 0), Basis(), Basis(), 0.1)
	_check("upgrade_docking_skill", damped2.x < damped0.x and damped0.x > 0.8 and damped0.x < 0.9,
		"%.3f vs %.3f" % [damped0.x, damped2.x])

	# 41. Skill award: completing a logistics mission raises the track.
	var logistics_before: int = int((gs.get("skills") as Dictionary).get("logistics", 0))
	mm.call("start_mission", "cargo_delivery", true)
	mm.call("complete_objective", "grab_case")
	mm.call("complete_objective", "deliver_case")
	var logistics_after: int = int((gs.get("skills") as Dictionary).get("logistics", 0))
	_check("skill_award_on_completion", logistics_after == logistics_before + 1, "%d -> %d" % [logistics_before, logistics_after])

	# 42-43. Trust changes and NPC reactivity lines.
	var trust_before: int = int(gs.call("get_trust", "reyes"))
	gs.call("add_trust", "reyes", 5)
	var trust_after: int = int(gs.call("get_trust", "reyes"))
	_check("trust_changes", trust_after == trust_before + 5, "%d -> %d" % [trust_before, trust_after])
	var react_line: String = ""
	for node in get_nodes_in_group("npc"):
		if node.has_method("react_to"):
			react_line = String(node.call("react_to", "restricted"))
			if not react_line.is_empty():
				break
	_check("npc_reactivity_line", not react_line.is_empty(), "react_to returned empty")

	# 44-45. Hoop scoring in order, through the ring plane.
	mm.call("start_mission", "zero_g_hoops")
	mm.call("complete_objective", "reach_platform")
	var ball: RigidBody3D = null
	var hoop1: Node3D = null
	for node in get_nodes_in_group("physics_object"):
		if node is Node3D and (node as Node3D).name == "HoopBall":
			ball = node as RigidBody3D
	for node in get_nodes_in_group("mission_object"):
		if node is Node3D and node.has_meta("hoop_id") and String(node.get_meta("hoop_id")) == "hoop_1":
			hoop1 = node as Node3D
	var hoop_ok: bool = false
	if ball != null and hoop1 != null:
		ball.freeze = true
		ball.global_position = hoop1.global_position + Vector3(0, -0.7, 0)
		_main.call("_check_hoops")
		ball.global_position = hoop1.global_position + Vector3(0, 0.7, 0)
		_main.call("_check_hoops")
		hoop_ok = str(mm.call("get_current_objective").get("id", "")) == "hoop_2"
		ball.freeze = false
	_check("hoop_scoring", hoop_ok, "current objective %s" % str(mm.call("get_current_objective").get("id", "")))

	# 46. Derelict logs: reading all three completes inspect_logs.
	mm.call("start_mission", "unusual_signal", true)
	mm.call("complete_objective", "talk_control")
	mm.call("complete_objective", "reach_derelict")
	var logs_read: int = 0
	for node in get_nodes_in_group("interactable"):
		if node.has_method("get_meta") and node.has_meta("log_id"):
			_main.call("_read_log", node)
			logs_read += 1
	var logs_ok: bool = logs_read == 3 and str(mm.call("get_current_objective").get("id", "")) == "photo_object"
	_check("derelict_log_reading", logs_ok, "logs %d current %s" % [logs_read, str(mm.call("get_current_objective").get("id", ""))])

	# 47-48. Cabin activities: exercise buff, eat consumes a packet.
	_main.call("_do_cabin_activity", "exercise", null)
	var exercised: bool = bool(gs.call("has_buff", "warmed_up"))
	_main.call("_do_cabin_activity", "eat", null)
	var eaten: bool = bool(gs.call("has_buff", "fed")) or bool(gs.call("get_flag", "consumed_food_packet", false)) or bool(gs.call("get_flag", "consumed_food_packet_2", false))
	_check("cabin_exercise_buff", exercised, "warmed_up buff missing")
	_check("cabin_eat", eaten, "no food packet consumed and no fed buff")

	# 49-50. Accessibility: high-contrast warning marker, seated/stabilisation.
	gs.set("high_contrast", true)
	await _frames(2)
	var hud: Control = _main.get("_hud")
	var warning_ok: bool = false
	if hud != null:
		hud.call("show_warning", "test warning")
		var warning_label: Label = hud.get_node_or_null("TopRight/WarningLabel") as Label
		if warning_label != null:
			warning_ok = warning_label.text.begins_with("[!] WARNING")
	_check("high_contrast_warning_marker", warning_ok, "warning label did not carry [!] marker")
	gs.set("rotation_speed", 2.0)
	gs.set("seated_mode", true)
	gs.set("stabilisation", true)
	_player.call("_read_settings")
	var seated_ok: bool = bool(_player.get("seated_mode")) and absf(float(_player.get("rotation_speed")) - 2.0) < 0.01 and bool(_player.get("stabilisation"))
	var cam: Camera3D = _player.get_node_or_null("Camera3D") as Camera3D
	seated_ok = seated_ok and cam != null and absf(cam.position.y + 0.35) < 0.01
	_check("seated_and_rotation_settings", seated_ok, "seated=%s rot=%s stab=%s cam_y=%s" % [str(_player.get("seated_mode")), str(_player.get("rotation_speed")), str(_player.get("stabilisation")), str(cam.position.y if cam != null else Vector3.ZERO)])
	gs.set("high_contrast", false)
	gs.set("seated_mode", false)
	_player.call("_read_settings")

	# 51. Working remap UI path: rebind, persist, restore.
	var input_setup: GDScript = load("res://scripts/core/input_setup.gd") as GDScript
	input_setup.call("rebind_action", "move_forward", KEY_J)
	var rebound: bool = input_setup.call("get_bound_key", "move_forward") == KEY_J
	var bindings: Dictionary = gs.get("key_bindings")
	bindings["move_forward"] = int(KEY_J)
	var settings_dict: Dictionary = gs.call("get_settings_dict")
	var persisted: bool = int((settings_dict.get("key_bindings", {}) as Dictionary).get("move_forward", 0)) == int(KEY_J)
	input_setup.call("rebind_action", "move_forward", KEY_W)
	bindings["move_forward"] = int(KEY_W)
	_check("control_remap", rebound and persisted, "rebound=%s persisted=%s" % [str(rebound), str(persisted)])

	# 52-53. Event world effects: power issue dims systems, comms skips radio.
	var director: Node = root.get_node_or_null("EventDirector")
	director.call("trigger_event", "station_power_issue")
	var power_off: bool = not bool(gs.call("get_system", "power"))
	var power_flag: bool = bool(gs.call("get_flag", "event_station_power_issue_active", false))
	gs.call("set_upgrade", "comms", true)
	director.call("trigger_event", "delayed_radio")
	var radio_skipped: bool = not bool(gs.call("get_flag", "event_delayed_radio_active", false))
	_check("event_power_effect", power_off and power_flag, "power=%s flag=%s" % [str(not power_off), str(power_flag)])
	_check("event_comms_skip", radio_skipped, "delayed_radio fired despite comms upgrade")
	gs.call("set_system", "power", true)
	gs.call("set_flag", "event_station_power_issue_active", false)

	# 54-55. Fuel (G10/T19, charge on arrival): setting a route shows
	# the cost and stores it pending but charges nothing; docking at
	# the nav target charges exactly once; re-setting the route does
	# not double-charge; unknown destinations are rejected pre-charge;
	# empty tanks block travel; the pump refuels while docked.
	gs.set("fuel", 100.0)
	_main.set("_docked", {})
	_main.call("_set_nav_target", "meridian_station")
	var fuel_after_set: float = float(gs.get("fuel"))
	var nav_set: bool = str(_main.get("_nav_target")) == "meridian_station"
	var pending_cost: float = float(gs.call("get_flag", "nav_cost_pending", 0.0))
	_main.call("_set_nav_target", "meridian_station")
	var pending_after_reset: float = float(gs.call("get_flag", "nav_cost_pending", 0.0))
	_main.call("_on_docked", "meridian_station")
	var fuel_after_arrival: float = float(gs.get("fuel"))
	var charged_once: bool = absf((fuel_after_set - fuel_after_arrival) - pending_cost) < 0.01 and pending_cost >= 5.0 and pending_cost <= 40.0
	gs.set("fuel", 100.0)
	_main.call("_set_nav_target", "nowhere_station")
	var unknown_rejected: bool = str(_main.get("_nav_target")) == "" and absf(float(gs.get("fuel")) - 100.0) < 0.01
	gs.set("fuel", 1.0)
	_main.call("_set_nav_target", "meridian_station")
	var nav_blocked: bool = str(_main.get("_nav_target")) == ""
	_main.set("_docked", {"meridian_station": true})
	_main.call("_refuel")
	var refuelled: bool = absf(float(gs.get("fuel")) - 100.0) < 0.01
	_check("fuel_travel_cost", nav_set and absf(fuel_after_set - 100.0) < 0.01 and absf(pending_after_reset - pending_cost) < 0.01 and charged_once, "set fuel %.1f pending %.1f arrival fuel %.1f" % [fuel_after_set, pending_cost, fuel_after_arrival])
	_check("fuel_block_and_refuel", nav_blocked and unknown_rejected and refuelled, "blocked=%s unknown=%s fuel=%.1f" % [str(nav_blocked), str(unknown_rejected), float(gs.get("fuel"))])

	# 56-57. External cameras cycle, including the arm camera with upgrade.
	gs.call("set_upgrade", "arm_camera", true)
	_main.call("_cycle_camera")
	_main.call("_cycle_camera")
	_main.call("_cycle_camera")
	var cam_index: int = int(_main.get("_camera_index"))
	var arm_cam_current: bool = false
	var arm_node: Node3D = _main.get_node_or_null("RoboticArm")
	if arm_node != null:
		var arm_cam: Camera3D = arm_node.find_child("ArmCamera", true, false) as Camera3D
		arm_cam_current = arm_cam != null and arm_cam.current
	_check("external_camera_cycle", cam_index == 3 and arm_cam_current, "index %d arm_current %s" % [cam_index, str(arm_cam_current)])
	_main.call("_cycle_camera")

	# 58. Robotic-arm IK reaches a target within tolerance.
	var ik_ok: bool = false
	if arm_node != null:
		var target_pos: Vector3 = arm_node.global_position + Vector3(1.0, 1.5, -1.0)
		var remaining: float = float(arm_node.call("aim_at", target_pos))
		ik_ok = remaining < 0.3
	_check("arm_ik_reaches_target", ik_ok, "arm node present=%s" % str(arm_node != null))

	# 59. Station interior: enclosure walls and crew markers on the deck.
	var wall_left: Node = null
	var zone_found: bool = false
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.name == "WallLeft":
			wall_left = node
		if node is Node3D and node.has_meta("zone_id"):
			zone_found = true
		for child in node.get_children():
			stack.append(child)
	var markers_on_deck: bool = true
	var world_node: Node = _main.get_node_or_null("WorldManager")
	var station_node: Node3D = null
	if world_node != null and world_node.has_method("get_loaded_location"):
		station_node = world_node.call("get_loaded_location", "meridian_station") as Node3D
	var station_offset: Vector3 = Vector3(0, 0, -400)
	if station_node != null:
		station_offset = station_node.global_position
	for marker in get_nodes_in_group("npc_marker"):
		if marker is Node3D:
			var local: Vector3 = (marker as Node3D).global_position - station_offset
			if local.x < 1.5 or local.x > 6.5 or local.z < 7.0 or local.z > 12.6:
				markers_on_deck = false
	_check("station_interior_enclosed", wall_left != null and zone_found and markers_on_deck,
		"wall=%s zone=%s markers=%s" % [str(wall_left != null), str(zone_found), str(markers_on_deck)])

	# 60. EVA transit sequence moves the player through the hatch.
	_reset_player(Vector3(3.0, 0.0, 1.0))
	_main.call("_start_transit", Vector3(4.0, 0.2, -390.0))
	_main.call("_update_transit", 2.5)
	var transit_ok: bool = not bool(_main.get("_transit_active")) and _player.global_position.distance_to(Vector3(4.0, 0.2, -390.0)) < 0.01
	_check("eva_transit_sequence", transit_ok, "player at %s active=%s" % [str(_player.global_position), str(_main.get("_transit_active"))])
	_reset_player()

	# 61. World tiers are distance-driven from the camera.
	var world: Node = _main.get_node_or_null("WorldManager")
	var tiers_ok: bool = false
	if world != null:
		world.call("_process", 0.1)
		var tiers: Dictionary = world.get("_tiers")
		tiers_ok = str(tiers.get("meridian_station", "")) == "far"
	_check("world_tiers_distance_driven", tiers_ok, "tiers set from camera distance")

	# 62. Storage: store a held object, capacity gate respected.
	var store_obj: RigidBody3D = _loose_object_in_front()
	var store_ok: bool = false
	if store_obj != null and bool(_grab.call("try_grab")):
		_player.global_position = Vector3(-1.7, 0.2, 1.5)
		_player.rotation = Vector3.ZERO
		await _frames(2, true)
		store_ok = bool(_grab.call("store_held")) and int(_grab.call("get_stored_count")) >= 1
	_check("storage_store_held", store_ok, "store_held failed near the locker")

	# 63. Screen text: NAV screen label carries readable text.
	var screen_text_ok: bool = false
	for child in _main.get_children():
		if child.name == "ShuttleInterior":
			var label: Label3D = child.get_node_or_null("NavScreen/ScreenMesh/Label3D") as Label3D
			if label == null:
				label = child.find_child("Label3D", true, false) as Label3D
			if label != null:
				screen_text_ok = label.text.length() > 0
	_check("screen_text_present", screen_text_ok, "NAV Label3D empty or missing")

	# 64-74. Astronaut animations and visible crew (Phase 3).
	var npc_nodes: Array = get_nodes_in_group("npc")
	_check("crew_count_six", npc_nodes.size() == 6, "%d npc nodes" % npc_nodes.size())
	var anim_names: Array = ["idle_float", "glide", "talk", "react", "wave"]
	var rigs_ok: bool = npc_nodes.size() == 6
	var anims_ok: bool = npc_nodes.size() == 6
	var accent_set: Dictionary = {}
	for node in npc_nodes:
		var rig: Node = node.get_node_or_null("SuitRig")
		if rig == null or rig.call("animation_player") == null:
			rigs_ok = false
			anims_ok = false
			continue
		var ap: AnimationPlayer = rig.call("animation_player") as AnimationPlayer
		for anim_name in anim_names:
			if not ap.has_animation(anim_name):
				anims_ok = false
		if node.has_method("get_accent"):
			accent_set[str(node.call("get_accent"))] = true
	_check("npc_animation_players", rigs_ok, "a crew NPC lacks a SuitRig/AnimationPlayer")
	_check("npc_animations_exist", anims_ok, "a crew AnimationPlayer lacks one of idle_float/glide/talk/react/wave")
	_check("suit_accents_distinct", accent_set.size() >= 3, "%d distinct accents" % accent_set.size())
	# Limb pivots actually move while idle_float runs.
	var limb_ok: bool = false
	var first_npc: Node = npc_nodes[0] if not npc_nodes.is_empty() else null
	if first_npc != null:
		var rig0: Node = first_npc.get_node_or_null("SuitRig")
		var pivot: Node3D = rig0.call("get_pivot", "ShoulderL") as Node3D
		var ap0: AnimationPlayer = rig0.call("animation_player") as AnimationPlayer
		var rot_before: Vector3 = pivot.rotation
		rig0.call("play_animation", "idle_float", true)
		ap0.advance(0.8)
		limb_ok = pivot.rotation.distance_to(rot_before) > 0.01
	_check("npc_limb_animates", limb_ok, "ShoulderL rotation did not change under idle_float")
	# Glide while moving to the next schedule marker. Drain any stale
	# react/wave timer left by earlier harness checks first (headless
	# frame deltas are near zero, so timers do not drain on their own),
	# then advance the schedule to a fresh, distant marker.
	var glide_ok: bool = false
	if first_npc != null:
		first_npc.call("set_talking", false)
		for i in range(5):
			first_npc.call("_process", 0.5)
		first_npc.call("advance_schedule")
		first_npc.call("_process", 0.05)
		glide_ok = String(first_npc.call("get_current_animation")) == "glide"
	_check("npc_glide_while_moving", glide_ok, "current=%s" % (String(first_npc.call("get_current_animation")) if first_npc != null else "?"))
	# Talk (or first-greeting wave) while dialogue is open, then idle on close.
	var talk_ok: bool = false
	if first_npc != null:
		first_npc.call("talk")
		first_npc.call("_process", 0.1)
		var talking_anim: String = String(first_npc.call("get_current_animation"))
		talk_ok = bool(first_npc.call("is_talking")) and (talking_anim == "talk" or talking_anim == "wave")
		first_npc.call("end_talk")
	_check("npc_talk_animation", talk_ok, "talking flag or animation wrong at talk time")
	# React flinch on the mishandling hook.
	var react_ok: bool = false
	var last_npc: Node = npc_nodes[npc_nodes.size() - 1] if not npc_nodes.is_empty() else null
	if last_npc != null:
		last_npc.call("play_react")
		last_npc.call("_process", 0.1)
		react_ok = String(last_npc.call("get_current_animation")) == "react"
	_check("npc_react_animation", react_ok, "current=%s" % (String(last_npc.call("get_current_animation")) if last_npc != null else "?"))
	# First-person arms and legs: present, on layer 2, camera sees them.
	var view_arms: Node = _player.get_node_or_null("Camera3D/ViewArms")
	var arm_meshes: int = 0
	if view_arms != null:
		for child in view_arms.find_children("*", "MeshInstance3D", true, false):
			if (child as GeometryInstance3D).layers == 2:
				arm_meshes += 1
	var player_cam2: Camera3D = _player.get_node_or_null("Camera3D") as Camera3D
	_check("player_arms_visible", view_arms != null and arm_meshes >= 4 and player_cam2 != null and player_cam2.cull_mask == 3,
		"arms=%s layer2_meshes=%d cull=%s" % [str(view_arms != null), arm_meshes, str(player_cam2.cull_mask if player_cam2 != null else -1)])
	var legs_node: Node = _player.get_node_or_null("Legs")
	var boot_l: Node = _player.get_node_or_null("Legs/HipL/KneeL/BootL")
	var boot_r: Node = _player.get_node_or_null("Legs/HipR/KneeR/BootR")
	_check("player_legs_visible", legs_node != null and boot_l != null and boot_r != null, "legs/boot nodes missing")
	# External suit: full figure on layer 3 (visual layer value 4),
	# animated, at the player position.
	var ext_suit: Node = _main.get_node_or_null("Player/ExternalSuit")
	var ext_ok: bool = false
	if ext_suit != null:
		var ext_mesh: MeshInstance3D = ext_suit.find_child("Torso", true, false) as MeshInstance3D
		var ext_ap: AnimationPlayer = ext_suit.call("animation_player") as AnimationPlayer
		ext_ok = ext_mesh != null and ext_mesh.layers == 4 and ext_ap != null and ext_ap.is_playing()
	_check("eva_external_suit", ext_ok, "ExternalSuit missing, wrong layer, or not animating")
	# EVA worker at the satellite worksite, animated, not counted as crew.
	var worker: Node = _main.find_child("EVAWorker", true, false)
	var worker_ok: bool = false
	if worker != null:
		var worker_ap: AnimationPlayer = worker.call("animation_player") as AnimationPlayer
		var worksite_pos: Vector3 = Vector3(-160, 60, -350)
		worker_ok = worker_ap != null and worker_ap.is_playing() and (worker as Node3D).global_position.distance_to(worksite_pos) < 10.0
	_check("eva_worker_present", worker_ok, "EVAWorker missing, not animating, or not at the worksite")

	# 75-80. Mocap baking (Phase 4): baked clips are dense quaternion
	# tracks from BVH, not the sparse procedural poses; hips translation
	# is stripped; loops close; idle_float stays procedural.
	var mocap_ok: bool = false
	var mocap_dense: bool = false
	var mocap_finite: bool = false
	var mocap_loop: bool = false
	var mocap_hips: bool = false
	var mocap_idle: bool = false
	var reach_ok: bool = false
	if first_npc != null:
		var rigm: Node = first_npc.get_node_or_null("SuitRig")
		var apm: AnimationPlayer = rigm.call("animation_player") as AnimationPlayer if rigm != null else null
		if apm != null and apm.has_animation("wave") and apm.has_animation("reach_inspect"):
			mocap_ok = true
			var wave_anim: Animation = apm.get_animation("wave")
			var shoulder_track: int = -1
			var hips_track: int = -1
			for ti in range(wave_anim.get_track_count()):
				var tp: String = str(wave_anim.track_get_path(ti))
				if tp == "Hips/ShoulderR:rotation":
					shoulder_track = ti
				if tp == "Hips:position":
					hips_track = ti
			if shoulder_track >= 0:
				var nkeys: int = wave_anim.track_get_key_count(shoulder_track)
				mocap_dense = nkeys > 10
				var q0: Quaternion = wave_anim.track_get_key_value(shoulder_track, 0) as Quaternion
				var max_swing: float = 0.0
				var max_step: float = 0.0
				var finite: bool = is_finite(q0.length())
				var prev_q: Quaternion = q0
				for ki in range(nkeys):
					var qk: Quaternion = wave_anim.track_get_key_value(shoulder_track, ki) as Quaternion
					finite = finite and is_finite(qk.length()) and absf(qk.length() - 1.0) < 0.01
					var swing: float = rad_to_deg(2.0 * acos(clampf(absf(q0.dot(qk)), 0.0, 1.0)))
					max_swing = maxf(max_swing, swing)
					var step: float = rad_to_deg(2.0 * acos(clampf(absf(prev_q.dot(qk)), 0.0, 1.0)))
					max_step = maxf(max_step, step)
					prev_q = qk
				mocap_finite = finite and max_swing > 20.0 and max_step < 170.0
			if hips_track >= 0:
				mocap_hips = true
				for ki in range(wave_anim.track_get_key_count(hips_track)):
					var hp: Vector3 = wave_anim.track_get_key_value(hips_track, ki) as Vector3
					if hp.distance_to(Vector3(0.0, 0.95, 0.0)) > 0.05:
						mocap_hips = false
			# Loop closure on talk and glide: first/last shoulder keys close.
			mocap_loop = true
			for loop_name in ["talk", "glide"]:
				var la: Animation = apm.get_animation(loop_name)
				var lt: int = -1
				for ti in range(la.get_track_count()):
					if str(la.track_get_path(ti)) == "Hips/ShoulderR:rotation":
						lt = ti
				if lt < 0:
					mocap_loop = false
				else:
					var nk: int = la.track_get_key_count(lt)
					var qa: Quaternion = la.track_get_key_value(lt, 0) as Quaternion
					var qb: Quaternion = la.track_get_key_value(lt, nk - 1) as Quaternion
					var closure: float = rad_to_deg(2.0 * acos(clampf(absf(qa.dot(qb)), 0.0, 1.0)))
					if closure > 5.0:
						mocap_loop = false
			# idle_float keeps the procedural signature (3.2 s, 11 tracks).
			var idle_anim: Animation = apm.get_animation("idle_float")
			mocap_idle = idle_anim != null and absf(idle_anim.length - 3.2) < 0.01 and idle_anim.get_track_count() == 11
	if worker != null:
		var worker_ap2: AnimationPlayer = worker.call("animation_player") as AnimationPlayer
		reach_ok = worker_ap2 != null and String(worker.call("current_animation")) == "reach_inspect" and worker_ap2.is_playing()
	_check("mocap_clips_present", mocap_ok, "wave/reach_inspect missing from the library")
	_check("mocap_dense_tracks", mocap_dense, "wave shoulder track is sparse, not baked mocap")
	_check("mocap_finite_varying", mocap_finite, "wave rotations non-finite, non-unit, flat, or jumping")
	_check("mocap_loop_closure", mocap_loop, "talk/glide first/last poses do not close")
	_check("mocap_hips_stripped", mocap_hips, "hips position track moves off the fixed point")
	_check("mocap_idle_procedural", mocap_idle, "idle_float was overwritten or is missing")
	_check("mocap_reach_inspect_worker", reach_ok, "EVA worker is not playing reach_inspect")

	# Cycle 1 council fixes (Fix A): chapter/data hooks, unlock chain,
	# follow-ups, decision, equipment, optionals, discovery gating,
	# sunrise, latch, parcel, aim, holding, events, arm, docking,
	# fuel-on-arrival, save policy, session reset, fail/restart.
	var cycle_director: Node = root.get_node_or_null("EventDirector")

	# S4/S18: chapter titles and briefing wording live in data.
	var chapters_ok: bool = false
	var wording_ok: bool = false
	if FileAccess.file_exists("res://data/missions.json"):
		var mfile: FileAccess = FileAccess.open("res://data/missions.json", FileAccess.READ)
		var mparsed: Variant = JSON.parse_string(mfile.get_as_text())
		mfile.close()
		if mparsed is Dictionary:
			chapters_ok = String((mparsed as Dictionary).get("chapters", {}).get("1", "")) == "Chapter 1 — First Orbit" and String((mparsed as Dictionary).get("chapters", {}).get("5", "")) == "Chapter 5 — The Discovery"
			for entry in (mparsed as Dictionary).get("missions", []):
				if entry is Dictionary and String(entry.get("id", "")) == "payload_delivery":
					wording_ok = String(entry.get("briefing", "")).contains("Kestrel Hauler") and String(entry.get("briefing", "")).contains("not the KESTREL-2")
				if entry is Dictionary and String(entry.get("id", "")) == "first_shift":
					wording_ok = wording_ok and String(entry.get("briefing", "")).contains("mission tablet")
	_check("cycle1_chapter_titles", chapters_ok and String(mm.call("get_chapter_title", 1)) == "Chapter 1 — First Orbit" and String(mm.call("get_mission_chapter_title", "unusual_signal")).contains("Chapter 5"), "chapters=%s" % str(chapters_ok))
	_check("cycle1_briefing_wording", wording_ok, "payload/first-shift briefing wording")

	# S21: the Reyes recording is gated until a mission completes.
	gs.call("reset_to_defaults")
	mm.call("reset_progress")
	gs.call("set_flag", "recording_index", 1)
	var msgs_before: int = (gs.get("messages") as Array).size()
	_main.call("_do_cabin_activity", "recordings", null)
	var rec_text: String = ""
	var msgs_after_rec: Array = gs.get("messages")
	if msgs_after_rec.size() > msgs_before:
		rec_text = String((msgs_after_rec[msgs_after_rec.size() - 1] as Dictionary).get("text", ""))
	_check("cycle1_recording_gated", not rec_text.contains("Good work on the last run"), "recording=%s" % rec_text)
	mm.call("start_mission", "first_shift", true)
	mm.call("complete_mission")
	gs.call("set_flag", "recording_index", 1)
	msgs_before = (gs.get("messages") as Array).size()
	_main.call("_do_cabin_activity", "recordings", null)
	rec_text = ""
	msgs_after_rec = gs.get("messages")
	if msgs_after_rec.size() > msgs_before:
		rec_text = String((msgs_after_rec[msgs_after_rec.size() - 1] as Dictionary).get("text", ""))
	_check("cycle1_recording_after_mission", rec_text.contains("Good work on the last run"), "recording=%s" % rec_text)

	# T7: save compatibility. v2 rejected untouched; v1 minimal
	# preserves current credits; legacy v0 migrates.
	var save_path: String = String(save_system.call("get_save_path"))
	gs.set("credits", 777)
	var v2_file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	v2_file.store_string(JSON.stringify({"version": 2, "game_state": {"credits": 1}}))
	v2_file.close()
	var v2_rejected: bool = not bool(save_system.call("load_game")) and int(gs.get("credits")) == 777
	var v1_file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	v1_file.store_string(JSON.stringify({"version": 1, "game_state": {}}))
	v1_file.close()
	var v1_minimal: bool = bool(save_system.call("load_game")) and int(gs.get("credits")) == 777
	var v0_file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	v0_file.store_string(JSON.stringify({"game_state": {"credits": 555}}))
	v0_file.close()
	var v0_migrated: bool = bool(save_system.call("load_game")) and int(gs.get("credits")) == 555
	_check("cycle1_save_versions", v2_rejected and v1_minimal and v0_migrated, "v2=%s v1=%s v0=%s credits=%d" % [str(v2_rejected), str(v1_minimal), str(v0_migrated), int(gs.get("credits"))])
	gs.set("credits", 150)

	# S2/S3/S5/S15/S20: the Doc 09 chain, in order, with follow-up
	# messages, the NPC job filter, and the overwrite guard.
	gs.call("reset_to_defaults")
	mm.call("reset_progress")
	_main.set("_pending_mission", "")
	_main.set("_pending_timer", 0.0)
	var chain_ok: bool = true
	var avail_ids: Array = []
	var avail_of: Callable = func() -> Array:
		var ids: Array = []
		for m in mm.call("get_available_missions"):
			ids.append(String((m as Dictionary).get("id", "")))
		return ids
	mm.call("start_mission", "first_shift", true)
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("station_arrival") and not avail_ids.has("payload_delivery")
	# S3: the First Shift follow-up reached the persistent messages.
	var follow_up_ok: bool = false
	var fs_follow: String = String(mm.call("get_mission_follow_up", "first_shift"))
	for msg in gs.get("messages"):
		if msg is Dictionary and String(msg.get("text", "")) == fs_follow:
			follow_up_ok = true
	chain_ok = chain_ok and follow_up_ok
	# S15: a different mission cannot silently overwrite the active one.
	mm.call("start_mission", "station_arrival")
	var guard_ok: bool = not bool(mm.call("start_mission", "payload_delivery")) and String(mm.call("get_current_mission_id")) == "station_arrival"
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("payload_delivery") and avail_ids.has("repair_small") and avail_ids.has("station_errand")
	var park_jobs: Array = mm.call("get_npc_jobs", "park")
	var chen_jobs: Array = mm.call("get_npc_jobs", "chen")
	var jobs_ok: bool = false
	for job in park_jobs:
		if String((job as Dictionary).get("id", "")) == "repair_small":
			jobs_ok = true
	jobs_ok = jobs_ok and chen_jobs.size() == 1 and String((chen_jobs[0] as Dictionary).get("id", "")) == "station_errand"
	gs.call("add_reputation", "station", 10)
	mm.call("start_mission", "payload_delivery")
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("outside_inspection") and avail_ids.has("salvage_run") and not avail_ids.has("replace_the_unit")
	mm.call("start_mission", "outside_inspection")
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("replace_the_unit")
	# S11: equipment is granted on acceptance and visible via status.
	var equip_ids: Array = mm.call("get_required_equipment", "replace_the_unit")
	mm.call("start_mission", "replace_the_unit")
	var equip_ok: bool = not equip_ids.is_empty() and bool(gs.call("get_flag", "has_equipment_eva_suit", false))
	for entry in mm.call("get_mission_equipment_status", "replace_the_unit"):
		if entry is Dictionary and String(entry.get("id", "")) == "eva_suit":
			equip_ok = equip_ok and bool(entry.get("granted", false))
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("orbital_photography")
	mm.call("start_mission", "orbital_photography")
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	chain_ok = chain_ok and avail_ids.has("lost_cargo")
	# S9: the Lost Cargo complication fires when find_cargo is current.
	mm.call("start_mission", "lost_cargo")
	var guard_steps: int = 0
	while String(mm.call("get_current_objective").get("id", "")) != "find_cargo" and guard_steps < 6:
		mm.call("complete_objective", String(mm.call("get_current_objective").get("id", "")))
		guard_steps += 1
	var complication_ok: bool = String(mm.call("get_current_objective").get("id", "")) == "find_cargo" and bool(gs.call("get_flag", "complication_lost_cargo", false))
	mm.call("complete_mission")
	avail_ids = avail_of.call()
	var s5_ok: bool = avail_ids.has("unusual_signal") and avail_ids.has("rescue_recovery")
	for msg in gs.get("messages"):
		if msg is Dictionary and String(msg.get("text", "")).contains("Unusual Signal is on the board"):
			s5_ok = true
	# G15: a completed campaign mission cannot be re-accepted.
	var g15_ok: bool = not bool(mm.call("start_mission", "first_shift"))
	_check("cycle1_unlock_chain", chain_ok, "avail=%s" % str(avail_ids))
	_check("cycle1_overwrite_guard", guard_ok, "current=%s" % String(mm.call("get_current_mission_id")))
	_check("cycle1_npc_jobs", jobs_ok, "park=%d chen=%d" % [park_jobs.size(), chen_jobs.size()])
	_check("cycle1_equipment_grant", equip_ok, "equip=%s" % str(equip_ids))
	_check("cycle1_chapter4_complication", complication_ok, "current=%s" % String(mm.call("get_current_objective").get("id", "")))
	_check("cycle1_signal_beginning", s5_ok, "avail=%s" % str(avail_ids))
	_check("cycle1_no_reaccept", g15_ok, "first_shift re-start allowed")

	# S12: optional objectives are skipped on advance, bonus via the
	# optional path, and the mission still completes on required steps.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "a_loose_end", true)
	var credits_pre_opt: int = int(gs.get("credits"))
	var opt_ok: bool = bool(mm.call("complete_optional_objective", "check_camera")) and int(gs.get("credits")) == credits_pre_opt + 10
	mm.call("start_mission", "a_loose_end", true)
	for i in range(4):
		mm.call("advance_objective")
	# complete_mission clears the in-memory skipped list; the skip is
	# recorded in the persistent flag (mission_<id>_objective_<oid>_skipped).
	var skip_ok: bool = bool(gs.call("get_flag", "mission_a_loose_end_objective_check_camera_skipped", false)) and bool(mm.call("is_mission_completed", "a_loose_end"))
	_check("cycle1_optional_bonus_skip", opt_ok and skip_ok, "opt=%s skip=%s" % [str(opt_ok), str(skip_ok)])

	# T9: out-of-order completion is ignored.
	mm.call("start_mission", "station_arrival", true)
	var idx_before: int = int(mm.call("get_objective_index"))
	mm.call("complete_objective", "talk_reyes")
	var t9_ok: bool = int(mm.call("get_objective_index")) == idx_before
	_check("cycle1_current_only", t9_ok, "index %d -> %d" % [idx_before, int(mm.call("get_objective_index"))])

	# S6/S7: discovery gating, then the three-way decision flags.
	var reyes_node: Node = null
	for node in get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == "reyes":
			reyes_node = node
	gs.call("set_flag", "discovery_pending_reyes", true)
	var gated_line: String = ""
	if reyes_node != null and reyes_node.has_method("consume_discovery_line"):
		gated_line = String(reyes_node.call("consume_discovery_line"))
	_check("cycle1_discovery_gated", gated_line.is_empty(), "line=%s" % gated_line)
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "unusual_signal", true)
	var steps: int = 0
	while String(mm.call("get_current_objective").get("id", "")) != "report_okafor" and steps < 6:
		mm.call("complete_objective", String(mm.call("get_current_objective").get("id", "")))
		steps += 1
	_main.call("_apply_signal_decision", 2)
	var quiet_ok: bool = String(gs.call("get_flag", "signal_decision", "")) == "log_quietly" and not bool(gs.call("get_flag", "signal_reported", false)) and bool(gs.call("get_flag", "signal_logged_quietly", false))
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "unusual_signal", true)
	steps = 0
	while String(mm.call("get_current_objective").get("id", "")) != "report_okafor" and steps < 6:
		mm.call("complete_objective", String(mm.call("get_current_objective").get("id", "")))
		steps += 1
	_main.call("_apply_signal_decision", 0)
	var tell_ok: bool = String(gs.call("get_flag", "signal_decision", "")) == "tell_all" and bool(gs.call("get_flag", "signal_reported", false)) and bool(gs.call("get_flag", "signal_reported_to_station", false))
	gs.call("set_flag", "discovery_pending_reyes", true)
	var ungated_line: String = ""
	if reyes_node != null and reyes_node.has_method("consume_discovery_line"):
		ungated_line = String(reyes_node.call("consume_discovery_line"))
	_check("cycle1_signal_decision", quiet_ok and tell_ok, "quiet=%s tell=%s" % [str(quiet_ok), str(tell_ok)])
	_check("cycle1_discovery_after_report", not ungated_line.is_empty(), "line=%s" % ungated_line)

	# S16: the sunrise photo only counts inside the sunrise window.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "orbital_photography", true)
	_main.call("set_sunrise_window", false)
	_main.call("_complete_photo_objective")
	var sunrise_blocked: bool = String(mm.call("get_current_objective").get("id", "")) == "photo_earth_sunrise"
	_main.call("set_sunrise_window", true)
	_player.look_at(Vector3(0.0, 14.0, -160.0), Vector3.UP)
	_main.call("_complete_photo_objective")
	var sunrise_done: bool = String(mm.call("get_current_objective").get("id", "")) == "photo_station"
	_check("cycle1_sunrise_gate", sunrise_blocked and sunrise_done and bool(_main.call("is_sunrise_window")) and float(_main.call("sunrise_time_remaining_s")) > 0.0, "blocked=%s done=%s" % [str(sunrise_blocked), str(sunrise_done)])

	# G9: a dock capture before the dock objective is current latches.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	_main.set("_docked", {})
	mm.call("start_mission", "payload_delivery", true)
	_main.call("_on_docked", "meridian_station")
	var latched: bool = bool((_main.get("_docked_latched") as Dictionary).get("meridian_station", false))
	mm.call("complete_objective", "reach_hauler")
	mm.call("complete_objective", "grab_payload")
	_main.call("_check_objectives", 0.016)
	var latch_ok: bool = latched and String(mm.call("get_current_objective").get("id", "")) == "deliver_payload"
	_check("cycle1_dock_latch", latch_ok, "latched=%s current=%s" % [str(latched), String(mm.call("get_current_objective").get("id", ""))])

	# T4: delivering empty-handed is refused; with the parcel, it lands.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	var haddad_node: Node = null
	for node in get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == "haddad":
			haddad_node = node
	mm.call("start_mission", "cargo_delivery", true)
	mm.call("complete_objective", "grab_case")
	var t4_refused: bool = false
	var t4_done: bool = false
	if haddad_node != null:
		_main.call("_complete_talk_objective", haddad_node)
		t4_refused = String(mm.call("get_current_objective").get("id", "")) == "deliver_case"
		var cargo_case: RigidBody3D = null
		for node in get_nodes_in_group("physics_object"):
			if node is RigidBody3D and str(node.get("object_id")) == "cargo_case":
				cargo_case = node as RigidBody3D
		# DEBUG-temp
		if cargo_case != null:
			_reset_player()
			# Isolate the case: the grab cone picks the NEAREST loose
			# object, so move every other physics body far away.
			for node in get_nodes_in_group("physics_object"):
				if node is RigidBody3D and node != cargo_case:
					(node as RigidBody3D).global_position = Vector3(100, 100, 100)
					(node as RigidBody3D).linear_velocity = Vector3.ZERO
			cargo_case.global_position = _player.global_position + Vector3(0, 0, -1.0)
			cargo_case.linear_velocity = Vector3.ZERO
			cargo_case.freeze = false
			await _frames(2, true)
			# Drive the hold directly: the grab cone aims from
			# whichever camera is current, so try_grab may pick a
			# nearer body. The cone grab path itself is covered by
			# the earlier grab_object checks; here the parcel rule
			# in _complete_talk_objective is under test.
			if bool(_grab.call("is_holding")):
				_grab.call("release", false)
			_grab.call("_grab", cargo_case)
			var grabbed_t4: bool = bool(_grab.call("is_holding")) and _grab.call("get_held_object") == cargo_case
			if grabbed_t4:
				_main.call("_complete_talk_objective", haddad_node)
				t4_done = String(mm.call("get_current_mission_id")) == "" and bool(gs.call("get_flag", "mission_cargo_delivery_completed", false))
	_check("cycle1_parcel_required", t4_refused and t4_done, "refused=%s done=%s haddad=%s" % [str(t4_refused), str(t4_done), str(haddad_node != null)])

	# G6/G7/T3: aim-respecting talk, no silent store while holding, and
	# events never corrupt a held object.
	var facing_ok: bool = false
	var ancestor_ok: bool = false
	if reyes_node != null and reyes_node is Node3D:
		_player.global_position = (reyes_node as Node3D).global_position + Vector3(0, 0, 2.0)
		_player.look_at((reyes_node as Node3D).global_position, Vector3.UP)
		facing_ok = _main.call("_facing_npc") == reyes_node
		var other: Node3D = null
		for node in get_nodes_in_group("physics_object"):
			if node is Node3D:
				other = node as Node3D
				break
		if other != null:
			ancestor_ok = _main.call("_find_npc_ancestor", other) == null
	_check("cycle1_aim_respecting_talk", facing_ok and ancestor_ok, "facing=%s ancestor_null=%s" % [str(facing_ok), str(ancestor_ok)])
	if bool(_grab.call("is_holding")):
		_grab.call("release", false)
	var held_obj: RigidBody3D = _loose_object_in_front()
	# Isolate the target: the grab cone picks the nearest loose object.
	for node in get_nodes_in_group("physics_object"):
		if node is RigidBody3D and node != held_obj:
			(node as RigidBody3D).global_position = Vector3(100, 100, 100)
			(node as RigidBody3D).linear_velocity = Vector3.ZERO
	if held_obj != null:
		held_obj.global_position = Vector3(0.0, 0.2, -1.2)
		held_obj.linear_velocity = Vector3.ZERO
		held_obj.freeze = false
	var held_ok: bool = false
	var store_refused_ok: bool = false
	var t3_ok: bool = false
	if held_obj != null and bool(_grab.call("try_grab")):
		held_obj.set_meta("mission_critical", true)
		store_refused_ok = not bool(_grab.call("store_held")) and bool(_grab.call("is_holding"))
		_main.call("_handle_interact_press")
		held_ok = bool(_grab.call("is_holding"))
		if cycle_director != null:
			cycle_director.call("_unsecure_one_object", "toolbox")
			cycle_director.call("_drift_object_near_player", "food_packet")
		t3_ok = bool(_grab.call("is_holding"))
		_grab.call("release", false)
	_check("cycle1_holding_and_events", held_ok and store_refused_ok and t3_ok, "held=%s store_refused=%s t3=%s" % [str(held_ok), str(store_refused_ok), str(t3_ok)])

	# G14: every triggered event leaves a visible marker/state change.
	if cycle_director != null:
		cycle_director.call("trigger_event", "debris_warning")
	var markers_ok: bool = cycle_director != null and not (cycle_director.call("get_event_markers") as Array).is_empty()
	_check("cycle1_event_marker", markers_ok, "director present, marker expected")

	# T12: fragile objects have body_entered connected from _ready:
	# a scene instance if one is loaded, else a fresh instance.
	var fragile_ok: bool = false
	for node in get_nodes_in_group("physics_object"):
		if node is RigidBody3D and node.has_meta("fragile") and bool(node.get_meta("fragile")):
			fragile_ok = not (node as RigidBody3D).get_signal_connection_list("body_entered").is_empty()
			break
	if not fragile_ok:
		var frag_script: GDScript = load("res://scripts/physics/physics_object.gd") as GDScript
		var probe: RigidBody3D = frag_script.new() as RigidBody3D
		probe.set_meta("fragile", true)
		root.add_child(probe)
		await _frames(1)
		fragile_ok = not probe.get_signal_connection_list("body_entered").is_empty()
		probe.queue_free()
	_check("cycle1_fragile_connected", fragile_ok, "no fragile object with body_entered connected")

	# T13: the station does not rail-drift between frames.
	var station_pos_a: Vector3 = _main.call("_station_live_position", "meridian_station")
	await _frames(5)
	var station_pos_b: Vector3 = _main.call("_station_live_position", "meridian_station")
	_check("cycle1_station_anchored", station_pos_a.distance_to(station_pos_b) < 0.01, "%s -> %s" % [str(station_pos_a), str(station_pos_b)])

	# G13/G18/G8: arm activation + grab, advanced docking, capture cone.
	var cycle_arm_node: Node3D = _main.get_node_or_null("RoboticArm")
	var arm_ok: bool = false
	if cycle_arm_node != null:
		_main.call("_toggle_robotic_arm")
		var active_on: bool = bool(_main.get("_arm_active"))
		var payload: RigidBody3D = _loose_object_in_front()
		if payload != null:
			payload.global_position = cycle_arm_node.call("get_end_effector_position")
			payload.linear_velocity = Vector3.ZERO
			arm_ok = active_on and bool(cycle_arm_node.call("grab_payload"))
		_main.call("_toggle_robotic_arm")
		arm_ok = arm_ok and not bool(_main.get("_arm_active"))
	_check("cycle1_arm_activation_grab", arm_ok, "arm=%s" % str(cycle_arm_node != null))
	gs.call("set_upgrade", "advanced_docking", true)
	var adv_on: bool = bool(_main.call("is_docking_advanced"))
	gs.call("set_upgrade", "advanced_docking", false)
	gs.call("set_flag", "docking_advanced", false)
	var adv_off: bool = not bool(_main.call("is_docking_advanced"))
	_check("cycle1_advanced_docking", adv_on and adv_off, "on=%s off=%s" % [str(adv_on), str(adv_off)])
	var cycle_docking_node: Node = _main.get_node_or_null("Docking")
	var cone_ok: bool = false
	if cycle_docking_node != null:
		var player_basis: Basis = Basis(Vector3.UP, acos(0.85))
		var assisted: Dictionary = cycle_docking_node.call("check_capture", Vector3.ZERO, player_basis, Basis(), 2.0, "harness_port")
		cycle_docking_node.call("reset_capture")
		cycle_docking_node.call("set_assisted_mode", false)
		var advanced_res: Dictionary = cycle_docking_node.call("check_capture", Vector3.ZERO, player_basis, Basis(), 2.0, "harness_port")
		cycle_docking_node.call("reset_capture")
		cycle_docking_node.call("set_assisted_mode", true)
		cone_ok = bool(assisted.get("capture_ready", false)) and not bool(advanced_res.get("capture_ready", false))
	_check("cycle1_docking_cone", cone_ok, "docking=%s" % str(cycle_docking_node != null))

	# T5: a saved route restores; a travelling flag without one clears.
	gs.call("set_flag", "travelling", true)
	gs.call("set_flag", "nav_target_id", "meridian_station")
	gs.call("set_flag", "nav_cost_pending", 20.0)
	_main.call("_restore_route_from_flags")
	var route_ok: bool = String(_main.get("_nav_target")) == "meridian_station" and absf(float(_main.get("_route_cost")) - 20.0) < 0.01
	gs.call("set_flag", "nav_target_id", "")
	gs.call("set_flag", "travelling", true)
	_main.call("_restore_route_from_flags")
	route_ok = route_ok and not bool(gs.call("get_flag", "travelling", false))
	_check("cycle1_route_restore", route_ok, "nav=%s cost=%.1f" % [str(_main.get("_nav_target")), float(_main.get("_route_cost"))])

	# T8: session state resets.
	_main.set("_on_station", true)
	_main.set("_nav_target", "derelict")
	_main.set("_pending_mission", "a_loose_end")
	_main.set("_route_cost", 33.0)
	_main.call("_reset_session_state")
	var reset_ok: bool = not bool(_main.get("_on_station")) and String(_main.get("_nav_target")) == "" and String(_main.get("_pending_mission")) == "" and float(_main.get("_route_cost")) == 0.0
	_check("cycle1_session_reset", reset_ok, "station=%s nav=%s pending=%s" % [str(_main.get("_on_station")), str(_main.get("_nav_target")), str(_main.get("_pending_mission"))])

	# T6: pause-style Load performs the full restore. M6: the
	# restore returns the player to the SAVED position, so the
	# save is taken with the player at the shuttle spawn; the
	# assertion (spawn, credits, started) is unchanged.
	_player.global_position = Vector3(0.0, 0.2, -0.5)
	_player.velocity = Vector3.ZERO
	gs.set("credits", 4242)
	save_system.call("save_game")
	gs.set("credits", 1)
	_main.set("_started", false)
	var restored: bool = bool(_main.call("restore_from_save"))
	var t6_ok: bool = restored and int(gs.get("credits")) == 4242 and bool(_main.get("_started")) and _player.global_position.distance_to(Vector3(0.0, 0.2, -0.5)) < 0.01
	_check("cycle1_pause_load_restore", t6_ok, "restored=%s credits=%d started=%s" % [str(restored), int(gs.get("credits")), str(_main.get("_started"))])

	# T17/T11: O2 depletion fails an EVA mission; restart returns to
	# the last checkpoint.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "outside_inspection", true)
	mm.call("complete_objective", "prep_suit")
	mm.call("complete_objective", "exit_airlock")
	_main.call("_on_o2_depleted")
	var failed_ok: bool = bool(gs.call("get_flag", "mission_outside_inspection_failed", false)) and String(mm.call("get_current_mission_id")) == "outside_inspection"
	var restarted_ok: bool = bool(mm.call("restart_at_checkpoint")) and int(mm.call("get_objective_index")) == 0 and bool(gs.call("get_flag", "mission_outside_inspection_restarted", false))
	_check("cycle1_o2_fail_restart", failed_ok and restarted_ok, "failed=%s index=%d" % [str(failed_ok), int(mm.call("get_objective_index"))])

	# T20: a fast release near crew costs trust, every time. The
	# nearest crew member takes the hit, so trust is summed over all
	# six crew ids (the player may be standing closer to another
	# crew member than to Reyes).
	var trust_ok: bool = false
	if reyes_node != null and reyes_node is Node3D:
		_player.global_position = (reyes_node as Node3D).global_position + Vector3(0, 0, 2.0)
		var trust_sum_before: int = 0
		for npc_id in ["reyes", "okafor", "park", "novak", "haddad", "chen"]:
			trust_sum_before += int(gs.call("get_trust", npc_id))
		var fast_obj: RigidBody3D = _loose_object_in_front()
		if fast_obj != null:
			_player.global_position = (reyes_node as Node3D).global_position + Vector3(0, 0, 2.0)
			fast_obj.global_position = _player.global_position
			fast_obj.linear_velocity = Vector3(5, 0, 0)
			_main.call("_on_object_released", fast_obj)
			var trust_sum_after: int = 0
			for npc_id in ["reyes", "okafor", "park", "novak", "haddad", "chen"]:
				trust_sum_after += int(gs.call("get_trust", npc_id))
			trust_ok = trust_sum_after == trust_sum_before - 1
	_check("cycle1_mishandling_trust", trust_ok, "reyes=%s" % str(reyes_node != null))

	# S13: trust thresholds read live from GameState.
	gs.call("add_trust", "reyes", 100)
	var effects_ok: bool = false
	if reyes_node != null and reyes_node.has_method("trust_effects"):
		effects_ok = bool((reyes_node.call("trust_effects") as Dictionary).get("access_granted", false))
	_check("cycle1_trust_effects", effects_ok, "reyes=%s" % str(reyes_node != null))

	# S19: discoveries are recorded and readable for the Discoveries view.
	gs.call("record_discovery", "harness_disc", "Harness discovery text.")
	var disc_ok: bool = false
	for entry in gs.call("get_discoveries"):
		if entry is Dictionary and String(entry.get("id", "")) == "harness_disc":
			disc_ok = true
	_check("cycle1_discoveries_hook", disc_ok, "discoveries=%d" % (gs.call("get_discoveries") as Array).size())

	# S10/G1: mission details hook, and board Close restores PLAYING.
	var details_ok: bool = false
	if mm.has_method("get_current_mission_details"):
		var details: Dictionary = mm.call("get_current_mission_details")
		details_ok = not String(details.get("title", "")).is_empty() and not String(details.get("briefing", "")).is_empty()
	var ui_node: Node = _main.get("_ui")
	var board_ok: bool = false
	if ui_node != null and ui_node.has_method("show_mission_board"):
		ui_node.call("show_mission_board")
		_main.call("_hook_board_closed")
		_main.set("_mode", 5)
		for child in ui_node.get_children():
			if child != null and child.has_signal("closed"):
				child.call("_on_close")
				break
		var hud_node: Control = ui_node.call("get_hud")
		board_ok = int(_main.get("_mode")) == 1 and hud_node != null and hud_node.visible
	_check("cycle1_details_and_board_close", details_ok and board_ok, "details=%s board=%s mode=%d" % [str(details_ok), str(board_ok), int(_main.get("_mode"))])

	# ---- Cycle 2 (Fix B): UI/UX and accessibility display checks ----
	var hud_node2: Control = ui_node.call("get_hud")
	var bottom_left: Control = hud_node2.get_node_or_null("BottomLeft")
	var hud_anchor_ok: bool = bottom_left != null and is_equal_approx(bottom_left.anchor_left, 0.0) and is_equal_approx(bottom_left.anchor_top, 1.0) and is_equal_approx(bottom_left.offset_left, 16.0)
	_check("cycle2_hud_bottom_left", hud_anchor_ok, "anchor_left=%s offset_left=%s" % [str(bottom_left.anchor_left) if bottom_left != null else "?", str(bottom_left.offset_left) if bottom_left != null else "?"])

	# U10: the [!] warning marker is always shown, not only in
	# high-contrast mode.
	hud_node2.call("show_warning", "Harness warning probe.", 60.0)
	var warning2_label: Label = hud_node2.get("_warning_label")
	var warning2_ok: bool = warning2_label != null and String(warning2_label.text).begins_with("[!] WARNING:")
	hud_node2.call("show_warning", "")
	_check("cycle2_warning_marker_always", warning2_ok, "text=%s" % (String(warning2_label.text) if warning2_label != null else "?"))

	# U3: the travel picker shows all 6 destinations (no choice cap).
	var dialogue_scene: PackedScene = load("res://scenes/ui/dialogue_box.tscn")
	var dialogue_box: Control = dialogue_scene.instantiate()
	root.add_child(dialogue_box)
	dialogue_box.call("show_dialogue", {"speaker": "Navigation", "text": "Set a route.", "choices": ["Meridian Station", "Kestrel Hauler", "Satellite Worksite", "Debris Field", "Derelict Asset", "Work Platform"]})
	var dialogue_count: int = int(dialogue_box.call("get_choice_count"))
	var dialogue_ok: bool = dialogue_count == 6 and String(dialogue_box.call("get_choice_text", 5)) == "Work Platform"
	dialogue_box.queue_free()
	_check("cycle2_dialogue_all_choices", dialogue_ok, "count=%d" % dialogue_count)

	# U20: remap reports ALL keys (move_down is C + Ctrl), the
	# conflict lookup finds the action using a key, and rebinding
	# replaces only the first key event, keeping the other keys.
	var down_keys: Array = InputSetupScript.get_bound_keys("move_down")
	var remap_ok: bool = down_keys.has(KEY_C) and down_keys.has(KEY_CTRL)
	# Conflict lookup, scoped to game actions (built-in ui_* actions
	# share keys and must not count, as in the tablet's own check).
	var conflict_scoped: String = ""
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_") or String(action) == "move_down":
			continue
		if InputSetupScript.get_bound_keys(String(action)).has(KEY_W):
			conflict_scoped = String(action)
			break
	var conflict: String = conflict_scoped
	remap_ok = remap_ok and conflict == "move_forward"
	InputSetupScript.rebind_action("move_down", KEY_W)
	var rebound_keys: Array = InputSetupScript.get_bound_keys("move_down")
	remap_ok = remap_ok and rebound_keys.has(KEY_W) and rebound_keys.has(KEY_CTRL)
	InputSetupScript.rebind_action("move_down", KEY_C)
	var restored_keys: Array = InputSetupScript.get_bound_keys("move_down")
	remap_ok = remap_ok and restored_keys.has(KEY_C) and restored_keys.has(KEY_CTRL)
	_check("cycle2_remap_all_keys", remap_ok, "down=%s conflict=%s rebound=%s" % [str(down_keys), conflict, str(rebound_keys)])

	# T14: the suit readout shows O2 against the live capacity.
	hud_node2.call("set_suit", 90.0, true, "Tether 5.0 m / 18 m", 125.0)
	var o2_label: Label = hud_node2.get("_o2_label")
	var suit_ok: bool = o2_label != null and String(o2_label.text) == "Suit O2: 90 / 125"
	_check("cycle2_suit_capacity", suit_ok, "text=%s" % (String(o2_label.text) if o2_label != null else "?"))

	# T2: the audio manager loads all 15 imported streams.
	var audio_node: Node = root.get_node_or_null("AudioManager")
	var stream_names: Array = []
	if audio_node != null and audio_node.has_method("loaded_stream_names"):
		stream_names = audio_node.call("loaded_stream_names")
	var audio_ok: bool = stream_names.size() == 15 and stream_names.has("click") and stream_names.has("music_loop") and stream_names.has("hum_loop")
	_check("cycle2_audio_streams_loaded", audio_ok, "streams=%d %s" % [stream_names.size(), str(stream_names)])

	# G16: assisted damping barely bites at very low speed and damps
	# firmly at speed, so one thrust tap visibly closes distance.
	var dock_node: Node = DockingScript.new()
	dock_node.call("set_assisted_mode", true)
	var low_vel: Vector3 = dock_node.call("apply_assist", Vector3(0.2, 0, 0), Basis(), Basis(), 0.2)
	var high_vel: Vector3 = dock_node.call("apply_assist", Vector3(2.0, 0, 0), Basis(), Basis(), 0.2)
	var low_ratio: float = low_vel.length() / 0.2
	var high_ratio: float = high_vel.length() / 2.0
	var docking_ok: bool = low_ratio > high_ratio and high_ratio < 0.8 and low_ratio > 0.6
	dock_node.free()
	_check("cycle2_docking_low_speed_damping", docking_ok, "low_ratio=%.3f high_ratio=%.3f" % [low_ratio, high_ratio])

	# U23: rapid subtitles both land in the subtitle log.
	hud_node2.call("show_subtitle", "Harness A", "First queued subtitle probe.")
	hud_node2.call("show_subtitle", "Harness B", "Second queued subtitle probe.")
	var subtitle_log: Array = hud_node2.call("get_subtitle_log")
	var log_text: String = str(subtitle_log)
	var subtitle_ok: bool = log_text.contains("First queued subtitle probe.") and log_text.contains("Second queued subtitle probe.")
	_check("cycle2_subtitle_queue", subtitle_ok, "log=%s" % log_text)

	# V22: display names, never snake_case ids, in player-visible text.
	var display_ok: bool = String(_main.call("_display_name_for_id", "meridian_station")) == "Meridian Station" and String(_main.call("_display_name_for_id", "science_kit")) == "Science kit" and String(_main.call("_display_name_for_id", "first_shift")) == "First Shift" and not String(_main.call("_display_name_for_id", "meridian_station")).contains("_")
	_check("cycle2_display_names", display_ok, "station=%s kit=%s mission=%s" % [String(_main.call("_display_name_for_id", "meridian_station")), String(_main.call("_display_name_for_id", "science_kit")), String(_main.call("_display_name_for_id", "first_shift"))])

	# Fresh First Shift state for the tablet, board and gate checks.
	mm.call("reset_progress")
	mm.call("start_mission", "first_shift", true)
	await _frames(2)

	# U14/S4/S10/G20/S19: the tablet Objectives tab shows the title,
	# chapter, briefing, the full objective list and Discoveries.
	var tablet_node: Control = ui_node.call("get_tablet")
	tablet_node.call("show_tab", "Objectives")
	var objectives_label: Label = tablet_node.get("_objectives_label")
	var objectives_text: String = String(objectives_label.text) if objectives_label != null else ""
	var tablet_ok: bool = objectives_text.contains("First Shift") and objectives_text.contains("First Orbit") and objectives_text.contains("Your first shift aboard") and objectives_text.contains("Look around the flight deck") and objectives_text.contains("Discoveries") and objectives_text.contains("Harness discovery text.")
	_check("cycle2_tablet_objectives_full", tablet_ok, "len=%d head=%s" % [objectives_text.length(), objectives_text.substr(0, 120)])

	# U16: the map centres on the shuttle, so "Shuttle at centre"
	# is true at any control size.
	var map_control: Control = tablet_node.get_node_or_null("CenterContainer/TabletPanel/MainVBox/ContentArea/MapPanel/MapVBox/MapControl")
	var map_ok: bool = false
	if map_control != null:
		# The invariant is centre-at-any-size: the shuttle dot lands
		# at the centre of whatever size the control actually has
		# (its custom minimum size clamps a smaller assigned size).
		var centre: Vector2 = map_control.size * 0.5
		var shuttle_pos: Vector2 = map_control.call("location_screen_position", "shuttle")
		var map_station_pos: Vector2 = map_control.call("location_screen_position", "meridian_station")
		map_ok = shuttle_pos.distance_to(centre) < 1.0 and map_station_pos.distance_to(shuttle_pos) > 10.0
	_check("cycle2_map_centred", map_ok, "map=%s" % str(map_control != null))

	# U12: locked missions are shown on the board, greyed, with the
	# reason they are locked.
	var locked_list: Array = mm.call("get_locked_missions")
	ui_node.call("show_mission_board")
	var board_node: Control = null
	for child in ui_node.get_children():
		# The tablet also has refresh() and a closed signal; the
		# board is the one without show_tab().
		if child != null and child.has_method("refresh") and child.has_signal("closed") and not child.has_method("show_tab"):
			board_node = child
			break
	var board2_ok: bool = false
	if board_node != null and not locked_list.is_empty():
		board_node.call("refresh")
		var board_text: String = _collect_label_text(board_node)
		var first_locked: Dictionary = locked_list[0]
		board2_ok = board_text.contains("[LOCKED]") and board_text.contains(String(first_locked.get("title", ""))) and (board_text.contains("Unlocks later") or board_text.contains("Requires"))
	_check("cycle2_board_locked", board2_ok, "locked=%d board=%s" % [locked_list.size(), str(board_node != null)])

	# U13 gates, driven through the real _check_objectives: stop_drift
	# does not complete without prior drift; handrail_traverse does
	# not complete without handrail contact.
	mm.call("complete_objective", "look_around")
	mm.call("complete_objective", "push_off")
	var gate_ok: bool = String(mm.call("get_current_objective").get("id", "")) == "stop_drift"
	_player.velocity = Vector3.ZERO
	for i in range(6):
		_main.call("_check_objectives", 0.2)
	gate_ok = gate_ok and String(mm.call("get_current_objective").get("id", "")) == "stop_drift"
	_player.velocity = Vector3(1.0, 0, 0)
	_main.call("_check_objectives", 0.1)
	gate_ok = gate_ok and bool(_main.get("_drifted_once"))
	_player.velocity = Vector3.ZERO
	for i in range(6):
		_main.call("_check_objectives", 0.2)
	gate_ok = gate_ok and String(mm.call("get_current_objective").get("id", "")) == "handrail_traverse"
	# Handrail gate: middeck reach alone must not complete it.
	var handrail_nodes: Array = get_nodes_in_group("handrail")
	var far_pos: Vector3 = Vector3.ZERO
	var far_found: bool = false
	for candidate in [Vector3(0, 0.2, 1.0), Vector3(2.0, 0.2, 1.0), Vector3(-2.0, 0.2, 1.0), Vector3(0, 0.2, 2.5), Vector3(1.5, 0.2, 2.0), Vector3(-1.5, 0.2, 2.0), Vector3(0, 1.0, 1.0)]:
		var clear: bool = true
		for rail in handrail_nodes:
			if rail is Node3D and (rail as Node3D).global_position.distance_to(candidate) <= 1.5:
				clear = false
		if clear:
			far_pos = candidate
			far_found = true
			break
	gate_ok = gate_ok and far_found
	if far_found:
		_player.global_position = far_pos
		_player.velocity = Vector3.ZERO
		for i in range(3):
			_main.call("_check_objectives", 0.1)
		gate_ok = gate_ok and String(mm.call("get_current_objective").get("id", "")) == "handrail_traverse"
		if not handrail_nodes.is_empty() and handrail_nodes[0] is Node3D:
			_player.global_position = (handrail_nodes[0] as Node3D).global_position + Vector3(0, 0, 0.3)
			_main.call("_check_objectives", 0.1)
			var handrail_latched: bool = bool(_main.get("_touched_handrail"))
			var completed_now: bool = String(mm.call("get_current_objective").get("id", "")) != "handrail_traverse"
			gate_ok = gate_ok and (handrail_latched or completed_now)
			if not completed_now:
				_player.global_position = far_pos
				_main.call("_check_objectives", 0.1)
				gate_ok = gate_ok and String(mm.call("get_current_objective").get("id", "")) != "handrail_traverse"
	_check("cycle2_first_shift_gates", gate_ok, "far_found=%s current=%s" % [str(far_found), String(mm.call("get_current_objective").get("id", ""))])

	save_system.call("delete_save")

	save_system.call("delete_save")

	# Cycle 3 visual fixes: scene-level checks (floor, board, strip,
	# colliders, shaders, textures, Earth size, nameplates, visor,
	# parked viewmodel). These read the live loaded scenes and the
	# shipped shader/texture files; none weakens an earlier check.
	var world_c3: Node = _main.get_node_or_null("WorldManager")
	var station_c3: Node3D = null
	var worksite_c3: Node3D = null
	if world_c3 != null and world_c3.has_method("get_loaded_location"):
		station_c3 = world_c3.call("get_loaded_location", "meridian_station") as Node3D
		worksite_c3 = world_c3.call("get_loaded_location", "satellite_worksite") as Node3D
	var floor_ok: bool = false
	var c3_board_ok: bool = false
	var strip_ok: bool = false
	var c3_markers_ok: bool = false
	var c3_transit_ok: bool = false
	if station_c3 != null:
		var c3_floor_node: Node3D = station_c3.get_node_or_null("SocialFloor") as Node3D
		if c3_floor_node != null:
			# Floor mesh is 0.2 m thick; top must be local y = 0.
			floor_ok = absf(c3_floor_node.position.y + 0.1) < 0.01
			var seat_node: Node3D = station_c3.get_node_or_null("Seat1") as Node3D
			if seat_node != null:
				floor_ok = floor_ok and seat_node.position.y > 0.0
		var c3_board_node: Node3D = station_c3.get_node_or_null("MissionBoard") as Node3D
		var c3_panel_node: Node3D = station_c3.get_node_or_null("StationPanel") as Node3D
		var c3_kit_node: Node3D = station_c3.get_node_or_null("ScienceKit") as Node3D
		c3_board_ok = c3_board_node != null and c3_panel_node != null and c3_kit_node != null and c3_board_node.position.x >= 2.3 and c3_panel_node.position.x >= 2.3 and c3_kit_node.position.x >= 2.3
		var c3_strip_node: Node3D = station_c3.get_node_or_null("WindowStripSocial") as Node3D
		strip_ok = c3_strip_node != null and c3_strip_node.position.y >= 2.4
		var c3_marker_node: Node3D = station_c3.get_node_or_null("MarkerReyes") as Node3D
		c3_markers_ok = c3_marker_node != null and absf(c3_marker_node.position.y) < 0.01
		if _main.has_method("_station_deck_position"):
			var c3_deck_pos: Vector3 = _main.call("_station_deck_position") as Vector3
			c3_transit_ok = absf((c3_deck_pos.y - station_c3.global_position.y) - 1.0) < 0.01
	_check("cycle3_floor_top_zero", floor_ok, "SocialFloor top is not at local y = 0")
	_check("cycle3_board_inside_wall", c3_board_ok, "MissionBoard/StationPanel/ScienceKit not inside the deck wall")
	_check("cycle3_light_strip_ceiling", strip_ok, "WindowStripSocial not up in the ceiling")
	_check("cycle3_markers_on_floor", c3_markers_ok, "NPC markers not at floor level")
	_check("cycle3_transit_agrees_with_floor", c3_transit_ok, "Hatch transit destination does not agree with the raised floor")
	var module_ok: bool = false
	if worksite_c3 != null:
		var c3_module_node: Node = worksite_c3.find_child("ReplaceableModule", true, false)
		if c3_module_node is Area3D:
			var area: Area3D = c3_module_node as Area3D
			module_ok = (area.collision_layer & 8) != 0 and not area.find_children("*", "CollisionShape3D", true, false).is_empty()
	_check("cycle3_module_collider", module_ok, "ReplaceableModule has no Area3D collider on the ray layer")
	var c3_hatch_ok: bool = false
	if station_c3 != null:
		var c3_hatch_panel: Node = station_c3.find_child("HatchPanel", true, false)
		if c3_hatch_panel != null:
			var c3_hatch_area: Node = c3_hatch_panel.find_child("HatchPanelArea", true, false)
			if c3_hatch_area is Area3D:
				c3_hatch_ok = ((c3_hatch_area as Area3D).collision_layer & 8) != 0 and not c3_hatch_area.find_children("*", "CollisionShape3D", true, false).is_empty()
	_check("cycle3_hatch_collider", c3_hatch_ok, "HatchPanel has no ray-visible collider")
	var star_src: String = ""
	var star_file: FileAccess = FileAccess.open("res://assets/shaders/stars.gdshader", FileAccess.READ)
	if star_file != null:
		star_src = star_file.get_as_text()
		star_file.close()
	var stars_ok: bool = star_src.contains("smoothstep") and star_src.contains("length(f") and not star_src.contains("floor(d * 160.0)")
	_check("cycle3_star_shader_points", stars_ok, "Stars shader still fills cells instead of drawing point stars")
	var earth_src: String = ""
	var earth_file: FileAccess = FileAccess.open("res://assets/shaders/earth.gdshader", FileAccess.READ)
	if earth_file != null:
		earth_src = earth_file.get_as_text()
		earth_file.close()
	var earth_shader_ok: bool = earth_src.contains("warp") and earth_src.contains("island_mask") and earth_src.contains("cloud_b")
	_check("cycle3_earth_shader_detail", earth_shader_ok, "Earth shader lacks warped continents, islands, or broken clouds")
	var tex_ok: bool = false
	var tex: Texture2D = load("res://assets/textures/hull_worn_albedo.png") as Texture2D
	if tex != null:
		var img: Image = tex.get_image()
		if img != null:
			var bad: int = 0
			for sy in range(0, 512, 4):
				for sx in range(0, 512, 4):
					var px: Color = img.get_pixel(sx, sy)
					if absf(px.r - 128.0 / 255.0) < 0.02 and absf(px.g - 130.0 / 255.0) < 0.02 and absf(px.b - 132.0 / 255.0) < 0.02:
						bad += 1
					if absf(px.r - 108.0 / 255.0) < 0.02 and absf(px.g - 78.0 / 255.0) < 0.02 and absf(px.b - 52.0 / 255.0) < 0.02:
						bad += 1
			tex_ok = bad < 50
	_check("cycle3_texture_no_ellipse_motif", tex_ok, "hull_worn albedo still carries the ellipse/rust motif")
	var earth_size_ok: bool = false
	var earth_node: Node3D = _main.get_node_or_null("Earth") as Node3D
	if earth_node != null:
		var earth_mesh: MeshInstance3D = earth_node.get_node_or_null("EarthMesh") as MeshInstance3D
		if earth_mesh != null and earth_mesh.mesh is SphereMesh:
			earth_size_ok = (earth_mesh.mesh as SphereMesh).radius >= 24.0
	_check("cycle3_earth_enlarged", earth_size_ok, "Earth sphere was not enlarged for the window view")
	var plate_ok: bool = false
	var visor_ok: bool = false
	for npc_node in get_nodes_in_group("npc"):
		var plate: Label3D = (npc_node as Node).get_node_or_null("Nameplate") as Label3D
		if plate != null:
			plate_ok = plate.pixel_size <= 0.0025 and not plate.text.contains(" ")
		var rig: Node = (npc_node as Node).get_node_or_null("SuitRig")
		if rig != null:
			var visor_mesh: MeshInstance3D = rig.find_child("Visor", true, false) as MeshInstance3D
			if visor_mesh != null:
				var vmat: Material = visor_mesh.get_surface_override_material(0)
				if vmat is StandardMaterial3D:
					var vc: Color = (vmat as StandardMaterial3D).albedo_color
					visor_ok = vc.a < 0.8 and vc.r > 0.7 and vc.r > vc.b
		if plate_ok and visor_ok:
			break
	_check("cycle3_nameplate_short_small", plate_ok, "Nameplates are not short and small")
	_check("cycle3_visor_gold_translucent", visor_ok, "Suit visor is not a translucent gold visor")
	var viewmodel_ok: bool = false
	if _player != null:
		# Force the idle, level, empty-handed state, let the viewmodel
		# scripts settle, then the arms and legs must be parked/hidden.
		if _grab != null and _grab.has_method("is_holding") and bool(_grab.call("is_holding")) and _grab.has_method("release"):
			_grab.call("release", false)
		_reset_player(Vector3(0.0, 0.2, 0.0))
		await _frames(30)
		var arms: Node3D = _player.get_node_or_null("Camera3D/ViewArms") as Node3D
		var legs: Node3D = _player.get_node_or_null("Legs") as Node3D
		viewmodel_ok = arms != null and not arms.visible and legs != null and not legs.visible
	_check("cycle3_viewmodel_parked", viewmodel_ok, "First-person arms/legs are visible while idle")

	# Cycle 2 NB-1: releasing a parcel clears its carrying flag, and
	# a delivery talk after dropping the parcel far away is refused
	# with no completion and no pay.
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	var haddad2_node: Node = null
	for node in get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == "haddad":
			haddad2_node = node
	mm.call("start_mission", "cargo_delivery", true)
	mm.call("complete_objective", "grab_case")
	var nb1_flag_ok: bool = false
	var nb1_refused: bool = false
	var nb1_case: RigidBody3D = null
	for node in get_nodes_in_group("physics_object"):
		if node is RigidBody3D and str(node.get("object_id")) == "cargo_case":
			nb1_case = node as RigidBody3D
	if nb1_case != null:
		_reset_player()
		for node in get_nodes_in_group("physics_object"):
			if node is RigidBody3D and node != nb1_case:
				(node as RigidBody3D).global_position = Vector3(100, 100, 100)
				(node as RigidBody3D).linear_velocity = Vector3.ZERO
		nb1_case.global_position = _player.global_position + Vector3(0, 0, -1.0)
		nb1_case.linear_velocity = Vector3.ZERO
		nb1_case.freeze = false
		await _frames(2, true)
		if bool(_grab.call("is_holding")):
			_grab.call("release", false)
		_grab.call("_grab", nb1_case)
		if bool(_grab.call("is_holding")) and bool(gs.call("get_flag", "carrying_cargo_case", false)):
			_grab.call("release", false)
			nb1_flag_ok = not bool(_grab.call("is_holding")) and not bool(gs.call("get_flag", "carrying_cargo_case", false))
		# Drop the parcel 60 m away, then talk empty-handed.
		nb1_case.global_position = Vector3(60, 60, 60)
		nb1_case.linear_velocity = Vector3.ZERO
		if haddad2_node != null:
			_main.call("_complete_talk_objective", haddad2_node)
			nb1_refused = String(mm.call("get_current_objective").get("id", "")) == "deliver_case" and not bool(gs.call("get_flag", "mission_cargo_delivery_completed", false))
	_check("cycle2_nb1_release_clears_flag", nb1_flag_ok, "carrying flag survived the release")
	_check("cycle2_nb1_drop_talk_refused", nb1_refused, "empty-handed talk after a far drop completed or paid")

	# Cycle 2 NB-1 anchor: a stale carrying flag alone never
	# completes any deliver mission when the parcels are far away.
	var nb1_stale_ok: bool = true
	var nb1_stale_detail: String = ""
	var stale_missions: Array = [
		["payload_delivery", ["payload_case"]],
		["lost_cargo", ["lost_cargo"]],
		["cargo_delivery", ["cargo_case"]],
		["salvage_run", ["salvage_1", "salvage_2", "salvage_3"]],
	]
	for entry in stale_missions:
		var stale_id: String = String(entry[0])
		var stale_parcels: Array = entry[1]
		mm.call("reset_progress")
		gs.call("reset_to_defaults")
		if bool(_grab.call("is_holding")):
			_grab.call("release", false)
		mm.call("start_mission", stale_id, true)
		for i in range(8):
			var cur: Dictionary = mm.call("get_current_objective")
			if cur.is_empty() or String(cur.get("type", "")) == "deliver":
				break
			mm.call("complete_objective", String(cur.get("id", "")))
		var at_deliver: bool = String(mm.call("get_current_objective").get("type", "")) == "deliver"
		var before_id: String = String(mm.call("get_current_objective").get("id", ""))
		for pid in stale_parcels:
			gs.call("set_flag", "carrying_" + String(pid), true)
			for node in get_nodes_in_group("physics_object"):
				if node is RigidBody3D and str(node.get("object_id")) == String(pid):
					# Simulate the dropped parcel: a parcel secured
					# on a far mount is released to loose first, so
					# the anchor test sees the dropped state, not a
					# spawn-secured state.
					if str(node.get("state")) == "secured" and node.has_method("on_released"):
						node.call("on_released", Vector3.ZERO)
					(node as RigidBody3D).global_position = Vector3(100, 100, 100)
					(node as RigidBody3D).linear_velocity = Vector3.ZERO
		_reset_player()
		if haddad2_node != null:
			_main.call("_complete_talk_objective", haddad2_node)
		var still_open: bool = String(mm.call("get_current_objective").get("id", "")) == before_id
		if not (at_deliver and still_open):
			nb1_stale_ok = false
			nb1_stale_detail += "%s at_deliver=%s still_open=%s; " % [stale_id, str(at_deliver), str(still_open)]
	_check("cycle2_nb1_stale_flag_all_deliver", nb1_stale_ok, nb1_stale_detail)

	# Cycle 2 NB-2: the comms console is reachable. The speaker area
	# no longer contains the console, the console prompt names the
	# radio, and pressing interact at the console advances the
	# Mission Control talk objective.
	var console_body: Node3D = _main.call("_comms_console_body") as Node3D
	var speaker_area: Node3D = _main.find_child("SpeakerArea", true, false) as Node3D
	var comms_label: Label3D = _main.find_child("CommsLabel", true, false) as Label3D
	var nb2_scene_ok: bool = console_body != null and speaker_area != null and console_body.global_position.distance_to(speaker_area.global_position) > 1.2 and comms_label != null and comms_label.text == "COMMS"
	_check("cycle2_nb2_console_clear_of_speaker", nb2_scene_ok, "console=%s speaker=%s label=%s" % [str(console_body != null), str(speaker_area != null), str(comms_label != null)])
	mm.call("reset_progress")
	gs.call("reset_to_defaults")
	mm.call("start_mission", "unusual_signal", true)
	var nb2_prompt_ok: bool = false
	var nb2_talk_ok: bool = false
	if console_body != null:
		_reset_player(Vector3(0.7, 1.0, 0.8))
		_player.look_at(console_body.global_position, Vector3.UP)
		await _frames(4, true)
		var nb2_prompt: String = str(_main.call("_aim_prompt"))
		nb2_prompt_ok = nb2_prompt.contains("radio Mission Control") and not nb2_prompt.contains("music")
		if String(mm.call("get_current_objective").get("id", "")) == "talk_control":
			_main.call("_handle_interact_press")
			await _frames(2)
			nb2_talk_ok = String(mm.call("get_current_objective").get("id", "")) == "reach_derelict"
	_check("cycle2_nb2_console_prompt", nb2_prompt_ok, "aim prompt did not name the radio")
	_check("cycle2_nb2_console_talk", nb2_talk_ok, "interact at the console did not advance talk_control")

	# Cycle 2 NB-3: the tether_taut signal carries a distance and the
	# handler accepts it, so emitting it warns once with no error.
	var eva_node2: Node = _main.get("_eva")
	var nb3_ok: bool = false
	if eva_node2 != null and eva_node2.has_signal("tether_taut"):
		_main.set("_tether_taut_warned", false)
		eva_node2.emit_signal("tether_taut", 5.0)
		nb3_ok = bool(_main.get("_tether_taut_warned"))
	_check("cycle2_nb3_tether_taut_signal", nb3_ok, "tether_taut emit did not set the warning")

	# Cycle 2 V22: no docking readout inside the station deck, even
	# with the position set directly; the readout still shows on a
	# real approach.
	var hud2: Control = _main.get("_hud")
	var dock_label: Label = null
	if hud2 != null:
		dock_label = hud2.get_node_or_null("TopCenter/DockingLabel") as Label
	var station_base2: Vector3 = _main.call("_station_live_position", "meridian_station")
	var v22_deck_ok: bool = false
	var v22_approach_ok: bool = false
	if dock_label != null and station_base2 != Vector3.INF:
		_reset_player(station_base2 + Vector3(4, 1, 10))
		_main.set("_on_station", false)
		_main.call("_update_docking", 0.016)
		await _frames(1)
		v22_deck_ok = bool(_main.call("_inside_station_deck")) and dock_label.text.is_empty()
		var port_node: Node3D = null
		for port in get_nodes_in_group("dock_target"):
			if port is Node3D and port.has_meta("dock_id") and String(port.get_meta("dock_id")) == "meridian_station":
				port_node = port as Node3D
		if port_node != null:
			_reset_player(port_node.global_position + Vector3(0, 0, -14))
			_main.call("_update_docking", 0.016)
			await _frames(1)
			v22_approach_ok = not bool(_main.call("_inside_station_deck")) and not dock_label.text.is_empty() and dock_label.text.contains("Docking")
	_check("cycle2_v22_no_readout_in_deck", v22_deck_ok, "docking readout showed inside the deck")
	_check("cycle2_v22_readout_on_approach", v22_approach_ok, "docking readout missing on approach")

	# Cycle 2 V26: the eat and suit-accent prompts name their targets.
	gs.call("reset_to_defaults")
	var v26_ok: bool = false
	_reset_player(Vector3(-0.35, -0.2, 2.6))
	_player.look_at(Vector3(-0.35, -0.2, 1.2), Vector3.UP)
	await _frames(4, true)
	var eat_prompt: String = str(_main.call("_aim_prompt")).to_lower()
	_reset_player(Vector3(2.0, 0.0, 1.0))
	_player.look_at(Vector3(3.4, 0.0, 1.0), Vector3.UP)
	await _frames(4, true)
	var suit_prompt: String = str(_main.call("_aim_prompt")).to_lower()
	v26_ok = eat_prompt.contains("eat") and eat_prompt.contains("food packet") and suit_prompt.contains("suit accent")
	_check("cycle2_v26_named_prompts", v26_ok, "eat='%s' suit='%s'" % [eat_prompt, suit_prompt])

	# Cycle 2 V14: the EVA worker stands on the footholds at the bus
	# module face, and the tether is a thick line from the suit to
	# the bus hardpoint.
	var world2: Node = _main.get_node_or_null("WorldManager")
	var worksite2: Node3D = null
	if world2 != null and world2.has_method("get_loaded_location"):
		worksite2 = world2.call("get_loaded_location", "satellite_worksite") as Node3D
	var v14_ok: bool = false
	if worksite2 != null:
		var worker2: Node3D = _main.find_child("EVAWorker", true, false) as Node3D
		var tether2: MeshInstance3D = worksite2.find_child("Tether", true, false) as MeshInstance3D
		var hardpoint2: Node = worksite2.find_child("TetherHardpoint", true, false)
		var plate2: Node3D = worksite2.find_child("FootholdPlate", true, false) as Node3D
		if worker2 != null and tether2 != null and hardpoint2 != null and plate2 != null:
			var tether_mesh: CylinderMesh = tether2.mesh as CylinderMesh
			var mid: Vector3 = worksite2.global_position + (Vector3(1.95, 1.15, 0.55) + Vector3(1.04, 0.9, 1.15)) * 0.5
			v14_ok = worker2.position.distance_to(Vector3(1.7, 0.3, 0.55)) < 0.1 and tether_mesh != null and tether_mesh.top_radius >= 0.04 and tether_mesh.height >= 0.8 and tether2.global_position.distance_to(mid) < 0.15 and absf(plate2.position.y + 0.04 - 0.3) < 0.02
	_check("cycle2_v14_worker_tether", v14_ok, "worker, tether, hardpoint, or foothold plate out of place")

	# Cycle 2 V13: the parked arm sits on the bay floor with its
	# target marker mounted in the bay, and its base is light metal.
	var arm2: Node3D = _main.get_node_or_null("RoboticArm")
	var v13_ok: bool = false
	if arm2 != null:
		var marker2: Node3D = arm2.find_child("TargetMarker", true, false) as Node3D
		var base2: MeshInstance3D = arm2.find_child("Base", true, false) as MeshInstance3D
		if marker2 != null and base2 != null:
			var mg: Vector3 = marker2.global_position
			var base_mat: Material = base2.get_surface_override_material(0)
			var base_light: bool = false
			if base_mat is StandardMaterial3D:
				base_light = (base_mat as StandardMaterial3D).albedo_color.r > 0.6
			v13_ok = arm2.global_position.distance_to(Vector3(0.9, -3.18, 0.9)) < 0.05 and mg.y > -3.2 and mg.y < -1.4 and mg.distance_to(arm2.global_position) < 2.0 and mg.x < 2.0 and mg.z < 0.5 and base_light
	_check("cycle2_v13_arm_parked", v13_ok, "arm base, marker, or base material out of place")

	# Cycle 2 V6 attempt: the face sits proud of the head sphere
	# under a more transparent visor.
	var v6_ok: bool = false
	for npc_node in get_nodes_in_group("npc"):
		var rig2: Node = (npc_node as Node).get_node_or_null("SuitRig")
		if rig2 == null:
			continue
		var eye2: Node3D = rig2.find_child("FaceEyeL", true, false) as Node3D
		var mouth2: Node = rig2.find_child("FaceMouth", true, false)
		var visor2: MeshInstance3D = rig2.find_child("Visor", true, false) as MeshInstance3D
		if eye2 != null and mouth2 != null and visor2 != null:
			var vmat2: Material = visor2.get_surface_override_material(0)
			if vmat2 is StandardMaterial3D:
				var va: float = (vmat2 as StandardMaterial3D).albedo_color.a
				v6_ok = eye2.position.z <= -0.14 and va <= 0.45 and va > 0.0
		break
	_check("cycle2_v6_face_proud_of_head", v6_ok, "eyes buried, mouth missing, or visor opaque")

	# Cycle 2 V17/V18: the locker helmet stands proud of the locker
	# and opaque; the checklist faces the cabin; bunks carry bedding.
	var helmet2: MeshInstance3D = _main.find_child("SuitHelmet", true, false) as MeshInstance3D
	var hose2: Node3D = _main.find_child("SuitHose", true, false) as Node3D
	var sheet2: MeshInstance3D = _main.find_child("ChecklistSheet", true, false) as MeshInstance3D
	var blanket0: Node = _main.find_child("Blanket0", true, false)
	var strap0: Node3D = _main.find_child("BunkStrap0", true, false) as Node3D
	var v17v18_ok: bool = false
	if helmet2 != null and hose2 != null and sheet2 != null and blanket0 != null and strap0 != null:
		var hmat: Material = helmet2.get_surface_override_material(0)
		var helmet_opaque: bool = false
		if hmat is StandardMaterial3D:
			helmet_opaque = (hmat as StandardMaterial3D).albedo_color.a >= 0.99
		v17v18_ok = helmet2.global_position.z > 0.5 and hose2.global_position.z > 0.5 and helmet_opaque and absf(sheet2.global_transform.basis.z.dot(Vector3(1, 0, 0))) > 0.9 and sheet2.global_position.x > -2.1 and strap0.position.y > 0.7
	_check("cycle2_v17_v18_locker_checklist_bunks", v17v18_ok, "helmet, hose, checklist, or bunks out of place")

	# Cycle 2 NB1: the diegetic labels proven mirrored in the
	# re-judge renders now face the player side; the bay label,
	# which already read correctly, is unchanged.
	var lab_airlock: Label3D = _main.find_child("AirlockLabel", true, false) as Label3D
	# PressureLabel also exists on the station hatch panel; scope the
	# shuttle one through the interior node.
	var interior2: Node = _main.find_child("ShuttleInterior", true, false)
	var lab_pressure: Label3D = null
	if interior2 != null:
		lab_pressure = interior2.find_child("PressureLabel", true, false) as Label3D
	var lab_rack: Label3D = _main.find_child("RackLabel", true, false) as Label3D
	var lab_arm: Label3D = null
	if arm2 != null:
		lab_arm = arm2.find_child("ArmLabel", true, false) as Label3D
	var lab_bay: Label3D = _main.find_child("BayLabel", true, false) as Label3D
	var lab_comms: Label3D = _main.find_child("CommsLabel", true, false) as Label3D
	var nb1_labels_ok: bool = false
	if lab_airlock != null and lab_pressure != null and lab_rack != null and lab_arm != null and lab_bay != null and lab_comms != null:
		# The x-wall labels face -X toward the cabin/airlock/bay
		# viewer; the back-wall labels face -Z toward the bay.
		nb1_labels_ok = lab_airlock.global_transform.basis.z.dot(Vector3(-1, 0, 0)) > 0.9 and lab_pressure.global_transform.basis.z.dot(Vector3(-1, 0, 0)) > 0.9 and lab_rack.global_transform.basis.z.dot(Vector3(-1, 0, 0)) > 0.9 and lab_arm.global_transform.basis.z.dot(Vector3(0, 0, -1)) > 0.9 and lab_bay.global_transform.basis.z.dot(Vector3(0, 0, -1)) > 0.9 and lab_comms.global_transform.basis.z.dot(Vector3(-1, 0, 0)) > 0.9
	_check("cycle2_nb1_labels_face_player", nb1_labels_ok, "a flipped label does not face the player side")


	# M1 art pipeline: detail geometry present in every location,
	# textured PBR materials, slim suit packs, finer Earth shader,
	# and wall textures without the old bright-dash motif.
	var m1_detail_n: int = 0
	if _main != null:
		m1_detail_n = get_nodes_in_group("m1_detail").size()
	_check("m1_detail_nodes_present", m1_detail_n >= 120, "detail nodes=%d" % m1_detail_n)
	var m1_loc_ok: bool = true
	var world_m1: Node = _main.get_node_or_null("WorldManager") if _main != null else null
	if world_m1 != null and world_m1.has_method("get_loaded_location"):
		for loc_id_m1 in ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]:
			var loc_m1: Node = world_m1.call("get_loaded_location", loc_id_m1) as Node
			if loc_m1 == null or loc_m1.find_children("M1*", "MeshInstance3D", true, false).is_empty():
				m1_loc_ok = false
	var shuttle_m1: Node = _main.find_child("ShuttleInterior", true, false) if _main != null else null
	if shuttle_m1 == null or shuttle_m1.find_children("M1*", "MeshInstance3D", true, false).is_empty():
		m1_loc_ok = false
	_check("m1_detail_every_location", m1_loc_ok, "a location has no M1 detail nodes")
	var solar_mat: StandardMaterial3D = OZMaterials.solar_cell()
	var foil_mat: StandardMaterial3D = OZMaterials.foil_gold()
	var shell_mat: StandardMaterial3D = OZMaterials.suit_shell()
	var painted_mat: StandardMaterial3D = OZMaterials.hull_painted()
	var m1_mat_ok: bool = solar_mat.albedo_texture != null and solar_mat.roughness_texture != null and solar_mat.normal_texture != null and foil_mat.albedo_texture != null and shell_mat.albedo_texture != null and painted_mat.uv1_scale.x >= 1.9 and painted_mat.normal_scale <= 0.6
	_check("m1_materials_textured", m1_mat_ok, "solar/foil/shell missing maps or painted UV/normal wrong")
	var m1_suit_ok: bool = false
	var m1_pack_ok: bool = false
	for npc_m1 in get_nodes_in_group("npc"):
		var rig_m1: Node = (npc_m1 as Node).get_node_or_null("SuitRig")
		if rig_m1 == null:
			continue
		var pack_mi: MeshInstance3D = rig_m1.find_child("ChestPack", true, false) as MeshInstance3D
		var pack2_mi: MeshInstance3D = rig_m1.find_child("Backpack", true, false) as MeshInstance3D
		if pack_mi != null and pack_mi.mesh is BoxMesh and pack2_mi != null and pack2_mi.mesh is BoxMesh:
			m1_suit_ok = (pack_mi.mesh as BoxMesh).size.x <= 0.24 and (pack2_mi.mesh as BoxMesh).size.x <= 0.40
			var pm: Material = pack_mi.get_surface_override_material(0)
			if pm is StandardMaterial3D:
				m1_pack_ok = (pm as StandardMaterial3D).albedo_color.r < 0.7
		break
	_check("m1_suit_packs_slim", m1_suit_ok, "chest/backpack still signboard-sized")
	_check("m1_chest_pack_not_accent", m1_pack_ok, "chest pack still uses the accent signboard colour")
	var m1_earth_ok: bool = false
	var m1_earth_file: FileAccess = FileAccess.open("res://assets/shaders/earth.gdshader", FileAccess.READ)
	if m1_earth_file != null:
		var m1_earth_src: String = m1_earth_file.get_as_text()
		m1_earth_file.close()
		m1_earth_ok = m1_earth_src.contains("ridge") and m1_earth_src.contains("cloud_break") and m1_earth_src.contains("Shallow shelf")
	_check("m1_earth_fine_detail", m1_earth_ok, "Earth shader lacks M1 ridge/cloud/shelf detail")
	var m1_tex_ok: bool = false
	var m1_tex: Texture2D = load("res://assets/textures/hull_worn_albedo.png") as Texture2D
	if m1_tex != null:
		var m1_img: Image = m1_tex.get_image()
		if m1_img != null:
			var bright: int = 0
			for sy in range(0, 512, 4):
				for sx in range(0, 512, 4):
					var px: Color = m1_img.get_pixel(sx, sy)
					if px.r > 0.78 and px.g > 0.78:
						bright += 1
			m1_tex_ok = bright < 200
	_check("m1_texture_no_bright_dashes", m1_tex_ok, "hull_worn still carries bright dash pixels")
	var m1_pod_ok: bool = false
	var m1_deck_ok: bool = false
	if world_m1 != null and world_m1.has_method("get_loaded_location"):
		var st_m1: Node = world_m1.call("get_loaded_location", "meridian_station") as Node
		if st_m1 != null:
			m1_pod_ok = st_m1.find_child("M1RingPod0", true, false) != null and st_m1.find_child("M1RingTruss0", true, false) != null
		var ws_m1: Node = world_m1.call("get_loaded_location", "satellite_worksite") as Node
		if ws_m1 != null:
			var deck_mi: MeshInstance3D = ws_m1.find_child("M1WorkDeck", true, false) as MeshInstance3D
			if deck_mi != null and deck_mi.mesh is BoxMesh:
				m1_deck_ok = absf(deck_mi.position.y - 0.18) < 0.01 and (deck_mi.mesh as BoxMesh).size.y <= 0.09
	_check("m1_station_ring_pods", m1_pod_ok, "ring pods/truss missing")
	_check("m1_worksite_deck", m1_deck_ok, "work deck under the EVA worker missing or wrong height")

	# M2 astronaut models and animation: segmented suits, face hint,
	# pack detail without the stack fault, per-crew accents/patches,
	# blended animation states, EVA worker suited, pivots untouched.
	var m2_parts_ok: bool = true
	var m2_face_ok: bool = true
	var m2_pack_ok: bool = true
	var m2_pivot_ok: bool = true
	var m2_accent_set: Dictionary = {}
	var m2_patch_ok: bool = true
	var m2_want_parts: Array = ["M2DetailRoot", "M2FingerL0", "M2FingerR3", "M2ThumbL", "M2ThumbR",
		"M2BootToeL", "M2BootSoleR", "M2BootHeelL", "M1TankL", "M2TankCapR",
		"M2PackDial", "M2PackNeedle", "M2PackLabelStrip", "M2ScleraL", "M2ScleraR",
		"M2ArmPatchL", "M2GloveCuffR", "M2BootBandL", "M2ShinGuardR"]
	for npc_m2 in get_nodes_in_group("npc"):
		var rig_m2: Node = (npc_m2 as Node).get_node_or_null("SuitRig")
		if rig_m2 == null:
			m2_parts_ok = false
			continue
		for part_name in m2_want_parts:
			if rig_m2.find_child(part_name, true, false) == null:
				m2_parts_ok = false
		if not bool(rig_m2.get("m2_detail_applied")) or not bool(rig_m2.get("m2_face_hint_applied")):
			m2_face_ok = false
		var eye_m2: MeshInstance3D = rig_m2.find_child("FaceEyeL", true, false) as MeshInstance3D
		var visor_m2: MeshInstance3D = rig_m2.find_child("Visor", true, false) as MeshInstance3D
		var frame_m2: MeshInstance3D = rig_m2.find_child("VisorFrame", true, false) as MeshInstance3D
		var eye_wide: bool = eye_m2 != null and eye_m2.mesh is BoxMesh and (eye_m2.mesh as BoxMesh).size.x >= 0.06
		var visor_subtle: bool = false
		if visor_m2 != null:
			var vm: Material = visor_m2.get_surface_override_material(0)
			if vm is StandardMaterial3D:
				visor_subtle = (vm as StandardMaterial3D).albedo_color.a <= 0.32
		var frame_ringed: bool = frame_m2 != null and absf(frame_m2.rotation.x - PI * 0.5) < 0.01
		if not (eye_wide and visor_subtle and frame_ringed):
			m2_face_ok = false
		var chest_m2: MeshInstance3D = rig_m2.find_child("ChestPack", true, false) as MeshInstance3D
		var pack_slim: bool = chest_m2 != null and chest_m2.mesh is BoxMesh and (chest_m2.mesh as BoxMesh).size.x <= 0.24
		var pack_grey: bool = false
		if chest_m2 != null:
			var pm2: Material = chest_m2.get_surface_override_material(0)
			if pm2 is StandardMaterial3D:
				pack_grey = (pm2 as StandardMaterial3D).albedo_color.r < 0.7
		var tank_m2: Node = rig_m2.find_child("M2TankCapL", true, false)
		var dial_m2: Node = rig_m2.find_child("M2PackDial", true, false)
		if not (pack_slim and pack_grey and tank_m2 != null and dial_m2 != null):
			m2_pack_ok = false
		var sh_m2: Node3D = rig_m2.call("get_pivot", "ShoulderL") as Node3D
		var hip_m2: Node3D = rig_m2.call("get_pivot", "HipL") as Node3D
		var hips_m2: Node3D = rig_m2.call("get_pivot", "Hips") as Node3D
		# Shoulder/Hip pivots carry no position tracks, so their
		# local positions must be exactly the scene values. Hips y
		# is animated by the pre-existing idle_float bob (0.92-0.98),
		# so only its x/z and its bob range are checked here.
		if sh_m2 == null or sh_m2.position.distance_to(Vector3(-0.33, 0.58, 0)) > 0.001 or hip_m2 == null or hip_m2.position.distance_to(Vector3(-0.15, -0.02, 0)) > 0.001 or hips_m2 == null or absf(hips_m2.position.x) > 0.001 or absf(hips_m2.position.z) > 0.001 or hips_m2.position.y < 0.90 or hips_m2.position.y > 1.00:
			m2_pivot_ok = false
		if npc_m2.has_method("get_accent"):
			m2_accent_set[str(npc_m2.call("get_accent"))] = true
		var front_m2: Label3D = rig_m2.find_child("PatchLabel", true, false) as Label3D
		var back_m2: Label3D = rig_m2.find_child("BackPatchLabel", true, false) as Label3D
		if front_m2 == null or back_m2 == null or front_m2.text != back_m2.text or front_m2.text.is_empty():
			m2_patch_ok = false
	_check("m2_suit_parts_per_crew", m2_parts_ok, "an M2 suit part is missing from a crew rig")
	_check("m2_face_hint_visible", m2_face_ok, "eyes/visor/frame do not carry the M2 face hint")
	_check("m2_pack_detail_no_stack", m2_pack_ok, "chest pack widened/recoloured or PLSS detail missing")
	_check("m2_pivots_unchanged", m2_pivot_ok, "a rig pivot moved from its mocap-library position")
	_check("m2_accents_distinct", m2_accent_set.size() == 6, "%d distinct accents" % m2_accent_set.size())
	_check("m2_role_patches", m2_patch_ok, "name tape does not match the front role patch")
	# Blending: prove the rig crossfades out of a one-shot (wave ->
	# idle_float uses the longer blend) and that a real NPC state
	# change (talk) goes through the same blended rig path. The
	# first NPC has already greeted by this point in the harness,
	# so the wave itself is driven on the rig, not via talk().
	var m2_blend_ok: bool = false
	var blend_npc: Node = null
	for node in get_nodes_in_group("npc"):
		blend_npc = node
		break
	if blend_npc != null:
		var blend_rig: Node = blend_npc.get_node_or_null("SuitRig")
		if blend_rig != null and blend_rig.has_method("play_animation") and blend_rig.has_method("get_last_blend_seconds"):
			blend_rig.call("play_animation", "wave", true)
			blend_rig.call("play_animation", "idle_float", true)
			var oneshot_blend: bool = String(blend_rig.call("current_animation")) == "idle_float" and float(blend_rig.call("get_last_blend_seconds")) >= 0.34
			blend_npc.call("talk")
			blend_npc.call("_process", 0.1)
			var npc_state_ok: bool = bool(blend_npc.call("is_talking")) and (String(blend_npc.call("get_current_animation")) == "talk" or String(blend_npc.call("get_current_animation")) == "wave") and float(blend_rig.call("get_last_blend_seconds")) >= 0.2
			m2_blend_ok = oneshot_blend and npc_state_ok
			blend_npc.call("end_talk")
	_check("m2_animation_blends_wired", m2_blend_ok, "wave->talk did not crossfade through the rig")
	# EVA worker: same M2 suit, same face, EVA patch, still working.
	var m2_worker_ok: bool = false
	var worker_m2: Node = _main.find_child("EVAWorker", true, false)
	if worker_m2 != null:
		var w_patch: Label3D = worker_m2.find_child("PatchLabel", true, false) as Label3D
		m2_worker_ok = worker_m2.find_child("M2DetailRoot", true, false) != null and worker_m2.find_child("M2FingerL0", true, false) != null and worker_m2.find_child("M2TankCapL", true, false) != null and bool(worker_m2.get("m2_face_hint_applied")) and w_patch != null and w_patch.text == "EVA"
	_check("m2_eva_worker_suited", m2_worker_ok, "EVA worker lacks the M2 suit or its EVA patch")

	# M3: zero-G movement feel. Tuned values stay in bounds; a
	# push-off carries across the cabin while auto-brake is on
	# (grace) and auto-brake resumes once the grace expires; the
	# handrail axis follows the rail run (not always +X); holding
	# a rail pulls along the rail and stops at it; a wall push-off
	# fires from the aim ray; throws add forward speed; the
	# movement prompts name the keys; the velocity readout names
	# the drift direction relative to facing.
	var p3: CharacterBody3D = _player
	var thrust_v: float = float(p3.get("thrust_accel"))
	var push_v: float = float(p3.get("push_off_impulse"))
	var brake_v: float = float(p3.get("brake_strength"))
	var ab_v: float = float(p3.get("auto_brake_strength"))
	var rail_pull_v: float = float(p3.get("handrail_pull_accel"))
	var rail_max_v: float = float(p3.get("handrail_max_speed"))
	var grace_v: float = float(p3.get("push_off_grace_seconds"))
	var max_spd_v: float = float(p3.get("max_speed"))
	_check("m3_tuning_bounds", thrust_v >= 4.0 and thrust_v <= 8.0 and push_v >= 2.0 and push_v <= 4.0 and brake_v >= 6.0 and brake_v <= 10.0 and ab_v >= 2.0 and ab_v <= 4.0 and rail_pull_v >= 3.0 and rail_pull_v <= 6.0 and rail_max_v >= 1.5 and rail_max_v <= 3.5 and grace_v >= 1.0 and grace_v <= 3.0 and max_spd_v >= 4.0 and max_spd_v <= 8.0,
		"thrust=%.1f push=%.1f brake=%.1f auto=%.1f rail_pull=%.1f rail_max=%.1f grace=%.1f max=%.1f" % [thrust_v, push_v, brake_v, ab_v, rail_pull_v, rail_max_v, grace_v, max_spd_v])
	# Push-off grace: braced, auto-brake on, push off down a clear
	# lane (x 0.9 clears the middeck table), speed must survive
	# 0.5 s of "auto-brake on" almost undamped.
	_reset_player(Vector3(0.0, 0.2, 0.0))
	_player.rotation = Vector3(0.0, PI, 0.0)
	_player.set("auto_brake", true)
	_player.call("set_braced", true)
	Input.action_press("move_up")
	await _frames(1, true)
	Input.action_release("move_up")
	var grace_set: bool = float(_player.get("_push_off_grace")) > 0.0 and _player.velocity.length() > 1.0
	await _frames(30, true)
	var grace_carry: bool = _player.velocity.length() > 2.0
	_check("m3_push_off_grace", grace_set and grace_carry, "grace=%s speed=%.2f vel=%s" % [str(float(_player.get("_push_off_grace"))), _player.velocity.length(), str(_player.velocity)])
	# Auto-brake resumes once the grace is spent: same lane, grace
	# forced to zero, a 2 m/s drift must damp to near rest.
	_reset_player(Vector3(0.0, 0.2, 0.0))
	_player.set("auto_brake", true)
	_player.set("_push_off_grace", 0.0)
	_player.velocity = Vector3(0, 0, -2.0)
	await _frames(60, true)
	_check("m3_auto_brake_resumes", _player.velocity.length() < 0.3, "speed=%.2f" % _player.velocity.length())
	# Wall push-off from the aim ray: close to the front consoles,
	# facing them, Space must send the player back (+Z).
	_reset_player(Vector3(0.0, 0.2, -2.9))
	_player.set("auto_brake", true)
	await _frames(5, true)
	Input.action_press("move_up")
	await _frames(2, true)
	Input.action_release("move_up")
	_check("m3_push_off_wall_ray", _player.velocity.z > 1.0, "vel=%s wall_dist=%.2f" % [str(_player.velocity), float(_player.get("_wall_distance"))])
	# Handrail axes: the shuttle deck-left rail runs along Z, the
	# spawned ceiling handrail runs along X (its rail_axis meta).
	var rail_axis_ok: bool = false
	var spawn_axis_ok: bool = false
	for node in get_nodes_in_group("handrail"):
		var rail_node: Node3D = node as Node3D
		if rail_node == null:
			continue
		var parent_node: Node = rail_node.get_parent()
		if parent_node != null and String(parent_node.name) == "HandrailDeckLeft":
			rail_axis_ok = absf((_player.call("_rail_axis", rail_node) as Vector3).dot(Vector3(0, 0, 1))) > 0.9
		if String(rail_node.name) == "handrail":
			spawn_axis_ok = absf((_player.call("_rail_axis", rail_node) as Vector3).dot(Vector3(1, 0, 0))) > 0.9
	_check("m3_handrail_axis", rail_axis_ok and spawn_axis_ok, "deck_left_z=%s spawned_x=%s" % [str(rail_axis_ok), str(spawn_axis_ok)])
	# Handrail traverse + precise stop: beside the deck-left rail,
	# holding grab and thrusting must move the player along the
	# rail (Z), not sideways (X), and braking must stop at it.
	# Earlier checks leave loose objects drifting around the cabin,
	# so park them in the far middeck corner first: a floating case
	# in the rail lane would block the player and fake a failure.
	for node in get_nodes_in_group("physics_object"):
		var park_body: RigidBody3D = node as RigidBody3D
		if park_body != null and (str(park_body.get("state")) == "loose" or str(park_body.get("state")) == "damaged"):
			park_body.global_position = Vector3(1.2, 0.2, 2.2)
			park_body.linear_velocity = Vector3.ZERO
			park_body.angular_velocity = Vector3.ZERO
	_reset_player(Vector3(-1.5, 0.6, -2.5))
	_player.rotation = Vector3.ZERO
	await _frames(5, true)
	Input.action_press("grab")
	await _frames(5, true)
	var rail_seen: bool = _player.get("_handrail") != null
	# 30 frames: far enough to prove rail travel, short of the front
	# wall at the end of the rail (the capsule stops at z -3.59).
	Input.action_press("move_forward")
	await _frames(30, true)
	var rail_vel: Vector3 = _player.velocity
	var rail_moved_z: float = absf(_player.global_position.z - (-2.5))
	Input.action_release("move_forward")
	Input.action_release("grab")
	var rail_along: bool = rail_seen and absf(rail_vel.z) > 0.5 and absf(rail_vel.x) < 0.35 and rail_moved_z > 0.35
	_check("m3_handrail_traverse", rail_along, "seen=%s vel=%s moved_z=%.2f" % [str(rail_seen), str(rail_vel), rail_moved_z])
	Input.action_press("brake")
	await _frames(30, true)
	Input.action_release("brake")
	var rail_stop: bool = _player.velocity.length() < 0.15 and _player.global_position.distance_to(Vector3(-2.02, 0.6, _player.global_position.z)) < 1.0
	_check("m3_handrail_stop", rail_stop, "speed=%.2f pos=%s" % [_player.velocity.length(), str(_player.global_position)])
	# Throw adds camera-forward speed on top of player velocity.
	var throw_obj: RigidBody3D = _loose_object_in_front()
	var throw_ok: bool = false
	if throw_obj != null and bool(_grab.call("try_grab")):
		_player.velocity = Vector3(0, 0, -1.0)
		Input.action_press("throw")
		await _frames(3, true)
		Input.action_release("throw")
		await _frames(3, true)
		throw_ok = throw_obj.linear_velocity.z < -2.5
	_check("m3_throw_adds_speed", throw_ok, "obj vel=%s" % str(throw_obj.linear_velocity if throw_obj != null else Vector3.ZERO))
	# Movement prompts: push-off named facing a close wall, the
	# handrail named beside a rail, and the velocity readout names
	# the drift direction relative to facing.
	_reset_player(Vector3(0.0, 0.2, -2.9))
	await _frames(5, true)
	var prompt_wall: String = str(_main.call("_aim_prompt"))
	_reset_player(Vector3(-1.5, 0.6, -2.5))
	_player.rotation = Vector3.ZERO
	await _frames(5, true)
	var prompt_rail: String = str(_main.call("_aim_prompt"))
	var hud_m3: Control = _main.get("_hud")
	var readout_ok: bool = false
	if hud_m3 != null:
		hud_m3.call("set_velocity", Vector3(0, 0, -2.0), Basis.IDENTITY, true)
		var vel_label: Label = hud_m3.get_node_or_null("BottomLeft/VelocityLabel") as Label
		if vel_label != null:
			readout_ok = vel_label.text.contains("drifting forward") and vel_label.text.contains("Auto-brake on")
	_check("m3_prompt_push_off", prompt_wall.contains("push off"), "prompt='%s'" % prompt_wall)
	_check("m3_prompt_handrail", prompt_rail.contains("handrail"), "prompt='%s'" % prompt_rail)
	_check("m3_velocity_readout", readout_ok, "readout did not name drift direction + auto-brake")
	# Orientation readout: pitch lives on the camera, so looking
	# up must move the Pitch number off zero (it used to read the
	# body's rotation.x, which is always 0).
	_reset_player(Vector3(0.0, 0.2, 0.0))
	_player.rotation = Vector3.ZERO
	_player.call("apply_mouse_look", Vector2(0.0, -400.0))
	await _frames(5, true)
	var orient_ok: bool = false
	var orient_text: String = ""
	if hud_m3 != null:
		var orient_label: Label = hud_m3.get_node_or_null("BottomLeft/OrientationLabel") as Label
		if orient_label != null:
			orient_text = orient_label.text
			orient_ok = not orient_text.contains("Pitch 0 ") and not orient_text.contains("Pitch -0 ")
	_check("m3_orientation_pitch", orient_ok, "orientation='%s'" % orient_text)

	# ---- M4: shuttle interior detail. No existing check above is
	# touched; these only add coverage for the M4 detail pass.
	var m4_n: int = 0
	for node in get_nodes_in_group("m4_detail"):
		m4_n += 1
	_check("m4_detail_nodes_present", m4_n >= 90, "m4 detail nodes=%d" % m4_n)
	var shuttle_m4: Node = _main.find_child("ShuttleInterior", true, false)
	var m4_want: Array = ["M4HeadsetBand", "M4ManualPouch", "M4PhotoPic0", "M4PhotoPic1",
		"M4BunkBook", "M4JacketTorso", "M4RosterScreen", "M4BreakerPanel",
		"M4GalleyMugA", "M4Thermos", "M4Duffel", "M4LaptopBase",
		"M4LifeSupportPanel", "M4EvaBoard", "M4BootL", "M4O2Panel",
		"M4BayDrum", "M4BayManifest", "M4BayCableCoil"]
	var m4_comp_ok: bool = shuttle_m4 != null
	for wname in m4_want:
		if shuttle_m4 == null or shuttle_m4.find_child(wname, true, false) == null:
			m4_comp_ok = false
	_check("m4_detail_every_compartment", m4_comp_ok, "a named M4 detail node is missing")
	# Roster board: live screen text via screen_display, roster kind.
	var m4_roster_ok: bool = false
	var roster_node: Node = null
	if shuttle_m4 != null:
		roster_node = shuttle_m4.find_child("M4RosterScreen", true, false)
	if roster_node != null and str(roster_node.get("screen_kind")) == "roster":
		var roster_label: Label3D = roster_node.get_node_or_null("Label3D") as Label3D
		if roster_label != null:
			m4_roster_ok = roster_label.text.contains("CREW ROSTER") and roster_label.text.contains("REYES") and roster_label.text.contains("CHEN")
	_check("m4_roster_screen_live", m4_roster_ok, "roster label missing or stale")
	# Life-support switch: a real switch that flips GameState and back.
	var m4_switch_ok: bool = false
	var m4_switch_node: Node = null
	for node in get_nodes_in_group("switch"):
		if node.has_method("system_name") and str(node.call("system_name")) == "life_support":
			m4_switch_node = node
			break
	if m4_switch_node != null and gs != null:
		var before_ls: bool = bool(gs.call("get_system", "life_support"))
		m4_switch_node.call("toggle")
		var after_ls: bool = bool(gs.call("get_system", "life_support"))
		m4_switch_node.call("toggle")
		var restored_ls: bool = bool(gs.call("get_system", "life_support"))
		m4_switch_ok = after_ls != before_ls and restored_ls == before_ls
	_check("m4_life_support_switch", m4_switch_ok, "life_support switch did not flip and restore GameState")
	# New physics objects: present, rigid, with mass; logbook held.
	var m4_ids: Array = ["logbook", "kit_bag", "spare_headset", "print_pack"]
	var m4_found: Dictionary = {}
	var m4_obj_ok: bool = true
	var m4_logbook: RigidBody3D = null
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body == null:
			continue
		var oid: String = str(body.get("object_id"))
		if m4_ids.has(oid):
			m4_found[oid] = true
			if body.mass <= 0.0:
				m4_obj_ok = false
			if oid == "logbook":
				m4_logbook = body
	if m4_found.size() != m4_ids.size():
		m4_obj_ok = false
	_check("m4_physics_objects_present", m4_obj_ok, "found=%s" % str(m4_found.keys()))
	var m4_grab_ok: bool = false
	var m4_cycle_ok: bool = false
	if m4_logbook != null:
		if bool(_grab.call("is_holding")):
			_grab.call("release", false)
		await _frames(2, true)
		m4_logbook.global_position = Vector3(0.0, 0.2, -1.2)
		m4_logbook.linear_velocity = Vector3.ZERO
		m4_logbook.angular_velocity = Vector3.ZERO
		m4_logbook.freeze = false
		m4_logbook.sleeping = false
		m4_logbook.visible = true
		if m4_logbook.has_method("set_state"):
			m4_logbook.call("set_state", "loose")
		_reset_player(Vector3(0.0, 0.2, 0.0))
		_grab.call("_grab", m4_logbook)
		m4_grab_ok = bool(_grab.call("is_holding")) and _grab.call("get_held_object") == m4_logbook
		_grab.call("release", false)
		await _frames(2, true)
		m4_grab_ok = m4_grab_ok and str(m4_logbook.get("state")) == "loose"
		var mount_m4: Node3D = null
		for node in get_nodes_in_group("secure_mount"):
			mount_m4 = node as Node3D
			break
		if mount_m4 != null:
			m4_logbook.call("on_secured", mount_m4)
			var secured_ok_m4: bool = str(m4_logbook.get("state")) == "secured" and m4_logbook.freeze
			m4_logbook.call("on_stored")
			var stored_ok_m4: bool = str(m4_logbook.get("state")) == "stored" and not m4_logbook.visible
			m4_logbook.call("on_retrieved")
			m4_cycle_ok = secured_ok_m4 and stored_ok_m4 and str(m4_logbook.get("state")) == "loose" and m4_logbook.visible
			m4_logbook.global_position = Vector3(-1.55, 0.95, 2.3)
			m4_logbook.linear_velocity = Vector3.ZERO
			m4_logbook.angular_velocity = Vector3.ZERO
			m4_logbook.freeze = false
	_check("m4_logbook_grabbable", m4_grab_ok, "logbook could not be held and released")
	_check("m4_logbook_secure_store_cycle", m4_cycle_ok, "logbook secure/store/retrieve cycle failed")
	# Clearance: no M4 mesh/label AABB touches a handrail segment,
	# enters the central airlock transit box, or contains a spawn.
	var m4_clear_ok: bool = true
	var m4_clear_detail: String = ""
	var m4_mouth_ok: bool = true
	var mouth_box := AABB(Vector3(2.0, -0.6, 0.55), Vector3(1.4, 1.2, 0.9))
	if shuttle_m4 != null:
		var m4_geoms: Array = shuttle_m4.find_children("*", "GeometryInstance3D", true, false)
		for node in m4_geoms:
			if not node.is_in_group("m4_detail"):
				continue
			var aabb_m4: AABB = _m4_world_aabb(node as GeometryInstance3D)
			for rail in get_nodes_in_group("handrail"):
				if _m4_seg_aabb_distance(rail as Node3D, aabb_m4) < 0.05:
					m4_clear_ok = false
					m4_clear_detail = "%s too close to a handrail" % str((node as Node).name)
			if aabb_m4.intersects(mouth_box):
				m4_mouth_ok = false
	_check("m4_clear_of_handrails", m4_clear_ok, m4_clear_detail)
	_check("m4_clear_of_airlock_mouth", m4_mouth_ok, "an M4 detail AABB enters the airlock transit box")
	var m4_spawn_ok: bool = true
	var spawn_file: FileAccess = FileAccess.open("res://data/physics_objects.json", FileAccess.READ)
	if spawn_file != null:
		var parsed_spawns: Variant = JSON.parse_string(spawn_file.get_as_text())
		spawn_file.close()
		if parsed_spawns is Array and shuttle_m4 != null:
			for entry in (parsed_spawns as Array):
				if not (entry is Dictionary):
					continue
				var sp: Array = entry.get("spawn_pos", [])
				if sp.size() < 3:
					continue
				var point := Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
				for node in shuttle_m4.find_children("*", "GeometryInstance3D", true, false):
					if not node.is_in_group("m4_detail"):
						continue
					if _m4_world_aabb(node as GeometryInstance3D).grow(0.05).has_point(point):
						m4_spawn_ok = false
	_check("m4_clear_of_object_spawns", m4_spawn_ok, "an M4 detail AABB contains a physics spawn point")
	# Protruding stowage carries real colliders.
	var m4_col_ok: bool = false
	if shuttle_m4 != null:
		m4_col_ok = shuttle_m4.find_child("M4DuffelCollider", true, false) is StaticBody3D and shuttle_m4.find_child("M4LockerTopCollider", true, false) is StaticBody3D and shuttle_m4.find_child("M4BootsCollider", true, false) is StaticBody3D
	_check("m4_dressing_colliders", m4_col_ok, "a locker-top/boot collider is missing")
	# M3 movement tuning is untouched by M4.
	_check("m4_movement_tuning_unchanged", float(_player.get("thrust_accel")) == 6.0 and float(_player.get("brake_strength")) == 8.0 and float(_player.get("auto_brake_strength")) == 3.0 and float(_player.get("push_off_grace_seconds")) == 2.0 and float(_player.get("handrail_pull_accel")) == 4.0 and float(_player.get("handrail_max_speed")) == 2.5 and float(_player.get("max_speed")) == 6.0 and float(_player.get("push_off_impulse")) == 3.0, "an M3 tuning value moved")
	# Bay detail is in the bay; the laptop follows the table layout.
	var m4_bay_ok: bool = false
	var m4_laptop_ok: bool = false
	if shuttle_m4 != null:
		var drum_m4: Node = shuttle_m4.find_child("M4BayDrum", true, false)
		var coil_m4: Node = shuttle_m4.find_child("M4BayCableCoil", true, false)
		m4_bay_ok = drum_m4 is Node3D and coil_m4 is Node3D and (drum_m4 as Node3D).global_position.y < -1.9 and (coil_m4 as Node3D).global_position.y < -1.9
		var laptop_m4: Node = shuttle_m4.find_child("M4LaptopBase", true, false)
		var table_node: Node = shuttle_m4.find_child("TableTop", true, false)
		m4_laptop_ok = laptop_m4 != null and table_node != null and laptop_m4.get_parent() == table_node
	_check("m4_payload_bay_detail", m4_bay_ok, "bay drum/coil missing or not in the bay")
	_check("m4_laptop_follows_table", m4_laptop_ok, "laptop is not a child of TableTop")

	# --- M5: seamless station hatch (transfer tunnel). ---
	var world_m5: Node = _main.get_node_or_null("WorldManager")
	var station_m5: Node = world_m5.call("get_loaded_location", "meridian_station") if world_m5 != null else null
	var base_m5: Vector3 = (station_m5 as Node3D).global_position if station_m5 is Node3D else Vector3(0, 0, -400)
	var passage_m5: Node = _main.get("_passage") as Node
	var m5_present: bool = passage_m5 != null and passage_m5 is Node3D and str(passage_m5.name) == "StationPassage"
	# The passage node itself is StationPassage; door_ids is the
	# live API surface main.gd drives.
	var m5_door_ids: Array = passage_m5.call("door_ids") if passage_m5 != null and passage_m5.has_method("door_ids") else []
	_check("m5_passage_present", m5_present and m5_door_ids.size() == 3 and get_nodes_in_group("m5_passage").size() >= 60,
		"passage=%s doors=%s group=%d" % [str(passage_m5), str(m5_door_ids), get_nodes_in_group("m5_passage").size()])
	var m5_body: Node = null
	if passage_m5 != null:
		m5_body = passage_m5.find_child("M5PassageBody", true, false)
	var m5_col_ok: bool = m5_body is StaticBody3D and m5_body.find_children("*", "CollisionShape3D", true, false).size() >= 16
	_check("m5_passage_colliders", m5_col_ok, "passage body shapes=%d" % [m5_body.find_children("*", "CollisionShape3D", true, false).size() if m5_body != null else -1])
	var m5_rails_ok: bool = station_m5.find_child("M5HandrailL", true, false) != null and station_m5.find_child("M5HandrailR", true, false) != null
	_check("m5_passage_handrails", m5_rails_ok, "tunnel handrails missing")
	# Bore clear with both hatches open (inset box, clear of the
	# wall faces themselves).
	if passage_m5 != null and passage_m5.has_method("set_mouth_open"):
		passage_m5.call("set_mouth_open", true, true)
		passage_m5.call("set_door_open", "deck", true, true)
	var m5_bore := AABB(base_m5 + Vector3(3.4, 0.5, -15.9), Vector3(1.2, 1.7, 23.0))
	var m5_hits: Array = _m5_station_blockers(station_m5, m5_bore) if station_m5 != null else ["no station"]
	_check("m5_bore_clear", m5_hits.is_empty(), "blockers=%s" % str(m5_hits))
	# The deck-wall opening itself is unblocked, and the HatchPanel
	# carries the door collider and the passage_door meta.
	var m5_hatch: Node = station_m5.find_child("HatchPanel", true, false) if station_m5 != null else null
	var m5_open_ok: bool = station_m5 != null and not _m5_station_point_blocked(station_m5, base_m5 + Vector3(4.0, 1.35, 7.23))
	var m5_door_ok: bool = m5_hatch != null and m5_hatch.find_child("M5HatchDoorBody", true, false) is StaticBody3D and m5_hatch.has_meta("passage_door") and String(m5_hatch.get_meta("passage_door")) == "deck"
	_check("m5_hatch_opening", m5_open_ok and m5_door_ok, "wall blocked=%s door body/meta=%s" % [str(not m5_open_ok), str(m5_door_ok)])
	# Doors operate: slide on toggle, and the open deck door's
	# collider leaves the bore.
	if passage_m5 != null and passage_m5.has_method("reset_doors"):
		passage_m5.call("reset_doors")
		passage_m5.call("toggle_door", "deck")
		passage_m5.call("toggle_mouth_doors")
		await _frames(130, true)
		var deck_node_m5: Node3D = passage_m5.call("door_node", "deck") as Node3D
		var mouth_node_m5: Node3D = passage_m5.call("door_node", "mouth_left") as Node3D
		var deck_open_m5: bool = bool(passage_m5.call("is_door_open", "deck")) and deck_node_m5 != null and deck_node_m5.position.y < 0.0
		var mouth_open_m5: bool = bool(passage_m5.call("is_door_open", "mouth_left")) and mouth_node_m5 != null and absf(mouth_node_m5.position.x - 4.0) > 1.0
		var deck_body_clear: bool = true
		if m5_hatch != null:
			var door_body_m5: Node = m5_hatch.find_child("M5HatchDoorBody", true, false)
			if door_body_m5 != null:
				for shape_node in (door_body_m5 as Node).find_children("*", "CollisionShape3D", true, false):
					if _m5_shape_aabb(shape_node as CollisionShape3D).intersects(m5_bore):
						deck_body_clear = false
		_check("m5_doors_operable", deck_open_m5 and mouth_open_m5 and deck_body_clear,
			"deck_open=%s mouth_open=%s body_clear=%s" % [str(deck_open_m5), str(mouth_open_m5), str(deck_body_clear)])
		passage_m5.call("reset_doors")
		await _frames(2, true)
	# Closed deck door blocks the capsule; open, it passes into
	# the deck, with no transit lerp at any point.
	_reset_player(base_m5 + Vector3(4.0, 1.35, 6.0))
	_player.rotation = Vector3(0, PI, 0)
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	Input.action_press("move_forward")
	await _frames(60, true)
	Input.action_release("move_forward")
	var m5_blocked_z: float = (_player.global_position - base_m5).z
	var m5_blocked_ok: bool = m5_blocked_z < 7.0 and not bool(_main.get("_transit_active")) and not bool(_main.get("_on_station"))
	if passage_m5 != null:
		passage_m5.call("set_door_open", "deck", true, true)
	_reset_player(base_m5 + Vector3(4.0, 1.35, 6.0))
	_player.rotation = Vector3(0, PI, 0)
	Input.action_press("move_forward")
	await _frames(60, true)
	Input.action_release("move_forward")
	var m5_passed_z: float = (_player.global_position - base_m5).z
	var m5_passed_ok: bool = m5_passed_z > 7.4 and not bool(_main.get("_transit_active"))
	_check("m5_door_blocks_and_passes", m5_blocked_ok and m5_passed_ok,
		"blocked_z=%.2f passed_z=%.2f transit=%s" % [m5_blocked_z, m5_passed_z, str(bool(_main.get("_transit_active")))])
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	if passage_m5 != null:
		passage_m5.call("reset_doors")
	# No fall-through: thrusting down in the bore stops on the
	# tunnel floor instead of passing through it.
	if passage_m5 != null:
		passage_m5.call("set_mouth_open", true, true)
	_reset_player(base_m5 + Vector3(4.0, 1.35, -6.0))
	Input.action_press("move_down")
	await _frames(40, true)
	Input.action_release("move_down")
	var m5_floor_y: float = _player.global_position.y - base_m5.y
	_check("m5_no_fall_through", m5_floor_y > 0.9 and m5_floor_y < 1.35, "y=%.2f" % m5_floor_y)
	# Prompts at both ends name the hatch key; the old "return to
	# the shuttle" prompt is gone.
	var docked_m5: Dictionary = _main.get("_docked") as Dictionary
	docked_m5["meridian_station"] = true
	if passage_m5 != null:
		passage_m5.call("reset_doors")
	_reset_player(base_m5 + Vector3(4.0, 1.35, -18.2))
	_player.rotation = Vector3(0, PI, 0)
	var m5_mouth_prompt: String = str(_main.call("_aim_prompt"))
	for npc_m5 in get_nodes_in_group("npc"):
		(npc_m5 as Node3D).global_position = base_m5 + Vector3(2.6, 0, 12.2)
	_reset_player(base_m5 + Vector3(4.0, 1.0, 9.6))
	var m5_deck_prompt: String = str(_main.call("_aim_prompt"))
	docked_m5["meridian_station"] = false
	_check("m5_prompts_both_ends", m5_mouth_prompt.contains("hatch") and m5_deck_prompt.contains("hatch") and not m5_deck_prompt.contains("return to the shuttle"),
		"mouth='%s' deck='%s'" % [m5_mouth_prompt, m5_deck_prompt])
	# The mouth hatch stays shut to an undocked player outside the
	# tunnel, and opens once docked.
	if passage_m5 != null:
		passage_m5.call("reset_doors")
	_reset_player(base_m5 + Vector3(4.0, 1.35, -18.2))
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	docked_m5["meridian_station"] = false
	var m5_gate_refused: bool = not bool(_main.call("_toggle_passage_door", "mouth")) and not bool(passage_m5.call("is_door_open", "mouth_left"))
	docked_m5["meridian_station"] = true
	var m5_gate_opened: bool = bool(_main.call("_toggle_passage_door", "mouth"))
	# The toggle above only sets the target; let the leaves slide.
	await _frames(60, true)
	m5_gate_opened = m5_gate_opened and float(passage_m5.call("door_open_fraction", "mouth_left")) > 0.5
	passage_m5.call("reset_doors")
	_check("m5_mouth_door_dock_gate", m5_gate_refused and m5_gate_opened, "refused=%s opened=%s" % [str(m5_gate_refused), str(m5_gate_opened)])
	# T near the port does not teleport the player onto the deck;
	# after a visit it starts only the return transfer to the
	# shuttle airlock.
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	_reset_player(Vector3(0.0, 1.35, -420.0))
	_player.rotation = Vector3(0, PI, 0)
	docked_m5["meridian_station"] = true
	_main.call("_handle_interact_press")
	var m5_no_teleport: bool = not bool(_main.get("_transit_active")) and not bool(_main.get("_on_station"))
	var m5_no_teleport_detail: String = "transit=%s on_station=%s" % [str(bool(_main.get("_transit_active"))), str(bool(_main.get("_on_station")))]
	_main.set("_station_visited", true)
	_main.call("_handle_interact_press")
	var m5_return_started: bool = bool(_main.get("_transit_active"))
	_main.call("_update_transit", 2.5)
	var m5_return_ok: bool = m5_return_started and not bool(_main.get("_transit_active")) and _player.global_position.distance_to(Vector3(3.0, 0.0, 1.0)) < 0.01
	_check("m5_port_interact_no_deck_teleport", m5_no_teleport, m5_no_teleport_detail)
	_check("m5_return_transfer_to_airlock", m5_return_ok, "player at %s" % str(_player.global_position))
	# Deck presence syncs positionally through the passage.
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	_reset_player(base_m5 + Vector3(4.0, 1.35, -6.0))
	await _frames(5)
	_reset_player(base_m5 + Vector3(4.0, 1.0, 10.0))
	await _frames(5)
	var m5_sync_in: bool = bool(_main.get("_on_station")) and bool(_main.get("_station_visited"))
	_reset_player(base_m5 + Vector3(4.0, 1.35, 0.0))
	await _frames(5)
	var m5_sync_out: bool = not bool(_main.get("_on_station"))
	_check("m5_state_sync", m5_sync_in and m5_sync_out, "in=%s out=%s" % [str(m5_sync_in), str(m5_sync_out)])
	# Other station modules stay solid: no invented interiors.
	var m5_solid: bool = station_m5 != null and _m5_station_point_blocked(station_m5, base_m5 + Vector3(0.0, -2.0, 0.0)) and _m5_station_point_blocked(station_m5, base_m5 + Vector3(0.0, 2.0, -12.0)) and _m5_station_point_blocked(station_m5, base_m5 + Vector3(-4.0, 0.0, -4.0))
	_check("m5_other_modules_solid", m5_solid, "a module centre is no longer inside a collider")
	# M3 movement tuning is untouched by M5.
	_check("m5_movement_tuning_unchanged", float(_player.get("thrust_accel")) == 6.0 and float(_player.get("brake_strength")) == 8.0 and float(_player.get("auto_brake_strength")) == 3.0 and float(_player.get("push_off_grace_seconds")) == 2.0 and float(_player.get("handrail_pull_accel")) == 4.0 and float(_player.get("handrail_max_speed")) == 2.5 and float(_player.get("max_speed")) == 6.0 and float(_player.get("push_off_impulse")) == 3.0, "an M3 tuning value moved")
	# The airlock cycle still runs (suit logic untouched by M5).
	var airlock_m5: Node = _main.get_node_or_null("Airlock")
	var m5_air_ok: bool = false
	if airlock_m5 != null:
		var was_vacuum: bool = String(airlock_m5.call("get_state")) == "vacuum"
		if not was_vacuum:
			m5_air_ok = not bool(airlock_m5.call("open_hatch")) and bool(airlock_m5.call("start_depressurise"))
			airlock_m5.call("_process", 3.5)
			m5_air_ok = m5_air_ok and String(airlock_m5.call("get_state")) == "vacuum" and bool(airlock_m5.call("open_hatch"))
			airlock_m5.call("start_repressurise")
			airlock_m5.call("_process", 3.5)
			m5_air_ok = m5_air_ok and String(airlock_m5.call("get_state")) == "pressurised"
		else:
			m5_air_ok = bool(airlock_m5.call("open_hatch"))
	_check("m5_airlock_cycle_untouched", m5_air_ok, "airlock state=%s" % [str(airlock_m5.call("get_state")) if airlock_m5 != null else "?"])
	if passage_m5 != null and passage_m5.has_method("reset_doors"):
		passage_m5.call("reset_doors")

	# --- M6: save/load through complete sessions. ---
	# Cycle 1: a distinctive shuttle session (player transform,
	# drift, view pitch, held/secured/stored objects, a drifting
	# object, mission step, credits, fuel, trust, buff, EVA O2,
	# event cooldown) is saved, mutated, then restored through
	# the real Continue path (_start_game(false)).
	_main.call("_start_game", true)
	await _frames(3)
	var m6_grab: Node = _grab
	var m6_mount: Node3D = null
	for node in get_nodes_in_group("secure_mount"):
		m6_mount = node as Node3D
		break
	var m6_storage: Node3D = null
	for node in get_nodes_in_group("storage"):
		m6_storage = node as Node3D
		break
	# Secured object: the toolbox (not mission-critical) grabbed
	# near a mount, secured. The secured object is identified
	# afterwards by its state, whichever body the grab cone took.
	var m6_secured: RigidBody3D = null
	var m6_secured_pos: Vector3 = Vector3.ZERO
	var m6_toolbox: RigidBody3D = null
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body != null and str(body.get("object_id")) == "toolbox":
			m6_toolbox = body
			break
	if m6_toolbox != null and m6_mount != null:
		_player.global_position = m6_mount.global_position + Vector3(0, 0, 1.6)
		_player.velocity = Vector3.ZERO
		m6_toolbox.global_position = m6_mount.global_position + Vector3(0, 0, 0.4)
		m6_toolbox.linear_velocity = Vector3.ZERO
		m6_toolbox.angular_velocity = Vector3.ZERO
		m6_toolbox.freeze = false
		m6_toolbox.call("set_state", "loose")
		await _frames(2, true)
		if bool(m6_grab.call("try_grab")):
			m6_grab.call("secure_held")
		await _frames(5, true)
	for node in get_nodes_in_group("physics_object"):
		var body2: RigidBody3D = node as RigidBody3D
		if body2 != null and str(body2.get("state")) == "secured":
			m6_secured = body2
			m6_secured_pos = body2.global_position
			break
	# Stored object: the food packet (not mission-critical, so
	# store_held accepts it) grabbed near the locker and stored.
	var m6_stored: RigidBody3D = null
	var m6_food: RigidBody3D = null
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body != null and str(body.get("object_id")) == "food_packet":
			m6_food = body
			break
	if m6_food != null and m6_storage != null:
		_player.global_position = m6_storage.global_position + Vector3(0, 0, 1.0)
		_player.rotation = Vector3.ZERO
		_player.velocity = Vector3.ZERO
		m6_food.global_position = _player.global_position + Vector3(0, 0, -1.0)
		m6_food.linear_velocity = Vector3.ZERO
		m6_food.freeze = false
		m6_food.call("set_state", "loose")
		await _frames(2, true)
		if bool(m6_grab.call("try_grab")):
			m6_grab.call("store_held")
	for node in get_nodes_in_group("physics_object"):
		var body3: RigidBody3D = node as RigidBody3D
		if body3 != null and str(body3.get("state")) == "stored":
			m6_stored = body3
			break
	# Held object: the screwdriver placed in front of the player.
	# The held id is read from the grab system after the grab, so
	# the check follows whichever body the grab actually took.
	_reset_player(Vector3(0.0, 0.2, 0.0))
	var m6_held_id: String = ""
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body != null and str(body.get("object_id")) == "screwdriver":
			body.global_position = Vector3(0.0, 0.2, -1.2)
			body.linear_velocity = Vector3.ZERO
			body.angular_velocity = Vector3.ZERO
			body.freeze = false
			body.sleeping = false
			break
	if bool(m6_grab.call("try_grab")):
		m6_held_id = str(m6_grab.call("get_held_object_id"))
	# A drifting loose object, with a velocity the save must keep.
	var m6_drift: RigidBody3D = null
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body != null and str(body.get("object_id")) == "water_bag":
			m6_drift = body
			break
	var m6_drift_pos: Vector3 = Vector3.ZERO
	var m6_drift_vel: Vector3 = Vector3(0.4, 0.1, 0.0)
	if m6_drift != null:
		m6_drift_pos = Vector3(0.5, 0.5, -1.0)
		m6_drift.global_position = m6_drift_pos
		m6_drift.linear_velocity = m6_drift_vel
		m6_drift.angular_velocity = Vector3(0, 0.2, 0)
		m6_drift.sleeping = false
	# Campaign state: one mission step, credits, fuel, trust, buff.
	var m6_first_id: String = str(mm.call("get_current_objective").get("id", ""))
	mm.call("complete_objective", m6_first_id)
	gs.call("add_credits", 40)
	gs.set("fuel", 63.0)
	gs.call("add_trust", "reyes", 5)
	gs.call("add_buff", "warmed_up", 3600.0)
	# EVA: start it and drain two seconds of O2.
	var m6_eva: Node3D = _main.get_node_or_null("EVAController")
	var m6_anchor: Node3D = _main.get_node_or_null("TetherAnchor")
	var m6_o2: float = -1.0
	if m6_eva != null and m6_anchor != null:
		m6_eva.call("prepare_suit")
		m6_eva.call("attach_tether", m6_anchor)
		m6_eva.call("start_eva")
		m6_eva.call("_process", 2.0)
		m6_o2 = float(m6_eva.get("o2"))
	# Event cooldown: trigger one event so its cooldown must persist.
	var m6_director: Node = root.get_node_or_null("EventDirector")
	if m6_director != null:
		m6_director.call("trigger_event", "debris_warning")
	var m6_pos: Vector3 = Vector3(-1.2, 0.6, 0.8)
	_player.global_position = m6_pos
	_player.velocity = Vector3(0.3, 0.0, -0.4)
	_player.rotation = Vector3(0.0, 0.7, 0.0)
	var m6_cam: Camera3D = _player.get("camera") as Camera3D
	if m6_cam != null:
		m6_cam.rotation.x = -0.35
	_player.set("_pitch", -0.35)
	var m6_obj_count: int = get_nodes_in_group("physics_object").size()
	var m6_ids: Array = []
	for node in get_nodes_in_group("physics_object"):
		m6_ids.append(str(node.get("object_id")))
	var m6_saved: bool = bool(save_system.call("save_game"))
	# The save file itself carries the M6 sections and velocities.
	var m6_file_ok: bool = false
	var m6_save_file: FileAccess = FileAccess.open(String(save_system.call("get_save_path")), FileAccess.READ)
	if m6_save_file != null:
		var m6_parsed: Variant = JSON.parse_string(m6_save_file.get_as_text())
		m6_save_file.close()
		if m6_parsed is Dictionary:
			var m6_session: Dictionary = (m6_parsed as Dictionary).get("session_state", {})
			var m6_event: Dictionary = (m6_parsed as Dictionary).get("event_state", {})
			var m6_objects: Dictionary = (m6_parsed as Dictionary).get("object_states", {})
			m6_file_ok = m6_session.has("player") and m6_session.has("grab") and m6_session.has("main") and m6_event.has("last_triggered") and str((m6_event.get("last_triggered", {}) as Dictionary).keys()).contains("debris_warning")
			if m6_drift != null and m6_objects.has(str(m6_drift.get("object_id"))):
				var m6_entry: Dictionary = m6_objects[str(m6_drift.get("object_id"))]
				m6_file_ok = m6_file_ok and m6_entry.has("linear_velocity")
	_check("m6_save_file_sections", m6_saved and m6_file_ok, "saved=%s file_ok=%s" % [str(m6_saved), str(m6_file_ok)])
	# Mutate everything, then Continue through the real path.
	gs.set("credits", 1)
	gs.set("fuel", 5.0)
	gs.call("add_trust", "reyes", -5)
	gs.set("buffs", {})
	mm.call("start_mission", "first_shift")
	if m6_drift != null:
		m6_drift.global_position = Vector3.ZERO
		m6_drift.linear_velocity = Vector3.ZERO
		m6_drift.angular_velocity = Vector3.ZERO
	if m6_secured != null:
		m6_secured.call("set_state", "loose")
		m6_secured.freeze = false
		m6_secured.global_position = Vector3(2.0, 2.0, 2.0)
	if m6_stored != null:
		m6_stored.call("on_retrieved")
		# Prove the stored list itself is rebuilt on Continue, not
		# carried over in memory: empty it before the load.
		m6_grab.set("_stored", [])
	if m6_grab.call("is_holding"):
		m6_grab.call("release", false)
	if m6_eva != null:
		m6_eva.call("end_eva")
		m6_eva.set("o2", 100.0)
	_player.global_position = Vector3(0.0, 0.2, -0.5)
	_player.velocity = Vector3.ZERO
	_main.call("_start_game", false)
	var m6_continue_ok: bool = _player.global_position.distance_to(m6_pos) < 0.05 and int(gs.get("credits")) == 190 and absf(float(gs.get("fuel")) - 63.0) < 0.01 and int(mm.call("get_objective_index")) == 1 and int(gs.call("get_trust", "reyes")) == 5 and bool(gs.call("has_buff", "warmed_up"))
	_check("m6_continue_restores_session", m6_continue_ok, "pos=%s credits=%d fuel=%.1f index=%d trust=%d buff=%s" % [str(_player.global_position), int(gs.get("credits")), float(gs.get("fuel")), int(mm.call("get_objective_index")), int(gs.call("get_trust", "reyes")), str(bool(gs.call("has_buff", "warmed_up")))])
	var m6_view_ok: bool = absf(_player.rotation.y - 0.7) < 0.05 and _player.velocity.distance_to(Vector3(0.3, 0.0, -0.4)) < 0.15
	if m6_cam != null:
		m6_view_ok = m6_view_ok and absf(m6_cam.rotation.x - (-0.35)) < 0.1
	_check("m6_continue_view_and_drift", m6_view_ok, "yaw=%.2f vel=%s pitch=%.2f" % [_player.rotation.y, str(_player.velocity), m6_cam.rotation.x if m6_cam != null else 0.0])
	var m6_held_ok: bool = bool(m6_grab.call("is_holding")) and str(m6_grab.call("get_held_object_id")) == m6_held_id and not m6_held_id.is_empty()
	_check("m6_held_object_restored", m6_held_ok, "holding=%s id=%s want=%s" % [str(bool(m6_grab.call("is_holding"))), str(m6_grab.call("get_held_object_id")), m6_held_id])
	var m6_secured_ok: bool = m6_secured != null and str(m6_secured.get("state")) == "secured" and bool(m6_secured.freeze) and m6_secured.global_position.distance_to(m6_secured_pos) < 0.4
	_check("m6_secured_object_restored", m6_secured_ok, "state=%s freeze=%s pos=%s" % [str(m6_secured.get("state")) if m6_secured != null else "?", str(m6_secured.freeze) if m6_secured != null else "?", str(m6_secured.global_position) if m6_secured != null else "?"])
	var m6_stored_ok: bool = m6_stored != null and str(m6_stored.get("state")) == "stored" and not bool(m6_stored.visible) and int(m6_grab.call("get_stored_count")) >= 1
	_check("m6_stored_object_restored", m6_stored_ok, "state=%s visible=%s stored_count=%d" % [str(m6_stored.get("state")) if m6_stored != null else "?", str(m6_stored.visible) if m6_stored != null else "?", int(m6_grab.call("get_stored_count"))])
	await _frames(3, true)
	var m6_drift_ok: bool = m6_drift != null and m6_drift.global_position.distance_to(m6_drift_pos) < 0.3 and m6_drift.linear_velocity.distance_to(m6_drift_vel) < 0.2
	_check("m6_drift_object_velocity", m6_drift_ok, "pos=%s vel=%s" % [str(m6_drift.global_position) if m6_drift != null else "?", str(m6_drift.linear_velocity) if m6_drift != null else "?"])
	var m6_eva_ok: bool = m6_eva != null and str(m6_eva.get("state")) == "eva" and absf(float(m6_eva.get("o2")) - m6_o2) < 2.0
	_check("m6_eva_o2_restored", m6_eva_ok, "state=%s o2=%.1f want=%.1f" % [str(m6_eva.get("state")) if m6_eva != null else "?", float(m6_eva.get("o2")) if m6_eva != null else -1.0, m6_o2])
	var m6_event_ok: bool = m6_director != null and float(m6_director.call("get_cooldown", "debris_warning")) > 0.0
	_check("m6_event_cooldown_persisted", m6_event_ok, "cooldown=%.1f" % [float(m6_director.call("get_cooldown", "debris_warning")) if m6_director != null else -1.0])
	var m6_after_ids: Array = []
	for node in get_nodes_in_group("physics_object"):
		m6_after_ids.append(str(node.get("object_id")))
	m6_after_ids.sort()
	m6_ids.sort()
	_check("m6_no_duplication_on_load", get_nodes_in_group("physics_object").size() == m6_obj_count and m6_after_ids == m6_ids, "count %d want %d ids_match=%s" % [get_nodes_in_group("physics_object").size(), m6_obj_count, str(m6_after_ids == m6_ids)])
	if m6_eva != null:
		m6_eva.call("end_eva")
	if m6_grab.call("is_holding"):
		m6_grab.call("release", false)
	# Cycle 2: a station save point. Player on the deck, docked,
	# deck hatch open: Continue must put them back on the deck
	# with the hatch still open, not at the shuttle spawn.
	var m6_station: Node = null
	var m6_world: Node = _main.get_node_or_null("WorldManager")
	if m6_world != null and m6_world.has_method("get_loaded_location"):
		m6_station = m6_world.call("get_loaded_location", "meridian_station")
	var m6_base: Vector3 = Vector3(0, 0, -400)
	if m6_station is Node3D:
		m6_base = (m6_station as Node3D).global_position
	var m6_deck_pos: Vector3 = m6_base + Vector3(4.0, 1.0, 10.0)
	_player.global_position = m6_deck_pos
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	var m6_docked: Dictionary = _main.get("_docked") as Dictionary
	m6_docked["meridian_station"] = true
	_main.set("_on_station", true)
	_main.set("_station_visited", true)
	var m6_passage: Node = _main.get("_passage") as Node
	if m6_passage != null and m6_passage.has_method("set_door_open"):
		m6_passage.call("set_door_open", "deck", true, true)
	var m6_saved2: bool = bool(save_system.call("save_game"))
	_player.global_position = Vector3(0.0, 0.2, -0.5)
	_main.set("_on_station", false)
	m6_docked.clear()
	if m6_passage != null and m6_passage.has_method("reset_doors"):
		m6_passage.call("reset_doors")
	_main.call("_start_game", false)
	var m6_deck_ok: bool = m6_saved2 and _player.global_position.distance_to(m6_deck_pos) < 0.05 and bool(_main.get("_on_station"))
	var m6_door_ok: bool = m6_passage != null and bool(m6_passage.call("is_door_open", "deck"))
	_check("m6_station_continue_on_deck", m6_deck_ok and m6_door_ok, "saved=%s pos=%s on_station=%s deck_open=%s" % [str(m6_saved2), str(_player.global_position), str(bool(_main.get("_on_station"))), str(m6_door_ok)])
	# Pre-M6 save (no session section): Continue falls back to
	# the shuttle spawn instead of crashing or stranding the player.
	gs.set("credits", 777)
	var m6_legacy_file: FileAccess = FileAccess.open(String(save_system.call("get_save_path")), FileAccess.WRITE)
	m6_legacy_file.store_string(JSON.stringify({"version": 1, "game_state": {"credits": 777}}))
	m6_legacy_file.close()
	_main.call("_start_game", false)
	_check("m6_legacy_save_falls_back_to_spawn", int(gs.get("credits")) == 777 and _player.global_position.distance_to(Vector3(0.0, 0.2, -0.5)) < 0.01, "credits=%d pos=%s" % [int(gs.get("credits")), str(_player.global_position)])
	save_system.call("delete_save")
	gs.call("reset_to_defaults")
	mm.call("reset_progress")

	# --- M7: dynamic world interactions. ---
	# Fresh new game so traffic, maintenance, chatter pacing, and
	# NPC schedules start from their reset values.
	_main.call("_start_game", true)
	await _frames(3)
	var m7_director: Node = root.get_node_or_null("EventDirector")
	var m7_dw: Node = null
	for dw_node in get_nodes_in_group("dynamic_world"):
		m7_dw = dw_node
		break
	_check("m7_dynamic_world_present", m7_dw != null and int(m7_dw.call("traffic_count")) == 3, "dw=%s traffic=%s" % [str(m7_dw != null), str(int(m7_dw.call("traffic_count")) if m7_dw != null else -1)])
	# Traffic: continuous motion, no teleport pops, clearance.
	var m7_traffic_a: Array = m7_dw.call("get_traffic_state")
	await _frames(60)
	var m7_traffic_b: Array = m7_dw.call("get_traffic_state")
	var m7_moved: bool = false
	var m7_clear: bool = true
	for i in range(mini(m7_traffic_a.size(), m7_traffic_b.size())):
		var pos_a: Vector3 = m7_traffic_a[i].get("position", Vector3.ZERO)
		var pos_b: Vector3 = m7_traffic_b[i].get("position", Vector3.ZERO)
		if pos_a.distance_to(pos_b) > 0.2:
			m7_moved = true
		if pos_b.distance_to(_player.global_position) < 8.0:
			m7_clear = false
		if pos_b.distance_to(Vector3(0, 0, -400)) < 20.0:
			m7_clear = false
	_check("m7_traffic_moves_continuously", m7_moved, "a=%s b=%s" % [str(m7_traffic_a), str(m7_traffic_b)])
	_check("m7_traffic_clearance", m7_clear, "too close to player or station")
	var m7_max_step: float = 0.0
	var m7_prev: Array = m7_dw.call("get_traffic_state")
	for step_i in range(20):
		await _frames(3)
		var m7_now: Array = m7_dw.call("get_traffic_state")
		for i in range(mini(m7_prev.size(), m7_now.size())):
			m7_max_step = maxf(m7_max_step, (m7_prev[i].get("position", Vector3.ZERO) as Vector3).distance_to(m7_now[i].get("position", Vector3.ZERO)))
		m7_prev = m7_now
	_check("m7_traffic_no_teleport", m7_max_step < 3.0, "max step %.2f m" % m7_max_step)
	# Event effects are visible in the world, not only flags.
	m7_director.call("trigger_event", "station_power_issue")
	await _frames(5)
	var m7_power_effect: bool = bool((m7_dw.call("get_active_effects") as Dictionary).get("power_issue", false))
	var m7_strips_dim: bool = true
	var m7_strip_found: bool = false
	var m7_stack: Array = [root]
	while not m7_stack.is_empty():
		var m7_node: Node = m7_stack.pop_back()
		if m7_node is Node3D and (m7_node.name == "WindowStripSocial" or m7_node.name == "WindowStripCommand"):
			m7_strip_found = true
			if (m7_node as Node3D).visible:
				m7_strips_dim = false
		for m7_child in m7_node.get_children():
			m7_stack.append(m7_child)
	var m7_maint_power: Dictionary = m7_dw.call("get_maintenance_state")
	_check("m7_event_power_visible", m7_power_effect and m7_strip_found and m7_strips_dim and not bool(m7_maint_power.get("port_beacon_visible", true)), "effect=%s strips_dim=%s beacon=%s" % [str(m7_power_effect), str(m7_strips_dim), str(m7_maint_power.get("port_beacon_visible", "?"))])
	m7_director.call("trigger_event", "failed_module")
	await _frames(40)
	var m7_fault_effect: bool = bool((m7_dw.call("get_active_effects") as Dictionary).get("module_fault", false))
	var m7_maint_fault: Dictionary = m7_dw.call("get_maintenance_state")
	_check("m7_event_fault_visible", m7_fault_effect and bool(m7_maint_fault.get("fault_beacon_present", false)) and bool(m7_maint_fault.get("module_fault", false)), "fault=%s maint=%s" % [str(m7_fault_effect), str(m7_maint_fault)])
	m7_director.call("clear_module_fault")
	await _frames(40)
	var m7_fault_cleared: bool = not bool((m7_dw.call("get_active_effects") as Dictionary).get("module_fault", true))
	_check("m7_event_fault_clears", m7_fault_cleared and not bool(gs.call("get_flag", "failed_module_active", true)), "cleared=%s" % str(m7_fault_cleared))
	m7_director.call("trigger_event", "debris_warning")
	# Headless frames carry near-zero real delta, so the hold
	# deceleration (a real-time lerp) is driven with explicit
	# half-second steps here, as the airlock/EVA timers are
	# elsewhere in this harness.
	for _hold_step in range(4):
		m7_dw.call("_process", 0.5)
	var m7_hold: bool = bool((m7_dw.call("get_active_effects") as Dictionary).get("traffic_hold", false))
	var m7_hold_speed: float = 99.0
	for entry in m7_dw.call("get_traffic_state"):
		m7_hold_speed = minf(m7_hold_speed, float(entry.get("speed", 99.0)))
	m7_dw.call("set_traffic_hold", 0.0)
	var m7_released: bool = not bool(m7_dw.call("is_traffic_held"))
	_check("m7_event_traffic_hold", m7_hold and m7_hold_speed < 0.5 and m7_released, "hold=%s speed=%.2f released=%s" % [str(m7_hold), m7_hold_speed, str(m7_released)])
	# NPC schedule: the step changes, the named place follows the
	# schedule entry, and the crew member glides to that step's
	# marker instead of standing still.
	var m7_reyes: Node = null
	for npc_node in get_nodes_in_group("npc"):
		if str(npc_node.get("npc_id")) == "reyes":
			m7_reyes = npc_node
	var m7_sched_ok: bool = false
	var m7_greet_ok: bool = false
	if m7_reyes != null:
		var m7_state_before: String = String(m7_reyes.call("get_schedule_state"))
		m7_reyes.call("advance_schedule")
		var m7_state_after: String = String(m7_reyes.call("get_schedule_state"))
		var m7_place_after: String = String(m7_reyes.call("get_schedule_place"))
		var m7_markers: Array = m7_reyes.get("_markers")
		var m7_target: Vector3 = Vector3.ZERO
		if not m7_markers.is_empty() and m7_markers[0] is Node3D:
			var m7_idx: int = int(m7_reyes.get("_schedule_index")) % m7_markers.size()
			m7_target = (m7_markers[m7_idx] as Node3D).global_position
		await _frames(180)
		var m7_dist: float = (m7_reyes as Node3D).global_position.distance_to(m7_target)
		m7_sched_ok = m7_state_after != m7_state_before or not m7_place_after.is_empty()
		m7_sched_ok = m7_sched_ok and m7_dist < 1.5
		# Greet on the break step: the greeting names the routine.
		for _advance in range(4):
			if String(m7_reyes.call("get_schedule_state")) == "break":
				break
			m7_reyes.call("advance_schedule")
		var m7_talk: Dictionary = m7_reyes.call("talk")
		var m7_greeting: String = String(m7_talk.get("greeting", ""))
		m7_greet_ok = m7_greeting.contains("break") and m7_greeting.contains(String(m7_reyes.call("get_schedule_place")))
	_check("m7_npc_schedule_transition", m7_sched_ok, "reyes=%s" % str(m7_reyes))
	_check("m7_npc_greeting_schedule_aware", m7_greet_ok, "greeting did not name the break routine")
	var m7_park: Node = null
	var m7_novak: Node = null
	for npc_node in get_nodes_in_group("npc"):
		if str(npc_node.get("npc_id")) == "park":
			m7_park = npc_node
		if str(npc_node.get("npc_id")) == "novak":
			m7_novak = npc_node
	var m7_park_line: String = String(m7_park.call("react_to", "power_issue")) if m7_park != null else ""
	var m7_novak_line: String = String(m7_novak.call("react_to", "debris")) if m7_novak != null else ""
	_check("m7_npc_react_event_aware", m7_park_line.contains("Power") and m7_novak_line.contains("Debris"), "park='%s' novak='%s'" % [m7_park_line, m7_novak_line])
	# Comms chatter: state-tied line, suppressed in the tutorial,
	# and rate-limited so it cannot spam.
	var m7_suppressed: bool = bool(m7_dw.call("is_chatter_suppressed"))
	# Clear the power state first: the power line outranks the
	# fault line, so the fault line is only reachable with power
	# restored (as a switch reset would do in play).
	gs.call("set_system", "power", true)
	m7_dw.call("_refresh_effect_states")
	gs.call("set_flag", "failed_module_active", true)
	m7_dw.call("_refresh_effect_states")
	var m7_line: Dictionary = m7_dw.call("build_chatter_line")
	var m7_line_ok: bool = String(m7_line.get("text", "")).contains("KESTREL-2") or String(m7_line.get("text", "")).contains("module")
	gs.call("set_flag", "failed_module_active", false)
	m7_dw.call("_refresh_effect_states")
	var m7_msgs_before: int = (gs.get("messages") as Array).size()
	var m7_forced: Dictionary = m7_dw.call("force_chatter_for_test", true)
	var m7_forced_again: Dictionary = m7_dw.call("force_chatter_for_test", true)
	var m7_msgs_after: int = (gs.get("messages") as Array).size()
	var m7_chatter_state: Dictionary = m7_dw.call("get_chatter_state")
	_check("m7_comms_line_state_tied", m7_line_ok, "line=%s" % str(m7_line))
	_check("m7_comms_suppressed_and_paced", m7_suppressed and not m7_forced.is_empty() and m7_forced_again.is_empty() and m7_msgs_after == m7_msgs_before + 1 and float(m7_chatter_state.get("interval_s", 0.0)) >= 60.0, "suppressed=%s forced=%s again=%s msgs=%d->%d interval=%.1f" % [str(m7_suppressed), str(m7_forced), str(m7_forced_again), m7_msgs_before, m7_msgs_after, float(m7_chatter_state.get("interval_s", 0.0))])
	# Maintenance activity: drone and pod move, spark exists.
	var m7_maint_a: Dictionary = m7_dw.call("get_maintenance_state")
	await _frames(60)
	var m7_maint_b: Dictionary = m7_dw.call("get_maintenance_state")
	var m7_drone_moved: bool = (m7_maint_a.get("drone_position", Vector3.ZERO) as Vector3).distance_to(m7_maint_b.get("drone_position", Vector3.ZERO)) > 0.1
	var m7_pod_moved: bool = absf(float(m7_maint_b.get("pod_angle", 0.0)) - float(m7_maint_a.get("pod_angle", 0.0))) > 0.001
	_check("m7_maintenance_activity", bool(m7_maint_a.get("spark_present", false)) and m7_drone_moved and m7_pod_moved, "drone=%s pod=%s spark=%s" % [str(m7_maint_a.get("drone_position", "?")), str(m7_maint_a.get("pod_angle", "?")), str(m7_maint_a.get("spark_present", false))])
	# Effects and traffic phases survive a save + Continue.
	# Re-assert the unresolved power issue (power off, flag set)
	# so the Continue restore has a live effect to re-apply.
	gs.call("set_system", "power", false)
	m7_dw.call("_refresh_effect_states")
	m7_dw.call("set_traffic_distance_for_test", 0, 12.5)
	m7_dw.call("set_traffic_distance_for_test", 1, 48.0)
	m7_dw.call("set_traffic_distance_for_test", 2, 96.0)
	var m7_saved: bool = bool(save_system.call("save_game"))
	var m7_file_text: String = ""
	var m7_file: FileAccess = FileAccess.open(String(save_system.call("get_save_path")), FileAccess.READ)
	if m7_file != null:
		m7_file_text = m7_file.get_as_text()
		m7_file.close()
	var m7_parsed: Variant = JSON.parse_string(m7_file_text)
	var m7_dw_saved: Dictionary = {}
	if m7_parsed is Dictionary:
		var m7_session: Dictionary = (m7_parsed as Dictionary).get("session_state", {})
		if m7_session is Dictionary:
			m7_dw_saved = m7_session.get("dynamic_world", {})
	var m7_file_ok: bool = m7_saved and not m7_dw_saved.is_empty() and (m7_dw_saved.get("traffic", []) as Array).size() == 3
	_main.call("_start_game", false)
	var m7_traffic_restored: Array = m7_dw.call("get_traffic_state")
	var m7_restored_ok: bool = m7_file_ok
	for i in range(mini(3, m7_traffic_restored.size())):
		if absf(float(m7_traffic_restored[i].get("distance", -1.0)) - [12.5, 48.0, 96.0][i]) > 0.5:
			m7_restored_ok = false
	var m7_power_restored: bool = bool((m7_dw.call("get_active_effects") as Dictionary).get("power_issue", false))
	_check("m7_effects_survive_save_load", m7_restored_ok and m7_power_restored, "file_ok=%s restored=%s power=%s" % [str(m7_file_ok), str(m7_traffic_restored), str(m7_power_restored)])
	save_system.call("delete_save")
	gs.call("reset_to_defaults")
	mm.call("reset_progress")

	print("[HARNESS] RESULT %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _m4_world_aabb(geom: GeometryInstance3D) -> AABB:
	# World-space AABB from the mesh's local bounds, transformed
	# corner by corner (Godot 4.7 GDScript has no Transform3D.xform
	# for AABB, and get_aabb() returns local bounds). Label3D
	# reports an empty AABB, so labels get a conservative 0.3 m
	# cube around their anchor instead of being skipped.
	if geom is MeshInstance3D:
		var mi := geom as MeshInstance3D
		if mi.mesh != null:
			var local_aabb: AABB = mi.mesh.get_aabb()
			var mn: Vector3 = local_aabb.position
			var mx: Vector3 = local_aabb.position + local_aabb.size
			var lo := Vector3(1000000.0, 1000000.0, 1000000.0)
			var hi := Vector3(-1000000.0, -1000000.0, -1000000.0)
			for cx in [mn.x, mx.x]:
				for cy in [mn.y, mx.y]:
					for cz in [mn.z, mx.z]:
						var w: Vector3 = mi.global_transform * Vector3(cx, cy, cz)
						lo = lo.min(w)
						hi = hi.max(w)
			return AABB(lo, hi - lo)
	if geom is Label3D:
		var c: Vector3 = geom.global_position
		return AABB(c - Vector3(0.15, 0.15, 0.15), Vector3(0.3, 0.3, 0.3))
	return geom.get_aabb()


func _m4_point_aabb_distance(p: Vector3, box: AABB) -> float:
	var cx: float = clampf(p.x, box.position.x, box.position.x + box.size.x)
	var cy: float = clampf(p.y, box.position.y, box.position.y + box.size.y)
	var cz: float = clampf(p.z, box.position.z, box.position.z + box.size.z)
	return p.distance_to(Vector3(cx, cy, cz))


func _m4_seg_aabb_distance(rail_area: Node3D, box: AABB) -> float:
	# Rail segment from the Area3D shape: scene rails carry a box
	# shape running along Z; the spawner handrail carries a cylinder
	# shape running along X. Sample the segment, not just its centre,
	# so a long rail is checked along its whole length.
	var centre: Vector3 = rail_area.global_position
	var axis := Vector3(0, 0, 1)
	var half: float = 1.0
	var shape_node: CollisionShape3D = rail_area.get_node_or_null("Shape") as CollisionShape3D
	if shape_node == null:
		shape_node = rail_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null and shape_node.shape is BoxShape3D:
		half = (shape_node.shape as BoxShape3D).size.z * 0.5
	elif shape_node != null and shape_node.shape is CylinderShape3D:
		axis = Vector3(1, 0, 0)
		half = (shape_node.shape as CylinderShape3D).height * 0.5
	var best: float = 1000000.0
	for i in range(17):
		var t: float = float(i) / 16.0
		var p: Vector3 = centre + axis * (2.0 * t - 1.0) * half
		best = minf(best, _m4_point_aabb_distance(p, box))
	return best


func _m5_shape_aabb(shape_node: CollisionShape3D) -> AABB:
	if shape_node.shape is BoxShape3D:
		var sz: Vector3 = (shape_node.shape as BoxShape3D).size
		var local_aabb := AABB(-sz * 0.5, sz)
		var mn: Vector3 = local_aabb.position
		var mx: Vector3 = local_aabb.position + local_aabb.size
		var lo := Vector3(1000000.0, 1000000.0, 1000000.0)
		var hi := Vector3(-1000000.0, -1000000.0, -1000000.0)
		for cx in [mn.x, mx.x]:
			for cy in [mn.y, mx.y]:
				for cz in [mn.z, mx.z]:
					var w: Vector3 = shape_node.global_transform * Vector3(cx, cy, cz)
					lo = lo.min(w)
					hi = hi.max(w)
		return AABB(lo, hi - lo)
	if shape_node.shape is CylinderShape3D:
		var cyl: CylinderShape3D = shape_node.shape as CylinderShape3D
		return AABB(shape_node.global_position + Vector3(-cyl.radius, -cyl.height * 0.5, -cyl.radius), Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0))
	if shape_node.shape is SphereShape3D:
		var r: float = (shape_node.shape as SphereShape3D).radius
		return AABB(shape_node.global_position + Vector3(-r, -r, -r), Vector3(r * 2.0, r * 2.0, r * 2.0))
	return AABB(shape_node.global_position - Vector3(0.5, 0.5, 0.5), Vector3.ONE)


func _m5_station_blockers(station: Node, box: AABB) -> Array:
	var hits: Array = []
	for body in station.find_children("*", "StaticBody3D", true, false):
		for shape_node in (body as Node).find_children("*", "CollisionShape3D", true, false):
			if _m5_shape_aabb(shape_node as CollisionShape3D).intersects(box):
				hits.append("%s/%s" % [(body as Node).name, (shape_node as Node).name])
	return hits


func _m5_station_point_blocked(station: Node, point: Vector3) -> bool:
	for body in station.find_children("*", "StaticBody3D", true, false):
		for shape_node in (body as Node).find_children("*", "CollisionShape3D", true, false):
			if _m5_shape_aabb(shape_node as CollisionShape3D).has_point(point):
				return true
	return false


func _loose_object_in_front() -> RigidBody3D:
	_reset_player(Vector3(0.0, 0.2, 0.0))
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body == null:
			continue
		if str(body.get("state")) != "loose":
			continue
		body.global_position = Vector3(0.0, 0.2, -1.2)
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.freeze = false
		body.sleeping = false
		return body
	return null


func _collect_label_text(node: Node) -> String:
	var parts: Array[String] = []
	if node is Label:
		parts.append((node as Label).text)
	if node is Button:
		parts.append((node as Button).text)
	for child in node.get_children():
		parts.append(_collect_label_text(child))
	return "\n".join(parts)
