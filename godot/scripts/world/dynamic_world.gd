# DynamicWorld (M7) — the orbital neighbourhood stays alive.
# Owns, inside the existing locations only:
#  - distant traffic: three small craft on closed loops between the
#    existing locations, continuous arc-length motion, no teleports,
#    with a separation slow-down so no craft passes through the
#    player, the shuttle, or the station;
#  - maintenance/salvage activity: a welding spark and a loose panel
#    at the satellite worksite, a salvage drone working the debris
#    field, and a service pod circling the station exterior;
#  - visible event effects: the station power issue darkens the
#    port beacon and holds the service pod; the failed-module fault
#    lights a red beacon and speeds the worksite spark; a debris
#    warning holds traffic (craft slow to a stop, strobes amber);
#  - comms chatter: radio lines tied to current mission/world state,
#    paced (first at 45 s, then every 75 s), suppressed during the
#    First Shift tutorial and while any dialogue/tablet/board UI is
#    open, so it never spams the player during objectives.
# No new locations, missions, or gameplay systems. Traffic and
# maintenance craft are visual-only Node3Ds (no collision, no
# groups except "m7_traffic"). All state that must survive a
# quit/relaunch rides in get_session_state()/apply_session_state(),
# collected by SaveSystem like the EVA/airlock state in M6.
extends Node

signal comms_chatter(speaker: String, text: String)

const STATION_POS: Vector3 = Vector3(0, 0, -400)
const HAULER_POS: Vector3 = Vector3(180, 40, -300)
const WORKSITE_POS: Vector3 = Vector3(-160, 60, -350)
const DEBRIS_POS: Vector3 = Vector3(0, -80, -500)
const CHATTER_FIRST_S: float = 45.0
const CHATTER_INTERVAL_S: float = 75.0
const SEPARATION_M: float = 14.0

var _time: float = 0.0
var _traffic: Array = []
var _routes: Array = []
var _traffic_hold_until: float = -1.0
var _power_issue: bool = false
var _module_fault: bool = false
var _flag_poll: float = 0.0
var _chatter_next: float = CHATTER_FIRST_S
var _chatter_interval: float = CHATTER_INTERVAL_S
var _chatter_count: int = 0
var _last_chatter_text: String = ""
var _last_chatter_time: float = -100000.0
var _chatter_log: Array = []

var _spark: MeshInstance3D = null
var _spark_mat: StandardMaterial3D = null
var _spark_phase: float = 0.0
var _fault_beacon: MeshInstance3D = null
var _fault_beacon_mat: StandardMaterial3D = null
var _loose_panel: MeshInstance3D = null
var _port_beacon: MeshInstance3D = null
var _port_beacon_mat: StandardMaterial3D = null
var _service_pod: Node3D = null
var _pod_beacon_mat: StandardMaterial3D = null
var _pod_angle: float = 0.0
var _salvage_drone: Node3D = null
var _drone_arm: MeshInstance3D = null
var _drone_beacon_mat: StandardMaterial3D = null
var _drone_anchors: Array = []
var _drone_anchor: int = 0
var _drone_dwell: float = 0.0
var _drone_parked: bool = false


func _ready() -> void:
	add_to_group("dynamic_world")
	_routes = _build_routes()
	_build_traffic()
	_build_maintenance()
	_refresh_effect_states()
	_place_all_traffic()


func _build_routes() -> Array:
	var station_loop: Array = [
		STATION_POS + Vector3(35, 10, -30), STATION_POS + Vector3(35, 10, 30),
		STATION_POS + Vector3(-35, 10, 30), STATION_POS + Vector3(-35, 10, -30),
	]
	var hauler_run: Array = [
		Vector3(25, 18, -70), Vector3(110, 30, -180),
		HAULER_POS + Vector3(-25, 18, 35), HAULER_POS + Vector3(25, 18, -35),
		Vector3(110, 30, -240), Vector3(25, 18, -120),
	]
	var worksite_run: Array = [
		STATION_POS + Vector3(-30, 14, -25), Vector3(-90, 30, -395),
		WORKSITE_POS + Vector3(35, 18, 30), WORKSITE_POS + Vector3(-35, 18, -30),
		Vector3(-90, 30, -410), STATION_POS + Vector3(-30, 14, 25),
	]
	return [
		{"id": "station_loop", "points": station_loop, "speed": 9.0, "colour": Color(0.75, 0.78, 0.82)},
		{"id": "hauler_run", "points": hauler_run, "speed": 14.0, "colour": Color(0.82, 0.68, 0.45)},
		{"id": "worksite_run", "points": worksite_run, "speed": 11.0, "colour": Color(0.55, 0.72, 0.78)},
	]


