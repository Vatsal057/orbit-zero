extends CanvasLayer
## UIManager (Module D). Thin helper the integrator instances once as a
## CanvasLayer (layer 10). Lazily instantiates the UI scenes, manages which
## are visible, and forwards title/pause signals. Every scene also works
## standalone when instanced directly — this manager is a convenience, not
## a requirement. Call hide_all() before switching major game states.

signal new_game_requested
signal continue_requested
signal settings_requested
signal quit_to_title_requested
signal dialogue_choice_selected(index: int)
signal dialogue_cancelled
signal mission_accepted(id: String)

const TITLE_SCENE: PackedScene = preload("res://scenes/ui/title_screen.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const TABLET_SCENE: PackedScene = preload("res://scenes/ui/tablet.tscn")
const PAUSE_SCENE: PackedScene = preload("res://scenes/ui/pause_menu.tscn")
const DIALOGUE_SCENE: PackedScene = preload("res://scenes/ui/dialogue_box.tscn")
const MISSION_BOARD_SCENE: PackedScene = preload("res://scenes/ui/mission_board.tscn")
const TOUCH_SCENE: PackedScene = preload("res://scenes/ui/touch_controls.tscn")

var _title: Control = null
var _hud: Control = null
var _tablet: Control = null
var _pause: Control = null
var _dialogue: Control = null
var _mission_board: Control = null
var _touch: Control = null


func _ready() -> void:
	layer = 10
	hide_all()


func get_hud() -> Control:
	_ensure_hud()
	return _hud


func get_tablet() -> Control:
	_ensure_tablet()
	return _tablet


func show_title() -> void:
	hide_all()
	_ensure_title()
	_title.visible = true
	if _title.has_method("refresh_continue_state"):
		_title.call("refresh_continue_state")
	if _title.has_method("grab_initial_focus"):
		_title.call("grab_initial_focus")


func show_hud() -> void:
	hide_all()
	_ensure_hud()
	_hud.visible = true


func show_tablet() -> void:
	_ensure_hud()
	_hud.visible = true
	_ensure_tablet()
	_tablet.visible = true
	move_child(_tablet, -1)
	if _tablet.has_method("refresh"):
		_tablet.call("refresh")
	# U8: the touch overlay follows the setting whenever the
	# tablet opens, so a saved "on" is honoured from the start.
	_sync_touch_overlay()


func show_pause() -> void:
	_ensure_hud()
	_hud.visible = true
	_ensure_pause()
	move_child(_pause, -1)
	_pause.call("show_menu")


func hide_pause() -> void:
	# U7: hide the pause panel without unpausing, while the tablet
	# opened from pause is on top. The tree stays paused.
	if _pause != null:
		_pause.visible = false


func show_dialogue(data: Dictionary) -> void:
	_ensure_hud()
	_hud.visible = true
	if _hud.has_method("set_dialogue_open"):
		_hud.call("set_dialogue_open", true)
	_ensure_dialogue()
	move_child(_dialogue, -1)
	_dialogue.call("show_dialogue", data)


func hide_dialogue() -> void:
	if _dialogue != null:
		_dialogue.visible = false
	if _hud != null and _hud.has_method("set_dialogue_open"):
		_hud.call("set_dialogue_open", false)


func show_mission_board() -> void:
	_ensure_hud()
	_hud.visible = true
	_ensure_mission_board()
	move_child(_mission_board, -1)
	_mission_board.visible = true
	if _mission_board.has_method("refresh"):
		_mission_board.call("refresh")


func show_touch_controls() -> void:
	_ensure_touch()
	_touch.visible = true
	if _touch.has_method("refresh_visibility"):
		_touch.call("refresh_visibility")
		_touch.visible = true


func hide_touch_controls() -> void:
	if _touch != null:
		_touch.visible = false


func _sync_touch_overlay() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and bool(game_state.get("touch_controls_enabled")):
		show_touch_controls()
	else:
		hide_touch_controls()


func hide_all() -> void:
	for node in [_title, _hud, _tablet, _pause, _dialogue, _mission_board, _touch]:
		if node != null:
			node.visible = false
	if _hud != null and _hud.has_method("set_dialogue_open"):
		_hud.call("set_dialogue_open", false)
	if get_tree() != null:
		get_tree().paused = false


func _ensure_title() -> void:
	if _title != null:
		return
	_title = TITLE_SCENE.instantiate() as Control
	add_child(_title)
	_title.connect("new_game_requested", func() -> void: new_game_requested.emit())
	_title.connect("continue_requested", func() -> void: continue_requested.emit())
	_title.connect("settings_requested", func() -> void: settings_requested.emit())
	_title.visible = false


func _ensure_hud() -> void:
	if _hud != null:
		return
	_hud = HUD_SCENE.instantiate() as Control
	add_child(_hud)
	_hud.visible = false


func _ensure_tablet() -> void:
	if _tablet != null:
		return
	_tablet = TABLET_SCENE.instantiate() as Control
	add_child(_tablet)
	_tablet.visible = false


func _ensure_pause() -> void:
	if _pause != null:
		return
	_pause = PAUSE_SCENE.instantiate() as Control
	add_child(_pause)
	_pause.connect("settings_requested", func() -> void: settings_requested.emit())
	_pause.connect("quit_to_title_requested", func() -> void: quit_to_title_requested.emit())
	_pause.visible = false


func _ensure_dialogue() -> void:
	if _dialogue != null:
		return
	_dialogue = DIALOGUE_SCENE.instantiate() as Control
	add_child(_dialogue)
	_dialogue.connect("choice_selected", func(index: int) -> void: dialogue_choice_selected.emit(index))
	_dialogue.connect("dialogue_cancelled", func() -> void: dialogue_cancelled.emit())
	_dialogue.visible = false


func _ensure_mission_board() -> void:
	if _mission_board != null:
		return
	_mission_board = MISSION_BOARD_SCENE.instantiate() as Control
	add_child(_mission_board)
	_mission_board.connect("mission_accepted", func(id: String) -> void: mission_accepted.emit(id))
	_mission_board.visible = false


func _ensure_touch() -> void:
	if _touch != null:
		return
	_touch = TOUCH_SCENE.instantiate() as Control
	add_child(_touch)
