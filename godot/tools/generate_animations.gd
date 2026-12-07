extends SceneTree
## Generates the saved astronaut AnimationLibrary.
##
## Run once (and re-run after editing the poses below) with the pinned
## Godot 4.7.2 binary, from ~/workspace/orbit-zero-game/:
##   tools/Godot_v4.7.2-stable_linux.x86_64 --headless --path godot \
##     --script res://tools/generate_animations.gd
## Output: res://assets/animations/astronaut_library.res
## Track paths are relative to the SuitRig node (the AnimationPlayer's
## root_node is set to the rig by suit_rig.gd). Rotations are Euler
## degrees in the pose tables, converted to quaternions here. The suit
## faces -Z: +X rotation swings a hanging limb forward (-Z), -X swings
## it back (+Z); for the left arm -Z rotation swings it outward, for
## the right arm +Z swings it outward.
##
## Motion capture: if res://tools/mocap_sources/mocap_poses.json exists
## (built by tools/bake_mocap.py from Bandai Namco Research BVH data,
## CC BY-NC 4.0), the glide/talk/react/wave clips are REPLACED by the
## baked mocap tracks and reach_inspect is added. idle_float stays
## procedural: the dataset has no idle clip. If the JSON is absent,
## the library is fully procedural, exactly as before.

const OUT_PATH: String = "res://assets/animations/astronaut_library.res"

# Neutral pose, in degrees: arms hang at the sides, slightly out,
# elbows a little bent, knees a little bent, as a suit floats.
const NEUTRAL: Dictionary = {
	"Hips/TorsoPivot": Vector3(0, 0, 0),
	"Hips/HeadPivot": Vector3(0, 0, 0),
	"Hips/ShoulderL": Vector3(8, 0, -12),
	"Hips/ShoulderL/ElbowL": Vector3(-18, 0, 0),
	"Hips/ShoulderR": Vector3(8, 0, 12),
	"Hips/ShoulderR/ElbowR": Vector3(-18, 0, 0),
	"Hips/HipL": Vector3(0, 0, 0),
	"Hips/HipL/KneeL": Vector3(6, 0, 0),
	"Hips/HipR": Vector3(0, 0, 0),
	"Hips/HipR/KneeR": Vector3(6, 0, 0),
}


func _initialize() -> void:
	var lib: AnimationLibrary = AnimationLibrary.new()
	lib.add_animation("idle_float", _make_idle_float())
	lib.add_animation("glide", _make_glide())
	lib.add_animation("talk", _make_talk())
	lib.add_animation("react", _make_react())
	lib.add_animation("wave", _make_wave())
	_apply_mocap(lib)
	var dir: String = OUT_PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var err: Error = ResourceSaver.save(lib, OUT_PATH)
	print("[ANIM] saved %s err=%d animations=%s" % [OUT_PATH, err, str(lib.get_animation_list())])
	# Reload and prove the file parses back with its tracks intact.
	var reloaded: AnimationLibrary = load(OUT_PATH) as AnimationLibrary
	if reloaded != null:
		for anim_name in reloaded.get_animation_list():
			var anim: Animation = reloaded.get_animation(anim_name)
			print("[ANIM] %s length=%.2f tracks=%d loop=%d" % [anim_name, anim.length, anim.get_track_count(), anim.loop_mode])
	quit(0 if err == OK else 1)


func _quat(degrees: Vector3) -> Quaternion:
	return Basis.from_euler(Vector3(
		deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z)
	)).get_rotation_quaternion()


func _apply_mocap(lib: AnimationLibrary) -> void:
	# Baked mocap tracks (quaternions) from bake_mocap.py. Each entry
	# replaces the procedural clip of the same name, or adds a new one.
	# The JSON is data only: rotation keys as [x, y, z, w] arrays.
	var json_path: String = "res://tools/mocap_sources/mocap_poses.json"
	if not FileAccess.file_exists(json_path):
		print("[ANIM] no mocap JSON, library stays procedural")
		return
	var file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		print("[ANIM] could not open mocap JSON")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		print("[ANIM] mocap JSON did not parse as a Dictionary")
		return
	var animations: Variant = (parsed as Dictionary).get("animations", {})
	if not (animations is Dictionary):
		return
	for anim_name in (animations as Dictionary).keys():
		var entry: Variant = (animations as Dictionary)[anim_name]
		if not (entry is Dictionary):
			continue
		var anim: Animation = Animation.new()
		anim.length = float((entry as Dictionary).get("length", 1.0))
		anim.loop_mode = Animation.LOOP_LINEAR if String((entry as Dictionary).get("loop_mode", "")) == "linear" else Animation.LOOP_NONE
		var tracks: Variant = (entry as Dictionary).get("tracks", {})
		if tracks is Dictionary:
			for track_path in (tracks as Dictionary).keys():
				var keys: Variant = (tracks as Dictionary)[track_path]
				if not (keys is Array):
					continue
				var is_position: bool = String(track_path).ends_with(":position")
				var track: int = anim.add_track(Animation.TYPE_POSITION_3D if is_position else Animation.TYPE_ROTATION_3D)
				if is_position:
					anim.track_set_path(track, NodePath(track_path))
				else:
					anim.track_set_path(track, NodePath(String(track_path) + ":rotation"))
				for key in keys:
					if not (key is Array) or (key as Array).size() < 2:
						continue
					var values: Variant = (key as Array)[1]
					if is_position:
						anim.track_insert_key(track, float((key as Array)[0]), Vector3(float(values[0]), float(values[1]), float(values[2])))
					else:
						anim.track_insert_key(track, float((key as Array)[0]), Quaternion(float(values[0]), float(values[1]), float(values[2]), float(values[3])))
		if lib.has_animation(anim_name):
			lib.remove_animation(anim_name)
		lib.add_animation(anim_name, anim)
		print("[ANIM] mocap clip %s <- %s length=%.2f loop=%d" % [anim_name, String((entry as Dictionary).get("source_file", "?")), anim.length, anim.loop_mode])


