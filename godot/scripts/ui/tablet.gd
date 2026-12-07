extends Control
## Diegetic mission tablet (Module D). Tabs: Objectives / Map / Crew /
## Photos / Settings. Map is tablet_map.gd (schematic drawing). Crew reads
## res://data/npcs.json ({"npcs": [{name, role, location, ...}]}) when
## present and falls back to a roles-only list when it is not. Photos
## shows GameState.photo_log as text + colour swatch. Settings sliders and
## toggles write GameState and save via SaveSystem immediately.
## The tablet runs while paused (process_mode Always) so the pause
## menu's Settings button opens a working tablet (U7).

signal closed

const TABS: Array[String] = ["Objectives", "Map", "Crew", "Photos", "Settings"]

const InputSetupScript: GDScript = preload("res://scripts/core/input_setup.gd")

const DEFAULT_CREW_TEXT: String = """Commander — station command. Offers jobs, grants access on trust.
Scientist — science and exploration work.
Engineer — repairs and station systems.
Pilot — navigation and docking practice.
Logistics specialist — cargo delivery and station errands.
New astronaut — first posting, learning the station.
Mission Control operator — radio contact from the ground."""

# Human labels for remap rows (U20): plain words from the control
# descriptions in data/controls.json, never raw action ids.
const ACTION_LABELS: Dictionary = {
	"move_forward": "Thrust forward",
	"move_back": "Thrust backward",
	"move_left": "Thrust left",
	"move_right": "Thrust right",
	"move_up": "Thrust up / push off",
	"move_down": "Thrust down",
	"roll_left": "Roll left",
	"roll_right": "Roll right",
	"brake": "Brake (hold to stop)",
	"grab": "Grab / release object",
	"throw": "Throw held object",
	"secure": "Secure held object",
	"interact": "Interact / use",
	"use_tablet": "Open / close tablet",
	"pause": "Pause",
	"photo": "Take photo",
	"toggle_flashlight": "Flashlight",
	"eva_tether": "EVA tether attach / detach",
	"toggle_auto_brake": "Auto-brake on / off",
	"push_object": "Push object at range",
	"pull_object": "Pull object at range",
	"held_rotate_up": "Rotate held object up",
	"held_rotate_down": "Rotate held object down",
	"held_rotate_left": "Rotate held object left",
	"held_rotate_right": "Rotate held object right",
	"cycle_camera": "Cycle camera view",
}

@onready var _objectives_label: Label = $CenterContainer/TabletPanel/MainVBox/ContentArea/ObjectivesPanel/ObjectivesLabel
@onready var _crew_label: Label = $CenterContainer/TabletPanel/MainVBox/ContentArea/CrewPanel/CrewScroll/CrewLabel
@onready var _photos_box: VBoxContainer = $CenterContainer/TabletPanel/MainVBox/ContentArea/PhotosPanel/PhotosScroll/PhotosBox
@onready var _sensitivity_slider: HSlider = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/SensRow/SensitivitySlider
@onready var _sensitivity_value: Label = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/SensRow/SensValueLabel
@onready var _thrust_slider: HSlider = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/ThrustRow/ThrustSlider
@onready var _thrust_value: Label = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/ThrustRow/ThrustValueLabel
@onready var _auto_brake_check: CheckButton = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/AutoBrakeRow/AutoBrakeCheck
@onready var _reduced_motion_check: CheckButton = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/ReducedMotionRow/ReducedMotionCheck
@onready var _volume_slider: HSlider = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/VolumeRow/VolumeSlider
@onready var _volume_value: Label = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/VolumeRow/VolumeValueLabel
@onready var _touch_check: CheckButton = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox/TouchRow/TouchCheck

var _panels: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {}
var _rotation_slider: HSlider = null
var _rotation_value: Label = null
var _high_contrast_check: CheckButton = null
var _seated_check: CheckButton = null
var _stabilisation_check: CheckButton = null
var _music_check: CheckButton = null
var _remap_status: Label = null
var _seen_message_count: int = 0
var _photo_overlay: Control = null
var _photo_overlay_image: TextureRect = null
var _photo_overlay_caption: Label = null


