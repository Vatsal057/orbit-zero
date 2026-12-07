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


static func detail_count(tree: SceneTree) -> int:
	return tree.get_nodes_in_group(GROUP).size()


static func apply(main: Node) -> void:
	if main == null:
		return
	if bool(main.get_meta("m1_art_detail_applied", false)):
		return
	main.set_meta("m1_art_detail_applied", true)
	var shuttle: Node = main.find_child("ShuttleInterior", true, false)
	if shuttle is Node3D:
		_detail_shuttle(shuttle as Node3D)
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
		mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node, part_name: String, radius: float, height: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	mi.add_to_group(GROUP)
	parent.add_child(mi)
	return mi


static func _pipe(parent: Node, part_name: String, a: Vector3, b: Vector3,
		radius: float, mat: Material) -> MeshInstance3D:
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
	mi.add_to_group(GROUP)
	parent.add_child(mi)
	return mi


static func _torus(parent: Node, part_name: String, inner_r: float, outer_r: float,
		pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	mi.add_to_group(GROUP)
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node, part_name: String, radius: float, pos: Vector3,
		mat: Material) -> MeshInstance3D:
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
	for k in range(4):
		var ang: float = PI * 0.25 + float(k) * PI * 0.5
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
