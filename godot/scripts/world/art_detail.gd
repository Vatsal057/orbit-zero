class_name OZArtDetail
extends RefCounted
## M1 art pipeline: layered detail geometry added at runtime.
##
## Why runtime: the shipped scenes already carry their colliders,
## interactables, NPC markers, mission objects and animation pivots.
## Editing every .tscn by hand risks moving one of those; adding
## visual-only MeshInstance3D children (no collision, no groups except
## the "m1_detail" count group) keeps gameplay untouched. Every
## added node is named M1_* so it is easy to find and to count.
## Materials come from OZMaterials (textured PBR, no flat-colour
## large surfaces). Nothing here changes a mission, a control, or
## a system value. Art direction (Doc 15): grounded, cinematic,
## tactile, restrained colours, practical spacecraft materials.

const GROUP := "m1_detail"
const GROUP_M4 := "m4_detail"


static func detail_count(tree: SceneTree) -> int:
	return tree.get_nodes_in_group(GROUP).size()


static func m4_detail_count(tree: SceneTree) -> int:
	return tree.get_nodes_in_group(GROUP_M4).size()


static func apply(main: Node) -> void:
	if main == null:
		return
	if bool(main.get_meta("m1_art_detail_applied", false)):
		return
	main.set_meta("m1_art_detail_applied", true)
	var shuttle: Node = main.find_child("ShuttleInterior", true, false)
	if shuttle is Node3D:
		_detail_shuttle(shuttle as Node3D)
		# M4: lived-in shuttle detail (storage, food, screens,
		# personal kit, switches that read). Same runtime pattern
		# as M1: visual-only M4_* children, no existing node moved.
		_detail_shuttle_m4(shuttle as Node3D)
	var world: Node = main.get_node_or_null("WorldManager")
	if world != null and world.has_method("get_loaded_location"):
		for loc_id in ["meridian_station", "kestrel_hauler", "satellite_worksite",
				"debris_field", "derelict", "work_platform"]:
			var loc: Node = world.call("get_loaded_location", loc_id) as Node
			if loc is Node3D:
				_detail_location(loc as Node3D)


static func _detail_location(loc: Node3D) -> void:
	match loc.name:
		"MeridianStation":
			_detail_station(loc)
		"KestrelHauler":
			_detail_cargo(loc)
		"SatelliteWorksite":
			_detail_satellite(loc)
		"DebrisField":
			_detail_debris(loc)
		"DerelictAsset":
			_detail_derelict(loc)
		"WorkPlatform":
			_detail_platform(loc)


# ---------------------------------------------------------------- helpers

static func _box(parent: Node, part_name: String, size: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO, group: String = GROUP) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(group)
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node, part_name: String, radius: float, height: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, group: String = GROUP) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(group)
	parent.add_child(mi)
	return mi


static func _pipe(parent: Node, part_name: String, a: Vector3, b: Vector3,
		radius: float, mat: Material, group: String = GROUP) -> MeshInstance3D:
	var d: Vector3 = b - a
	var mi := MeshInstance3D.new()
	mi.name = part_name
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
	mi.add_to_group(group)
	parent.add_child(mi)
	return mi


static func _torus(parent: Node, part_name: String, inner_r: float, outer_r: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, group: String = GROUP) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	mi.mesh = tm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(group)
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node, part_name: String, radius: float, pos: Vector3,
		mat: Material, group: String = GROUP) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.position = pos
	if mat != null:
		mi.set_surface_override_material(0, mat)
	mi.add_to_group(group)
	parent.add_child(mi)
	return mi


