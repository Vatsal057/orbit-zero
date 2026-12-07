extends Control
## Touch controls overlay (Module D).
## UNVERIFIED ON PHONE: this overlay has never been tested on a real phone
## or tablet. It is hidden unless a touchscreen is detected or the player
## enables touch controls in tablet Settings. The integrator must verify it
## on a phone before calling it done. See WIRING_D.txt.
##
## Layout: LEFT virtual joystick = thrust axes (up = forward, down = back,
## left/right = strafe). RIGHT drag area = look (forwards drag deltas as
## mouse-motion events, and emits look_dragged). Buttons emit the same
## Input actions as the keyboard (CONTRACTS.md names) via
## Input.action_press / action_release, guarded by InputMap.has_action
## so a missing action map entry is silent instead of an error.

signal look_dragged(relative: Vector2)

const STICK_RADIUS: float = 80.0
const STICK_THRESHOLD: float = 0.25

var _stick_active: bool = false
var _stick_touch_index: int = -1
var _stick_centre: Vector2 = Vector2.ZERO
var _stick_vector: Vector2 = Vector2.ZERO
var _look_touch_index: int = -1
var _look_last_pos: Vector2 = Vector2.ZERO
var _mouse_dragging_look: bool = false
var _mouse_stick_active: bool = false

@onready var _stick_area: Control = $LeftStickArea
@onready var _knob: ColorRect = $LeftStickArea/StickKnob
@onready var _look_area: Control = $RightLookArea


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_stick_visible()
	_connect_button($ActionBar/GrabButton, "grab")
	_connect_button($ActionBar/ThrowButton, "throw")
	_connect_button($ActionBar/SecureButton, "secure")
	_connect_button($ActionBar/InteractButton, "interact")
	_connect_button($ActionBar/BrakeButton, "brake")
	_connect_button($VerticalBar/UpButton, "move_up")
	_connect_button($VerticalBar/DownButton, "move_down")
	_connect_button($VerticalBar/TabButton, "use_tablet")
	_connect_button($VerticalBar/PauseButton, "pause")
	_update_visibility()
	_reset_knob()


func _make_stick_visible() -> void:
	# U8: the scene anchors the stick area to the BOTTOM-RIGHT
	# (anchors_preset 3) with a +24 px offset, which puts it a full
	# viewport width off screen (measured x=1304 at 1280 wide), so
	# no player could ever see or drag it. Scenes belong to Fix C,
	# so the anchors are corrected here in code: bottom-left, above
	# the HUD velocity readout, 236x236 px.
	_stick_area.anchor_left = 0.0
	_stick_area.anchor_right = 0.0
	_stick_area.anchor_top = 1.0
	_stick_area.anchor_bottom = 1.0
	_stick_area.offset_left = 24.0
	_stick_area.offset_top = -310.0
	_stick_area.offset_right = 260.0
	_stick_area.offset_bottom = -74.0
	_stick_area.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stick_area.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# The stick area and knob are visibly drawn (a ringed base
	# with a labelled drag area), not a faint rectangle a touch
	# player would not know where to drag.
	var base: ColorRect = $LeftStickArea/StickBase
	base.color = Color(1, 1, 1, 0.10)
	var ring: Panel = Panel.new()
	ring.name = "StickRing"
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style: StyleBoxFlat = StyleBoxFlat.new()
	ring_style.bg_color = Color(1, 1, 1, 0.05)
	ring_style.border_color = Color(1, 1, 1, 0.45)
	ring_style.set_border_width_all(3)
	ring_style.set_corner_radius_all(118)
	ring.add_theme_stylebox_override("panel", ring_style)
	_stick_area.add_child(ring)
	_stick_area.move_child(ring, 0)
	var knob: ColorRect = $LeftStickArea/StickKnob
	knob.color = Color(0.92, 0.94, 0.97, 0.85)
	var knob_panel: Panel = Panel.new()
	knob_panel.name = "KnobPanel"
	knob_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	knob_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style: StyleBoxFlat = StyleBoxFlat.new()
	knob_style.bg_color = Color(0.92, 0.94, 0.97, 0.85)
	knob_style.border_color = Color(0.1, 0.12, 0.14, 0.9)
	knob_style.set_border_width_all(2)
	knob_style.set_corner_radius_all(32)
	knob_panel.add_theme_stylebox_override("panel", knob_style)
	knob.add_child(knob_panel)
	var hint: Label = Label.new()
	hint.name = "StickHint"
	hint.text = "THRUST\nDRAG HERE"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	hint.add_theme_font_size_override("font_size", 14)
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_area.add_child(hint)
	_stick_area.move_child(hint, 1)


