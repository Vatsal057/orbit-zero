extends Node3D
## First-person legs and boots.
##
## Children of the player body (not the camera), on visual layer 2
## only, so they are invisible to external cameras. From the eye
## position they sit below the normal forward frustum and come into
## view when the player looks down, as boots and lower legs should.
## Cycle 3 (V16): the legs stay hidden until the player actually
## looks down (camera pitch past ~20 degrees), so a level forward
## view never shows stray boots. Knees bend a little more while the
## player is drifting fast.

var _knee_l: Node3D = null
var _knee_r: Node3D = null
var _hip_l: Node3D = null
var _hip_r: Node3D = null
var _camera: Camera3D = null
var _legs_visible: bool = false


func _ready() -> void:
	_hip_l = get_node_or_null("HipL") as Node3D
	_knee_l = get_node_or_null("HipL/KneeL") as Node3D
	_hip_r = get_node_or_null("HipR") as Node3D
	_knee_r = get_node_or_null("HipR/KneeR") as Node3D
	var player: Node = owner as Node
	if player != null:
		_camera = player.get_node_or_null("Camera3D") as Camera3D
	_apply_layer(self)
	_update_visibility(true)


func _looking_down() -> bool:
	if _camera == null:
		return false
	# Camera rotation.x positive pitches the view downward.
	return _camera.rotation.x > 0.30


func _update_visibility(force: bool = false) -> void:
	var want: bool = _looking_down()
	if force:
		_legs_visible = want
	elif want and not _legs_visible:
		_legs_visible = true
	elif not want and _legs_visible and _camera != null and _camera.rotation.x < 0.18:
		_legs_visible = false
	visible = _legs_visible


func _apply_layer(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).layers = 2
	for child in node.get_children():
		_apply_layer(child)


func _process(delta: float) -> void:
	_update_visibility()
	var speed: float = 0.0
	var player: Node = owner as Node
	if player != null and player.get("velocity") != null:
		speed = (player.get("velocity") as Vector3).length()
	var bend: float = clampf(0.15 + speed * 0.04, 0.15, 0.4)
	if _knee_l != null:
		_knee_l.rotation.x = lerpf(_knee_l.rotation.x, bend, minf(delta * 6.0, 1.0))
	if _knee_r != null:
		_knee_r.rotation.x = lerpf(_knee_r.rotation.x, bend * 0.9, minf(delta * 6.0, 1.0))