func _ready() -> void:
	# U7: the tablet must respond while the tree is paused (it is
	# opened from the pause menu). Always-process, like the pause
	# menu itself.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var content: Control = $CenterContainer/TabletPanel/MainVBox/ContentArea
	for tab in TABS:
		_panels[tab] = content.get_node(tab + "Panel")
	$CenterContainer/TabletPanel/MainVBox/HeaderBox/CloseButton.pressed.connect(_on_close)
	_tab_buttons["Objectives"] = $CenterContainer/TabletPanel/MainVBox/TabButtons/ObjectivesButton
	_tab_buttons["Map"] = $CenterContainer/TabletPanel/MainVBox/TabButtons/MapButton
	_tab_buttons["Crew"] = $CenterContainer/TabletPanel/MainVBox/TabButtons/CrewButton
	_tab_buttons["Photos"] = $CenterContainer/TabletPanel/MainVBox/TabButtons/PhotosButton
	_tab_buttons["Settings"] = $CenterContainer/TabletPanel/MainVBox/TabButtons/SettingsButton
	(_tab_buttons["Objectives"] as Button).pressed.connect(func() -> void: show_tab("Objectives"))
	(_tab_buttons["Map"] as Button).pressed.connect(func() -> void: show_tab("Map"))
	(_tab_buttons["Crew"] as Button).pressed.connect(func() -> void: show_tab("Crew"))
	(_tab_buttons["Photos"] as Button).pressed.connect(func() -> void: show_tab("Photos"))
	(_tab_buttons["Settings"] as Button).pressed.connect(func() -> void: show_tab("Settings"))
	_sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	_thrust_slider.value_changed.connect(_on_thrust_changed)
	_auto_brake_check.toggled.connect(_on_auto_brake_toggled)
	_reduced_motion_check.toggled.connect(_on_reduced_motion_toggled)
	_volume_slider.value_changed.connect(_on_volume_changed)
	_touch_check.toggled.connect(_on_touch_toggled)
	_apply_panel_style()
	_build_accessibility_rows()
	_wrap_settings_in_scroll()
	_wrap_objectives_in_scroll()
	_add_crew_radio_button()
	_connect_map_clicks()
	_build_photo_overlay()
	_load_settings_into_controls()
	refresh()
	show_tab("Objectives")


func _apply_panel_style() -> void:
	var panel: PanelContainer = $CenterContainer/TabletPanel
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.10, 0.12, 1.0)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", style)
	# U1: cap the panel to the viewport so the tablet never grows
	# past the screen at 720p (or any smaller height).
	var vp: Vector2 = get_viewport_rect().size
	if vp.x > 0.0:
		panel.custom_minimum_size = Vector2(minf(760.0, vp.x - 24.0), minf(560.0, vp.y - 24.0))


func _wrap_settings_in_scroll() -> void:
	# U1: the Settings list (39 rows) scrolls inside the panel
	# instead of bursting through the header, tabs and Close button.
	var settings_panel: Control = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel
	var settings_box: VBoxContainer = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "SettingsScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.remove_child(settings_box)
	settings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(settings_box)
	settings_panel.add_child(scroll)
	# U27: the "settings save automatically" note is the LAST row,
	# and it states that rotation/seated/stabilisation apply on close.
	var note: Label = settings_box.get_node_or_null("SettingsNoteLabel") as Label
	if note != null:
		note.text = "Settings save automatically. Rotation speed, seated mode and orientation stabilisation apply when you close the tablet."
		settings_box.move_child(note, -1)


func _wrap_objectives_in_scroll() -> void:
	# The full briefing + objective list (U14) scrolls like the
	# other tabs instead of clipping at the panel edge.
	var objectives_panel: Control = $CenterContainer/TabletPanel/MainVBox/ContentArea/ObjectivesPanel
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "ObjectivesScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	objectives_panel.remove_child(_objectives_label)
	_objectives_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_objectives_label)
	objectives_panel.add_child(scroll)


func _add_crew_radio_button() -> void:
	# S1: a tablet radio option that calls Fix A's
	# radio_talk_mission_control() hook on the scene root. It sits
	# above the crew list so the radio path is findable.
	var crew_scroll: ScrollContainer = $CenterContainer/TabletPanel/MainVBox/ContentArea/CrewPanel/CrewScroll
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "CrewBox"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_scroll.remove_child(_crew_label)
	_crew_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var radio_button: Button = Button.new()
	radio_button.name = "RadioButton"
	radio_button.text = "Radio: talk to Mission Control"
	radio_button.pressed.connect(_on_radio_pressed)
	box.add_child(radio_button)
	box.add_child(_crew_label)
	crew_scroll.add_child(box)


func _connect_map_clicks() -> void:
	var map_control: Control = get_node_or_null("CenterContainer/TabletPanel/MainVBox/ContentArea/MapPanel/MapVBox/MapControl")
	if map_control != null and map_control.has_signal("location_chosen"):
		map_control.connect("location_chosen", _on_map_location_chosen)


