extends Area3D
## Switch panel switch (Module A). Attach to each switch Area3D in
## scenes/shuttle_interior.tscn. The Area3D carries metadata "system"
## ("lights", "power" or "comms"); the sibling mesh named "Lever"
## under the same parent tilts when toggled.
##
## toggle() calls GameState.set_system(system, enabled) when the
## GameState autoload is present. In a standalone test (no autoload)
## it stores the state locally in _local_state and prints, so the
## scene still loads and the switch visibly moves. Clicking the
## switch (Area3D input_event, left mouse) also toggles it.

var _local_state: bool = true
var _system: String = ""


func _ready() -> void:
	_system = str(get_meta("system")) if has_meta("system") else "lights"
	input_event.connect(_on_input_event)
	_apply_visual(_current_state())


func system_name() -> String:
	return _system


func is_enabled() -> bool:
	return _current_state()


func toggle() -> bool:
	var next: bool = not _current_state()
	set_enabled(next)
	return next


func set_enabled(enabled: bool) -> void:
	var gs := _game_state()
	if gs != null and gs.has_method("set_system"):
		gs.set_system(_system, enabled)
	else:
		_local_state = enabled
		print("switch_panel: GameState absent, local state ", _system, "=", enabled)
	_apply_visual(enabled)


func _current_state() -> bool:
	var gs := _game_state()
	if gs != null and gs.has_method("get_system"):
		return bool(gs.get_system(_system))
	return _local_state


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _apply_visual(enabled: bool) -> void:
	var lever := get_parent().get_node_or_null("Lever") as MeshInstance3D
	if lever == null:
		return
	# Lever tilts up when ON, down when OFF. Keep the other axes.
	var r := lever.rotation
	r.x = -0.35 if enabled else 0.35
	lever.rotation = r


func _on_input_event(_camera: Node, event: InputEvent, _pos: Vector3,
		_normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			toggle()
