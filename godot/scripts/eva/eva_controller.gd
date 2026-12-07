# EVAController (Module C) — EVA state machine, callable from the
# player / airlock. Requires suit prep + tether attach flags before
# start_eva() succeeds. Oxygen depletes at 0.5/s, warns at 30, prompts
# return at 10, and never hard-fails: at 0 it stays at 0, flags
# "o2_empty", and keeps prompting return. Tether uses Module B's
# tether.gd when present (several candidate paths tried via
# ResourceLoader.exists at runtime); otherwise a fallback length check
# against the anchor node is used. Exterior movement reuses the player's
# velocity with a lower acceleration (eva_move). Inspect uses a 2 s
# hold; replace_module() completes the Replace the Unit objective via
# MissionManager when it is present.
extends Node3D

signal eva_started
signal eva_ended
signal o2_warning(level: float)
signal o2_critical(level: float)
signal o2_depleted
signal tether_taut(distance: float)
signal module_replaced(module_id: String)

const O2_DEPLETION_PER_S: float = 0.5
const O2_WARNING_LEVEL: float = 30.0
const O2_CRITICAL_LEVEL: float = 10.0
const TETHER_LENGTH_M: float = 12.0
const INSPECT_HOLD_S: float = 2.0
const EVA_ACCEL: float = 1.5

const TETHER_SCRIPT_PATHS: Array = [
	"res://scripts/physics/tether.gd",
	"res://scripts/player/tether.gd",
	"res://scripts/tether.gd",
]

var state: String = "suited_off"
var o2: float = 100.0
var tether_attached: bool = false
var anchor: Node3D = null

var _warned_30: bool = false
var _prompted_10: bool = false
var _depleted_signalled: bool = false
var _tether_taut_warned: bool = false
var _inspect_target: Node3D = null
var _inspect_hold: float = 0.0
var _tether_script: GDScript = null
var _local_flags: Dictionary = {}


func _ready() -> void:
	add_to_group("eva_controller")
	_load_tether_script()


func get_session_state() -> Dictionary:
	# M6: EVA state for the save file. O2 is the live value, not
	# the capacity: start_eva() refills O2, so restoring must NOT
	# go through start_eva().
	return {
		"state": state,
		"o2": o2,
		"tether_attached": tether_attached,
	}


func restore_session_state(data: Dictionary) -> void:
	# M6: restore a saved EVA without refilling O2 or re-emitting
	# start signals. Warning flags derive from the restored O2 so
	# the low/critical warnings fire correctly from here on.
	if data.is_empty():
		return
	state = String(data.get("state", state))
	o2 = clampf(float(data.get("o2", o2)), 0.0, get_o2_capacity())
	tether_attached = bool(data.get("tether_attached", tether_attached))
	_warned_30 = o2 <= O2_WARNING_LEVEL
	_prompted_10 = o2 <= O2_CRITICAL_LEVEL
	_depleted_signalled = o2 <= 0.0
	_tether_taut_warned = false
	_inspect_target = null
	_inspect_hold = 0.0


func _load_tether_script() -> void:
	for path: String in TETHER_SCRIPT_PATHS:
		if ResourceLoader.exists(path):
			var loaded: Resource = load(path)
			if loaded is GDScript:
				_tether_script = loaded
				return
	# No tether script present yet (Module B owns it): fallback applies.
	_tether_script = null


func has_tether_script() -> bool:
	return _tether_script != null


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")

func _mission_manager() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("MissionManager")




func _get_flag(key: String, default_value: Variant = null) -> Variant:
	var gs: Node = _game_state()
	if gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary and flags.has(key):
			return flags[key]
		if gs.has_method("get_flag"):
			return gs.get_flag(key, default_value)
	return _local_flags.get(key, default_value)


func _set_flag(key: String, value: Variant) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("set_flag"):
		gs.set_flag(key, value)
		return
	if gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			flags[key] = value
			return
	_local_flags[key] = value


func prepare_suit() -> void:
	_set_flag("suit_prepped", true)
	state = "prepped"


func attach_tether(anchor_node: Node3D) -> void:
	anchor = anchor_node
	tether_attached = true
	_set_flag("tether_attached", true)


func get_tether_length() -> float:
	# EVA Carrier upgrade (Doc 11.5): longer tether reach.
	var gs: Node = _game_state()
	if gs != null and gs.has_method("has_upgrade") and bool(gs.call("has_upgrade", "eva_carrier")):
		return 18.0
	return TETHER_LENGTH_M


func get_o2_capacity() -> float:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("has_upgrade") and bool(gs.call("has_upgrade", "eva_carrier")):
		return 125.0
	return 100.0


func get_o2_depletion() -> float:
	# EVA skill track (Doc 11.2) at 2+: steadier suit use, slower drain.
	# Hydrated / rested crew (cabin activities, Doc 03.5) drain slower.
	var rate: float = O2_DEPLETION_PER_S
	var gs: Node = _game_state()
	if gs != null:
		var skills: Variant = gs.get("skills")
		if skills is Dictionary and int((skills as Dictionary).get("eva", 0)) >= 2:
			rate *= 0.8
		if gs.has_method("has_buff"):
			if bool(gs.call("has_buff", "hydrated")):
				rate *= 0.9
			if bool(gs.call("has_buff", "rested")):
				rate *= 0.95
	return rate


