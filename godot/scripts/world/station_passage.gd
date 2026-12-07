extends Node3D
## M5: modelled transfer tunnel from the Meridian Station docking
## port to the social-deck hatch. The player floats through it under
## the real zero-G controller; there is no position lerp inside the
## passage. The tunnel runs alongside the station spine at x = 4
## (station-local), from the mouth collar just past the docking-port
## plane (z = -16.5) to the deck front wall (z = 7.3), then through
## a carved bore in the social module and a real opening in the deck
## front wall. The social module shell and the deck wall are split
## around that bore in station.tscn; the other station modules keep
## their solid colliders and stay exterior-only (no invented
## interiors). Two operable hatches bound the passage: split leaves
## at the mouth, and the existing HatchPanel as a sliding deck door
## (it drops into a floor pocket when open). Handrails inside the
## bore use the existing "handrail" group, so the M3 handrail logic
## works here unchanged. No M3 tuning value is touched.
##
## Station-local bore: x 3.25..4.75, y 0.3..2.4, z -16.5..7.3.
## Player capsule is 0.7 m across and 1.7 m tall, so the bore leaves
## 0.4 m of side clearance and 0.2 m top/bottom at the 1.35 m
## centreline height.

const GROUP := "m5_passage"
const BORE_MIN := Vector3(3.25, 0.3, -16.5)
const BORE_MAX := Vector3(4.75, 2.4, 7.3)
const CENTRE := Vector3(4.0, 1.35, -4.6)

var _doors: Dictionary = {}
var _deck_door: Node3D = null


static func build(station: Node3D) -> Node3D:
	if station == null:
		return null
	if bool(station.get_meta("m5_passage_built", false)):
		return station.find_child("StationPassage", true, false) as Node3D
	station.set_meta("m5_passage_built", true)
	var script: GDScript = load("res://scripts/world/station_passage.gd") as GDScript
	var passage: Node3D = script.new() as Node3D
	passage.name = "StationPassage"
	passage.add_to_group("station_passage")
	station.add_child(passage)
	passage._build_all(station)
	return passage


