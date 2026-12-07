extends CharacterBody3D
## Module B: first-person 6DoF player controller for zero gravity.
##
## Translation and rotation are INDEPENDENT: turning (yaw/pitch/roll) never
## changes the velocity vector. There is no gravity. Velocity is a manual
## Vector3 (the CharacterBody3D `velocity` property) integrated with
## move_and_collide() in substeps, so the body cannot tunnel through thin
## walls at the 6 m/s cap: no single substep moves more than 0.12 m.
## move_and_slide() is deliberately NOT used: it re-derives motion from the
## frame delta and would fight the substepping; move_and_collide() with an
## explicit slide on the collision normal gives the same wall sliding with
## deterministic substeps.
##
## Modes:
##   free drift    - thrust, then velocity persists (only a slight damping).
##   push-off      - Space (move_up) on its rising edge while braced or while
##                   the interaction ray is within 1.2 m of a wall: an impulse
##                   along the wall normal, away from the surface.
##   handrail      - while holding grab near / aiming at a group "handrail"
##                   Area3D and holding nothing: forward/back input pulls the
##                   player along the rail axis, lateral drift is damped.
##   braced        - set_braced(true) zeroes velocity and blocks thrust while
##                   an interactable is in use; push-off clears the brace.
##   thruster      - normal W/S/A/D/Space/Ctrl translation in local axes.
##   auto-brake    - when on (default) and no thrust input, velocity damps
##                   toward zero. Toggle with B (toggle_auto_brake).
## Mouse: motion = look (yaw on body, pitch on camera, clamped +-85 deg),
## wheel = thrust adjustment. Q/E roll. Settings (sensitivity, thrust_accel,
## auto_brake, reduced_motion) are read from GameState when present, with
## safe defaults when it is absent (e.g. in a standalone test scene).

signal pushed_off(normal: Vector3)

const InputSetupScript := preload("res://scripts/core/input_setup.gd")

@export var thrust_accel: float = 6.0
@export var rotation_speed: float = 1.8
@export var mouse_sensitivity: float = 0.0025
@export var auto_brake: bool = true
@export var reduced_motion: bool = false
@export var max_speed: float = 6.0
@export var push_off_impulse: float = 3.0
@export var brake_strength: float = 8.0
@export var auto_brake_strength: float = 3.0
@export var handrail_pull_accel: float = 4.0
@export var handrail_max_speed: float = 2.5
## Seconds after a push-off during which auto-brake stays off, so a
## push-off actually carries the player across the cabin instead of
## being damped out within 1.5 m. Brake or any thrust input ends the
## grace early; the player can always stop on purpose.
@export var push_off_grace_seconds: float = 2.0

var is_braced: bool = false
var grab_system: Node = null
var seated_mode: bool = false
var stabilisation: bool = false

var camera: Camera3D = null
var interaction_ray: RayCast3D = null
var grab_anchor: Node3D = null

var _pitch: float = 0.0
var _shake: float = 0.0
var _prev_move_up: bool = false
var _prev_toggle_brake: bool = false
var _handrail: Node3D = null
var _handrail_axis: Vector3 = Vector3.RIGHT
var _handrail_closest: Vector3 = Vector3.ZERO
var _wall_normal: Vector3 = Vector3.ZERO
var _wall_distance: float = 999.0
var _push_off_grace: float = 0.0
var _pushed_off_this_frame: bool = false
var _last_collision_normal: Vector3 = Vector3.ZERO
var _collision_fresh: float = 0.0


func _ready() -> void:
    add_to_group("player")
    InputSetupScript.ensure_actions()
    collision_layer = 2
    collision_mask = 5
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    floor_snap_length = 0.0
    floor_constant_speed = false
    _find_children()
    _read_settings()
    var gs: Node = get_node_or_null("/root/GameState")
    if gs != null:
        var saved_bindings: Variant = gs.get("key_bindings")
        if saved_bindings is Dictionary and not (saved_bindings as Dictionary).is_empty():
            InputSetupScript.apply_custom_bindings(saved_bindings)


