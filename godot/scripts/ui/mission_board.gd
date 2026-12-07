extends Control
## Mission board (Module D). Lists available missions and accepts them via
## MissionManager.start_mission(id). Mission data sources, in order:
##  1. res://data/missions.json (Module C data file)
##  2. MissionManager "missions" property, if it exposes one
##  3. MissionManager get_all_missions() / get_available_missions(), if present
## data/missions.json was present at build time ({"missions": [...]});
## the MissionManager fallback uses get_all_mission_ids() + get_mission().
## Display (U12/S4/S20/U25/V22): every row shows its chapter, its
## state badge (Active / Completed / Locked), required equipment and
## rewards; locked missions are visible with their requirement; the
## Accept button is disabled for the active and completed missions;
## an NPC-filtered view names the NPC and offers "Show all jobs".

signal mission_accepted(id: String)
signal closed

const LOCATION_NAMES: Dictionary = {
	"meridian_station": "Meridian Station",
	"kestrel_hauler": "Kestrel Hauler",
	"satellite_worksite": "Satellite Worksite",
	"debris_field": "Debris Field",
	"derelict": "Derelict Asset",
	"work_platform": "Work Platform",
}

@onready var _missions_box: VBoxContainer = $CenterContainer/BoardPanel/BoardVBox/BoardScroll/MissionsBox


func _ready() -> void:
	$CenterContainer/BoardPanel/BoardVBox/CloseButton.pressed.connect(_on_close)
	_apply_panel_style()
	# U25: the scroll never scrolls sideways, so buttons stay
	# inside the scroll width instead of clipping at its edge.
	var scroll: ScrollContainer = $CenterContainer/BoardPanel/BoardVBox/BoardScroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	# U21: Esc closes the board; the Close button takes focus when
	# the board opens, so Enter closes it too.
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var keycode: Key = (event as InputEventKey).physical_keycode
		if keycode == KEY_NONE:
			keycode = (event as InputEventKey).keycode
		if keycode == KEY_ESCAPE:
			_on_close()
			get_viewport().set_input_as_handled()


func _apply_panel_style() -> void:
	var panel: PanelContainer = $CenterContainer/BoardPanel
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


func _section_header(text: String) -> Label:
	# U25: section headers are larger and brighter than body text,
	# so missions, directory and upgrades read as separate sections.
	var header: Label = Label.new()
	header.text = text
	header.add_theme_font_size_override("font_size", 20)
	header.add_theme_color_override("font_color", Color(0.95, 0.90, 0.70, 1))
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return header


func _separator() -> HSeparator:
	return HSeparator.new()


func refresh() -> void:
	for child in _missions_box.get_children():
		child.queue_free()
	var filter_npc: String = _board_filter_npc()
	if not filter_npc.is_empty():
		var filter_label: Label = Label.new()
		filter_label.text = "Jobs from %s:" % _npc_display_name_for(filter_npc)
		filter_label.add_theme_font_size_override("font_size", 17)
		filter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_missions_box.add_child(filter_label)
		var show_all: Button = Button.new()
		show_all.text = "Show all jobs"
		show_all.pressed.connect(_on_show_all_jobs)
		_missions_box.add_child(show_all)
	_missions_box.add_child(_section_header("Missions"))
	var missions: Array = _load_missions()
	if missions.is_empty() and filter_npc.is_empty():
		var empty: Label = Label.new()
		empty.text = "No missions available yet. Check back after talking to the crew."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_missions_box.add_child(empty)
	elif missions.is_empty():
		var empty_filtered: Label = Label.new()
		empty_filtered.text = "No jobs from %s right now. Check the full board later." % _npc_display_name_for(filter_npc)
		empty_filtered.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_missions_box.add_child(empty_filtered)
	for mission in missions:
		if not (mission is Dictionary):
			continue
		_add_mission_row(mission)
	# U12: locked missions are shown greyed with their requirement
	# (Fix A's get_locked_missions reason hook), not hidden. The
	# NPC-filtered view is a job offer, not the whole board, so it
	# does not list locked missions.
	if filter_npc.is_empty():
		_add_locked_rows()
	_missions_box.add_child(_separator())
	_add_directory_section()
	_missions_box.add_child(_separator())
	_add_upgrade_section()
	# U21: initial focus on Close.
	var close_button: Button = $CenterContainer/BoardPanel/BoardVBox/CloseButton
	close_button.grab_focus()


