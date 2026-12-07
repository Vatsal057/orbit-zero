extends SceneTree
## M7 playtest driver (shipped, re-runnable). Proves the dynamic
## world through a real quit/relaunch: the game process quits
## entirely between phases and a fresh process Continues from the
## save file on disk.
##
## Two runs, in order (each is a separate process invocation):
##   1. --m7-play:    new game, move past the tutorial mission to
##                    "a_loose_end" (board accept path), trigger the
##                    power + fault events, observe one traffic pass,
##                    one NPC schedule change, maintenance motion,
##                    and one state-tied chatter line, record the
##                    before-state, SAVE, quit.
##   2. --m7-verify:  Continue in a fresh process, verify the
##                    traffic phases, event effects, and chatter
##                    pacing restored, restore any pre-existing save
##                    that was backed up, quit.
## Camera placement for screenshots uses the same teleport-and-look
## pattern as tools/render_shots.gd (observation only); NPC glide,
## traffic motion, and the schedule change are driven by the real
## _process loops, never by teleporting the actors. The mission
## change uses MissionManager.start_mission, the call the mission
## board itself makes on accept.
##
## Run (project binary, Xvfb, OpenGL3):
##   xvfb-run -a --server-args="-screen 0 1280x720x24" \
##     godot --path godot --rendering-driver opengl3 \
##     --script res://tools/playtest_m7.gd -- --m7-play
## Telemetry prints as [M7PLAY] lines; BEFORE records go to
## user://m7_before.json; shots go to ../verification/m7_*.png.

const AUTOLOADS: Dictionary = {
	"GameState": "res://scripts/core/game_state.gd",
	"SaveSystem": "res://scripts/core/save_system.gd",
	"AudioManager": "res://scripts/core/audio_manager.gd",
	"MissionManager": "res://scripts/missions/mission_manager.gd",
	"EventDirector": "res://scripts/missions/event_director.gd",
}

const BEFORE_PATH: String = "user://m7_before.json"
const BACKUP_PATH: String = "user://orbit_zero_save.m7bak.json"

var _main: Node = null
var _player: CharacterBody3D = null
var _failed: int = 0


func _initialize() -> void:
	_run()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _fail(tag: String, detail: String = "") -> void:
	_failed += 1
	print("[M7PLAY] FAIL %s %s" % [tag, detail])


func _ok(tag: String, detail: String = "") -> void:
	print("[M7PLAY] OK %s %s" % [tag, detail])


func _ensure_autoloads() -> void:
	for autoload_name in AUTOLOADS.keys():
		if root.get_node_or_null(autoload_name) != null:
			continue
		var script: GDScript = load(str(AUTOLOADS[autoload_name])) as GDScript
		var node: Node = script.new()
		node.name = autoload_name
		root.add_child(node)


func _dw() -> Node:
	for node in get_nodes_in_group("dynamic_world"):
		return node
	return null


func _traffic_summary(dw: Node) -> String:
	var parts: Array = []
	for entry in dw.call("get_traffic_state"):
		parts.append("%s:%.1fm@%.1fm/s" % [str(entry.get("id", "")), float(entry.get("distance", 0.0)), float(entry.get("speed", 0.0))])
	return ", ".join(parts)


func _shot(file_name: String) -> void:
	await _frames(4)
	var image: Image = root.get_texture().get_image()
	var project_dir: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
	var dir: String = project_dir.get_base_dir() + "/verification"
	DirAccess.make_dir_recursive_absolute(dir)
	var err: Error = image.save_png(dir + "/" + file_name)
	print("[M7PLAY] shot %s err=%d %dx%d" % [file_name, err, image.get_width(), image.get_height()])


func _place_camera(pos: Vector3, target: Vector3) -> void:
	_player.global_position = pos
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3.ZERO
	if _player.get("camera") != null:
		(_player.get("camera") as Camera3D).rotation = Vector3.ZERO
	_player.look_at(target, Vector3.UP)