func _find_children() -> void:
    camera = get_node_or_null("Camera3D") as Camera3D
    if camera == null:
        camera = Camera3D.new()
        camera.name = "Camera3D"
        add_child(camera)
    # Layers 1 (world) + 2 (first-person suit). Layer 3, the full
    # external suit, is excluded here and seen by external cameras.
    camera.cull_mask = 3
    interaction_ray = get_node_or_null("Camera3D/InteractionRay") as RayCast3D
    if interaction_ray == null:
        interaction_ray = get_node_or_null("InteractionRay") as RayCast3D
    if interaction_ray == null:
        interaction_ray = RayCast3D.new()
        interaction_ray.name = "InteractionRay"
        camera.add_child(interaction_ray)
    interaction_ray.target_position = Vector3(0.0, 0.0, -3.0)
    interaction_ray.collision_mask = 13
    interaction_ray.collide_with_areas = true
    interaction_ray.collide_with_bodies = true
    interaction_ray.enabled = true
    grab_anchor = get_node_or_null("Camera3D/GrabAnchor") as Node3D
    if grab_anchor == null:
        grab_anchor = Node3D.new()
        grab_anchor.name = "GrabAnchor"
        grab_anchor.position = Vector3(0.0, -0.12, -0.7)
        camera.add_child(grab_anchor)
    grab_system = get_node_or_null("GrabSystem")


func _read_settings() -> void:
    var gs: Node = get_node_or_null("/root/GameState")
    if gs == null:
        return
    # GameState (Module D) keeps settings as typed vars; older saves may
    # only have them as flags. Prefer the typed vars, fall back to flags.
    var sens: Variant = gs.get("sensitivity")
    if sens == null and gs.has_method("get_flag"):
        sens = gs.call("get_flag", "sensitivity", 1.0)
    if sens != null:
        mouse_sensitivity = 0.0025 * clampf(float(sens), 0.2, 2.5)
    var thrust: Variant = gs.get("thrust_accel")
    if thrust == null and gs.has_method("get_flag"):
        thrust = gs.call("get_flag", "thrust_accel", thrust_accel)
    if thrust != null:
        thrust_accel = clampf(float(thrust), 1.0, 12.0)
    var brake: Variant = gs.get("auto_brake")
    if brake == null and gs.has_method("get_flag"):
        brake = gs.call("get_flag", "auto_brake", true)
    if brake != null:
        auto_brake = bool(brake)
    var reduced: Variant = gs.get("reduced_motion")
    if reduced == null and gs.has_method("get_flag"):
        reduced = gs.call("get_flag", "reduced_motion", false)
    if reduced != null:
        reduced_motion = bool(reduced)
    var rot_speed: Variant = gs.get("rotation_speed")
    if rot_speed != null:
        rotation_speed = clampf(float(rot_speed), 0.5, 2.5)
    var seated: Variant = gs.get("seated_mode")
    if seated != null:
        seated_mode = bool(seated)
    var stab: Variant = gs.get("stabilisation")
    if stab != null:
        stabilisation = bool(stab)
    _apply_seated_offset()


func _apply_seated_offset() -> void:
    # Seated mode (Doc 13.3): lower the eye height; standing is default.
    if camera != null:
        camera.position = Vector3(0.0, -0.35, 0.0) if seated_mode else Vector3.ZERO


func _apply_live_settings(delta: float) -> void:
    var gs: Node = get_node_or_null("/root/GameState")
    if gs == null:
        return
    var rot_speed: Variant = gs.get("rotation_speed")
    if rot_speed != null:
        rotation_speed = clampf(float(rot_speed), 0.5, 2.5)
    var seated: Variant = gs.get("seated_mode")
    if seated != null and bool(seated) != seated_mode:
        seated_mode = bool(seated)
        _apply_seated_offset()
    var stab: Variant = gs.get("stabilisation")
    if stab != null:
        stabilisation = bool(stab)
    # Orientation stabilisation (Doc 13.3): with no roll input, ease the
    # body basis back to upright (yaw only), so drift never leaves the
    # player rolled over.
    if stabilisation and _axis("roll_left", "roll_right") == 0.0:
        var target: Basis = Basis.from_euler(Vector3(0.0, rotation.y, 0.0))
        global_transform = Transform3D(global_transform.basis.slerp(target, 1.0 - exp(-3.0 * delta)).orthonormalized(), global_transform.origin)


func apply_impulse(impulse: Vector3) -> void:
    velocity += impulse
    _cap_speed()


func stop_all() -> void:
    velocity = Vector3.ZERO


func set_braced(braced: bool) -> void:
    is_braced = braced
    if braced:
        velocity = Vector3.ZERO


