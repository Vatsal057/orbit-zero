# Docking (Module C) — pure-logic docking evaluation + capture.
# Standalone-testable: evaluate_dock() is static and needs no scene.
# Alignment convention (documented for the integrator): alignment_dot is
# the dot of the two -Z forward vectors; > 0.95 means the craft are
# aligned in formation. The integrator maps docking-port orientation
# onto this convention. Capture: distance < 3 m, relative speed < 0.5
# m/s, alignment dot > 0.95. Assisted mode damps velocity; advanced
# mode returns velocity untouched.
extends Node

signal docked(dock_id: String)

const CAPTURE_DISTANCE_M: float = 3.0
const CAPTURE_SPEED_M_S: float = 0.5
const ALIGNMENT_DOT_MIN: float = 0.95
const APPROACH_DISTANCE_M: float = 50.0

var assisted_mode: bool = true
var _captured: bool = false
var _current_target: String = ""


static func alignment_dot(player_basis: Basis, target_basis: Basis) -> float:
	var forward_p: Vector3 = (-player_basis.z).normalized()
	var forward_t: Vector3 = (-target_basis.z).normalized()
	if forward_p.length() < 0.5 or forward_t.length() < 0.5:
		return 0.0
	return clampf(forward_p.dot(forward_t), -1.0, 1.0)


static func evaluate_dock(player_velocity: Vector3, player_basis: Basis, target_basis: Basis, distance: float, dot_min: float = ALIGNMENT_DOT_MIN) -> Dictionary:
	var rel_speed: float = player_velocity.length()
	var dot: float = alignment_dot(player_basis, target_basis)
	var aligned: bool = dot > dot_min
	var speed_ok: bool = rel_speed < CAPTURE_SPEED_M_S
	var distance_ok: bool = distance < CAPTURE_DISTANCE_M
	var distance_factor: float = 1.0 - clampf(distance / APPROACH_DISTANCE_M, 0.0, 1.0)
	var speed_factor: float = 1.0 - clampf(rel_speed / 2.0, 0.0, 1.0)
	var progress: float = clampf(distance_factor * 0.4 + maxf(dot, 0.0) * 0.4 + speed_factor * 0.2, 0.0, 1.0)
	return {
		"aligned": aligned,
		"speed_ok": speed_ok,
		"distance_ok": distance_ok,
		"progress": progress,
		"alignment_dot": dot,
		"relative_speed": rel_speed,
		"capture_ready": aligned and speed_ok and distance_ok,
	}


func set_assisted_mode(enabled: bool) -> void:
	assisted_mode = enabled


func apply_assist(velocity: Vector3, _player_basis: Basis, _target_basis: Basis, delta: float) -> Vector3:
	if not assisted_mode:
		return velocity
	# Assisted mode: gently damp drift toward rest. Alignment assist
	# torque is applied by the player controller (Module B); this file
	# only owns the velocity damping so the logic stays testable.
	# Flight operations skill (Doc 11.3, level 2+): stronger damping.
	var rate: float = 1.5
	var gs: Node = _game_state()
	if gs != null:
		var skills: Variant = gs.get("skills")
		if skills is Dictionary and int(skills.get("flight_ops", 0)) >= 2:
			rate = 2.5
	# G16: at very low speed the assist barely damps, so one short
	# thrust tap from ~10 m visibly closes the distance instead of
	# being eaten by the damper. Full damping returns above 0.35 m/s.
	var speed: float = velocity.length()
	if speed < 0.35:
		rate *= clampf(speed / 0.35, 0.2, 1.0)
	var damp: float = clampf(1.0 - rate * delta, 0.0, 1.0)
	return velocity * damp


func check_capture(player_velocity: Vector3, player_basis: Basis, target_basis: Basis, distance: float, dock_id: String) -> Dictionary:
	# G8: assisted mode uses a wider capture cone (dot > 0.80, about
	# 37 degrees) so aiming at the port captures; advanced mode keeps
	# the strict 0.95 alignment. The approach-direction check lives in
	# the integrator, which also calls capture_now() when the player
	# is facing the port.
	var dot_min: float = 0.80 if assisted_mode else ALIGNMENT_DOT_MIN
	var result: Dictionary = evaluate_dock(player_velocity, player_basis, target_basis, distance, dot_min)
	if bool(result.get("capture_ready", false)) and not _captured:
		_captured = true
		_current_target = dock_id
		_set_docked_flag(dock_id)
		docked.emit(dock_id)
	return result


func capture_now(dock_id: String) -> void:
	# Integrator-forced capture (approach-direction cone satisfied).
	if _captured:
		return
	_captured = true
	_current_target = dock_id
	_set_docked_flag(dock_id)
	docked.emit(dock_id)


func reset_capture() -> void:
	_captured = false
	_current_target = ""


func get_current_target() -> String:
	return _current_target


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")

func _set_docked_flag(dock_id: String) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("set_flag"):
		gs.set_flag("docked_" + dock_id, true)
	elif gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			flags["docked_" + dock_id] = true