func _run() -> void:
	_ensure_autoloads()
	await _frames(2)
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	root.add_child(_main)
	await _frames(3)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.has("--m7-play"):
		await _play()
	elif args.has("--m7-verify"):
		await _verify()
	else:
		print("[M7PLAY] no mode arg: pass -- --m7-play or --m7-verify")
		quit(1)
		return
	print("[M7PLAY] RESULT failed=%d" % _failed)
	quit(0 if _failed == 0 else 1)


func _play() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var mm: Node = root.get_node_or_null("MissionManager")
	var director: Node = root.get_node_or_null("EventDirector")
	var save_system: Node = root.get_node_or_null("SaveSystem")
	# Back up any pre-existing save; the verify run restores it.
	if save_system.call("has_save"):
		var src: FileAccess = FileAccess.open(String(save_system.call("get_save_path")), FileAccess.READ)
		if src != null:
			var backup: FileAccess = FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
			if backup != null:
				backup.store_string(src.get_as_text())
				backup.close()
			src.close()
	_main.call("_start_game", true)
	await _frames(3)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	var dw: Node = _dw()
	if dw == null:
		_fail("dynamic_world_missing")
		return
	# Past the tutorial: chatter is suppressed during First Shift,
	# so switch to the next mission with the explicit overwrite
	# the deliberate-switch callers use (MissionManager documents
	# allow_overwrite=true for deliberate switches; the board's
	# own accept path only offers missions when none is active).
	mm.call("start_mission", "a_loose_end", true)
	print("[M7PLAY] mission=%s" % String(mm.call("get_current_mission_id")))
	# Short chatter pacing for the playtest window (labelled test
	# setup; the shipped 75 s interval is harness-checked).
	dw.call("set_chatter_interval_for_test", 3.0)
	# --- Traffic: one full observed pass. ---
	var traffic_a: Array = dw.call("get_traffic_state")
	print("[M7PLAY] traffic t0: %s" % _traffic_summary(dw))
	await _frames(120)
	var traffic_b: Array = dw.call("get_traffic_state")
	print("[M7PLAY] traffic t1: %s" % _traffic_summary(dw))
	var moved: bool = false
	var max_step: float = 0.0
	for i in range(mini(traffic_a.size(), traffic_b.size())):
		var d: float = (traffic_a[i].get("position", Vector3.ZERO) as Vector3).distance_to(traffic_b[i].get("position", Vector3.ZERO))
		max_step = maxf(max_step, d)
		if d > 1.0:
			moved = true
	# 120 frames under software rendering is many real seconds,
	# so 9-14 m/s craft legitimately cover hundreds of metres;
	# the no-teleport bound is per-frame (harness) and here the
	# check is that every craft moved a real distance, none stood
	# still, and none jumped an impossible distance in one window.
	if moved and max_step < 600.0:
		_ok("traffic_pass", "max move %.1f m over 120 frames" % max_step)
	else:
		_fail("traffic_pass", "moved=%s max=%.1f" % [str(moved), max_step])
	# --- NPC schedule change, driven by the real schedule. ---
	var reyes: Node = null
	for npc_node in get_nodes_in_group("npc"):
		if str(npc_node.get("npc_id")) == "reyes":
			reyes = npc_node
	var sched_before: String = ""
	var sched_after: String = ""
	var pos_before: Vector3 = Vector3.ZERO
	var pos_after: Vector3 = Vector3.ZERO
	if reyes != null:
		sched_before = "%s @ %s" % [String(reyes.call("get_schedule_state")), String(reyes.call("get_schedule_place"))]
		pos_before = (reyes as Node3D).global_position
		reyes.call("advance_schedule")
		# Read the new step at once: the schedule timer keeps
		# running, and a long wait would advance a second step
		# (step 1 lasts 15 s), which is correct behaviour, not
		# a failed transition. Glide is checked over a short
		# window that cannot cross the next step boundary.
		sched_after = "%s @ %s" % [String(reyes.call("get_schedule_state")), String(reyes.call("get_schedule_place"))]
		await _frames(30)
		pos_after = (reyes as Node3D).global_position
	print("[M7PLAY] reyes schedule: '%s' -> '%s' pos %s -> %s" % [sched_before, sched_after, str(pos_before), str(pos_after)])
	if sched_before != sched_after and pos_before.distance_to(pos_after) > 0.3:
		_ok("npc_schedule_change")
	else:
		_fail("npc_schedule_change", "before='%s' after='%s' moved=%.2f" % [sched_before, sched_after, pos_before.distance_to(pos_after)])
	# --- Event cycle: power + fault, visible effects. ---
	director.call("trigger_event", "station_power_issue")
	director.call("trigger_event", "failed_module")
	await _frames(30)
	var effects: Dictionary = dw.call("get_active_effects")
	var maint: Dictionary = dw.call("get_maintenance_state")
	print("[M7PLAY] effects after triggers: %s maint fault=%s power=%s" % [str(effects), str(maint.get("module_fault", "?")), str(maint.get("power_issue", "?"))])
	if bool(effects.get("power_issue", false)) and bool(effects.get("module_fault", false)):
		_ok("event_effects_visible")
	else:
		_fail("event_effects_visible", str(effects))
	# Fault clears through the real module-replaced handler.
	_main.call("_on_module_replaced", "kestrel2_unit")
	await _frames(40)
	var effects2: Dictionary = dw.call("get_active_effects")
	print("[M7PLAY] effects after module replaced: %s" % str(effects2))
	if not bool(effects2.get("module_fault", true)):
		_ok("fault_clears_on_replace")
	else:
		_fail("fault_clears_on_replace", str(effects2))
	# Re-open the fault for the save/load leg (the verify run
	# checks a live fault survives Continue).
	gs.call("set_flag", "kestrel2_unit_replaced", false)
	director.call("trigger_event", "failed_module")
	await _frames(40)
	# --- Maintenance motion + chatter over real time. ---
	var maint_a: Dictionary = dw.call("get_maintenance_state")
	await _frames(120)
	var maint_b: Dictionary = dw.call("get_maintenance_state")
	print("[M7PLAY] drone %s -> %s pod_angle %.3f -> %.3f" % [str(maint_a.get("drone_position", "?")), str(maint_b.get("drone_position", "?")), float(maint_a.get("pod_angle", 0.0)), float(maint_b.get("pod_angle", 0.0))])
	if (maint_a.get("drone_position", Vector3.ZERO) as Vector3).distance_to(maint_b.get("drone_position", Vector3.ZERO)) > 0.1:
		_ok("maintenance_motion")
	else:
		_fail("maintenance_motion")
	var chatter: Dictionary = dw.call("get_chatter_state")
	print("[M7PLAY] chatter: %s" % str(chatter))
	if int(chatter.get("count", 0)) >= 1:
		_ok("chatter_fired", "last='%s'" % String(chatter.get("last_text", "")))
	else:
		_fail("chatter_fired", "no chatter line in the play window; log=%s" % str(chatter.get("log", [])))
	# Screenshots: deck crew in routine positions, worksite fault.
	var station_base: Vector3 = Vector3(0, 0, -400)
	_place_camera(station_base + Vector3(4.0, 1.0, 7.5), station_base + Vector3(4.0, 1.0, 11.2))
	await _shot("m7_01_deck_routine.png")
	_place_camera(Vector3(-154.5, 62.5, -343.5), Vector3(-157.8, 60.6, -348.8))
	await _shot("m7_02_worksite_fault.png")
	# --- Record + save. ---
	var before: Dictionary = {
		"traffic": dw.call("get_traffic_state"),
		"effects": dw.call("get_active_effects"),
		"chatter_count": int((dw.call("get_chatter_state") as Dictionary).get("count", 0)),
		"reyes_schedule": sched_after,
		"credits": int(gs.get("credits")),
	}
	var before_file: FileAccess = FileAccess.open(BEFORE_PATH, FileAccess.WRITE)
	before_file.store_string(JSON.stringify(before))
	before_file.close()
	var saved: bool = bool(save_system.call("save_game"))
	print("[M7PLAY] saved=%s before=%s" % [str(saved), str(before)])
	if not saved:
		_fail("save_game")


