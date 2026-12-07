extends Node
## Module B: spawns every initial shuttle object from
## res://data/physics_objects.json (CONTRACTS.md schema, plus the
## "spawn_as_static", "groups" and "material" fields Module B needs).
## Rigid entries become RigidBody3D with physics_object.gd (gravity_scale
## 0, Jolt continuous CD, sleep on); static entries become StaticBody3D
## in the listed groups, except the handrail, which is an Area3D in group
## "handrail" so the player can traverse along it without colliding with
## it. Meshes are simple built meshes (BoxMesh / CylinderMesh / SphereMesh)
## with OZMaterials (Module A); if a named OZMaterials func is missing,
## a StandardMaterial3D with roughness 0.6-0.9 is used instead.
## The storage locker is static and is never spawned as a rigid body.
## spawn_all(parent) returns every spawned node, rigid and static.

const PhysicsObjectScript := preload("res://scripts/physics/physics_object.gd")
const MaterialsScript := preload("res://scripts/materials/materials.gd")
const DATA_PATH := "res://data/physics_objects.json"

const FALLBACK_MATERIALS := ["plastic_dark", "plastic_light", "metal_dark",
    "metal_light", "metal_floor", "fabric", "rubber", "screen_off",
    "label_material", "glass", "hull_worn"]


func spawn_all(parent: Node) -> Array:
    var spawned: Array = []
    for entry in load_entries():
        var node: Node3D = spawn_entry(entry, parent)
        if node != null:
            spawned.append(node)
    return spawned


func load_entries() -> Array:
    if not FileAccess.file_exists(DATA_PATH):
        push_warning("object_spawner: missing %s" % DATA_PATH)
        return []
    var text: String = FileAccess.get_file_as_string(DATA_PATH)
    var parsed: Variant = JSON.parse_string(text)
    if parsed is Array:
        return parsed as Array
    push_warning("object_spawner: %s did not parse to an Array" % DATA_PATH)
    return []


func spawn_entry(entry: Dictionary, parent: Node) -> Node3D:
    if bool(entry.get("spawn_as_static", false)):
        return _spawn_static(entry, parent)
    return _spawn_rigid(entry, parent)


func _spawn_rigid(entry: Dictionary, parent: Node) -> RigidBody3D:
    var body: RigidBody3D = PhysicsObjectScript.new()
    body.name = str(entry.get("id", "physics_object"))
    body.set_meta("oz_mass_set", true)
    body.object_id = str(entry.get("id", ""))
    body.mass_class = str(entry.get("mass_class", "medium"))
    body.mission_critical = bool(entry.get("mission_critical", false))
    body.recoverable = bool(entry.get("recoverable", true))
    body.mass = float(entry.get("mass", 2.0))
    body.gravity_scale = 0.0
    body.add_to_group("physics_object")
    if body.mission_critical:
        body.add_to_group("mission_object")
    _add_mesh_and_shape(body, entry)
    parent.add_child(body)
    body.global_position = _vec3(entry.get("spawn_pos", [0, 1.5, 0]))
    body.rotation_degrees = _vec3(entry.get("spawn_rot", [0, 0, 0]))
    # A persisted secured/stored state (applied in physics_object._ready)
    # wins over the JSON default, so a saved game is not undone on spawn.
    var persisted: String = _persisted_state(body.object_id)
    if persisted == "":
        body.set_state(str(entry.get("state", "loose")))
    # The mission-critical camera starts loose and drifting slowly
    # ("A Loose End"): a small initial velocity, no teleport, no impulse.
    if body.object_id == "camera_drifting" and persisted == "":
        body.linear_velocity = Vector3(0.12, 0.03, -0.06)
        body.sleeping = false
    return body


func _persisted_state(object_id: String) -> String:
    if object_id == "":
        return ""
    var gs: Node = get_node_or_null("/root/GameState")
    if gs != null and gs.has_method("get_flag"):
        return str(gs.call("get_flag", "physics_%s_state" % object_id, ""))
    return ""


