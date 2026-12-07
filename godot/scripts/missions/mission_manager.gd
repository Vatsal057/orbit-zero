# MissionManager (Module C) — data-driven mission tracking.
# Data: res://data/missions.json (schema in CONTRACTS.md).
# Progress is stored in GameState.flags under "mission_<id>_objective_<n>"
# when GameState is present. When GameState is absent (standalone /tmp test)
# progress falls back to local dicts and prints a warning instead of crashing.
# Fail-forward: restart_at_checkpoint() resets to the last checkpoint
# objective and asks the object spawner (group "object_spawner") to respawn
# mission-critical objects, if one is present.
extends Node

signal objective_changed(text: String)
signal mission_started(id: String)
signal mission_completed(id: String, rewards: Dictionary)
signal mission_failed(id: String, reason: String)

const MISSIONS_PATH: String = "res://data/missions.json"

var _missions: Dictionary = {}
var _current_id: String = ""
var _objective_index: int = 0
var _completed_ids: Array = []
var _local_flags: Dictionary = {}
var _local_credits: int = 150
var _local_reputation: Dictionary = {}
var _local_unlocks: Array = []
var _started_at_unix: float = 0.0
var _last_start_error: String = ""
var _skipped_ids: Array = []
var _chapters: Dictionary = {}