func apply_mouse_look(relative: Vector2) -> void:
    rotate_y(-relative.x * mouse_sensitivity)
    _pitch = clampf(_pitch - relative.y * mouse_sensitivity, deg_to_rad(-85.0), deg_to_rad(85.0))
    if camera != null:
        camera.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        var motion: InputEventMouseMotion = event as InputEventMouseMotion
        apply_mouse_look(motion.relative)
    elif event is InputEventMouseButton:
        var button: InputEventMouseButton = event as InputEventMouseButton
        if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
            thrust_accel = clampf(thrust_accel + 0.5, 1.0, 12.0)
        elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            thrust_accel = clampf(thrust_accel - 0.5, 1.0, 12.0)


func _physics_process(delta: float) -> void:
    _collision_fresh = maxf(0.0, _collision_fresh - delta)
    _pushed_off_this_frame = false
    _update_wall_info()
    _update_handrail()
    _handle_toggle_brake()
    _apply_live_settings(delta)

    var move_up_now: bool = _pressed("move_up")
    if move_up_now and not _prev_move_up:
        # Push-off also fires just after bumping a surface: the aim
        # ray can graze past a wall the body just hit, and the moment
        # a player wants push-off is right after that bump.
        if is_braced or _wall_distance <= 1.2 or _collision_fresh > 0.0:
            _do_push_off()
    _prev_move_up = move_up_now

    var roll_input: float = _axis("roll_left", "roll_right")
    if roll_input != 0.0:
        rotate_object_local(Vector3.FORWARD, -roll_input * rotation_speed * delta)
    if camera != null and not reduced_motion:
        var lean_target: float = -roll_input * 0.04
        camera.rotation.z = lerpf(camera.rotation.z, lean_target, 1.0 - exp(-8.0 * delta))
    elif camera != null:
        camera.rotation.z = 0.0

    if is_braced:
        # Braced interaction: stay put. Push-off (above) already cleared
        # the brace, so reaching here means still braced: no thrust.
        velocity = Vector3.ZERO
        _move_with_substeps(delta)
        _update_shake(delta)
        return

    var in_handrail: bool = _in_handrail_mode()
    if in_handrail:
        _handrail_physics(delta)
    else:
        _thrust_physics(delta)

    _cap_speed()
    _move_with_substeps(delta)
    _update_shake(delta)


func _thrust_physics(delta: float) -> void:
    var ix: float = _axis("move_left", "move_right")
    var iy: float = _axis("move_down", "move_up")
    var iz: float = _axis("move_forward", "move_back")
    var local_dir := Vector3(ix, iy, iz)
    var has_input: bool = local_dir.length() > 0.01
    if _pushed_off_this_frame:
        # The Space press that pushed off must not also count as
        # thrust this frame: it would add upward thrust on top of
        # the impulse and cancel the push-off grace at once.
        has_input = false
    if has_input:
        _push_off_grace = 0.0
        var world_dir: Vector3 = (global_transform.basis * local_dir).normalized()
        var accel_mult: float = 1.0
        var gs: Node = get_node_or_null("/root/GameState")
        if gs != null and gs.has_method("has_buff"):
            if bool(gs.call("has_buff", "fed")) or bool(gs.call("has_buff", "warmed_up")):
                accel_mult = 1.1
        velocity += world_dir * thrust_accel * accel_mult * delta
    elif _pressed("brake"):
        _push_off_grace = 0.0
        velocity = velocity.move_toward(Vector3.ZERO, brake_strength * delta)
    elif auto_brake and _push_off_grace > 0.0:
        # Push-off grace: drift freely for a short while after a
        # push-off, as if auto-brake were off, then damping resumes.
        _push_off_grace = maxf(0.0, _push_off_grace - delta)
        velocity *= exp(-0.03 * delta)
    elif auto_brake:
        velocity = velocity.move_toward(Vector3.ZERO, auto_brake_strength * delta)
    else:
        # Free drift: velocity persists, damped only slightly.
        velocity *= exp(-0.03 * delta)


