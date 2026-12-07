extends Node
## Module B: grab / hold / throw / catch / secure / store / push / pull.
## Owned by the player scene (child Node named "GrabSystem"). No hard-coded
## object ids: everything is found through groups ("physics_object",
## "secure_mount", "storage") and method calls (on_grabbed / on_released /
## on_secured / on_stored / on_retrieved), guarded with has_method so a
## plain RigidBody3D in the physics_object group still works.
##
## Controls (see data/controls.json):
##   Hold grab (F / left mouse): grab the nearest loose physics object
##     within 3 m in the interaction ray (cone fallback if the ray hits
##     a wall first). Release grab: gentle release, the object keeps the
##     player's velocity (momentum preserved). While holding, arrow keys
##     rotate the held object around the camera axes.
##   Throw (G / right mouse) while holding: velocity = player velocity +
##     camera forward * throw power (light 5, medium 3.5, heavy 2).
##   Secure (R) while holding near a secure_mount: snap to the mount,
##     freeze, state secured, persisted via a GameState flag.
##   Interact (T) while holding near storage: store the object (hidden,
##     listed in GameState flag "stored_objects"). Interact (T) while
##     not holding and near storage: retrieve the last stored object.
##   Push (H) / pull (J) while aiming at a loose object: a small impulse
##     away from / toward the player. Catch: grabbing a moving loose
##     object damps its velocity (it is frozen at the anchor on grab).
## No teleport on grab: the body is frozen where it is and lerped to the
## grab anchor, with stiffness by mass class (heavy feels heavier).

signal object_grabbed(obj: RigidBody3D)
signal object_released(obj: RigidBody3D)
signal object_secured(obj: RigidBody3D, mount: Node3D)
signal object_stored(obj: RigidBody3D)

const THROW_POWER := {"light": 5.0, "medium": 3.5, "heavy": 2.0}
const HOLD_STIFFNESS := {"light": 18.0, "medium": 12.0, "heavy": 7.0}
const GRAB_RANGE := 3.0

var held_object: RigidBody3D = null

var _player: CharacterBody3D = null
var _camera: Camera3D = null
var _ray: RayCast3D = null
var _anchor: Node3D = null
var _stored: Array[RigidBody3D] = []
var _prev_grab: bool = false
var _prev_throw: bool = false
var _prev_secure: bool = false
var _prev_interact: bool = false
var _prev_push: bool = false
var _prev_pull: bool = false


func _ready() -> void:
    add_to_group("grab_system")
    _player = get_parent() as CharacterBody3D
    if _player != null:
        _camera = _player.get_node_or_null("Camera3D") as Camera3D
        _ray = _player.get_node_or_null("Camera3D/InteractionRay") as RayCast3D
        if _ray == null:
            _ray = _player.get_node_or_null("InteractionRay") as RayCast3D
        _anchor = _player.get_node_or_null("Camera3D/GrabAnchor") as Node3D


func is_holding() -> bool:
    return held_object != null


func get_storage_capacity() -> int:
    # Storage Rack upgrade (Doc 11.5): 10 stored objects instead of 6.
    var gs: Node = get_node_or_null("/root/GameState")
    if gs != null and gs.has_method("has_upgrade") and bool(gs.call("has_upgrade", "storage_rack")):
        return 10
    return 6


func get_stored_count() -> int:
    return _stored.size()


func is_storage_full() -> bool:
    return _stored.size() >= get_storage_capacity()


func get_held_object() -> RigidBody3D:
    return held_object


func get_held_object_id() -> String:
    # M6: the held object's id, for the save system. "" when empty-handed.
    if held_object == null:
        return ""
    var obj_id: Variant = held_object.get("object_id")
    return str(obj_id) if obj_id != null else ""


func get_stored_object_ids() -> Array:
    # M6: stored ids in store order (the same order _persist_stored
    # writes to the GameState flag), for the save system.
    var ids: Array = []
    for obj in _stored:
        var obj_id: Variant = obj.get("object_id")
        if obj_id != null and str(obj_id) != "":
            ids.append(str(obj_id))
    return ids


func restore_held_object(obj: RigidBody3D) -> bool:
    # M6: re-grab an object that was held at save time, after the
    # player transform has been restored. Snaps to the anchor so
    # it does not sit at the stale pre-save anchor position.
    if obj == null or held_object != null:
        return false
    _grab(obj)
    if _anchor != null:
        obj.global_position = _anchor.global_position
    return held_object == obj


