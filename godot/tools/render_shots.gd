extends SceneTree
## Verification screenshot tool (shipped, re-runnable).
##
## Renders the same four shots as the previous verification pass, from
## the same cameras, into ../verification/ (overwrites the old PNGs).
## Must run with a real rendering driver under Xvfb (software OpenGL),
## NOT headless, because headless has no viewport to capture:
##   xvfb-run -a --server-args="-screen 0 1280x720x24" \
##     godot --path godot --rendering-driver opengl3 \
##     --script res://tools/render_shots.gd
## Run from ~/workspace/orbit-zero-game/ with the pinned 4.7.2 binary
## in tools/. The shots are software-rendered; they prove geometry,
## lighting, HUD and the Earth shader render, not final realism.

const AUTOLOADS: Dictionary = {
	"GameState": "res://scripts/core/game_state.gd",
	"SaveSystem": "res://scripts/core/save_system.gd",
	"AudioManager": "res://scripts/core/audio_manager.gd",
	"MissionManager": "res://scripts/missions/mission_manager.gd",
	"EventDirector": "res://scripts/missions/event_director.gd",
}

const SHOTS: Array = [
	["01_flight_deck.png", Vector3(0.0, 0.2, -0.5), Vector3(0.0, 0.2, -4.0)],
	["02_earth_window.png", Vector3(0.0, 0.3, -1.2), Vector3(0.0, 14.0, -160.0)],
	["03_earth_closeup.png", Vector3(0.0, 14.0, -100.0), Vector3(0.0, 14.0, -160.0)],
	["04_station.png", Vector3(16.0, 6.0, -374.0), Vector3(0.0, 0.0, -400.0)],
	# Social deck: straight down the deck from the hatch end, crew
	# staged across the far half facing the camera.
	# Station offset is (0, 0, -400).
	["05_crew_social_deck.png", Vector3(4.0, 0.9, -392.4), Vector3(4.0, 0.9, -388.6)],
	# EVA worksite: satellite offset (-160, 60, -350); the EVA worker
	# stands at local (1.85, 0.35, 0.55) after Cycle 3, facing the bus.
	["06_eva_suit.png", Vector3(-154.5, 62.5, -343.5), Vector3(-157.8, 60.6, -348.8)],
]

# M4 shots, into ../verification/: flight deck detail, middeck
# personal area, airlock, photo prints, and the payload bay.
const M4_SHOTS: Array = [
	["m4_01_flight_deck.png", Vector3(0.9, 0.6, -0.6), Vector3(-0.9, 0.0, -3.4)],
	["m4_02_middeck.png", Vector3(1.3, 0.7, -0.2), Vector3(-1.9, 0.3, 2.2)],
	["m4_03_airlock.png", Vector3(2.45, 0.3, 1.75), Vector3(3.5, 0.1, 0.4)],
	["m4_04_personal.png", Vector3(0.2, 0.5, -0.4), Vector3(-2.1, 0.35, -1.3)],
	["m4_05_bay.png", Vector3(0.0, -1.9, 1.3), Vector3(0.9, -2.5, -0.8)],
	["m4_06_roster.png", Vector3(-0.75, 0.65, 1.35), Vector3(-0.75, 0.65, 2.90)],
	["m4_07_switch.png", Vector3(0.9, -0.45, -1.2), Vector3(2.11, -0.45, -1.2)],
]

# M5 shots, into ../verification/: inside the transfer tunnel, the
# mouth collar from outside, the deck hatch from the deck, and the
# tunnel looking back toward the mouth. Both hatches are opened
# first so the shots show the open passage, not the closed doors.
const M5_SHOTS: Array = [
	["m5_01_passage_mid.png", Vector3(4.0, 1.35, -406.0), Vector3(4.0, 1.35, -393.0)],
	["m5_02_mouth.png", Vector3(4.0, 1.35, -420.0), Vector3(2.0, 1.0, -416.0)],
	["m5_03_deck_hatch.png", Vector3(4.0, 1.2, -389.0), Vector3(4.0, 1.35, -392.7)],
	["m5_04_passage_back.png", Vector3(4.0, 1.35, -395.0), Vector3(4.0, 1.35, -416.5)],
]

