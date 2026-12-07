extends Node3D
## Module B: reusable tether component for EVA use (Module C owns the EVA
## controller; this node is standalone and testable on its own).
## A line is drawn between two Node3Ds. tension = current length /
## max_length. Warnings are edge-triggered signals: tension_warning when
## tension first reaches warn_threshold, overextended when the length
## first exceeds max_length. Both reset when tension falls back below
## warn_threshold - 0.05, so a slack-then-taut cycle warns again.

signal tension_warning(tension: float)
signal overextended(tension: float)

@export var endpoint_a_path: NodePath = NodePath()
@export var endpoint_b_path: NodePath = NodePath()
@export var max_length: float = 10.0
@export var warn_threshold: float = 0.8

var endpoint_a: Node3D = null
var endpoint_b: Node3D = null

var _line: MeshInstance3D = null
var _mesh: ImmediateMesh = null
var _material: StandardMaterial3D = null
var _warned: bool = false
var _over_warned: bool = false


func _ready() -> void:
    _mesh = ImmediateMesh.new()
    _line = MeshInstance3D.new()
    _line.name = "TetherLine"
    _line.mesh = _mesh
    _line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _material = StandardMaterial3D.new()
    _material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _material.albedo_color = Color(0.85, 0.85, 0.85, 1.0)
    _line.material_override = _material
    add_child(_line)
    if endpoint_a_path != NodePath():
        endpoint_a = get_node_or_null(endpoint_a_path) as Node3D
    if endpoint_b_path != NodePath():
        endpoint_b = get_node_or_null(endpoint_b_path) as Node3D


func set_endpoints(a: Node3D, b: Node3D) -> void:
    endpoint_a = a
    endpoint_b = b
    _warned = false
    _over_warned = false


func get_length() -> float:
    if endpoint_a == null or endpoint_b == null:
        return 0.0
    return endpoint_a.global_position.distance_to(endpoint_b.global_position)


func get_tension() -> float:
    if max_length <= 0.0:
        return 0.0
    return get_length() / max_length


func is_taut() -> bool:
    return get_tension() >= 0.95


func is_overextended() -> bool:
    return get_length() > max_length


func _process(_delta: float) -> void:
    _update_line()
    _update_warnings()


func _update_line() -> void:
    _mesh.clear_surfaces()
    if endpoint_a == null or endpoint_b == null:
        return
    var a_local: Vector3 = to_local(endpoint_a.global_position)
    var b_local: Vector3 = to_local(endpoint_b.global_position)
    _mesh.surface_begin(Mesh.PRIMITIVE_LINES)
    _mesh.surface_add_vertex(a_local)
    _mesh.surface_add_vertex(b_local)
    _mesh.surface_end()
    var tension: float = get_tension()
    if tension > 1.0:
        _material.albedo_color = Color(0.9, 0.25, 0.2, 1.0)
    elif tension >= warn_threshold:
        _material.albedo_color = Color(0.95, 0.7, 0.2, 1.0)
    else:
        _material.albedo_color = Color(0.85, 0.85, 0.85, 1.0)


func _update_warnings() -> void:
    var tension: float = get_tension()
    if endpoint_a == null or endpoint_b == null:
        return
    if tension < warn_threshold - 0.05:
        _warned = false
        _over_warned = false
        return
    if tension >= 1.0 and not _over_warned:
        _over_warned = true
        overextended.emit(tension)
    if tension >= warn_threshold and not _warned:
        _warned = true
        tension_warning.emit(tension)