func _spawn_static(entry: Dictionary, parent: Node) -> Node3D:
    var id: String = str(entry.get("id", "static"))
    if id == "handrail":
        var area := Area3D.new()
        area.name = id
        area.collision_layer = 8
        area.collision_mask = 0
        area.add_to_group("handrail")
        area.add_to_group("interactable")
        area.set_meta("rail_axis", Vector3(1.0, 0.0, 0.0))
        _add_mesh_and_shape(area, entry)
        parent.add_child(area)
        area.global_position = _vec3(entry.get("spawn_pos", [0, 1.5, 0]))
        area.rotation_degrees = _vec3(entry.get("spawn_rot", [0, 0, 0]))
        return area
    var body := StaticBody3D.new()
    body.name = id
    body.collision_layer = 1
    body.collision_mask = 7
    for group in entry.get("groups", ["interactable"]):
        body.add_to_group(str(group))
    body.set_meta("oz_static_kind", id)
    _add_mesh_and_shape(body, entry)
    parent.add_child(body)
    body.global_position = _vec3(entry.get("spawn_pos", [0, 1.5, 0]))
    body.rotation_degrees = _vec3(entry.get("spawn_rot", [0, 0, 0]))
    return body


func _add_mesh_and_shape(root: Node3D, entry: Dictionary) -> void:
    var size: Vector3 = _vec3(entry.get("size", [0.3, 0.3, 0.3]))
    var mesh_instance := MeshInstance3D.new()
    mesh_instance.name = "Mesh"
    mesh_instance.mesh = _make_mesh(str(entry.get("mesh", "box")), size)
    mesh_instance.material_override = _make_material(str(entry.get("material", "plastic_dark")))
    root.add_child(mesh_instance)
    var shape_node := CollisionShape3D.new()
    shape_node.name = "CollisionShape3D"
    shape_node.shape = _make_shape(str(entry.get("mesh", "box")), size)
    # Cylinder meshes point along +Y; a handrail mesh is rotated to lie
    # along X by its spawn rotation, so rotate its shape the same way.
    if str(entry.get("mesh", "box")) == "cylinder" and str(entry.get("id", "")) == "handrail":
        shape_node.rotation_degrees = Vector3(0.0, 0.0, 90.0)
        mesh_instance.rotation_degrees = Vector3(0.0, 0.0, 90.0)
    root.add_child(shape_node)


func _make_mesh(kind: String, size: Vector3) -> Mesh:
    match kind:
        "cylinder", "bottle":
            var cylinder := CylinderMesh.new()
            cylinder.top_radius = size.x * 0.5
            cylinder.bottom_radius = size.x * 0.5
            cylinder.height = size.y
            return cylinder
        "sphere":
            var sphere := SphereMesh.new()
            sphere.radius = size.x * 0.5
            sphere.height = size.y
            return sphere
        "case", "box", "tool":
            var box := BoxMesh.new()
            box.size = size
            return box
        _:
            var fallback := BoxMesh.new()
            fallback.size = size
            return fallback


func _make_shape(kind: String, size: Vector3) -> Shape3D:
    match kind:
        "cylinder", "bottle":
            var cylinder := CylinderShape3D.new()
            cylinder.radius = size.x * 0.5
            cylinder.height = size.y
            return cylinder
        "sphere":
            var sphere := SphereShape3D.new()
            sphere.radius = size.x * 0.5
            return sphere
        _:
            var box := BoxShape3D.new()
            box.size = size
            return box


func _make_material(material_name: String) -> Material:
    if FALLBACK_MATERIALS.has(material_name):
        var callable := Callable(MaterialsScript, material_name)
        if callable.is_valid():
            var result: Variant = callable.call()
            if result is Material:
                return result as Material
    var fallback := StandardMaterial3D.new()
    fallback.albedo_color = Color(0.55, 0.58, 0.60, 1.0)
    fallback.roughness = 0.7
    fallback.metallic = 0.2
    return fallback


func _vec3(value: Variant) -> Vector3:
    if value is Array and (value as Array).size() >= 3:
        var arr: Array = value as Array
        return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
    return Vector3.ZERO

func respawn_mission_objects(_mission_id: String) -> void:
    # Fail-forward: mission-critical loose objects return to their JSON
    # spawn transforms, unfrozen, in the loose state. Called by
    # MissionManager.restart_at_checkpoint() via the object_spawner group.
    var entries: Dictionary = {}
    for entry in load_entries():
        entries[str(entry.get("id", ""))] = entry
    for child in get_parent().get_children():
        if child is RigidBody3D and bool(child.get("mission_critical")):
            var object_id: String = str(child.get("object_id"))
            var entry: Dictionary = entries.get(object_id, {})
            if entry.is_empty():
                continue
            child.freeze = false
            child.sleeping = false
            child.global_position = _vec3(entry.get("spawn_pos", [0, 1.5, 0]))
            child.rotation_degrees = _vec3(entry.get("spawn_rot", [0, 0, 0]))
            child.linear_velocity = Vector3.ZERO
            child.angular_velocity = Vector3.ZERO
            if child.has_method("set_state"):
                child.call("set_state", "loose")