func _handrail_physics(delta: float) -> void:
    var forward_amount: float = _strength("move_forward") - _strength("move_back")
    var along: float = velocity.dot(_handrail_axis)
    along += forward_amount * handrail_pull_accel * delta
    along = clampf(along, -handrail_max_speed, handrail_max_speed)
    if _pressed("brake"):
        along = move_toward(along, 0.0, brake_strength * delta)
    elif auto_brake and absf(forward_amount) < 0.01:
        along = move_toward(along, 0.0, auto_brake_strength * delta)
    var perpendicular: Vector3 = velocity - _handrail_axis * velocity.dot(_handrail_axis)
    # Riding a rail pulls the body in to the rail: without this, a
    # player holding the rail from half a metre out drifts sideways
    # into furniture beside the rail (the flight-deck console corner
    # grazes the capsule in the deck-left rail lane). Pull gently
    # toward the rail line only while clearly off it; close in, the
    # old strong damping holds the player steady at the rail.
    var to_rail: Vector3 = _handrail_closest - global_position
    var rail_dist: float = to_rail.length()
    if rail_dist > 0.4:
        var want_perp: Vector3 = to_rail.normalized() * minf(1.2, (rail_dist - 0.4) * 4.0)
        perpendicular = perpendicular.lerp(want_perp, 1.0 - exp(-6.0 * delta))
    else:
        perpendicular *= exp(-8.0 * delta)
    velocity = _handrail_axis * along + perpendicular


func _in_handrail_mode() -> bool:
    if _handrail == null:
        return false
    if not _pressed("grab"):
        return false
    if grab_system != null and grab_system.has_method("is_holding"):
        if bool(grab_system.call("is_holding")):
            return false
    return true


func _update_handrail() -> void:
    _handrail = null
    if camera == null:
        return
    var best_dist: float = 1.6
    var forward: Vector3 = -global_transform.basis.z.normalized()
    for node in get_tree().get_nodes_in_group("handrail"):
        var rail: Node3D = node as Node3D
        if rail == null:
            continue
        var axis: Vector3 = _rail_axis(rail)
        var to_centre: Vector3 = rail.global_position - global_position
        var half_len: float = _rail_half_length(rail, axis)
        var along_centre: float = clampf(to_centre.dot(axis), -half_len, half_len)
        var closest: Vector3 = rail.global_position - axis * along_centre
        var to_closest: Vector3 = closest - global_position
        var dist: float = to_closest.length()
        if dist > best_dist:
            continue
        # Near counts on its own (the rail is at arm's reach); aiming
        # counts at a little more distance. Distance is measured to
        # the nearest point on the rail run, not to its centre, so
        # standing beside the end of a long rail still counts.
        var aiming: bool = dist < 0.8 or forward.dot(to_closest.normalized()) > 0.3
        if not aiming:
            continue
        best_dist = dist
        _handrail = rail
        _handrail_closest = closest
    if _handrail != null:
        _handrail_axis = _rail_axis(_handrail)
        if _handrail_axis.dot(forward) < 0.0:
            _handrail_axis = -_handrail_axis


func _rail_axis(rail: Node3D) -> Vector3:
    if rail.has_meta("rail_axis"):
        var local_axis: Vector3 = rail.get_meta("rail_axis")
        return (rail.global_transform.basis * local_axis).normalized()
    if rail.has_method("get_rail_axis"):
        return (rail.call("get_rail_axis") as Vector3).normalized()
    # The rail's own mesh (or its "Rail" child mesh) carries the run:
    # a cylinder's long axis is its local +Y, a box rail's long side
    # is its longest dimension. The old fallback always returned the
    # rail node's local +X, which is wrong for every fore-aft rail in
    # the shuttle (cylinders rotated to run along Z) and for the
    # Z-running rails at the worksite and work platform: holding grab
    # pulled the player sideways across the cabin instead of along
    # the rail they were holding.
    var mesh_node: MeshInstance3D = rail.get_node_or_null("Rail") as MeshInstance3D
    if mesh_node == null and rail is MeshInstance3D:
        mesh_node = rail as MeshInstance3D
    if mesh_node != null and mesh_node.mesh != null:
        var size: Vector3 = mesh_node.mesh.get_aabb().size
        var local: Vector3 = Vector3.RIGHT
        if size.y >= size.x and size.y >= size.z:
            local = Vector3.UP
        elif size.z >= size.x and size.z >= size.y:
            local = Vector3.BACK
        return (mesh_node.global_transform.basis * local).normalized()
    for child in rail.get_children():
        var shape_node: CollisionShape3D = child as CollisionShape3D
        if shape_node != null and shape_node.shape is BoxShape3D:
            var sz: Vector3 = (shape_node.shape as BoxShape3D).size
            var shape_local: Vector3 = Vector3.RIGHT
            if sz.y >= sz.x and sz.y >= sz.z:
                shape_local = Vector3.UP
            elif sz.z >= sz.x and sz.z >= sz.y:
                shape_local = Vector3.BACK
            return (shape_node.global_transform.basis * shape_local).normalized()
    return rail.global_transform.basis.x.normalized()