func _on_map_location_chosen(location_id: String) -> void:
	# U16: a map click sets the route through the scene root's
	# nav-target path, the same path the travel picker uses. The
	# root fallback covers embeddings where current_scene is not
	# the main scene (the main node is a direct child of the root
	# in those runs); the shipped game always takes the first path.
	var root: Node = get_tree().current_scene
	if root == null or not root.has_method("_set_nav_target"):
		for child in get_tree().root.get_children():
			if child.has_method("_set_nav_target"):
				root = child
				break
	if root != null and root.has_method("_set_nav_target"):
		root.call("_set_nav_target", location_id)
	elif root != null and root.has_method("_on_travel_requested"):
		root.call("_on_travel_requested", location_id)
	var map_control: Control = get_node_or_null("CenterContainer/TabletPanel/MainVBox/ContentArea/MapPanel/MapVBox/MapControl")
	if map_control != null and map_control.has_method("queue_redraw"):
		map_control.queue_redraw()


func _on_radio_pressed() -> void:
	var root: Node = get_tree().current_scene
	if root != null and root.has_method("radio_talk_mission_control"):
		root.call("radio_talk_mission_control")


func _build_accessibility_rows() -> void:
	var settings_box: VBoxContainer = $CenterContainer/TabletPanel/MainVBox/ContentArea/SettingsPanel/SettingsBox
	var rot_row: HBoxContainer = HBoxContainer.new()
	var rot_label: Label = Label.new()
	rot_label.text = "Rotation speed"
	rot_row.add_child(rot_label)
	_rotation_slider = HSlider.new()
	# U27: the slider range matches the GameState clamp (0.3-2.5).
	_rotation_slider.min_value = 0.3
	_rotation_slider.max_value = 2.5
	_rotation_slider.step = 0.1
	_rotation_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rotation_slider.value_changed.connect(_on_rotation_changed)
	rot_row.add_child(_rotation_slider)
	_rotation_value = Label.new()
	rot_row.add_child(_rotation_value)
	settings_box.add_child(rot_row)
	_high_contrast_check = _build_check_row(settings_box, "High-contrast prompts", _on_high_contrast_toggled)
	_seated_check = _build_check_row(settings_box, "Seated mode (lower eye height)", _on_seated_toggled)
	_stabilisation_check = _build_check_row(settings_box, "Orientation stabilisation", _on_stabilisation_toggled)
	_music_check = _build_check_row(settings_box, "Music", _on_music_toggled)
	var controls_header: Label = Label.new()
	controls_header.text = "Controls — click a key, then press a new key (Esc cancels):"
	controls_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_box.add_child(controls_header)
	_remap_status = Label.new()
	_remap_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_remap_status.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5, 1))
	settings_box.add_child(_remap_status)
	for action_entry in _load_control_actions():
		if not (action_entry is Dictionary):
			continue
		var action_name: String = String(action_entry.get("action", ""))
		if action_name.is_empty():
			continue
		var row: HBoxContainer = HBoxContainer.new()
		var label: Label = Label.new()
		label.text = _human_action_label(action_name, action_entry)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var button: Button = Button.new()
		button.text = _key_names_for(action_name)
		button.custom_minimum_size = Vector2(120, 0)
		button.pressed.connect(_on_rebind_pressed.bind(action_name))
		row.add_child(button)
		_rebind_buttons[action_name] = button
		settings_box.add_child(row)


func _human_action_label(action_name: String, entry: Dictionary) -> String:
	# U20: human labels from the controls.json descriptions, never
	# the raw snake_case action id. The table above is the plain
	# wording of each description; unknown actions fall back to a
	# humanised id.
	if ACTION_LABELS.has(action_name):
		return String(ACTION_LABELS[action_name])
	var desc: String = String(entry.get("description", ""))
	if not desc.is_empty():
		return desc.split(".")[0].strip_edges()
	return action_name.replace("_", " ").capitalize()


func _build_check_row(parent: Control, label_text: String, handler: Callable) -> CheckButton:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var check: CheckButton = CheckButton.new()
	check.toggled.connect(handler)
	row.add_child(check)
	parent.add_child(row)
	return check


func _load_control_actions() -> Array:
	if not FileAccess.file_exists("res://data/controls.json"):
		return []
	var file: FileAccess = FileAccess.open("res://data/controls.json", FileAccess.READ)
	if file == null:
		return []
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK:
		return []
	if parsed.data is Dictionary and (parsed.data as Dictionary).has("actions"):
		return (parsed.data as Dictionary)["actions"]
	return []


func _key_names_for(action_name: String) -> String:
	# U20: ALL bound keys, joined (move_down shows "C / Ctrl").
	var keys: Array = InputSetupScript.get_bound_keys(action_name)
	if keys.is_empty():
		return "—"
	var names: Array[String] = []
	for keycode in keys:
		names.append(OS.get_keycode_string(keycode))
	return " / ".join(names)