func _build_all(station: Node3D) -> void:
	var painted: Material = OZMaterials.hull_painted()
	var worn: Material = OZMaterials.hull_worn()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var warm: Material = OZMaterials.emissive(Color(1.0, 0.82, 0.5), 1.0)
	var green: Material = OZMaterials.emissive(Color(0.35, 0.9, 0.5), 1.4)
	var amber: Material = OZMaterials.emissive(Color(0.95, 0.6, 0.25), 1.4)
	# --- Colliders: one StaticBody, wall boxes per segment. ---
	var body := StaticBody3D.new()
	body.name = "M5PassageBody"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var segments: Array = [
		[-16.5, -9.5], [-9.5, -2.5], [-2.5, 3.5], [3.5, 7.3],
	]
	for si in range(segments.size()):
		var seg: Array = segments[si]
		var z0: float = float(seg[0])
		var z1: float = float(seg[1])
		var zc: float = (z0 + z1) * 0.5
		var length: float = z1 - z0
		# Floor (top face at bore bottom y = 0.3), ceiling, side walls.
		_add_collider(body, "M5ColFloor", Vector3(1.74, 0.12, length), Vector3(4.0, 0.24, zc))
		_add_collider(body, "M5ColCeil", Vector3(1.74, 0.12, length), Vector3(4.0, 2.46, zc))
		_add_collider(body, "M5ColWallL", Vector3(0.12, 2.22, length), Vector3(3.19, 1.35, zc))
		_add_collider(body, "M5ColWallR", Vector3(0.12, 2.22, length), Vector3(4.81, 1.35, zc))
		# Interior wall faces (textured hull), exterior faces read
		# as worn hull from outside; corner bars close the seams.
		_box("M5TubeFloor", Vector3(1.74, 0.12, length), Vector3(4.0, 0.24, zc), painted)
		_box("M5TubeCeil", Vector3(1.74, 0.12, length), Vector3(4.0, 2.46, zc), worn)
		_box("M5TubeWallL", Vector3(0.12, 2.22, length), Vector3(3.19, 1.35, zc), painted)
		_box("M5TubeWallR", Vector3(0.12, 2.22, length), Vector3(4.81, 1.35, zc), painted)
		# Ceiling light strip for this segment.
		_box("M5LightStrip", Vector3(0.3, 0.04, length - 0.7), Vector3(4.0, 2.38, zc), warm)
		# Flush wall dressing so the long run does not read as
		# bare panels: a vent on the left wall, a small equipment
		# panel on the right, both clear of the bore centreline.
		_box("M5WallVent", Vector3(0.04, 0.5, 0.8), Vector3(3.26, 1.9, zc), dark)
		_box("M5WallPanel", Vector3(0.04, 0.6, 0.4), Vector3(4.74, 0.9, zc), painted)
		# Exterior side cladding (visual only): the painted wall
		# boxes read as a flat blue box from outside. Worn dark
		# cladding on the exposed run breaks it up. The last
		# segment runs inside the social module, so it gets none.
		if si < 3:
			_box("M5CladL", Vector3(0.04, 2.3, length - 0.1), Vector3(3.11, 1.35, zc), dark)
			_box("M5CladR", Vector3(0.04, 2.3, length - 0.1), Vector3(4.89, 1.35, zc), dark)
	# Corner bars along the full run.
	for cx in [3.22, 4.78]:
		for cy in [0.33, 2.37]:
			_box("M5CornerBar", Vector3(0.1, 0.1, 23.8), Vector3(cx, cy, -4.6), dark)
	# Rib frames at segment joints and at the ring/spoke crossings
	# (z = -6 and 0), so the tunnel reads as threaded through the
	# ring structure on purpose instead of clipping through it.
	for rz in [-16.5, -9.5, -6.0, -2.5, 0.0, 3.5, 7.3]:
		_box("M5RibTop", Vector3(1.98, 0.18, 0.24), Vector3(4.0, 2.55, rz), dark)
		_box("M5RibBottom", Vector3(1.98, 0.18, 0.24), Vector3(4.0, 0.15, rz), dark)
		_box("M5RibLeft", Vector3(0.18, 2.58, 0.24), Vector3(3.10, 1.35, rz), dark)
		_box("M5RibRight", Vector3(0.18, 2.58, 0.24), Vector3(4.90, 1.35, rz), dark)
	# Ceiling grips: short grab bars, flush to the ceiling.
	for gz in [-14.0, -10.0, -6.0, -2.0, 2.0, 6.0]:
		_box("M5Grip", Vector3(0.34, 0.07, 0.12), Vector3(4.0, 2.36, gz), dark)
	# Handrails along both bore walls (group "handrail": the M3
	# controller derives the axis from the longest shape dimension).
	for side in [-1.0, 1.0]:
		var rail_x: float = 4.0 + side * 0.58
		var rail := MeshInstance3D.new()
		rail.name = "M5HandrailMeshL" if side < 0.0 else "M5HandrailMeshR"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 23.4
		rail.mesh = cm
		rail.position = Vector3(rail_x, 1.35, -4.6)
		rail.rotation = Vector3(PI * 0.5, 0, 0)
		rail.set_surface_override_material(0, light_metal)
		rail.add_to_group(GROUP)
		add_child(rail)
		var area := Area3D.new()
		area.name = "M5HandrailL" if side < 0.0 else "M5HandrailR"
		area.collision_layer = 8
		area.collision_mask = 0
		area.position = Vector3(rail_x, 1.35, -4.6)
		area.add_to_group("handrail")
		var rshape := CollisionShape3D.new()
		var rbox := BoxShape3D.new()
		rbox.size = Vector3(0.2, 0.2, 23.4)
		rshape.shape = rbox
		area.add_child(rshape)
		add_child(area)
	# Lights inside the bore.
	for lz in [-13.0, -6.0, 0.5, 5.4]:
		_fill_light(Vector3(4.0, 1.9, lz), 0.85, 8.5)
	# Support struts from the tube underside down to the spine.
	# They stay below the bore floor (y < 0.18 across the bore
	# width): the first version ran diagonally through the bore
	# itself and read as a pipe across the tunnel.
	for pz in [-12.0, -5.0]:
		_pipe(Vector3(4.87, 0.15, pz), Vector3(0.7, -0.85, pz), 0.09, dark)
		_pipe(Vector3(3.13, 0.15, pz), Vector3(0.7, -0.85, pz), 0.09, dark)
	# Mouth collar ring, frame and guide truss back toward the port.
	var collar := MeshInstance3D.new()
	collar.name = "M5MouthCollar"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.02
	tm.outer_radius = 1.3
	tm.rings = 32
	tm.ring_segments = 12
	collar.mesh = tm
	collar.position = Vector3(4.0, 1.35, -16.55)
	collar.rotation = Vector3(PI * 0.5, 0, 0)
	collar.set_surface_override_material(0, light_metal)
	collar.add_to_group(GROUP)
	add_child(collar)
	_box("M5MouthFrameTop", Vector3(2.6, 0.16, 0.16), Vector3(4.0, 2.72, -16.5), dark)
	_box("M5MouthFrameBottom", Vector3(2.6, 0.16, 0.16), Vector3(4.0, -0.02, -16.5), dark)
	_box("M5MouthFrameL", Vector3(0.16, 2.9, 0.16), Vector3(2.7, 1.35, -16.5), dark)
	_box("M5MouthFrameR", Vector3(0.16, 2.9, 0.16), Vector3(5.3, 1.35, -16.5), dark)
	_pipe(Vector3(0.8, 0.2, -16.4), Vector3(3.1, 0.6, -16.4), 0.06, dark)
	_pipe(Vector3(0.8, 1.9, -16.4), Vector3(3.1, 2.3, -16.4), 0.06, dark)
	_sphere("M5MouthBeacon", 0.1, Vector3(4.0, 2.9, -16.55), green)
	_sphere("M5TrussBeacon", 0.08, Vector3(1.9, 1.35, -16.4), amber)
	_label("M5MouthLabel", "TRANSFER TUNNEL", Vector3(4.0, 3.25, -16.6), 0.004, true)
	# Deck-side hatch label and status lamp.
	_label("M5DeckLabel", "STATION HATCH", Vector3(4.0, 2.52, 7.48), 0.0025, false)
	_box("M5DeckLamp", Vector3(0.12, 0.12, 0.06), Vector3(4.95, 1.9, 7.42), green)
	_build_mouth_doors(painted, light_metal)
	_build_deck_door(station)