func restore_stored_objects(ids: Array) -> int:
    # M6: rebuild the stored list after a Continue. The objects
    # themselves are already hidden/frozen by their persisted
    # stored state; this only makes retrieve_stored() able to
    # hand them back. Ids not found, or not actually stored, are
    # skipped, never invented.
    var restored: int = 0
    for wanted_id in ids:
        var wanted: String = str(wanted_id)
        for node in get_tree().get_nodes_in_group("physics_object"):
            var body: RigidBody3D = node as RigidBody3D
            if body == null:
                continue
            var obj_id: Variant = body.get("object_id")
            if obj_id == null or str(obj_id) != wanted:
                continue
            if _stored.has(body):
                continue
            var state_value: Variant = body.get("state")
            if state_value != null and str(state_value) == "stored":
                _stored.append(body)
                restored += 1
    return restored


func _physics_process(delta: float) -> void:
    var grab_now: bool = _pressed("grab")
    var throw_now: bool = _pressed("throw")
    var secure_now: bool = _pressed("secure")
    var interact_now: bool = _pressed("interact")
    var push_now: bool = _pressed("push_object")
    var pull_now: bool = _pressed("pull_object")

    if held_object != null:
        if throw_now and not _prev_throw:
            release(true)
        elif secure_now and not _prev_secure:
            secure_held()
        elif interact_now and not _prev_interact:
            # G7: the interact press is also the game's general
            # interact key. Never store when the player is aiming at
            # another interactable (NPC, board, console, mission
            # object): that press belongs to the interaction, not to
            # storage. store_held() itself still requires storage
            # proximity and refuses mission-critical objects.
            if not _aimed_is_interactable():
                store_held()
        elif not grab_now and _prev_grab:
            release(false)
        if held_object != null:
            _update_held(delta)
    else:
        if grab_now and not _prev_grab:
            try_grab()
        elif interact_now and not _prev_interact:
            retrieve_stored()
        elif push_now and not _prev_push:
            push_aimed()
        elif pull_now and not _prev_pull:
            pull_aimed()

    _prev_grab = grab_now
    _prev_throw = throw_now
    _prev_secure = secure_now
    _prev_interact = interact_now
    _prev_push = push_now
    _prev_pull = pull_now


func try_grab() -> bool:
    if held_object != null:
        return false
    var candidate: RigidBody3D = _find_grab_candidate()
    if candidate == null:
        return false
    _grab(candidate)
    return true


func release(throw_it: bool) -> void:
    if held_object == null:
        return
    var obj: RigidBody3D = held_object
    held_object = null
    var release_velocity: Vector3 = _player_velocity()
    if throw_it:
        release_velocity += _camera_forward() * _throw_power(obj)
    if obj.has_method("on_released"):
        obj.call("on_released", release_velocity)
    else:
        obj.freeze = false
        obj.linear_velocity = release_velocity
        obj.angular_velocity = Vector3.ZERO
        obj.sleeping = false
    object_released.emit(obj)


func secure_held() -> bool:
    if held_object == null:
        return false
    var mount: Node3D = _nearest_in_group("secure_mount", 2.2, held_object.global_position)
    if mount == null and _ray != null and _ray.is_colliding():
        var collider: Object = _ray.get_collider()
        if collider is Node3D and (collider as Node3D).is_in_group("secure_mount"):
            mount = collider as Node3D
    if mount == null:
        return false
    var obj: RigidBody3D = held_object
    held_object = null
    obj.global_position = mount.global_position + _snap_offset(mount)
    obj.global_transform = Transform3D(mount.global_transform.basis, obj.global_position)
    if obj.has_method("on_secured"):
        obj.call("on_secured", mount)
    else:
        obj.freeze = true
        obj.linear_velocity = Vector3.ZERO
        obj.angular_velocity = Vector3.ZERO
    object_secured.emit(obj, mount)
    return true


