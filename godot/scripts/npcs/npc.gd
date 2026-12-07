# NPC (Module C) — one crew member, loaded from res://data/npcs.json.
# Dialogue UI is Module D's: talk() returns a Dictionary and emits
# talked_to(npc_id); D displays it. Schedule is a simple timer state
# machine: work / break / radio states cycle on durations from the data.
# If marker nodes in group "npc_marker" carry metadata npc_id == this NPC,
# the NPC walks (lerps) between them; otherwise it idles with a small
# bob and slow turn so it never looks frozen. Greeting variants react to
# GameState reputation (station + per-NPC), with a local fallback of 0
# when GameState is absent.
extends CharacterBody3D

signal talked_to(npc_id: String)
signal schedule_changed(npc_id: String, state: String, place: String)

const NPCS_PATH: String = "res://data/npcs.json"

@export var npc_id: String = "reyes"

var _data: Dictionary = {}
var _schedule: Array = []
var _schedule_index: int = 0
var _schedule_timer: float = 0.0
var _markers: Array = []
var _target_position: Vector3 = Vector3.ZERO
var _has_target: bool = false
var _base_y: float = 0.0
var _idle_time: float = 0.0
var _last_react_unix: float = -100000.0
var _nameplate: Label3D = null
var _rig: Node = null
var _talking: bool = false
var _greeted: bool = false
var _wave_timer: float = 0.0
var _react_timer: float = 0.0
var _photo_staged: bool = false


func _ready() -> void:
	add_to_group("npc")
	collision_layer = 16
	collision_mask = 1
	_base_y = global_position.y
	_nameplate = get_node_or_null("Nameplate") as Label3D
	if _nameplate != null:
		# Cycle 3 (V7): smaller plates (0.0022), staggered heights so
		# a row of crew never stacks labels, short names only.
		_nameplate.pixel_size = 0.0022
		_nameplate.font_size = 40
		_nameplate.position.y = 2.12 + float(abs(npc_id.hash()) % 3) * 0.14
	_load_data()
	_collect_markers()
	_setup_rig()
	_apply_schedule_pose()