func _build_mouth_doors(painted: Material, light_metal: Material) -> void:
	# Two leaves that slide apart sideways when open. Each leaf
	# carries its own collider (blocks the bore when closed) and a
	# ray-visible Area with the passage_door meta, so T toggles it.
	for side in [-1.0, 1.0]:
		var door_id: String = "mouth_left" if side < 0.0 else "mouth_right"
		var closed := Vector3(4.0 + side * 0.375, 1.35, -16.5)
		var leaf := Node3D.new()
		leaf.name = "M5MouthDoorL" if side < 0.0 else "M5MouthDoorR"
		leaf.position = closed
		leaf.set_meta("passage_door", "mouth")
		add_child(leaf)
		var mesh := MeshInstance3D.new()
		mesh.name = "M5MouthLeaf"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.75, 2.1, 0.12)
		mesh.mesh = bm
		mesh.set_surface_override_material(0, light_metal)
		mesh.add_to_group(GROUP)
		leaf.add_child(mesh)
		var panel := MeshInstance3D.new()
		panel.name = "M5MouthLeafPanel"
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 1.8, 0.04)
		panel.mesh = pm
		panel.position = Vector3(0, 0, -0.07)
		panel.set_surface_override_material(0, painted)
		panel.add_to_group(GROUP)
		leaf.add_child(panel)
		var body := StaticBody3D.new()
		body.name = "M5MouthDoorBody"
		body.collision_layer = 1
		body.collision_mask = 0
		leaf.add_child(body)
		var cshape := CollisionShape3D.new()
		var cbox := BoxShape3D.new()
		cbox.size = Vector3(0.75, 2.1, 0.12)
		cshape.shape = cbox
		body.add_child(cshape)
		var area := Area3D.new()
		area.name = "M5MouthDoorArea"
		area.collision_layer = 8
		area.collision_mask = 0
		area.set_meta("passage_door", "mouth")
		leaf.add_child(area)
		var ashape := CollisionShape3D.new()
		var abox := BoxShape3D.new()
		abox.size = Vector3(0.75, 2.1, 0.3)
		ashape.shape = abox
		area.add_child(ashape)
		_doors[door_id] = {
			"node": leaf,
			"closed_pos": closed,
			"open_offset": Vector3(side * 0.8, 0, 0),
			"open": false,
			"t": 0.0,
			"rate": 1.25,
		}


