extends Control
## Title screen (Module D). Signals only — the integrator / UIManager decides
## what New Game / Continue actually do.
##
## U4: the title Settings overlay is standalone. It neither starts nor
## resets a game, and it never calls SaveSystem.save_game() (which
## would overwrite a prior save with fresh-boot defaults). On open it
## loads the saved settings from the save file, if one exists, so the
## panel shows the saved values. Each change applies live and is
## merged into the existing save file — settings keys only, never
## fuel or key bindings — so Continue loads the prior save with
## only those settings changed. With no save file the changes last
## for the session and are kept when a game is saved.
## U5/U30: How to Play is scrollable with a pinned Close button and
## is rebuilt from the live key bindings on every open, in plain
## player-facing language. T10: Quit warns when title settings were
## changed and there is no save file to keep them in.

signal new_game_requested
signal continue_requested
signal settings_requested

const InputSetupScript: GDScript = preload("res://scripts/core/input_setup.gd")

const DEFAULT_CONTROLS_TEXT: String = """Move: W / S (forward / back), A / D (left / right)
Up / Down: Space / Ctrl or C
Roll: Q / E
Brake (stop drift): Shift
Grab / Release: F or left mouse button
Throw: G or right mouse button
Secure object: R
Interact / Use: T or middle mouse button
Push off (braced, or facing a wall): Space
Mission tablet: Tab
Take photo: P
Flashlight: L
EVA tether: V
Pause: Esc
Look: mouse. Thrust trim: mouse wheel.

Turning does not redirect your drift. To stop, hold Brake. To cross the cabin, push off a wall: auto-brake stays off briefly after a push-off. Hold Grab beside a handrail and use forward/back to slide along it."""

# Settings keys the title overlay may change and persist. "fuel" and
# "key_bindings" are deliberately excluded: merging them would
# overwrite saved progress state with fresh-boot values.
const SETTINGS_KEYS: Array[String] = [
	"sensitivity", "thrust_accel", "auto_brake", "reduced_motion",
	"volume_db", "touch_controls_enabled", "high_contrast",
	"seated_mode", "stabilisation", "rotation_speed", "music_enabled",
]

const ACTION_LABELS: Dictionary = {
	"move_forward": "Thrust forward",
	"move_back": "Thrust back",
	"move_left": "Thrust left",
	"move_right": "Thrust right",
	"move_up": "Thrust up / push off",
	"move_down": "Thrust down",
	"roll_left": "Roll left",
	"roll_right": "Roll right",
	"brake": "Brake (stop drift)",
	"grab": "Grab / release",
	"throw": "Throw held object",
	"secure": "Secure held object",
	"interact": "Interact / use",
	"use_tablet": "Open / close tablet",
	"pause": "Pause",
	"photo": "Take photo",
	"toggle_flashlight": "Flashlight",
	"eva_tether": "EVA tether",
	"toggle_auto_brake": "Toggle auto-brake",
	"push_object": "Push object",
	"pull_object": "Pull object",
	"held_rotate_up": "Rotate held object up",
	"held_rotate_down": "Rotate held object down",
	"held_rotate_left": "Rotate held object left",
	"held_rotate_right": "Rotate held object right",
	"cycle_camera": "Cycle camera",
}

const CONTROL_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"move_up", "move_down", "roll_left", "roll_right", "brake",
	"grab", "throw", "secure", "interact", "use_tablet", "pause",
	"photo", "toggle_flashlight", "eva_tether", "toggle_auto_brake",
	"push_object", "pull_object", "held_rotate_up", "held_rotate_down",
	"held_rotate_left", "held_rotate_right", "cycle_camera",
]

@onready var _continue_button: Button = $CenterContainer/MainVBox/ContinueButton
@onready var _how_to_overlay: CenterContainer = $HowToOverlay
@onready var _controls_label: Label = $HowToOverlay/HowToPanel/HowToVBox/ControlsLabel

var _settings_overlay: CenterContainer = null
var _settings_vbox: VBoxContainer = null
var _settings_note: Label = null
var _settings_close_button: Button = null
var _title_settings_changed: bool = false
var _quit_confirm: CenterContainer = null
var _how_to_scroll: ScrollContainer = null


