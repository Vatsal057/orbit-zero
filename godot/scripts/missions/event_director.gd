# EventDirector (Module C) — fair, recoverable dynamic events.
# Data: res://data/events.json [{"id","family","context":[],"cooldown_s",
# "description","effect"}] per CONTRACTS.md.
# Fairness rules: respect per-event cooldowns; never stack a second
# high-pressure event (traffic/station fault families) within 60 seconds of
# the last one; effects are GameState flags + HUD/radio text only — the
# integrator wires any world change. Falls back to local flags when
# GameState is absent instead of crashing.
extends Node

signal event_triggered(id: String, description: String)

const EVENTS_PATH: String = "res://data/events.json"
const HIGH_PRESSURE_FAMILIES: Array = ["traffic", "station"]
const HIGH_PRESSURE_GAP_S: float = 60.0

var _events: Array = []
var _last_triggered: Dictionary = {}
var _last_event_time: float = -100000.0
var _last_event_family: String = ""
var _round_robin: int = 0
var _local_flags: Dictionary = {}
var _event_markers: Array = []
var _marker_lifetimes: Dictionary = {}


func _process(delta: float) -> void:
	# Event markers (debris / unusual object) drift slowly and expire.
	for marker in _event_markers.duplicate():
		if not is_instance_valid(marker):
			_event_markers.erase(marker)
			_marker_lifetimes.erase(marker)
			continue
		var left: float = float(_marker_lifetimes.get(marker, 0.0)) - delta
		_marker_lifetimes[marker] = left
		if marker is Node3D:
			(marker as Node3D).global_position += Vector3(0.05, 0.02, 0.0) * delta
		if left <= 0.0:
			_event_markers.erase(marker)
			_marker_lifetimes.erase(marker)
			marker.queue_free()


func _ready() -> void:
	load_events()


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")


func _set_flag(key: String, value: Variant) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("set_flag"):
		gs.set_flag(key, value)
		return
	if gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			flags[key] = value
			return
	_local_flags[key] = value