func _load_chapter_titles() -> void:
	# Chapter titles (Doc 09 section 9.3) live in missions.json so the
	# board/tablet banner code reads them from data, not code.
	_chapters = {
		1: "Chapter 1 \u2014 First Orbit",
		2: "Chapter 2 \u2014 Orbital Neighbourhood",
		3: "Chapter 3 \u2014 Outside Work",
		4: "Chapter 4 \u2014 Complications",
		5: "Chapter 5 \u2014 The Discovery",
	}
	if FileAccess.file_exists(MISSIONS_PATH):
		var file: FileAccess = FileAccess.open(MISSIONS_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary and (parsed as Dictionary).has("chapters"):
				for key in (parsed as Dictionary)["chapters"].keys():
					_chapters[int(key)] = String((parsed as Dictionary)["chapters"][key])


func _ready() -> void:
	load_missions()
	_load_chapter_titles()


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")


func _get_flag(key: String, default_value: Variant = null) -> Variant:
	var gs: Node = _game_state()
	if gs != null:
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			return flags.get(key, default_value)
		if gs.has_method("get_flag"):
			return gs.get_flag(key, default_value)
	return _local_flags.get(key, default_value)


func _set_flag(key: String, value: Variant) -> void:
	var gs: Node = _game_state()
	if gs != null:
		if gs.has_method("set_flag"):
			gs.set_flag(key, value)
			return
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			flags[key] = value
			return
		push_warning("MissionManager: GameState present but has no flags/set_flag; using local fallback for " + key)
	_local_flags[key] = value


func _add_credits(amount: int) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("add_credits"):
		gs.add_credits(amount)
		return
	if gs != null:
		push_warning("MissionManager: GameState has no add_credits; using local fallback")
	_local_credits += amount


func _add_reputation(faction: String, amount: int) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("add_reputation"):
		gs.add_reputation(faction, amount)
		# Reputation keys that match a skill track also grow that skill
		# (Doc 11.2): completing work builds the matching track.
		if amount > 0 and gs.has_method("add_skill"):
			var tracks: Variant = gs.get("SKILL_TRACKS")
			if tracks is Array and (tracks as Array).has(faction):
				gs.add_skill(faction, 1)
		return
	if gs != null:
		push_warning("MissionManager: GameState has no add_reputation; using local fallback")
	_local_reputation[faction] = int(_local_reputation.get(faction, 0)) + amount


func get_credits() -> int:
	var gs: Node = _game_state()
	if gs != null:
		var value: Variant = gs.get("credits")
		if value is int:
			return value
	return _local_credits


func get_reputation() -> Dictionary:
	var gs: Node = _game_state()
	if gs != null:
		var value: Variant = gs.get("reputation")
		if value is Dictionary:
			return value
	return _local_reputation.duplicate()


func get_local_flags() -> Dictionary:
	return _local_flags.duplicate()


func load_missions() -> void:
	_missions.clear()
	if not FileAccess.file_exists(MISSIONS_PATH):
		push_warning("MissionManager: missions file missing: " + MISSIONS_PATH)
		return
	var file: FileAccess = FileAccess.open(MISSIONS_PATH, FileAccess.READ)
	if file == null:
		push_warning("MissionManager: could not open " + MISSIONS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var items: Array = []
	if parsed is Dictionary:
		items = parsed.get("missions", [])
	elif parsed is Array:
		items = parsed
	for entry: Variant in items:
		if entry is Dictionary and entry.has("id"):
			_missions[String(entry["id"])] = entry
	if _missions.is_empty():
		push_warning("MissionManager: no missions parsed from " + MISSIONS_PATH)


func get_mission(id: String) -> Dictionary:
	var found: Variant = _missions.get(id, {})
	if found is Dictionary:
		return found
	return {}


func get_all_mission_ids() -> Array:
	return _missions.keys()


func get_chapter_title(chapter: int) -> String:
	return String(_chapters.get(chapter, ""))


func get_mission_chapter_title(id: String) -> String:
	var mission: Dictionary = get_mission(id)
	if mission.is_empty():
		return ""
	return get_chapter_title(int(mission.get("chapter", 0)))


func get_mission_giver(id: String) -> String:
	return String(get_mission(id).get("giver", ""))


func get_mission_follow_up(id: String) -> String:
	return String(get_mission(id).get("follow_up", ""))


func get_mission_follow_up_speaker(id: String) -> String:
	return String(get_mission(id).get("follow_up_speaker", get_mission_giver(id)))


func get_mission_briefing(id: String) -> String:
	return String(get_mission(id).get("briefing", ""))


func get_required_equipment(id: String) -> Array:
	var mission: Dictionary = get_mission(id)
	if mission.is_empty():
		return []
	return (mission.get("required_equipment", []) as Array).duplicate()


func get_equipment_display_name(equipment_id: String) -> String:
	# Display names for required_equipment ids (S11 hook for board/tablet).
	var names: Dictionary = {
		"mission_tablet": "Mission tablet",
		"eva_suit": "EVA suit",
		"tether": "Tether",
		"spare_unit": "Spare unit",
		"toolkit": "Toolkit",
		"camera": "Camera",
		"science_kit": "Science kit",
		"payload_case": "Payload case",
		"hoop_ball": "Hoop ball",
	}
	return String(names.get(equipment_id, equipment_id))


func get_mission_equipment_status(id: String) -> Array:
	# [{id, name, granted}] for the board/tablet (S11). Equipment is
	# granted from shuttle stores when the mission starts (see
	# start_mission); granted here means the flag is set.
	var result: Array = []
	for equipment_id in get_required_equipment(id):
		var eid: String = String(equipment_id)
		result.append({
			"id": eid,
			"name": get_equipment_display_name(eid),
			"granted": bool(_get_flag("has_equipment_" + eid, false)),
		})
	return result


func get_current_mission_details() -> Dictionary:
	# Full briefing view for the tablet Objectives tab (S4/S10/S11/S12
	# hooks; the tablet owns the display). Objectives carry done/current/
	# optional/skipped state.
	var mission: Dictionary = get_current_mission()
	if mission.is_empty():
		return {}
	var objectives: Array = mission.get("objectives", [])
	var rows: Array = []
	for i in range(objectives.size()):
		var entry: Variant = objectives[i]
		if not (entry is Dictionary):
			continue
		var oid: String = String(entry.get("id", ""))
		rows.append({
			"id": oid,
			"text": String(entry.get("text", "")),
			"type": String(entry.get("type", "")),
			"optional": bool(entry.get("optional", false)),
			"done": _completed_ids.has(oid),
			"current": i == _objective_index,
			"skipped": _skipped_ids.has(oid),
		})
	return {
		"id": _current_id,
		"title": String(mission.get("title", _current_id)),
		"chapter": int(mission.get("chapter", 0)),
		"chapter_title": get_mission_chapter_title(_current_id),
		"briefing": String(mission.get("briefing", "")),
		"giver": get_mission_giver(_current_id),
		"follow_up": String(mission.get("follow_up", "")),
		"equipment": get_mission_equipment_status(_current_id),
		"objectives": rows,
	}


func get_objectives_status() -> Array:
	return (get_current_mission_details().get("objectives", []) as Array)


func get_last_start_error() -> String:
	return _last_start_error


func reset_progress() -> void:
	# Full session reset for New Game (T8): no current mission, no
	# completed-objective memory, no local unlocks. GameState flags are
	# reset separately by reset_to_defaults().
	_current_id = ""
	_objective_index = 0
	_completed_ids.clear()
	_skipped_ids.clear()
	_local_unlocks.clear()
	_started_at_unix = 0.0
	_last_start_error = ""


func start_mission(id: String, allow_overwrite: bool = false) -> bool:
	if not _missions.has(id):
		push_warning("MissionManager: unknown mission id: " + id)
		_last_start_error = "Unknown mission."
		return false
	if is_mission_completed(id):
		# Completed missions are not re-accepted for full reward (G15),
		# except repeatable side jobs, whose data marks them repeatable:
		# a fresh start clears the completed flag so the run pays
		# normally (the double-pay guard in complete_mission still
		# protects a single run).
		if bool(_missions.get(id, {}).get("repeatable", false)):
			_set_flag("mission_" + id + "_completed", false)
		else:
			_last_start_error = "Mission already completed."
			return false
	if _current_id != "" and _current_id != id and not allow_overwrite:
		# Silent overwrite guard (S15): starting a different mission
		# while one is active needs an explicit overwrite. Callers that
		# deliberately switch (harness scaffolding, resume) pass true.
		_last_start_error = "Another mission is already active."
		push_warning("MissionManager: refusing to overwrite active mission " + _current_id + " with " + id)
		return false
	_current_id = id
	_objective_index = 0
	_completed_ids.clear()
	_skipped_ids.clear()
	_started_at_unix = Time.get_unix_time_from_system()
	_last_start_error = ""
	_set_flag("mission_" + id + "_started", true)
	_set_flag("mission_" + id + "_completed", false)
	# Required equipment is issued from shuttle stores on acceptance
	# (S11): the requirement is granted and visible, never silent.
	for equipment_id in get_required_equipment(id):
		_set_flag("has_equipment_" + String(equipment_id), true)
	mission_started.emit(id)
	var objective: Dictionary = get_current_objective()
	if not objective.is_empty():
		objective_changed.emit(String(objective.get("text", "")))
	return true


func get_current_mission() -> Dictionary:
	return get_mission(_current_id)


func get_current_mission_id() -> String:
	return _current_id


func get_current_objective() -> Dictionary:
	if _current_id.is_empty():
		return {}
	var mission: Dictionary = get_mission(_current_id)
	var objectives: Array = mission.get("objectives", [])
	if _objective_index < 0 or _objective_index >= objectives.size():
		return {}
	var objective: Variant = objectives[_objective_index]
	if objective is Dictionary:
		return objective
	return {}


func get_objective_index() -> int:
	return _objective_index


func get_mission_elapsed_s() -> float:
	if _started_at_unix <= 0.0:
		return 0.0
	return Time.get_unix_time_from_system() - _started_at_unix


func get_available_missions() -> Array:
	# A mission is offered when it is unlocked by an earlier reward, when
	# it is a starter mission, or when it was already started and not
	# finished. Completed missions are excluded (G15): they are not
	# re-accepted for full reward. Reputation-gated missions
	# additionally need the stated standing (data "min_reputation").
	var available: Array = []
	for mission_id in _missions.keys():
		var mission: Dictionary = get_mission(String(mission_id))
		if mission.is_empty():
			continue
		if is_mission_completed(String(mission_id)) and not bool(mission.get("repeatable", false)):
			continue
		var started: bool = bool(_get_flag("mission_" + String(mission_id) + "_started", false))
		var unlocked: bool = bool(_get_flag("unlock_" + String(mission_id), false))
		var starter: bool = String(mission_id) in ["first_shift", "a_loose_end"]
		if not (starter or unlocked or started):
			continue
		var min_rep: Variant = mission.get("min_reputation", {})
		if min_rep is Dictionary and not (min_rep as Dictionary).is_empty():
			var ok: bool = true
			var rep: Dictionary = get_reputation()
			for faction in (min_rep as Dictionary).keys():
				if int(rep.get(String(faction), 0)) < int((min_rep as Dictionary)[faction]):
					ok = false
			if not ok:
				continue
		available.append(mission)
	return available


func get_locked_missions() -> Array:
	# Missions that exist but are not offered, with the reason the
	# player is locked out (S2/S18 hook for the board display, which
	# Fix B owns). Reasons: reputation gate unmet, or not yet unlocked
	# by the campaign chain.
	var locked: Array = []
	for mission_id in _missions.keys():
		var mid: String = String(mission_id)
		var mission: Dictionary = get_mission(mid)
		if mission.is_empty() or is_mission_completed(mid):
			continue
		var started: bool = bool(_get_flag("mission_" + mid + "_started", false))
		var unlocked: bool = bool(_get_flag("unlock_" + mid, false))
		var starter: bool = mid in ["first_shift", "a_loose_end"]
		if starter or unlocked or started:
			var min_rep: Variant = mission.get("min_reputation", {})
			if min_rep is Dictionary and not (min_rep as Dictionary).is_empty():
				var rep: Dictionary = get_reputation()
				for faction in (min_rep as Dictionary).keys():
					var need: int = int((min_rep as Dictionary)[faction])
					var have: int = int(rep.get(String(faction), 0))
					if have < need:
						locked.append({
							"id": mid,
							"title": String(mission.get("title", mid)),
							"reason": "Requires %s standing %d (have %d)." % [String(faction), need, have],
						})
			continue
		locked.append({
			"id": mid,
			"title": String(mission.get("title", mid)),
			"reason": "Unlocks later in the campaign.",
		})
	return locked


func get_completed_missions() -> Array:
	var done: Array = []
	for mission_id in _missions.keys():
		if is_mission_completed(String(mission_id)):
			done.append(get_mission(String(mission_id)))
	return done


func get_npc_jobs(npc_id: String) -> Array:
	# NPC-specific offers (S20 hook): the missions this NPC offers,
	# filtered to those currently available. The offers list lives in
	# data/npcs.json; this reads it through the MissionManager's copy
	# of the NPC data file so the board can filter without new UI.
	var offers: Array = []
	var path: String = "res://data/npcs.json"
	if FileAccess.file_exists(path):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			file.close()
			var entries: Array = []
			if parsed is Dictionary:
				entries = parsed.get("npcs", [])
			for entry in entries:
				if entry is Dictionary and String(entry.get("id", "")) == npc_id:
					offers = (entry.get("offers", []) as Array).duplicate()
	var available_ids: Dictionary = {}
	for mission in get_available_missions():
		if mission is Dictionary:
			available_ids[String(mission.get("id", ""))] = mission
	var result: Array = []
	for offer_id in offers:
		if available_ids.has(String(offer_id)):
			result.append(available_ids[String(offer_id)])
	return result


func get_save_data() -> Dictionary:
	# Full in-progress state, restored by apply_save_data() so Continue
	# resumes at the same objective instead of restarting the mission.
	var completed: Array = []
	for mission_id in _missions.keys():
		if bool(_get_flag("mission_" + String(mission_id) + "_completed", false)):
			completed.append(String(mission_id))
	return {
		"current_mission": _current_id,
		"objective_index": _objective_index,
		"completed_ids": _completed_ids.duplicate(),
		"skipped_ids": _skipped_ids.duplicate(),
		"completed_missions": completed,
		"started_at_unix": _started_at_unix,
		"unlocks": _local_unlocks.duplicate(),
	}


func apply_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	var mission_id: String = String(data.get("current_mission", ""))
	if mission_id.is_empty() or not _missions.has(mission_id):
		return
	_current_id = mission_id
	_objective_index = clampi(int(data.get("objective_index", 0)), 0, 99)
	var mission: Dictionary = get_mission(mission_id)
	var objectives: Array = mission.get("objectives", [])
	_objective_index = mini(_objective_index, maxi(0, objectives.size() - 1))
	_completed_ids = (data.get("completed_ids", []) as Array).duplicate()
	_skipped_ids = (data.get("skipped_ids", []) as Array).duplicate()
	_started_at_unix = float(data.get("started_at_unix", 0.0))
	for unlock_id in (data.get("unlocks", []) as Array):
		if not _local_unlocks.has(String(unlock_id)):
			_local_unlocks.append(String(unlock_id))
	var objective: Dictionary = get_current_objective()
	if not objective.is_empty():
		objective_changed.emit(String(objective.get("text", "")))


func complete_objective(id: String) -> void:
	# Only the current objective completes (T9). Out-of-order calls are
	# ignored with a warning: earlier code jumped the index and silently
	# skipped intermediate objectives, losing their flags. Callers that
	# need the optional bonus use complete_optional_objective() instead.
	if _current_id.is_empty():
		push_warning("MissionManager: complete_objective with no active mission: " + id)
		return
	var current: Dictionary = get_current_objective()
	if current.is_empty():
		push_warning("MissionManager: complete_objective with no current objective: " + id)
		return
	if String(current.get("id", "")) != id:
		push_warning("MissionManager: ignoring out-of-order objective '" + id + "' (current is '" + String(current.get("id", "")) + "')")
		return
	_mark_current_complete()
	advance_objective()


func complete_optional_objective(id: String) -> bool:
	# Optional bonus path (S12): an optional objective of the current
	# mission can be completed for its bonus even though it is not the
	# current objective (optional steps are skipped on advance, never
	# gates). Returns false if the id is not an uncompleted optional
	# objective of the current mission.
	if _current_id.is_empty():
		return false
	var mission: Dictionary = get_mission(_current_id)
	for entry in (mission.get("objectives", []) as Array):
		if entry is Dictionary and String(entry.get("id", "")) == id and bool(entry.get("optional", false)):
			if _completed_ids.has(id) or _skipped_ids.has(id):
				return false
			_completed_ids.append(id)
			_set_flag("mission_" + _current_id + "_objective_" + id + "_optional_done", true)
			var bonus: int = int(entry.get("bonus_credits", 0))
			if bonus != 0:
				_add_credits(bonus)
			return true
	return false


func is_objective_skipped(id: String) -> bool:
	return _skipped_ids.has(id)


func _mark_current_complete() -> void:
	var current: Dictionary = get_current_objective()
	if current.is_empty():
		return
	var objective_id: String = String(current.get("id", ""))
	if not _completed_ids.has(objective_id):
		_completed_ids.append(objective_id)
	_set_flag("mission_" + _current_id + "_objective_" + str(_objective_index), true)


func advance_objective() -> void:
	if _current_id.is_empty():
		return
	_objective_index += 1
	var mission: Dictionary = get_mission(_current_id)
	var objectives: Array = mission.get("objectives", [])
	# Optional objectives (S12) are skipped, not gates: when the next
	# objectives are all optional, they are marked skipped and the
	# mission completes on its required steps. The bonus path stays
	# open through complete_optional_objective() while the mission is
	# still current; after completion the skip is recorded in flags.
	while _objective_index < objectives.size():
		var entry: Variant = objectives[_objective_index]
		if entry is Dictionary and bool(entry.get("optional", false)):
			var oid: String = String(entry.get("id", ""))
			if not _skipped_ids.has(oid):
				_skipped_ids.append(oid)
			_set_flag("mission_" + _current_id + "_objective_" + oid + "_skipped", true)
			_objective_index += 1
			continue
		break
	if _objective_index >= objectives.size():
		complete_mission()
		return
	var objective: Dictionary = get_current_objective()
	objective_changed.emit(String(objective.get("text", "")))


func complete_mission() -> void:
	if _current_id.is_empty():
		return
	var mission: Dictionary = get_mission(_current_id)
	var rewards: Dictionary = mission.get("rewards", {})
	# No double pay (G15): if the flag already says completed, clear the
	# current mission without paying again.
	var already_completed: bool = bool(_get_flag("mission_" + _current_id + "_completed", false))
	var credits: int = 0
	if not already_completed:
		credits = int(rewards.get("credits", 0))
	# Science Module upgrade (Doc 11.5): experiment missions pay a bonus.
	if _current_id == "science_experiment" and _get_flag("upgrade_science_module", false) == true:
		credits += 25
	# Fragile cargo (Doc 09.3): delivering the payload case damaged
	# reduces the delivery reward.
	if _current_id == "payload_delivery" and _get_flag("damaged_payload_case", false) == true:
		credits = maxi(0, credits - 30)
	# Cargo prep (Doc 12.6): a prepped delivery pays a small bonus.
	if (_current_id == "payload_delivery" or _current_id == "cargo_delivery") and _get_flag("cargo_prepped", false) == true:
		credits += 10
		_set_flag("cargo_prepped", false)
	if credits != 0:
		_add_credits(credits)
	if not already_completed:
		var reputation: Variant = rewards.get("reputation", {})
		if reputation is Dictionary:
			for faction: Variant in reputation.keys():
				_add_reputation(String(faction), int(reputation[faction]))
		var unlocks: Variant = rewards.get("unlocks", [])
		if unlocks is Array:
			for unlock: Variant in unlocks:
				var unlock_id: String = String(unlock)
				if not _local_unlocks.has(unlock_id):
					_local_unlocks.append(unlock_id)
				_set_flag("unlock_" + unlock_id, true)
	_set_flag("mission_" + _current_id + "_completed", true)
	var finished_id: String = _current_id
	_current_id = ""
	_objective_index = 0
	_completed_ids.clear()
	_skipped_ids.clear()
	mission_completed.emit(finished_id, rewards)


func fail_mission(reason: String) -> void:
	# Wired failure (T17): emits mission_failed and records the failure
	# flag, but keeps the current mission so restart_at_checkpoint() can
	# recover it. The integrator (main) listens and runs the recovery
	# flow (O2 depletion -> return inside -> restart at checkpoint).
	if _current_id.is_empty():
		return
	_set_flag("mission_" + _current_id + "_failed", true)
	_set_flag("mission_" + _current_id + "_fail_reason", reason)
	mission_failed.emit(_current_id, reason)


func restart_at_checkpoint() -> bool:
	if _current_id.is_empty():
		push_warning("MissionManager: restart_at_checkpoint with no active mission")
		return false
	var mission: Dictionary = get_mission(_current_id)
	var objectives: Array = mission.get("objectives", [])
	var target: int = 0
	var limit: int = mini(_objective_index, objectives.size() - 1)
	for i: int in range(limit + 1):
		var entry: Variant = objectives[i]
		if entry is Dictionary and bool(entry.get("checkpoint", false)):
			target = i
	_objective_index = target
	# Drop completed ids at/after the checkpoint so they can be re-earned.
	var kept: Array = []
	for i: int in range(target):
		var entry: Variant = objectives[i]
		if entry is Dictionary:
			var oid: String = String(entry.get("id", ""))
			if _completed_ids.has(oid):
				kept.append(oid)
	_completed_ids = kept
	# Skipped optional ids at/after the checkpoint become available again.
	var kept_skipped: Array = []
	for i: int in range(target):
		var entry2: Variant = objectives[i]
		if entry2 is Dictionary and _skipped_ids.has(String(entry2.get("id", ""))):
			kept_skipped.append(String(entry2.get("id", "")))
	_skipped_ids = kept_skipped
	for i: int in range(target, objectives.size()):
		_set_flag("mission_" + _current_id + "_objective_" + str(i), false)
	_set_flag("mission_" + _current_id + "_restarted", true)
	# Fail-forward respawn: ask the spawner (Module B) if one is present.
	# Guarded by is_inside_tree(): during early startup / standalone
	# _initialize the scene tree is not active yet and group queries
	# would error, so the flag below is the fallback in that case.
	if is_inside_tree() and get_tree() != null:
		for spawner: Node in get_tree().get_nodes_in_group("object_spawner"):
			if spawner.has_method("respawn_mission_objects"):
				spawner.respawn_mission_objects(_current_id)
	# Also flag mission-critical objects for recovery; the integrator's
	# spawner / Object Registry reads this flag on respawn.
	_set_flag("mission_" + _current_id + "_needs_respawn", true)
	var objective: Dictionary = get_current_objective()
	if not objective.is_empty():
		objective_changed.emit(String(objective.get("text", "")))
	return true


func is_mission_completed(id: String) -> bool:
	return bool(_get_flag("mission_" + id + "_completed", false))


func get_progress() -> Dictionary:
	return {
		"current_mission": _current_id,
		"objective_index": _objective_index,
		"completed_ids": _completed_ids.duplicate(),
		"current_objective": get_current_objective(),
	}
