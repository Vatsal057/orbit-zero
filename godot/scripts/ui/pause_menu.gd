extends Control
## Pause menu (Module D). Pauses the scene tree while visible; this node
## runs while paused (process_mode Always, set in the scene). Settings and
## Quit-to-Title are signals — the integrator decides what they open.
## Restart at Checkpoint (T17) calls MissionManager.restart_at_checkpoint
## directly (Fix A's recovery path) and resumes play. Esc resumes (U21).

signal resume_requested
signal settings_requested
signal quit_to_title_requested

@onready var _status_label: Label = $CenterContainer/PausePanel/PauseVBox/StatusLabel
@onready var _resume_button: Button = $CenterContainer/PausePanel/PauseVBox/ResumeButton


func _ready() -> void:
	$CenterContainer/PausePanel/PauseVBox/ResumeButton.pressed.connect(_on_resume)
	$CenterContainer/PausePanel/PauseVBox/SaveButton.pressed.connect(_on_save)
	$CenterContainer/PausePanel/PauseVBox/LoadButton.pressed.connect(_on_load)
	$CenterContainer/PausePanel/PauseVBox/SettingsButton.pressed.connect(_on_settings)
	$CenterContainer/PausePanel/PauseVBox/QuitButton.pressed.connect(_on_quit)
	# T17: restart-at-checkpoint button, built in code (the scene is
	# owned by Fix C). It sits above the status line so it is always
	# reachable at 720p.
	var restart_button: Button = Button.new()
	restart_button.name = "RestartButton"
	restart_button.text = "Restart at Checkpoint"
	restart_button.pressed.connect(_on_restart)
	var vbox: VBoxContainer = $CenterContainer/PausePanel/PauseVBox
	vbox.add_child(restart_button)
	vbox.move_child(restart_button, vbox.get_child_count() - 2)
	_apply_panel_style()


func _unhandled_input(event: InputEvent) -> void:
	# U21: Esc resumes from pause. The main scene's input handling
	# does not run while the tree is paused, so the pause menu
	# handles it itself.
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: Key = (event as InputEventKey).physical_keycode
		if keycode == KEY_NONE:
			keycode = (event as InputEventKey).keycode
		if keycode == KEY_ESCAPE:
			_on_resume()
			get_viewport().set_input_as_handled()


func _apply_panel_style() -> void:
	var panel: PanelContainer = $CenterContainer/PausePanel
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


func show_menu() -> void:
	_status_label.text = ""
	visible = true
	get_tree().paused = true
	# U21: initial focus on Resume.
	_resume_button.grab_focus()


func hide_menu() -> void:
	visible = false
	get_tree().paused = false


func _on_resume() -> void:
	hide_menu()
	resume_requested.emit()


func _on_restart() -> void:
	# T17 remainder: Fix A's restart_at_checkpoint path, wired to a
	# button. A failed or stuck mission restarts at its last
	# checkpoint; with no active mission nothing happens.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null and mission_manager.has_method("restart_at_checkpoint"):
		if bool(mission_manager.call("restart_at_checkpoint")):
			_status_label.text = "Restarted at the last checkpoint."
			hide_menu()
			return
	_status_label.text = "No active mission to restart."


func _on_save() -> void:
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("save_game"):
		if bool(save_system.call("save_game")):
			_status_label.text = "Saved."
		else:
			_status_label.text = "Save failed."
	else:
		_status_label.text = "Save unavailable."


func _on_load() -> void:
	# T6: Load restores through main's full Continue-style restore
	# (GameState + mission progress, saved object states, player
	# position, route flags, HUD) via the scene root, Main. A plain
	# SaveSystem.load_game() alone would leave the player, the world
	# objects and the HUD on the pre-load state, so the fallback
	# below never claims a full restore.
	var main_node: Node = get_tree().current_scene
	if main_node != null and main_node.has_method("restore_from_save"):
		if bool(main_node.call("restore_from_save")):
			_status_label.text = "Loaded."
			hide_menu()
			return
		_status_label.text = "No save found, or the save is corrupt."
		return
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("load_game"):
		if bool(save_system.call("load_game")):
			_status_label.text = "Save data loaded, but the scene could not be restored. Use Continue from the title screen for a full restore."
		else:
			_status_label.text = "No save found, or the save is corrupt."
	else:
		_status_label.text = "Load unavailable."


func _on_settings() -> void:
	settings_requested.emit()


func _on_quit() -> void:
	hide_menu()
	quit_to_title_requested.emit()
