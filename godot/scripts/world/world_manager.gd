# WorldManager (Module C) — location instancing at CONTRACTS offsets.
# Simulation tiers (stub, documented): near = full physics/interaction,
# far = only the rail update below (distant craft move on a bounded rail,
# no full physics off-screen), off-screen = no updates at all. The full
# tier system (streaming in/out, LOD) is integrator work; this file
# provides the offsets, the scene map, and the far-field rail motion.
extends Node

const LOCATION_OFFSETS: Dictionary = {
	"shuttle": Vector3(0, 0, 0),
	"meridian_station": Vector3(0, 0, -400),
	"kestrel_hauler": Vector3(180, 40, -300),
	"satellite_worksite": Vector3(-160, 60, -350),
	"debris_field": Vector3(0, -80, -500),
	"derelict": Vector3(-320, -40, -450),
	"work_platform": Vector3(120, -60, -380),
}

const SCENE_PATHS: Dictionary = {
	"meridian_station": "res://scenes/world/station.tscn",
	"kestrel_hauler": "res://scenes/world/cargo_vehicle.tscn",
	"satellite_worksite": "res://scenes/world/satellite_worksite.tscn",
	"debris_field": "res://scenes/world/debris_field.tscn",
	"derelict": "res://scenes/world/derelict_asset.tscn",
	"work_platform": "res://scenes/world/work_platform.tscn",
}

var _loaded: Dictionary = {}
var _tiers: Dictionary = {}
var _rail_time: float = 0.0


func get_location_offset(id: String) -> Vector3:
	return LOCATION_OFFSETS.get(id, Vector3.ZERO)


func get_location_scene_path(id: String) -> String:
	return String(SCENE_PATHS.get(id, ""))


func get_loaded_location(id: String) -> Node:
	return _loaded.get(id, null)


func set_simulation_tier(id: String, tier: String) -> void:
	# Tiers: "near", "far", "off". Far = rail update only (see _process).
	_tiers[id] = tier


func get_simulation_tier(id: String) -> String:
	return String(_tiers.get(id, "near"))


func load_location(id: String) -> Node:
	if _loaded.has(id):
		return _loaded[id]
	var path: String = get_location_scene_path(id)
	if path.is_empty():
		push_warning("WorldManager: no scene for location: " + id)
		return null
	if not ResourceLoader.exists(path):
		push_warning("WorldManager: scene missing: " + path)
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		push_warning("WorldManager: could not load scene: " + path)
		return null
	var node: Node = packed.instantiate()
	if node is Node3D:
		(node as Node3D).position = get_location_offset(id)
	if is_inside_tree():
		add_child(node)
	_loaded[id] = node
	_tiers[id] = "near"
	return node


func unload_location(id: String) -> void:
	var node: Node = _loaded.get(id, null)
	if node != null and is_instance_valid(node):
		node.queue_free()
	_loaded.erase(id)
	_tiers.erase(id)


func _process(delta: float) -> void:
	# Simulation tiers (Doc 02.5/14.6): distance-driven. Far locations
	# drift on a small bounded rail; near locations are fully simulated.
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		for id: Variant in _loaded.keys():
			var dist: float = camera.global_position.distance_to(get_location_offset(String(id)))
			_tiers[String(id)] = "far" if dist > 150.0 else "near"
	# Far-field rail update only: distant craft drift on a small bounded
	# rail around their offset. No physics, no interaction at this tier.
	_rail_time += delta
	for id: Variant in _loaded.keys():
		# T13: Meridian Station is anchored (docked craft, deck and
		# hatch transit all assume its static offset). Drifting it
		# moved the deck and dock ports away from the positions the
		# transit and deck logic use. Other far locations keep rail.
		if String(id) == "meridian_station":
			continue
		if String(_tiers.get(id, "near")) != "far":
			continue
		var node: Variant = _loaded[id]
		if node is Node3D and is_instance_valid(node):
			var base: Vector3 = get_location_offset(String(id))
			var angle: float = _rail_time * 0.02
			(node as Node3D).position = base + Vector3(cos(angle) * 2.0, sin(angle) * 1.0, 0.0)