# Cycle 3 genuine-viewpoint shots, into ../council/fixC/. Crew is
# restored to markers and unstaged for these; positions are relative
# to the live station/worksite bases (see _run_fixc_shots).
const FIXC_SHOTS: Array = [
	["fixc_01_deck_entry.png", "deck_entry"],
	["fixc_02_conversation_2m.png", "conversation"],
	["fixc_03_pilot_seat_window.png", "pilot_seat"],
	["fixc_04_station_approach.png", "station_approach"],
	["fixc_05_cargo_close.png", "cargo_close"],
	["fixc_06_eva_worker_close.png", "eva_close"],
	["fixc_07_deck_wall_closeup.png", "deck_wall"],
	["fixc_08_payload_bay.png", "payload_bay"],
]

var _main: Node = null
var _player: CharacterBody3D = null


func _initialize() -> void:
	_run()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _stage_crew_for_photo(camera_pos: Vector3) -> void:
	# Crew schedules glide them between markers over minutes, so a
	# deck photo taken late in a render run can find a crew member
	# standing on the camera. Stage all six in a row across the far
	# end of the deck (local z 10.4-11.5), facing the camera, holding
	# still for this one shot. The camera sits at the hatch end.
	var station_base: Vector3 = Vector3(0, 0, -400)
	var world: Node = _main.get_node_or_null("WorldManager")
	if world != null and world.has_method("get_loaded_location"):
		var station: Node = world.call("get_loaded_location", "meridian_station")
		if station is Node3D:
			station_base = (station as Node3D).global_position
	var row: Array = [
		Vector3(2.6, 0, 11.6), Vector3(3.4, 0, 11.6), Vector3(4.2, 0, 11.6),
		Vector3(5.0, 0, 11.6), Vector3(5.8, 0, 11.6), Vector3(3.0, 0, 10.8),
	]
	var index: int = 0
	for npc in get_nodes_in_group("npc"):
		if not (npc is Node3D):
			continue
		var staged: Vector3 = station_base + (row[index % row.size()] as Vector3)
		(npc as Node3D).global_position = staged
		npc.set("_photo_staged", true)
		npc.set("_has_target", false)
		npc.set("_target_position", staged)
		if npc.has_method("set_talking"):
			npc.call("set_talking", false)
		var to_cam: Vector3 = camera_pos - staged
		if Vector2(to_cam.x, to_cam.z).length() > 0.05:
			(npc as Node3D).rotation.y = atan2(-to_cam.x, -to_cam.z)
		index += 1


func _restore_crew_to_markers() -> void:
	# Undo shot 05 staging and shot 07 hiding: crew back on their
	# first markers, schedule running, so the fixC shots show the
	# deck as a player actually finds it.
	for npc in get_nodes_in_group("npc"):
		if not (npc is Node3D):
			continue
		(npc as Node3D).visible = true
		npc.set("_photo_staged", false)
		npc.set("_has_target", false)
		var markers: Array = npc.get("_markers")
		if markers is Array and markers.size() > 0 and markers[0] is Node3D:
			(npc as Node3D).global_position = (markers[0] as Node3D).global_position
			npc.set("_target_position", (markers[0] as Node3D).global_position)


func _fixc_camera(kind: String, station_base: Vector3, worksite_base: Vector3, cargo_base: Vector3) -> Array:
	match kind:
		"deck_entry":
			return [station_base + Vector3(5.0, 1.0, 7.6), station_base + Vector3(2.8, 0.9, 11.0)]
		"conversation":
			return [station_base + Vector3(2.6, 1.5, 7.4), station_base + Vector3(2.6, 1.4, 9.2)]
		"pilot_seat":
			return [Vector3(0.85, 0.25, -2.6), Vector3(0.0, 14.0, -160.0)]
		"station_approach":
			return [station_base + Vector3(16.0, 7.0, -32.0), station_base]
		"cargo_close":
			return [cargo_base + Vector3(8.0, 3.0, 8.0), cargo_base]
		"eva_close":
			return [worksite_base + Vector3(5.5, 2.2, 4.5), worksite_base + Vector3(1.85, 0.35, 0.55)]
		"deck_wall":
			return [station_base + Vector3(4.6, 1.2, 9.8), station_base + Vector3(2.1, 1.2, 9.8)]
		"payload_bay":
			return [Vector3(0.0, -1.9, 1.3), Vector3(0.9, -2.5, -0.8)]
	return [Vector3.ZERO, Vector3.ZERO]