func _route_lengths(points: Array) -> Array:
	var lengths: Array = []
	var total: float = 0.0
	for i in range(points.size()):
		var seg: float = (points[i] as Vector3).distance_to(points[(i + 1) % points.size()])
		lengths.append(seg)
		total += seg
	return [lengths, total]


func _point_at(points: Array, lengths: Array, total: float, distance: float) -> Array:
	var d: float = fmod(distance, total)
	if d < 0.0:
		d += total
	for i in range(points.size()):
		var seg: float = float(lengths[i])
		if d <= seg:
			var a: Vector3 = points[i]
			var b: Vector3 = points[(i + 1) % points.size()]
			var t: float = 0.0 if seg <= 0.0 else d / seg
			var pos: Vector3 = a.lerp(b, t)
			var tangent: Vector3 = (b - a).normalized()
			return [pos, tangent]
		d -= seg
	return [points[0], (points[1] - points[0]).normalized()]


func _mat(colour: Color, emission: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.metallic = 0.4
	mat.roughness = 0.55
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = colour
		mat.emission_energy_multiplier = emission
	return mat


func _box(parent: Node, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	mesh_inst.mesh = mesh
	mesh_inst.position = pos
	mesh_inst.set_surface_override_material(0, mat)
	parent.add_child(mesh_inst)
	return mesh_inst


func _sphere(parent: Node, node_name: String, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	mesh_inst.name = node_name
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh_inst.mesh = mesh
	mesh_inst.position = pos
	mesh_inst.set_surface_override_material(0, mat)
	parent.add_child(mesh_inst)
	return mesh_inst


func _build_traffic() -> void:
	for route in _routes:
		var craft: Node3D = Node3D.new()
		craft.name = "M7_Traffic_" + String(route["id"])
		craft.add_to_group("m7_traffic")
		var hull_mat: StandardMaterial3D = _mat(Color(route["colour"]))
		_box(craft, "M7_Hull", Vector3(1.4, 1.1, 3.4), Vector3.ZERO, hull_mat)
		_box(craft, "M7_Cab", Vector3(1.0, 0.5, 0.9), Vector3(0, 0.55, -0.9), _mat(Color(0.15, 0.2, 0.25), 0.4))
		_box(craft, "M7_PanelL", Vector3(2.2, 0.06, 1.1), Vector3(-1.7, 0.0, 0.3), _mat(Color(0.1, 0.22, 0.45), 0.2))
		_box(craft, "M7_PanelR", Vector3(2.2, 0.06, 1.1), Vector3(1.7, 0.0, 0.3), _mat(Color(0.1, 0.22, 0.45), 0.2))
		var engine_mat: StandardMaterial3D = _mat(Color(0.5, 0.75, 1.0), 2.0)
		_sphere(craft, "M7_Engine", 0.22, Vector3(0, 0, 1.85), engine_mat)
		_sphere(craft, "M7_NavL", 0.12, Vector3(-0.75, 0.3, -1.2), _mat(Color(1.0, 0.2, 0.15), 1.6))
		_sphere(craft, "M7_NavR", 0.12, Vector3(0.75, 0.3, -1.2), _mat(Color(0.2, 1.0, 0.3), 1.6))
		var strobe_mat: StandardMaterial3D = _mat(Color(1.0, 1.0, 1.0), 2.5)
		var strobe: MeshInstance3D = _sphere(craft, "M7_Strobe", 0.14, Vector3(0, 0.7, 0.0), strobe_mat)
		var beacon_mat: StandardMaterial3D = _mat(Color(1.0, 0.6, 0.15), 1.8)
		_sphere(craft, "M7_Beacon", 0.12, Vector3(0, -0.6, 0.0), beacon_mat)
		add_child(craft)
		var info: Array = _route_lengths(route["points"])
		_traffic.append({
			"id": String(route["id"]),
			"node": craft,
			"strobe": strobe,
			"strobe_mat": strobe_mat,
			"beacon_mat": beacon_mat,
			"points": route["points"],
			"lengths": info[0],
			"total": float(info[1]),
			"speed": float(route["speed"]),
			"distance": float(_traffic.size()) * 37.0,
			"speed_factor": 1.0,
			"current_speed": float(route["speed"]),
		})


func _find_node_named(root: Node, node_name: String) -> Node:
	if root == null:
		return null
	if root.name == node_name:
		return root
	for child in root.get_children():
		var found: Node = _find_node_named(child, node_name)
		if found != null:
			return found
	return null


func _world_node(location_id: String) -> Node:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return null
	var world: Node = parent_node.get_node_or_null("WorldManager")
	if world != null and world.has_method("get_loaded_location"):
		return world.call("get_loaded_location", location_id)
	return null


func _build_maintenance() -> void:
	# Worksite: welding spark + loose panel + fault beacon near the
	# replaceable KESTREL-2 module; the existing scene FaultLight
	# mesh is left untouched (its material is shared).
	var worksite: Node = _world_node("satellite_worksite")
	var module_node: Node3D = null
	if worksite != null:
		module_node = _find_node_named(worksite, "ReplaceableModule") as Node3D
	var module_local: Vector3 = Vector3(1.2, 0.9, 0.55)
	if module_node != null:
		module_local = module_node.position
	if worksite is Node3D:
		_spark_mat = _mat(Color(1.0, 0.9, 0.55), 3.0)
		_spark = _sphere(worksite as Node3D, "M7_Spark", 0.09, module_local + Vector3(0.35, 0.45, 0.0), _spark_mat)
		_fault_beacon_mat = _mat(Color(1.0, 0.15, 0.1), 2.5)
		_fault_beacon = _sphere(worksite as Node3D, "M7_FaultBeacon", 0.16, module_local + Vector3(0, 1.0, 0), _fault_beacon_mat)
		_fault_beacon.visible = false
		_loose_panel = _box(worksite as Node3D, "M7_LoosePanel", Vector3(0.7, 0.5, 0.06), module_local + Vector3(0.9, 0.2, 0.4), _mat(Color(0.7, 0.72, 0.75)))
	# Station exterior: blinking port beacon + service pod on a
	# circular exterior path. The pod is a child of this node (world
	# space), so it never inherits the station's far-field rail drift.
	var station: Node = _world_node("meridian_station")
	var port_pos: Vector3 = STATION_POS + Vector3(4.0, 2.2, -16.0)
	if station is Node3D:
		var port_node: Node3D = _find_node_named(station, "DockingPort") as Node3D
		if port_node != null:
			port_pos = port_node.global_position + Vector3(0, 1.9, 0)
	_port_beacon_mat = _mat(Color(0.2, 1.0, 0.35), 2.2)
	_port_beacon = _sphere(self, "M7_PortBeacon", 0.22, port_pos, _port_beacon_mat)
	_service_pod = Node3D.new()
	_service_pod.name = "M7_ServicePod"
	_box(_service_pod, "M7_PodHull", Vector3(1.1, 0.8, 1.8), Vector3.ZERO, _mat(Color(0.78, 0.75, 0.68)))
	_box(_service_pod, "M7_PodArm", Vector3(0.15, 0.15, 1.2), Vector3(0.5, -0.3, -0.9), _mat(Color(0.3, 0.32, 0.34)))
	_pod_beacon_mat = _mat(Color(1.0, 0.7, 0.2), 2.0)
	_sphere(_service_pod, "M7_PodBeacon", 0.13, Vector3(0, 0.5, 0), _pod_beacon_mat)
	add_child(_service_pod)
	# Debris field: salvage drone cycling between the three salvage
	# anchor nodes the scene already carries.
	var debris: Node = _world_node("debris_field")
	_drone_anchors.clear()
	if debris != null:
		for anchor_name in ["Salvage1", "Salvage2", "Salvage3"]:
			var anchor: Node3D = _find_node_named(debris, anchor_name) as Node3D
			if anchor != null:
				_drone_anchors.append(anchor.global_position)
	if _drone_anchors.is_empty():
		_drone_anchors = [DEBRIS_POS + Vector3(-6, 2, -4), DEBRIS_POS + Vector3(5, -1, 3), DEBRIS_POS + Vector3(0, 3, 6)]
	_salvage_drone = Node3D.new()
	_salvage_drone.name = "M7_SalvageDrone"
	_box(_salvage_drone, "M7_DroneHull", Vector3(0.9, 0.6, 1.3), Vector3.ZERO, _mat(Color(0.62, 0.6, 0.55)))
	_drone_arm = _box(_salvage_drone, "M7_DroneArm", Vector3(0.12, 0.12, 0.9), Vector3(0.35, -0.25, -0.6), _mat(Color(0.3, 0.32, 0.34)))
	_drone_beacon_mat = _mat(Color(1.0, 0.7, 0.2), 2.0)
	_sphere(_salvage_drone, "M7_DroneBeacon", 0.11, Vector3(0, 0.4, 0), _drone_beacon_mat)
	add_child(_salvage_drone)
	_salvage_drone.global_position = _drone_anchors[0]


func _place_all_traffic() -> void:
	for entry in _traffic:
		_place_traffic(entry)


func _place_traffic(entry: Dictionary) -> void:
	var placed: Array = _point_at(entry["points"], entry["lengths"], float(entry["total"]), float(entry["distance"]))
	var node: Node3D = entry["node"]
	node.global_position = placed[0]
	var tangent: Vector3 = placed[1]
	if tangent.length() > 0.01:
		node.global_transform = Transform3D(Basis.looking_at(tangent, Vector3.UP), placed[0])


func _player_position() -> Vector3:
	if not is_inside_tree():
		return Vector3(1e6, 1e6, 1e6)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	return Vector3(1e6, 1e6, 1e6)


func _process(delta: float) -> void:
	_time += delta
	_flag_poll += delta
	if _flag_poll >= 0.5:
		_flag_poll = 0.0
		_refresh_effect_states()
	_update_traffic(delta)
	_update_maintenance(delta)
	_update_chatter(delta)


func _update_traffic(delta: float) -> void:
	var held: bool = is_traffic_held()
	var player_pos: Vector3 = _player_position()
	for entry in _traffic:
		var want_factor: float = 0.0 if held else 1.0
		var node: Node3D = entry["node"]
		if not held:
			var dist_to_player: float = node.global_position.distance_to(player_pos)
			if dist_to_player < SEPARATION_M:
				want_factor = 0.0
		var factor: float = lerpf(float(entry["speed_factor"]), want_factor, minf(delta * 3.0, 1.0))
		entry["speed_factor"] = factor
		entry["current_speed"] = float(entry["speed"]) * factor
		entry["distance"] = float(entry["distance"]) + float(entry["current_speed"]) * delta
		_place_traffic(entry)
		# Strobe blink: white normally, amber while held. The blink
		# phase is shared so the three craft read as one system.
		var blink: bool = fmod(_time, 1.0) < 0.12
		(entry["strobe"] as MeshInstance3D).visible = blink
		var strobe_mat: StandardMaterial3D = entry["strobe_mat"]
		var want_colour: Color = Color(1.0, 0.6, 0.15) if held else Color(1.0, 1.0, 1.0)
		if strobe_mat.albedo_color != want_colour:
			strobe_mat.albedo_color = want_colour
			strobe_mat.emission = want_colour


func _update_maintenance(delta: float) -> void:
	_spark_phase += delta
	# Spark: brief flashes. Fast and bright while the module fault
	# is active (work under way), slow idle ticks otherwise.
	var period: float = 0.7 if _module_fault else 3.0
	if _spark != null:
		_spark.visible = fmod(_spark_phase, period) < 0.09
		_spark.scale = Vector3.ONE * (1.4 if _module_fault else 1.0)
	if _fault_beacon != null:
		_fault_beacon.visible = _module_fault and fmod(_time, 0.8) < 0.45
	if _loose_panel != null:
		var amp: float = 0.14 if _module_fault else 0.05
		_loose_panel.rotation.z = sin(_time * 0.6) * amp
		_loose_panel.rotation.x = sin(_time * 0.43 + 1.0) * amp * 0.6
	# Port beacon: steady blink, dark while the power issue holds.
	if _port_beacon != null:
		_port_beacon.visible = (not _power_issue) and fmod(_time, 1.4) < 0.9
	# Service pod: slow exterior circuit, held in place (red beacon)
	# while the power issue holds.
	if _service_pod != null:
		if not _power_issue:
			_pod_angle += delta * 0.03
		var pod_pos: Vector3 = STATION_POS + Vector3(cos(_pod_angle) * 26.0, 14.0, sin(_pod_angle) * 26.0)
		var tangent: Vector3 = Vector3(-sin(_pod_angle), 0, cos(_pod_angle))
		_service_pod.global_position = pod_pos
		_service_pod.global_transform = Transform3D(Basis.looking_at(tangent, Vector3.UP), pod_pos)
		_pod_beacon_mat.albedo_color = Color(1.0, 0.15, 0.1) if _power_issue else Color(1.0, 0.7, 0.2)
		_pod_beacon_mat.emission = _pod_beacon_mat.albedo_color
	# Salvage drone: work the anchors, dwell to grapple at each one.
	# Once the salvage run is complete it parks at the first anchor.
	if _salvage_drone != null and not _drone_anchors.is_empty():
		_drone_parked = _mission_completed("salvage_run")
		var target: Vector3 = _drone_anchors[_drone_anchor % _drone_anchors.size()]
		if _drone_parked:
			target = _drone_anchors[0]
			_salvage_drone.global_position = _salvage_drone.global_position.lerp(target, minf(delta * 2.0, 1.0))
			_drone_beacon_mat.albedo_color = Color(0.9, 0.9, 0.9)
			_drone_beacon_mat.emission = _drone_beacon_mat.albedo_color
			if _drone_arm != null:
				_drone_arm.rotation.x = 0.0
		else:
			var to_target: Vector3 = target - _salvage_drone.global_position
			if _drone_dwell > 0.0:
				_drone_dwell -= delta
				if _drone_arm != null:
					_drone_arm.rotation.x = 0.5
			elif to_target.length() < 0.6:
				# Arrived: grapple-dwell here, then work the next
				# anchor. The anchor advances now so the dwell
				# (which blocks movement above) is spent in place
				# and the drone leaves for the next anchor after.
				_drone_dwell = 4.0
				_drone_anchor = (_drone_anchor + 1) % _drone_anchors.size()
			else:
				var step: Vector3 = to_target.normalized() * minf(3.0 * delta, to_target.length())
				_salvage_drone.global_position += step
				var facing: Vector3 = to_target.normalized()
				_salvage_drone.global_transform = Transform3D(Basis.looking_at(facing, Vector3.UP), _salvage_drone.global_position)
				if _drone_arm != null:
					_drone_arm.rotation.x = 0.0
			var salvage_current: bool = _current_mission_id() == "salvage_run"
			_drone_beacon_mat.albedo_color = Color(0.2, 1.0, 0.3) if salvage_current else Color(1.0, 0.7, 0.2)
			_drone_beacon_mat.emission = _drone_beacon_mat.albedo_color


func _mission_completed(mission_id: String) -> bool:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("get_flag"):
		return bool(gs.call("get_flag", "mission_" + mission_id + "_completed", false))
	var mm: Node = _mission_manager()
	if mm != null and mm.has_method("is_mission_completed"):
		return bool(mm.call("is_mission_completed", mission_id))
	return false


func _current_mission_id() -> String:
	var mm: Node = _mission_manager()
	if mm != null and mm.has_method("get_current_mission_id"):
		return String(mm.call("get_current_mission_id"))
	return ""


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _mission_manager() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("MissionManager")


func _get_flag(key: String, default_value: Variant = null) -> Variant:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("get_flag"):
		return gs.call("get_flag", key, default_value)
	return default_value


func _refresh_effect_states() -> void:
	# Source of truth is GameState flags + the live power system, so
	# the effects follow a load, a switch reset, and a module repair
	# without a special restore path in each caller.
	var fault_flag: bool = bool(_get_flag("failed_module_active", false))
	var replaced: bool = bool(_get_flag("kestrel2_unit_replaced", false))
	_module_fault = fault_flag and not replaced
	var power_flag: bool = bool(_get_flag("event_station_power_issue_active", false))
	var power_on: bool = true
	var gs: Node = _game_state()
	if gs != null and gs.has_method("get_system"):
		power_on = bool(gs.call("get_system", "power"))
	_power_issue = power_flag and not power_on


func set_power_issue(_active: bool) -> void:
	# Kept for the EventDirector bridge; the flag poll in _process
	# is the source of truth (see _refresh_effect_states).
	_refresh_effect_states()


func set_module_fault(_active: bool) -> void:
	_refresh_effect_states()


func set_traffic_hold(seconds: float) -> void:
	if seconds <= 0.0:
		_traffic_hold_until = -1.0
		return
	_traffic_hold_until = _time + seconds


func is_traffic_held() -> bool:
	return _traffic_hold_until >= 0.0 and _time < _traffic_hold_until


func traffic_hold_remaining_s() -> float:
	if not is_traffic_held():
		return 0.0
	return _traffic_hold_until - _time


func traffic_count() -> int:
	return _traffic.size()


func get_traffic_state() -> Array:
	var states: Array = []
	for entry in _traffic:
		var node: Node3D = entry["node"]
		states.append({
			"id": String(entry["id"]),
			"position": node.global_position,
			"speed": float(entry["current_speed"]),
			"distance": float(entry["distance"]),
			"path_length": float(entry["total"]),
			"held": is_traffic_held(),
		})
	return states


func set_traffic_distance_for_test(index: int, distance: float) -> void:
	if index < 0 or index >= _traffic.size():
		return
	_traffic[index]["distance"] = distance
	_place_traffic(_traffic[index])


func get_maintenance_state() -> Dictionary:
	return {
		"spark_present": _spark != null,
		"spark_visible": _spark.visible if _spark != null else false,
		"fault_beacon_present": _fault_beacon != null,
		"fault_beacon_visible": _fault_beacon.visible if _fault_beacon != null else false,
		"module_fault": _module_fault,
		"power_issue": _power_issue,
		"loose_panel_present": _loose_panel != null,
		"port_beacon_visible": _port_beacon.visible if _port_beacon != null else false,
		"pod_position": _service_pod.global_position if _service_pod != null else Vector3.ZERO,
		"pod_angle": _pod_angle,
		"drone_position": _salvage_drone.global_position if _salvage_drone != null else Vector3.ZERO,
		"drone_anchor": _drone_anchor,
		"drone_parked": _drone_parked,
		"drone_beacon": _drone_beacon_mat.albedo_color if _drone_beacon_mat != null else Color.BLACK,
	}


func get_active_effects() -> Dictionary:
	return {
		"power_issue": _power_issue,
		"module_fault": _module_fault,
		"traffic_hold": is_traffic_held(),
		"traffic_hold_remaining_s": traffic_hold_remaining_s(),
	}


func reset_for_new_game() -> void:
	_traffic_hold_until = -1.0
	_chatter_next = CHATTER_FIRST_S
	_chatter_count = 0
	_last_chatter_text = ""
	_chatter_log.clear()
	_pod_angle = 0.0
	_drone_anchor = 0
	_drone_dwell = 0.0
	for i in range(_traffic.size()):
		_traffic[i]["distance"] = float(i) * 37.0
		_traffic[i]["speed_factor"] = 1.0
	_place_all_traffic()
	_refresh_effect_states()


# --- Comms chatter -------------------------------------------------------

func _main_node() -> Node:
	if not is_inside_tree():
		return null
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.is_in_group("orbit_zero_main"):
		return parent_node
	return get_tree().root.get_node_or_null("Main") if get_tree() != null else null


func _chatter_allowed_by_main() -> bool:
	var main_node: Node = _main_node()
	if main_node != null and main_node.has_method("comms_chatter_allowed"):
		return bool(main_node.call("comms_chatter_allowed"))
	# No main helper (standalone use): allow unless a dialogue-style
	# mode is visible through the UI manager.
	return true


func is_chatter_suppressed() -> bool:
	# Suppressed during the First Shift tutorial, while travelling
	# with a route set is NOT suppression (traffic lines belong
	# there); suppression is tutorial + UI-open only.
	if _current_mission_id() == "first_shift":
		return true
	return not _chatter_allowed_by_main()


func _display_name_for_mission(mission_id: String) -> String:
	var names: Dictionary = {
		"first_shift": "First Shift", "a_loose_end": "A Loose End",
		"station_arrival": "Station Arrival", "replace_the_unit": "Replace the Unit",
		"salvage_run": "Salvage Run", "unusual_signal": "Unusual Signal",
		"rescue_recovery": "Rescue Recovery", "cargo_delivery": "Cargo Delivery",
		"zero_g_hoops": "Zero-G Hoops", "orbital_photography": "Orbital Photography",
	}
	if names.has(mission_id):
		return String(names[mission_id])
	return mission_id.replace("_", " ")


func _context() -> Dictionary:
	var main_node: Node = _main_node()
	if main_node != null and main_node.has_method("get_comms_context"):
		var ctx: Variant = main_node.call("get_comms_context")
		if ctx is Dictionary:
			return ctx
	var gs: Node = _game_state()
	var fuel: float = 100.0
	if gs != null:
		fuel = float(gs.get("fuel"))
	return {
		"mission_id": _current_mission_id(),
		"location": "shuttle",
		"fuel": fuel,
		"power_issue": _power_issue,
		"module_fault": _module_fault,
		"traffic_hold": is_traffic_held(),
		"sunrise_active": false,
		"travelling": bool(_get_flag("travelling", false)),
		"npc_radio": "",
	}


func build_chatter_line() -> Dictionary:
	var ctx: Dictionary = _context()
	var mission_name: String = _display_name_for_mission(String(ctx.get("mission_id", "")))
	var lines: Array = []
	var speaker: String = "Mission Control"
	if bool(ctx.get("power_issue", false)):
		speaker = "Engineer Park"
		lines = [
			"Power bus is still tripped on the deck. Lights stay dim until someone resets it at the switch.",
			"Deck lights are out on one bus. I have the reset in hand, just keep clear of the panel.",
		]
	elif bool(ctx.get("module_fault", false)):
		speaker = "Mission Control"
		lines = [
			"The KESTREL-2 module fault is still open. The worksite beacon stays red until the unit is replaced.",
			"Worksite crew are still on that faulty module. Replace the Unit is on the board when you are ready.",
		]
	elif bool(ctx.get("traffic_hold", false)):
		speaker = "Pilot Novak"
		lines = [
			"Traffic is holding clear of the approach lane. Debris warning is still up, so nobody is moving fast.",
			"All three runs are holding position. We wait for tracking to clear the lane, then we go.",
		]
	elif float(ctx.get("fuel", 100.0)) < 25.0:
		speaker = "Mission Control"
		lines = [
			"Runner, fuel is below a quarter. Refuel at the station before you set another long route.",
		]
	elif bool(ctx.get("sunrise_active", false)):
		speaker = "Mission Control"
		lines = [
			"Sunrise pass is open. Earth is lit for photography for a short window, then it closes.",
		]
	elif bool(ctx.get("travelling", false)):
		speaker = "Pilot Novak"
		lines = [
			"Route is set and traffic has you on the board. Steady speed, no sudden burns.",
			"The hauler run just cleared your lane. Keep your speed and the lane stays yours.",
		]
	elif String(ctx.get("npc_radio", "")) != "":
		speaker = String(ctx.get("npc_radio", ""))
		lines = [
			"Radio check, all stations. Reading you clear from the social deck.",
		]
	elif String(ctx.get("location", "")) == "station":
		speaker = "Commander Reyes"
		lines = [
			"Station is calm. The service pod is still on its exterior circuit and the crew are on their routines.",
			"Meridian Station, all quiet. Crew routines are running and the board is up to date.",
		]
	elif not mission_name.is_empty():
		speaker = "Mission Control"
		lines = [
			"Checking in, Runner. %s is still your current tasking. Report when you have something worth reporting." % mission_name,
		]
	else:
		speaker = "Mission Control"
		lines = [
			"Meridian traffic: three runs on their lanes, worksite crew active, station holding steady.",
		]
	if lines.is_empty():
		return {}
	var line: String = String(lines[_chatter_count % lines.size()])
	if line == _last_chatter_text and lines.size() > 1:
		line = String(lines[(_chatter_count + 1) % lines.size()])
	return {"speaker": speaker, "text": line}


func _emit_chatter() -> Dictionary:
	var line: Dictionary = build_chatter_line()
	if line.is_empty():
		return {}
	_chatter_count += 1
	_last_chatter_text = String(line.get("text", ""))
	_last_chatter_time = _time
	_chatter_log.append(line.duplicate())
	while _chatter_log.size() > 10:
		_chatter_log.remove_at(0)
	var gs: Node = _game_state()
	if gs != null and gs.has_method("add_message"):
		gs.call("add_message", String(line.get("speaker", "")), String(line.get("text", "")))
	comms_chatter.emit(String(line.get("speaker", "")), String(line.get("text", "")))
	return line


func _update_chatter(_delta: float) -> void:
	if _time < _chatter_next:
		return
	_chatter_next = _time + _chatter_interval
	if is_chatter_suppressed():
		return
	_emit_chatter()


func set_chatter_interval_for_test(seconds: float) -> void:
	_chatter_interval = maxf(1.0, seconds)
	_chatter_next = _time + seconds


func force_chatter_for_test(ignore_suppression: bool = false) -> Dictionary:
	# Test/playtest delivery path: respects the 60 s anti-spam gap
	# unless suppression is explicitly bypassed by the caller.
	if not ignore_suppression and is_chatter_suppressed():
		return {}
	if _time - _last_chatter_time < 60.0 and _last_chatter_time > -1000.0:
		return {}
	return _emit_chatter()


func get_chatter_state() -> Dictionary:
	return {
		"count": _chatter_count,
		"interval_s": _chatter_interval,
		"first_at_s": CHATTER_FIRST_S,
		"next_in_s": maxf(0.0, _chatter_next - _time),
		"last_text": _last_chatter_text,
		"log": _chatter_log.duplicate(),
		"suppressed": is_chatter_suppressed(),
	}


# --- Save/load -----------------------------------------------------------

func get_session_state() -> Dictionary:
	var traffic_state: Array = []
	for entry in _traffic:
		traffic_state.append({"id": String(entry["id"]), "distance": float(entry["distance"])})
	return {
		"traffic": traffic_state,
		"pod_angle": _pod_angle,
		"drone_anchor": _drone_anchor,
		"chatter_count": _chatter_count,
		"chatter_next_offset": maxf(0.0, _chatter_next - _time),
		"traffic_hold_remaining_s": traffic_hold_remaining_s(),
	}


func apply_session_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	var traffic_state: Array = data.get("traffic", [])
	for saved in traffic_state:
		if not (saved is Dictionary):
			continue
		for entry in _traffic:
			if String(entry["id"]) == String(saved.get("id", "")):
				entry["distance"] = float(saved.get("distance", 0.0))
	_pod_angle = float(data.get("pod_angle", _pod_angle))
	_drone_anchor = int(data.get("drone_anchor", _drone_anchor))
	_chatter_count = int(data.get("chatter_count", _chatter_count))
	_chatter_next = _time + maxf(0.0, float(data.get("chatter_next_offset", CHATTER_FIRST_S)))
	var hold_left: float = float(data.get("traffic_hold_remaining_s", 0.0))
	_traffic_hold_until = _time + hold_left if hold_left > 0.0 else -1.0
	_place_all_traffic()
	_refresh_effect_states()