static func _fill_light(parent: Node, part_name: String, pos: Vector3,
		color: Color, energy: float, omni_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = part_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = omni_range
	light.shadow_enabled = false
	parent.add_child(light)
	return light


static func _vent(parent: Node, part_name: String, pos: Vector3, size: Vector3,
		facing_x: bool) -> void:
	# Vent grille: dark recessed box plus slats, proud of the wall by
	# only 2 cm so it reads as hardware, not a floating slab.
	var dark: Material = OZMaterials.flat(Color(0.16, 0.17, 0.18), 0.5, 0.6)
	var frame: Material = OZMaterials.metal_dark()
	_box(parent, part_name + "Frame", size, pos, frame)
	var slat_size: Vector3 = Vector3(0.02, size.y * 0.12, size.z * 0.86) if facing_x else Vector3(size.x * 0.86, size.y * 0.12, 0.02)
	var off: float = 0.03 if facing_x else 0.03
	var out: Vector3 = Vector3(off, 0, 0) if facing_x else Vector3(0, 0, off)
	for i in range(4):
		var y: float = -size.y * 0.32 + float(i) * size.y * 0.21
		_box(parent, part_name + "Slat%d" % i, slat_size, pos + out + Vector3(0, y, 0), dark)


static func _status_dots(parent: Node, part_name: String, pos: Vector3,
		facing: Vector3) -> void:
	# Two tiny status lamps on a panel face. Facing is the outward
	# normal; dots sit 3 cm proud of the panel surface.
	var green: Material = OZMaterials.emissive(Color(0.3, 0.9, 0.5), 1.4)
	var amber: Material = OZMaterials.emissive(Color(0.95, 0.7, 0.25), 1.4)
	_box(parent, part_name + "DotA", Vector3(0.04, 0.04, 0.02), pos + facing * 0.03 + Vector3(0, 0.08, 0), green)
	_box(parent, part_name + "DotB", Vector3(0.04, 0.04, 0.02), pos + facing * 0.03 + Vector3(0, -0.08, 0), amber)


# ---------------------------------------------------------------- shuttle

static func _detail_shuttle(root: Node3D) -> void:
	var painted: Material = OZMaterials.hull_painted()
	var worn: Material = OZMaterials.hull_worn()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var fabric_mat: Material = OZMaterials.fabric()
	var rubber_mat: Material = OZMaterials.rubber()
	var warm: Material = OZMaterials.emissive(Color(1.0, 0.88, 0.68), 0.9)
	# Side walls: vents, equipment panels, cable runs. Left wall
	# inner face is x = -2.14; right wall inner faces are x = 2.14,
	# with the airlock gap at z 0..2 left clear.
	for z in [-2.5, 0.5, 2.2]:
		_vent(root, "M1VentL%d" % int(z * 10.0), Vector3(-2.12, 0.62, z), Vector3(0.04, 0.5, 0.7), true)
	_box(root, "M1EquipPanelL", Vector3(0.06, 0.9, 0.62), Vector3(-2.11, -0.35, -1.2), painted)
	_status_dots(root, "M1EquipPanelL", Vector3(-2.08, -0.35, -1.2), Vector3(1, 0, 0))
	_box(root, "M1EquipPanelL2", Vector3(0.06, 0.9, 0.62), Vector3(-2.11, -0.35, 1.8), painted)
	_pipe(root, "M1CableRunL", Vector3(-2.10, 1.06, -3.6), Vector3(-2.10, 1.06, 3.2), 0.035, dark)
	_box(root, "M1CableClampL1", Vector3(0.05, 0.10, 0.10), Vector3(-2.10, 1.06, -2.0), dark)
	_box(root, "M1CableClampL2", Vector3(0.05, 0.10, 0.10), Vector3(-2.10, 1.06, 1.4), dark)
	for z in [-3.0, -1.0, 2.5]:
		_vent(root, "M1VentR%d" % int(z * 10.0), Vector3(2.12, 0.62, z), Vector3(0.04, 0.5, 0.7), true)
	_box(root, "M1EquipPanelR", Vector3(0.06, 0.9, 0.62), Vector3(2.11, -0.35, -2.2), painted)
	_status_dots(root, "M1EquipPanelR", Vector3(2.08, -0.35, -2.2), Vector3(-1, 0, 0))
	# Wall frame uprights: thin vertical ribs breaking the flat wall.
	for z in [-3.2, -1.4, 0.4, 2.2]:
		_box(root, "M1RibL%d" % int(z * 10.0), Vector3(0.05, 2.5, 0.10), Vector3(-2.12, 0.0, z), dark)
		_box(root, "M1RibR%d" % int(z * 10.0), Vector3(0.05, 2.5, 0.10), Vector3(2.12, 0.0, z), dark)
	# Ceiling light diffusers with frames (the omni lights already
	# exist; these give them a visible fixture).
	for z in [-2.8, 0.8]:
		_box(root, "M1LightFrame%d" % int(z * 10.0), Vector3(1.6, 0.05, 0.5), Vector3(0, 1.29, z), dark)
		_box(root, "M1LightPanel%d" % int(z * 10.0), Vector3(1.44, 0.02, 0.38), Vector3(0, 1.26, z), warm)
	_pipe(root, "M1CeilingPipeX", Vector3(-2.1, 1.22, 2.2), Vector3(2.1, 1.22, 2.2), 0.04, light_metal)
	# Window: lower sill equipment and side grab handles.
	_box(root, "M1WindowVent", Vector3(0.9, 0.24, 0.05), Vector3(0, -0.42, -3.92), dark)
	_cyl(root, "M1WindowGaugeL", 0.07, 0.05, Vector3(-0.72, -0.22, -3.90), light_metal, Vector3(PI * 0.5, 0, 0))
	_cyl(root, "M1WindowGaugeR", 0.07, 0.05, Vector3(0.72, -0.22, -3.90), light_metal, Vector3(PI * 0.5, 0, 0))
	_pipe(root, "M1GrabHandleL", Vector3(-1.42, 0.3, -3.86), Vector3(-1.42, 1.0, -3.86), 0.03, light_metal)
	_pipe(root, "M1GrabHandleR", Vector3(1.42, 0.3, -3.86), Vector3(1.42, 1.0, -3.86), 0.03, light_metal)
	# Seats: fabric back pads as children of the seat backs so they
	# follow the back tilt exactly; cushions get the fabric texture.
	for side in ["L", "R"]:
		var back: Node = root.find_child("SeatBack" + side, true, false)
		if back != null:
			_box(back, "M1BackPad" + side, Vector3(0.48, 0.56, 0.05), Vector3(0, 0.02, 0.085), fabric_mat)
			_box(back, "M1BackPadRear" + side, Vector3(0.48, 0.56, 0.04), Vector3(0, 0.02, -0.085), fabric_mat)
			_box(back, "M1BackPadTop" + side, Vector3(0.40, 0.10, 0.05), Vector3(0, 0.36, 0.085), rubber_mat)
		var cushion: MeshInstance3D = root.find_child("SeatCushion" + side, true, false) as MeshInstance3D
		if cushion != null:
			cushion.set_surface_override_material(0, fabric_mat)
		# Console buttons and knobs as children of the sloped tops.
		var top: Node = root.find_child("ConsoleTop" + side, true, false)
		if top != null:
			for i in range(3):
				for j in range(2):
					var btn_mat: Material = OZMaterials.emissive(Color(0.35, 0.8, 0.7), 0.8) if (i + j) % 3 == 0 else dark
					_box(top, "M1Btn%d%d%s" % [i, j, side], Vector3(0.09, 0.03, 0.09),
						Vector3(-0.26 + 0.26 * float(i), 0.045, -0.13 + 0.26 * float(j)), btn_mat)
			_cyl(top, "M1KnobL" + side, 0.05, 0.04, Vector3(-0.30, 0.05, 0.0), light_metal)
			_cyl(top, "M1KnobR" + side, 0.05, 0.04, Vector3(0.30, 0.05, 0.0), light_metal)
	# Airlock: wall vent and a foot rail on the outer wall face.
	_vent(root, "M1VentAirlock", Vector3(3.66, 0.62, 0.2), Vector3(0.04, 0.45, 0.6), true)
	_pipe(root, "M1AirlockRail", Vector3(3.66, -0.7, -0.6), Vector3(3.66, -0.7, 2.4), 0.03, light_metal)
	# Payload bay: secured tank, guide rails, rack netting, wall vent.
	_cyl(root, "M1BayTank", 0.28, 0.9, Vector3(-1.1, -2.62, -1.2), worn, Vector3(PI * 0.5, 0, 0))
	_box(root, "M1BayTankStrapA", Vector3(0.62, 0.62, 0.08), Vector3(-1.1, -2.62, -1.45), rubber_mat)
	_box(root, "M1BayTankStrapB", Vector3(0.62, 0.62, 0.08), Vector3(-1.1, -2.62, -0.95), rubber_mat)
	_box(root, "M1BayRailL", Vector3(0.08, 0.05, 3.6), Vector3(-1.2, -3.17, -0.5), dark)
	_box(root, "M1BayRailR", Vector3(0.08, 0.05, 3.6), Vector3(1.2, -3.17, -0.5), dark)
	_box(root, "M1BayNetTop", Vector3(0.06, 0.06, 3.0), Vector3(1.42, -1.85, -0.5), dark)
	_box(root, "M1BayNetBot", Vector3(0.06, 0.06, 3.0), Vector3(1.42, -2.85, -0.5), dark)
	for k in range(4):
		_box(root, "M1BayNetV%d" % k, Vector3(0.04, 1.0, 0.04), Vector3(1.42, -2.35, -1.85 + 0.9 * float(k)), rubber_mat)
	_vent(root, "M1VentBay", Vector3(0, -2.0, -2.42), Vector3(0.7, 0.45, 0.04), false)
	# Middeck: curtain rod over the bunks and a storage bin on the back wall.
	_pipe(root, "M1CurtainRod", Vector3(-1.9, 1.16, 0.3), Vector3(-1.9, 1.16, 2.1), 0.025, light_metal)
	_box(root, "M1Curtain", Vector3(0.03, 0.7, 1.5), Vector3(-1.86, 0.75, 1.2), fabric_mat)
	_box(root, "M1BackBin", Vector3(0.9, 0.5, 0.3), Vector3(0.9, 0.6, 2.88), painted)
	# Fill light for the bunk corner, which the deck lights miss.
	_fill_light(root, "M1MiddeckFill", Vector3(1.2, 0.9, 1.8), Color(1.0, 0.92, 0.8), 0.5, 3.0)


# ---------------------------------------------------------------- station

static func _detail_station(root: Node3D) -> void:
	var painted: Material = OZMaterials.hull_painted()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var fabric_mat: Material = OZMaterials.fabric()
	var solar: Material = OZMaterials.solar_cell()
	# Solar arrays get the cell texture (was a flat blue plank).
	for panel_name in ["SolarPanelL", "SolarPanelR"]:
		var panel: MeshInstance3D = root.find_child(panel_name, true, false) as MeshInstance3D
		if panel != null:
			panel.set_surface_override_material(0, solar)
	# Exterior: habitat pods and truss segments ON the ring, so the
	# ring reads as structure with a purpose, not a floating hoop.
	# Ring lies in the XZ plane at radius 6.5..8.0.
	# M5: the two +x ring pods (45 deg and 315 deg) jutted through
	# the transfer tunnel wall into the bore. The pod set now sits
	# at 90/135/225/270 deg, leaving the tunnel side of the ring
	# clear; the pods and their windows move together (same loop).
	for k in range(4):
		var ang: float = [PI * 0.5, PI * 0.75, PI * 1.25, PI * 1.5][k]
		var dir: Vector3 = Vector3(cos(ang), 0, sin(ang))
		var pod_pos: Vector3 = dir * 7.25
		_box(root, "M1RingPod%d" % k, Vector3(1.6, 1.2, 2.2), pod_pos, painted, Vector3(0, -ang + PI * 0.5, 0))
		_box(root, "M1RingPodWin%d" % k, Vector3(0.9, 0.3, 0.06),
			pod_pos + dir * 1.12 + Vector3(0, 0.25, 0), OZMaterials.emissive(Color(0.85, 0.92, 1.0), 0.8),
			Vector3(0, -ang + PI * 0.5, 0))
	for k in range(8):
		var ang2: float = float(k) * PI * 0.25
		var dir2: Vector3 = Vector3(cos(ang2), 0, sin(ang2))
		_box(root, "M1RingTruss%d" % k, Vector3(0.3, 0.3, 1.7), dir2 * 7.25, dark, Vector3(0, -ang2, 0))
	# Module face panels and a spine-end dish, so modules are not
	# bare boxes from the approach view.
	_box(root, "M1CmdFacePanel", Vector3(4.6, 2.6, 0.06), Vector3(0, 2, -15.04), painted)
	_box(root, "M1LabFacePanel", Vector3(4.6, 2.6, 0.06), Vector3(0, -2, 3.04), painted)
	_torus(root, "M1SpineDish", 0.5, 0.62, Vector3(0, 0, -15.6), light_metal, Vector3(0, 0, 0))
	_pipe(root, "M1SpineDishMast", Vector3(0, 0, -15.0), Vector3(0, 0, -15.5), 0.06, dark)
	# Docking port guides as children of the port node (local coords,
	# extending toward an approaching craft, -Z).
	var port: Node = root.find_child("DockingPort", true, false)
	if port != null:
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				_box(port, "M1PortGuide%d%d" % [int(sx), int(sy)], Vector3(0.12, 0.12, 1.0),
					Vector3(sx * 1.3, sy * 1.3, -0.5), light_metal)
		_sphere(port, "M1PortBeaconA", 0.09, Vector3(0, 1.55, -0.3), OZMaterials.emissive(Color(0.3, 0.9, 0.5), 1.8))
		_sphere(port, "M1PortBeaconB", 0.09, Vector3(0, -1.55, -0.3), OZMaterials.emissive(Color(0.95, 0.6, 0.25), 1.8))
	# Cool fill on the camera side of the exterior (away from the
	# deck at +x/+z so it does not wash the interior).
	_fill_light(root, "M1StationFill", Vector3(-7, 4, -7), Color(0.75, 0.82, 1.0), 0.9, 16.0)
	# Social deck furniture: table props, seat backs/cushions,
	# console screen content, wall vents, hatch wheel, ceiling beams.
	# Table top surface is y = 0.70.
	_cyl(root, "M1TableMugA", 0.05, 0.12, Vector3(3.6, 0.76, 9.5), dark)
	_cyl(root, "M1TableMugB", 0.05, 0.12, Vector3(4.45, 0.76, 10.15), OZMaterials.flat(Color(0.65, 0.45, 0.28), 0.2, 0.8))
	_box(root, "M1TablePad", Vector3(0.28, 0.02, 0.20), Vector3(4.0, 0.72, 9.8), dark, Vector3(0, 0.4, 0))
	_box(root, "M1TablePacket", Vector3(0.18, 0.04, 0.12), Vector3(3.75, 0.73, 10.2), OZMaterials.flat(Color(0.75, 0.72, 0.62), 0.0, 0.9), Vector3(0, -0.3, 0))
	for seat in [["Seat1", 8.45], ["Seat2", 8.45], ["Seat3", 11.15], ["Seat4", 11.15]]:
		var seat_node: Node3D = root.find_child(str(seat[0]), true, false) as Node3D
		if seat_node == null:
			continue
		var sx: float = seat_node.position.x
		_box(root, "M1" + str(seat[0]) + "Back", Vector3(0.6, 0.55, 0.08), Vector3(sx, 0.75, float(seat[1])), fabric_mat)
		_box(root, "M1" + str(seat[0]) + "Cushion", Vector3(0.56, 0.08, 0.56), Vector3(sx, 0.84, seat_node.position.z), fabric_mat)
	# Console screens: content bars in front of the blank screens.
	for ci in [1, 2]:
		var cx: float = 2.8 if ci == 1 else 5.2
		_box(root, "M1ConsoleBezel%d" % ci, Vector3(1.0, 0.6, 0.03), Vector3(cx, 0.85, 11.63), dark)
		var teal: Material = OZMaterials.emissive(Color(0.25, 0.75, 0.75), 0.9)
		var green: Material = OZMaterials.emissive(Color(0.35, 0.85, 0.5), 0.9)
		var amber: Material = OZMaterials.emissive(Color(0.9, 0.7, 0.3), 0.9)
		_box(root, "M1ConsoleBarA%d" % ci, Vector3(0.6, 0.05, 0.02), Vector3(cx - 0.1, 0.98, 11.56), teal)
		_box(root, "M1ConsoleBarB%d" % ci, Vector3(0.42, 0.05, 0.02), Vector3(cx - 0.19, 0.86, 11.56), green)
		_box(root, "M1ConsoleBarC%d" % ci, Vector3(0.5, 0.05, 0.02), Vector3(cx - 0.15, 0.74, 11.56), amber)
		_box(root, "M1ConsoleKnob%d" % ci, Vector3(0.08, 0.08, 0.06), Vector3(cx + 0.38, 0.62, 11.58), light_metal)
	# Deck walls: vents and an equipment panel (inner faces x=2.005 / 5.995).
	_vent(root, "M1DeckVentL1", Vector3(2.03, 1.4, 8.5), Vector3(0.04, 0.5, 0.8), true)
	_vent(root, "M1DeckVentL2", Vector3(2.03, 1.4, 11.0), Vector3(0.04, 0.5, 0.8), true)
	_box(root, "M1DeckPanelR", Vector3(0.04, 0.8, 0.6), Vector3(5.97, 1.2, 9.0), painted)
	_status_dots(root, "M1DeckPanelR", Vector3(5.94, 1.2, 9.0), Vector3(-1, 0, 0))
	# Hatch wheel on the deck side of the hatch panel.
	_torus(root, "M1HatchWheel", 0.28, 0.36, Vector3(4, 1.0, 7.24), dark)
	_box(root, "M1HatchSpokeH", Vector3(0.6, 0.04, 0.04), Vector3(4, 1.0, 7.24), dark)
	_box(root, "M1HatchSpokeV", Vector3(0.04, 0.6, 0.04), Vector3(4, 1.0, 7.24), dark)
	# Ceiling: diffuser frame behind the light strip + cross beams.
	_box(root, "M1DeckLightFrame", Vector3(3.2, 0.06, 0.3), Vector3(4, 2.58, 9.8), dark)
	_box(root, "M1DeckBeamL", Vector3(0.08, 0.08, 5.0), Vector3(2.6, 2.58, 9.8), dark)
	_box(root, "M1DeckBeamR", Vector3(0.08, 0.08, 5.0), Vector3(5.4, 2.58, 9.8), dark)


# ---------------------------------------------------------------- cargo

static func _detail_cargo(root: Node3D) -> void:
	var painted: Material = OZMaterials.hull_painted()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var solar: Material = OZMaterials.solar_cell()
	var rubber_mat: Material = OZMaterials.rubber()
	for panel_name in ["SolarPanelL", "SolarPanelR"]:
		var panel: MeshInstance3D = root.find_child(panel_name, true, false) as MeshInstance3D
		if panel != null:
			panel.set_surface_override_material(0, solar)
	# Hull: near-matte worn texture, so the cylinder top no longer
	# mirrors the sky into a hard dark-blue / beige split.
	var hull: MeshInstance3D = root.find_child("Hull", true, false) as MeshInstance3D
	if hull != null:
		hull.set_surface_override_material(0, OZMaterials.hull_worn_cargo())
	# Hull ring bands + dorsal spine + keel break the bare cylinder.
	for z in [-4.0, 0.0, 4.0]:
		_torus(root, "M1HullBand%d" % int(z), 1.98, 2.07, Vector3(0, 0, z), painted)
	_box(root, "M1DorsalSpine", Vector3(0.5, 0.18, 10.0), Vector3(0, 2.02, 0), dark)
	_box(root, "M1Keel", Vector3(0.5, 0.18, 10.0), Vector3(0, -2.02, 0), dark)
	# Container corrugation on the outer faces + top straps.
	for cx in [-2.4, 2.4]:
		for cz in [-2.0, 2.0]:
			var outer_x: float = cx + (0.93 if cx > 0 else -0.93)
			for k in range(4):
				_box(root, "M1Corrug%d%d%d" % [int(cx * 10.0), int(cz), k],
					Vector3(0.06, 1.7, 0.18), Vector3(outer_x, 0, cz - 0.6 + 0.4 * float(k)), dark)
			_box(root, "M1ContainerStrap%d%d" % [int(cx * 10.0), int(cz)],
				Vector3(0.08, 0.08, 3.5), Vector3(cx, 0.93, cz), rubber_mat)
	# Nose: docking ring, guides and beacon, so the end-on view
	# reads as a cargo vehicle with a port, not a plain disc.
	_torus(root, "M1NoseRing", 0.75, 0.92, Vector3(0, 0, -6.6), light_metal)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_box(root, "M1NoseGuide%d%d" % [int(sx), int(sy)], Vector3(0.12, 0.12, 0.8),
				Vector3(sx * 1.05, sy * 1.05, -6.7), light_metal)
	_sphere(root, "M1NoseBeacon", 0.11, Vector3(0, 1.15, -6.6), OZMaterials.emissive(Color(0.3, 0.9, 0.5), 1.8))
	# Thruster nozzle liners.
	for tx in [-1.0, 1.0]:
		for ty in [-1.0, 1.0]:
			_cyl(root, "M1Nozzle%d%d" % [int(tx), int(ty)], 0.27, 0.3, Vector3(tx, ty, 6.35), dark, Vector3(PI * 0.5, 0, 0))
	# Strong warm fill from above the hull: the sun/earthshine
	# terminator across the cylinder read as a hard two-tone split.
	_fill_light(root, "M1CargoFill", Vector3(0, 5, 0), Color(1.0, 0.95, 0.88), 1.6, 14.0)


# ---------------------------------------------------------------- satellite

static func _detail_satellite(root: Node3D) -> void:
	var solar: Material = OZMaterials.solar_cell()
	var foil: Material = OZMaterials.foil_gold()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	for panel_name in ["SolarPanelL", "SolarPanelR"]:
		var panel: MeshInstance3D = root.find_child(panel_name, true, false) as MeshInstance3D
		if panel != null:
			panel.set_surface_override_material(0, solar)
	# Gold foil blanket on the bus top + a foil wrap band, so the bus
	# is not a plain white cylinder.
	_box(root, "M1BusFoilTop", Vector3(0.9, 0.12, 0.9), Vector3(0, 1.06, 0), foil)
	# Work deck under the EVA worker: a grating platform from the bus
	# to the foothold plate (top y = 0.22, below the plate top 0.30),
	# so the worker reads as standing on a worksite deck, not on a
	# solar panel. FootholdPlate and Tether are NOT moved.
	_box(root, "M1WorkDeck", Vector3(1.5, 0.08, 0.9), Vector3(1.0, 0.18, 0.55), OZMaterials.metal_floor())
	_box(root, "M1WorkDeckEdge", Vector3(1.5, 0.04, 0.06), Vector3(1.0, 0.22, 0.08), dark)
	_box(root, "M1WorkDeckEdge2", Vector3(1.5, 0.04, 0.06), Vector3(1.0, 0.22, 1.02), dark)
	_pipe(root, "M1DeckStrutA", Vector3(0.4, 0.14, 0.55), Vector3(0.4, -0.9, 0.55), 0.05, dark)
	_pipe(root, "M1DeckStrutB", Vector3(1.6, 0.14, 0.55), Vector3(1.6, -0.9, 0.55), 0.05, dark)
	# Spare panel stowed on the work platform + a tool roll, so the
	# platform below is a work area, not a floating slab.
	_box(root, "M1SparePanel", Vector3(1.6, 0.06, 1.0), Vector3(-0.9, -1.86, 1.5), solar, Vector3(0, 0.3, 0))
	_box(root, "M1ToolRoll", Vector3(0.5, 0.12, 0.3), Vector3(1.1, -1.84, 1.9), OZMaterials.rubber())
	# Dish: feed horn + support struts so the antenna reads as a dish.
	_cyl(root, "M1DishFeed", 0.05, 0.7, Vector3(0, 0.35, -1.4), light_metal, Vector3(PI * 0.5, 0, 0))
	_pipe(root, "M1DishStrutA", Vector3(-0.4, 0.9, -0.9), Vector3(0, 0.35, -1.35), 0.03, dark)
	_pipe(root, "M1DishStrutB", Vector3(0.4, 0.9, -0.9), Vector3(0, 0.35, -1.35), 0.03, dark)
	# Bus panel seams: thin frame strips on the bus faces.
	_box(root, "M1BusSeamT", Vector3(1.6, 0.05, 0.04), Vector3(0, 0.55, 1.03), dark)
	_box(root, "M1BusSeamB", Vector3(1.6, 0.05, 0.04), Vector3(0, -0.55, 1.03), dark)


# ---------------------------------------------------------------- debris

static func _detail_debris(root: Node3D) -> void:
	var worn: Material = OZMaterials.hull_worn()
	var dark: Material = OZMaterials.metal_dark()
	var foil: Material = OZMaterials.foil_gold()
	var scorch: Material = OZMaterials.flat(Color(0.14, 0.12, 0.11), 0.3, 0.9)
	# A denser wreckage cluster around the existing centrepiece:
	# varied sizes, tumbled rotations, scorch and foil among the
	# bare boxes, so the field has identity at approach distance.
	var pieces: Array = [
		[Vector3(1.8, 0.5, 0.04), Vector3(5.8, 1.6, -3.2), Vector3(0.2, 0.5, 0.1), worn],
		[Vector3(1.2, 0.9, 0.7), Vector3(-5.2, -1.8, 2.6), Vector3(0.7, 0.2, 0.4), scorch],
		[Vector3(0.9, 0.9, 0.9), Vector3(2.4, 3.0, 3.8), Vector3(0.4, 0.9, 0.3), dark],
		[Vector3(2.2, 0.12, 0.9), Vector3(-2.2, -3.0, -4.2), Vector3(0.9, 0.3, 0.6), worn],
		[Vector3(0.7, 1.4, 0.5), Vector3(4.6, -2.4, 4.4), Vector3(0.1, 0.7, 0.2), foil],
		[Vector3(1.5, 0.4, 1.1), Vector3(-6.0, 2.6, -1.2), Vector3(0.5, 0.1, 0.8), scorch],
		[Vector3(0.5, 0.5, 2.0), Vector3(0.8, -4.2, 1.8), Vector3(0.3, 0.4, 0.9), dark],
	]
	for i in range(pieces.size()):
		var spec: Array = pieces[i]
		_box(root, "M1Wreck%d" % i, spec[0], spec[1], spec[3], spec[2])
	# Bent mast + drifting cable + beacon on the centrepiece.
	_pipe(root, "M1DebrisMast", Vector3(-1.2, 1.0, -0.6), Vector3(-2.4, 2.6, -1.4), 0.06, dark)
	_pipe(root, "M1DebrisCable", Vector3(1.0, 0.8, 0.5), Vector3(3.4, 2.2, 1.8), 0.02, scorch)
	_sphere(root, "M1DebrisBeacon", 0.16, Vector3(0, 1.55, 0), OZMaterials.emissive(Color(0.95, 0.6, 0.25), 1.8))
	_fill_light(root, "M1DebrisFill", Vector3(3, 3, 3), Color(0.8, 0.86, 1.0), 0.7, 14.0)


# ---------------------------------------------------------------- derelict

static func _detail_derelict(root: Node3D) -> void:
	var dark: Material = OZMaterials.metal_dark()
	var foil: Material = OZMaterials.foil_gold()
	var scorch: Material = OZMaterials.flat(Color(0.14, 0.12, 0.11), 0.3, 0.9)
	# Exposed frame ribs inside the breach area + a hanging cable
	# and foil patches, so the wreck reads damaged, not clean.
	for k in range(3):
		_box(root, "M1BreachRib%d" % k, Vector3(0.08, 1.0, 0.08), Vector3(-3.0 + 0.35 * float(k), 0.4, 1.48), dark)
	_pipe(root, "M1DerelictCable", Vector3(-1.8, -0.9, 1.5), Vector3(-1.2, -2.0, 2.2), 0.025, scorch)
	_box(root, "M1DerelictFoil", Vector3(0.8, 0.6, 0.05), Vector3(2.0, 0.9, 1.5), foil, Vector3(0, 0, 0.15))
	_box(root, "M1DerelictFoil2", Vector3(0.6, 0.5, 0.05), Vector3(-4.4, 1.2, 0.9), foil, Vector3(0, 0.3, 0))
	# Faint cold light at the breach so the damage is readable
	# from the approach side without a neon look.
	_fill_light(root, "M1DerelictFill", Vector3(-2.6, 0.4, 3.2), Color(0.7, 0.78, 0.95), 0.6, 8.0)
	_sphere(root, "M1SignalBeacon", 0.12, Vector3(2.5, 1.8, -1.5), OZMaterials.emissive(Color(0.9, 0.4, 0.4), 1.6))


# ---------------------------------------------------------------- platform

static func _detail_platform(root: Node3D) -> void:
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var worn: Material = OZMaterials.hull_worn()
	# Hoop support struts: from the top bar ends up to the hoop
	# sides, so the hoops are held, not floating above the bars.
	_pipe(root, "M1HoopStrutA1", Vector3(-0.6, 1.5, -1), Vector3(-0.65, 2.2, -1), 0.04, dark)
	_pipe(root, "M1HoopStrutA2", Vector3(0.6, 1.5, -1), Vector3(0.65, 2.2, -1), 0.04, dark)
	_pipe(root, "M1HoopStrutB1", Vector3(1.9, 1.5, 1), Vector3(1.85, 2.2, 1), 0.04, dark)
	_pipe(root, "M1HoopStrutB2", Vector3(3.1, 1.5, 1), Vector3(3.15, 2.2, 1), 0.04, dark)
	# Deck edge rails + corner posts.
	_pipe(root, "M1DeckRailN", Vector3(-3.9, 0.55, 2.95), Vector3(3.9, 0.55, 2.95), 0.035, light_metal)
	_pipe(root, "M1DeckRailS", Vector3(-3.9, 0.55, -2.95), Vector3(3.9, 0.55, -2.95), 0.035, light_metal)
	for px in [-3.9, 3.9]:
		for pz in [-2.95, 2.95]:
			_pipe(root, "M1DeckPost%d%d" % [int(px * 10.0), int(pz * 10.0)], Vector3(px, 0.15, pz), Vector3(px, 0.55, pz), 0.04, dark)
	# Console screen content bars + a stowed crate and tool roll.
	var teal: Material = OZMaterials.emissive(Color(0.25, 0.75, 0.75), 0.9)
	var green: Material = OZMaterials.emissive(Color(0.35, 0.85, 0.5), 0.9)
	_box(root, "M1PlatformBarA", Vector3(0.6, 0.06, 0.02), Vector3(-3.35, 1.08, -2.24), teal)
	_box(root, "M1PlatformBarB", Vector3(0.42, 0.06, 0.02), Vector3(-3.44, 0.94, -2.24), green)
	_box(root, "M1PlatformCrate", Vector3(0.55, 0.55, 0.55), Vector3(2.9, 0.43, -2.2), worn)
	_box(root, "M1PlatformCrateStrap", Vector3(0.59, 0.59, 0.08), Vector3(2.9, 0.43, -2.2), OZMaterials.rubber())
	_box(root, "M1PlatformToolRoll", Vector3(0.5, 0.1, 0.3), Vector3(-1.6, 0.2, 2.3), OZMaterials.rubber())
	# Under-deck cross brace, visible from below on approach.
	_pipe(root, "M1UnderBraceA", Vector3(-3, -2.0, 2.5), Vector3(3, -2.0, -2.5), 0.05, dark)
	_pipe(root, "M1UnderBraceB", Vector3(-3, -2.0, -2.5), Vector3(3, -2.0, 2.5), 0.05, dark)
	_fill_light(root, "M1PlatformFill", Vector3(0, 3, 0), Color(0.8, 0.86, 1.0), 0.6, 10.0)


# ---------------------------------------------------------------- M4

static func _b4(parent: Node, part_name: String, size: Vector3, pos: Vector3,
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _box(parent, part_name, size, pos, mat, rot, GROUP_M4)


static func _c4(parent: Node, part_name: String, radius: float, height: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _cyl(parent, part_name, radius, height, pos, mat, rot, GROUP_M4)


static func _p4(parent: Node, part_name: String, a: Vector3, b: Vector3,
		radius: float, mat: Material) -> MeshInstance3D:
	return _pipe(parent, part_name, a, b, radius, mat, GROUP_M4)


static func _t4(parent: Node, part_name: String, inner_r: float, outer_r: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _torus(parent, part_name, inner_r, outer_r, pos, mat, rot, GROUP_M4)


static func _s4(parent: Node, part_name: String, radius: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
	return _sphere(parent, part_name, radius, pos, mat, GROUP_M4)


static func _m4_label(parent: Node, part_name: String, text: String, pos: Vector3,
		rot: Vector3, pixel_size: float, font_size: int, modulate: Color,
		width: float) -> Label3D:
	var lab := Label3D.new()
	lab.name = part_name
	lab.text = text
	lab.position = pos
	lab.rotation = rot
	lab.pixel_size = pixel_size
	lab.font_size = font_size
	lab.modulate = modulate
	lab.outline_size = 4
	lab.outline_modulate = Color(0, 0, 0, 1)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.width = width
	lab.shaded = true
	lab.double_sided = true
	lab.add_to_group(GROUP_M4)
	parent.add_child(lab)
	return lab


static func _m4_collider(parent: Node, part_name: String, size: Vector3,
		pos: Vector3) -> StaticBody3D:
	# A real collider for a protruding stowage item, so the player
	# body meets it instead of passing through the visual. Only
	# used where the item stands proud of an existing collider
	# (locker tops, airlock boots); wall-flush dressing relies on
	# the wall/furniture colliders already in the scene.
	var body := StaticBody3D.new()
	body.name = part_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.position = pos
	parent.add_child(body)
	return body


static func _m4_roster_screen(parent: Node3D) -> void:
	# Crew roster board on the middeck back wall. Live text via the
	# same screen_display script as the flight-deck screens, with a
	# new "roster" kind: crew names from data/npcs.json plus the
	# clock. The board faces -Z into the cabin (rotation.y = PI).
	var scr := Node3D.new()
	scr.name = "M4RosterScreen"
	scr.position = Vector3(-0.75, 0.65, 2.90)
	scr.rotation.y = PI
	var script: GDScript = load("res://scripts/shuttle/screen_display.gd") as GDScript
	scr.set_script(script)
	scr.set("screen_kind", "roster")
	_b4(scr, "M4RosterFrame", Vector3(0.66, 0.54, 0.03), Vector3.ZERO, OZMaterials.metal_dark())
	_b4(scr, "M4RosterFace", Vector3(0.60, 0.48, 0.02), Vector3(0, 0, 0.02), OZMaterials.screen_off())
	var lab := Label3D.new()
	lab.name = "Label3D"
	lab.position = Vector3(0, 0, 0.04)
	lab.add_to_group(GROUP_M4)
	scr.add_child(lab)
	parent.add_child(scr)


static func _m4_life_support_switch(parent: Node3D) -> void:
	# A fourth working switch, under the flight-deck switch panel on
	# the same right wall, for the one system that panel has no
	# switch for: life_support. Same switch_panel script, same
	# "switch" group and metadata, so the main interact dispatch
	# finds it exactly like the three panel switches. It faces -X
	# into the cabin (rotation.y = -PI/2); local +Z is the cabin
	# side. (A first version put it on the airlock front wall at
	# z -0.09, where the right wall hides it from every cabin
	# sightline; the switch was unreachable in play. This placement
	# is on the cabin face of the wall the player actually faces.)
	var panel := Node3D.new()
	panel.name = "M4LifeSupportPanel"
	panel.position = Vector3(2.11, -0.45, -1.20)
	panel.rotation.y = -PI * 0.5
	_b4(panel, "M4LifeSupportPanelBox", Vector3(0.50, 0.42, 0.05), Vector3.ZERO, OZMaterials.plastic_dark())
	_b4(panel, "M4LifeSupportStrip", Vector3(0.44, 0.06, 0.02), Vector3(0, 0.16, 0.035),
		OZMaterials.flat(Color(0.75, 0.72, 0.62), 0.0, 0.9))
	_m4_label(panel, "M4LifeSupportLabel", "LIFE SUPPORT", Vector3(0, 0.16, 0.05),
		Vector3.ZERO, 0.0009, 28, Color(0.25, 0.25, 0.22, 1), 200.0)
	var sub := Node3D.new()
	sub.name = "M4LifeSupportSwitch"
	sub.position = Vector3(0, -0.06, 0.03)
	panel.add_child(sub)
	_b4(sub, "Lever", Vector3(0.06, 0.18, 0.06), Vector3(0, 0.05, 0.03), OZMaterials.plastic_light())
	_b4(sub, "SwitchBase", Vector3(0.12, 0.12, 0.02), Vector3(0, 0, 0.015), OZMaterials.metal_dark())
	var area := Area3D.new()
	area.name = "SwitchArea"
	area.position = Vector3(0, 0, 0.05)
	area.collision_layer = 8
	area.collision_mask = 0
	area.set_meta("system", "life_support")
	area.add_to_group("switch")
	area.set_script(load("res://scripts/shuttle/switch_panel.gd") as GDScript)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.20, 0.30, 0.15)
	shape.shape = bs
	area.add_child(shape)
	sub.add_child(area)
	parent.add_child(panel)

static func _detail_shuttle_m4(root: Node3D) -> void:
	# M4: lived-in detail. Every item is flush to a wall, a piece of
	# furniture, or an existing collider, or is a physics object with
	# its own body (see data/physics_objects.json). Nothing is placed
	# in a handrail line, in the airlock mouth (x 2.0..2.4, z 0..2),
	# in the spawn-to-flight-deck corridor, or over a mission object.
	# No existing node is moved; M3 tuning is untouched.
	var painted: Material = OZMaterials.hull_painted()
	var dark: Material = OZMaterials.metal_dark()
	var light_metal: Material = OZMaterials.metal_light()
	var fabric_mat: Material = OZMaterials.fabric()
	var rubber_mat: Material = OZMaterials.rubber()
	var plastic_dark: Material = OZMaterials.plastic_dark()
	var plastic_light: Material = OZMaterials.plastic_light()
	var screen_off: Material = OZMaterials.screen_off()
	var slate: Material = OZMaterials.flat(Color(0.32, 0.42, 0.48), 0.0, 0.9)
	var muted_red: Material = OZMaterials.flat(Color(0.55, 0.28, 0.24), 0.0, 0.85)
	var tan_mat: Material = OZMaterials.flat(Color(0.72, 0.64, 0.50), 0.0, 0.9)
	var pale_mat: Material = OZMaterials.flat(Color(0.78, 0.76, 0.68), 0.0, 0.9)
	var teal: Material = OZMaterials.emissive(Color(0.25, 0.75, 0.75), 0.9)
	var green: Material = OZMaterials.emissive(Color(0.35, 0.85, 0.5), 0.9)
	var amber: Material = OZMaterials.emissive(Color(0.9, 0.7, 0.3), 0.9)
	var warm: Material = OZMaterials.emissive(Color(1.0, 0.88, 0.68), 0.7)

	# ---- Flight deck: headset, manual, console pouch, card, seat kit.
	_b4(root, "M4HeadsetHook", Vector3(0.05, 0.05, 0.10), Vector3(2.09, 1.02, -3.30), dark)
	_t4(root, "M4HeadsetBand", 0.07, 0.10, Vector3(2.06, 0.88, -3.30), dark, Vector3(0, PI * 0.5, 0))
	_b4(root, "M4HeadsetCupA", Vector3(0.06, 0.14, 0.10), Vector3(2.06, 0.80, -3.38), rubber_mat)
	_b4(root, "M4HeadsetCupB", Vector3(0.06, 0.14, 0.10), Vector3(2.06, 0.80, -3.22), rubber_mat)
	_b4(root, "M4HeadsetMic", Vector3(0.03, 0.03, 0.14), Vector3(2.04, 0.72, -3.24), plastic_dark, Vector3(0.5, 0, 0))
	_b4(root, "M4ManualPouch", Vector3(0.52, 0.30, 0.05), Vector3(0, -0.52, -3.90), fabric_mat)
	_b4(root, "M4ManualFlap", Vector3(0.52, 0.10, 0.02), Vector3(0, -0.40, -3.87), slate)
	_b4(root, "M4ManualStrapL", Vector3(0.05, 0.30, 0.02), Vector3(-0.18, -0.52, -3.87), rubber_mat)
	_b4(root, "M4ManualStrapR", Vector3(0.05, 0.30, 0.02), Vector3(0.18, -0.52, -3.87), rubber_mat)
	_m4_label(root, "M4ManualLabel", "FLIGHT MANUAL", Vector3(0, -0.52, -3.86),
		Vector3.ZERO, 0.0010, 28, Color(0.85, 0.82, 0.72, 1), 160.0)
	_b4(root, "M4PedestalPouch", Vector3(0.40, 0.28, 0.04), Vector3(0, -0.55, -3.22), fabric_mat)
	_b4(root, "M4PedestalPen", Vector3(0.02, 0.16, 0.02), Vector3(0.12, -0.48, -3.19), muted_red, Vector3(0, 0, 0.2))
	_b4(root, "M4PedestalPad", Vector3(0.16, 0.22, 0.015), Vector3(-0.10, -0.56, -3.19), screen_off, Vector3(0, 0, -0.1))
	_b4(root, "M4PedestalPadBar", Vector3(0.10, 0.02, 0.01), Vector3(-0.10, -0.50, -3.18), teal)
	_b4(root, "M4OverheadCard", Vector3(0.34, 0.22, 0.02), Vector3(-1.55, 0.92, -3.92), pale_mat)
	_b4(root, "M4OverheadClip", Vector3(0.10, 0.04, 0.03), Vector3(-1.55, 1.04, -3.92), dark)
	for i in range(3):
		_b4(root, "M4OverheadRule%d" % i, Vector3(0.26, 0.015, 0.01),
			Vector3(-1.55, 0.98 - 0.05 * float(i), -3.91), dark)
	_b4(root, "M4SeatPouchL", Vector3(0.04, 0.30, 0.30), Vector3(-1.15, -0.45, -2.55), fabric_mat)
	_b4(root, "M4SeatPouchR", Vector3(0.04, 0.30, 0.30), Vector3(1.15, -0.45, -2.55), fabric_mat)
	_b4(root, "M4Kneeboard", Vector3(0.30, 0.02, 0.22), Vector3(0.85, -0.42, -2.50), pale_mat, Vector3(-0.1, 0, 0))
	_b4(root, "M4KneeboardClip", Vector3(0.08, 0.03, 0.04), Vector3(0.85, -0.40, -2.58), dark)
	_b4(root, "M4FootStrapL", Vector3(0.08, 0.02, 0.40), Vector3(-0.35, -1.28, -2.90), rubber_mat)
	_b4(root, "M4FootStrapR", Vector3(0.08, 0.02, 0.40), Vector3(0.35, -1.28, -2.90), rubber_mat)
	_m4_life_support_switch(root)

	# ---- Middeck personal area: photo prints, bunk kit, jacket,
	# roster board, breaker panel, galley, locker tops, ceiling net.
	for fi in [0, 1]:
		var fz: float = -1.0 if fi == 0 else -1.6
		var pic: Material = OZMaterials.flat(Color(0.25, 0.45, 0.62), 0.0, 0.9) if fi == 0 else OZMaterials.flat(Color(0.35, 0.48, 0.38), 0.0, 0.9)
		_b4(root, "M4PhotoPic%d" % fi, Vector3(0.015, 0.24, 0.34), Vector3(-2.105, 0.35, fz), pic)
		_b4(root, "M4PhotoBand%d" % fi, Vector3(0.012, 0.07, 0.30), Vector3(-2.096, 0.29, fz), tan_mat)
		_b4(root, "M4PhotoSun%d" % fi, Vector3(0.012, 0.05, 0.05), Vector3(-2.096, 0.40, fz - 0.08), amber)
		_m4_label(root, "M4PhotoCaption%d" % fi, "FIRST FLIGHT" if fi == 0 else "STATION RING",
			Vector3(-2.09, 0.16, fz), Vector3(0, PI * 0.5, 0), 0.0009, 28, Color(0.85, 0.82, 0.72, 1), 130.0)
	_b4(root, "M4BunkBook", Vector3(0.05, 0.20, 0.15), Vector3(-1.90, 0.76, 0.45), muted_red, Vector3(0, 0, 0.12))
	_b4(root, "M4BunkBookPages", Vector3(0.04, 0.18, 0.13), Vector3(-1.89, 0.76, 0.45), pale_mat, Vector3(0, 0, 0.12))
	_b4(root, "M4BunkSweater", Vector3(0.30, 0.10, 0.30), Vector3(-1.90, 0.72, 1.55), slate)
	_b4(root, "M4BunkSweaterStrap", Vector3(0.32, 0.11, 0.06), Vector3(-1.90, 0.72, 1.55), rubber_mat)
	_b4(root, "M4BunkEarbuds", Vector3(0.10, 0.05, 0.08), Vector3(-1.90, 0.70, 0.85), plastic_dark)
	_c4(root, "M4BunkWaterPouch", 0.05, 0.16, Vector3(-1.63, 0.52, 0.50), plastic_light)
	_b4(root, "M4BunkWaterClip", Vector3(0.05, 0.05, 0.05), Vector3(-1.66, 0.62, 0.50), dark)
	_c4(root, "M4BunkRollLow", 0.07, 0.50, Vector3(-1.90, -0.38, 1.55), fabric_mat, Vector3(PI * 0.5, 0, 0))
	_b4(root, "M4BunkPaperbackLow", Vector3(0.24, 0.03, 0.16), Vector3(-1.90, -0.42, 0.85), tan_mat, Vector3(0, 0.3, 0))
	_b4(root, "M4TowelHook", Vector3(0.05, 0.05, 0.08), Vector3(-2.09, 1.22, 2.40), dark)
	_b4(root, "M4Towel", Vector3(0.04, 0.40, 0.24), Vector3(-2.10, 1.00, 2.40), fabric_mat)
	_b4(root, "M4TowelStripe", Vector3(0.045, 0.06, 0.24), Vector3(-2.10, 0.86, 2.40), slate)
	_b4(root, "M4JacketHook", Vector3(0.05, 0.05, 0.08), Vector3(0.98, 0.98, 2.90), dark)
	_b4(root, "M4JacketTorso", Vector3(0.36, 0.52, 0.07), Vector3(0.98, 0.62, 2.88), slate)
	_b4(root, "M4JacketSleeveL", Vector3(0.09, 0.42, 0.06), Vector3(0.78, 0.60, 2.88), slate, Vector3(0, 0, 0.12))
	_b4(root, "M4JacketSleeveR", Vector3(0.09, 0.42, 0.06), Vector3(1.18, 0.60, 2.88), slate, Vector3(0, 0, -0.12))
	_b4(root, "M4JacketCollar", Vector3(0.20, 0.08, 0.08), Vector3(0.98, 0.90, 2.88), dark)
	_b4(root, "M4JacketPocket", Vector3(0.12, 0.12, 0.02), Vector3(0.90, 0.48, 2.84), dark)
	_b4(root, "M4JacketStripe", Vector3(0.36, 0.04, 0.02), Vector3(0.98, 0.78, 2.84), tan_mat)
	_b4(root, "M4LaundryBag", Vector3(0.26, 0.30, 0.10), Vector3(0.30, 1.00, 2.87), fabric_mat)
	_b4(root, "M4LaundryStrap", Vector3(0.28, 0.05, 0.11), Vector3(0.30, 1.13, 2.87), rubber_mat)
	_t4(root, "M4LaundryDraw", 0.04, 0.07, Vector3(0.30, 1.16, 2.87), rubber_mat, Vector3(0, 0, 0))
	_m4_roster_screen(root)
	_b4(root, "M4BreakerPanel", Vector3(0.05, 0.70, 0.50), Vector3(2.11, -0.35, 2.35), plastic_dark)
	for bi in range(4):
		_b4(root, "M4BreakerA%d" % bi, Vector3(0.03, 0.07, 0.08), Vector3(2.08, -0.55 + 0.20 * float(bi), 2.22), plastic_light)
		_b4(root, "M4BreakerB%d" % bi, Vector3(0.03, 0.07, 0.08), Vector3(2.08, -0.55 + 0.20 * float(bi), 2.48), plastic_light)
	_b4(root, "M4BreakerDotA", Vector3(0.02, 0.04, 0.04), Vector3(2.13, 0.22, 2.22), green)
	_b4(root, "M4BreakerDotB", Vector3(0.02, 0.04, 0.04), Vector3(2.13, 0.22, 2.48), amber)
	_m4_label(root, "M4BreakerLabel", "BUS A - BUS B", Vector3(2.125, 0.12, 2.35),
		Vector3(0, -PI * 0.5, 0), 0.0009, 28, Color(0.85, 0.82, 0.72, 1), 150.0)
	# Galley: mugs on the shelf top, pouches clipped to the shelf
	# edge, thermos on the top shelf, all against the right wall.
	_c4(root, "M4GalleyMugA", 0.045, 0.11, Vector3(1.95, 0.29, 1.05), dark)
	_c4(root, "M4GalleyMugB", 0.045, 0.11, Vector3(1.95, 0.29, 1.95), plastic_light)
	_t4(root, "M4GalleyMugHandleA", 0.02, 0.045, Vector3(1.90, 0.29, 1.05), dark, Vector3(0, PI * 0.5, 0))
	for pz in [1.05, 1.30, 1.70, 1.95]:
		_b4(root, "M4GalleyPouch%d" % int(pz * 100.0), Vector3(0.05, 0.20, 0.12),
			Vector3(1.78, -0.02, pz), pale_mat)
		_b4(root, "M4GalleyClip%d" % int(pz * 100.0), Vector3(0.06, 0.06, 0.06),
			Vector3(1.79, 0.10, pz), dark)
		_c4(root, "M4GalleyStraw%d" % int(pz * 100.0), 0.008, 0.08,
			Vector3(1.78, 0.12, pz), plastic_light, Vector3(0.2, 0, 0))
	_c4(root, "M4Thermos", 0.06, 0.22, Vector3(1.95, 0.94, 1.05), light_metal)
	_c4(root, "M4ThermosCap", 0.065, 0.05, Vector3(1.95, 1.06, 1.05), dark)
	# Locker-top stowage, with colliders (see _m4_collider).
	_b4(root, "M4Duffel", Vector3(0.70, 0.26, 0.34), Vector3(-1.70, 1.08, 2.75), fabric_mat)
	_b4(root, "M4DuffelStrapA", Vector3(0.74, 0.28, 0.06), Vector3(-1.70, 1.08, 2.62), rubber_mat)
	_b4(root, "M4DuffelStrapB", Vector3(0.74, 0.28, 0.06), Vector3(-1.70, 1.08, 2.88), rubber_mat)
	_t4(root, "M4DuffelHandle", 0.04, 0.07, Vector3(-1.70, 1.23, 2.75), rubber_mat, Vector3(0, 0, 0))
	_m4_collider(root, "M4DuffelCollider", Vector3(0.72, 0.28, 0.36), Vector3(-1.70, 1.08, 2.75))
	_c4(root, "M4MatRoll", 0.09, 0.42, Vector3(1.45, 1.04, 2.75), rubber_mat, Vector3(0, 0, PI * 0.5))
	_b4(root, "M4SpareBlanket", Vector3(0.40, 0.12, 0.30), Vector3(1.92, 1.01, 2.75), fabric_mat)
	_b4(root, "M4SpareBlanketStrap", Vector3(0.42, 0.13, 0.06), Vector3(1.92, 1.01, 2.75), rubber_mat)
	_m4_collider(root, "M4LockerTopCollider", Vector3(0.90, 0.20, 0.36), Vector3(1.70, 1.05, 2.75))
	_m4_label(root, "M4LockerTapeL", "PERSONAL KIT", Vector3(-1.94, 0.30, 2.50),
		Vector3(0, PI, 0), 0.0009, 28, Color(0.85, 0.82, 0.72, 1), 150.0)
	_m4_label(root, "M4LockerTapeR", "EVA KIT", Vector3(1.70, 0.30, 2.50),
		Vector3(0, PI, 0), 0.0009, 28, Color(0.85, 0.82, 0.72, 1), 120.0)
	# Table laptop: a child of TableTop so it follows the cabin
	# layout cycle (table and stools move; root children do not).
	var table_top: Node = root.find_child("TableTop", true, false)
	if table_top != null:
		_b4(table_top, "M4LaptopBase", Vector3(0.30, 0.02, 0.22), Vector3(-0.26, 0.04, 0.16), plastic_dark)
		_b4(table_top, "M4LaptopKeys", Vector3(0.24, 0.01, 0.16), Vector3(-0.26, 0.055, 0.17), dark)
		var screen_pivot := Node3D.new()
		screen_pivot.name = "M4LaptopScreen"
		screen_pivot.position = Vector3(-0.26, 0.05, 0.05)
		screen_pivot.rotation.x = -0.35
		table_top.add_child(screen_pivot)
		_b4(screen_pivot, "M4LaptopScreenMesh", Vector3(0.30, 0.20, 0.015), Vector3(0, 0.10, 0), screen_off)
		_b4(screen_pivot, "M4LaptopBarA", Vector3(0.20, 0.025, 0.005), Vector3(0, 0.14, 0.01), teal)
		_b4(screen_pivot, "M4LaptopBarB", Vector3(0.14, 0.025, 0.005), Vector3(-0.03, 0.10, 0.01), green)
		_b4(screen_pivot, "M4LaptopBarC", Vector3(0.17, 0.025, 0.005), Vector3(-0.015, 0.06, 0.01), amber)
	# Ceiling cargo net with stowed pouches, kept thin and high.
	# Frame rails sit outboard (x +/-0.78) so the long rails stay
	# clear of the drifting food/water spawn points near x +/-0.5.
	_b4(root, "M4NetRailL", Vector3(0.06, 0.04, 1.20), Vector3(-0.78, 1.24, 0.60), dark)
	_b4(root, "M4NetRailR", Vector3(0.06, 0.04, 1.20), Vector3(0.78, 1.24, 0.60), dark)
	for nz in [0.15, 0.60, 1.05]:
		_b4(root, "M4NetStrap%d" % int(nz * 100.0), Vector3(1.62, 0.02, 0.05), Vector3(0, 1.18, nz), rubber_mat)
	for px in [-0.35, 0.0, 0.35]:
		_b4(root, "M4NetPouch%d" % int(px * 100.0 + 100.0), Vector3(0.22, 0.08, 0.26),
			Vector3(px, 1.13, 0.60), fabric_mat)
		_b4(root, "M4NetPouchStrap%d" % int(px * 100.0 + 100.0), Vector3(0.24, 0.09, 0.05),
			Vector3(px, 1.13, 0.60), rubber_mat)

	# ---- Airlock: checklist, boots, gloves, O2. The working
	# life-support switch lives with the flight-deck switch bank.
	_b4(root, "M4EvaBoard", Vector3(0.46, 0.58, 0.03), Vector3(3.30, 0.30, 0.09), pale_mat)
	_b4(root, "M4EvaBoardClip", Vector3(0.12, 0.05, 0.04), Vector3(3.30, 0.60, 0.09), dark)
	_m4_label(root, "M4EvaBoardLabel", "EVA CHECK\nO2 - TETHER\nHATCH - SUIT", Vector3(3.30, 0.30, 0.115),
		Vector3.ZERO, 0.0011, 30, Color(0.25, 0.25, 0.22, 1), 150.0)
	_b4(root, "M4EvaPencil", Vector3(0.02, 0.14, 0.02), Vector3(3.48, 0.05, 0.11), muted_red, Vector3(0, 0, 0.3))
	_b4(root, "M4BootShelf", Vector3(0.30, 0.04, 0.30), Vector3(2.90, 0.78, 0.50), dark)
	_b4(root, "M4GloveL", Vector3(0.10, 0.16, 0.08), Vector3(2.84, 0.88, 0.44), fabric_mat)
	_b4(root, "M4GloveR", Vector3(0.10, 0.16, 0.08), Vector3(2.96, 0.88, 0.56), fabric_mat)
	_t4(root, "M4TetherCoil", 0.08, 0.13, Vector3(2.50, 0.45, 0.10), rubber_mat)
	_b4(root, "M4BootL", Vector3(0.16, 0.22, 0.30), Vector3(3.60, -0.89, 0.55), dark)
	_b4(root, "M4BootR", Vector3(0.16, 0.22, 0.30), Vector3(3.60, -0.89, 1.45), dark)
	_b4(root, "M4BootToeL", Vector3(0.16, 0.12, 0.10), Vector3(3.60, -0.94, 0.73), rubber_mat)
	_b4(root, "M4BootToeR", Vector3(0.16, 0.12, 0.10), Vector3(3.60, -0.94, 1.63), rubber_mat)
	_b4(root, "M4BootCuffL", Vector3(0.17, 0.06, 0.31), Vector3(3.60, -0.79, 0.55), fabric_mat)
	_b4(root, "M4BootCuffR", Vector3(0.17, 0.06, 0.31), Vector3(3.60, -0.79, 1.45), fabric_mat)
	_m4_collider(root, "M4BootsCollider", Vector3(0.24, 0.26, 1.20), Vector3(3.58, -0.87, 1.00))
	_b4(root, "M4O2Panel", Vector3(0.36, 0.34, 0.05), Vector3(2.42, 0.62, 1.90), plastic_dark)
	_b4(root, "M4O2Gauge", Vector3(0.10, 0.10, 0.03), Vector3(2.42, 0.68, 1.87), light_metal)
	_b4(root, "M4O2Dot", Vector3(0.03, 0.03, 0.02), Vector3(2.42, 0.68, 1.85), green)
	_b4(root, "M4O2Hook", Vector3(0.05, 0.05, 0.05), Vector3(2.42, 0.42, 1.92), dark)
	_t4(root, "M4O2HoseCoil", 0.07, 0.12, Vector3(2.42, 0.28, 1.88), rubber_mat)
	_m4_label(root, "M4O2Label", "O2 SUPPLY", Vector3(2.42, 0.86, 1.87),
		Vector3.ZERO, 0.0009, 28, Color(0.85, 0.82, 0.72, 1), 120.0)

	# ---- Payload bay (visual only; unreachable by movement): bench
	# tools, drum, cable coil, crate, manifest, work light.
	_b4(root, "M4BayWrench", Vector3(0.06, 0.04, 0.30), Vector3(-1.60, -2.52, 0.25), light_metal)
	_c4(root, "M4BayDriver", 0.025, 0.28, Vector3(-1.45, -2.52, 0.55), dark, Vector3(PI * 0.5, 0, 0))
	_b4(root, "M4BayTray", Vector3(0.26, 0.05, 0.20), Vector3(-1.58, -2.52, 0.95), plastic_dark)
	_b4(root, "M4BayPartA", Vector3(0.06, 0.06, 0.06), Vector3(-1.64, -2.48, 0.90), light_metal)
	_b4(root, "M4BayPartB", Vector3(0.05, 0.05, 0.08), Vector3(-1.52, -2.48, 1.00), muted_red)
	_b4(root, "M4BayLampBase", Vector3(0.12, 0.04, 0.12), Vector3(-1.38, -2.53, 1.05), dark)
	_p4(root, "M4BayLampArm", Vector3(-1.38, -2.51, 1.05), Vector3(-1.38, -2.38, 1.05), 0.015, dark)
	_b4(root, "M4BayLampHead", Vector3(0.14, 0.08, 0.10), Vector3(-1.38, -2.34, 1.05), warm)
	_c4(root, "M4BayDrum", 0.30, 0.70, Vector3(0.0, -2.85, 1.10), painted)
	_t4(root, "M4BayDrumBandA", 0.28, 0.32, Vector3(0.0, -3.05, 1.10), dark, Vector3(PI * 0.5, 0, 0))
	_t4(root, "M4BayDrumBandB", 0.28, 0.32, Vector3(0.0, -2.65, 1.10), dark, Vector3(PI * 0.5, 0, 0))
	_b4(root, "M4BayDrumLabel", Vector3(0.30, 0.14, 0.02), Vector3(0.0, -2.85, 1.41), pale_mat)
	_m4_label(root, "M4BayDrumText", "POTABLE WATER", Vector3(0.0, -2.85, 1.43),
		Vector3.ZERO, 0.0011, 28, Color(0.25, 0.25, 0.22, 1), 140.0)
	_t4(root, "M4BayCableCoil", 0.18, 0.26, Vector3(-0.30, -3.16, -1.90), rubber_mat, Vector3(PI * 0.5, 0, 0))
	_p4(root, "M4BayCableTail", Vector3(-0.30, -3.14, -1.64), Vector3(-0.30, -3.14, -1.20), 0.02, rubber_mat)
	_b4(root, "M4BayCrate", Vector3(0.45, 0.45, 0.45), Vector3(0.95, -2.97, 0.35), plastic_light)
	_b4(root, "M4BayCrateStrap", Vector3(0.47, 0.47, 0.08), Vector3(0.95, -2.97, 0.35), rubber_mat)
	_b4(root, "M4BayManifest", Vector3(0.55, 0.40, 0.03), Vector3(1.15, -2.05, -2.42), pale_mat)
	_m4_label(root, "M4BayManifestLabel", "BAY MANIFEST\nCRATES - TOOLS\nDRUM - CABLE", Vector3(1.15, -2.05, -2.40),
		Vector3.ZERO, 0.0011, 30, Color(0.25, 0.25, 0.22, 1), 170.0)
	_p4(root, "M4BayLightCable", Vector3(-0.60, -1.85, 1.39), Vector3(-0.60, -1.45, 1.39), 0.015, dark)
	_b4(root, "M4BayWorkLamp", Vector3(0.18, 0.10, 0.08), Vector3(-0.60, -1.88, 1.39), warm)
	# Flight-deck instrument faces read as panels, not blank slabs:
	# one status strip on the front edge of each console top, clear
	# of the M1 button rows (local z 0.20, above the button tops).
	for side in ["L", "R"]:
		var top: Node = root.find_child("ConsoleTop" + side, true, false)
		if top != null:
			var strip_mat: Material = teal if side == "L" else amber
			_b4(top, "M4ConsoleStrip%s" % side, Vector3(0.60, 0.02, 0.04),
				Vector3(0, 0.065, 0.20), strip_mat)