func _add_rot_track(anim: Animation, path: String, keys: Array) -> void:
	var track: int = anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath(path + ":rotation"))
	for key in keys:
		anim.track_insert_key(track, float(key[0]), _quat(key[1] as Vector3))


func _pose_track(anim: Animation, path: String, frames: Array) -> void:
	# frames: Array of [time, euler_degrees]; missing paths fall back
	# to NEUTRAL at the same times so every pose is fully keyed.
	var keys: Array = []
	for frame in frames:
		keys.append([float(frame[0]), frame[1] as Vector3])
	_add_rot_track(anim, path, keys)


func _full_pose_frames(anim: Animation, frames_by_path: Dictionary, times: Array) -> void:
	for path in NEUTRAL.keys():
		var frames: Array = []
		if frames_by_path.has(path):
			frames = frames_by_path[path]
		else:
			for t in times:
				frames.append([float(t), NEUTRAL[path] as Vector3])
		_pose_track(anim, path, frames)


func _hips_track(anim: Animation, keys: Array) -> void:
	var track: int = anim.add_track(Animation.TYPE_POSITION_3D)
	anim.track_set_path(track, NodePath("Hips:position"))
	for key in keys:
		anim.track_insert_key(track, float(key[0]), key[1] as Vector3)


func _make_idle_float() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 3.2
	anim.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, 0.8, 1.6, 2.4, 3.2]
	_full_pose_frames(anim, {
		"Hips/TorsoPivot": [[0, Vector3(2, 0, 1)], [0.8, Vector3(-2, 0, -1)], [1.6, Vector3(2, 0, 1)], [2.4, Vector3(-2, 0, -1)], [3.2, Vector3(2, 0, 1)]],
		"Hips/HeadPivot": [[0, Vector3(3, 0, 0)], [0.8, Vector3(-2, 25, 0)], [1.6, Vector3(4, -15, 0)], [2.4, Vector3(0, 10, 0)], [3.2, Vector3(3, 0, 0)]],
		"Hips/ShoulderL": [[0, Vector3(6, 0, -12)], [0.8, Vector3(10, 0, -18)], [1.6, Vector3(4, 0, -10)], [2.4, Vector3(8, 0, -16)], [3.2, Vector3(6, 0, -12)]],
		"Hips/ShoulderL/ElbowL": [[0, Vector3(-20, 0, 0)], [0.8, Vector3(-28, 0, 0)], [1.6, Vector3(-16, 0, 0)], [2.4, Vector3(-24, 0, 0)], [3.2, Vector3(-20, 0, 0)]],
		"Hips/ShoulderR": [[0, Vector3(6, 0, 12)], [0.8, Vector3(4, 0, 10)], [1.6, Vector3(9, 0, 18)], [2.4, Vector3(5, 0, 14)], [3.2, Vector3(6, 0, 12)]],
		"Hips/ShoulderR/ElbowR": [[0, Vector3(-20, 0, 0)], [0.8, Vector3(-16, 0, 0)], [1.6, Vector3(-26, 0, 0)], [2.4, Vector3(-20, 0, 0)], [3.2, Vector3(-20, 0, 0)]],
		"Hips/HipL": [[0, Vector3(2, 0, 0)], [0.8, Vector3(-3, 0, 0)], [1.6, Vector3(2, 0, 0)], [2.4, Vector3(-2, 0, 0)], [3.2, Vector3(2, 0, 0)]],
		"Hips/HipL/KneeL": [[0, Vector3(8, 0, 0)], [0.8, Vector3(12, 0, 0)], [1.6, Vector3(6, 0, 0)], [2.4, Vector3(10, 0, 0)], [3.2, Vector3(8, 0, 0)]],
		"Hips/HipR": [[0, Vector3(-3, 0, 0)], [0.8, Vector3(2, 0, 0)], [1.6, Vector3(-2, 0, 0)], [2.4, Vector3(2, 0, 0)], [3.2, Vector3(-3, 0, 0)]],
		"Hips/HipR/KneeR": [[0, Vector3(12, 0, 0)], [0.8, Vector3(6, 0, 0)], [1.6, Vector3(10, 0, 0)], [2.4, Vector3(8, 0, 0)], [3.2, Vector3(12, 0, 0)]],
	}, times)
	_hips_track(anim, [[0, Vector3(0, 0.95, 0)], [0.8, Vector3(0, 0.98, 0)], [1.6, Vector3(0, 0.95, 0)], [2.4, Vector3(0, 0.92, 0)], [3.2, Vector3(0, 0.95, 0)]])
	return anim