func start_eva() -> bool:
	var prepped: bool = bool(_get_flag("suit_prepped", false))
	var tethered: bool = bool(_get_flag("tether_attached", false)) or tether_attached
	if not prepped:
		push_warning("EVAController: suit not prepped; start_eva refused")
		return false
	if not tethered:
		push_warning("EVAController: tether not attached; start_eva refused")
		return false
	state = "eva"
	o2 = get_o2_capacity()
	_warned_30 = false
	_prompted_10 = false
	_depleted_signalled = false
	_tether_taut_warned = false
	_set_flag("eva_active", true)
	_set_flag("o2_empty", false)
	eva_started.emit()
	return true


func end_eva() -> void:
	state = "suited_off"
	_set_flag("eva_active", false)
	_inspect_target = null
	_inspect_hold = 0.0
	eva_ended.emit()


func is_eva_active() -> bool:
	return state == "eva"


func _process(delta: float) -> void:
	if state != "eva":
		return
	o2 = maxf(0.0, o2 - get_o2_depletion() * delta)
	if o2 <= O2_WARNING_LEVEL and not _warned_30:
		_warned_30 = true
		o2_warning.emit(o2)
		_set_flag("o2_warning", true)
	if o2 <= O2_CRITICAL_LEVEL and not _prompted_10:
		_prompted_10 = true
		o2_critical.emit(o2)
		_set_flag("eva_return_prompted", true)
	if o2 <= 0.0:
		# Never hard-fail: hold at 0 and keep prompting return. The
		# depletion is signalled once (T11/T17) so the integrator can
		# surface a persistent O2-EMPTY state and fail the mission
		# forward to a checkpoint restart on recovery.
		_set_flag("o2_empty", true)
		if not _depleted_signalled:
			_depleted_signalled = true
			o2_depleted.emit()
	if anchor != null and is_instance_valid(anchor):
		var distance: float = global_position.distance_to(anchor.global_position)
		if distance > get_tether_length():
			tether_taut.emit(distance)
			_set_flag("tether_taut", true)
			_tether_taut_warned = true
		elif _tether_taut_warned:
			# T11: the taut flag clears when the player returns inside
			# tether range instead of staying set forever.
			_tether_taut_warned = false
			_set_flag("tether_taut", false)


func tether_distance() -> float:
	if anchor == null or not is_instance_valid(anchor):
		return 0.0
	return global_position.distance_to(anchor.global_position)


func eva_move(velocity: Vector3, input_dir: Vector3, delta: float) -> Vector3:
	# Lower acceleration than interior thrusters; velocity is the
	# player's existing velocity (Module B owns the player), reused here.
	var result: Vector3 = velocity + input_dir.normalized() * EVA_ACCEL * delta
	if input_dir.length() < 0.05:
		result = result.move_toward(Vector3.ZERO, 0.2 * delta)
	return result


func inspect_hold(delta: float, target: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		_inspect_target = null
		_inspect_hold = 0.0
		return false
	if target != _inspect_target:
		_inspect_target = target
		_inspect_hold = 0.0
	if not target.is_in_group("mission_object"):
		return false
	if global_position.distance_to(target.global_position) > 3.0:
		_inspect_hold = 0.0
		return false
	_inspect_hold += delta
	if _inspect_hold >= INSPECT_HOLD_S:
		_inspect_hold = 0.0
		_complete_objective_for(target)
		if target.has_meta("module_id"):
			_set_flag("inspected_" + String(target.get_meta("module_id")), true)
		else:
			_set_flag("inspected_object", true)
		return true
	return false


func _complete_objective_for(target: Node3D) -> void:
	var objective_id: String = ""
	if target.has_meta("objective_id"):
		objective_id = String(target.get_meta("objective_id"))
	elif target.has_meta("module_id"):
		objective_id = "inspect_" + String(target.get_meta("module_id"))
	# T9 guard: only the current objective completes. Inspecting a
	# module out of order must not jump the mission index.
	var mm: Node = _mission_manager()
	if mm != null and mm.has_method("get_current_objective") and not objective_id.is_empty():
		var current: Dictionary = mm.call("get_current_objective")
		if String(current.get("id", "")) != objective_id:
			return
	if mm != null and mm.has_method("complete_objective") and not objective_id.is_empty():
		mm.complete_objective(objective_id)


func get_replace_range() -> float:
	# Engineering skill (Doc 11.3) at 2+: longer safe reach for repairs.
	var gs: Node = _game_state()
	if gs != null:
		var skills: Variant = gs.get("skills")
		if skills is Dictionary and int((skills as Dictionary).get("engineering", 0)) >= 2:
			return 4.5
	return 3.0


func replace_module(target: Node3D) -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if not target.is_in_group("mission_object"):
		return false
	if not target.has_meta("module_id"):
		return false
	var module_id: String = String(target.get_meta("module_id"))
	if module_id != "kestrel2_unit":
		push_warning("EVAController: not a replaceable KESTREL-2 unit: " + module_id)
		return false
	if global_position.distance_to(target.global_position) > get_replace_range():
		return false
	target.set_meta("module_state", "replaced")
	_set_flag("kestrel2_unit_replaced", true)
	var mm: Node = _mission_manager()
	# T9 guard: replacing only completes replace_unit when it is the
	# current objective (the integrator's inspect-then-replace flow
	# advances to it first; a stray replace cannot jump the chain).
	if mm != null and mm.has_method("get_current_objective"):
		var current: Dictionary = mm.call("get_current_objective")
		if String(current.get("id", "")) == "replace_unit" and mm.has_method("complete_objective"):
			mm.complete_objective("replace_unit")
	module_replaced.emit(module_id)
	return true