func _rail_half_length(rail: Node3D, axis: Vector3) -> float:
    var mesh_node: MeshInstance3D = rail.get_node_or_null("Rail") as MeshInstance3D
    if mesh_node == null and rail is MeshInstance3D:
        mesh_node = rail as MeshInstance3D
    if mesh_node != null and mesh_node.mesh != null:
        var size: Vector3 = mesh_node.mesh.get_aabb().size
        var local_size: float = absf((mesh_node.global_transform.basis.inverse() * axis).dot(size))
        return maxf(local_size * 0.5, 0.1)
    for child in rail.get_children():
        var shape_node: CollisionShape3D = child as CollisionShape3D
        if shape_node != null and shape_node.shape is BoxShape3D:
            var sz: Vector3 = (shape_node.shape as BoxShape3D).size
            return maxf(maxf(sz.x, sz.y), sz.z) * 0.5
    return 1.0


func _update_wall_info() -> void:
    _wall_normal = Vector3.ZERO
    _wall_distance = 999.0
    if interaction_ray != null and interaction_ray.is_colliding():
        _wall_normal = interaction_ray.get_collision_normal()
        _wall_distance = global_position.distance_to(interaction_ray.get_collision_point())


func _do_push_off() -> void:
    var normal: Vector3 = _wall_normal
    if normal == Vector3.ZERO and _collision_fresh > 0.0:
        # The ray missed but the body just hit something: push away
        # along the surface just struck.
        normal = _last_collision_normal
    if normal == Vector3.ZERO:
        # Braced against an interactable with no wall in the ray: push
        # away from whatever is in front of the player.
        normal = global_transform.basis * Vector3(0.0, 0.0, 1.0)
    normal = normal.normalized()
    is_braced = false
    # At least the impulse away from the surface; a faster outward
    # drift is never slowed down by pushing off.
    velocity = normal * maxf(push_off_impulse, velocity.dot(normal))
    _push_off_grace = push_off_grace_seconds
    _pushed_off_this_frame = true
    if not reduced_motion:
        _shake = 0.05
    pushed_off.emit(normal)


func _handle_toggle_brake() -> void:
    var now: bool = _pressed("toggle_auto_brake")
    if now and not _prev_toggle_brake:
        auto_brake = not auto_brake
        var gs: Node = get_node_or_null("/root/GameState")
        if gs != null:
            if gs.get("auto_brake") != null:
                gs.set("auto_brake", auto_brake)
            elif gs.has_method("set_flag"):
                gs.call("set_flag", "auto_brake", auto_brake)
    _prev_toggle_brake = now


func _move_with_substeps(delta: float) -> void:
    if velocity.length() < 0.0001:
        return
    var displacement: Vector3 = velocity * delta
    var steps: int = clampi(int(ceil(displacement.length() / 0.12)), 1, 10)
    var step: Vector3 = displacement / float(steps)
    for i in range(steps):
        var collision: KinematicCollision3D = move_and_collide(step)
        if collision != null:
            var normal: Vector3 = collision.get_normal()
            _last_collision_normal = normal
            _collision_fresh = 0.35
            velocity = velocity.slide(normal)
            step = step.slide(normal)
            if not reduced_motion and velocity.length() > 3.0:
                _shake = 0.03
            if step.length() < 0.0005:
                break


func _cap_speed() -> void:
    var speed: float = velocity.length()
    if speed > max_speed:
        velocity = velocity.normalized() * max_speed


func _update_shake(delta: float) -> void:
    if camera == null:
        return
    if reduced_motion or _shake <= 0.0:
        camera.h_offset = 0.0
        camera.v_offset = 0.0
        _shake = 0.0
        return
    _shake = maxf(0.0, _shake - delta * 0.25)
    camera.h_offset = randf_range(-_shake, _shake)
    camera.v_offset = randf_range(-_shake, _shake)


func _pressed(action: String) -> bool:
    return InputMap.has_action(action) and Input.is_action_pressed(action)


func _strength(action: String) -> float:
    if not InputMap.has_action(action):
        return 0.0
    return Input.get_action_strength(action)


func _axis(negative_action: String, positive_action: String) -> float:
    if not InputMap.has_action(negative_action) or not InputMap.has_action(positive_action):
        return 0.0
    return Input.get_axis(negative_action, positive_action)