func _key_name_for(action_name: String) -> String:
	return _key_names_for(action_name)


func _on_rebind_pressed(action_name: String) -> void:
	_rebinding_action = action_name
	var button: Button = _rebind_buttons.get(action_name, null)
	if button != null:
		button.text = "Press a key... (Esc cancels)"
	if _remap_status != null:
		_remap_status.text = "Press a key for %s. Esc cancels." % _human_action_label(action_name, {})


func _action_using_key_scoped(keycode: Key, except_action: String) -> String:
	# U20 conflict check, scoped to the game's own actions only
	# (the built-in ui_* actions share keys like Space and must not
	# count as conflicts).
	for other in _rebind_buttons.keys():
		if String(other) == except_action:
			continue
		if InputSetupScript.get_bound_keys(String(other)).has(keycode):
			return String(other)
	return ""


func _unhandled_input(event: InputEvent) -> void:
	if _rebinding_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: Key = (event as InputEventKey).physical_keycode
		if keycode == KEY_NONE:
			keycode = (event as InputEventKey).keycode
		if keycode == KEY_NONE or keycode == KEY_ESCAPE:
			_rebinding_action = ""
			_refresh_rebind_buttons()
			if _remap_status != null:
				_remap_status.text = "Rebind cancelled."
			return
		var action_name: String = _rebinding_action
		# U20: duplicate-key warning / swap. If another action uses
		# the new key, it takes this action's old key (a swap); if
		# this action has no old key to give, the rebind is refused
		# and capture stays open.
		var conflict: String = _action_using_key_scoped(keycode, action_name)
		if not conflict.is_empty():
			var old_keys: Array = InputSetupScript.get_bound_keys(action_name)
			if old_keys.is_empty():
				if _remap_status != null:
					_remap_status.text = "%s already uses %s. Choose another key (Esc cancels)." % [_human_action_label(conflict, {}), OS.get_keycode_string(keycode)]
				return
			var old_key: Key = old_keys[0]
			InputSetupScript.rebind_action(conflict, old_key)
			var game_state_c: Node = _game_state()
			if game_state_c != null:
				var bindings_c: Variant = game_state_c.get("key_bindings")
				if bindings_c is Dictionary:
					(bindings_c as Dictionary)[conflict] = int(old_key)
			if _remap_status != null:
				_remap_status.text = "Swapped: %s now uses %s." % [_human_action_label(conflict, {}), OS.get_keycode_string(old_key)]
		InputSetupScript.rebind_action(action_name, keycode)
		var game_state: Node = _game_state()
		if game_state != null:
			var bindings: Variant = game_state.get("key_bindings")
			if bindings is Dictionary:
				(bindings as Dictionary)[action_name] = int(keycode)
		_rebinding_action = ""
		_refresh_rebind_buttons()
		_save_settings()
		# U20: confirm a plain rebind too (the swap path already
		# wrote its own "Swapped:" message above).
		if _remap_status != null and conflict.is_empty():
			_remap_status.text = "%s is now %s." % [_human_action_label(action_name, {}), OS.get_keycode_string(keycode)]
		get_viewport().set_input_as_handled()


func _refresh_rebind_buttons() -> void:
	for action_name in _rebind_buttons.keys():
		var button: Button = _rebind_buttons[action_name]
		button.text = _key_names_for(String(action_name))


func _on_rotation_changed(value: float) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("rotation_speed", value)
	if _rotation_value != null:
		_rotation_value.text = "%.1f" % value
	_save_settings()


func _on_high_contrast_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("high_contrast", pressed)
	_save_settings()


func _on_seated_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("seated_mode", pressed)
	_save_settings()


func _on_stabilisation_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("stabilisation", pressed)
	_save_settings()


func _on_music_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("music_enabled", pressed)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("set_music_enabled"):
		audio.call("set_music_enabled", pressed)
	_save_settings()


func show_tab(tab_name: String) -> void:
	if not _panels.has(tab_name):
		return
	for key in _panels.keys():
		(_panels[key] as Control).visible = (key == tab_name)
	# U26: the active tab button is visually distinct.
	for key in _tab_buttons.keys():
		var button: Button = _tab_buttons[key]
		if key == tab_name:
			button.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35, 1))
			button.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.35, 1))
			button.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.55, 1))
		else:
			button.remove_theme_color_override("font_color")
			button.remove_theme_color_override("font_pressed_color")
			button.remove_theme_color_override("font_hover_color")
	if tab_name == "Photos":
		_refresh_photos()
	if tab_name == "Objectives":
		_refresh_objectives()
	if tab_name == "Crew":
		_refresh_crew()
		_seen_message_count = _message_count()
	if tab_name == "Map":
		var map_control: Control = get_node_or_null("CenterContainer/TabletPanel/MainVBox/ContentArea/MapPanel/MapVBox/MapControl")
		if map_control != null and map_control.has_method("queue_redraw"):
			map_control.queue_redraw()
	# U21: keyboard focus starts on the active tab button.
	var active_button: Button = _tab_buttons.get(tab_name, null)
	if active_button != null:
		active_button.grab_focus()


