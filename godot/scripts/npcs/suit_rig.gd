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


func _ready() -> void:
	_apply_mesh_layer(self)
	_apply_accent()
	_apply_m1_detail()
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
	for node_name in ["AccentStripe", "AccentPatch", "BackpackStripe", "HelmetStripe", "ArmStripeL", "ArmStripeR"]:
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



func animation_player() -> AnimationPlayer:
	return _anim_player


func play_animation(anim_name: String, force: bool = false) -> void:
	if _anim_player == null or not _anim_player.has_animation(anim_name):
		return
	if not force and _anim_player.current_animation == anim_name and _anim_player.is_playing():
		return
	_anim_player.play(anim_name)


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
