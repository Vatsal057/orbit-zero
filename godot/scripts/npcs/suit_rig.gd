extends Node3D
## AstronautRig: one articulated suit, built from primitives.
##
## Used by the crew NPCs (instanced inside scenes/npc/npc.tscn), by the
## EVA worker at the satellite worksite, and by the player's external
## suit in first-person/external camera views. The pivots below are what
## the saved AnimationLibrary in assets/animations/astronaut_library.res
## drives; track paths in that library are relative to this node.
## Feet are at local y = 0, hips at y = 0.95, helmet top near y = 1.94.
## The suit faces -Z, like every other character in the project.

const LIBRARY_PATH: String = "res://assets/animations/astronaut_library.res"

@export var accent_color: Color = Color(0.85, 0.45, 0.15)
@export var patch_text: String = "OZ"
@export var mesh_layer: int = 1
@export var start_animation: String = "idle_float"

var _anim_player: AnimationPlayer = null
var _accent_material: StandardMaterial3D = null
# M2: crossfade blending between the baked mocap clips and the
# procedural idle_float. AnimationPlayer.play() takes a custom blend
# time; the rig records the blend it last used so the harness can
# prove a state change actually blended instead of snapping.
const BLEND_GENERAL: float = 0.22
const BLEND_FROM_ONESHOT: float = 0.35
var _last_animation: String = ""
var _last_blend_seconds: float = 0.0
var m2_detail_applied: bool = false
var m2_face_hint_applied: bool = false


func _ready() -> void:
	_apply_mesh_layer(self)
	_apply_accent()
	_apply_m1_detail()
	_apply_m2_detail()
	_setup_animation_player()
	if start_animation != "" and _anim_player != null:
		if _anim_player.has_animation(start_animation):
			play_animation(start_animation)
		elif _anim_player.has_animation("idle_float"):
			# Requested clip absent (e.g. reach_inspect before the
			# mocap library was generated): fall back, never freeze.
			play_animation("idle_float")


func _apply_mesh_layer(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = mesh_layer
	for child in node.get_children():
		_apply_mesh_layer(child)


func _apply_accent() -> void:
	_accent_material = StandardMaterial3D.new()
	_accent_material.albedo_color = accent_color
	_accent_material.metallic = 0.3
	_accent_material.roughness = 0.6
	for node_name in ["AccentStripe", "AccentPatch", "BackpackStripe", "HelmetStripe", "ArmStripeL", "ArmStripeR", "M2ArmPatchL", "M2ArmPatchR", "M2GloveCuffL", "M2GloveCuffR", "M2BootBandL", "M2BootBandR"]:
		var mesh_node: MeshInstance3D = find_child(node_name, true, false) as MeshInstance3D
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, _accent_material)
	var patch_label: Label3D = find_child("PatchLabel", true, false) as Label3D
	if patch_label != null:
		patch_label.text = patch_text
	var back_label: Label3D = find_child("BackPatchLabel", true, false) as Label3D
	if back_label != null:
		back_label.text = patch_text


func _setup_animation_player() -> void:
	_anim_player = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		add_child(_anim_player)
	# Tracks in the saved library are relative to this rig node.
	_anim_player.root_node = _anim_player.get_path_to(self)
	if ResourceLoader.exists(LIBRARY_PATH):
		var lib: AnimationLibrary = load(LIBRARY_PATH) as AnimationLibrary
		if lib != null and not _anim_player.has_animation_library(""):
			_anim_player.add_animation_library("", lib)