func refresh() -> void:
	_refresh_objectives()
	_refresh_crew()
	_refresh_photos()
	_load_settings_into_controls()


func _game_state() -> Node:
	return get_node_or_null("/root/GameState")


func _bound_key_text(action_name: String) -> String:
	var keys: Array = InputSetupScript.get_bound_keys(action_name)
	if keys.is_empty():
		return "—"
	return OS.get_keycode_string(keys[0])


func _objective_key_hint(objective: Dictionary) -> String:
	# U13: every objective names the bound key that does it.
	var objective_id: String = String(objective.get("id", ""))
	var objective_type: String = String(objective.get("type", ""))
	match objective_id:
		"look_around":
			return " (look with the mouse)"
		"push_off":
			return " (press %s near a wall or handrail)" % _bound_key_text("move_up")
		"stop_drift":
			return " (hold %s, or push off a handrail)" % _bound_key_text("brake")
		"handrail_traverse":
			return " (hold %s near a handrail and move)" % _bound_key_text("grab")
	match objective_type:
		"grab":
			return " (hold %s)" % _bound_key_text("grab")
		"secure":
			return " (press %s)" % _bound_key_text("secure")
		"use", "talk", "inspect", "repair", "calibrate", "custom":
			return " (press %s)" % _bound_key_text("interact")
		"photo":
			return " (press %s)" % _bound_key_text("photo")
		"dock":
			return " (thrust: %s / %s / %s / %s, face the port)" % [_bound_key_text("move_forward"), _bound_key_text("move_left"), _bound_key_text("move_right"), _bound_key_text("move_back")]
		"reach":
			return " (fly: %s / %s / %s / %s, up %s)" % [_bound_key_text("move_forward"), _bound_key_text("move_back"), _bound_key_text("move_left"), _bound_key_text("move_right"), _bound_key_text("move_up")]
	return ""


func _refresh_objectives() -> void:
	# U14/S4/S10/G20: mission title, chapter, briefing, the FULL
	# objective list with done/current/optional markers, equipment,
	# rewards, and the Discoveries view (S19). Plus the second-stage
	# briefing (U13/G21): travel, docking, EVA and photo framing,
	# with live bound keys.
	var manager: Node = get_node_or_null("/root/MissionManager")
	var lines: Array[String] = []
	if manager != null and manager.has_method("get_current_mission_details"):
		var details: Dictionary = manager.call("get_current_mission_details")
		if not details.is_empty():
			var chapter_title: String = String(details.get("chapter_title", ""))
			lines.append(String(details.get("title", "")))
			if not chapter_title.is_empty():
				lines.append(chapter_title)
			lines.append("")
			lines.append("Briefing: " + String(details.get("briefing", "")))
			lines.append("")
			var objectives: Array = details.get("objectives", [])
			var done_count: int = 0
			for entry in objectives:
				if entry is Dictionary and bool(entry.get("done", false)):
					done_count += 1
			lines.append("Objectives (%d of %d done):" % [done_count, objectives.size()])
			for entry in objectives:
				if not (entry is Dictionary):
					continue
				var marker: String = "[ ]"
				if bool(entry.get("done", false)):
					marker = "[x]"
				elif bool(entry.get("current", false)):
					marker = "[>]"
				elif bool(entry.get("skipped", false)):
					marker = "[skipped]"
				var text: String = String(entry.get("text", ""))
				if bool(entry.get("optional", false)):
					text += " (optional)"
				lines.append("%s %s%s" % [marker, text, _objective_key_hint(entry)])
			lines.append("")
			var equipment: Array = details.get("equipment", [])
			if not equipment.is_empty():
				var parts: Array[String] = []
				for item in equipment:
					if item is Dictionary:
						parts.append("%s (%s)" % [String(item.get("name", "")), "issued" if bool(item.get("granted", false)) else "from shuttle stores"])
				lines.append("Equipment: " + ", ".join(parts))
			var mission: Dictionary = manager.call("get_current_mission")
			var rewards: Dictionary = mission.get("rewards", {})
			if not rewards.is_empty():
				lines.append("Reward: %d credits" % int(rewards.get("credits", 0)))
			var follow_up: String = String(details.get("follow_up", ""))
			if not follow_up.is_empty():
				lines.append("On completion: " + follow_up)
			lines.append("")
		else:
			lines.append("No active mission.")
			lines.append("Check the mission board at Meridian Station.")
			lines.append("")
	else:
		lines.append("No active mission.")
		lines.append("Check the mission board at Meridian Station.")
		lines.append("")
	# S19: Discoveries view, from Fix A's record_discovery hook.
	var game_state_d: Node = _game_state()
	if game_state_d != null and game_state_d.has_method("get_discoveries"):
		var discoveries: Array = game_state_d.call("get_discoveries")
		lines.append("Discoveries:")
		if discoveries.is_empty():
			lines.append("  None yet. Derelict logs and unusual finds are recorded here.")
		else:
			for entry in discoveries:
				if entry is Dictionary:
					lines.append("  - " + String(entry.get("text", String(entry.get("id", "")))))
		lines.append("")
	# U13 second-stage briefing: travel, docking, EVA, photos.
	lines.append("Flying on:")
	lines.append("Travel: use the navigation console (press %s) and pick a destination. The fuel cost is shown first and charged when you dock." % _bound_key_text("interact"))
	lines.append("Docking: fly at the port until the top readout says ALIGNED, then close in slowly. Thrust with %s / %s / %s / %s, up %s, down %s. Roll with %s / %s." % [_bound_key_text("move_forward"), _bound_key_text("move_back"), _bound_key_text("move_left"), _bound_key_text("move_right"), _bound_key_text("move_up"), _bound_key_text("move_down"), _bound_key_text("roll_left"), _bound_key_text("roll_right")])
	lines.append("EVA: at the airlock, press %s to prepare the suit and attach the tether, then press %s again when the airlock is in vacuum to step out. Watch your O2 and stay within tether reach." % [_bound_key_text("interact"), _bound_key_text("interact")])
	lines.append("Photos: press %s with the target in the centre of your view. The sunrise photo only counts during a sunrise pass, named in the comms line." % _bound_key_text("photo"))
	_objectives_label.text = "\n".join(lines)


