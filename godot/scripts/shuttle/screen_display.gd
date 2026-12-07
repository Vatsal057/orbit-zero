extends Node3D
## Live screen display (Module A). Attach to a screen Node3D in
## scenes/shuttle_interior.tscn that has a child Label3D named
## "Label3D" in front of the screen mesh. Updates the label text
## every 0.5 s: clock, shuttle system states and nav data. When the
## GameState autoload is absent (standalone test) it uses default
## system states (all ON) and still updates the clock/nav lines, so
## the text is demonstrably live, not static.
##
## screen_kind: "nav" (flight deck: orbit + velocity), "systems"
## (shuttle systems + clock), "comms" (radio / messages), or "roster"
## (M4 middeck crew roster board: crew names plus the clock).

@export var screen_kind: String = "nav"

var _label: Label3D = null
var _timer: float = 0.0


func _ready() -> void:
	_label = get_node_or_null("Label3D") as Label3D
	if _label != null:
		# Integration fix: long unbroken lines spilled across neighbouring
		# screens. Wrap at ~0.6 m so each screen keeps its own text, and
		# shrink so 3 lines fit the screen height.
		if screen_kind == "roster":
			# M4 roster board: smaller text so the header, six crew
			# lines and the clock all fit its 0.48 m face.
			_label.width = 300.0
			_label.pixel_size = 0.0013
			_label.font_size = 30
		else:
			_label.width = 170.0
			_label.pixel_size = 0.0020
			_label.font_size = 38
		# Centre the text block on the screen mesh: the default top
		# alignment put the third line below the screen face.
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_update_text()


func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 0.5:
		_timer = 0.0
		_update_text()


func _systems() -> Dictionary:
	var gs := _game_state()
	var defaults := {"lights": true, "power": true, "comms": true, "life_support": true}
	if gs != null and gs.has_method("get_system"):
		for key in defaults.keys():
			defaults[key] = bool(gs.get_system(key))
	return defaults


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().root.get_node_or_null("GameState")


func _clock_text() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%02d:%02d:%02d UTC" % [int(dt["hour"]), int(dt["minute"]), int(dt["second"])]


func _player() -> Node3D:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("player") as Node3D


func _update_text() -> void:
	if _label == null:
		return
	var sys := _systems()
	var clock := _clock_text()
	match screen_kind:
		"roster":
			# M4: crew roster. Names are the fictional crew from
			# data/npcs.json; roles match their entries there.
			_label.text = "CREW ROSTER\nREYES - CMD\nOKAFOR - SCI\nPARK - ENG\nNOVAK - PILOT\nHADDAD - LOG\nCHEN - NEW\n%s" % clock
		"systems":
			# U19: all four systems, plus the clock.
			_label.text = "SYSTEMS\nPWR %s  LGT %s\nCOMMS %s  LIFE %s\n%s" % [
				"ON" if sys["power"] else "OFF",
				"ON" if sys["lights"] else "OFF",
				"ON" if sys["comms"] else "OFF",
				"ON" if sys["life_support"] else "OFF",
				clock,
			]
		"comms":
			# U19: COMMS reflects the comms system state, not a
			# fixed "SIGNAL STRONG".
			var signal_text: String = "SIGNAL STRONG" if sys["comms"] else "COMMS OFF"
			_label.text = "COMMS\nMISSION CONTROL\n%s" % signal_text
		_:
			# U19: real motion and position from the player body,
			# not a sine-wave altitude/velocity. When no player
			# is present (standalone test) the figures read zero
			# rather than fake orbit numbers.
			var speed: float = 0.0
			var pos: Vector3 = Vector3.ZERO
			var player: Node3D = _player()
			if player != null:
				pos = player.global_position
				if player is CharacterBody3D:
					speed = (player as CharacterBody3D).velocity.length()
				elif player is RigidBody3D:
					speed = (player as RigidBody3D).linear_velocity.length()
			var earth_centre: Vector3 = Vector3(0, -6371000, 0)
			var dist: float = pos.distance_to(earth_centre) / 1000.0
			_label.text = "NAV\nSPD %.1f M/S\nPOS (%.0f, %.0f, %.0f) M\nALT %.0f KM" % [
				speed, pos.x, pos.y, pos.z, dist - 6371.0,
			]