func _make_glide() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 1.6
	anim.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, 0.8, 1.6]
	_full_pose_frames(anim, {
		"Hips/TorsoPivot": [[0, Vector3(8, 0, 0)], [0.8, Vector3(10, 0, 0)], [1.6, Vector3(8, 0, 0)]],
		"Hips/HeadPivot": [[0, Vector3(-4, 0, 0)], [0.8, Vector3(-6, 8, 0)], [1.6, Vector3(-4, 0, 0)]],
		# Left arm trails behind; right arm reaches forward to a handrail.
		"Hips/ShoulderL": [[0, Vector3(-25, 0, -16)], [0.8, Vector3(-28, 0, -18)], [1.6, Vector3(-25, 0, -16)]],
		"Hips/ShoulderL/ElbowL": [[0, Vector3(-10, 0, 0)], [0.8, Vector3(-12, 0, 0)], [1.6, Vector3(-10, 0, 0)]],
		"Hips/ShoulderR": [[0, Vector3(58, 0, 14)], [0.8, Vector3(64, 0, 14)], [1.6, Vector3(58, 0, 14)]],
		"Hips/ShoulderR/ElbowR": [[0, Vector3(-20, 0, 0)], [0.8, Vector3(-24, 0, 0)], [1.6, Vector3(-20, 0, 0)]],
		"Hips/HipL": [[0, Vector3(-18, 0, 0)], [0.8, Vector3(-20, 0, 0)], [1.6, Vector3(-18, 0, 0)]],
		"Hips/HipL/KneeL": [[0, Vector3(25, 0, 0)], [0.8, Vector3(28, 0, 0)], [1.6, Vector3(25, 0, 0)]],
		"Hips/HipR": [[0, Vector3(-22, 0, 0)], [0.8, Vector3(-18, 0, 0)], [1.6, Vector3(-22, 0, 0)]],
		"Hips/HipR/KneeR": [[0, Vector3(28, 0, 0)], [0.8, Vector3(24, 0, 0)], [1.6, Vector3(28, 0, 0)]],
	}, times)
	_hips_track(anim, [[0, Vector3(0, 0.97, 0)], [0.8, Vector3(0, 0.99, 0)], [1.6, Vector3(0, 0.97, 0)]])
	return anim


func _make_talk() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 2.4
	anim.loop_mode = Animation.LOOP_LINEAR
	var times: Array = [0.0, 0.6, 1.2, 1.8, 2.4]
	_full_pose_frames(anim, {
		"Hips/TorsoPivot": [[0, Vector3(3, 0, 0)], [0.6, Vector3(5, 0, 1)], [1.2, Vector3(2, 0, 0)], [1.8, Vector3(5, 0, -1)], [2.4, Vector3(3, 0, 0)]],
		"Hips/HeadPivot": [[0, Vector3(0, 0, 0)], [0.6, Vector3(6, -8, 0)], [1.2, Vector3(0, 6, 0)], [1.8, Vector3(8, 0, 0)], [2.4, Vector3(0, 0, 0)]],
		# Right hand gestures; left arm stays relaxed.
		"Hips/ShoulderR": [[0, Vector3(20, 0, 14)], [0.6, Vector3(55, 0, 16)], [1.2, Vector3(30, 0, 14)], [1.8, Vector3(60, 0, 16)], [2.4, Vector3(20, 0, 14)]],
		"Hips/ShoulderR/ElbowR": [[0, Vector3(-30, 0, 0)], [0.6, Vector3(-55, 0, 0)], [1.2, Vector3(-35, 0, 0)], [1.8, Vector3(-60, 0, 0)], [2.4, Vector3(-30, 0, 0)]],
	}, times)
	_hips_track(anim, [[0, Vector3(0, 0.95, 0)], [1.2, Vector3(0, 0.96, 0)], [2.4, Vector3(0, 0.95, 0)]])
	return anim