func _message_count() -> int:
	var game_state: Node = _game_state()
	if game_state == null:
		return 0
	var messages: Variant = game_state.get("messages")
	if messages is Array:
		return (messages as Array).size()
	return 0


func _refresh_crew() -> void:
	var lines: Array[String] = []
	# U15: live trust and whereabouts per crew member, human
	# location names, and the station standing up top.
	var game_state: Node = _game_state()
	if game_state != null:
		var reputation: Variant = game_state.get("reputation")
		if reputation is Dictionary:
			lines.append("Station standing: %d   Crew standing: %d" % [int((reputation as Dictionary).get("station", 0)), int((reputation as Dictionary).get("crew", 0))])
			lines.append("")
	var live_npcs: Dictionary = {}
	for node in get_tree().get_nodes_in_group("npc"):
		if node != null and node.get("npc_id") != null:
			live_npcs[String(node.get("npc_id"))] = node
	var path: String = "res://data/npcs.json"
	var loaded: bool = false
	if FileAccess.file_exists(path):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file != null:
			var parsed: JSON = JSON.new()
			if parsed.parse(file.get_as_text()) == OK:
				var entries: Array = []
				if parsed.data is Array:
					entries = parsed.data
				elif parsed.data is Dictionary and (parsed.data as Dictionary).has("npcs"):
					entries = (parsed.data as Dictionary)["npcs"]
				for npc in entries:
					if npc is Dictionary:
						lines.append(_crew_line(npc, live_npcs))
				if not lines.is_empty():
					loaded = true
	if not loaded:
		lines.append(DEFAULT_CREW_TEXT)
	_append_messages(lines)
	_append_subtitle_log(lines)
	_crew_label.text = "\n".join(lines)


func _crew_line(npc: Dictionary, live_npcs: Dictionary) -> String:
	var npc_id: String = String(npc.get("id", ""))
	var name: String = String(npc.get("name", "?"))
	var role: String = String(npc.get("role", ""))
	var location: String = _human_location(String(npc.get("location", "")))
	var trust_text: String = ""
	var place_text: String = ""
	var live: Node = live_npcs.get(npc_id, null)
	if live != null:
		if live.has_method("get_schedule_place"):
			place_text = String(live.call("get_schedule_place"))
		if live.has_method("get_schedule_state"):
			var state: String = String(live.call("get_schedule_state"))
			if not state.is_empty():
				place_text = place_text + " (" + state + ")" if not place_text.is_empty() else state
	var game_state: Node = _game_state()
	if game_state != null and game_state.has_method("get_trust") and npc_id != "mission_control":
		trust_text = "Trust %d" % int(game_state.call("get_trust", npc_id))
	var parts: Array[String] = [name]
	if not role.is_empty():
		parts.append(role)
	if not location.is_empty():
		parts.append(location)
	if not place_text.is_empty():
		parts.append(place_text)
	if not trust_text.is_empty():
		parts.append(trust_text)
	return " — ".join(parts)