func _load_data() -> void:
	_data = {}
	if not FileAccess.file_exists(NPCS_PATH):
		push_warning("NPC: npcs file missing: " + NPCS_PATH)
		return
	var file: FileAccess = FileAccess.open(NPCS_PATH, FileAccess.READ)
	if file == null:
		push_warning("NPC: could not open " + NPCS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var items: Array = []
	if parsed is Dictionary:
		items = parsed.get("npcs", [])
	elif parsed is Array:
		items = parsed
	for entry: Variant in items:
		if entry is Dictionary and String(entry.get("id", "")) == npc_id:
			_data = entry
			break
	if _data.is_empty():
		push_warning("NPC: no entry for npc_id: " + npc_id)
		return
	_schedule = _data.get("schedule", [])
	if _nameplate != null:
		# Cycle 3 (V7): short name only, the last word of the full
		# name ("Commander Reyes" -> "Reyes"), so plates stay short
		# and never overlap at deck viewpoints.
		var full_name: String = String(_data.get("name", npc_id))
		var parts: PackedStringArray = full_name.split(" ", false)
		_nameplate.text = parts[parts.size() - 1] if parts.size() > 0 else full_name


func _setup_rig() -> void:
	_rig = get_node_or_null("SuitRig")
	if _rig == null:
		return
	var accent: Color = Color(0.85, 0.45, 0.15)
	var accent_text: String = String(_data.get("accent", ""))
	if not accent_text.is_empty() and Color.html_is_valid(accent_text):
		accent = Color.html(accent_text)
	if _rig.has_method("set_accent"):
		_rig.call("set_accent", accent)
	var patch: String = String(_data.get("patch", ""))
	if patch.is_empty():
		patch = String(_data.get("name", npc_id)).left(3).to_upper()
	if _rig.has_method("set_patch"):
		_rig.call("set_patch", patch)


func get_display_name() -> String:
	return String(_data.get("name", npc_id))


func get_accent() -> Color:
	if _rig != null and _rig.get("accent_color") != null:
		return _rig.get("accent_color") as Color
	return Color(0.85, 0.45, 0.15)


func suit_rig() -> Node:
	return _rig


func get_current_animation() -> String:
	if _rig != null and _rig.has_method("current_animation"):
		return String(_rig.call("current_animation"))
	return ""


func is_talking() -> bool:
	return _talking


func set_talking(talking: bool) -> void:
	_talking = talking
	if not talking:
		_wave_timer = 0.0


func end_talk() -> void:
	set_talking(false)


func play_react() -> void:
	_react_timer = 0.9
	if _rig != null and _rig.has_method("play_animation"):
		_rig.call("play_animation", "react", true)


func _play_rig_animation(anim_name: String) -> void:
	if _rig != null and _rig.has_method("play_animation"):
		_rig.call("play_animation", anim_name)


func _update_animation(delta: float) -> void:
	if _react_timer > 0.0:
		_react_timer -= delta
		_play_rig_animation("react")
		return
	if _wave_timer > 0.0:
		_wave_timer -= delta
		_play_rig_animation("wave")
		return
	if _talking:
		_face_player(delta)
		_play_rig_animation("talk")
		return
	if _has_target and global_position.distance_to(_target_position) > 0.05:
		_play_rig_animation("glide")
		return
	_play_rig_animation("idle_float")


func _face_player(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var to_player: Vector3 = cam.global_position - global_position
	if Vector2(to_player.x, to_player.z).length() < 0.05:
		return
	var want_yaw: float = atan2(-to_player.x, -to_player.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, minf(delta * 4.0, 1.0))


func _collect_markers() -> void:
	_markers.clear()
	if get_tree() == null:
		return
	for node: Node in get_tree().get_nodes_in_group("npc_marker"):
		if node is Node3D:
			var marker_npc: String = ""
			if node.has_meta("npc_id"):
				marker_npc = String(node.get_meta("npc_id"))
			if marker_npc == npc_id or node.name.contains(npc_id):
				_markers.append(node)


func get_session_state() -> Dictionary:
	# M6: crew position/schedule for the save file. Trust itself
	# lives in GameState flags and is saved with them; this is
	# only where the crew member was standing and where they
	# were headed on their schedule.
	var pos: Vector3 = global_position
	return {
		"npc_id": npc_id,
		"position": [pos.x, pos.y, pos.z],
		"rotation_y": rotation.y,
		"schedule_index": _schedule_index,
		"schedule_timer": _schedule_timer,
		"greeted": _greeted,
	}


func apply_session_state(data: Dictionary) -> void:
	# M6: put the crew member back where they were saved, on the
	# same schedule step. The glide target is recomputed from
	# the schedule step so they keep walking their route.
	if data.is_empty():
		return
	var pos_arr: Array = data.get("position", [])
	if pos_arr.size() >= 3:
		global_position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
		_base_y = global_position.y
	rotation.y = float(data.get("rotation_y", rotation.y))
	_schedule_index = clampi(int(data.get("schedule_index", _schedule_index)), 0, maxi(0, _schedule.size() - 1)) if not _schedule.is_empty() else 0
	_schedule_timer = float(data.get("schedule_timer", _schedule_timer))
	_greeted = bool(data.get("greeted", _greeted))
	_apply_schedule_pose()


func get_schedule_state() -> String:
	if _schedule.is_empty():
		return "work"
	var entry: Variant = _schedule[_schedule_index % _schedule.size()]
	if entry is Dictionary:
		return String(entry.get("state", "work"))
	return "work"


func get_schedule_place() -> String:
	if _schedule.is_empty():
		return String(_data.get("location", ""))
	var entry: Variant = _schedule[_schedule_index % _schedule.size()]
	if entry is Dictionary:
		return String(entry.get("place", ""))
	return ""


func advance_schedule() -> void:
	if _schedule.is_empty():
		return
	_schedule_index = (_schedule_index + 1) % _schedule.size()
	_schedule_timer = 0.0
	_apply_schedule_pose()
	schedule_changed.emit(npc_id, get_schedule_state(), get_schedule_place())


func get_routine_summary() -> String:
	# M7: one plain line naming where this crew member actually is
	# on their schedule, so dialogue never claims they are
	# somewhere else. The schedule step and the glide target stay
	# in step: see _apply_schedule_pose.
	var display: String = npc_id
	if _data.has("name"):
		display = String(_data.get("name", npc_id))
	return "%s is at %s (%s)." % [display, get_schedule_place(), get_schedule_state()]


func is_on_break() -> bool:
	return get_schedule_state() == "break"


func is_on_radio() -> bool:
	return get_schedule_state() == "radio"


func _apply_schedule_pose() -> void:
	# M7: each NPC has two deck markers and a four-step schedule.
	# The step cycles the markers (step % 2), so the crew member
	# alternates between their primary spot and their secondary
	# corner; the secondary corner serves both the break step and
	# the radio/observation step, at different times. The place
	# named in dialogue is always the current schedule entry, and
	# the glide target is always the marker for that step, so the
	# place the crew member names and the place they stand in
	# stay the same step. Nothing here moves a marker or changes
	# the M2 animation states.
	if not _markers.is_empty():
		var marker: Node3D = _markers[_schedule_index % _markers.size()]
		_target_position = marker.global_position
		_target_position.y = _base_y
		_has_target = true
		# Face the marker's facing (or keep current yaw if marker has none).
		var look: Vector3 = _target_position - global_position
		if Vector2(look.x, look.z).length() > 0.05:
			rotation.y = atan2(-look.x, -look.z)
	else:
		_has_target = false
		# Pose by state: break = slight turn away, radio = face forward, else idle.
		if get_schedule_state() == "break":
			rotation.y += 0.6
		elif get_schedule_state() == "radio":
			rotation.y = 0.0


func _process(delta: float) -> void:
	_idle_time += delta
	if not _photo_staged:
		if not _schedule.is_empty():
			_schedule_timer += delta
			var entry: Variant = _schedule[_schedule_index % _schedule.size()]
			var duration: float = 25.0
			if entry is Dictionary:
				duration = float(entry.get("duration_s", 25.0))
			if _schedule_timer >= duration:
				advance_schedule()
		if _has_target:
			var next: Vector3 = global_position.lerp(_target_position, minf(delta * 1.5, 1.0))
			global_position = next
			if global_position.distance_to(_target_position) < 0.05:
				_has_target = false
	# Limb motion, breathing and head scans now come from the saved
	# AnimationPlayer clips on the suit rig; there is no bob-only idle.
	_update_animation(delta)
	_update_nameplate_visibility()


func _update_nameplate_visibility() -> void:
	# Cycle 3 (V7): plates show only within ~6 m and only when the
	# camera has a clear line of sight to them, so they never float
	# over occluding geometry or stack across the deck.
	if _nameplate == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		_nameplate.visible = true
		return
	var to_plate: Vector3 = _nameplate.global_position - cam.global_position
	var dist: float = to_plate.length()
	if dist > 6.0:
		_nameplate.visible = false
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		cam.global_position, _nameplate.global_position, 1)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		_nameplate.visible = true
		return
	var hit_dist: float = (hit.get("position") as Vector3).distance_to(cam.global_position)
	_nameplate.visible = hit_dist >= dist - 0.35


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameState")

func _trust_value() -> int:
	var total: int = 0
	var gs: Node = _game_state()
	if gs != null:
		var reputation: Variant = gs.get("reputation")
		if reputation is Dictionary:
			total += int(reputation.get("station", 0))
			total += int(reputation.get(npc_id, 0))
		var flags: Variant = gs.get("flags")
		if flags is Dictionary:
			total += int(flags.get("trust_" + npc_id, 0))
	return total


func _set_flag(key: String, value: Variant) -> void:
	var gs: Node = _game_state()
	if gs != null and gs.has_method("set_flag"):
		gs.set_flag(key, value)


func get_trust_thresholds() -> Dictionary:
	return _data.get("trust_thresholds", {})


func trust_effects() -> Dictionary:
	# S13: the access/equipment thresholds have visible effects, read
	# by the integrator (restricted-area access for Reyes, tool-kit
	# effect for Park). Returns the booleans; the integrator applies
	# them. Trust here matches the greeting formula (station standing
	# plus per-NPC trust).
	var trust: int = _trust_value()
	var thresholds: Dictionary = _data.get("trust_thresholds", {})
	return {
		"trust": trust,
		"access_granted": trust >= int(thresholds.get("access", 999)),
		"equipment_granted": trust >= int(thresholds.get("equipment", 999)),
		"job_offer": trust >= int(thresholds.get("job_offer", 999)),
	}


func _discovery_gate_ok() -> bool:
	# S6: report-presupposing lines are gated on the story state they
	# presuppose. Reyes claims to have read a report: only after the
	# player actually reported to the station (tell_all decision).
	# Haddad keeps a copy of the report: only after Okafor was told.
	# Other crew comment on the signal itself, which only needs a
	# derelict log read (the pending discovery exists).
	var gs: Node = _game_state()
	if gs == null or not gs.has_method("get_flag"):
		return true
	if npc_id == "reyes":
		return bool(gs.call("get_flag", "signal_reported_to_station", false))
	if npc_id == "haddad":
		return bool(gs.call("get_flag", "signal_reported", false))
	return true


func consume_discovery_line() -> String:
	# S6: a pending discovery reaction is delivered once, on next talk
	# or deck return, without a raw id suffix, and only when its gate
	# passes. Returns "" when nothing is pending or the gate is closed
	# (the pending flag stays set for a later talk).
	var gs: Node = _game_state()
	if gs == null or not gs.has_method("get_flag"):
		return ""
	if not bool(gs.call("get_flag", "discovery_pending_" + npc_id, false)):
		return ""
	if not _discovery_gate_ok():
		return ""
	gs.call("set_flag", "discovery_pending_" + npc_id, false)
	var dialogue: Dictionary = _data.get("dialogue", {})
	return String(dialogue.get("discovery", ""))


func consume_completion_line() -> String:
	# S14: the giver's completion line, delivered on next talk after
	# the mission they gave completes. Returns "" when none is pending.
	var gs: Node = _game_state()
	if gs == null or not gs.has_method("get_flag"):
		return ""
	if not bool(gs.call("get_flag", "completion_pending_" + npc_id, false)):
		return ""
	gs.call("set_flag", "completion_pending_" + npc_id, false)
	var dialogue: Dictionary = _data.get("dialogue", {})
	return String(dialogue.get("completion", ""))


func talk() -> Dictionary:
	_talking = true
	if not _greeted:
		_greeted = true
		_wave_timer = 1.8
		_play_rig_animation("wave")
	else:
		_play_rig_animation("talk")
	var dialogue: Dictionary = _data.get("dialogue", {})
	var trust: int = _trust_value()
	var thresholds: Dictionary = _data.get("trust_thresholds", {})
	var job_threshold: int = int(thresholds.get("job_offer", 20))
	var greeting: String = String(dialogue.get("greeting", "Hello."))
	if trust >= job_threshold and dialogue.has("greeting_high_trust"):
		greeting = String(dialogue.get("greeting_high_trust"))
	var gs2: Node = _game_state()
	# M7: the greeting names the crew member's actual routine step,
	# so what they say about where they are matches where the
	# player finds them. Break and radio steps say so plainly;
	# work steps name the schedule place.
	var routine_state: String = get_schedule_state()
	var routine_place: String = get_schedule_place()
	if routine_state == "break":
		greeting += " I am on a break at %s, but I have a minute." % routine_place
	elif routine_state == "radio":
		greeting += " I was just on the radio check at %s." % routine_place
	elif not routine_place.is_empty():
		greeting += " You will find me at %s." % routine_place
	# M7 mission-linked lines: Park names the open module fault
	# while it is open; Novak wishes the player well while a route
	# is set. Both stay silent once the state has passed.
	if npc_id == "park" and gs2 != null and gs2.has_method("get_flag"):
		if bool(gs2.call("get_flag", "failed_module_active", false)) and not bool(gs2.call("get_flag", "kestrel2_unit_replaced", false)):
			greeting += " That KESTREL-2 unit still needs attention."
	if npc_id == "novak" and gs2 != null and gs2.has_method("get_flag"):
		if bool(gs2.call("get_flag", "travelling", false)):
			greeting += " Fly safe out there."
	# NPC favour event (G14): the favour-asking NPC raises it on next
	# talk, in their own greeting, instead of a flag-only effect.
	var favour_pending: bool = false
	if gs2 != null and gs2.has_method("get_flag"):
		favour_pending = bool(gs2.call("get_flag", "npc_favour_active", false)) and String(gs2.call("get_flag", "npc_favour_npc", "")) == npc_id
	if favour_pending:
		greeting += " Could you do me a small favour when you have a moment?"
	var result: Dictionary = {
		"npc_id": npc_id,
		"name": String(_data.get("name", npc_id)),
		"role": String(_data.get("role", "")),
		"greeting": greeting,
		"job_offer": String(dialogue.get("job_offer", "")),
		"help": String(dialogue.get("help", "")),
		"completion": String(dialogue.get("completion", "")),
		"discovery": String(dialogue.get("discovery", "")),
		"completion_line": consume_completion_line(),
		"discovery_line": consume_discovery_line(),
		"favour_pending": favour_pending,
		"schedule_state": get_schedule_state(),
		"schedule_place": get_schedule_place(),
		"trust": trust,
		"dialogue_only": bool(_data.get("dialogue_only", false)),
	}
	_set_flag("talked_" + npc_id, true)
	talked_to.emit(npc_id)
	return result


func react_to(kind: String) -> String:
	# Reactivity (Doc 07.6): one line per trigger, rate-limited so the
	# crew does not repeat themselves every frame. Returns the line.
	var now: float = Time.get_unix_time_from_system()
	if now - _last_react_unix < 10.0:
		return ""
	_last_react_unix = now
	if kind == "mishandling" or kind == "restricted":
		play_react()
	var dialogue: Dictionary = _data.get("dialogue", {})
	match kind:
		# M7 event-aware reactions: the engineer answers a power
		# fault, the pilot answers a debris/traffic warning, in
		# their own words, instead of a generic line.
		"power_issue":
			if npc_id == "park":
				return "Power bus tripped. I will reset it when the deck clears. Keep clear of the panel."
			return "Lights are dim on one bus. Park has the reset."
		"debris":
			if npc_id == "novak":
				return "Debris warning is up. Traffic is holding and nobody is moving fast until tracking clears the lane."
			return "Debris warning. Hold position until it passes."
		"fault":
			if npc_id == "park":
				return "That KESTREL-2 module is the fault. It will not fix itself."
			return "The worksite module is still faulted. Park is on it."
		"restricted":
			return "This area is off limits. Please step back."
		"mishandling":
			return "Careful with that. Things break out here."
		"help":
			return String(dialogue.get("help", "Happy to help."))
		"completion":
			return String(dialogue.get("completion", "Good work."))
		"discovery":
			return String(dialogue.get("discovery", "Interesting. Tell me more."))
		"late":
			return "You took your time getting back. Everything all right?"
	return ""