func _board_filter_npc() -> String:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("get_flag"):
		return String(game_state.call("get_flag", "board_filter_npc", ""))
	return ""


func _on_show_all_jobs() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("set_flag"):
		game_state.call("set_flag", "board_filter_npc", "")
	refresh()


func _npc_display_name_for(npc_id: String) -> String:
	# S20/V22: crew display names, never raw ids.
	var names: Dictionary = {
		"reyes": "Commander Reyes",
		"okafor": "Dr. Okafor",
		"park": "Engineer Park",
		"haddad": "Logistics Specialist Haddad",
		"novak": "Pilot Novak",
		"chen": "Astronaut Chen",
		"mission_control": "Mission Control",
	}
	if names.has(npc_id):
		return String(names[npc_id])
	var path: String = "res://data/npcs.json"
	if FileAccess.file_exists(path):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file != null:
			var parsed: JSON = JSON.new()
			if parsed.parse(file.get_as_text()) == OK and parsed.data is Dictionary:
				for entry in (parsed.data as Dictionary).get("npcs", []):
					if entry is Dictionary and String(entry.get("id", "")) == npc_id:
						return String(entry.get("name", npc_id))
	return npc_id.replace("_", " ").capitalize()


func _mission_display_name(mission_id: String) -> String:
	var manager: Node = get_node_or_null("/root/MissionManager")
	if manager != null and manager.has_method("get_mission"):
		var mission: Dictionary = manager.call("get_mission", mission_id)
		if not mission.is_empty():
			return String(mission.get("title", mission_id))
	return mission_id.replace("_", " ").capitalize()


func _add_directory_section() -> void:
	_missions_box.add_child(_section_header("Meridian Station directory"))
	if not FileAccess.file_exists("res://data/station_directory.json"):
		return
	var file: FileAccess = FileAccess.open("res://data/station_directory.json", FileAccess.READ)
	if file == null:
		return
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK:
		return
	if not (parsed.data is Dictionary):
		return
	for area in (parsed.data as Dictionary).get("areas", []):
		if not (area is Dictionary):
			continue
		var label: Label = Label.new()
		label.text = "%s: %s" % [str(area.get("name", "")), str(area.get("description", ""))]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_missions_box.add_child(label)


func _add_upgrade_section() -> void:
	_missions_box.add_child(_section_header("Upgrades (spend credits; effects apply at once)"))
	for upgrade in _load_upgrades():
		if not (upgrade is Dictionary):
			continue
		_add_upgrade_row(upgrade)


func _load_upgrades() -> Array:
	var path: String = "res://data/upgrades.json"
	if not FileAccess.file_exists(path):
		return []
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var parsed: JSON = JSON.new()
	if parsed.parse(file.get_as_text()) != OK:
		return []
	if parsed.data is Dictionary and (parsed.data as Dictionary).has("upgrades"):
		return (parsed.data as Dictionary)["upgrades"]
	return []


func _add_upgrade_row(upgrade: Dictionary) -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var upgrade_id: String = str(upgrade.get("id", ""))
	var owned: bool = false
	var credits: int = 0
	var requirement_met: bool = true
	var requirement_text: String = ""
	if game_state != null:
		if game_state.has_method("has_upgrade"):
			owned = bool(game_state.call("has_upgrade", upgrade_id))
		credits = int(game_state.get("credits"))
		var requires: String = str(upgrade.get("requires", ""))
		if not requires.is_empty():
			var mm: Node = get_node_or_null("/root/MissionManager")
			if mm != null and mm.has_method("is_mission_completed"):
				requirement_met = bool(mm.call("is_mission_completed", requires))
			else:
				requirement_met = bool(game_state.call("get_flag", "mission_" + requires + "_completed", false))
			requirement_text = " (requires: " + _mission_display_name(requires) + ")"
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var label: Label = Label.new()
	label.text = "%s — %d credits%s: %s" % [str(upgrade.get("name", upgrade_id)), int(upgrade.get("cost_credits", 0)), requirement_text, str(upgrade.get("description", ""))]
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(96, 0)
	if owned:
		button.text = "Owned"
		button.disabled = true
	elif not requirement_met:
		button.text = "Locked"
		button.disabled = true
	elif credits < int(upgrade.get("cost_credits", 0)):
		button.text = "Need credits"
		button.disabled = true
	else:
		button.text = "Buy"
		button.pressed.connect(_on_buy_upgrade.bind(upgrade_id, int(upgrade.get("cost_credits", 0))))
	row.add_child(button)
	_missions_box.add_child(row)


