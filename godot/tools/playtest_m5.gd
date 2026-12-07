extends SceneTree
## M5 playtest driver (shipped, re-runnable). Drives the REAL built
## game under Xvfb with simulated input only: Input.action_press /
## release for thrust/brake/interact, and apply_mouse_look deltas
## for turning. No position teleports after the one test-setup
## placement at the tunnel mouth (the docking capture that would
## put a real player there is pre-existing and harness-covered):
## every move through the passage, both ways, is flown through the
## real zero-G controller by the same pulsed steer as playtest_m3.
## A per-physics-frame step tracker records the largest single
## position jump while inside the passage; a teleport lerp would
## show up as a multi-metre step. The final hop back to the
## shuttle airlock IS the existing docking transfer lerp and is
## reported as such, not hidden: the passage legs themselves must
## show no lerp.
## Run:
##   xvfb-run -a --server-args="-screen 0 1280x720x24" \
##     godot --path godot --rendering-driver opengl3 \
##     --script res://tools/playtest_m5.gd
## Telemetry prints as [M5PLAY] lines; screenshots go to
## ../verification/m5p_*.png.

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
var _passage: Node = null
var _frames_run: int = 0
var _tracking_steps: bool = false
var _prev_pos: Vector3 = Vector3.ZERO
var _max_step: float = 0.0
var _transit_seen_in_legs: bool = false


func _initialize() -> void:
	_run()


func _pframes(count: int) -> void:
	for i in range(count):
		await physics_frame
		_frames_run += 1
		if _tracking_steps and _player != null:
			var step: float = _player.global_position.distance_to(_prev_pos)
			_max_step = maxf(_max_step, step)
			_prev_pos = _player.global_position
			if bool(_main.get("_transit_active")):
				_transit_seen_in_legs = true


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _log(tag: String) -> void:
	var prompt: String = ""
	if _main != null and _main.has_method("_aim_prompt"):
		prompt = str(_main.call("_aim_prompt"))
	var on_station: bool = bool(_main.get("_on_station")) if _main != null else false
	var transit: bool = bool(_main.get("_transit_active")) if _main != null else false
	var mouth_open: bool = false
	var deck_open: bool = false
	if _passage != null:
		mouth_open = bool(_passage.call("is_door_open", "mouth_left"))
		deck_open = bool(_passage.call("is_door_open", "deck"))
	print("[M5PLAY] %s t=%.2fs pos=%s vel=%s speed=%.2f on_station=%s transit=%s mouth=%s deck=%s prompt='%s'" % [
		tag, _frames_run / 60.0,
		str(_player.global_position if _player != null else Vector3.ZERO),
		str(_player.velocity if _player != null else Vector3.ZERO),
		_player.velocity.length() if _player != null else 0.0,
		str(on_station), str(transit), str(mouth_open), str(deck_open), prompt])


func _hold(action: String, frames: int, tag: String = "") -> void:
	Input.action_press(action)
	await _pframes(frames)
	Input.action_release(action)
	if not tag.is_empty():
		_log(tag)


func _face_toward(target: Vector3, max_steps: int = 40) -> float:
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


func _approach(target: Vector3, label: String, arrive: float = 0.8, timeout_frames: int = 300) -> bool:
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
	print("[M5PLAY] shot %s err=%d %dx%d" % [file_name, err, image.get_width(), image.get_height()])


func _press_interact(tag: String) -> void:
	Input.action_press("interact")
	await _pframes(3)
	Input.action_release("interact")
	await _pframes(3)
	# Safeguard: if the press opened a dialogue instead (an NPC in
	# the aim line), back out of it so the driver is not stranded
	# in a modal. GameMode.DIALOGUE == 4.
	if _main != null and int(_main.get("_mode")) == 4:
		print("[M5PLAY] WARNING interact opened a dialogue; backing out")
		Input.action_press("pause")
		await _pframes(3)
		Input.action_release("pause")
		await _pframes(3)
	_log(tag)