func _make_react() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 0.9
	anim.loop_mode = Animation.LOOP_NONE
	var times: Array = [0.0, 0.25, 0.6, 0.9]
	var neutral_at: Dictionary = {}
	for path in NEUTRAL.keys():
		neutral_at[path] = NEUTRAL[path]
	_full_pose_frames(anim, {
		"Hips/TorsoPivot": [[0, NEUTRAL["Hips/TorsoPivot"]], [0.25, Vector3(-10, 0, 0)], [0.6, Vector3(-6, 0, 0)], [0.9, NEUTRAL["Hips/TorsoPivot"]]],
		"Hips/HeadPivot": [[0, NEUTRAL["Hips/HeadPivot"]], [0.25, Vector3(-8, 0, 0)], [0.6, Vector3(-4, 0, 0)], [0.9, NEUTRAL["Hips/HeadPivot"]]],
		"Hips/ShoulderL": [[0, NEUTRAL["Hips/ShoulderL"]], [0.25, Vector3(-15, 0, -35)], [0.6, Vector3(-8, 0, -25)], [0.9, NEUTRAL["Hips/ShoulderL"]]],
		"Hips/ShoulderL/ElbowL": [[0, NEUTRAL["Hips/ShoulderL/ElbowL"]], [0.25, Vector3(-40, 0, 0)], [0.6, Vector3(-30, 0, 0)], [0.9, NEUTRAL["Hips/ShoulderL/ElbowL"]]],
		"Hips/ShoulderR": [[0, NEUTRAL["Hips/ShoulderR"]], [0.25, Vector3(-15, 0, 35)], [0.6, Vector3(-8, 0, 25)], [0.9, NEUTRAL["Hips/ShoulderR"]]],
		"Hips/ShoulderR/ElbowR": [[0, NEUTRAL["Hips/ShoulderR/ElbowR"]], [0.25, Vector3(-40, 0, 0)], [0.6, Vector3(-30, 0, 0)], [0.9, NEUTRAL["Hips/ShoulderR/ElbowR"]]],
		"Hips/HipL/KneeL": [[0, NEUTRAL["Hips/HipL/KneeL"]], [0.25, Vector3(15, 0, 0)], [0.6, Vector3(10, 0, 0)], [0.9, NEUTRAL["Hips/HipL/KneeL"]]],
		"Hips/HipR/KneeR": [[0, NEUTRAL["Hips/HipR/KneeR"]], [0.25, Vector3(15, 0, 0)], [0.6, Vector3(10, 0, 0)], [0.9, NEUTRAL["Hips/HipR/KneeR"]]],
	}, times)
	_hips_track(anim, [[0, Vector3(0, 0.95, 0)], [0.25, Vector3(0, 0.95, 0.15)], [0.6, Vector3(0, 0.95, 0.08)], [0.9, Vector3(0, 0.95, 0)]])
	return anim


func _make_wave() -> Animation:
	var anim: Animation = Animation.new()
	anim.length = 1.8
	anim.loop_mode = Animation.LOOP_NONE
	var times: Array = [0.0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8]
	_full_pose_frames(anim, {
		"Hips/HeadPivot": [[0, Vector3(0, 0, 0)], [0.3, Vector3(0, 0, 5)], [0.6, Vector3(0, 0, 5)], [0.9, Vector3(0, 0, 5)], [1.2, Vector3(0, 0, 5)], [1.5, Vector3(0, 0, 0)], [1.8, Vector3(0, 0, 0)]],
		# Right arm raises overhead (Z swing) and waves side to side,
		# then comes back down to neutral by the last key.
		"Hips/ShoulderR": [[0, NEUTRAL["Hips/ShoulderR"]], [0.3, Vector3(10, 0, 150)], [0.6, Vector3(10, 0, 172)], [0.9, Vector3(10, 0, 150)], [1.2, Vector3(10, 0, 172)], [1.5, Vector3(10, 0, 150)], [1.8, NEUTRAL["Hips/ShoulderR"]]],
		"Hips/ShoulderR/ElbowR": [[0, NEUTRAL["Hips/ShoulderR/ElbowR"]], [0.3, Vector3(-15, 0, 0)], [0.6, Vector3(-15, 0, 0)], [0.9, Vector3(-15, 0, 0)], [1.2, Vector3(-15, 0, 0)], [1.5, Vector3(-15, 0, 0)], [1.8, NEUTRAL["Hips/ShoulderR/ElbowR"]]],
	}, times)
	_hips_track(anim, [[0, Vector3(0, 0.95, 0)], [0.9, Vector3(0, 0.97, 0)], [1.8, Vector3(0, 0.95, 0)]])
	return anim