func _ready() -> void:
	$CenterContainer/MainVBox/NewGameButton.pressed.connect(_on_new_game)
	$CenterContainer/MainVBox/ContinueButton.pressed.connect(_on_continue)
	$CenterContainer/MainVBox/HowToPlayButton.pressed.connect(_on_how_to_play)
	$CenterContainer/MainVBox/SettingsButton.pressed.connect(_on_settings)
	$CenterContainer/MainVBox/QuitButton.pressed.connect(_on_quit)
	$HowToOverlay/HowToPanel/HowToVBox/HowToCloseButton.pressed.connect(_on_how_to_close)
	_controls_label.text = _load_controls_text()
	_update_continue_state()
	_apply_panel_style()
	_wrap_how_to_scroll()
	_build_settings_overlay()
	_build_quit_confirm()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()


func _on_viewport_resized() -> void:
	# U5: the How to Play panel never grows past the window, so
	# the Close button stays on screen at 720p and below.
	var viewport_size: Vector2 = get_viewport_rect().size
	var panel: PanelContainer = $HowToOverlay/HowToPanel
	panel.custom_minimum_size = Vector2(minf(760.0, viewport_size.x - 32.0), minf(620.0, viewport_size.y - 32.0))
	if _how_to_scroll != null:
		_how_to_scroll.custom_minimum_size = Vector2(0, maxf(180.0, viewport_size.y - 260.0))
	if _settings_overlay != null:
		var settings_panel: PanelContainer = _settings_overlay.get_node("SettingsPanel")
		settings_panel.custom_minimum_size = Vector2(minf(620.0, viewport_size.x - 32.0), minf(560.0, viewport_size.y - 32.0))


func _wrap_how_to_scroll() -> void:
	# U5: the instructions scroll inside the panel; Close stays
	# pinned below the scroll area.
	var vbox: VBoxContainer = $HowToOverlay/HowToPanel/HowToVBox
	var close_button: Button = $HowToOverlay/HowToPanel/HowToVBox/HowToCloseButton
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "HowToScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.remove_child(_controls_label)
	vbox.add_child(scroll)
	vbox.move_child(scroll, 1)
	scroll.add_child(_controls_label)
	vbox.move_child(close_button, vbox.get_child_count() - 1)
	_controls_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_how_to_scroll = scroll


func _apply_panel_style() -> void:
	var panel: PanelContainer = $HowToOverlay/HowToPanel
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.12, 1.0)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)


func grab_initial_focus() -> void:
	# U21: focus lands on Continue when a save exists, else New Game.
	if not _continue_button.disabled:
		_continue_button.grab_focus()
	else:
		$CenterContainer/MainVBox/NewGameButton.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# U21: Esc closes whichever title overlay is open.
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: Key = (event as InputEventKey).physical_keycode
		if keycode == KEY_NONE:
			keycode = (event as InputEventKey).keycode
		if keycode == KEY_ESCAPE:
			if _quit_confirm != null and _quit_confirm.visible:
				_quit_confirm.visible = false
				get_viewport().set_input_as_handled()
			elif _settings_overlay != null and _settings_overlay.visible:
				_close_settings()
				get_viewport().set_input_as_handled()
			elif _how_to_overlay.visible:
				_on_how_to_close()
				get_viewport().set_input_as_handled()


func _update_continue_state() -> void:
	var has_save: bool = FileAccess.file_exists("user://orbit_zero_save.json")
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("has_save"):
		has_save = bool(save_system.call("has_save"))
	_continue_button.disabled = not has_save


func refresh_continue_state() -> void:
	_update_continue_state()


# ---------------------------------------------------------------- How to Play