func _connect_button(button: Button, action: String) -> void:
	button.button_down.connect(_on_action_down.bind(action))
	button.button_up.connect(_on_action_up.bind(action))


func _update_visibility() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var enabled: bool = false
	if game_state != null:
		enabled = bool(game_state.get("touch_controls_enabled"))
	var touch_available: bool = false
	if DisplayServer.get_name() != "headless":
		touch_available = DisplayServer.is_touchscreen_available()
	visible = enabled or touch_available


func set_touch_mode(enabled: bool) -> void:
	visible = enabled
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		game_state.set("touch_controls_enabled", enabled)


func refresh_visibility() -> void:
	# U8: public re-check, used after the tablet toggle changes
	# touch_controls_enabled mid-session.
	_update_visibility()


func get_stick_vector() -> Vector2:
	return _stick_vector


func _reset_knob() -> void:
	var area_size: Vector2 = _stick_area.size
	_knob.position = (area_size - _knob.size) * 0.5


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			# Mouse drag on the stick area drives the same path as
			# a touch, so the stick is usable and verifiable
			# with a real mouse too.
			if mb.pressed and _stick_area.get_global_rect().has_point(mb.position):
				_mouse_stick_active = true
				_stick_active = true
				_stick_centre = mb.position
				_update_stick(mb.position)
			elif not mb.pressed and _mouse_stick_active:
				_mouse_stick_active = false
				_stick_active = false
				_release_stick_actions()
				_reset_knob()
			elif mb.pressed and _look_area.get_global_rect().has_point(mb.position):
				_mouse_dragging_look = true
				_look_last_pos = mb.position
			elif not mb.pressed:
				_mouse_dragging_look = false
	elif event is InputEventMouseMotion and _mouse_stick_active:
		_update_stick((event as InputEventMouseMotion).position)
	elif event is InputEventMouseMotion and _mouse_dragging_look:
		_apply_look((event as InputEventMouseMotion).relative)


func _handle_touch(touch: InputEventScreenTouch) -> void:
	if touch.pressed:
		if _stick_touch_index == -1 and _stick_area.get_global_rect().has_point(touch.position):
			_stick_touch_index = touch.index
			_stick_active = true
			_stick_centre = touch.position
			_update_stick(touch.position)
		elif _look_touch_index == -1 and _look_area.get_global_rect().has_point(touch.position):
			_look_touch_index = touch.index
			_look_last_pos = touch.position
	else:
		if touch.index == _stick_touch_index:
			_stick_touch_index = -1
			_stick_active = false
			_release_stick_actions()
			_reset_knob()
		if touch.index == _look_touch_index:
			_look_touch_index = -1


func _handle_drag(drag: InputEventScreenDrag) -> void:
	if drag.index == _stick_touch_index and _stick_active:
		_update_stick(drag.position)
	elif drag.index == _look_touch_index:
		_apply_look(drag.relative)
		_look_last_pos = drag.position


func _update_stick(pos: Vector2) -> void:
	var offset: Vector2 = pos - _stick_centre
	if offset.length() > STICK_RADIUS:
		offset = offset.normalized() * STICK_RADIUS
	_stick_vector = offset / STICK_RADIUS
	# Knob follows the finger, clamped to the stick radius, in area space.
	_knob.position = (_stick_centre - _stick_area.global_position) + offset - _knob.size * 0.5
	_apply_stick_actions()


func _apply_stick_actions() -> void:
	_set_action_pressed("move_forward", _stick_vector.y < -STICK_THRESHOLD, -_stick_vector.y)
	_set_action_pressed("move_back", _stick_vector.y > STICK_THRESHOLD, _stick_vector.y)
	_set_action_pressed("move_left", _stick_vector.x < -STICK_THRESHOLD, -_stick_vector.x)
	_set_action_pressed("move_right", _stick_vector.x > STICK_THRESHOLD, _stick_vector.x)


func _release_stick_actions() -> void:
	_stick_vector = Vector2.ZERO
	for action in ["move_forward", "move_back", "move_left", "move_right"]:
		_set_action_pressed(action, false, 0.0)


func _set_action_pressed(action: String, pressed: bool, strength: float) -> void:
	if not InputMap.has_action(action):
		return
	if pressed:
		Input.action_press(action, clampf(strength, 0.0, 1.0))
	else:
		Input.action_release(action)


func _apply_look(relative: Vector2) -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var sensitivity: float = 1.0
	if game_state != null:
		sensitivity = float(game_state.get("sensitivity"))
	look_dragged.emit(relative * sensitivity)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.relative = relative * sensitivity
	Input.parse_input_event(motion)


func _on_action_down(action: String) -> void:
	_set_action_pressed(action, true, 1.0)


func _on_action_up(action: String) -> void:
	_set_action_pressed(action, false, 0.0)
