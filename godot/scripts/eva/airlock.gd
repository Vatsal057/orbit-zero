# Airlock (Module C) — airlock pressure cycle with hatch lock.
# States: pressurised -> depressurising -> vacuum -> repressurising ->
# pressurised. Timers are fixed and short for gameplay. The hatch can
# only be opened in vacuum; hatch_locked is true in every other state.
# Module D / the player reads is_safe_to_open() and hatch_locked.
extends Node3D

signal cycle_state_changed(state: String)
signal cycle_complete(state: String)

const DEPRESSURISE_S: float = 3.0
const REPRESSURISE_S: float = 3.0

var state: String = "pressurised"
var hatch_locked: bool = true
var _timer: float = 0.0


func _ready() -> void:
	add_to_group("airlock")


func get_session_state() -> Dictionary:
	# M6: airlock cycle state for the save file.
	return {"state": state, "hatch_locked": hatch_locked}


func restore_session_state(data: Dictionary) -> void:
	# M6: stable states restore exactly. A mid-cycle state
	# (depressurising/repressurising) restarts its full cycle
	# rather than jumping to the end: the cycle is short, and
	# skipping it could open a hatch into vacuum.
	if data.is_empty():
		return
	var saved: String = String(data.get("state", state))
	if saved == "pressurised" or saved == "vacuum":
		state = saved
		_timer = 0.0
	elif saved == "depressurising":
		state = saved
		_timer = DEPRESSURISE_S
	elif saved == "repressurising":
		state = saved
		_timer = REPRESSURISE_S
	else:
		return
	hatch_locked = bool(data.get("hatch_locked", true))
	if state == "vacuum" and not hatch_locked:
		hatch_locked = false


func _process(delta: float) -> void:
	if state == "depressurising" or state == "repressurising":
		_timer -= delta
		if _timer <= 0.0:
			if state == "depressurising":
				state = "vacuum"
			else:
				state = "pressurised"
			cycle_state_changed.emit(state)
			cycle_complete.emit(state)


func start_depressurise() -> bool:
	if state != "pressurised":
		return false
	state = "depressurising"
	hatch_locked = true
	_timer = DEPRESSURISE_S
	cycle_state_changed.emit(state)
	return true


func start_repressurise() -> bool:
	if state != "vacuum":
		return false
	state = "repressurising"
	hatch_locked = true
	_timer = REPRESSURISE_S
	cycle_state_changed.emit(state)
	return true


func is_safe_to_open() -> bool:
	return state == "vacuum"


func open_hatch() -> bool:
	if not is_safe_to_open():
		return false
	hatch_locked = false
	return true


func close_hatch() -> void:
	hatch_locked = true


func get_state() -> String:
	return state
