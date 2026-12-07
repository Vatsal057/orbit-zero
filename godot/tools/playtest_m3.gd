extends SceneTree
## M3 playtest driver (shipped, re-runnable). Drives the REAL built game
## under Xvfb with simulated input only: Input.action_press/release for
## thrust/brake/grab/throw/secure/push/pull, and apply_mouse_look for
## turning. No position teleports after the game's own spawn: every
## move between waypoints is flown through the real player controller
## by a pulsed closed-loop steer (face the waypoint with mouse-look
## deltas, thrust when aligned, brake to stop). Orientation is never
## snapped.
## Run:
##   xvfb-run -a --server-args="-screen 0 1280x720x24" \
##     godot --path godot --rendering-driver opengl3 \
##     --script res://tools/playtest_m3.gd
## Telemetry prints as [M3PLAY] lines; screenshots go to
## ../verification/m3_*.png (movement context, not art shots).

const AUTOLOADS: Dictionary = {
	"GameState": "res://scripts/core/game_state.gd",
	"SaveSystem": "res://scripts/core/save_system.gd",
	"AudioManager": "res://scripts/core/audio_manager.gd",
	"MissionManager": "res://scripts/missions/mission_manager.gd",
	"EventDirector": "res://scripts/missions/event_director.gd",
}

var _main: Node = null
var _player: CharacterBody3D = null
var _grab: Node = null
var _frames_run: int = 0


func _initialize() -> void:
	_run()


func _pframes(count: int) -> void:
	for i in range(count):
		await physics_frame
		_frames_run += 1


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _log(tag: String) -> void:
	var prompt: String = ""
	if _main != null and _main.has_method("_aim_prompt"):
		prompt = str(_main.call("_aim_prompt"))
	var held: bool = false
	if _grab != null and _grab.has_method("is_holding"):
		held = bool(_grab.call("is_holding"))
	var ab: bool = false
	if _player != null:
		ab = bool(_player.get("auto_brake"))
	print("[M3PLAY] %s t=%.2fs pos=%s vel=%s speed=%.2f auto_brake=%s held=%s prompt='%s'" % [
		tag, _frames_run / 60.0,
		str(_player.global_position if _player != null else Vector3.ZERO),
		str(_player.velocity if _player != null else Vector3.ZERO),
		_player.velocity.length() if _player != null else 0.0,
		str(ab), str(held), prompt])


func _hold(action: String, frames: int, tag: String = "") -> void:
	Input.action_press(action)
	await _pframes(frames)
	Input.action_release(action)
	if not tag.is_empty():
		_log(tag)


func _face_toward(target: Vector3, max_steps: int = 40) -> float:
	# Turn with mouse-look deltas only, capped per physics frame.
	# Returns the remaining angular error (radians) when done.
	var err: float = 99.0
	for i in range(max_steps):
		var to: Vector3 = target - _player.global_position
		var dist: float = to.length()
		if dist < 0.05:
			return 0.0
		to = to / dist
		var local_dir: Vector3 = _player.global_transform.basis.inverse() * to
		var yaw_err: float = atan2(local_dir.x, -local_dir.z)
		var horiz: float = Vector2(local_dir.x, local_dir.z).length()
		var pitch_err: float = atan2(local_dir.y, horiz)
		err = sqrt(yaw_err * yaw_err + pitch_err * pitch_err)
		if err < 0.05:
			return err
		var sens: float = float(_player.get("mouse_sensitivity"))
		var dx: float = clampf(yaw_err / sens, -150.0, 150.0)
		var dy: float = clampf(-pitch_err / sens, -150.0, 150.0)
		_player.call("apply_mouse_look", Vector2(dx, dy))
		await _pframes(1)
	return err


