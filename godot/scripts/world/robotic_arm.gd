# RoboticArm (Module C) — P3, BASIC / PARTIAL implementation.
# Labelled basic/partial in code comments and in WIRING_C.txt.
# Guided arm only: 3 joints rotate while "arm_active", grab a payload
# within reach, and move it to a target marker. No inverse kinematics,
# no collision-aware pathing, no force feedback. Joints are child
# Node3Ds named Joint1/Joint2/Joint3; the gripper is a child Node3D
# named Gripper. Rotation uses Input actions only when they exist
# (Module B owns the action map); rotate_joint() / grab_payload() /
# move_to_target() are the scripted API the integrator and tests use.
extends Node3D

# BASIC/PARTIAL (P3): guided 3-joint arm, scripted + manual joint
# rotation only. No IK. See WIRING_C.txt.

var arm_active: bool = false
var _joints: Array = []
var _gripper: Node3D = null
var _held: Node3D = null


func _ready() -> void:
	_joints.clear()
	# find_child (recursive) so nesting depth in the scene (Joint2 under
	# Joint1, Joint3 under Joint2) does not matter to the lookup.
	for joint_name: String in ["Joint1", "Joint2", "Joint3"]:
		var joint: Node = find_child(joint_name, true, false)
		if joint is Node3D:
			_joints.append(joint)
	_gripper = find_child("Gripper", true, false) as Node3D


func set_arm_active(active: bool) -> void:
	arm_active = active


func rotate_joint(index: int, angle_rad: float) -> void:
	if index < 0 or index >= _joints.size():
		return
	var joint: Node3D = _joints[index]
	joint.rotation.x += angle_rad


func get_joint_count() -> int:
	return _joints.size()


func grab_payload() -> bool:
	# G13: the arm only grabs while it is active (toggled from the
	# flight deck / payload bay in main). An inert arm must not grab.
	if not arm_active:
		return false
	if _gripper == null:
		return false
	var best: Node3D = null
	var best_distance: float = 3.0
	if get_tree() != null:
		for node: Node in get_tree().get_nodes_in_group("physics_object"):
			if node is Node3D:
				var distance: float = _gripper.global_position.distance_to((node as Node3D).global_position)
				if distance < best_distance:
					best_distance = distance
					best = node
	if best == null:
		return false
	_held = best
	return true


func release_payload() -> void:
	_held = null


func get_held() -> Node3D:
	return _held


func move_to_target(marker: Node3D) -> bool:
	# Guided sequence with CCD inverse kinematics: the joints aim the
	# gripper at the marker. Held payloads follow the gripper.
	if marker == null or _joints.is_empty() or _gripper == null:
		return false
	aim_at(marker.global_position)
	if _held != null and is_instance_valid(_held):
		_held.global_position = _gripper.global_position
	return true


func get_end_effector_position() -> Vector3:
	if _gripper == null:
		return global_position
	return _gripper.global_position


func aim_at(target_pos: Vector3) -> float:
	# Cyclic coordinate descent IK over the 3 joints. Joint1 yaws
	# around local Y; Joint2/Joint3 pitch around local X. Each step is
	# clamped so the arm moves smoothly. Returns the remaining distance
	# from the gripper to the target.
	if _joints.is_empty() or _gripper == null:
		return INF
	for iteration in range(30):
		var effector: Vector3 = _gripper.global_position
		if effector.distance_to(target_pos) < 0.15:
			break
		for ji in range(_joints.size() - 1, -1, -1):
			var joint: Node3D = _joints[ji]
			var joint_pos: Vector3 = joint.global_position
			var axis: Vector3
			if ji == 0:
				axis = joint.global_transform.basis.y.normalized()
			else:
				axis = joint.global_transform.basis.x.normalized()
			var to_effector: Vector3 = effector - joint_pos
			var to_target: Vector3 = target_pos - joint_pos
			to_effector -= axis * to_effector.dot(axis)
			to_target -= axis * to_target.dot(axis)
			if to_effector.length() < 0.001 or to_target.length() < 0.001:
				continue
			var angle: float = clampf(to_effector.normalized().signed_angle_to(to_target.normalized(), axis), -0.15, 0.15)
			var parent_basis: Basis = Basis.IDENTITY
			var parent3d: Node3D = joint.get_parent() as Node3D
			if parent3d != null:
				parent_basis = parent3d.global_transform.basis
			var axis_parent: Vector3 = (parent_basis.inverse() * axis).normalized()
			joint.rotate(axis_parent, angle)
			effector = _gripper.global_position
	return _gripper.global_position.distance_to(target_pos)


func _process(delta: float) -> void:
	if not arm_active or _joints.is_empty():
		return
	# Manual joint control while active; guarded so a missing action
	# map (standalone test) never crashes.
	if InputMap.has_action("move_forward") and Input.is_action_pressed("move_forward"):
		rotate_joint(1, 0.8 * delta)
	if InputMap.has_action("move_back") and Input.is_action_pressed("move_back"):
		rotate_joint(1, -0.8 * delta)
	if InputMap.has_action("move_left") and Input.is_action_pressed("move_left"):
		rotate_joint(0, 0.8 * delta)
	if InputMap.has_action("move_right") and Input.is_action_pressed("move_right"):
		rotate_joint(0, -0.8 * delta)
	if _held != null and is_instance_valid(_held) and _gripper != null:
		_held.global_position = _gripper.global_position