func _m1_box(parent: Node, part_name: String, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _m1_cyl(parent: Node, part_name: String, radius: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mi.mesh = cm
	mi.position = pos
	if mat != null:
		mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _apply_m1_detail() -> void:
	# M1 art detail, added at runtime so every rig (crew, EVA worker,
	# external player suit) gets the same layered suit. Geometry only:
	# no pivots, animation tracks, or colliders are touched. The
	# chest pack stays grey (mat_pack); only stripes/lights carry
	# the crew accent, so the torso no longer reads as a signboard.
	if find_child("M1DetailRoot", true, false) != null:
		return
	var root := Node3D.new()
	root.name = "M1DetailRoot"
	add_child(root)
	var shell: Material = OZMaterials.suit_shell()
	var dark: Material = OZMaterials.flat(Color(0.22, 0.23, 0.24), 0.6, 0.5)
	var joint: Material = OZMaterials.flat(Color(0.35, 0.36, 0.37), 0.2, 0.85)
	var pack_mat: Material = OZMaterials.flat(Color(0.55, 0.54, 0.52), 0.3, 0.8)
	var skin: Material = OZMaterials.flat(Color(0.60, 0.46, 0.37), 0.0, 0.8)
	var lamp: Material = OZMaterials.emissive(Color(0.95, 0.95, 0.85), 1.4)
	var status: Material = OZMaterials.emissive(Color(0.25, 0.9, 0.8), 1.6)
	# Textured shell over the flat suit boxes/capsules.
	for part_name in ["Torso", "UpperArmL", "UpperArmR", "ForearmL", "ForearmR", "ThighL", "ThighR", "ShinL", "ShinR"]:
		var mi: MeshInstance3D = find_child(part_name, true, false) as MeshInstance3D
		if mi != null:
			mi.set_surface_override_material(0, shell)
	# Face: nose and brows under the gold visor, proud of the head.
	var head: Node3D = find_child("HeadPivot", true, false) as Node3D
	if head != null:
		_m1_box(head, "M1FaceNose", Vector3(0.03, 0.05, 0.02), Vector3(0, 0.045, -0.152), skin)
		_m1_box(head, "M1FaceBrowL", Vector3(0.05, 0.012, 0.015), Vector3(-0.05, 0.125, -0.15), dark)
		_m1_box(head, "M1FaceBrowR", Vector3(0.05, 0.012, 0.015), Vector3(0.05, 0.125, -0.15), dark)
		_m1_box(head, "M1HelmetLampL", Vector3(0.03, 0.03, 0.02), Vector3(-0.185, 0.12, -0.05), lamp)
		_m1_box(head, "M1HelmetLampR", Vector3(0.03, 0.03, 0.02), Vector3(0.185, 0.12, -0.05), lamp)
	# Chest pack: gauge face, two status lights, small dial. Slim pack.
	var torso: Node3D = find_child("TorsoPivot", true, false) as Node3D
	if torso != null:
		_m1_box(torso, "M1ChestGauge", Vector3(0.10, 0.06, 0.015), Vector3(-0.04, 0.34, -0.205), dark)
		_m1_box(torso, "M1ChestLightA", Vector3(0.02, 0.02, 0.01), Vector3(0.045, 0.37, -0.205), status)
		_m1_box(torso, "M1ChestLightB", Vector3(0.02, 0.02, 0.01), Vector3(0.075, 0.37, -0.205), lamp)
		_m1_box(torso, "M1ChestDial", Vector3(0.05, 0.05, 0.015), Vector3(0.05, 0.30, -0.205), joint)
		# Backpack: two oxygen tanks and a top handle break up the slab.
		_m1_cyl(torso, "M1TankL", 0.07, 0.38, Vector3(-0.12, 0.32, 0.32), pack_mat)
		_m1_cyl(torso, "M1TankR", 0.07, 0.38, Vector3(0.12, 0.32, 0.32), pack_mat)
		_m1_box(torso, "M1PackHandle", Vector3(0.20, 0.04, 0.05), Vector3(0, 0.57, 0.26), dark)
		# Hip pouches and thigh pockets.
		_m1_box(torso, "M1HipPouchL", Vector3(0.10, 0.14, 0.08), Vector3(-0.28, 0.05, 0.02), pack_mat)
		_m1_box(torso, "M1HipPouchR", Vector3(0.10, 0.14, 0.08), Vector3(0.28, 0.05, 0.02), pack_mat)
	# Shoulders, elbows, gloves, knees, boots: joint rings, cuffs,
	# finger blocks and toe caps so limbs read as suited, not capsules.
	for side in ["L", "R"]:
		var shoulder: Node3D = find_child("Shoulder" + side, true, false) as Node3D
		if shoulder != null:
			var pad := MeshInstance3D.new()
			pad.name = "M1ShoulderPad" + side
			var sm := SphereMesh.new()
			sm.radius = 0.10
			sm.height = 0.12
			pad.mesh = sm
			pad.scale = Vector3(1.15, 0.6, 1.15)
			pad.set_surface_override_material(0, shell)
			shoulder.add_child(pad)
		var elbow: Node3D = find_child("Elbow" + side, true, false) as Node3D
		if elbow != null:
			var ring := MeshInstance3D.new()
			ring.name = "M1ElbowRing" + side
			var tm := TorusMesh.new()
			tm.inner_radius = 0.06
			tm.outer_radius = 0.085
			ring.mesh = tm
			ring.rotation.x = PI * 0.5
			ring.set_surface_override_material(0, joint)
			elbow.add_child(ring)
			_m1_box(elbow, "M1Cuff" + side, Vector3(0.13, 0.06, 0.13), Vector3(0, -0.24, 0), joint)
			_m1_box(elbow, "M1Fingers" + side, Vector3(0.10, 0.09, 0.10), Vector3(0, -0.36, -0.02), dark)
		var knee: Node3D = find_child("Knee" + side, true, false) as Node3D
		if knee != null:
			_m1_box(knee, "M1KneePad" + side, Vector3(0.15, 0.12, 0.05), Vector3(0, -0.05, -0.09), joint)
			_m1_box(knee, "M1BootToe" + side, Vector3(0.13, 0.07, 0.10), Vector3(0, -0.40, -0.13), dark)
			_m1_box(knee, "M1BootSole" + side, Vector3(0.14, 0.03, 0.26), Vector3(0, -0.45, -0.04), dark)



func _m2_box(parent: Node, part_name: String, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _m2_cyl(parent: Node, part_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = 24
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	if mat != null:
		mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _m2_sphere(parent: Node, part_name: String, radius: float, scl: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	mi.mesh = sm
	mi.scale = scl
	mi.position = pos
	if mat != null:
		mi.set_surface_override_material(0, mat)
	parent.add_child(mi)
	return mi


func _m2_torus(parent: Node, part_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	parent.add_child(mi)
	return mi


func _apply_m2_detail() -> void:
	# M2 astronaut rebuild. Geometry only, on the existing pivots:
	# no pivot node is moved, renamed, or reparented, and no
	# animation track is touched, so the baked mocap library and the
	# procedural idle_float keep working unchanged (no re-bake).
	# Segmented, tapered limbs replace the capsule/sphere limbs;
	# gloves get a palm, four fingers, a thumb and a cuff; boots get
	# toe, heel, sole and cuff; the PLSS backpack gets tanks with
	# caps/bands, a control box, antenna and pouches; the chest pack
	# keeps its slim grey M1 size and gains gauge needle, knob and
	# buttons on its face only (no wider stack). The face is rebuilt
	# to read at conversation distance: sclera + pupil eyes, larger
	# nose/brows/mouth, chin, and the visor frame re-ringed around
	# the opening instead of slicing across the face.
	if find_child("M2DetailRoot", true, false) != null:
		return
	var root := Node3D.new()
	root.name = "M2DetailRoot"
	add_child(root)
	var shell: Material = OZMaterials.suit_shell()
	var dark: Material = OZMaterials.flat(Color(0.22, 0.23, 0.24), 0.6, 0.5)
	var joint: Material = OZMaterials.flat(Color(0.35, 0.36, 0.37), 0.2, 0.85)
	var pack_mat: Material = OZMaterials.flat(Color(0.55, 0.54, 0.52), 0.3, 0.8)
	var skin: Material = OZMaterials.flat(Color(0.60, 0.46, 0.37), 0.0, 0.8)
	var rubber: Material = OZMaterials.flat(Color(0.10, 0.10, 0.11), 0.1, 0.9)
	var metal: Material = OZMaterials.flat(Color(0.45, 0.47, 0.50), 0.7, 0.4)
	var status: Material = OZMaterials.emissive(Color(0.25, 0.9, 0.8), 1.6)
	var lamp: Material = OZMaterials.emissive(Color(0.95, 0.95, 0.85), 1.4)
	var warn: Material = OZMaterials.emissive(Color(0.95, 0.35, 0.20), 1.4)
	var sclera: Material = OZMaterials.flat(Color(0.92, 0.90, 0.86), 0.0, 0.5)
	var pupil: Material = OZMaterials.flat(Color(0.08, 0.06, 0.05), 0.1, 0.3)
	var mouth_mat: Material = OZMaterials.flat(Color(0.38, 0.22, 0.20), 0.0, 0.7)
	var accent: Material = _accent_material

	# --- Torso: slimmer slab, shaped front, side panels. ---
	var torso_mi: MeshInstance3D = find_child("Torso", true, false) as MeshInstance3D
	if torso_mi != null and torso_mi.mesh is BoxMesh:
		(torso_mi.mesh as BoxMesh).size = Vector3(0.50, 0.62, 0.32)
	var torso: Node3D = find_child("TorsoPivot", true, false) as Node3D
	if torso != null:
		_m2_box(torso, "M2Yoke", Vector3(0.56, 0.09, 0.34), Vector3(0, 0.60, 0), shell)
		_m2_box(torso, "M2ChestPlate", Vector3(0.44, 0.26, 0.03), Vector3(0, 0.42, -0.175), shell)
		_m2_box(torso, "M2BellyPlate", Vector3(0.40, 0.20, 0.03), Vector3(0, 0.14, -0.175), shell)
		_m2_box(torso, "M2SideL", Vector3(0.03, 0.44, 0.28), Vector3(-0.26, 0.32, 0), joint)
		_m2_box(torso, "M2SideR", Vector3(0.03, 0.44, 0.28), Vector3(0.26, 0.32, 0), joint)
		_m2_box(torso, "M2ChestStrapH", Vector3(0.50, 0.05, 0.02), Vector3(0, 0.48, -0.185), dark)
		_m2_box(torso, "M2StrapBuckleL", Vector3(0.05, 0.06, 0.02), Vector3(-0.10, 0.36, -0.205), joint)
		_m2_box(torso, "M2StrapBuckleR", Vector3(0.05, 0.06, 0.02), Vector3(0.10, 0.36, -0.205), joint)
		# Chest pack face detail only: the pack itself stays the
		# slim grey M1 box (0.22 wide). Needle, knob, label strip,
		# two buttons. No second stacked box.
		_m2_box(torso, "M2PackNeedle", Vector3(0.008, 0.03, 0.008), Vector3(-0.055, 0.36, -0.212), warn, Vector3(0, 0, 0.6))
		_m2_cyl(torso, "M2PackKnob", 0.015, 0.015, 0.03, Vector3(0.085, 0.30, -0.21), metal, Vector3(PI * 0.5, 0, 0))
		_m2_box(torso, "M2PackLabelStrip", Vector3(0.16, 0.025, 0.008), Vector3(0, 0.27, -0.208), joint)
		_m2_box(torso, "M2PackButtonA", Vector3(0.018, 0.018, 0.01), Vector3(0.045, 0.335, -0.21), status)
		_m2_box(torso, "M2PackButtonB", Vector3(0.018, 0.018, 0.01), Vector3(0.07, 0.335, -0.21), lamp)
		# Backpack / PLSS: tank caps and bands, control box with
		# dial and lights, antenna, side pouches, vent.
		_m2_cyl(torso, "M2TankCapL", 0.075, 0.075, 0.03, Vector3(-0.12, 0.53, 0.32), dark)
		_m2_cyl(torso, "M2TankCapR", 0.075, 0.075, 0.03, Vector3(0.12, 0.53, 0.32), dark)
		_m2_cyl(torso, "M2TankBandL", 0.076, 0.076, 0.025, Vector3(-0.12, 0.32, 0.32), joint)
		_m2_cyl(torso, "M2TankBandR", 0.076, 0.076, 0.025, Vector3(0.12, 0.32, 0.32), joint)
		_m2_box(torso, "M2PackControlBox", Vector3(0.20, 0.16, 0.05), Vector3(0, 0.28, 0.335), pack_mat)
		_m2_cyl(torso, "M2PackDial", 0.03, 0.03, 0.02, Vector3(0.05, 0.30, 0.365), joint, Vector3(PI * 0.5, 0, 0))
		_m2_box(torso, "M2PackLightA", Vector3(0.018, 0.018, 0.01), Vector3(-0.06, 0.36, 0.365), status)
		_m2_box(torso, "M2PackLightB", Vector3(0.018, 0.018, 0.01), Vector3(-0.03, 0.36, 0.365), lamp)
		_m2_box(torso, "M2PackLightC", Vector3(0.018, 0.018, 0.01), Vector3(0.0, 0.36, 0.365), warn)
		_m2_cyl(torso, "M2Antenna", 0.008, 0.008, 0.22, Vector3(0.15, 0.68, 0.26), dark)
		_m2_sphere(torso, "M2AntennaTip", 0.015, Vector3.ONE, Vector3(0.15, 0.79, 0.26), status)
		_m2_box(torso, "M2PackPouchL", Vector3(0.08, 0.18, 0.06), Vector3(-0.235, 0.22, 0.26), pack_mat)
		_m2_box(torso, "M2PackPouchR", Vector3(0.08, 0.18, 0.06), Vector3(0.235, 0.22, 0.26), pack_mat)
		_m2_box(torso, "M2PackVent", Vector3(0.24, 0.06, 0.02), Vector3(0, 0.10, 0.315), dark)

	# --- Helmet and face. ---
	var head: Node3D = find_child("HeadPivot", true, false) as Node3D
	if head != null:
		var helmet: MeshInstance3D = find_child("Helmet", true, false) as MeshInstance3D
		if helmet != null:
			helmet.position = Vector3(0, 0.07, 0.045)
			helmet.scale = Vector3(0.98, 0.98, 0.80)
		# Subtler gold visor: lower alpha and emission than the M1
		# tint, flatter bubble, so the face reads through it.
		var visor: MeshInstance3D = find_child("Visor", true, false) as MeshInstance3D
		if visor != null:
			var visor_mat := StandardMaterial3D.new()
			visor_mat.albedo_color = Color(0.85, 0.62, 0.25, 0.28)
			visor_mat.metallic = 0.8
			visor_mat.roughness = 0.08
			visor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			visor_mat.emission_enabled = true
			visor_mat.emission = Color(0.35, 0.22, 0.06, 1)
			visor_mat.emission_energy_multiplier = 0.08
			visor.set_surface_override_material(0, visor_mat)
			visor.position = Vector3(0, 0.09, -0.108)
			visor.scale = Vector3(1.02, 0.78, 0.38)
		# The M1 visor frame was a horizontal torus slicing across
		# the face at eye level. Ring it vertically around the
		# visor opening, shrunk and flattened to hug the helmet
		# rim in a light shell colour, so it does not read as a
		# detached black hoop floating in front of the face.
		var frame: MeshInstance3D = find_child("VisorFrame", true, false) as MeshInstance3D
		if frame != null:
			frame.rotation = Vector3(PI * 0.5, 0, 0)
			frame.position = Vector3(0, 0.10, -0.125)
			frame.scale = Vector3(0.88, 0.80, 1.0)
			frame.set_surface_override_material(0, OZMaterials.flat(Color(0.82, 0.82, 0.80), 0.1, 0.35))
		var stripe: MeshInstance3D = find_child("HelmetStripe", true, false) as MeshInstance3D
		if stripe != null:
			stripe.position = Vector3(0, 0.245, 0.01)
		# Eyes: white sclera behind a dark pupil, both larger and
		# prouder than the M1 dark boxes.
		for side in ["L", "R"]:
			var sx: float = -0.052 if side == "L" else 0.052
			_m2_box(head, "M2Sclera" + side, Vector3(0.07, 0.05, 0.012), Vector3(sx, 0.095, -0.158), sclera)
			var eye: MeshInstance3D = find_child("FaceEye" + side, true, false) as MeshInstance3D
			if eye != null and eye.mesh is BoxMesh:
				(eye.mesh as BoxMesh).size = Vector3(0.062, 0.042, 0.018)
				eye.position = Vector3(sx, 0.095, -0.166)
				eye.set_surface_override_material(0, pupil)
		# Larger nose, brows and mouth; new chin.
		var nose: MeshInstance3D = find_child("M1FaceNose", true, false) as MeshInstance3D
		if nose != null and nose.mesh is BoxMesh:
			(nose.mesh as BoxMesh).size = Vector3(0.04, 0.065, 0.025)
			nose.position = Vector3(0, 0.04, -0.163)
		for side in ["L", "R"]:
			var brow: MeshInstance3D = find_child("M1FaceBrow" + side, true, false) as MeshInstance3D
			if brow != null and brow.mesh is BoxMesh:
				(brow.mesh as BoxMesh).size = Vector3(0.062, 0.016, 0.015)
				var bx: float = -0.052 if side == "L" else 0.052
				brow.position = Vector3(bx, 0.132, -0.160)
				brow.rotation = Vector3(0, 0, 0.12 if side == "L" else -0.12)
		var mouth: MeshInstance3D = find_child("FaceMouth", true, false) as MeshInstance3D
		if mouth != null and mouth.mesh is BoxMesh:
			(mouth.mesh as BoxMesh).size = Vector3(0.09, 0.018, 0.015)
			mouth.position = Vector3(0, -0.005, -0.160)
			mouth.set_surface_override_material(0, mouth_mat)
		_m2_box(head, "M2FaceChin", Vector3(0.08, 0.03, 0.015), Vector3(0, -0.045, -0.148), skin)
		m2_face_hint_applied = true

	# --- Arms: tapered segments, glove with fingers/thumb/cuff. ---
	# The M1 finger/cuff boxes overlapped the old ball glove; hide
	# them now that the glove itself is shaped.
	for hidden_name in ["M1FingersL", "M1FingersR", "M1CuffL", "M1CuffR"]:
		var hidden: Node3D = find_child(hidden_name, true, false) as Node3D
		if hidden != null:
			hidden.visible = false
	for side in ["L", "R"]:
		var shoulder: Node3D = find_child("Shoulder" + side, true, false) as Node3D
		if shoulder == null:
			continue
		var upper: MeshInstance3D = find_child("UpperArm" + side, true, false) as MeshInstance3D
		if upper != null:
			var uc := CylinderMesh.new()
			uc.top_radius = 0.084
			uc.bottom_radius = 0.070
			uc.height = 0.30
			uc.radial_segments = 24
			upper.mesh = uc
			upper.position = Vector3(0, -0.16, 0)
		_m2_torus(shoulder, "M2ArmRing" + side, 0.070, 0.090, Vector3(0, -0.17, 0), joint)
		var outer_x: float = -0.088 if side == "L" else 0.088
		_m2_box(shoulder, "M2ArmPatch" + side, Vector3(0.015, 0.07, 0.10), Vector3(outer_x, -0.12, 0), accent)
		var elbow: Node3D = find_child("Elbow" + side, true, false) as Node3D
		if elbow == null:
			continue
		var fore: MeshInstance3D = find_child("Forearm" + side, true, false) as MeshInstance3D
		if fore != null:
			var fc := CylinderMesh.new()
			fc.top_radius = 0.064
			fc.bottom_radius = 0.056
			fc.height = 0.26
			fc.radial_segments = 24
			fore.mesh = fc
			fore.position = Vector3(0, -0.14, 0)
		_m2_box(elbow, "M2ForearmGuard" + side, Vector3(0.11, 0.14, 0.03), Vector3(0, -0.12, -0.065), joint)
		_m2_torus(elbow, "M2WristRing" + side, 0.052, 0.068, Vector3(0, -0.26, 0), joint)
		var glove: MeshInstance3D = find_child("Glove" + side, true, false) as MeshInstance3D
		if glove != null:
			var palm := BoxMesh.new()
			palm.size = Vector3(0.105, 0.12, 0.06)
			glove.mesh = palm
			glove.set_surface_override_material(0, shell)
			_m2_cyl(glove, "M2GloveCuff" + side, 0.062, 0.062, 0.05, Vector3(0, 0.075, 0), accent)
			var finger_x: Array = [-0.036, -0.012, 0.012, 0.036]
			var finger_h: Array = [0.07, 0.085, 0.08, 0.065]
			for fi in range(4):
				_m2_box(glove, "M2Finger" + side + str(fi), Vector3(0.022, float(finger_h[fi]), 0.05), Vector3(float(finger_x[fi]), -0.06 - float(finger_h[fi]) * 0.5, -0.005), dark)
			var thumb_x: float = 0.058 if side == "L" else -0.058
			_m2_box(glove, "M2Thumb" + side, Vector3(0.024, 0.06, 0.045), Vector3(thumb_x, -0.03, -0.02), dark, Vector3(0.3, 0, -0.4 if side == "L" else 0.4))

	# --- Legs: tapered segments, shaped boots. ---
	# Flatten the hip/knee joint spheres so they read as suit
	# joints under the segment rings, not white balls at the knees.
	for joint_name in ["HipJointL", "HipJointR", "KneeJointL", "KneeJointR"]:
		var joint_mi: MeshInstance3D = find_child(joint_name, true, false) as MeshInstance3D
		if joint_mi != null:
			joint_mi.scale = Vector3(1.05, 0.65, 0.95)
	for hidden_name in ["M1BootToeL", "M1BootToeR", "M1BootSoleL", "M1BootSoleR"]:
		var hidden2: Node3D = find_child(hidden_name, true, false) as Node3D
		if hidden2 != null:
			hidden2.visible = false
	for side in ["L", "R"]:
		var hip: Node3D = find_child("Hip" + side, true, false) as Node3D
		if hip == null:
			continue
		var thigh: MeshInstance3D = find_child("Thigh" + side, true, false) as MeshInstance3D
		if thigh != null:
			var tc := CylinderMesh.new()
			tc.top_radius = 0.096
			tc.bottom_radius = 0.082
			tc.height = 0.38
			tc.radial_segments = 24
			thigh.mesh = tc
			thigh.position = Vector3(0, -0.22, 0)
		var pocket_x: float = -0.095 if side == "L" else 0.095
		_m2_box(hip, "M2ThighPocket" + side, Vector3(0.03, 0.14, 0.12), Vector3(pocket_x, -0.22, 0), pack_mat)
		_m2_torus(hip, "M2ThighRing" + side, 0.080, 0.098, Vector3(0, -0.36, 0), joint)
		var knee: Node3D = find_child("Knee" + side, true, false) as Node3D
		if knee == null:
			continue
		var shin: MeshInstance3D = find_child("Shin" + side, true, false) as MeshInstance3D
		if shin != null:
			var sc := CylinderMesh.new()
			sc.top_radius = 0.078
			sc.bottom_radius = 0.062
			sc.height = 0.34
			sc.radial_segments = 24
			shin.mesh = sc
			shin.position = Vector3(0, -0.19, 0)
		_m2_box(knee, "M2ShinGuard" + side, Vector3(0.12, 0.20, 0.03), Vector3(0, -0.19, -0.075), joint)
		_m2_box(knee, "M2Calf" + side, Vector3(0.11, 0.16, 0.04), Vector3(0, -0.19, 0.07), shell)
		var boot: MeshInstance3D = find_child("Boot" + side, true, false) as MeshInstance3D
		if boot != null:
			_m2_box(boot, "M2BootToe" + side, Vector3(0.13, 0.07, 0.10), Vector3(0, -0.02, -0.15), dark)
			_m2_box(boot, "M2BootSole" + side, Vector3(0.15, 0.035, 0.30), Vector3(0, -0.065, -0.04), rubber)
			_m2_box(boot, "M2BootHeel" + side, Vector3(0.13, 0.06, 0.06), Vector3(0, -0.03, 0.11), dark)
			_m2_cyl(boot, "M2BootCuff" + side, 0.075, 0.075, 0.06, Vector3(0, 0.07, 0), joint)
			_m2_box(boot, "M2BootBand" + side, Vector3(0.15, 0.025, 0.20), Vector3(0, -0.01, -0.04), accent)
	# Layer the new detail like the rest of the rig (the external
	# suit runs on layer 3 only; detail added after _ready's first
	# layer pass would otherwise leak into the first-person view).
	_apply_mesh_layer(self)
	m2_detail_applied = true


func animation_player() -> AnimationPlayer:
	return _anim_player


func play_animation(anim_name: String, force: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if not force and _anim_player.current_animation == anim_name and _anim_player.is_playing():
		return
	# M2 blending: every state change crossfades instead of snapping.
	# Leaving a one-shot (wave/react) gets the longer blend, so the
	# raised arm lowers and the flinch settles into idle/talk/glide
	# instead of jumping mid-pose.
	var blend: float = BLEND_GENERAL
	if _last_animation == "wave" or _last_animation == "react":
		if anim_name == "idle_float" or anim_name == "talk" or anim_name == "glide" or anim_name == "reach_inspect":
			blend = BLEND_FROM_ONESHOT
	_last_blend_seconds = blend
	_last_animation = anim_name
	_anim_player.play(anim_name, blend)


func get_last_blend_seconds() -> float:
	return _last_blend_seconds


func current_animation() -> String:
	if _anim_player == null:
		return ""
	return _anim_player.current_animation


func is_playing() -> bool:
	return _anim_player != null and _anim_player.is_playing()


func get_pivot(pivot_name: String) -> Node3D:
	return find_child(pivot_name, true, false) as Node3D


func set_accent(new_color: Color) -> void:
	accent_color = new_color
	_apply_accent()


func set_patch(new_text: String) -> void:
	patch_text = new_text
	var patch_label: Label3D = find_child("PatchLabel", true, false) as Label3D
	if patch_label != null:
		patch_label.text = patch_text
	var back_label: Label3D = find_child("BackPatchLabel", true, false) as Label3D
	if back_label != null:
		back_label.text = patch_text


func has_animation(anim_name: String) -> bool:
	return _anim_player != null and _anim_player.has_animation(anim_name)