func _approach(target: Vector3, label: String, arrive: float = 0.8, timeout_frames: int = 250) -> bool:
	# Simple pulsed flight: face the waypoint, thrust when aligned
	# (speed-capped), brake when fast or close. Generous arrive
	# radius: the driver only needs to get near a rail, object, or
	# doorway, not land on a point. Timeout counts physics frames.
	# Vertical thrust (Space/C) steers height, because mouse look
	# pitches only the camera, never the thrust axis.
	var start_frames: int = _frames_run
	while _frames_run - start_frames < timeout_frames:
		var dist: float = _player.global_position.distance_to(target)
		var speed: float = _player.velocity.length()
		if dist <= arrive and speed < 0.3:
			Input.action_release("move_forward")
			Input.action_release("brake")
			Input.action_release("move_up")
			Input.action_release("move_down")
			_log("arrived:" + label)
			return true
		var dy: float = target.y - _player.global_position.y
		if dy > 0.3:
			Input.action_press("move_up")
			Input.action_release("move_down")
		elif dy < -0.3:
			Input.action_press("move_down")
			Input.action_release("move_up")
		else:
			Input.action_release("move_up")
			Input.action_release("move_down")
		if speed > 1.6 or dist <= arrive:
			Input.action_release("move_forward")
			Input.action_press("brake")
		else:
			Input.action_release("brake")
			var err: float = await _face_toward(target, 4)
			if err < 0.4:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
		await _pframes(1)
	Input.action_release("move_forward")
	Input.action_release("brake")
	Input.action_release("move_up")
	Input.action_release("move_down")
	_log("approach TIMEOUT:" + label)
	return false


func _stop(tag: String) -> void:
	Input.action_press("brake")
	var n: int = 0
	while _player.velocity.length() > 0.05 and n < 120:
		await _pframes(1)
		n += 1
	Input.action_release("brake")
	_log(tag)


func _shot(file_name: String) -> void:
	await _frames(4)
	var image: Image = root.get_texture().get_image()
	var project_dir: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var path: String = project_dir.get_base_dir() + "/verification/" + file_name
	DirAccess.make_dir_recursive_absolute(project_dir.get_base_dir() + "/verification")
	var err: Error = image.save_png(path)
	print("[M3PLAY] shot %s err=%d %dx%d" % [file_name, err, image.get_width(), image.get_height()])


func _toggle_auto_brake() -> void:
	var before: bool = bool(_player.get("auto_brake"))
	for i in range(3):
		Input.action_press("toggle_auto_brake")
		await _pframes(3)
		Input.action_release("toggle_auto_brake")
		await _pframes(3)
		if bool(_player.get("auto_brake")) != before:
			return
	print("[M3PLAY] WARNING toggle_auto_brake did not flip after 3 presses")