func load_events() -> void:
	_events.clear()
	if not FileAccess.file_exists(EVENTS_PATH):
		push_warning("EventDirector: events file missing: " + EVENTS_PATH)
		return
	var file: FileAccess = FileAccess.open(EVENTS_PATH, FileAccess.READ)
	if file == null:
		push_warning("EventDirector: could not open " + EVENTS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		var items: Variant = parsed.get("events", [])
		if items is Array:
			_events = items
	elif parsed is Array:
		_events = parsed
	if _events.is_empty():
		push_warning("EventDirector: no events parsed from " + EVENTS_PATH)


func get_event(id: String) -> Dictionary:
	for entry: Variant in _events:
		if entry is Dictionary and String(entry.get("id", "")) == id:
			return entry
	return {}


func get_all_event_ids() -> Array:
	var ids: Array = []
	for entry: Variant in _events:
		if entry is Dictionary:
			ids.append(String(entry.get("id", "")))
	return ids


func get_save_state() -> Dictionary:
	# M6: cooldown/last-event state persists across quit/relaunch
	# (cooldowns are unix times, so they keep running while the game
	# is closed). Event markers are transient and are NOT restored:
	# they expire on their own lifetimes anyway.
	return {
		"last_triggered": _last_triggered.duplicate(true),
		"last_event_time": _last_event_time,
		"last_event_family": _last_event_family,
		"round_robin": _round_robin,
	}


func apply_save_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	if data.get("last_triggered") is Dictionary:
		_last_triggered = (data.get("last_triggered") as Dictionary).duplicate(true)
	_last_event_time = float(data.get("last_event_time", _last_event_time))
	_last_event_family = String(data.get("last_event_family", _last_event_family))
	_round_robin = int(data.get("round_robin", _round_robin))


func restore_world_effects() -> void:
	# M6: re-apply the one sticky world effect whose flag persists
	# but whose visual change does not survive a scene reload: the
	# station power issue dims the deck light strips. Power-off
	# itself persists via GameState shuttle_systems.
	# M7: the same restore re-applies the DynamicWorld effects
	# (port beacon / service pod for the power issue, fault beacon
	# for the failed module), which are flag-driven and re-read by
	# the DynamicWorld flag poll, and asks it to refresh at once
	# instead of waiting for the next poll tick.
	if bool(_get_flag("event_station_power_issue_active", false)):
		_dim_station_light_strips()
	_notify_dynamic_world("station_power_issue")
	if bool(_get_flag("failed_module_active", false)) and not bool(_get_flag("kestrel2_unit_replaced", false)):
		_notify_dynamic_world("failed_module")


func _notify_dynamic_world(event_id: String) -> void:
	# M7 bridge: DynamicWorld owns the visible side of the power,
	# fault, and traffic-hold effects. Its flag poll is the source
	# of truth; this call only makes the effect appear at once.
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("dynamic_world"):
		if node == null:
			continue
		match event_id:
			"station_power_issue":
				if node.has_method("set_power_issue"):
					node.call("set_power_issue", true)
			"failed_module":
				if node.has_method("set_module_fault"):
					node.call("set_module_fault", true)
			"debris_warning":
				if node.has_method("set_traffic_hold"):
					node.call("set_traffic_hold", 20.0)


func clear_module_fault() -> void:
	# M7: the fault clears when the module is replaced (main calls
	# this from _on_module_replaced) or when the player handles it
	# at the worksite. The DynamicWorld fault beacon follows the
	# flag on its next poll; refresh it at once here.
	_set_flag("failed_module_active", false)
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("dynamic_world"):
		if node != null and node.has_method("set_module_fault"):
			node.call("set_module_fault", false)


func get_active_effects() -> Dictionary:
	# M7: what the player can currently see of the active events,
	# for the HUD, the harness, and the playtest log.
	var effects: Dictionary = {
		"power_issue": bool(_get_flag("event_station_power_issue_active", false)),
		"module_fault": bool(_get_flag("failed_module_active", false)),
		"traffic_hold": false,
		"traffic_hold_remaining_s": 0.0,
		"event_markers": _event_markers.size(),
	}
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("dynamic_world"):
			if node != null and node.has_method("get_active_effects"):
				var dw: Dictionary = node.call("get_active_effects")
				effects["power_issue"] = bool(dw.get("power_issue", effects["power_issue"]))
				effects["module_fault"] = bool(dw.get("module_fault", effects["module_fault"]))
				effects["traffic_hold"] = bool(dw.get("traffic_hold", false))
				effects["traffic_hold_remaining_s"] = float(dw.get("traffic_hold_remaining_s", 0.0))
	return effects


func get_cooldown(id: String) -> float:
	var event: Dictionary = get_event(id)
	if event.is_empty():
		return 0.0
	var cooldown_s: float = float(event.get("cooldown_s", 120.0))
	var last: float = float(_last_triggered.get(id, -100000.0))
	var now: float = Time.get_unix_time_from_system()
	var remaining: float = cooldown_s - (now - last)
	if remaining < 0.0:
		return 0.0
	return remaining


func _is_on_cooldown(id: String) -> bool:
	return get_cooldown(id) > 0.0


func _get_flag(key: String, default_value: Variant = null) -> Variant:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("get_flag"):
		return gs.call("get_flag", key, default_value)
	if gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary and flags.has(key):
			return flags[key]
	return _local_flags.get(key, default_value)


func _is_first_shift_active() -> bool:
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return false
	var mm: Node = tree.root.get_node_or_null("MissionManager")
	if mm != null and mm.has_method("get_current_mission_id"):
		return String(mm.call("get_current_mission_id")) == "first_shift"
	return false


func _is_reduced_motion() -> bool:
	var gs: Node = _game_state()
	if gs == null:
		return false
	return bool(gs.get("reduced_motion"))


func request_event(context: String) -> void:
	var eligible: Array = []
	for entry: Variant in _events:
		if not (entry is Dictionary):
			continue
		var contexts: Array = entry.get("context", [])
		if not contexts.has(context) and not contexts.has("any"):
			continue
		var event_id: String = String(entry.get("id", ""))
		if _is_on_cooldown(event_id):
			continue
		var family: String = String(entry.get("family", ""))
		var now: float = Time.get_unix_time_from_system()
		if HIGH_PRESSURE_FAMILIES.has(family) and HIGH_PRESSURE_FAMILIES.has(_last_event_family):
			if now - _last_event_time < HIGH_PRESSURE_GAP_S:
				continue
		# Director guards (Doc 10.4): no high-pressure events during
		# the First Shift tutorial, while travelling, or while the
		# player has reduced motion on (traffic warnings only).
		if HIGH_PRESSURE_FAMILIES.has(family):
			if _is_first_shift_active():
				continue
			if bool(_get_flag("travelling", false)):
				continue
			if family == "traffic" and _is_reduced_motion():
				continue
		eligible.append(entry)
	if eligible.is_empty():
		return
	# Deterministic round-robin (no RNG): fair rotation through eligible events.
	var picked: Dictionary = eligible[_round_robin % eligible.size()]
	_round_robin += 1
	trigger_event(String(picked.get("id", "")))


func trigger_event(id: String) -> void:
	var event: Dictionary = get_event(id)
	if event.is_empty():
		push_warning("EventDirector: unknown event id: " + id)
		return
	# Comms Upgrade (Doc 11.5): delayed-radio dropouts no longer occur.
	if id == "delayed_radio":
		var gs: Node = _game_state()
		if gs != null and gs.has_method("has_upgrade") and bool(gs.call("has_upgrade", "comms")):
			_set_flag("comms_clear", true)
			return
	var now: float = Time.get_unix_time_from_system()
	_last_triggered[id] = now
	_last_event_time = now
	_last_event_family = String(event.get("family", ""))
	_set_flag("event_" + id + "_active", true)
	_set_flag("event_" + id + "_last", now)
	_apply_world_effect(id)
	var description: String = String(event.get("description", ""))
	event_triggered.emit(id, description)


func _apply_world_effect(id: String) -> void:
	# World effects (Doc 10.3): every event changes the visible world,
	# not just flags (G14). The integrator's subtitle/warning for the
	# event description is the audible cue; the effects below are the
	# visible one.
	match id:
		"loose_toolbox":
			_unsecure_one_object("toolbox")
		"floating_food_packet":
			_drift_object_near_player("food_packet")
		"station_power_issue":
			_set_flag("event_station_power_issue_active", true)
			var gs: Node = _game_state()
			if gs != null and gs.has_method("set_system"):
				gs.call("set_system", "power", false)
			_dim_station_light_strips()
			_notify_dynamic_world("station_power_issue")
		"debris_warning":
			_spawn_event_marker("debris_warning", Color(0.85, 0.35, 0.2), 20.0)
			_notify_dynamic_world("debris_warning")
		"unusual_object":
			_set_flag("unusual_object_active", true)
			_spawn_event_marker("unusual_object", Color(0.4, 0.8, 0.9), 60.0)
			var gs3: Node = _game_state()
			if gs3 != null and gs3.has_method("record_discovery"):
				gs3.call("record_discovery", "unusual_object_seen", "Something small and unlisted drifted past: a fastener, a patch, a thing nobody can name.")
		"failed_module":
			_set_flag("failed_module_active", true)
			_set_flag("unlock_replace_the_unit", true)
			_notify_dynamic_world("failed_module")
			# Visible at the worksite: the failed module is the next
			# board job (unlock flag above); a radio message makes the
			# fault itself visible wherever the player is.
			var gs4: Node = _game_state()
			if gs4 != null and gs4.has_method("add_message"):
				gs4.call("add_message", "Mission Control", "An external module reports a fault. It can wait, but it will not fix itself. Replace the Unit is on the board.")
		"lost_experiment":
			_set_flag("event_lost_experiment_active", true)
			_move_science_kit()
		"npc_favour":
			_set_flag("npc_favour_active", true)
			_offer_npc_favour()
		"delayed_radio":
			var gs2: Node = _game_state()
			if gs2 != null and gs2.has_method("add_message"):
				gs2.call("add_message", "Mission Control", "Delayed message arrived out of order. Read twice before trusting it.")


func _offer_npc_favour() -> void:
	# The nearest crew member asks the favour (G14): a named message
	# plus a pending favour the NPC raises on next talk (npc.gd).
	var best: Node = null
	var best_dist: float = 1e9
	var origin: Vector3 = _player_position()
	for node in get_tree().get_nodes_in_group("npc"):
		if node is Node3D:
			var dist: float = (node as Node3D).global_position.distance_to(origin)
			if dist < best_dist:
				best_dist = dist
				best = node
	if best == null:
		return
	var npc_id: String = String(best.get("npc_id"))
	_set_flag("npc_favour_npc", npc_id)
	var gs: Node = _game_state()
	if gs != null and gs.has_method("add_message"):
		var display: String = npc_id
		if best.has_method("get_display_name"):
			display = String(best.call("get_display_name"))
		gs.call("add_message", display, "Could you do me a small favour when you have a moment? Carry something, find something, or check on someone.")


func _spawn_event_marker(marker_id: String, colour: Color, lifetime_s: float) -> void:
	# A small visible object near the player (debris shard / unlisted
	# object). The unusual-object marker joins the mission_object
	# group with object_id "unusual_object" so the photography framing
	# check can find it.
	if not is_inside_tree():
		return
	var marker: MeshInstance3D = MeshInstance3D.new()
	marker.name = "EventMarker_" + marker_id
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.3, 0.3, 0.3)
	marker.mesh = mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.emission_enabled = true
	material.emission = colour
	marker.set_surface_override_material(0, material)
	marker.add_to_group("mission_object")
	marker.set_meta("object_id", marker_id)
	if marker_id == "unusual_object":
		marker.set_meta("objective_id", "unusual_object")
	get_tree().root.add_child(marker)
	marker.global_position = _player_position() + Vector3(1.5, 0.5, -3.0)
	_event_markers.append(marker)
	_marker_lifetimes[marker] = lifetime_s


