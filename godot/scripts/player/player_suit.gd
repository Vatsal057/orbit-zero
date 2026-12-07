extends Node3D
## First-person suit arms (viewmodel).
##
## Children of the player camera, on visual layer 2 only, so external
## cameras (which exclude layer 2) never see them and the full external
## suit in main.gd is what shows there. The arms are PARKED out of
## frame when the player is idle and empty-handed (Cycle 3, V16): they
## swing down and back, then hide entirely, so a forward view shows
## the cabin and the window, not white capsules. They reach toward
## the grab anchor while an object is held, then park again when it
## is released. They never cover the centre of the view or the HUD.

@export var accent_color: Color = Color(0.6, 0.62, 0.65)

var _shoulder_l: Node3D = null
var _elbow_l: Node3D = null
var _shoulder_r: Node3D = null
var _elbow_r: Node3D = null
var _reach: float = 0.0
var _time: float = 0.0
var _accent_material: StandardMaterial3D = null
var _base_pos_l: Vector3 = Vector3.ZERO
var _base_pos_r: Vector3 = Vector3.ZERO

# Parked pose: swung down and back, lower and wider than rest, out
# of the forward frustum. Reached pose: up toward the grab anchor.
const PARK_L: Vector3 = Vector3(-0.95, 0.0, -0.5)
const REACH_L: Vector3 = Vector3(0.95, 0.0, -0.12)
const PARK_ELBOW_L: float = 0.15
const REACH_ELBOW_L: float = 0.55
const PARK_R: Vector3 = Vector3(-0.95, 0.0, 0.5)
const REACH_R: Vector3 = Vector3(0.95, 0.0, 0.12)
const PARK_ELBOW_R: float = 0.15
const REACH_ELBOW_R: float = 0.55
const PARK_OFFSET_L: Vector3 = Vector3(-0.06, -0.14, 0.15)
const PARK_OFFSET_R: Vector3 = Vector3(0.06, -0.14, 0.15)


func _ready() -> void:
	_shoulder_l = get_node_or_null("ShoulderL") as Node3D
	_elbow_l = get_node_or_null("ShoulderL/ElbowL") as Node3D
	_shoulder_r = get_node_or_null("ShoulderR") as Node3D
	_elbow_r = get_node_or_null("ShoulderR/ElbowR") as Node3D
	if _shoulder_l != null:
		_base_pos_l = _shoulder_l.position
	if _shoulder_r != null:
		_base_pos_r = _shoulder_r.position
	_apply_layer(self)
	_apply_accent()


func _apply_layer(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = 2
	for child in node.get_children():
		_apply_layer(child)


func _apply_accent() -> void:
	_accent_material = StandardMaterial3D.new()
	_accent_material.albedo_color = accent_color
	_accent_material.metallic = 0.3
	_accent_material.roughness = 0.6
	for node_name in ["ForearmAccentL", "ForearmAccentR"]:
		var mesh_node: MeshInstance3D = find_child(node_name, true, false) as MeshInstance3D
		if mesh_node != null:
			mesh_node.set_surface_override_material(0, _accent_material)


func set_accent(new_color: Color) -> void:
	accent_color = new_color
	_apply_accent()


func _holding() -> bool:
	var player: Node = owner as Node
	if player == null:
		return false
	var grab: Node = player.get_node_or_null("GrabSystem")
	if grab != null and grab.has_method("is_holding"):
		return bool(grab.call("is_holding"))
	return false


func _process(delta: float) -> void:
	_time += delta
	var want: float = 1.0 if _holding() else 0.0
	_reach = move_toward(_reach, want, delta * 5.0)
	# Parked when idle: hide once fully parked, show while moving.
	visible = _reach > 0.02
	var sway: float = sin(_time * 1.2) * 0.03 * _reach
	if _shoulder_l != null:
		_shoulder_l.rotation = PARK_L.lerp(REACH_L, _reach) + Vector3(sway, 0, 0)
		_shoulder_l.position = _base_pos_l + PARK_OFFSET_L * (1.0 - _reach)
	if _elbow_l != null:
		_elbow_l.rotation.x = lerpf(PARK_ELBOW_L, REACH_ELBOW_L, _reach)
	if _shoulder_r != null:
		_shoulder_r.rotation = PARK_R.lerp(REACH_R, _reach) + Vector3(-sway, 0, 0)
		_shoulder_r.position = _base_pos_r + PARK_OFFSET_R * (1.0 - _reach)
	if _elbow_r != null:
		_elbow_r.rotation.x = lerpf(PARK_ELBOW_R, REACH_ELBOW_R, _reach)