func _run() -> void:
	for autoload_name in AUTOLOADS.keys():
		if root.get_node_or_null(autoload_name) != null:
			continue
		var script: GDScript = load(str(AUTOLOADS[autoload_name])) as GDScript
		var node: Node = script.new()
		node.name = autoload_name
		root.add_child(node)
	await _frames(2)
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(3)
	_main.call("_start_game", true)
	await _frames(3)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	_grab = _player.get_node_or_null("GrabSystem") if _player != null else null
	print("[M3PLAY] baseline thrust=%s push_off=%s brake_rate=8.0 auto_brake_rate=3.0 handrail_pull=%s handrail_max=%s max_speed=%s lean=0.04" % [
		str(_player.get("thrust_accel")), str(_player.get("push_off_impulse")),
		str(_player.get("handrail_pull_accel")), str(_player.get("handrail_max_speed")),
		str(_player.get("max_speed"))])
	_log("spawn-settle")
	await _pframes(30)
	_log("spawn-idle")

	# P1: thrust forward, release, auto-brake (default ON) stop.
	var p1_start: Vector3 = _player.global_position
	Input.action_press("move_forward")
	for i in range(6):
		await _pframes(5)
		var fwd: Vector3 = -_player.global_transform.basis.z.normalized()
		print("[M3PLAY] P1 thrust sample %d vel=%s fwd=%s pos=%s" % [i, str(_player.velocity), str(fwd), str(_player.global_position)])
	Input.action_release("move_forward")
	_log("P1-thrust-end")
	var p1_peak: float = _player.velocity.length()
	var p1_release_pos: Vector3 = _player.global_position
	var n1: int = 0
	while _player.velocity.length() > 0.05 and n1 < 180:
		await _pframes(1)
		n1 += 1
	print("[M3PLAY] P1 auto-brake stop: peak=%.2f stop_dist_from_release=%.2f stop_time=%.2fs frames=%d" % [
		p1_peak, _player.global_position.distance_to(p1_release_pos), n1 / 60.0, n1])
	_log("P1-stopped")
	await _shot("m3_01_flight_deck.png")

	# P2: auto-brake OFF drift persistence, in the clear +Z lane
	# (flight deck to middeck, x 0, no furniture in the way).
	# Turn 180 with mouse-look chunks, thrust, release, sample.
	await _toggle_auto_brake()
	_log("P2-autobrake-off")
	for i in range(4):
		_player.call("apply_mouse_look", Vector2(314.0, 0.0))
		await _pframes(2)
	await _hold("move_forward", 12, "P2-thrust-end")
	var p2_v0: float = _player.velocity.length()
	for i in range(4):
		await _pframes(30)
		print("[M3PLAY] P2 drift sample %.1fs speed=%.3f vel=%s pos=%s" % [(i + 1) * 0.5, _player.velocity.length(), str(_player.velocity), str(_player.global_position)])
	print("[M3PLAY] P2 drift: v0=%.2f kept_after_2s=%.2f (free-drift damping only)" % [p2_v0, _player.velocity.length()])
	# P3: brake from drift.
	var p3_pos: Vector3 = _player.global_position
	var p3_v: float = _player.velocity.length()
	var n3: int = 0
	Input.action_press("brake")
	while _player.velocity.length() > 0.05 and n3 < 120:
		await _pframes(1)
		n3 += 1
	Input.action_release("brake")
	print("[M3PLAY] P3 brake: v=%.2f stop_dist=%.2f stop_time=%.2fs" % [p3_v, _player.global_position.distance_to(p3_pos), n3 / 60.0])
	_log("P3-braked")

	# P4: push-off. Fly near the front wall, face it squarely,
	# thrust into it until the slide stops, then press Space.
	# Retry the approach while the aim ray still reads far: the
	# push-off needs the wall within ray reach or a fresh bump.
	await _approach(Vector3(0.0, 0.2, -2.0), "wall-approach", 0.5, 250)
	await _face_toward(Vector3(0.0, 0.2, -4.0), 40)
	Input.action_press("move_forward")
	await _pframes(60)
	Input.action_release("move_forward")
	_log("P4-at-wall")
	for attempt in range(3):
		var wd: float = float(_player.get("_wall_distance"))
		print("[M3PLAY] P4 wall_distance=%.2f (ray) try=%d auto_brake=%s" % [wd, attempt, str(bool(_player.get("auto_brake")))])
		if wd <= 1.2:
			break
		Input.action_press("move_forward")
		await _pframes(20)
		Input.action_release("move_forward")
	Input.action_press("move_up")
	await _pframes(3)
	Input.action_release("move_up")
	_log("P4-push-off")
	print("[M3PLAY] P4 push-off velocity=%s speed=%.2f (want +Z ~push_off_impulse)" % [str(_player.velocity), _player.velocity.length()])
	var p4_pos: Vector3 = _player.global_position
	for i in range(3):
		await _pframes(30)
		print("[M3PLAY] P4 push-off drift sample %.1fs speed=%.2f pos=%s" % [(i + 1) * 0.5, _player.velocity.length(), str(_player.global_position)])
	# Grace check: re-enable auto-brake mid-drift (about 1.5 s
	# after the push-off, inside the 2.0 s grace). Speed must
	# survive the grace window, then decay once it expires.
	await _toggle_auto_brake()
	_log("P4-autobrake-on-mid-drift")
	for i in range(3):
		await _pframes(30)
		print("[M3PLAY] P4 grace sample %.1fs after toggle speed=%.2f pos=%s" % [(i + 1) * 0.5, _player.velocity.length(), str(_player.global_position)])
	await _stop("P4-stopped")

	# P5: handrail. Fly to the deck-left rail, hold grab + thrust.
	# Aim close to the rail line itself (x -2.02): the rail only
	# engages within 0.8 m, and a 0.6 m arrive radius can leave
	# the player too far out to detect it.
	await _approach(Vector3(-1.75, 0.6, -2.5), "rail-approach", 0.35, 250)
	# Face ALONG the rail (-Z), empty hands: facing the rail head-on
	# lets grab snatch a loose object instead of engaging the rail.
	await _face_toward(Vector3(-1.5, 0.6, -4.0), 40)
	if bool(_grab.call("is_holding")):
		Input.action_release("grab")
		await _pframes(6)
	_log("P5-at-rail")
	Input.action_press("grab")
	await _pframes(10)
	var rail_node: Node3D = null
	if _player != null:
		rail_node = _player.get("_handrail") as Node3D
	print("[M3PLAY] P5 handrail detected=%s axis=%s" % [str(rail_node != null), str(_player.get("_handrail_axis")) if _player != null else "?"])
	Input.action_press("move_forward")
	var rail_samples: Array = []
	for i in range(4):
		await _pframes(15)
		rail_samples.append(_player.velocity)
		_log("P5-rail-sample")
	Input.action_release("move_forward")
	Input.action_release("grab")
	print("[M3PLAY] P5 rail velocities (want mostly Z along the rail): %s" % str(rail_samples))
	await _stop("P5-stopped")
	await _shot("m3_02_handrail.png")

	# P6: grab a drifting/loose object. Find nearest loose object, fly to it.
	var target_obj: RigidBody3D = null
	var best_d: float = 999.0
	for node in get_nodes_in_group("physics_object"):
		var body: RigidBody3D = node as RigidBody3D
		if body == null:
			continue
		if str(body.get("state")) != "loose":
			continue
		var d: float = body.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			target_obj = body
	print("[M3PLAY] P6 nearest loose object=%s at %s dist=%.2f" % [
		str(target_obj.get("object_id")) if target_obj != null else "none",
		str(target_obj.global_position) if target_obj != null else "?",
		best_d])
	if target_obj != null:
		var obj_id: String = str(target_obj.get("object_id"))
		# Approach to 1.1 m, re-aiming as the object drifts.
		var ok6: bool = false
		for attempt in range(3):
			var aim_point: Vector3 = target_obj.global_position
			var to_obj: Vector3 = (aim_point - _player.global_position).normalized()
			var stand: Vector3 = aim_point - to_obj * 1.1
			await _approach(stand, "object-approach-%d" % attempt, 0.5, 220)
			await _face_toward(target_obj.global_position, 40)
			Input.action_press("grab")
			await _pframes(12)
			if bool(_grab.call("is_holding")):
				ok6 = true
				break
			Input.action_release("grab")
			await _pframes(6)
		# Track the object the game actually grabbed: the cone
		# can pick a neighbour instead of the nearest one.
		if ok6:
			var held_now: RigidBody3D = _grab.call("get_held_object") as RigidBody3D
			if held_now != null:
				target_obj = held_now
				obj_id = str(target_obj.get("object_id"))
		print("[M3PLAY] P6 grab %s holding=%s object=%s" % [str(obj_id), str(ok6), str(bool(_grab.call("is_holding")))])
		_log("P6-grabbed")
		if ok6:
			await _shot("m3_03_held_object.png")
			# Carry: thrust while holding, then release and compare momentum.
			await _face_toward(Vector3(0.0, 0.2, 1.0), 30)
			await _hold("move_forward", 20, "P6-carry")
			var pv: Vector3 = _player.velocity
			Input.action_release("grab")
			await _pframes(6)
			print("[M3PLAY] P6 release momentum: player_vel=%s object_vel=%s object=%s" % [str(pv), str(target_obj.linear_velocity), obj_id])
			# Catch it again at once, while it is still straight
			# ahead in the grab cone: it drifts ~1.8 m/s, so
			# any re-aiming dance lets it out of the 3 m range.
			Input.action_press("grab")
			await _pframes(12)
			var caught: bool = bool(_grab.call("is_holding"))
			if caught:
				Input.action_press("throw")
				await _pframes(3)
				Input.action_release("throw")
				await _pframes(6)
				print("[M3PLAY] P6 throw: object_vel=%s player_vel=%s" % [str(target_obj.linear_velocity), str(_player.velocity)])
			Input.action_release("grab")
			# Push at once, while the thrown object is still
			# ahead in the cone (same drift-out-of-range trap).
			var v_before: Vector3 = target_obj.linear_velocity
			Input.action_press("push_object")
			await _pframes(2)
			Input.action_release("push_object")
			await _pframes(6)
			print("[M3PLAY] P6 push: object_vel %s -> %s" % [str(v_before), str(target_obj.linear_velocity)])
			# P7: secure near an in-cabin mount (Mount03, right
			# wall), or store at the locker if no mount is near.
			await _face_toward(target_obj.global_position, 40)
			Input.action_press("grab")
			await _pframes(12)
			if bool(_grab.call("is_holding")):
				var held_now2: RigidBody3D = _grab.call("get_held_object") as RigidBody3D
				if held_now2 != null:
					target_obj = held_now2
					obj_id = str(target_obj.get("object_id"))
				await _approach(Vector3(1.5, 0.3, 0.5), "mount-approach", 0.8, 250)
				await _face_toward(Vector3(2.02, 0.3, 0.5), 40)
				Input.action_press("secure")
				await _pframes(3)
				Input.action_release("secure")
				await _pframes(6)
				print("[M3PLAY] P7 secure %s: state=%s frozen=%s pos=%s held=%s" % [obj_id, str(target_obj.get("state")), str(target_obj.freeze), str(target_obj.global_position), str(bool(_grab.call("is_holding")))])
				if bool(_grab.call("is_holding")):
					# Still held: fly to the storage locker and store.
					await _approach(Vector3(-1.2, 0.2, 2.2), "locker-approach", 0.8, 250)
					await _face_toward(Vector3(-1.7, 0.0, 2.6), 40)
					Input.action_press("interact")
					await _pframes(3)
					Input.action_release("interact")
					await _pframes(6)
					print("[M3PLAY] P7 store %s: state=%s visible=%s held=%s" % [obj_id, str(target_obj.get("state")), str(target_obj.visible), str(bool(_grab.call("is_holding")))])
				Input.action_release("grab")
			else:
				# Grab press missed: release it, or a held grab
				# beside a rail pins the player to rail mode
				# for the rest of the run.
				Input.action_release("grab")
		_log("P6-P7-done")
	await _stop("P6-stopped")

	# P8: rotation must not redirect velocity. Start from a
	# clear spot and drift down the empty -Z lane, so a console
	# corner graze cannot bend the velocity mid-rotation.
	await _approach(Vector3(0.0, 0.2, -1.0), "p8-clear-spot", 0.6, 250)
	await _toggle_auto_brake()
	await _face_toward(Vector3(0.0, 0.2, -4.0), 40)
	await _hold("move_forward", 20, "P8-drift-start")
	var v_before_rot: Vector3 = _player.velocity.normalized()
	for i in range(4):
		_player.call("apply_mouse_look", Vector2(200.0, 40.0))
		await _pframes(2)
	var v_after_rot: Vector3 = _player.velocity
	print("[M3PLAY] P8 rotation: dir dot before/after=%.3f speed %.2f -> %.2f" % [v_before_rot.dot(v_after_rot.normalized()), _player.velocity.length(), v_after_rot.length()])
	await _toggle_auto_brake()
	await _stop("P8-stopped")

	# P9: middeck -> airlock -> back, no teleports. Two legs
	# through the opening (x 2.2, z 0..2): first to its mouth,
	# then into the airlock chamber itself.
	await _approach(Vector3(1.2, 0.2, 1.0), "middeck", 0.6, 250)
	await _shot("m3_04_middeck.png")
	await _approach(Vector3(2.0, 0.2, 1.0), "airlock-mouth", 0.5, 250)
	await _approach(Vector3(3.2, 0.2, 1.0), "airlock-inside", 0.5, 250)
	_log("P9-airlock-inside")
	await _shot("m3_05_airlock.png")
	# Stop dead before turning in the tight chamber: residual
	# drift pins the player against the outer wall and the turn
	# never completes.
	await _stop("P9-airlock-stop")
	await _approach(Vector3(1.2, 0.2, 1.0), "airlock-exit", 0.6, 250)
	await _approach(Vector3(0.0, 0.2, 0.8), "middeck-return", 0.6, 250)
	_log("P9-returned")

	# P10: payload bay hatch: descend with C at the hatch
	# position. The floor collider is solid, so the player must
	# stop at capsule rest height (y -0.45, floor top -1.30).
	Input.action_press("move_down")
	for i in range(3):
		await _pframes(30)
		print("[M3PLAY] P10 descent sample %.1fs y=%.2f pos=%s" % [(i + 1) * 0.5, _player.global_position.y, str(_player.global_position)])
	Input.action_release("move_down")
	print("[M3PLAY] P10 bay descent: final pos=%s (floor top is y=-1.30; capsule rest is y=-0.45, hatch closed)" % str(_player.global_position))
	_log("P10-bay-attempt")
	print("[M3PLAY] DONE frames=%d" % _frames_run)
	quit(0)
