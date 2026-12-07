extends Node
## Photo capture helper (Module D). No thumbnail file is written: a photo
## stores label / location / time only (see WIRING_D.txt). capture_photo()
## appends the entry to GameState.photo_log and plays the shutter SFX.
## The integrator can instance this node once, or preload the script and
## call capture_photo() on an instance; it has no scene of its own.

func capture_photo(label: String, location: String = "") -> Dictionary:
	var entry: Dictionary = {
		"label": label,
		"location": location,
		"time_unix": int(Time.get_unix_time_from_system()),
		"time": Time.get_datetime_string_from_system(false, true),
	}
	# Save a real image file alongside the log entry so the tablet Photos
	# tab can show the actual shot (Doc 05.5). Best effort: headless
	# runs without a rendered viewport simply keep the text entry.
	var file_path: String = _save_viewport_png(int(entry["time_unix"]))
	if not file_path.is_empty():
		entry["file"] = file_path
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("add_photo"):
		game_state.call("add_photo", entry)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "camera_shutter")
	return entry


func _save_viewport_png(time_unix: int) -> String:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return ""
	# Headless runs have no rendered viewport texture; asking for its
	# image errors in the dummy texture storage, so skip file saving.
	if DisplayServer.get_name() == "headless":
		return ""
	if viewport.get_visible_rect().size == Vector2.ZERO:
		return ""
	var texture: Texture2D = viewport.get_texture()
	if texture == null or not texture.get_rid().is_valid():
		return ""
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return ""
	var dir: String = "user://orbit_zero_photos"
	if not DirAccess.dir_exists_absolute(dir):
		var err: Error = DirAccess.make_dir_recursive_absolute(dir)
		if err != OK:
			return ""
	var file_path: String = "%s/photo_%d.png" % [dir, time_unix]
	if image.save_png(file_path) != OK:
		return ""
	return file_path