func get_event_markers() -> Array:
	return _event_markers.duplicate()


func _player_position() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	return Vector3.ZERO


func _object_state(body: RigidBody3D) -> String:
	var value: Variant = body.get("state")
	if value != null:
		return String(value)
	if body.has_meta("oz_state"):
		return String(body.get_meta("oz_state"))
	return "loose"


func _unsecure_one_object(object_id: String) -> void:
	# T3: never unsecure, move, or corrupt a held, secured, or stored
	# object. Prefer the named object only while it is genuinely loose;
	# otherwise drift the nearest other loose object, or do nothing.
	var target: RigidBody3D = null
	var fallback: RigidBody3D = null
	for node in get_tree().get_nodes_in_group("physics_object"):
		if not (node is RigidBody3D):
			continue
		var body: RigidBody3D = node as RigidBody3D
		var oid: Variant = body.get("object_id")
		if oid != null and String(oid) == object_id:
			target = body
		elif _object_state(body) == "loose" and fallback == null:
			fallback = body
	if target != null and _object_state(target) in ["held", "secured", "stored"]:
		target = null
	if target == null:
		target = fallback
	if target == null:
		return
	if target.has_method("set_state"):
		target.call("set_state", "loose")
	target.freeze = false
	target.global_position = _player_position() + Vector3(0.5, 0.3, -1.5)
	target.linear_velocity = Vector3(0.1, 0.05, 0.0)


