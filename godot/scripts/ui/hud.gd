extends Control
## Compact HUD (Module D). Diegetic tablet is primary (Doc 13); this HUD
## carries only objective, prompt, velocity/drift, orientation, suit/tether
## (EVA), comms, nav target, fuel, warnings, credits, and subtitles with
## speaker labels.
## Prompts are high-contrast (white text, black outline). Warnings always
## carry the "[!]" shape marker plus the text prefix "WARNING:" so they do
## not rely on colour alone, whether or not high-contrast mode is on (U10).
## Subtitles are queued with a length-scaled duration and a short log the
## tablet can re-read (U23); while dialogue is open they queue silently
## and never show through the dialogue box (U17).

var _subtitle_time: float = 0.0
var _warning_time: float = 0.0
var _high_contrast_applied: bool = false
var _subtitle_queue: Array = []
var _subtitle_log: Array = []
var _dialogue_open: bool = false

@onready var _objective_label: Label = $TopLeft/ObjectiveLabel
@onready var _credits_label: Label = $TopLeft/CreditsLabel
@onready var _comms_label: Label = $TopRight/CommsLabel
@onready var _warning_label: Label = $TopRight/WarningLabel
@onready var _velocity_label: Label = $BottomLeft/VelocityLabel
@onready var _orientation_label: Label = $BottomLeft/OrientationLabel
@onready var _suit_box: VBoxContainer = $SuitBox
@onready var _o2_label: Label = $SuitBox/O2Label
@onready var _tether_label: Label = $SuitBox/TetherLabel
@onready var _subtitle_label: Label = $BottomCenter/SubtitleLabel
@onready var _prompt_label: Label = $BottomCenter/PromptLabel
@onready var _docking_label: Label = $TopCenter/DockingLabel

var _fuel_label: Label = null
var _nav_label: Label = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# U2: the velocity/orientation block is anchored bottom-left in
	# code as well as in the scene, so it can never drift off the
	# right edge of the viewport at any width.
	var bottom_left: VBoxContainer = $BottomLeft
	bottom_left.anchor_left = 0.0
	bottom_left.anchor_top = 1.0
	bottom_left.anchor_right = 0.0
	bottom_left.anchor_bottom = 1.0
	bottom_left.offset_left = 16.0
	bottom_left.offset_top = -64.0
	bottom_left.offset_right = 520.0
	bottom_left.offset_bottom = -12.0
	bottom_left.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bottom_left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# U11/U18: fuel and nav-target labels live in the top-right
	# stack, separate from the comms status, so neither overwrites
	# the other and neither is double-prefixed.
	var top_right: VBoxContainer = $TopRight
	_fuel_label = _make_hud_label("Fuel: 100 / 100", 15)
	top_right.add_child(_fuel_label)
	top_right.move_child(_fuel_label, 1)
	_nav_label = _make_hud_label("", 15)
	_nav_label.visible = false
	top_right.add_child(_nav_label)
	top_right.move_child(_nav_label, 2)
	set_credits(150)
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		set_credits(int(game_state.get("credits")))
		if game_state.has_signal("credits_changed"):
			game_state.connect("credits_changed", set_credits)


func _make_hud_label(text: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _process(delta: float) -> void:
	_apply_high_contrast()
	if _subtitle_time > 0.0:
		_subtitle_time -= delta
		if _subtitle_time <= 0.0:
			_subtitle_label.visible = false
			_show_next_subtitle()
	if _warning_time > 0.0:
		_warning_time -= delta
		if _warning_time <= 0.0:
			_warning_label.visible = false


func _apply_high_contrast() -> void:
	# High-contrast prompts (Doc 13.3): yellow text on a dark backing.
	var game_state: Node = get_node_or_null("/root/GameState")
	var enabled: bool = false
	if game_state != null:
		enabled = bool(game_state.get("high_contrast"))
	if enabled == _high_contrast_applied:
		return
	_high_contrast_applied = enabled
	var prompt_col: Color = Color(1.0, 0.95, 0.3) if enabled else Color(1, 1, 1)
	_prompt_label.add_theme_color_override("font_color", prompt_col)
	_prompt_label.add_theme_color_override("font_outline_color", Color(0, 0, 0) if enabled else Color(0, 0, 0, 0.9))
	_prompt_label.add_theme_constant_override("outline_size", 10 if enabled else 6)
	_objective_label.add_theme_color_override("font_color", prompt_col)
	_warning_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.3) if enabled else Color(1, 1, 1))


func set_objective(text: String) -> void:
	_objective_label.text = "Objective: " + text if not text.is_empty() else "Objective: —"


func set_prompt(text: String) -> void:
	_prompt_label.text = text
	_prompt_label.visible = not text.is_empty()


func set_docking(text: String) -> void:
	# Docking readout lives at top centre, separate from the interact
	# prompt and subtitles at the bottom, so the three never overlap.
	_docking_label.text = text
	_docking_label.visible = not text.is_empty()