func _build_deck_door(station: Node3D) -> void:
	# The existing HatchPanel becomes the deck door: it slides down
	# into a floor pocket when open. Its collider is added here (the
	# wall collider in the scene no longer covers the opening), and
	# the M1 deck-side wheel/spokes are reparented onto the panel so
	# they travel with the door instead of floating in the opening.
	_deck_door = station.find_child("HatchPanel", true, false) as Node3D
	if _deck_door == null:
		return
	_deck_door.set_meta("passage_door", "deck")
	var body := StaticBody3D.new()
	body.name = "M5HatchDoorBody"
	body.collision_layer = 1
	body.collision_mask = 0
	_deck_door.add_child(body)
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.5, 2.1, 0.12)
	cshape.shape = cbox
	body.add_child(cshape)
	for wheel_name in ["M1HatchWheel", "M1HatchSpokeH", "M1HatchSpokeV"]:
		var wheel: Node3D = station.find_child(wheel_name, true, false) as Node3D
		if wheel == null or wheel.get_parent() == _deck_door:
			continue
		var gpos: Vector3 = wheel.global_position
		var grot: Vector3 = wheel.global_rotation
		wheel.get_parent().remove_child(wheel)
		_deck_door.add_child(wheel)
		wheel.global_position = gpos
		wheel.global_rotation = grot
	_doors["deck"] = {
		"node": _deck_door,
		"closed_pos": _deck_door.position,
		"open_offset": Vector3(0, -2.1, 0),
		"open": false,
		"t": 0.0,
		"rate": 0.57,
	}