func _drift_object_near_player(object_id: String) -> void:
	# T3: a stored or held object is never teleported by an event. If
	# the named object is held/secured/stored, drift the nearest other
	# loose object instead, or do nothing.
	var target: RigidBody3D = null
	var fallback: RigidBody3D = null
	for node in get_tree().get_nodes_in_group("physics_object"):
		if not (node is RigidBody3D):
			continue
		var body: RigidBody3D = node as RigidBody3D
		var oid: Variant = body.get("object_id")
		if oid != null and String(oid) == object_id:
			target = body
		elif _object_state(body) == "loose" and fallback == null:
			fallback = body
	if target != null and _object_state(target) in ["held", "secured", "stored"]:
		target = null
	if target == null:
		target = fallback
	if target == null:
		return
	target.global_position = _player_position() + Vector3(-0.6, 0.2, -1.2)
	target.linear_velocity = Vector3(0.05, 0.0, 0.02)


func _dim_station_light_strips() -> void:
	var root: Node = get_tree().root
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Node3D and (node.name == "WindowStripSocial" or node.name == "WindowStripCommand"):
			(node as Node3D).visible = false
		for child in node.get_children():
			stack.append(child)


func _move_science_kit() -> void:
	var root: Node = get_tree().root
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Node3D and node.has_meta("target_id") and String(node.get_meta("target_id")) == "science_kit":
			(node as Node3D).global_position += Vector3(1.5, 0.0, 0.0)
			return
		for child in node.get_children():
			stack.append(child)