func _wait_door(door_id: String, want_open: bool, max_frames: int = 200) -> bool:
	for i in range(max_frames):
		var is_open: bool = false
		if door_id == "mouth":
			is_open = bool(_passage.call("is_door_open", "mouth_left"))
		else:
			is_open = bool(_passage.call("is_door_open", door_id))
		if is_open == want_open:
			return true
		await _pframes(1)
	return false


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
	_passage = _main.get("_passage") as Node
	# Test setup (stated plainly): the docking capture that puts a
	# real player at the port is pre-existing and harness-covered.
	# The driver starts docked, at the tunnel mouth, and flies
	# from here under the real controller.
	var docked: Dictionary = _main.get("_docked") as Dictionary
	docked["meridian_station"] = true
	_main.set("_on_station", false)
	_main.set("_station_visited", false)
	_player.global_position = Vector3(4.0, 1.35, -418.6)
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	if _player.get("camera") != null:
		(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
	await _pframes(10)
	_log("setup-at-mouth")
	await _face_toward(Vector3(4.0, 1.35, -416.5), 40)
	_log("facing-mouth")
	# Outbound: open the mouth hatch with T, then fly the tunnel.
	await _press_interact("mouth-T-pressed")
	var mouth_opened: bool = await _wait_door("mouth", true, 150)
	print("[M5PLAY] mouth hatch opened=%s" % str(mouth_opened))
	_log("mouth-open")
	_tracking_steps = true
	_prev_pos = _player.global_position
	_max_step = 0.0
	_transit_seen_in_legs = false
	var leg1: bool = await _approach(Vector3(4.0, 1.35, -414.5), "tube-entry", 0.6, 300)
	leg1 = await _approach(Vector3(4.0, 1.35, -407.0), "tube-mid", 0.7, 300) and leg1
	await _face_toward(Vector3(4.0, 1.35, -393.0), 30)
	await _shot("m5p_01_inside.png")
	leg1 = await _approach(Vector3(4.0, 1.35, -400.0), "tube-far", 0.7, 300) and leg1
	leg1 = await _approach(Vector3(4.0, 1.35, -393.4), "deck-door-approach", 0.4, 300) and leg1
	_log("at-deck-door")
	# Open the deck hatch with T (aimed at the panel from 0.9 m).
	await _press_interact("deck-T-pressed")
	var deck_opened: bool = await _wait_door("deck", true, 200)
	print("[M5PLAY] deck hatch opened=%s" % str(deck_opened))
	leg1 = await _approach(Vector3(4.0, 1.0, -390.5), "deck-entry", 0.6, 300) and leg1
	leg1 = await _approach(Vector3(4.0, 1.0, -389.0), "deck-centre", 0.7, 300) and leg1
	await _stop("deck-arrived")
	await _face_toward(Vector3(4.0, 1.0, -388.0), 30)
	await _shot("m5p_02_deck_arrival.png")
	print("[M5PLAY] OUTBOUND ok=%s on_station=%s transit_seen=%s max_step=%.3f" % [
		str(leg1), str(bool(_main.get("_on_station"))), str(_transit_seen_in_legs), _max_step])
	# Deck-side hatch operation: close it from the deck, then open
	# it again, both with T near the panel.
	await _approach(Vector3(4.0, 1.0, -391.5), "hatch-close-stand", 0.5, 300)
	await _face_toward(Vector3(4.0, 1.35, -392.7), 30)
	await _press_interact("deck-close-T")
	var deck_closed: bool = await _wait_door("deck", false, 200)
	print("[M5PLAY] deck hatch closed=%s" % str(deck_closed))
	await _press_interact("deck-reopen-T")
	var deck_reopened: bool = await _wait_door("deck", true, 200)
	print("[M5PLAY] deck hatch reopened=%s" % str(deck_reopened))
	# Return leg: back through the tunnel to the mouth.
	var leg2: bool = await _approach(Vector3(4.0, 1.35, -394.5), "tube-return-1", 0.6, 300)
	leg2 = await _approach(Vector3(4.0, 1.35, -400.0), "tube-return-2", 0.7, 300) and leg2
	leg2 = await _approach(Vector3(4.0, 1.35, -407.0), "tube-return-3", 0.7, 300) and leg2
	leg2 = await _approach(Vector3(4.0, 1.35, -414.5), "tube-return-4", 0.6, 300) and leg2
	leg2 = await _approach(Vector3(4.0, 1.35, -418.6), "mouth-exit", 0.6, 300) and leg2
	await _stop("mouth-exited")
	await _face_toward(Vector3(4.0, 1.35, -416.5), 30)
	await _shot("m5p_03_mouth_exit.png")
	_tracking_steps = false
	print("[M5PLAY] RETURN-TUBE ok=%s on_station=%s transit_seen=%s max_step=%.3f" % [
		str(leg2), str(bool(_main.get("_on_station"))), str(_transit_seen_in_legs), _max_step])
	# Final hop: T near the port takes the docking transfer back
	# to the shuttle airlock. This lerp is the pre-existing
	# transfer for the 400 m travel gap, not the hatch leg.
	await _face_toward(Vector3(0.0, 0.0, -416.0), 40)
	var leg3: bool = await _approach(Vector3(0.0, 1.35, -419.0), "port-approach", 0.6, 300)
	await _press_interact("port-return-T")
	await _pframes(4)
	var waited: int = 0
	while bool(_main.get("_transit_active")) and waited < 200:
		await _frames(1)
		waited += 1
	_log("after-return-transfer")
	print("[M5PLAY] RETURN-HOP ok=%s player=%s want_airlock=(3, 0, 1) visited=%s" % [
		str(leg3 and _player.global_position.distance_to(Vector3(3.0, 0.0, 1.0)) < 0.01),
		str(_player.global_position), str(bool(_main.get("_station_visited")))])
	print("[M5PLAY] DONE frames=%d max_step_in_legs=%.3f transit_seen_in_legs=%s" % [_frames_run, _max_step, str(_transit_seen_in_legs)])
	quit(0)