func store_held() -> bool:
    if held_object == null:
        return false
    # G7: a mission-critical held object is never silently stored on
    # an interact press. It can only be delivered or dropped by the
    # player (release), never vanished into storage by accident.
    var critical: Variant = held_object.get("mission_critical")
    if critical != null and bool(critical):
        return false
    if held_object.has_meta("mission_critical") and bool(held_object.get_meta("mission_critical")):
        return false
    if is_storage_full():
        return false
    var storage: Node3D = _nearest_in_group("storage", 1.8, _player_position())
    if storage == null and _ray != null and _ray.is_colliding():
        var collider: Object = _ray.get_collider()
        if collider is Node3D and (collider as Node3D).is_in_group("storage"):
            storage = collider as Node3D
    if storage == null:
        return false
    var obj: RigidBody3D = held_object
    held_object = null
    if obj.has_method("on_stored"):
        obj.call("on_stored")
    else:
        obj.freeze = true
        obj.visible = false
    _stored.append(obj)
    _persist_stored()
    object_stored.emit(obj)
    return true


func retrieve_stored() -> bool:
    if _stored.is_empty():
        return false
    var storage: Node3D = _nearest_in_group("storage", 1.8, _player_position())
    if storage == null and _ray != null and _ray.is_colliding():
        var collider: Object = _ray.get_collider()
        if collider is Node3D and (collider as Node3D).is_in_group("storage"):
            storage = collider as Node3D
    if storage == null:
        return false
    var obj: RigidBody3D = _stored.pop_back()
    if obj.has_method("on_retrieved"):
        obj.call("on_retrieved")
    else:
        obj.freeze = false
        obj.visible = true
    _persist_stored()
    _grab(obj)
    return true


func push_aimed() -> bool:
    return _nudge_aimed(1.0)


func pull_aimed() -> bool:
    return _nudge_aimed(-1.0)


func _nudge_aimed(direction_sign: float) -> bool:
    var obj: RigidBody3D = _find_grab_candidate()
    if obj == null:
        return false
    var mass_class: String = _mass_class_of(obj)
    var delta_v: float = 1.5
    match mass_class:
        "light":
            delta_v = 1.5
        "heavy":
            delta_v = 0.6
        _:
            delta_v = 1.0
    obj.sleeping = false
    obj.apply_central_impulse(_camera_forward() * direction_sign * delta_v * obj.mass)
    return true


func _grab(obj: RigidBody3D) -> void:
    # Catch: the body's incoming velocity is discarded (damped) as it
    # is frozen at the anchor; nothing is teleported.
    if obj.has_method("on_grabbed"):
        obj.call("on_grabbed")
    else:
        obj.linear_velocity = Vector3.ZERO
        obj.angular_velocity = Vector3.ZERO
        obj.freeze = true
    obj.freeze = true
    obj.linear_velocity = Vector3.ZERO
    obj.angular_velocity = Vector3.ZERO
    held_object = obj
    object_grabbed.emit(obj)


func _update_held(delta: float) -> void:
    if _anchor == null or held_object == null:
        return
    var target: Vector3 = _anchor.global_position
    var stiffness: float = float(HOLD_STIFFNESS.get(_mass_class_of(held_object), 12.0))
    var alpha: float = 1.0 - exp(-stiffness * delta)
    held_object.global_position = held_object.global_position.lerp(target, alpha)
    held_object.linear_velocity = Vector3.ZERO
    held_object.angular_velocity = Vector3.ZERO
    _rotate_held(delta)


func _rotate_held(delta: float) -> void:
    var yaw_amount: float = _axis("held_rotate_left", "held_rotate_right")
    var pitch_amount: float = _axis("held_rotate_down", "held_rotate_up")
    if yaw_amount == 0.0 and pitch_amount == 0.0:
        return
    if _camera == null:
        return
    var speed: float = 1.6 * delta
    var basis: Basis = held_object.global_transform.basis
    var up_axis: Vector3 = _camera.global_transform.basis.y.normalized()
    var right_axis: Vector3 = _camera.global_transform.basis.x.normalized()
    basis = Basis(right_axis, pitch_amount * speed) * Basis(up_axis, yaw_amount * speed) * basis
    held_object.global_transform = Transform3D(basis, held_object.global_position)