func _on_buy_upgrade(upgrade_id: String, cost: int) -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("purchase_upgrade"):
		if bool(game_state.call("purchase_upgrade", upgrade_id, cost)):
			refresh()
			return
	refresh()


func _add_mission_row(mission: Dictionary) -> void:
	var manager: Node = get_node_or_null("/root/MissionManager")
	var mission_id: String = str(mission.get("id", ""))
	var is_active: bool = false
	var is_repeatable_completed: bool = false
	if manager != null and manager.has_method("get_current_mission_id"):
		is_active = String(manager.call("get_current_mission_id")) == mission_id
	if bool(mission.get("_completed", false)) and bool(mission.get("repeatable", false)):
		is_repeatable_completed = true
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	# S4: chapter label on every row.
	var chapter_label: Label = Label.new()
	var chapter_title: String = ""
	if manager != null and manager.has_method("get_mission_chapter_title"):
		chapter_title = String(manager.call("get_mission_chapter_title", mission_id))
	if chapter_title.is_empty():
		chapter_title = "Chapter %d" % int(mission.get("chapter", 0)) if int(mission.get("chapter", 0)) > 0 else ""
	# U12: state badge in the title line.
	var badge: String = ""
	if is_active:
		badge = " [ACTIVE]"
	elif bool(mission.get("_completed", false)):
		badge = " [COMPLETED]"
	var title: Label = Label.new()
	title.text = str(mission.get("title", mission.get("id", "Mission"))) + badge
	title.add_theme_font_size_override("font_size", 17)
	row.add_child(title)
	if not chapter_title.is_empty():
		chapter_label.text = chapter_title
		chapter_label.add_theme_color_override("font_color", Color(0.7, 0.74, 0.78, 1))
		chapter_label.add_theme_font_size_override("font_size", 13)
		row.add_child(chapter_label)
	var giver_id: String = ""
	if manager != null and manager.has_method("get_mission_giver"):
		giver_id = String(manager.call("get_mission_giver", mission_id))
	if giver_id.is_empty():
		giver_id = String(mission.get("giver", ""))
	if not giver_id.is_empty():
		var giver_label: Label = Label.new()
		giver_label.text = "From: " + _npc_display_name_for(giver_id)
		giver_label.add_theme_color_override("font_color", Color(0.7, 0.74, 0.78, 1))
		giver_label.add_theme_font_size_override("font_size", 13)
		row.add_child(giver_label)
	var briefing: Label = Label.new()
	briefing.text = str(mission.get("briefing", ""))
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(briefing)
	# Equipment (S11 hook) and objective count, in plain words.
	var equipment: Array = []
	if manager != null and manager.has_method("get_mission_equipment_status"):
		equipment = manager.call("get_mission_equipment_status", mission_id)
	var info_parts: Array[String] = []
	if not equipment.is_empty():
		var eq_names: Array[String] = []
		for item in equipment:
			if item is Dictionary:
				eq_names.append(String(item.get("name", "")))
		info_parts.append("Equipment: " + ", ".join(eq_names))
	var objectives: Array = mission.get("objectives", [])
	if not objectives.is_empty():
		var optional_count: int = 0
		for entry in objectives:
			if entry is Dictionary and bool(entry.get("optional", false)):
				optional_count += 1
		if optional_count > 0:
			info_parts.append("%d objectives (%d optional)" % [objectives.size(), optional_count])
		else:
			info_parts.append("%d objectives" % objectives.size())
	var rewards: Dictionary = mission.get("rewards", {})
	if not rewards.is_empty():
		info_parts.append("Reward: %d credits" % int(rewards.get("credits", 0)))
	if not info_parts.is_empty():
		var info_label: Label = Label.new()
		info_label.text = "  ".join(info_parts)
		info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(info_label)
	var accept: Button = Button.new()
	if bool(mission.get("_completed", false)) and not is_repeatable_completed:
		# G15: completed missions are marked Completed and cannot be
		# re-accepted for a full reward.
		accept.text = "Completed"
		accept.disabled = true
	elif is_active:
		# U12: the active mission cannot be restarted by accident
		# from its own Accept button.
		accept.text = "Active"
		accept.disabled = true
	elif is_repeatable_completed:
		accept.text = "Accept again"
		accept.pressed.connect(_on_accept.bind(mission_id))
	else:
		accept.text = "Accept"
		accept.pressed.connect(_on_accept.bind(mission_id))
	row.add_child(accept)
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	row.add_child(spacer)
	_missions_box.add_child(row)


