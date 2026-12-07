extends RigidBody3D
## Module B: a physical object in zero gravity.
## State machine: loose / held / secured / stored / tethered / in-use / damaged.
## States are kept in the `state` var, in metadata ("oz_state"), and (when
## GameState is present) in a GameState flag "physics_<object_id>_state" so
## SaveSystem can persist secured/stored objects. No hard-coded ids here:
## everything is driven by the exported vars / the spawner data file.
##
## Zero gravity: gravity_scale is 0. The object drifts until damped,
## grabbed, secured, or stopped by a wall. Sleeping is on, continuous
## collision detection is on, damp is 0.05 linear / 0.1 angular.

signal state_changed(old_state: String, new_state: String)

const STATES: Array[String] = [
    "loose", "held", "secured", "stored", "tethered", "in-use", "damaged",
]

@export var mass_class: String = "medium"
@export var object_id: String = ""
@export var mission_critical: bool = false
@export var recoverable: bool = true

var state: String = "loose"

var _saved_collision_layer: int = 4
var _saved_collision_mask: int = 7


func _ready() -> void:
    collision_layer = 4
    collision_mask = 7
    continuous_cd = true
    can_sleep = true
    linear_damp = 0.05
    angular_damp = 0.1
    gravity_scale = 0.0
    contact_monitor = true
    max_contacts_reported = 4
    if not has_meta("oz_mass_set"):
        mass = _mass_for_class(mass_class)
    set_meta("oz_state", state)
    set_meta("mass_class", mass_class)
    set_meta("object_id", object_id)
    # T12: connect the fragile impact signal here, not only on the
    # first state change. An object that is never grabbed (or is moved
    # by an event teleport, which sets no state) can still be damaged
    # by a hard collision.
    if has_meta("fragile") and bool(get_meta("fragile")):
        if not body_entered.is_connected(_on_body_entered):
            body_entered.connect(_on_body_entered)
    # Restore a persisted state if GameState already knows this object.
    # The spawner also applies this; doing it here keeps hand-placed
    # objects consistent too. Only stored/secured are restored, so a
    # loose object is never frozen by a stale flag.
    if object_id != "":
        var persisted: String = str(_game_state_flag("physics_%s_state" % object_id, ""))
        if persisted == "stored":
            on_stored()
        elif persisted == "secured":
            set_state("secured")
            freeze = true


func _mass_for_class(cls: String) -> float:
    match cls:
        "light":
            return 0.5
        "heavy":
            return 6.5
        _:
            return 2.0


func set_state(new_state: String) -> void:
    if not STATES.has(new_state):
        push_warning("physics_object %s: unknown state '%s'" % [object_id, new_state])
        return
    if new_state == state:
        set_meta("oz_state", state)
        return
    var old_state: String = state
    state = new_state
    set_meta("oz_state", state)
    set_meta("mass_class", mass_class)
    if object_id != "":
        _game_state_set_flag("physics_%s_state" % object_id, state)
    state_changed.emit(old_state, new_state)
    # Fragile cargo (Doc 09.3): a hard impact damages the object.
    if has_meta("fragile") and bool(get_meta("fragile")):
        if not body_entered.is_connected(_on_body_entered):
            body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
    if state == "held" or state == "stored" or state == "secured":
        return
    if not has_meta("fragile") or not bool(get_meta("fragile")):
        return
    var other_velocity: Vector3 = Vector3.ZERO
    var other_v: Variant = body.get("linear_velocity")
    if other_v is Vector3:
        other_velocity = other_v
    elif body is CharacterBody3D:
        other_velocity = (body as CharacterBody3D).velocity
    var relative_speed: float = (linear_velocity - other_velocity).length()
    if relative_speed > 4.0:
        set_damaged()
        _game_state_set_flag("damaged_" + object_id, true)


func set_damaged() -> void:
    set_state("damaged")


func on_grabbed() -> void:
    # No teleport: the grab system freezes the body where it is, then
    # lerps it to the grab anchor. Hide it from the player's collision
    # sweep while held so the player can still move while carrying it.
    _saved_collision_layer = collision_layer
    _saved_collision_mask = collision_mask
    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    set_state("held")
    collision_layer = 0
    collision_mask = 0
    freeze = true


func on_released(throw_velocity: Vector3) -> void:
    freeze = false
    collision_layer = _saved_collision_layer
    collision_mask = _saved_collision_mask
    set_state("loose")
    linear_velocity = throw_velocity
    angular_velocity = Vector3.ZERO
    sleeping = false


func on_secured(mount: Node3D) -> void:
    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    set_state("secured")
    collision_layer = 4
    collision_mask = 7
    freeze = true
    if mount != null:
        set_meta("oz_mount", mount.name)
        if object_id != "":
            _game_state_set_flag("physics_%s_mount" % object_id, mount.name)


func on_stored() -> void:
    _saved_collision_layer = collision_layer
    _saved_collision_mask = collision_mask
    linear_velocity = Vector3.ZERO
    angular_velocity = Vector3.ZERO
    set_state("stored")
    freeze = true
    collision_layer = 0
    collision_mask = 0
    visible = false


func on_retrieved() -> void:
    freeze = false
    collision_layer = 4
    collision_mask = 7
    visible = true
    set_state("loose")
    sleeping = false


func _game_state() -> Node:
    return get_node_or_null("/root/GameState")


func _game_state_flag(key: String, default: Variant) -> Variant:
    var gs: Node = _game_state()
    if gs != null and gs.has_method("get_flag"):
        return gs.call("get_flag", key, default)
    return default


func _game_state_set_flag(key: String, value: Variant) -> void:
    var gs: Node = _game_state()
    if gs != null and gs.has_method("set_flag"):
        gs.call("set_flag", key, value)