func _human_location(location_id: String) -> String:
	# U22: no raw ids in player-visible text.
	match location_id:
		"meridian_station":
			return "Meridian Station"
		"radio":
			return "Radio only"
		"shuttle":
			return "Meridian Runner"
		_:
			if location_id.is_empty():
				return ""
			return location_id.replace("_", " ").capitalize()


func _append_messages(lines: Array) -> void:
	# U15: messages newest-first, with the stored time, under their
	# own heading, with an unread hint. The newest message is at
	# the top, not buried at the bottom of the roster.
	var game_state: Node = _game_state()
	if game_state == null:
		return
	var messages: Variant = game_state.get("messages")
	if not (messages is Array) or (messages as Array).is_empty():
		lines.append("")
		lines.append("Messages: none yet.")
		return
	var unread: int = maxi(0, (messages as Array).size() - _seen_message_count)
	lines.append("")
	if unread > 0:
		lines.append("Messages (%d new):" % unread)
	else:
		lines.append("Messages:")
	var reversed_messages: Array = (messages as Array).duplicate()
	reversed_messages.reverse()
	for entry in reversed_messages:
		if entry is Dictionary:
			var time_text: String = String(entry.get("time", ""))
			if not time_text.is_empty():
				lines.append("[%s] %s: %s" % [time_text, str(entry.get("speaker", "")), str(entry.get("text", ""))])
			else:
				lines.append("%s: %s" % [str(entry.get("speaker", "")), str(entry.get("text", ""))])
		else:
			lines.append(str(entry))


func _append_subtitle_log(lines: Array) -> void:
	# U23: the recent subtitle log, so a line that scrolled past
	# can be re-read here.
	var root: Node = get_tree().current_scene
	var hud: Control = null
	if root != null and root.get("_ui") != null:
		var ui: Node = root.get("_ui")
		if ui != null and ui.has_method("get_hud"):
			hud = ui.call("get_hud")
	if hud == null or not hud.has_method("get_subtitle_log"):
		return
	var log: Array = hud.call("get_subtitle_log")
	if log.is_empty():
		return
	lines.append("")
	lines.append("Recent subtitles:")
	for entry in log:
		if entry is Dictionary:
			lines.append("%s: %s" % [str(entry.get("speaker", "")), str(entry.get("text", ""))])


func _build_photo_overlay() -> void:
	# U24: click-to-enlarge. A full-screen overlay with the photo
	# at a readable size, its caption and capture time, and Close.
	_photo_overlay = Control.new()
	_photo_overlay.name = "PhotoOverlay"
	_photo_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_overlay.visible = false
	_photo_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_overlay.add_child(dim)
	var centre: CenterContainer = CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_photo_overlay.add_child(centre)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	centre.add_child(box)
	_photo_overlay_image = TextureRect.new()
	_photo_overlay_image.custom_minimum_size = Vector2(640, 400)
	_photo_overlay_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo_overlay_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo_overlay_image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_photo_overlay_image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_photo_overlay_image)
	_photo_overlay_caption = Label.new()
	_photo_overlay_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_overlay_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_photo_overlay_caption)
	var close_button: Button = Button.new()
	close_button.text = "Close"
	close_button.pressed.connect(_close_photo_overlay)
	box.add_child(close_button)
	add_child(_photo_overlay)


func _close_photo_overlay() -> void:
	if _photo_overlay != null:
		_photo_overlay.visible = false


func _show_photo_overlay(texture: Texture2D, caption: String) -> void:
	if _photo_overlay == null or texture == null:
		return
	_photo_overlay_image.texture = texture
	_photo_overlay_caption.text = caption
	_photo_overlay.visible = true
	_photo_overlay.move_child(_photo_overlay, -1)