func _load_controls_text() -> String:
	# U30: built from the live bindings every time, so a remapped
	# key shows up here with its new binding. The text is plain
	# player-facing language: no module names, no file names, no
	# internal terms.
	var lines: Array[String] = []
	lines.append("WHAT YOU ARE DOING")
	lines.append("You are a new crew member on a shuttle in orbit around Earth. You float. Nothing stops on its own unless auto-brake is on. Your first shift teaches you to move, stop, grab things and use the tablet. After that, take jobs from the mission board on Meridian Station, fly to other places, go outside on spacewalks, and take photos.")
	lines.append("")
	lines.append("YOUR FIRST SHIFT")
	lines.append("1. Look around with the mouse.")
	lines.append("2. Push off and drift, then brake until you stop.")
	lines.append("3. Hold the grab key near a handrail to slide along it.")
	lines.append("4. Grab the toolbox, carry it, and secure it on a mount.")
	lines.append("5. Open the tablet and read your objectives.")
	lines.append("6. Move to the airlock, put the suit on, step outside, and come back in.")
	lines.append("7. Set a route on the tablet map, fly to it, and line up to dock.")
	lines.append("")
	lines.append("FLYING")
	lines.append("Thrust pushes you in one direction. Turning your view does not change the direction you drift in. To stop, hold the brake key. To cross the cabin, push off a wall with the up key while facing it: auto-brake stays off briefly after a push-off, so you drift. Hold the grab key beside a handrail and move forward or back to slide along it. Auto-brake slows you to a stop when you let go of the thrust keys. Fuel is spent on thrust and docking. If fuel runs low, the HUD warns you; dock to refuel.")
	lines.append("")
	lines.append("TRAVEL, DOCKING, SPACEWALKS, PHOTOS")
	lines.append("Pick a destination on the tablet map to set a route. Docking needs a slow, lined-up approach; the docking readout tells you your speed and alignment. On a spacewalk your suit has oxygen and a tether: watch both, and stay within tether range. Photos are taken with the photo key and kept in the tablet Photos tab.")
	lines.append("")
	lines.append("CONTROLS (your current bindings)")
	var bindings: Array[String] = _live_binding_lines()
	if bindings.is_empty():
		lines.append(DEFAULT_CONTROLS_TEXT)
	else:
		lines.append_array(bindings)
		lines.append("")
		lines.append("Look: mouse. Mouse wheel adjusts thrust power. Turning never changes your drift direction.")
	lines.append("")
	lines.append("CHANGING CONTROLS AND COMFORT")
	lines.append("Open the tablet, then Settings, to change keys, look speed, thrust power, auto-brake, reduced motion, high contrast, seated mode, and sound. Press the tablet key again to close the tablet. Seated mode keeps the view at a seated height; reduced motion cuts camera shake.")
	return "\n".join(lines)


func _live_binding_lines() -> Array[String]:
	var lines: Array[String] = []
	var mouse_names: Dictionary = _mouse_names_from_controls_json()
	for action in CONTROL_ACTIONS:
		var keys: Array[String] = []
		var raw: Variant = InputSetupScript.get_bound_keys(action)
		if raw is Array:
			for key in raw:
				keys.append(OS.get_keycode_string(key))
		if keys.is_empty():
			keys = _fallback_keys_from_json(action)
		if keys.is_empty():
			continue
		var binding: String = " / ".join(keys)
		if mouse_names.has(action):
			binding += " / " + String(mouse_names[action])
		lines.append("%s: %s" % [String(ACTION_LABELS.get(action, action)), binding])
	return lines


func _mouse_names_from_controls_json() -> Dictionary:
	var result: Dictionary = {}
	if not FileAccess.file_exists("res://data/controls.json"):
		return result
	var file: FileAccess = FileAccess.open("res://data/controls.json", FileAccess.READ)
	if file == null:
		return result
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK or not (parsed.data is Dictionary):
		return result
	for entry in (parsed.data as Dictionary).get("actions", []):
		if entry is Dictionary and not str(entry.get("mouse", "")).is_empty():
			result[str(entry.get("action", ""))] = str(entry.get("mouse", ""))
	return result


func _fallback_keys_from_json(action: String) -> Array[String]:
	if not FileAccess.file_exists("res://data/controls.json"):
		return []
	var file: FileAccess = FileAccess.open("res://data/controls.json", FileAccess.READ)
	if file == null:
		return []
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK or not (parsed.data is Dictionary):
		return []
	for entry in (parsed.data as Dictionary).get("actions", []):
		if entry is Dictionary and str(entry.get("action", "")) == action:
			var keys: Array[String] = []
			for key in entry.get("keys", []):
				keys.append(str(key))
			return keys
	return []


