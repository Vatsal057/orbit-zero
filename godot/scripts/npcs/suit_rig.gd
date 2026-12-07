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
	for node_name in ["AccentStripe", "AccentPatch", "ChestPack", "BackpackStripe", "HelmetStripe", "ArmStripeL", "ArmStripeR"]:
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