func _physics_process(delta: float) -> void:
	for door_id in _doors.keys():
		var door: Dictionary = _doors[door_id]
		var node: Node3D = door["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var target: float = 1.0 if bool(door["open"]) else 0.0
		var t: float = float(door["t"])
		if t == target:
			continue
		t = move_toward(t, target, float(door["rate"]) * delta)
		door["t"] = t
		node.position = (door["closed_pos"] as Vector3) + (door["open_offset"] as Vector3) * t


# --- Public API (called by main.gd and the harness) ---

func toggle_door(door_id: String) -> bool:
	if not _doors.has(door_id):
		return false
	var door: Dictionary = _doors[door_id]
	door["open"] = not bool(door["open"])
	return true


func toggle_mouth_doors() -> bool:
	# The two mouth leaves always move together.
	var ok: bool = toggle_door("mouth_left")
	toggle_door("mouth_right")
	return ok


func set_door_open(door_id: String, open: bool, instant: bool = false) -> bool:
	if not _doors.has(door_id):
		return false
	var door: Dictionary = _doors[door_id]
	door["open"] = open
	if instant:
		door["t"] = 1.0 if open else 0.0
		var node: Node3D = door["node"] as Node3D
		if node != null and is_instance_valid(node):
			node.position = (door["closed_pos"] as Vector3) + (door["open_offset"] as Vector3) * float(door["t"])
	return true


func set_mouth_open(open: bool, instant: bool = false) -> bool:
	var ok: bool = set_door_open("mouth_left", open, instant)
	set_door_open("mouth_right", open, instant)
	return ok


func is_door_open(door_id: String) -> bool:
	if not _doors.has(door_id):
		return false
	return bool(_doors[door_id]["open"]) and float(_doors[door_id]["t"]) >= 0.99


func door_open_fraction(door_id: String) -> float:
	if not _doors.has(door_id):
		return 0.0
	return float(_doors[door_id]["t"])


func door_ids() -> Array:
	return _doors.keys()


func get_door_states() -> Dictionary:
	# M6: the doors' commanded open/closed state (not the slide
	# fraction) for the save file, so a hatch left open stays open.
	return {
		"mouth": bool(_doors.get("mouth_left", {}).get("open", false)),
		"deck": bool(_doors.get("deck", {}).get("open", false)),
	}


func restore_door_states(data: Dictionary) -> void:
	# M6: doors snap to their saved state instantly on Continue;
	# the player is already standing in the saved scene, so a
	# sliding door could close through them.
	if data.is_empty():
		return
	set_mouth_open(bool(data.get("mouth", false)), true)
	set_door_open("deck", bool(data.get("deck", false)), true)


func reset_doors() -> void:
	for door_id in _doors.keys():
		set_door_open(String(door_id), false, true)


func door_node(door_id: String) -> Node3D:
	if not _doors.has(door_id):
		return null
	return _doors[door_id]["node"] as Node3D


func is_in_passage(world_pos: Vector3) -> bool:
	var local: Vector3 = global_transform.affine_inverse() * world_pos
	return local.x > 2.9 and local.x < 5.1 and local.y > -0.1 and local.y < 2.8 and local.z > -17.0 and local.z < 7.35


func mouth_door_center() -> Vector3:
	return to_global(Vector3(4.0, 1.35, -16.5))


func deck_door_center() -> Vector3:
	if _deck_door != null and is_instance_valid(_deck_door):
		return _deck_door.global_position
	return to_global(Vector3(4.0, 1.35, 7.3))


# --- Helpers ---

func _add_collider(body: StaticBody3D, part_name: String, size: Vector3, pos: Vector3) -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = part_name
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	shape_node.position = pos
	body.add_child(shape_node)


func _box(part_name: String, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(GROUP)
	add_child(mi)
	return mi


func _pipe(a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var d: Vector3 = b - a
	var mi := MeshInstance3D.new()
	mi.name = "M5Strut"
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = d.length()
	mi.mesh = cm
	mi.position = (a + b) * 0.5
	if d.length() > 0.001:
		mi.quaternion = Quaternion(Vector3.UP, d.normalized())
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(GROUP)
	add_child(mi)
	return mi


func _sphere(part_name: String, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.position = pos
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(GROUP)
	add_child(mi)
	return mi


func _fill_light(pos: Vector3, energy: float, range_m: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "M5PassageLight"
	light.position = pos
	light.light_color = Color(1.0, 0.95, 0.85, 1.0)
	light.light_energy = energy
	light.omni_range = range_m
	light.shadow_enabled = false
	add_child(light)
	return light


func _label(part_name: String, text: String, pos: Vector3, pixel_size: float, face_minus_z: bool) -> Label3D:
	var label := Label3D.new()
	label.name = part_name
	label.text = text
	label.pixel_size = pixel_size
	label.font_size = 48
	label.modulate = Color(0.92, 0.92, 0.92, 1)
	label.outline_size = 6
	label.outline_modulate = Color(0, 0, 0, 1)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = pos
	if face_minus_z:
		label.rotation.y = PI
	label.add_to_group(GROUP)
	add_child(label)
	return label