# ------------------------------------------------------- Title settings (U4)

func _game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _build_settings_overlay() -> void:
	var overlay: CenterContainer = CenterContainer.new()
	overlay.name = "SettingsOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SettingsPanel"
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.12, 1.0)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "SettingsVBox"
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)
	var title: Label = Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 22)
	vbox.add_child(title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)
	var rows: VBoxContainer = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	_settings_vbox = rows
	_build_settings_rows(rows)
	var note: Label = Label.new()
	note.text = "Settings apply as soon as you change them. Key remapping is in the tablet Settings tab. Changes are kept in your save file when one exists; with no save file they last for this session until you save a game."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(note)
	_settings_note = note
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_close_settings)
	vbox.add_child(close_button)
	_settings_close_button = close_button
	_settings_overlay = overlay


func _build_settings_rows(rows: VBoxContainer) -> void:
	var gs: Node = _game_state()
	_add_slider_row(rows, "Look sensitivity", 0.2, 2.5, 0.1, float(gs.get("sensitivity")) if gs != null else 1.0, "sensitivity", "%.1f")
	_add_slider_row(rows, "Thrust power", 1.0, 12.0, 0.5, float(gs.get("thrust_accel")) if gs != null else 6.0, "thrust_accel", "%.1f")
	_add_slider_row(rows, "Rotation speed", 0.3, 2.5, 0.1, float(gs.get("rotation_speed")) if gs != null else 1.0, "rotation_speed", "%.1f")
	_add_slider_row(rows, "Volume", -40.0, 0.0, 1.0, float(gs.get("volume_db")) if gs != null else -6.0, "volume_db", "%d dB")
	_add_toggle_row(rows, "Auto-brake (slow to a stop when you let go)", bool(gs.get("auto_brake")) if gs != null else true, "auto_brake")
	_add_toggle_row(rows, "Reduced motion (less camera shake)", bool(gs.get("reduced_motion")) if gs != null else false, "reduced_motion")
	_add_toggle_row(rows, "High contrast prompts", bool(gs.get("high_contrast")) if gs != null else false, "high_contrast")
	_add_toggle_row(rows, "Seated mode", bool(gs.get("seated_mode")) if gs != null else false, "seated_mode")
	_add_toggle_row(rows, "Stabilisation (steady the view)", bool(gs.get("stabilisation")) if gs != null else false, "stabilisation")
	_add_toggle_row(rows, "Music", bool(gs.get("music_enabled")) if gs != null else true, "music_enabled")
	_add_toggle_row(rows, "Touch controls", bool(gs.get("touch_controls_enabled")) if gs != null else false, "touch_controls_enabled")