func set_velocity(v: Vector3, facing: Basis = Basis.IDENTITY, auto_brake: bool = true) -> void:
	# M3: the raw world xyz drift components were unreadable while
	# turning (the axes rotate with the player). Show speed, the
	# drift direction relative to where the player is facing, and
	# whether auto-brake will stop the drift on its own.
	var speed: float = v.length()
	var direction: String = "Stopped"
	if speed >= 0.05:
		var fwd: float = v.dot(-facing.z.normalized())
		var side: float = v.dot(facing.x.normalized())
		var up: float = v.dot(facing.y.normalized())
		var a_fwd: float = absf(fwd)
		var a_side: float = absf(side)
		var a_up: float = absf(up)
		if a_fwd >= a_side and a_fwd >= a_up:
			direction = "drifting forward" if fwd > 0.0 else "drifting back"
		elif a_up >= a_side:
			direction = "drifting up" if up > 0.0 else "drifting down"
		else:
			direction = "drifting right" if side > 0.0 else "drifting left"
	_velocity_label.text = "Velocity: %.2f m/s  |  %s  |  Auto-brake %s" % [speed, direction, "on" if auto_brake else "off"]


func set_velocity_text(text: String) -> void:
	_velocity_label.text = text


func set_orientation(text: String) -> void:
	_orientation_label.text = text


func set_eva_mode(eva: bool) -> void:
	_suit_box.visible = eva


func set_suit(o2_value: float, tethered: bool, tether_text: String = "", o2_capacity: float = -1.0) -> void:
	# T14: O2 is shown against the LIVE capacity (100, or 125 with
	# the EVA Carrier upgrade), never clamped to 100. Without a
	# capacity the value is shown as a plain number.
	if o2_capacity > 0.0:
		_o2_label.text = "Suit O2: %d / %d" % [int(clampf(o2_value, 0.0, o2_capacity)), int(o2_capacity)]
	else:
		_o2_label.text = "Suit O2: %d" % int(maxf(0.0, o2_value))
	if not tether_text.is_empty():
		_tether_label.text = tether_text
	elif tethered:
		_tether_label.text = "Tether: ATTACHED"
	else:
		_tether_label.text = "Tether: FREE"


func set_comms(text: String) -> void:
	# U11: one prefix only. Callers pass plain status text; a stray
	# "COMMS:" already in the string is stripped, never doubled.
	var clean: String = text.strip_edges()
	if clean.to_upper().begins_with("COMMS:"):
		clean = clean.substr(6).strip_edges()
	if clean.is_empty():
		clean = "OK"
	_comms_label.text = "COMMS: " + clean


func set_nav(text: String) -> void:
	# U11: the nav target has its own label, below comms.
	if _nav_label == null:
		return
	_nav_label.text = text
	_nav_label.visible = not text.is_empty()


func set_fuel(fuel: float, capacity: float = 100.0) -> void:
	# U18: a fuel readout that is always on screen.
	if _fuel_label == null:
		return
	_fuel_label.text = "Fuel: %d / %d" % [int(roundf(fuel)), int(capacity)]


func set_credits(n: int) -> void:
	_credits_label.text = "Credits: %d" % n


func set_dialogue_open(open: bool) -> void:
	# U17: while dialogue is open, subtitles queue but never show
	# through the dialogue box. Closing resumes the queue.
	_dialogue_open = open
	if open:
		_subtitle_label.visible = false
		_subtitle_time = 0.0
	else:
		_show_next_subtitle()


func is_dialogue_open() -> bool:
	return _dialogue_open


func get_subtitle_log() -> Array:
	# U23: the last few subtitles, newest last, for the tablet log.
	return _subtitle_log.duplicate()


func show_subtitle(speaker: String, text: String, duration: float = -1.0) -> void:
	if text.is_empty():
		return
	var entry: Dictionary = {"speaker": speaker, "text": text}
	_subtitle_log.append(entry)
	while _subtitle_log.size() > 8:
		_subtitle_log.remove_at(0)
	# U23: duration scales with length (about 55 characters a
	# second, 3 s minimum, 9 s maximum) unless the caller passes one.
	var shown_duration: float = duration
	if shown_duration <= 0.0:
		shown_duration = clampf(3.0 + float(text.length()) / 55.0, 3.0, 9.0)
	if _subtitle_time > 0.0 or _dialogue_open:
		_subtitle_queue.append({"speaker": speaker, "text": text, "duration": shown_duration})
		return
	_display_subtitle(speaker, text, shown_duration)


func _display_subtitle(speaker: String, text: String, duration: float) -> void:
	if speaker.is_empty():
		_subtitle_label.text = text
	else:
		_subtitle_label.text = "%s: %s" % [speaker, text]
	_subtitle_label.visible = true
	_subtitle_time = duration


func _show_next_subtitle() -> void:
	if _dialogue_open or _subtitle_queue.is_empty():
		return
	var next: Dictionary = _subtitle_queue[0]
	_subtitle_queue.remove_at(0)
	_display_subtitle(String(next.get("speaker", "")), String(next.get("text", "")), float(next.get("duration", 5.0)))


func show_warning(text: String, duration: float = 4.0) -> void:
	if text.is_empty():
		_warning_label.visible = false
		return
	# U10: the [!] shape marker is ALWAYS present, not only when
	# high-contrast mode is already on. Warnings stay text-first, so
	# they never rely on colour alone.
	_warning_label.text = "[!] WARNING: " + text
	_warning_label.visible = true
	_warning_time = duration