func _add_locked_rows() -> void:
	var manager: Node = get_node_or_null("/root/MissionManager")
	if manager == null or not manager.has_method("get_locked_missions"):
		return
	var locked: Array = manager.call("get_locked_missions")
	if locked.is_empty():
		return
	_missions_box.add_child(_section_header("Locked missions"))
	for entry in locked:
		if not (entry is Dictionary):
			continue
		var mission_id: String = String(entry.get("id", ""))
		var row: VBoxContainer = VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var title: Label = Label.new()
		title.text = String(entry.get("title", mission_id)) + " [LOCKED]"
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", Color(0.6, 0.64, 0.68, 1))
		row.add_child(title)
		var reason: Label = Label.new()
		reason.text = String(entry.get("reason", "Unlocks later in the campaign."))
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason.add_theme_color_override("font_color", Color(0.6, 0.64, 0.68, 1))
		row.add_child(reason)
		var locked_button: Button = Button.new()
		locked_button.text = "Locked"
		locked_button.disabled = true
		row.add_child(locked_button)
		var spacer: Control = Control.new()
		spacer.custom_minimum_size = Vector2(0, 10)
		row.add_child(spacer)
		_missions_box.add_child(row)


func _load_missions() -> Array:
	# Gated by the MissionManager only (unlocks + reputation +
	# completed exclusion). The old full-data-file fallback re-offered
	# locked and completed missions, so it is gone: with no manager
	# the board lists nothing rather than everything.
	# S20: when main set board_filter_npc (an NPC job offer), only
	# that NPC's available jobs are listed. Completed missions are
	# appended, flagged, so their rows read Completed (G15).
	var manager: Node = get_node_or_null("/root/MissionManager")
	if manager == null:
		return []
	var game_state: Node = get_node_or_null("/root/GameState")
	var filter_npc: String = ""
	if game_state != null and game_state.has_method("get_flag"):
		filter_npc = String(game_state.call("get_flag", "board_filter_npc", ""))
	var available: Array = []
	if not filter_npc.is_empty() and manager.has_method("get_npc_jobs"):
		var jobs: Variant = manager.call("get_npc_jobs", filter_npc)
		if jobs is Array:
			available = jobs
	elif manager.has_method("get_available_missions"):
		var gated: Variant = manager.call("get_available_missions")
		if gated is Array:
			available = gated
	var result: Array = available.duplicate()
	# In the NPC-filtered view (S20) completed missions stay out:
	# the filter is a job offer, not a history list.
	if filter_npc.is_empty() and manager.has_method("get_completed_missions"):
		var completed: Variant = manager.call("get_completed_missions")
		var available_ids: Dictionary = {}
		for entry in available:
			if entry is Dictionary:
				available_ids[String(entry.get("id", ""))] = true
		if completed is Array:
			for mission in completed:
				if mission is Dictionary and not available_ids.has(String(mission.get("id", ""))):
					var marked: Dictionary = (mission as Dictionary).duplicate()
					marked["_completed"] = true
					result.append(marked)
	return result


func _on_accept(mission_id: String) -> void:
	var manager: Node = get_node_or_null("/root/MissionManager")
	if manager != null and manager.has_method("start_mission"):
		# G15/S15: a refused start (already completed, or another
		# mission active) must not close the board or emit acceptance.
		if bool(manager.call("start_mission", mission_id)):
			mission_accepted.emit(mission_id)
			visible = false
			return
		return
	# No MissionManager yet: still report the acceptance so the integrator
	# can wire it once Module C lands; the board stays open.
	mission_accepted.emit(mission_id)


func _on_close() -> void:
	visible = false
	closed.emit()