func _add_slider_row(parent: VBoxContainer, label_text: String, min_value: float, max_value: float, step: float, value: float, key: String, format: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label: Label = Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value_label: Label = Label.new()
	value_label.custom_minimum_size = Vector2(64, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(180, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.text = format % value
	slider.value_changed.connect(func(new_value: float) -> void:
		value_label.text = format % new_value
		_apply_title_setting(key, new_value))
	row.add_child(slider)
	parent.add_child(row)


func _add_toggle_row(parent: VBoxContainer, label_text: String, value: bool, key: String) -> void:
	var toggle: CheckBox = CheckBox.new()
	toggle.text = label_text
	toggle.button_pressed = value
	toggle.toggled.connect(func(pressed: bool) -> void: _apply_title_setting(key, pressed))
	parent.add_child(toggle)


func _apply_title_setting(key: String, value: Variant) -> void:
	var gs: Node = _game_state()
	if gs == null:
		return
	gs.set(key, value)
	_title_settings_changed = true
	_persist_title_settings()


func _load_saved_settings_for_title() -> void:
	# U4: on first open, show the saved values. Only the settings
	# keys are applied; fuel and key bindings are never touched.
	var path: String = "user://orbit_zero_save.json"
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK or not (parsed.data is Dictionary):
		return
	var saved: Dictionary = (parsed.data as Dictionary).get("settings", {})
	if saved.is_empty():
		return
	var filtered: Dictionary = {}
	for key in SETTINGS_KEYS:
		if saved.has(key):
			filtered[key] = saved[key]
	var gs: Node = _game_state()
	if gs != null and gs.has_method("apply_settings_dict") and not filtered.is_empty():
		gs.call("apply_settings_dict", filtered)


func _persist_title_settings() -> void:
	# U4: merge only settings keys into the existing save file, at
	# both places the save format keeps them. Every other key in
	# the file is left exactly as it was. Never save_game() here:
	# on a fresh boot that would overwrite a prior save with
	# default progress. With no save file, nothing is written.
	var path: String = "user://orbit_zero_save.json"
	if not FileAccess.file_exists(path):
		return
	var gs: Node = _game_state()
	if gs == null or not gs.has_method("get_settings_dict"):
		return
	var current: Dictionary = gs.call("get_settings_dict")
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK or not (parsed.data is Dictionary):
		return
	var data: Dictionary = parsed.data
	var top_settings: Dictionary = (data.get("settings", {}) as Dictionary).duplicate(true)
	for key in SETTINGS_KEYS:
		if current.has(key):
			top_settings[key] = current[key]
	data["settings"] = top_settings
	if data.get("game_state", {}) is Dictionary:
		var state_data: Dictionary = (data["game_state"] as Dictionary).duplicate(true)
		var state_settings: Dictionary = (state_data.get("settings", {}) as Dictionary).duplicate(true)
		for key in SETTINGS_KEYS:
			if current.has(key):
				state_settings[key] = current[key]
		state_data["settings"] = state_settings
		data["game_state"] = state_data
	var out: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return
	out.store_string(JSON.stringify(data))
	out.close()


func _open_settings() -> void:
	_load_saved_settings_for_title()
	_refresh_settings_rows()
	_settings_overlay.visible = true
	_settings_close_button.grab_focus()


func _refresh_settings_rows() -> void:
	# Rebuild the rows so the panel shows the values that were
	# just loaded from the save file.
	for child in _settings_vbox.get_children():
		child.queue_free()
	_build_settings_rows(_settings_vbox)


func _close_settings() -> void:
	_play_click()
	_settings_overlay.visible = false


# ------------------------------------------------------------- Quit (T10)

func _build_quit_confirm() -> void:
	var overlay: CenterContainer = CenterContainer.new()
	overlay.name = "QuitConfirmOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.12, 1.0)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 16.0
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)
	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	var label: Label = Label.new()
	label.text = "You changed settings on this screen, and there is no save file to keep them in. Quitting now loses those changes."
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(360, 0)
	vbox.add_child(label)
	var quit_button: Button = Button.new()
	quit_button.text = "Quit anyway"
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit_button)
	var back_button: Button = Button.new()
	back_button.text = "Go back"
	back_button.pressed.connect(func() -> void: _quit_confirm.visible = false)
	vbox.add_child(back_button)
	_quit_confirm = overlay


func _on_new_game() -> void:
	_play_click()
	new_game_requested.emit()


func _on_continue() -> void:
	_play_click()
	continue_requested.emit()


func _on_how_to_play() -> void:
	_play_click()
	_controls_label.text = _load_controls_text()
	_how_to_overlay.visible = true
	$HowToOverlay/HowToPanel/HowToVBox/HowToCloseButton.grab_focus()


func _on_how_to_close() -> void:
	_play_click()
	_how_to_overlay.visible = false


func _on_settings() -> void:
	_play_click()
	_open_settings()


func _on_quit() -> void:
	# T10: quit saves or warns. Settings changed here are already
	# merged into the save file when one exists, so quitting is
	# safe. With no save file and changed settings, warn first.
	if _title_settings_changed and not FileAccess.file_exists("user://orbit_zero_save.json"):
		_quit_confirm.visible = true
		return
	get_tree().quit()


func _play_click() -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "click")