func _find_grab_candidate() -> RigidBody3D:
    if _ray != null:
        _ray.force_raycast_update()
        if _ray.is_colliding():
            var collider: Object = _ray.get_collider()
            if collider is RigidBody3D and (collider as RigidBody3D).is_in_group("physics_object"):
                if _is_grabbable(collider as RigidBody3D):
                    return collider as RigidBody3D
    # Cone fallback: nearest loose physics object within range and in
    # front of the camera. The ray alone would miss an object the ray
    # grazes past, or one behind a thin rail the ray stops on.
    if _camera == null:
        return null
    var forward: Vector3 = _camera_forward()
    var origin: Vector3 = _camera.global_position
    var best: RigidBody3D = null
    var best_dist: float = GRAB_RANGE
    for node in get_tree().get_nodes_in_group("physics_object"):
        var body: RigidBody3D = node as RigidBody3D
        if body == null or not _is_grabbable(body):
            continue
        var to_body: Vector3 = body.global_position - origin
        var dist: float = to_body.length()
        if dist > best_dist:
            continue
        if dist > 0.01 and forward.dot(to_body.normalized()) < 0.5:
            continue
        best = body
        best_dist = dist
    return best


func _is_grabbable(body: RigidBody3D) -> bool:
    if body == held_object:
        return false
    if body.has_method("get"):
        var state_value: Variant = body.get("state")
        if state_value != null:
            return str(state_value) == "loose" or str(state_value) == "damaged"
    if body.has_meta("oz_state"):
        var meta_state: String = str(body.get_meta("oz_state"))
        return meta_state == "loose" or meta_state == "damaged"
    return true


func _nearest_in_group(group: String, max_dist: float, from_pos: Vector3) -> Node3D:
    var best: Node3D = null
    var best_dist: float = max_dist
    for node in get_tree().get_nodes_in_group(group):
        var target: Node3D = node as Node3D
        if target == null:
            continue
        var dist: float = target.global_position.distance_to(from_pos)
        if dist <= best_dist:
            best = target
            best_dist = dist
    return best


func _snap_offset(mount: Node3D) -> Vector3:
    if mount.has_meta("snap_offset"):
        var offset: Variant = mount.get_meta("snap_offset")
        if offset is Vector3:
            return mount.global_transform.basis * (offset as Vector3)
    return Vector3.ZERO


func _persist_stored() -> void:
    var gs: Node = get_node_or_null("/root/GameState")
    if gs == null or not gs.has_method("set_flag"):
        return
    var ids: Array = []
    for obj in _stored:
        var obj_id: Variant = obj.get("object_id")
        if obj_id != null and str(obj_id) != "":
            ids.append(str(obj_id))
    gs.call("set_flag", "stored_objects", ids)


func _mass_class_of(obj: RigidBody3D) -> String:
    var value: Variant = obj.get("mass_class")
    if value != null and str(value) != "":
        return str(value)
    if obj.has_meta("mass_class"):
        return str(obj.get_meta("mass_class"))
    return "medium"


func _throw_power(obj: RigidBody3D) -> float:
    return float(THROW_POWER.get(_mass_class_of(obj), 3.5))


func _player_velocity() -> Vector3:
    if _player != null:
        return _player.velocity
    return Vector3.ZERO


func _player_position() -> Vector3:
    if _player != null:
        return _player.global_position
    var parent3d: Node3D = get_parent() as Node3D
    if parent3d != null:
        return parent3d.global_position
    return Vector3.ZERO


func _camera_forward() -> Vector3:
    if _camera != null:
        return -_camera.global_transform.basis.z.normalized()
    if _player != null:
        return -_player.global_transform.basis.z.normalized()
    var parent3d: Node3D = get_parent() as Node3D
    if parent3d != null:
        return -parent3d.global_transform.basis.z.normalized()
    return Vector3.FORWARD


func _aimed_is_interactable() -> bool:
    # The interact key is shared with the game's interact dispatch
    # (main._handle_interact_press). If the aim ray is on an NPC,
    # switch, board, console, mission object, log or other
    # interactable, the press belongs to that interaction and must
    # not also store the held object.
    if _ray == null:
        return false
    _ray.force_raycast_update()
    if not _ray.is_colliding():
        return false
    var collider: Object = _ray.get_collider()
    if not (collider is Node):
        return false
    var current: Node = collider as Node
    while current != null:
        if current.is_in_group("npc") or current.is_in_group("switch") or current.is_in_group("mission_object") or current.is_in_group("interactable"):
            return true
        for key in ["board", "console_id", "log_id", "activity"]:
            if current.has_meta(key):
                return true
        current = current.get_parent()
    return false


func _pressed(action: String) -> bool:
    return InputMap.has_action(action) and Input.is_action_pressed(action)


func _axis(negative_action: String, positive_action: String) -> float:
    if not InputMap.has_action(negative_action) or not InputMap.has_action(positive_action):
        return 0.0
    return Input.get_axis(negative_action, positive_action)