func _run_fixc_shots(project_dir: String, mocap_rig: Node) -> void:
	var fixc_dir: String = project_dir.get_base_dir() + "/council/fixC"
	DirAccess.make_dir_recursive_absolute(fixc_dir)
	if mocap_rig != null and is_instance_valid(mocap_rig):
		mocap_rig.queue_free()
	_restore_crew_to_markers()
	await _frames(2)
	var world: Node = _main.get_node_or_null("WorldManager")
	var station_base: Vector3 = Vector3(0, 0, -400)
	var worksite_base: Vector3 = Vector3(-160, 60, -350)
	var cargo_base: Vector3 = Vector3(180, 40, -300)
	if world != null and world.has_method("get_loaded_location"):
		var st: Node = world.call("get_loaded_location", "meridian_station")
		if st is Node3D:
			station_base = (st as Node3D).global_position
		var ws: Node = world.call("get_loaded_location", "satellite_worksite")
		if ws is Node3D:
			worksite_base = (ws as Node3D).global_position
		var cg: Node = world.call("get_loaded_location", "kestrel_hauler")
		if cg is Node3D:
			cargo_base = (cg as Node3D).global_position
	for shot in FIXC_SHOTS:
		var file_name: String = str(shot[0])
		var pair: Array = _fixc_camera(str(shot[1]), station_base, worksite_base, cargo_base)
		var cam_pos: Vector3 = pair[0]
		var cam_target: Vector3 = pair[1]
		_player.global_position = cam_pos
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		if _player.get("camera") != null:
			(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
		_player.look_at(cam_target, Vector3.UP)
		await _frames(20)
		var image: Image = root.get_texture().get_image()
		var path: String = fixc_dir + "/" + file_name
		var err: Error = image.save_png(path)
		print("[SHOTS] %s -> %s (err=%d, %dx%d)" % [file_name, path, err, image.get_width(), image.get_height()])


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
	await _frames(5)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	# Output is the verification folder next to the project, regardless
	# of where the binary was launched from: resolve from project path.
	var project_dir: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	# res:// is the godot/ folder; verification/ sits beside it.
	var verify_dir: String = project_dir.get_base_dir() + "/verification"
	DirAccess.make_dir_recursive_absolute(verify_dir)
	for shot in SHOTS:
		var file_name: String = str(shot[0])
		var pos: Vector3 = shot[1]
		var target: Vector3 = shot[2]
		if file_name == "05_crew_social_deck.png":
			# The station drifts up to 2 m on its far-field rail, so
			# the deck camera must be placed relative to the station
			# node's actual position, not the nominal offset: a
			# fixed global position can land inside the left wall.
			var world2: Node = _main.get_node_or_null("WorldManager")
			if world2 != null and world2.has_method("get_loaded_location"):
				var st: Node = world2.call("get_loaded_location", "meridian_station")
				if st is Node3D:
					var base: Vector3 = (st as Node3D).global_position
					pos = base + Vector3(2.2, 1.0, 7.5)
					target = base + Vector3(5.0, 1.0, 11.2)
		_player.global_position = pos
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		if _player.get("camera") != null:
			(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
		_player.look_at(target, Vector3.UP)
		if file_name == "05_crew_social_deck.png":
			_stage_crew_for_photo(pos)
		# Let the player controller and shaders settle, then capture.
		await _frames(20)
		var image: Image = root.get_texture().get_image()
		var path: String = verify_dir + "/" + file_name
		var err: Error = image.save_png(path)
		print("[SHOTS] %s -> %s (err=%d, %dx%d)" % [file_name, path, err, image.get_width(), image.get_height()])
	# M4 shots: same teleport-and-look pattern as the main shots.
	for shot in M4_SHOTS:
		var m4_name: String = str(shot[0])
		_player.global_position = shot[1]
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		if _player.get("camera") != null:
			(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
		_player.look_at(shot[2], Vector3.UP)
		await _frames(20)
		var m4_image: Image = root.get_texture().get_image()
		var m4_path: String = verify_dir + "/" + m4_name
		var m4_err: Error = m4_image.save_png(m4_path)
		print("[SHOTS] %s -> %s (err=%d, %dx%d)" % [m4_name, m4_path, m4_err, m4_image.get_width(), m4_image.get_height()])
	# M5 shots: same teleport-and-look pattern, hatches open.
	var passage5: Node = _main.get("_passage") as Node
	if passage5 != null and passage5.has_method("set_mouth_open"):
		passage5.call("set_mouth_open", true, true)
		passage5.call("set_door_open", "deck", true, true)
	await _frames(5)
	for shot in M5_SHOTS:
		var m5_name: String = str(shot[0])
		_player.global_position = shot[1]
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		if _player.get("camera") != null:
			(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
		_player.look_at(shot[2], Vector3.UP)
		await _frames(20)
		var m5_image: Image = root.get_texture().get_image()
		var m5_path: String = verify_dir + "/" + m5_name
		var m5_err: Error = m5_image.save_png(m5_path)
		print("[SHOTS] %s -> %s (err=%d, %dx%d)" % [m5_name, m5_path, m5_err, m5_image.get_width(), m5_image.get_height()])
	if passage5 != null and passage5.has_method("reset_doors"):
		passage5.call("reset_doors")
	# M7 shots, into ../verification/: traffic on its lane, the
	# deck with the power issue dimming the strips, crew in
	# changed routine positions (unstaged, natural), and the
	# worksite with the module fault active.
	var dw7: Node = null
	var world7b: Node = _main.get_node_or_null("WorldManager")
	for dw_node in get_nodes_in_group("dynamic_world"):
		dw7 = dw_node
		break
	var director7: Node = root.get_node_or_null("EventDirector")
	if dw7 != null:
		dw7.call("set_traffic_distance_for_test", 0, 20.0)
		await _frames(2)
		var traffic7: Array = dw7.call("get_traffic_state")
		if not traffic7.is_empty():
			var craft_pos: Vector3 = traffic7[0].get("position", Vector3.ZERO)
			_player.global_position = craft_pos + Vector3(9.0, 4.0, 9.0)
			_player.velocity = Vector3.ZERO
			_player.rotation = Vector3.ZERO
			_player.look_at(craft_pos, Vector3.UP)
			await _frames(20)
			var img_t: Image = root.get_texture().get_image()
			var err_t: Error = img_t.save_png(verify_dir + "/m7_01_traffic.png")
			print("[SHOTS] m7_01_traffic.png -> %s (err=%d, %dx%d)" % [verify_dir + "/m7_01_traffic.png", err_t, img_t.get_width(), img_t.get_height()])
	if director7 != null:
		director7.call("trigger_event", "station_power_issue")
		await _frames(5)
		var st7b: Node = world7b.call("get_loaded_location", "meridian_station") if world7b != null and world7b.has_method("get_loaded_location") else null
		var base7: Vector3 = (st7b as Node3D).global_position if st7b is Node3D else Vector3(0, 0, -400)
		_player.global_position = base7 + Vector3(4.0, 1.0, 7.5)
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		_player.look_at(base7 + Vector3(4.0, 1.0, 11.2), Vector3.UP)
		await _frames(20)
		var img_p: Image = root.get_texture().get_image()
		var err_p: Error = img_p.save_png(verify_dir + "/m7_02_power_dim_deck.png")
		print("[SHOTS] m7_02_power_dim_deck.png -> %s (err=%d, %dx%d)" % [verify_dir + "/m7_02_power_dim_deck.png", err_p, img_p.get_width(), img_p.get_height()])
	# Crew routine: unstage, advance every schedule twice, then
	# freeze each crew member AT that step's marker for the
	# photo (the same _photo_staged convention shot 05 uses):
	# software-render frames run seconds long, so a live
	# schedule would timer-advance into a later step and put
	# Novak's secondary marker right in front of the camera
	# before the capture. The positions shown are the real
	# step-2 markers, not a posed row.
	_restore_crew_to_markers()
	for npc7 in get_nodes_in_group("npc"):
		if npc7.has_method("advance_schedule"):
			npc7.call("advance_schedule")
			npc7.call("advance_schedule")
	await _frames(40)
	for npc7 in get_nodes_in_group("npc"):
		if not (npc7 is Node3D):
			continue
		var target7: Vector3 = npc7.get("_target_position")
		(npc7 as Node3D).global_position = target7
		npc7.set("_photo_staged", true)
		npc7.set("_has_target", false)
		(npc7 as Node3D).rotation.y = 0.0
	var st7c: Node = world7b.call("get_loaded_location", "meridian_station") if world7b != null and world7b.has_method("get_loaded_location") else null
	var base7c: Vector3 = (st7c as Node3D).global_position if st7c is Node3D else Vector3(0, 0, -400)
	# High hatch-end camera looking down the deck: every
	# eye-level position inside the small deck stands within
	# ~1 m of some crew marker, so an eye-level shot films
	# the nearest suit's back. From just under the ceiling
	# the camera looks over the nearest crew member's head
	# and sees the whole routine spread.
	_player.global_position = base7c + Vector3(4.0, 2.3, 7.8)
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	_player.look_at(base7c + Vector3(4.0, 0.2, 11.2), Vector3.UP)
	await _frames(20)
	var img_r: Image = root.get_texture().get_image()
	var err_r: Error = img_r.save_png(verify_dir + "/m7_03_crew_routine.png")
	print("[SHOTS] m7_03_crew_routine.png -> %s (err=%d, %dx%d)" % [verify_dir + "/m7_03_crew_routine.png", err_r, img_r.get_width(), img_r.get_height()])
	if director7 != null:
		director7.call("trigger_event", "failed_module")
		await _frames(10)
		var ws7: Node = world7b.call("get_loaded_location", "satellite_worksite") if world7b != null and world7b.has_method("get_loaded_location") else null
		var wsbase: Vector3 = (ws7 as Node3D).global_position if ws7 is Node3D else Vector3(-160, 60, -350)
		_player.global_position = wsbase + Vector3(3.8, 1.8, 3.2)
		_player.velocity = Vector3.ZERO
		_player.rotation = Vector3.ZERO
		_player.look_at(wsbase + Vector3(1.6, 0.7, 0.55), Vector3.UP)
		await _frames(20)
		var img_w: Image = root.get_texture().get_image()
		var err_w: Error = img_w.save_png(verify_dir + "/m7_04_worksite_activity.png")
		print("[SHOTS] m7_04_worksite_activity.png -> %s (err=%d, %dx%d)" % [verify_dir + "/m7_04_worksite_activity.png", err_w, img_w.get_width(), img_w.get_height()])
	# 07: mocap mid-pose. A standalone suit rig (no NPC schedule logic
	# to fight the pose) playing the baked wave clip, frozen mid-gesture
	# on the social deck, facing the camera.
	var station_base7: Vector3 = Vector3(0, 0, -400)
	var world7: Node = _main.get_node_or_null("WorldManager")
	if world7 != null and world7.has_method("get_loaded_location"):
		var st7: Node = world7.call("get_loaded_location", "meridian_station")
		if st7 is Node3D:
			station_base7 = (st7 as Node3D).global_position
	# Hide the staged crew for this shot so one waving figure reads clearly.
	for npc in get_nodes_in_group("npc"):
		(npc as Node3D).visible = false
	var suit_scene: PackedScene = load("res://scenes/npc/suit_rig.tscn") as PackedScene
	var mocap_rig: Node = suit_scene.instantiate()
	root.add_child(mocap_rig)
	(mocap_rig as Node3D).global_position = station_base7 + Vector3(4.0, 0.0, 10.5)
	await _frames(5)
	var mocap_ap: AnimationPlayer = mocap_rig.call("animation_player") as AnimationPlayer
	if mocap_ap != null and mocap_ap.has_animation("wave"):
		mocap_ap.play("wave")
		mocap_ap.seek(1.2, true)
		mocap_ap.pause()
	_player.global_position = station_base7 + Vector3(4.0, 1.2, 8.0)
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	_player.look_at(station_base7 + Vector3(4.0, 1.5, 10.5), Vector3.UP)
	await _frames(1)
	var image7: Image = root.get_texture().get_image()
	var err7: Error = image7.save_png(verify_dir + "/07_mocap_midpose.png")
	print("[SHOTS] 07_mocap_midpose.png -> %s (err=%d, %dx%d)" % [verify_dir + "/07_mocap_midpose.png", err7, image7.get_width(), image7.get_height()])
	# 08: M2 close crew shot. Same rig, idle pose, camera 1.2 m in
	# front at head height: the face hint, gloves and pack detail
	# must read at conversation distance.
	if mocap_ap != null and mocap_ap.has_animation("idle_float"):
		mocap_ap.play("idle_float")
		mocap_ap.seek(0.8, true)
		mocap_ap.pause()
	_player.global_position = station_base7 + Vector3(4.0, 1.55, 9.3)
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	_player.look_at(station_base7 + Vector3(4.0, 1.6, 10.5), Vector3.UP)
	await _frames(1)
	var image8: Image = root.get_texture().get_image()
	var err8: Error = image8.save_png(verify_dir + "/08_m2_face_close.png")
	print("[SHOTS] 08_m2_face_close.png -> %s (err=%d, %dx%d)" % [verify_dir + "/08_m2_face_close.png", err8, image8.get_width(), image8.get_height()])
	await _run_fixc_shots(project_dir, mocap_rig)
	print("[SHOTS] done")
	quit(0)