func _refresh_photos() -> void:
	for child in _photos_box.get_children():
		child.queue_free()
	var game_state: Node = _game_state()
	var entries: Array = []
	if game_state != null:
		entries = game_state.get("photo_log")
	if entries.is_empty():
		var empty: Label = Label.new()
		empty.text = "No photos yet. Press %s to take a photo." % _bound_key_text("photo")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_photos_box.add_child(empty)
		return
	for entry in entries:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var texture: Texture2D = null
		var thumb_path: String = ""
		if entry is Dictionary:
			thumb_path = str((entry as Dictionary).get("file", ""))
		if not thumb_path.is_empty() and FileAccess.file_exists(thumb_path):
			var image: Image = Image.load_from_file(thumb_path)
			if image != null and not image.is_empty():
				texture = ImageTexture.create_from_image(image)
		var caption: String = ""
		var time_text: String = ""
		if entry is Dictionary:
			caption = "%s — %s" % [str((entry as Dictionary).get("label", "Photo")),
				str((entry as Dictionary).get("location", ""))]
			time_text = str((entry as Dictionary).get("time", ""))
		else:
			caption = str(entry)
		if not time_text.is_empty():
			caption += "\nTaken: " + time_text
		if texture != null:
			# U24: larger thumbnails (160x106), click to enlarge.
			var thumb_button: Button = Button.new()
			thumb_button.custom_minimum_size = Vector2(160, 106)
			thumb_button.expand_icon = true
			thumb_button.icon = texture
			thumb_button.tooltip_text = "Click to enlarge"
			thumb_button.pressed.connect(_show_photo_overlay.bind(texture, caption))
			row.add_child(thumb_button)
		else:
			row.add_child(_photo_placeholder(entry, caption))
		var label: Label = Label.new()
		label.text = caption
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		_photos_box.add_child(row)


func _photo_placeholder(entry: Variant, caption: String) -> Control:
	# U24: a labelled placeholder, not a bare colour block that
	# reads as a broken image.
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(160, 106)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.20, 0.24, 1.0)
	style.border_color = Color(0.45, 0.50, 0.55, 1.0)
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	var label: Label = Label.new()
	var subject: String = "Photo"
	if entry is Dictionary:
		subject = str((entry as Dictionary).get("label", "Photo"))
	label.text = "No image saved\n" + subject
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	return panel


func _load_settings_into_controls() -> void:
	var game_state: Node = _game_state()
	if game_state == null:
		return
	_sensitivity_slider.set_value_no_signal(float(game_state.get("sensitivity")))
	_sensitivity_value.text = "%.2f" % float(game_state.get("sensitivity"))
	_thrust_slider.set_value_no_signal(float(game_state.get("thrust_accel")))
	_thrust_value.text = "%.1f m/s^2" % float(game_state.get("thrust_accel"))
	_auto_brake_check.set_pressed_no_signal(bool(game_state.get("auto_brake")))
	_reduced_motion_check.set_pressed_no_signal(bool(game_state.get("reduced_motion")))
	_volume_slider.set_value_no_signal(float(game_state.get("volume_db")))
	_volume_value.text = "%d dB" % int(game_state.get("volume_db"))
	_touch_check.set_pressed_no_signal(bool(game_state.get("touch_controls_enabled")))
	if _rotation_slider != null:
		_rotation_slider.set_value_no_signal(float(game_state.get("rotation_speed")))
	if _rotation_value != null:
		_rotation_value.text = "%.1f" % float(game_state.get("rotation_speed"))
	if _high_contrast_check != null:
		_high_contrast_check.set_pressed_no_signal(bool(game_state.get("high_contrast")))
	if _seated_check != null:
		_seated_check.set_pressed_no_signal(bool(game_state.get("seated_mode")))
	if _stabilisation_check != null:
		_stabilisation_check.set_pressed_no_signal(bool(game_state.get("stabilisation")))
	if _music_check != null:
		_music_check.set_pressed_no_signal(bool(game_state.get("music_enabled")))
	_refresh_rebind_buttons()


func _save_settings() -> void:
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("save_game"):
		save_system.call("save_game")


func _on_sensitivity_changed(value: float) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("sensitivity", value)
	_sensitivity_value.text = "%.2f" % value
	_save_settings()


func _on_thrust_changed(value: float) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("thrust_accel", value)
	_thrust_value.text = "%.1f m/s^2" % value
	_save_settings()


func _on_auto_brake_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("auto_brake", pressed)
	_save_settings()


func _on_reduced_motion_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("reduced_motion", pressed)
	_save_settings()


func _on_volume_changed(value: float) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("volume_db", value)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("set_volume_db"):
		audio.call("set_volume_db", value)
	_volume_value.text = "%d dB" % int(value)
	_save_settings()


func _on_touch_toggled(pressed: bool) -> void:
	var game_state: Node = _game_state()
	if game_state != null:
		game_state.set("touch_controls_enabled", pressed)
	# U8: the toggle actually shows/hides the overlay, through the
	# UIManager that owns it.
	var root: Node = get_tree().current_scene
	if root != null and root.get("_ui") != null:
		var ui: Node = root.get("_ui")
		if pressed and ui.has_method("show_touch_controls"):
			ui.call("show_touch_controls")
		elif not pressed and ui.has_method("hide_touch_controls"):
			ui.call("hide_touch_controls")
	_save_settings()


func _on_close() -> void:
	visible = false
	closed.emit()