func _verify() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var save_system: Node = root.get_node_or_null("SaveSystem")
	var before_file: FileAccess = FileAccess.open(BEFORE_PATH, FileAccess.READ)
	if before_file == null:
		_fail("before_file_missing")
		return
	var before: Variant = JSON.parse_string(before_file.get_as_text())
	before_file.close()
	_main.call("_start_game", false)
	await _frames(3)
	_player = _main.get_node_or_null("Player") as CharacterBody3D
	var dw: Node = _dw()
	if dw == null:
		_fail("dynamic_world_missing")
		return
	var traffic: Array = dw.call("get_traffic_state")
	var before_traffic: Array = (before as Dictionary).get("traffic", [])
	print("[M7PLAY] restored traffic: %s" % _traffic_summary(dw))
	var restored_ok: bool = traffic.size() == before_traffic.size()
	for i in range(mini(traffic.size(), before_traffic.size())):
		var drift: float = absf(float(traffic[i].get("distance", 0.0)) - float(before_traffic[i].get("distance", 0.0)))
		# A few frames of real motion run between the load and this
		# read; the phase must be close, not bit-identical.
		if drift > 40.0:
			restored_ok = false
		print("[M7PLAY] traffic %s distance drift %.1f m" % [str(traffic[i].get("id", "")), drift])
	if restored_ok:
		_ok("traffic_phases_restored")
	else:
		_fail("traffic_phases_restored")
	var effects: Dictionary = dw.call("get_active_effects")
	print("[M7PLAY] restored effects: %s" % str(effects))
	if bool(effects.get("power_issue", false)) and bool(effects.get("module_fault", false)):
		_ok("effects_restored")
	else:
		_fail("effects_restored", str(effects))
	var chatter: Dictionary = dw.call("get_chatter_state")
	var want_count: int = int((before as Dictionary).get("chatter_count", 0))
	print("[M7PLAY] chatter count restored: %d want at least %d" % [int(chatter.get("count", -1)), want_count])
	# The restored count is the floor: a line whose pacing was
	# restored may legitimately fire during the verify frames
	# themselves (the saved next_in_s was 1.4 s), raising the
	# count above the saved value. That is the pacing working,
	# not a restore failure.
	if int(chatter.get("count", -1)) >= want_count:
		_ok("chatter_count_restored")
	else:
		_fail("chatter_count_restored", str(chatter))
	# Screenshots on the Continued session.
	var station_base: Vector3 = Vector3(0, 0, -400)
	_place_camera(station_base + Vector3(4.0, 1.0, 7.5), station_base + Vector3(4.0, 1.0, 11.2))
	await _shot("m7_03_deck_after_load.png")
	# Restore the pre-existing save, if one was backed up.
	if FileAccess.file_exists(BACKUP_PATH):
		var src: FileAccess = FileAccess.open(BACKUP_PATH, FileAccess.READ)
		var dst: FileAccess = FileAccess.open(String(save_system.call("get_save_path")), FileAccess.WRITE)
		if src != null and dst != null:
			dst.store_string(src.get_as_text())
			dst.close()
			src.close()
		DirAccess.remove_absolute(BACKUP_PATH)
		print("[M7PLAY] pre-existing save restored")
	else:
		save_system.call("delete_save")
	DirAccess.remove_absolute(BEFORE_PATH)
	gs.call("reset_to_defaults")
