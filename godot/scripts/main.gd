extends Node3D
## ORBIT ZERO — integration (main scene).
## Instances every module, wires signals, owns game-state flow:
## title -> play -> tablet/dialogue/board/pause, mission-objective
## tracking, interact dispatch (switches / NPCs / board / EVA hatch /
## satellite module), docking evaluation, EVA transit, photo capture,
## dynamic events, and save registration for secured/stored objects.
## Multiplayer is excluded (see README). No NASA affiliation anywhere;
## all craft/crew names are fictional.

const InputSetupScript: GDScript = preload("res://scripts/core/input_setup.gd")
const ShuttleScene: PackedScene = preload("res://scenes/shuttle_interior.tscn")
const EarthScene: PackedScene = preload("res://scenes/earth.tscn")
const PlayerScene: PackedScene = preload("res://scenes/player.tscn")
const SpawnerScript: GDScript = preload("res://scripts/physics/object_spawner.gd")
const WorldManagerScript: GDScript = preload("res://scripts/world/world_manager.gd")
const DockingScript: GDScript = preload("res://scripts/world/docking.gd")
const EvaScript: GDScript = preload("res://scripts/eva/eva_controller.gd")
const AirlockScript: GDScript = preload("res://scripts/eva/airlock.gd")
const TravelConsoleScript: GDScript = preload("res://scripts/world/travel_console.gd")
const UIManagerScript: GDScript = preload("res://scripts/ui/ui_manager.gd")
const PhotoCaptureScript: GDScript = preload("res://scripts/ui/photo_capture.gd")
const NpcScene: PackedScene = preload("res://scenes/npc/npc.tscn")
const SuitRigScene: PackedScene = preload("res://scenes/npc/suit_rig.tscn")
const ArmScene: PackedScene = preload("res://scenes/robotic_arm.tscn")
const ArtDetailScript: GDScript = preload("res://scripts/world/art_detail.gd")
const PassageScript: GDScript = preload("res://scripts/world/station_passage.gd")
const DynamicWorldScript: GDScript = preload("res://scripts/world/dynamic_world.gd")

const SPAWN_POS: Vector3 = Vector3(0.0, 0.2, -0.5)
const AIRLOCK_POS: Vector3 = Vector3(3.0, 0.0, 1.0)
const EVA_EXIT_POS: Vector3 = Vector3(5.4, 0.0, 1.0)
const EARTH_POS: Vector3 = Vector3(0.0, 14.0, -160.0)

enum GameMode { TITLE, PLAYING, PAUSED, TABLET, DIALOGUE, BOARD }

var _mode: int = GameMode.TITLE
var _player: CharacterBody3D = null
var _grab_system: Node = null
var _ray: RayCast3D = null
var _ui: CanvasLayer = null
var _hud: Control = null
var _world: Node = null
var _docking: Node = null
var _eva: Node3D = null
var _airlock: Node3D = null
var _tether_anchor: Node3D = null
var _photo: Node = null
var _spawner: Node = null

var _look_total: float = 0.0
var _last_yaw_pitch: Vector2 = Vector2.ZERO
var _pushed_off_done: bool = false
var _stop_timer: float = 0.0
var _event_timer: float = 90.0
var _pending_mission: String = ""
var _pending_timer: float = 0.0
var _nav_target: String = ""
var _nav_target_pos: Vector3 = Vector3.ZERO
var _docked: Dictionary = {}
var _dialogue_npc: Node = null
var _dialogue_data: Dictionary = {}
var _inspected_kestrel: bool = false
var _prompt_timer: float = 0.0
var _started: bool = false
var _hoop_prev_side: Dictionary = {}
var _restricted_warned_unix: float = -100000.0
var _arm: Node3D = null
var _ext_cameras: Array = []
var _camera_index: int = 0
var _transit_active: bool = false
var _transit_t: float = 0.0
var _transit_from: Vector3 = Vector3.ZERO
var _transit_to: Vector3 = Vector3.ZERO
var _external_suit: Node = null
var _eva_worker: Node = null
var _dynamic_world: Node = null
var _on_station: bool = false
var _pre_transit_pos: Vector3 = Vector3.ZERO
var _passage: Node = null
var _was_in_passage: bool = false
var _station_visited: bool = false
var _route_cost: float = 0.0
var _arm_active: bool = false
var _arm_aim_timer: float = 0.0
var _sunrise_t: float = 0.0
var _sunrise_active: bool = false
var _sunrise_was_active: bool = false
var _docked_latched: Dictionary = {}
var _tether_taut_warned: bool = false
var _o2_fail_pending: bool = false
var _settings_from_pause: bool = false
var _low_fuel_warned: bool = false
var _pause_edge_suppressed: bool = false
var _drifted_once: bool = false
var _touched_handrail: bool = false
var _current_objective_id: String = ""
var _announced_chapters: Array = []
var _pending_announced: bool = false
var _complication_pod: Node3D = null


func _ready() -> void:
	add_to_group("orbit_zero_main")
	InputSetupScript.ensure_actions()
	var shuttle: Node3D = ShuttleScene.instantiate()
	add_child(shuttle)
	var earth: Node3D = EarthScene.instantiate()
	# Integration fix: the shader default sun_direction (-Z) lights the
	# far side of Earth, so the window showed a black disc. Sun must sit
	# behind/above the shuttle (+Z) so the face toward the window is lit.
	earth.set("sun_direction", Vector3(0.25, 0.35, 1.0))
	earth.position = EARTH_POS
	add_child(earth)
	_world = WorldManagerScript.new()
	_world.name = "WorldManager"
	add_child(_world)
	for location_id in ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]:
		_world.load_location(location_id)
	# M1 art detail: visual-only layered geometry/materials, applied
	# after every location is loaded, before NPCs are spawned.
	ArtDetailScript.apply(self)
	# M5: modelled transfer tunnel at the station (mouth hatch,
	# bore, deck door). Built after art detail so the M1 hatch
	# wheel exists to be reparented onto the deck door.
	var station_node: Node = _world.get_loaded_location("meridian_station")
	if station_node is Node3D:
		_passage = PassageScript.build(station_node as Node3D)
	_spawn_npcs()
	_spawner = SpawnerScript.new()
	_spawner.name = "ObjectSpawner"
	_spawner.add_to_group("object_spawner")
	add_child(_spawner)
	_spawner.spawn_all(self)
	_player = PlayerScene.instantiate()
	_player.name = "Player"
	add_child(_player)
	_player.global_position = SPAWN_POS
	_player.velocity = Vector3.ZERO
	_spawn_external_suit()
	_spawn_eva_worker()
	# M7: traffic, maintenance activity, event world effects, and
	# comms chatter. Built after every location is loaded, so its
	# worksite/debris/station anchors exist when it builds.
	_dynamic_world = DynamicWorldScript.new()
	_dynamic_world.name = "DynamicWorld"
	add_child(_dynamic_world)
	_grab_system = _player.get_node_or_null("GrabSystem")
	_ray = _player.get_node_or_null("Camera3D/InteractionRay") as RayCast3D
	_docking = DockingScript.new()
	_docking.name = "Docking"
	add_child(_docking)
	_eva = EvaScript.new()
	_eva.name = "EVAController"
	add_child(_eva)
	_airlock = AirlockScript.new()
	_airlock.name = "Airlock"
	_airlock.position = AIRLOCK_POS
	add_child(_airlock)
	_tether_anchor = Node3D.new()
	_tether_anchor.name = "TetherAnchor"
	_tether_anchor.position = Vector3(4.3, 0.0, 1.0)
	add_child(_tether_anchor)
	var console_area: Area3D = TravelConsoleScript.new()
	console_area.name = "TravelConsole"
	console_area.position = Vector3(0.0, 1.2, -3.7)
	var console_shape: CollisionShape3D = CollisionShape3D.new()
	var console_box: BoxShape3D = BoxShape3D.new()
	console_box.size = Vector3(1.4, 0.8, 0.3)
	console_shape.shape = console_box
	console_area.add_child(console_shape)
	add_child(console_area)
	console_area.travel_requested.connect(_on_travel_requested)
	_photo = PhotoCaptureScript.new()
	_photo.name = "PhotoCapture"
	add_child(_photo)
	_arm = ArmScene.instantiate()
	_arm.name = "RoboticArm"
	# Cycle 2 V13: the arm base sits on the bay floor and the arm
	# scene holds the folded parked pose, so the arm no longer
	# rises as a tower through the bay ceiling.
	_arm.position = Vector3(0.9, -3.18, 0.9)
	add_child(_arm)
	_setup_external_cameras()
	_ui = UIManagerScript.new()
	_ui.name = "UIManager"
	add_child(_ui)
	_connect_signals()
	_set_player_active(false)
	_ui.show_title()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("start_ambience"):
		audio.call("start_ambience", "interior")
	_update_hud_objective()
	_maybe_run_session_verify_hook()


func _spawn_npcs() -> void:
	var station: Node = _world.get_loaded_location("meridian_station")
	if station == null:
		return
	# One crew member per npc_id: later markers with the same id are
	# schedule waypoints for that same NPC (glide targets), not new crew.
	var spawned: Dictionary = {}
	for marker in station.get_children():
		if not (marker is Node3D):
			continue
		if not marker.is_in_group("npc_marker"):
			continue
		if not marker.has_meta("npc_id"):
			continue
		var npc_id: String = String(marker.get_meta("npc_id"))
		if spawned.has(npc_id):
			continue
		spawned[npc_id] = true
		var npc: Node = NpcScene.instantiate()
		npc.set("npc_id", npc_id)
		station.add_child(npc)
		npc.global_position = marker.global_position


func _spawn_external_suit() -> void:
	# Full suited figure at the player position, on visual layer 3
	# only: the first-person camera excludes layer 3, external
	# cameras include it, so EVA/nose/station/arm views show a suit
	# instead of an invisible camera.
	_external_suit = SuitRigScene.instantiate()
	_external_suit.name = "ExternalSuit"
	_external_suit.set("mesh_layer", 4)
	_external_suit.set("accent_color", _suit_accent_color())
	_external_suit.set("patch_text", "OZ")
	_player.add_child(_external_suit)
	_external_suit.position = Vector3(0.0, -0.85, 0.0)


func _spawn_eva_worker() -> void:
	# One suited crew figure working at the satellite worksite, so EVA
	# is not empty. Not an NPC: no dialogue, no mission, not counted
	# in the station crew. The rig's idle_float clip is its motion.
	var worksite: Node = _world.get_loaded_location("satellite_worksite")
	if worksite == null:
		return
	_eva_worker = SuitRigScene.instantiate()
	_eva_worker.name = "EVAWorker"
	_eva_worker.set("accent_color", Color(0.18, 0.70, 0.64))
	_eva_worker.set("patch_text", "EVA")
	# Mocap reach/inspect loop when the baked library exists; the rig
	# falls back to idle_float if reach_inspect is absent.
	_eva_worker.set("start_animation", "reach_inspect")
	worksite.add_child(_eva_worker)
	# Cycle 2 V14: the worker stands ON the footholds (rings at
	# x 1.7, y 0.3 on the bus +x face), feet clear of the solar
	# panel below, facing the KESTREL-2 unit. The tether is a
	# thick emissive line in worksite space from the suit's
	# backpack to the hardpoint ring on the bus face (scene node
	# TetherHardpoint at 1.04, 0.9, 1.15), not a thin stub that
	# ends in mid-air over the panel.
	_eva_worker.position = Vector3(1.7, 0.3, 0.55)
	_eva_worker.rotation.y = PI * 0.5
	var tether_start: Vector3 = Vector3(1.95, 1.15, 0.55)
	var tether_end: Vector3 = Vector3(1.04, 0.9, 1.15)
	var tether_dir: Vector3 = tether_end - tether_start
	var tether: MeshInstance3D = MeshInstance3D.new()
	tether.name = "Tether"
	var tether_mesh: CylinderMesh = CylinderMesh.new()
	tether_mesh.top_radius = 0.05
	tether_mesh.bottom_radius = 0.05
	tether_mesh.height = tether_dir.length()
	tether.mesh = tether_mesh
	var tether_mat: StandardMaterial3D = StandardMaterial3D.new()
	tether_mat.albedo_color = Color(1.0, 0.55, 0.15)
	tether_mat.emission_enabled = true
	tether_mat.emission = Color(1.0, 0.55, 0.15)
	tether_mat.emission_energy_multiplier = 0.8
	tether_mat.metallic = 0.1
	tether_mat.roughness = 0.6
	tether.set_surface_override_material(0, tether_mat)
	tether.transform = Transform3D(Basis(Quaternion(Vector3.UP, tether_dir.normalized())), (tether_start + tether_end) * 0.5)
	worksite.add_child(tether)
	var hook: MeshInstance3D = MeshInstance3D.new()
	hook.name = "TetherHook"
	var hook_mesh: SphereMesh = SphereMesh.new()
	hook_mesh.radius = 0.06
	hook_mesh.height = 0.12
	hook.mesh = hook_mesh
	var hook_mat: StandardMaterial3D = StandardMaterial3D.new()
	hook_mat.albedo_color = Color(0.22, 0.23, 0.24)
	hook_mat.metallic = 0.7
	hook_mat.roughness = 0.5
	hook.set_surface_override_material(0, hook_mat)
	hook.position = tether_start
	worksite.add_child(hook)
	var hook_end: MeshInstance3D = MeshInstance3D.new()
	hook_end.name = "TetherHookEnd"
	var hook_end_mesh: SphereMesh = SphereMesh.new()
	hook_end_mesh.radius = 0.06
	hook_end_mesh.height = 0.12
	hook_end.mesh = hook_end_mesh
	hook_end.set_surface_override_material(0, hook_mat)
	hook_end.position = tether_end
	worksite.add_child(hook_end)
	var label: Label3D = Label3D.new()
	label.name = "WorkerLabel"
	label.text = "EVA Crew"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0035
	label.font_size = 48
	label.position = Vector3(0.0, 2.15, 0.0)
	_eva_worker.add_child(label)


func _suit_accent_color() -> Color:
	var game_state: Node = get_node_or_null("/root/GameState")
	var names: Array = ["Grey", "Orange", "Teal"]
	var data: Dictionary = _activities_data()
	if data.has("suit_accents"):
		names = data.get("suit_accents", names)
	var index: int = 0
	if game_state != null:
		index = int(game_state.get("suit_accent"))
	var chosen: String = String(names[index % names.size()])
	match chosen:
		"Orange":
			return Color(0.88, 0.47, 0.19)
		"Teal":
			return Color(0.18, 0.70, 0.64)
	return Color(0.6, 0.62, 0.65)


func _update_external_suit() -> void:
	if _external_suit == null or not _external_suit.has_method("play_animation"):
		return
	var gliding: bool = false
	if _eva != null and bool(_eva.call("is_eva_active")) and _player != null:
		gliding = _player.velocity.length() > 0.5
	_external_suit.call("play_animation", "glide" if gliding else "idle_float")


func _connect_signals() -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null:
		mission_manager.objective_changed.connect(_on_objective_changed)
		mission_manager.mission_completed.connect(_on_mission_completed)
		mission_manager.mission_started.connect(_on_mission_started)
		mission_manager.mission_failed.connect(_on_mission_failed)
	var event_director: Node = get_node_or_null("/root/EventDirector")
	if event_director != null:
		event_director.event_triggered.connect(_on_event_triggered)
	if _dynamic_world != null and _dynamic_world.has_signal("comms_chatter"):
		_dynamic_world.comms_chatter.connect(_on_comms_chatter)
	if _grab_system != null:
		if _grab_system.has_signal("object_grabbed"):
			_grab_system.object_grabbed.connect(_on_object_grabbed)
		if _grab_system.has_signal("object_released"):
			_grab_system.object_released.connect(_on_object_released)
		if _grab_system.has_signal("object_secured"):
			_grab_system.object_secured.connect(_on_object_secured)
		if _grab_system.has_signal("object_stored"):
			_grab_system.object_stored.connect(_on_object_stored)
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_signal("discovery_added"):
		game_state.connect("discovery_added", _on_discovery_added)
	if _player != null and _player.has_signal("pushed_off"):
		_player.pushed_off.connect(_on_pushed_off)
	if _eva != null:
		_eva.eva_started.connect(_on_eva_started)
		_eva.eva_ended.connect(_on_eva_ended)
		_eva.o2_warning.connect(_on_o2_warning)
		_eva.o2_critical.connect(_on_o2_critical)
		_eva.module_replaced.connect(_on_module_replaced)
		if _eva.has_signal("o2_depleted"):
			_eva.o2_depleted.connect(_on_o2_depleted)
		if _eva.has_signal("tether_taut"):
			_eva.tether_taut.connect(_on_tether_taut)
	if _docking != null and _docking.has_signal("docked"):
		_docking.docked.connect(_on_docked)
	if _ui != null:
		_ui.new_game_requested.connect(func() -> void: _start_game(true))
		_ui.continue_requested.connect(func() -> void: _start_game(false))
		_ui.settings_requested.connect(_on_settings_requested)
		_ui.quit_to_title_requested.connect(_quit_to_title)
		_ui.dialogue_choice_selected.connect(_on_dialogue_choice)
		if _ui.has_signal("dialogue_cancelled"):
			_ui.dialogue_cancelled.connect(_on_dialogue_cancelled)
		_ui.mission_accepted.connect(_on_mission_accepted)
	for npc in get_tree().get_nodes_in_group("npc"):
		if npc.has_signal("talked_to"):
			npc.talked_to.connect(_on_npc_talked)


func _reset_session_state() -> void:
	# T8: every session-only var resets here, called by _start_game
	# (both branches, before any Continue restore) and _quit_to_title.
	# GameState/MissionManager campaign state is reset separately.
	_pushed_off_done = false
	_look_total = 0.0
	_last_yaw_pitch = Vector2.ZERO
	_stop_timer = 0.0
	_event_timer = 90.0
	_pending_mission = ""
	_pending_timer = 0.0
	_pending_announced = false
	_nav_target = ""
	_nav_target_pos = Vector3.ZERO
	_route_cost = 0.0
	_docked.clear()
	_docked_latched.clear()
	_dialogue_npc = null
	_dialogue_data = {}
	_inspected_kestrel = false
	_prompt_timer = 0.0
	_hoop_prev_side.clear()
	_restricted_warned_unix = -100000.0
	_camera_index = 0
	_transit_active = false
	_transit_t = 0.0
	_transit_from = Vector3.ZERO
	_transit_to = Vector3.ZERO
	_on_station = false
	_pre_transit_pos = Vector3.ZERO
	_was_in_passage = false
	_station_visited = false
	if _passage != null and _passage.has_method("reset_doors"):
		_passage.call("reset_doors")
	_arm_active = false
	_arm_aim_timer = 0.0
	_sunrise_t = 0.0
	_sunrise_active = false
	_sunrise_was_active = false
	_tether_taut_warned = false
	_o2_fail_pending = false
	_settings_from_pause = false
	_low_fuel_warned = false
	_pause_edge_suppressed = false
	_drifted_once = false
	_touched_handrail = false
	_current_objective_id = ""
	_announced_chapters.clear()
	_complication_pod = null
	if _arm != null and _arm.has_method("set_arm_active"):
		_arm.call("set_arm_active", false)
	if _dynamic_world != null and _dynamic_world.has_method("reset_for_new_game"):
		_dynamic_world.call("reset_for_new_game")
	if _eva != null and bool(_eva.call("is_eva_active")):
		_eva.call("end_eva")


func _restore_route_from_flags() -> void:
	# T5: a saved route (nav target + pending cost + travelling flag)
	# restores on Continue; a travelling flag with no route clears.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null or not game_state.has_method("get_flag"):
		return
	var target_id: String = String(game_state.call("get_flag", "nav_target_id", ""))
	if target_id.is_empty():
		game_state.call("set_flag", "travelling", false)
		_nav_target = ""
		_route_cost = 0.0
		return
	if not _is_known_destination(target_id):
		game_state.call("set_flag", "travelling", false)
		game_state.call("set_flag", "nav_target_id", "")
		_nav_target = ""
		_route_cost = 0.0
		return
	_nav_target = target_id
	_nav_target_pos = _station_live_position(target_id)
	_route_cost = float(game_state.call("get_flag", "nav_cost_pending", 0.0))


func _is_known_destination(location_id: String) -> bool:
	return location_id in ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]


func _start_game(new_game: bool) -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var session_restored: bool = false
	_reset_session_state()
	if new_game:
		if game_state != null and game_state.has_method("reset_to_defaults"):
			game_state.call("reset_to_defaults")
		if mission_manager != null and mission_manager.has_method("reset_progress"):
			mission_manager.call("reset_progress")
		if mission_manager != null:
			mission_manager.call("start_mission", "first_shift", true)
	else:
		var save_system: Node = get_node_or_null("/root/SaveSystem")
		if save_system != null and save_system.has_method("load_game"):
			save_system.call("load_game")
			_apply_saved_object_states()
			session_restored = _apply_saved_session_state()
		_restore_route_from_flags()
		_resume_mission()
	_mode = GameMode.PLAYING
	_started = true
	_set_player_active(true)
	if not session_restored:
		# No session state in the save (pre-M6 save, or no save):
		# the shuttle spawn, exactly as before M6.
		_player.global_position = SPAWN_POS
		_player.velocity = Vector3.ZERO
	_ui.show_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_hud_objective()
	_update_hud_credits()
	_apply_customisation()
	if new_game:
		# S21: the player introduction. Who the player is, first
		# posting aboard Meridian Runner, reporting to Reyes. The
		# First Shift objective line follows via objective_changed.
		_show_subtitle("Mission Control", "You are the new pilot of the Meridian Runner, first posting, reporting to Commander Reyes on Meridian Station.")
		if game_state != null and game_state.has_method("add_message"):
			game_state.call("add_message", "Mission Control", "Welcome aboard the Meridian Runner. You are the new pilot, first posting, reporting to Commander Reyes. First Shift starts on the flight deck.")
	else:
		_show_subtitle("Ship", "Welcome back aboard the Meridian Runner.")


func _apply_saved_object_states() -> void:
	# Restore scanned object transforms/states after a Continue load.
	# Runs once at startup; physics objects also restore secured/stored
	# flags in their own _ready, but only this pass restores positions
	# and (M6) drift velocities. No object is spawned here, so a
	# load can never duplicate one.
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system == null or not save_system.has_method("get_object_states"):
		return
	var states: Dictionary = save_system.call("get_object_states")
	if states.is_empty():
		return
	for node in get_tree().get_nodes_in_group("physics_object"):
		if not (node is RigidBody3D):
			continue
		var oid: String = str(node.get("object_id")) if node.get("object_id") != null else ""
		if oid.is_empty() or not states.has(oid):
			continue
		var entry: Variant = states[oid]
		if not (entry is Dictionary):
			continue
		var t: Transform3D = Transform3D.IDENTITY
		if save_system.has_method("deserialise_transform"):
			t = save_system.call("deserialise_transform", entry.get("transform", {}))
		(node as RigidBody3D).global_transform = t
		(node as RigidBody3D).linear_velocity = Vector3.ZERO
		(node as RigidBody3D).angular_velocity = Vector3.ZERO
		var saved_state: String = String(entry.get("state", "loose"))
		match saved_state:
			"stored":
				if node.has_method("on_stored"):
					node.call("on_stored")
			"secured":
				if node.has_method("on_secured"):
					node.call("on_secured", null)
			"held":
				# M6: the held object is re-grabbed by
				# _apply_saved_session_state() once the player
				# transform is restored. Until then it stays
				# frozen where it was saved; its state is left
				# alone here so the re-grab (which calls
				# on_grabbed) records the collision layers
				# correctly instead of stacking two grabs.
				(node as RigidBody3D).freeze = true
			"damaged":
				if node.has_method("set_damaged"):
					node.call("set_damaged")
				_restore_saved_velocities(node, entry, save_system)
				(node as RigidBody3D).freeze = false
			_:
				if node.has_method("set_state"):
					node.call("set_state", saved_state if saved_state in ["loose", "tethered", "in-use"] else "loose")
				_restore_saved_velocities(node, entry, save_system)
				(node as RigidBody3D).freeze = false


func _restore_saved_velocities(node: RigidBody3D, entry: Dictionary, save_system: Node) -> void:
	# M6: a drifting loose object keeps drifting after Continue.
	# Saves without velocity fields (pre-M6) restore at rest.
	if save_system.has_method("deserialise_vec3"):
		node.linear_velocity = save_system.call("deserialise_vec3", entry.get("linear_velocity", [0.0, 0.0, 0.0]))
		node.angular_velocity = save_system.call("deserialise_vec3", entry.get("angular_velocity", [0.0, 0.0, 0.0]))


func _apply_saved_session_state() -> bool:
	# M6: apply the session state SaveSystem cached from load_game().
	# Returns true only when a player transform was restored; the
	# caller then leaves the player where the save put them instead
	# of resetting to the shuttle spawn. Every section is guarded
	# so a partial or hand-edited session section restores what it
	# can and leaves the rest at fresh-scene values.
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system == null or not save_system.has_method("get_session_state"):
		return false
	var session: Dictionary = save_system.call("get_session_state")
	if session.is_empty() or not (session.get("player") is Dictionary):
		return false
	var player_state: Dictionary = session.get("player")
	if player_state.is_empty():
		return false
	if _player == null:
		return false
	# Player transform / drift / view, before objects are re-grabbed.
	var t: Transform3D = Transform3D.IDENTITY
	if save_system.has_method("deserialise_transform"):
		t = save_system.call("deserialise_transform", player_state.get("transform", {}))
	_player.global_transform = t
	if save_system.has_method("deserialise_vec3"):
		_player.velocity = save_system.call("deserialise_vec3", player_state.get("velocity", [0.0, 0.0, 0.0]))
	var cam: Camera3D = _player.get("camera") as Camera3D
	var pitch: float = float(player_state.get("camera_pitch", 0.0))
	if cam != null:
		cam.rotation.x = pitch
	if _player.get("_pitch") != null:
		_player.set("_pitch", pitch)
	# Session flags: docked state, station presence, sunrise phase,
	# event pacing, robotic-arm state.
	var main_state: Dictionary = session.get("main", {})
	if not main_state.is_empty():
		_on_station = bool(main_state.get("on_station", false))
		_station_visited = bool(main_state.get("station_visited", false))
		_was_in_passage = bool(main_state.get("was_in_passage", false))
		if main_state.get("docked") is Dictionary:
			_docked = (main_state.get("docked") as Dictionary).duplicate(true)
		if main_state.get("docked_latched") is Dictionary:
			_docked_latched = (main_state.get("docked_latched") as Dictionary).duplicate(true)
		_sunrise_t = float(main_state.get("sunrise_t", 0.0))
		_sunrise_active = fmod(_sunrise_t, 180.0) < 45.0
		_sunrise_was_active = _sunrise_active
		_event_timer = float(main_state.get("event_timer", 90.0))
		_arm_active = bool(main_state.get("arm_active", false))
		if _arm != null and _arm.has_method("set_arm_active"):
			_arm.call("set_arm_active", _arm_active)
		# Self-heal: a saved "on station" with the player standing
		# in the shuttle (a hand-edited or interrupted save) must
		# not suppress the docking readout for the whole session.
		if _on_station and not _inside_station_deck() and not _in_station_passage():
			_on_station = false
	# Passage hatch doors snap to their saved state.
	var passage_state: Dictionary = session.get("passage", {})
	if not passage_state.is_empty() and _passage != null and _passage.has_method("restore_door_states"):
		_passage.call("restore_door_states", passage_state)
	# EVA: O2 and state restore without refilling; the tether
	# anchor is re-attached here (the controller only keeps the
	# node reference, which does not survive a scene reload).
	var eva_state: Dictionary = session.get("eva", {})
	if not eva_state.is_empty() and _eva != null and _eva.has_method("restore_session_state"):
		_eva.call("restore_session_state", eva_state)
		if bool(eva_state.get("tether_attached", false)) and _tether_anchor != null and _eva.has_method("attach_tether"):
			_eva.call("attach_tether", _tether_anchor)
	# Airlock cycle state.
	var airlock_state: Dictionary = session.get("airlock", {})
	if not airlock_state.is_empty() and _airlock != null and _airlock.has_method("restore_session_state"):
		_airlock.call("restore_session_state", airlock_state)
	# Crew positions and schedule steps.
	var npc_states: Dictionary = session.get("npcs", {})
	if not npc_states.is_empty():
		for npc_node in get_tree().get_nodes_in_group("npc"):
			var npc_id: String = str(npc_node.get("npc_id")) if npc_node.get("npc_id") != null else ""
			if npc_id.is_empty() or not npc_states.has(npc_id):
				continue
			if npc_node.has_method("apply_session_state"):
				npc_node.call("apply_session_state", npc_states[npc_id])
	# M7: traffic phases, maintenance positions, and chatter
	# pacing restore from the same session section.
	var dw_state: Dictionary = session.get("dynamic_world", {})
	if not dw_state.is_empty() and _dynamic_world != null and _dynamic_world.has_method("apply_session_state"):
		_dynamic_world.call("apply_session_state", dw_state)
	# Held + stored objects. Held is re-grabbed only if the saved
	# object is present and loose; a held object that cannot be
	# re-grabbed is released to loose instead of staying frozen.
	var grab_state: Dictionary = session.get("grab", {})
	if _grab_system != null:
		var held_id: String = String(grab_state.get("held_object_id", ""))
		if not held_id.is_empty():
			var held_obj: Node3D = _find_object_by_id(held_id)
			var regrabbed: bool = false
			if held_obj != null and _grab_system.has_method("restore_held_object"):
				regrabbed = bool(_grab_system.call("restore_held_object", held_obj))
			if not regrabbed and held_obj != null:
				if held_obj.has_method("set_state"):
					held_obj.call("set_state", "loose")
				if held_obj is RigidBody3D:
					(held_obj as RigidBody3D).freeze = false
		var stored_ids: Array = grab_state.get("stored_object_ids", [])
		if stored_ids.is_empty():
			var game_state: Node = get_node_or_null("/root/GameState")
			if game_state != null and game_state.has_method("get_flag"):
				var flagged: Variant = game_state.call("get_flag", "stored_objects", [])
				if flagged is Array:
					stored_ids = flagged
		if not stored_ids.is_empty() and _grab_system.has_method("restore_stored_objects"):
			_grab_system.call("restore_stored_objects", stored_ids)
	return true


func _maybe_run_session_verify_hook() -> void:
	# M6 export verification hook. Inert in normal play: it only
	# runs when the game is launched with the user arg
	# --oz-session-verify (after "--"). It Continues from the
	# save file, writes the restored state to
	# user://m6_export_verify.json, prints [M6EXPORT] lines, and
	# quits. No gameplay code reads this arg.
	if not OS.get_cmdline_user_args().has("--oz-session-verify"):
		return
	_run_session_verify_hook()


func _run_session_verify_hook() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_start_game(false)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	var game_state: Node = get_node_or_null("/root/GameState")
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	var objects: Dictionary = {}
	for node in get_tree().get_nodes_in_group("physics_object"):
		if node is Node3D:
			var oid: String = str(node.get("object_id")) if node.get("object_id") != null else ""
			if oid.is_empty():
				continue
			var pos: Vector3 = (node as Node3D).global_position
			objects[oid] = {
				"state": str(node.get("state")) if node.get("state") != null else "",
				"position": [pos.x, pos.y, pos.z],
			}
	var telemetry: Dictionary = {
		"player_position": [_player.global_position.x, _player.global_position.y, _player.global_position.z],
		"player_velocity": [_player.velocity.x, _player.velocity.y, _player.velocity.z],
		"on_station": _on_station,
		"station_visited": _station_visited,
		"docked": _docked.duplicate(true),
		"mission": String(mission_manager.call("get_current_mission_id")) if mission_manager != null else "",
		"objective_index": int(mission_manager.call("get_objective_index")) if mission_manager != null else -1,
		"objective": String((mission_manager.call("get_current_objective") as Dictionary).get("id", "")) if mission_manager != null else "",
		"credits": int(game_state.get("credits")) if game_state != null else -1,
		"fuel": float(game_state.get("fuel")) if game_state != null else -1.0,
		"flags": (game_state.get("flags") as Dictionary).duplicate(true) if game_state != null else {},
		"buffs": (game_state.get("buffs") as Dictionary).duplicate(true) if game_state != null else {},
		"has_save": bool(save_system.call("has_save")) if save_system != null else false,
		"held_object_id": String(_grab_system.call("get_held_object_id")) if _grab_system != null and _grab_system.has_method("get_held_object_id") else "",
		"stored_object_ids": _grab_system.call("get_stored_object_ids") if _grab_system != null and _grab_system.has_method("get_stored_object_ids") else [],
		"objects": objects,
	}
	var file: FileAccess = FileAccess.open("user://m6_export_verify.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(telemetry))
		file.close()
	print("[M6EXPORT] telemetry written player=%s mission=%s objective=%s credits=%s fuel=%s on_station=%s held=%s" % [
		str(_player.global_position), str(telemetry["mission"]), str(telemetry["objective"]),
		str(telemetry["credits"]), str(telemetry["fuel"]), str(_on_station), str(telemetry["held_object_id"])])
	get_tree().quit()


func _resume_mission() -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var game_state: Node = get_node_or_null("/root/GameState")
	if mission_manager == null or game_state == null:
		return
	# load_game() already restored in-progress state through
	# apply_save_data(); restarting here would lose the objective index.
	if mission_manager.has_method("get_current_mission_id"):
		if String(mission_manager.call("get_current_mission_id")) != "":
			return
	for mission_id in mission_manager.call("get_all_mission_ids"):
		var started: bool = bool(game_state.call("get_flag", "mission_" + str(mission_id) + "_started", false))
		var completed: bool = bool(game_state.call("get_flag", "mission_" + str(mission_id) + "_completed", false))
		if started and not completed:
			mission_manager.call("start_mission", str(mission_id))
			return
	mission_manager.call("start_mission", "first_shift")


func restore_from_save() -> bool:
	# T6: pause-menu Load performs the same full restore as Continue:
	# GameState + mission progress, saved object states, saved
	# session state (player position, doors, EVA...; the shuttle
	# spawn only when the save has no session state), route
	# restored from flags (or travelling cleared), HUD refreshed.
	# Called by the pause menu while paused.
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system == null or not save_system.has_method("load_game"):
		return false
	_reset_session_state()
	if not bool(save_system.call("load_game")):
		return false
	_apply_saved_object_states()
	var session_restored: bool = _apply_saved_session_state()
	_restore_route_from_flags()
	_resume_mission()
	_mode = GameMode.PLAYING
	_started = true
	if not session_restored:
		_player.global_position = SPAWN_POS
		_player.velocity = Vector3.ZERO
	_update_hud_objective()
	_update_hud_credits()
	_apply_customisation()
	_show_subtitle("Ship", "Save loaded.")
	return true


func _quit_to_title() -> void:
	# T10: quitting to title saves first, so unsaved progress is not
	# silently discarded. (Quitting the application from the title
	# screen itself is outside this scene's control.)
	if _started:
		var save_system: Node = get_node_or_null("/root/SaveSystem")
		if save_system != null and save_system.has_method("save_game"):
			save_system.call("save_game")
	_reset_session_state()
	_mode = GameMode.TITLE
	_started = false
	_set_player_active(false)
	get_tree().paused = false
	_ui.show_title()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_player_active(active: bool) -> void:
	if _player != null:
		_player.set_physics_process(active)
		_player.set_process_unhandled_input(active)
	if _grab_system != null:
		_grab_system.set_physics_process(active)


func _on_settings_requested() -> void:
	# U4/U7: from the title screen the title's own standalone
	# Settings overlay handles settings — never start a game here.
	# From pause, the tablet opens over the paused tree (its
	# process mode is Always) and closing it returns to pause.
	if _mode == GameMode.TITLE and not _started:
		return
	if get_tree().paused:
		_settings_from_pause = true
		if _ui != null and _ui.has_method("hide_pause"):
			_ui.call("hide_pause")
		_show_tablet()
		return
	_show_tablet()


func _hook_tablet_closed() -> void:
	# U7: the tablet's `closed` signal has no listener in UIManager.
	# Main owns the game mode, so main connects it here (once). The
	# normal (unpaused) restore is handled by _process watching the
	# tablet's visibility; this handler only covers the paused case,
	# where _process does not run.
	if _ui == null:
		return
	var tablet: Control = _ui.get_tablet()
	if tablet != null and tablet.has_signal("closed") and not tablet.is_connected("closed", _on_tablet_closed):
		tablet.connect("closed", _on_tablet_closed)


func _on_tablet_closed() -> void:
	if not _settings_from_pause:
		return
	_settings_from_pause = false
	_mode = GameMode.PAUSED
	if _ui != null and _ui.has_method("show_pause"):
		_ui.call("show_pause")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_tablet() -> void:
	_mode = GameMode.TABLET
	_set_player_active(false)
	_ui.show_tablet()
	_hook_tablet_closed()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_complete_objective_if_current("use_tablet", "use", "mission_tablet")


func _setup_external_cameras() -> void:
	# External cameras (Doc 12.6): shuttle nose, station overview, and
	# the robotic-arm camera (needs the arm_camera upgrade). Cycle with X.
	var nose: Camera3D = Camera3D.new()
	nose.name = "NoseCamera"
	nose.position = Vector3(0, 0.9, -4.3)
	nose.fov = 65.0
	# World + external-suit layer; first-person arms (layer 2) excluded.
	nose.cull_mask = 5
	add_child(nose)
	_ext_cameras.append(nose)
	var station_cam: Camera3D = Camera3D.new()
	station_cam.name = "StationCamera"
	station_cam.position = Vector3(18, 10, -380)
	station_cam.fov = 55.0
	station_cam.cull_mask = 5
	add_child(station_cam)
	station_cam.look_at(Vector3(0, 0, -400), Vector3.UP)
	_ext_cameras.append(station_cam)
	if _arm != null:
		var arm_cam: Camera3D = _arm.find_child("ArmCamera", true, false) as Camera3D
		if arm_cam != null:
			arm_cam.cull_mask = 5
			_ext_cameras.append(arm_cam)


func _player_camera() -> Camera3D:
	if _player == null:
		return null
	return _player.get_node_or_null("Camera3D") as Camera3D


func _cycle_camera() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var arm_allowed: bool = false
	if game_state != null and game_state.has_method("has_upgrade"):
		arm_allowed = bool(game_state.call("has_upgrade", "arm_camera"))
	var options: Array = [0, 1, 2]
	if arm_allowed:
		options.append(3)
	_camera_index = (options.find(_camera_index) + 1) % options.size()
	_camera_index = options[_camera_index]
	var player_cam: Camera3D = _player_camera()
	if _camera_index == 0:
		if player_cam != null:
			player_cam.current = true
		_show_subtitle("Camera", "First-person view.")
		return
	var cam: Camera3D = _ext_cameras[_camera_index - 1]
	cam.current = true
	if player_cam != null:
		player_cam.current = false
		cam.current = true
	var names: Array = ["First person", "Shuttle nose", "Station overview", "Robotic-arm camera"]
	_show_subtitle("Camera", names[_camera_index] + " view.")


func _announce_pending_mission(mission_id: String) -> void:
	# S15: A Loose End is announced with its briefing and an
	# accept/decline choice, never silently auto-started. If another
	# mission is already active, the pending offer expires and the
	# mission stays on the board.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	if String(mission_manager.call("get_current_mission_id")) != "":
		_show_subtitle("Mission Control", "A Loose End is on the mission board when you are ready.")
		return
	if _pending_announced:
		return
	_pending_announced = true
	var briefing: String = String(mission_manager.call("get_mission_briefing", mission_id))
	_dialogue_npc = null
	_dialogue_data = {"kind": "pending_mission", "mission_id": mission_id}
	_mode = GameMode.DIALOGUE
	_set_player_active(false)
	_ui.show_dialogue({"speaker": "Mission Control", "text": "New mission: A Loose End. " + briefing, "choices": ["Accept: A Loose End", "Decline for now"]})
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_sunrise_window() -> bool:
	return _sunrise_active


func sunrise_time_remaining_s() -> float:
	# Seconds left in the current sunrise window (0 when not sunrise).
	if not _sunrise_active:
		return 0.0
	return maxf(0.0, 45.0 - fmod(_sunrise_t, 180.0))


func set_sunrise_window(active: bool) -> void:
	# Test/display hook: force the sunrise window on or off. Normal
	# play advances the cycle in _update_sunrise().
	_sunrise_active = active
	_sunrise_was_active = active
	if active:
		_sunrise_t = 0.0
	else:
		_sunrise_t = 90.0


func _update_sunrise(delta: float) -> void:
	# S16/G19: a visible sunrise window. Earth light cycles on a
	# 180-second orbit: the first 45 seconds are the sunrise pass.
	# The HUD comms line names it; the photo check requires it.
	const CYCLE_S: float = 180.0
	const WINDOW_S: float = 45.0
	_sunrise_t += delta
	_sunrise_active = fmod(_sunrise_t, CYCLE_S) < WINDOW_S
	if _sunrise_active and not _sunrise_was_active:
		_show_subtitle("Ship", "Sunrise pass: Earth is in sunrise light for the next few moments.")
		var game_state: Node = get_node_or_null("/root/GameState")
		if game_state != null:
			game_state.call("set_flag", "sunrise_window_active", true)
	_sunrise_was_active = _sunrise_active


func _update_arm_frame(delta: float) -> void:
	# G13: while the arm is active, it aims at the nearest loose
	# payload within reach every quarter second (CCD IK in the arm).
	if not _arm_active or _arm == null:
		return
	_arm_aim_timer -= delta
	if _arm_aim_timer > 0.0:
		return
	_arm_aim_timer = 0.25
	var target: Node3D = _arm_nearest_payload()
	if target != null and _arm.has_method("aim_at"):
		_arm.call("aim_at", target.global_position)
func _start_transit(to_pos: Vector3) -> void:
	_transit_from = _player.global_position
	_transit_to = to_pos
	_transit_t = 0.0
	_transit_active = true
	_player.velocity = Vector3.ZERO
	_set_player_active(false)
	_show_subtitle("Ship", "Docking transfer in progress...")


func _update_transit(delta: float) -> void:
	_transit_t += delta / 2.0
	var t: float = clampf(_transit_t, 0.0, 1.0)
	_player.global_position = _transit_from.lerp(_transit_to, t)
	if _transit_t >= 1.0:
		_transit_active = false
		_set_player_active(true)
		if _on_station:
			_show_subtitle("Ship", "You are aboard Meridian Station.")
			_deliver_pending_discovery()
		else:
			_show_subtitle("Ship", "Back aboard the Meridian Runner.")


func _station_port_world_pos() -> Vector3:
	return _station_live_position("meridian_station") + Vector3(0, 0, -16)


func _handle_comms_console() -> void:
	# S1/T1/G4: the flight-deck comms console is the radio-talk path
	# to Mission Control. Talking to crew never advances talk_control;
	# this path does, and plays the Mission Control discovery line.
	# While docked at the station it also refuels (station umbilical),
	# since the exterior pump cannot be aimed at from inside.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null:
		var objective: Dictionary = mission_manager.call("get_current_objective")
		if not objective.is_empty() and String(objective.get("id", "")) == "talk_control" and String(objective.get("target_id", "")) == "mission_control":
			_radio_talk_mission_control()
			return
	if bool(_docked.get("meridian_station", false)):
		_refuel()
		return
	_show_subtitle("Mission Control", "Mission Control here. No new traffic. You are clear to work.")


func radio_talk_mission_control() -> void:
	# Hook for the tablet radio option (Fix B owns the tablet display):
	# the same radio-talk path as the comms console.
	_radio_talk_mission_control()


func _radio_talk_mission_control() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var line: String = _npc_dialogue_line("mission_control", "discovery")
	if line.is_empty():
		line = "We see the signal too, faint and repeating. Keep your distance, document it, and report back. No contact attempts."
	_show_subtitle("Mission Control", line)
	if game_state != null and game_state.has_method("add_message"):
		game_state.call("add_message", "Mission Control", line)
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null:
		var objective: Dictionary = mission_manager.call("get_current_objective")
		if not objective.is_empty() and String(objective.get("id", "")) == "talk_control":
			mission_manager.call("complete_objective", "talk_control")
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "radio_blip")


func _npc_dialogue_line(npc_id: String, key: String) -> String:
	# Dialogue lines for any NPC id, including radio-only Mission
	# Control (no spawned node). Reads data/npcs.json directly.
	if not FileAccess.file_exists("res://data/npcs.json"):
		return ""
	var file: FileAccess = FileAccess.open("res://data/npcs.json", FileAccess.READ)
	if file == null:
		return ""
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var entries: Array = []
	if parsed is Dictionary:
		entries = parsed.get("npcs", [])
	for entry in entries:
		if entry is Dictionary and String(entry.get("id", "")) == npc_id:
			var dialogue: Dictionary = entry.get("dialogue", {})
			return String(dialogue.get(key, ""))
	return ""


func _display_name_for_id(raw_id: String) -> String:
	# V22: player-visible text never shows a snake_case id. Known
	# locations and objects map to display names; mission ids resolve
	# to their titles; anything else is humanised.
	if raw_id.is_empty():
		return raw_id
	var known: Dictionary = {
		"meridian_station": "Meridian Station",
		"kestrel_hauler": "Kestrel Hauler",
		"satellite_worksite": "Satellite Worksite",
		"debris_field": "Debris Field",
		"derelict": "Derelict Asset",
		"work_platform": "Work Platform",
		"kestrel2_unit": "KESTREL-2 module",
		"kestrel2_satellite": "KESTREL-2 satellite",
		"station_panel": "Station panel",
		"science_kit": "Science kit",
		"stranded_pod": "Stranded pod",
		"rescue_pod": "Rescue pod",
		"fuel_pump": "Fuel pump",
		"toolbox": "Toolbox",
		"payload_case": "Payload case",
		"cargo_case": "Cargo case",
		"flight_deck": "Flight deck",
		"middeck": "Middeck",
		"airlock": "Airlock",
		"eva_suit": "EVA suit",
		"mission_tablet": "Mission tablet",
		"mission_board": "Mission board",
		"nav_console": "Navigation console",
		"comms_console": "Comms console",
		"station_social_area": "Station social area",
		"shuttle_hull": "Shuttle hull",
	}
	if known.has(raw_id):
		return String(known[raw_id])
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null and mission_manager.has_method("get_mission"):
		var mission: Dictionary = mission_manager.call("get_mission", raw_id)
		if not mission.is_empty() and not String(mission.get("title", "")).is_empty():
			return String(mission.get("title", ""))
	return raw_id.replace("_", " ").capitalize()


func _bound_key(action: String) -> String:
	# U9: prompts name the live binding, never a literal key letter.
	var keycode: Key = InputSetupScript.get_bound_key(action)
	if keycode == KEY_NONE:
		return "?"
	return OS.get_keycode_string(keycode)


func _npc_display_name_for(npc_id: String) -> String:
	if not FileAccess.file_exists("res://data/npcs.json"):
		return npc_id
	var file: FileAccess = FileAccess.open("res://data/npcs.json", FileAccess.READ)
	if file == null:
		return npc_id
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	var entries: Array = []
	if parsed is Dictionary:
		entries = parsed.get("npcs", [])
	for entry in entries:
		if entry is Dictionary and String(entry.get("id", "")) == npc_id:
			return String(entry.get("name", npc_id))
	return npc_id


func _process(delta: float) -> void:
	if _mode == GameMode.PAUSED and not get_tree().paused:
		_mode = GameMode.PLAYING
		_ui.show_hud()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_set_player_active(true)
		# U21: the resume (Esc or Resume button) happened this frame;
		# the same Esc press must not re-pause via _handle_edges.
		_pause_edge_suppressed = true
	if _mode == GameMode.TABLET:
		# U21: Esc or the tablet key closes the tablet. (The tablet
		# itself only handles remap capture in _unhandled_input.)
		if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("use_tablet"):
			var tablet: Control = _ui.get_tablet()
			if tablet != null and tablet.has_method("_on_close"):
				tablet.call("_on_close")
			_pause_edge_suppressed = true
		var tablet_visible: Control = _ui.get_tablet()
		if tablet_visible != null and not tablet_visible.visible:
			_mode = GameMode.PLAYING
			_ui.show_hud()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_set_player_active(true)
	if _mode == GameMode.DIALOGUE and Input.is_action_just_pressed("pause"):
		# U21: Esc backs out of a dialogue (the dialogue box also
		# handles Esc itself; this is the backup path). No choice
		# is applied and no route is set.
		_close_dialogue()
		_pause_edge_suppressed = true
	if _mode == GameMode.BOARD and Input.is_action_just_pressed("pause"):
		# U21: Esc closes the mission board (the board also handles
		# Esc itself; this is the backup path).
		_on_board_closed()
		_pause_edge_suppressed = true
	if _mode != GameMode.PLAYING:
		return
	if _transit_active:
		_update_transit(delta)
		_pause_edge_suppressed = false
		return
	_update_hud_frame(delta)
	_update_sunrise(delta)
	_update_arm_frame(delta)
	_check_objectives(delta)
	_handle_edges(delta)
	_update_docking(delta)
	_update_passage_state()
	_update_eva_frame(delta)
	_update_external_suit()
	_update_events(delta)
	_check_restricted_zone()
	if _pending_mission != "":
		_pending_timer -= delta
		if _pending_timer <= 0.0:
			var next_id: String = _pending_mission
			_pending_mission = ""
			_announce_pending_mission(next_id)
	_pause_edge_suppressed = false


func _handle_edges(_delta: float) -> void:
	# U21: an edge input already consumed by a modal closing this
	# frame (dialogue/board Esc during input dispatch, or a mode
	# restore in _process) must not immediately re-pause or
	# re-open the tablet.
	if Input.is_action_just_pressed("pause") and not _pause_edge_suppressed:
		_mode = GameMode.PAUSED
		_set_player_active(false)
		_ui.show_pause()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.is_action_just_pressed("use_tablet") and not _pause_edge_suppressed:
		_show_tablet()
		return
	if Input.is_action_just_pressed("photo"):
		_take_photo()
	if Input.is_action_just_pressed("cycle_camera"):
		_cycle_camera()
	if Input.is_action_just_pressed("interact"):
		_handle_interact_press()


func _update_hud_frame(delta: float) -> void:
	if _hud == null:
		_hud = _ui.get_hud()
	if _hud == null or _player == null:
		return
	_hud.call("set_velocity", _player.velocity, _player.global_transform.basis, bool(_player.get("auto_brake")))
	# U29: orientation adds roll and an upright cue, from the live
	# body basis (up vector against world up). Pitch lives on the
	# CAMERA, not the body: reading the body's rotation.x always
	# reported Pitch 0 even while looking straight down. Read the
	# camera pitch so the number matches the view.
	var pitch_deg: float = rad_to_deg(_player.rotation.x)
	var cam: Camera3D = _player.get("camera") as Camera3D
	if cam != null:
		pitch_deg = rad_to_deg(cam.rotation.x)
	var up_dot: float = _player.global_transform.basis.y.dot(Vector3.UP)
	var level_cue: String = "Level" if up_dot > 0.9 else "Tilted"
	_hud.call("set_orientation", "Yaw %.0f  Pitch %.0f  Roll %.0f | %s" % [rad_to_deg(_player.rotation.y), pitch_deg, rad_to_deg(_player.rotation.z), level_cue])
	# U18: fuel readout every frame, plus a low-fuel warning that
	# fires once below 20 and re-arms above 25.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		var fuel_now: float = float(game_state.get("fuel"))
		_hud.call("set_fuel", fuel_now)
		if fuel_now < 20.0 and not _low_fuel_warned:
			_low_fuel_warned = true
			_show_warning("Fuel low: %.0f. Refuel at the station pump." % fuel_now)
		elif fuel_now > 25.0:
			_low_fuel_warned = false
	# Nav Display upgrade (Doc 11.5): relative-motion readout to the
	# active route target, in its own nav label with a display name.
	if game_state != null and game_state.has_method("has_upgrade") and bool(game_state.call("has_upgrade", "nav_display")) and _nav_target != "":
		var dist: float = _player.global_position.distance_to(_nav_target_pos)
		_hud.call("set_velocity_text", "Velocity: %.2f m/s  |  Rel to %s: %.1f m" % [_player.velocity.length(), _display_name_for_id(_nav_target), dist])
		_hud.call("set_nav", "Route: %s — %.0f m" % [_display_name_for_id(_nav_target), dist])
	elif _nav_target != "":
		var dist2: float = _player.global_position.distance_to(_nav_target_pos)
		_hud.call("set_nav", "Route: %s — %.0f m" % [_display_name_for_id(_nav_target), dist2])
	else:
		_hud.call("set_nav", "")
	if _eva != null and _eva.call("is_eva_active"):
		_hud.call("set_eva_mode", true)
		var tether_len: float = 12.0
		if _eva.has_method("get_tether_length"):
			tether_len = float(_eva.call("get_tether_length"))
		# T14: O2 against the live capacity (125 with the EVA Carrier
		# upgrade), tether against the live length (18 m upgraded).
		var o2_capacity: float = 100.0
		if _eva.has_method("get_o2_capacity"):
			o2_capacity = float(_eva.call("get_o2_capacity"))
		_hud.call("set_suit", float(_eva.get("o2")), true, "Tether %.1f m / %.0f m" % [_eva.call("tether_distance"), tether_len], o2_capacity)
		# T11: at 0 O2 the warning stays up until the player returns
		# inside; it is not a one-time subtitle.
		var game_state2: Node = get_node_or_null("/root/GameState")
		if game_state2 != null and bool(game_state2.call("get_flag", "o2_empty", false)):
			_hud.call("show_warning", "O2 EMPTY. Return to the airlock now.", 4.0)
	else:
		_hud.call("set_eva_mode", false)
	# U11: the comms label is plain status only. The route lives in
	# its own nav label; the HUD adds the "COMMS:" prefix once.
	var comms_text: String = "OK"
	if game_state != null and game_state.has_method("has_upgrade") and bool(game_state.call("has_upgrade", "comms")):
		comms_text = "CLEAR"
	if _sunrise_active:
		comms_text = "SUNRISE PASS | " + comms_text
	if _dynamic_world != null and _dynamic_world.has_method("is_traffic_held") and bool(_dynamic_world.call("is_traffic_held")):
		comms_text = "TRAFFIC HOLD | " + comms_text
	_hud.call("set_comms", comms_text)
	_prompt_timer -= delta
	if _prompt_timer <= 0.0:
		_prompt_timer = 0.15
		_hud.call("set_prompt", _aim_prompt())


func _update_hud_objective() -> void:
	if _hud == null and _ui != null:
		_hud = _ui.get_hud()
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null or _hud == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		_hud.call("set_objective", "Free roam — open the tablet (%s) for missions." % _bound_key("use_tablet"))
	else:
		# S10 hook: the HUD carries the mission title with the
		# objective, so the player always knows which mission the
		# objective belongs to. The tablet (Fix B) shows the briefing.
		# U13: the bound key for the objective's action is named.
		var mission: Dictionary = mission_manager.call("get_current_mission")
		var title: String = String(mission.get("title", ""))
		var objective_text: String = String(objective.get("text", ""))
		var hint: String = _objective_key_hint(objective)
		if not hint.is_empty():
			objective_text += "  [" + hint + "]"
		if title.is_empty():
			_hud.call("set_objective", objective_text)
		else:
			_hud.call("set_objective", title + ": " + objective_text)


func _objective_key_hint(objective: Dictionary) -> String:
	# U13: the single key that performs this objective's action.
	var action: String = ""
	match String(objective.get("type", "")):
		"grab":
			action = "grab"
		"secure":
			action = "secure"
		"inspect", "repair", "use", "calibrate", "custom":
			action = "interact"
		"talk":
			action = "interact"
		"photo":
			action = "photo"
	if action.is_empty():
		return ""
	return _bound_key(action)


func _update_hud_credits() -> void:
	if _hud == null and _ui != null:
		_hud = _ui.get_hud()
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and _hud != null:
		_hud.call("set_credits", int(game_state.get("credits")))


func _show_subtitle(speaker: String, text: String) -> void:
	if _hud == null and _ui != null:
		_hud = _ui.get_hud()
	if _hud != null:
		_hud.call("show_subtitle", speaker, text)


func _show_warning(text: String) -> void:
	if _hud == null and _ui != null:
		_hud = _ui.get_hud()
	if _hud != null:
		_hud.call("show_warning", text)


func _aim_prompt() -> String:
	# U6/U9/V26: every prompt names the live bound key and its
	# target. Branches mirror the interact handler's dispatch
	# (including its switch fallback), so a prompt is never shown
	# for an action T would not perform.
	var interact_key: String = _bound_key("interact")
	var target: Node3D = _aimed_node()
	if target == null:
		# G6: with nothing aimed at, a facing crew member is still a
		# valid talk target; name them so the key is never a surprise.
		var facing: Node = _facing_npc()
		if facing != null:
			return "%s: talk to %s" % [interact_key, _npc_display_name(facing)]
		# M5: near a hatch door with no aim, name the hatch key.
		# The deck hatch opens the door; the return to the shuttle
		# happens from the port, after floating back through the
		# passage (see _handle_interact_press).
		if _hatch_near():
			return "%s: %s hatch" % [interact_key, "close" if _passage_door_open("deck") else "open"]
		if _passage != null and _player.global_position.distance_to(_passage.call("mouth_door_center")) < 3.0:
			if bool(_docked.get("meridian_station", false)) or _passage_door_open("mouth"):
				return "%s: %s tunnel hatch" % [interact_key, "close" if _passage_door_open("mouth") else "open"]
			return "Dock at the port to open the tunnel hatch"
		# Robotic arm base (G13): T toggles the arm from near it.
		if _arm != null and _player != null and _player.global_position.distance_to(_arm.global_position) < 2.5 and not _on_station:
			return "%s: robotic arm" % interact_key
		# M3 movement prompts: what to do with empty hands and open
		# space. Held-object keys first (throw/secure/store are
		# otherwise invisible while carrying), then the grab cone
		# fallback the grab system itself uses, then brake while
		# drifting, then the handrail when slow beside one.
		if _grab_system != null and bool(_grab_system.call("is_holding")):
			return "%s: throw  |  %s: secure on a mount  |  %s: store at the locker" % [_bound_key("throw"), _bound_key("secure"), interact_key]
		var cone_obj: Node3D = _nearest_loose_in_cone()
		if cone_obj != null:
			return "%s: grab %s" % [_bound_key("grab"), _display_name_for_id(_object_id_of(cone_obj))]
		if _player != null and _player.velocity.length() > 0.5:
			return "%s: brake to stop" % _bound_key("brake")
		if _player != null and _player.get("_handrail") != null:
			return "%s: hold handrail — %s / %s to slide along it" % [_bound_key("grab"), _bound_key("move_forward"), _bound_key("move_back")]
		return ""
	# M5: aiming at a hatch door names the hatch key.
	var aimed_door: String = _passage_door_id_for(target)
	if aimed_door != "":
		return "%s: %s %s hatch" % [interact_key, "close" if _passage_door_open(aimed_door) else "open", "tunnel" if aimed_door == "mouth" else "deck"]
	# M5: standing at a shut deck hatch, the hatch key wins over
	# a talk prompt for a crew member in the aim line (matches
	# the dispatch priority above).
	var hatch_node_p: Node3D = _hatch_panel_node()
	if hatch_node_p != null and not _passage_door_open("deck") and _player.global_position.distance_to(hatch_node_p.global_position) < 1.6:
		return "%s: open hatch" % interact_key
	# Held object near a mount: securing is what T's grab system does
	# via the secure key (grab_system handles the press itself).
	if _grab_system != null and bool(_grab_system.call("is_holding")):
		var held: Node = _grab_system.call("get_held_object")
		if held is Node3D and _nearest_in_group("secure_mount", 2.2, (held as Node3D).global_position) != null:
			return "%s: secure %s on mount" % [_bound_key("secure"), _display_name_for_id(_object_id_of(held))]
	var switch_node: Node = _find_actionable(target, "switch", "toggle")
	if switch_node != null:
		return "%s: toggle %s" % [interact_key, _switch_display_name(switch_node)]
	if _has_ancestor_in_group(target, "npc"):
		return "%s: talk to %s" % [interact_key, _npc_display_name(_find_npc_ancestor(target))]
	if target.has_meta("board") or _has_ancestor_with_meta(target, "board"):
		return "%s: mission board" % interact_key
	if target.has_meta("console_id") or _has_ancestor_with_meta(target, "console_id"):
		return "%s: set a route" % interact_key
	if target.has_meta("oz_static_kind") and String(target.get_meta("oz_static_kind")) == "nav_display":
		return "%s: set a route" % interact_key
	if target.has_meta("oz_static_kind") and String(target.get_meta("oz_static_kind")) == "comms_console":
		return "%s: radio Mission Control" % interact_key
	if _has_ancestor_with_meta(target, "target_id"):
		var ancestor: Node = target
		while ancestor != null:
			if ancestor.has_meta("target_id") and String(ancestor.get_meta("target_id")) == "fuel_pump":
				return "%s: refuel" % interact_key
			ancestor = ancestor.get_parent()
	if target.is_in_group("mission_object"):
		if _eva != null and _eva.call("is_eva_active"):
			return "Hold %s: inspect  |  %s again: replace module" % [interact_key, interact_key]
		return "EVA required: use the airlock hatch"
	if target.is_in_group("physics_object"):
		var state: Variant = target.get("state")
		if state == null or String(state) == "loose":
			return "%s: grab %s" % [_bound_key("grab"), _display_name_for_id(_object_id_of(target))]
	if target.is_in_group("storage"):
		return "%s: store / retrieve (with held object)" % interact_key
	# Cycle 2 NB-2: console before activity (see _handle_interact_press).
	if _comms_console_aimed(target):
		return "%s: radio Mission Control" % interact_key
	var activity_node: Node = _find_activity_node(target)
	if activity_node != null:
		match String(activity_node.get_meta("activity")):
			"eat":
				return "%s: eat %s" % [interact_key, _display_name_for_id("food_packet")]
			"drink":
				return "%s: drink %s" % [interact_key, _display_name_for_id("water_bag")]
			"rest":
				return "%s: rest" % interact_key
			"exercise":
				return "%s: exercise" % interact_key
			"organise":
				return "%s: organise storage" % interact_key
			"music":
				return "%s: music on/off" % interact_key
			"recordings":
				return "%s: play recording" % interact_key
			"decorate":
				return "%s: change patch" % interact_key
			"layout":
				return "%s: move table" % interact_key
			"suit_accent":
				return "%s: change your suit accent colour" % interact_key
		return "%s: use" % interact_key
	# M3: aiming at plain structure (a wall, a console body) with no
	# other action: push off when a wall is within reach, otherwise
	# the brake prompt while drifting. Previously this fell through
	# to "", so the two movement keys a player needs most in free
	# flight were never named on screen.
	if _player != null and float(_player.get("_wall_distance")) <= 1.2:
		return "%s: push off" % _bound_key("move_up")
	if _player != null and _player.get("_handrail") != null and not (_grab_system != null and bool(_grab_system.call("is_holding"))):
		return "%s: hold handrail — %s / %s to slide along it" % [_bound_key("grab"), _bound_key("move_forward"), _bound_key("move_back")]
	if _player != null and _player.velocity.length() > 0.5:
		return "%s: brake to stop" % _bound_key("brake")
	return ""


func _nearest_loose_in_cone() -> Node3D:
	# Mirrors grab_system._find_grab_candidate's cone fallback: the
	# nearest loose/damaged physics object within 3 m in front of the
	# camera, so the grab prompt is shown exactly when F would grab.
	if _player == null:
		return null
	var cam: Camera3D = _player_camera()
	var origin: Vector3 = _player.global_position
	var forward: Vector3 = -_player.global_transform.basis.z.normalized()
	if cam != null:
		origin = cam.global_position
		forward = -cam.global_transform.basis.z.normalized()
	var best: Node3D = null
	var best_dist: float = 3.0
	for node in get_tree().get_nodes_in_group("physics_object"):
		var body: Node3D = node as Node3D
		if body == null:
			continue
		var state: Variant = body.get("state")
		if state != null and not (String(state) == "loose" or String(state) == "damaged"):
			continue
		var to_body: Vector3 = body.global_position - origin
		var dist: float = to_body.length()
		if dist > best_dist:
			continue
		if dist > 0.01 and forward.dot(to_body.normalized()) < 0.5:
			continue
		best = body
		best_dist = dist
	return best


func _hatch_near() -> bool:
	var hatch_node: Node3D = _hatch_panel_node()
	if hatch_node == null or _player == null:
		return false
	return _player.global_position.distance_to(hatch_node.global_position) < 3.0


func _switch_display_name(switch_node: Node) -> String:
	# Switches live under SwitchLights / SwitchPower / SwitchComms;
	# name the switch, not the collider.
	var current: Node = switch_node
	while current != null:
		var node_name: String = current.name
		if node_name.begins_with("Switch") and node_name != "SwitchPanel" and node_name != "SwitchArea":
			var rest: String = node_name.trim_prefix("Switch")
			if not rest.is_empty():
				return rest.to_lower() + " switch"
		current = current.get_parent()
	return "switch"


func _aimed_node() -> Node3D:
	if _ray == null or not _ray.is_colliding():
		return null
	var collider: Object = _ray.get_collider()
	if collider is Node3D:
		return collider as Node3D
	return null


func _has_ancestor_in_group(node: Node, group: String) -> bool:
	var current: Node = node
	while current != null:
		if current.is_in_group(group):
			return true
		current = current.get_parent()
	return false


func _has_ancestor_with_meta(node: Node, key: String) -> bool:
	var current: Node = node
	while current != null:
		if current.has_meta(key):
			return true
		current = current.get_parent()
	return false


func _npc_display_name(npc_node: Node) -> String:
	if npc_node != null and npc_node.has_method("get_display_name"):
		return String(npc_node.call("get_display_name"))
	if npc_node != null:
		return String(npc_node.get("npc_id"))
	return "Crew"


func _facing_npc() -> Node:
	# G6 fallback, used only when the aim ray hits nothing: the
	# nearest crew member within 2.5 m that the player is actually
	# facing (dot > 0.5). Aim always wins over proximity.
	if _player == null:
		return null
	var forward: Vector3 = (-_player.global_transform.basis.z).normalized()
	var best: Node = null
	var best_dist: float = 2.5
	for node in get_tree().get_nodes_in_group("npc"):
		if node is Node3D:
			var to_npc: Vector3 = (node as Node3D).global_position - _player.global_position
			var dist: float = to_npc.length()
			if dist < best_dist and dist > 0.01 and forward.dot(to_npc.normalized()) > 0.5:
				best_dist = dist
				best = node
	return best


func _deliver_pending_discovery() -> void:
	# S6: on deck return, a pending discovery reaction is delivered by
	# the nearest crew member (gated, once, no raw id). Talk delivery
	# happens in _talk_to_npc through the same consume call.
	var nearest: Node = _nearest_npc(20.0)
	if nearest != null and nearest.has_method("consume_discovery_line"):
		var line: String = String(nearest.call("consume_discovery_line"))
		if not line.is_empty():
			_show_subtitle(_npc_display_name(nearest), line)


func _nearest_npc(max_dist: float) -> Node:
	var best: Node = null
	var best_dist: float = max_dist
	for node in get_tree().get_nodes_in_group("npc"):
		if node is Node3D and _player != null:
			var dist: float = (node as Node3D).global_position.distance_to(_player.global_position)
			if dist < best_dist:
				best_dist = dist
				best = node
	return best


func _check_restricted_zone() -> void:
	if _player == null:
		return
	if _player.global_position.distance_to(_reach_position("meridian_station")) > 30.0:
		return
	var now: float = Time.get_unix_time_from_system()
	if now - _restricted_warned_unix < 30.0:
		return
	var zone: Node3D = null
	var stack: Array = [get_tree().root]
	while not stack.is_empty() and zone == null:
		var node: Node = stack.pop_back()
		if node is Node3D and node.has_meta("zone_id") and String(node.get_meta("zone_id")) == "restricted_engineering":
			zone = node as Node3D
			break
		for child in node.get_children():
			stack.append(child)
	if zone == null:
		return
	if _player.global_position.distance_to(zone.global_position) > 1.5:
		return
	_restricted_warned_unix = now
	# S13: Reyes access on trust. At or above Reyes's access
	# threshold the engineering area is cleared for the player: no
	# warning, no trust loss, and the clearance is said out loud.
	var game_state: Node = get_node_or_null("/root/GameState")
	var reyes_node: Node = null
	for node in get_tree().get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == "reyes":
			reyes_node = node
			break
	if reyes_node != null and reyes_node.has_method("trust_effects"):
		var effects: Dictionary = reyes_node.call("trust_effects")
		if bool(effects.get("access_granted", false)):
			_show_subtitle("Commander Reyes", "You are cleared for the engineering area.")
			return
	var nearest: Node = _nearest_npc(15.0)
	if nearest != null and nearest.has_method("react_to"):
		var line: String = String(nearest.call("react_to", "restricted"))
		if not line.is_empty():
			_show_subtitle(_npc_display_name(nearest), line)
	if game_state != null and nearest != null and game_state.has_method("add_trust"):
		game_state.call("add_trust", String(nearest.get("npc_id")), -1)


func _on_object_released(obj: Node) -> void:
	if obj == null or not (obj is RigidBody3D):
		return
	# Cycle 2 NB-1: releasing (dropping or throwing) a parcel clears
	# its carried flag, exactly as storing does. A dropped parcel is
	# no longer in the player's possession, so an empty-handed talk
	# can never complete a delivery. Securing keeps the flag: a
	# parcel secured on a mount is still aboard and in possession.
	var released_id: String = _object_id_of(obj)
	if released_id != "":
		var game_state_r: Node = get_node_or_null("/root/GameState")
		if game_state_r != null:
			game_state_r.call("set_flag", "carrying_" + released_id, false)
	var speed: float = (obj as RigidBody3D).linear_velocity.length()
	if speed < 3.0:
		return
	var nearest: Node = _nearest_npc(5.0)
	if nearest == null:
		return
	# T20: mishandling has the same trust consequence as the
	# restricted zone (-1), every time, even when the spoken line is
	# rate-limited into silence by the NPC. The line carries the
	# feedback; the trust loss is the consequence.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("add_trust"):
		game_state.call("add_trust", String(nearest.get("npc_id")), -1)
	if nearest.has_method("react_to"):
		var line: String = String(nearest.call("react_to", "mishandling"))
		if not line.is_empty():
			_show_subtitle(_npc_display_name(nearest), line)


func _on_discovery_added(discovery_id: String) -> void:
	# S6: a discovery is never reacted to instantly from a distant
	# NPC, and never with a raw id suffix. Each crew member gets a
	# pending reaction, delivered on next talk or deck return, gated
	# on the story state the line presupposes (npc.gd).
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null or not game_state.has_method("set_flag"):
		return
	for node in get_tree().get_nodes_in_group("npc"):
		game_state.call("set_flag", "discovery_pending_" + String(node.get("npc_id")), true)
	game_state.call("set_flag", "last_discovery", discovery_id)


func _nearest_in_group(group: String, max_dist: float, from_pos: Vector3) -> Node3D:
	var best: Node3D = null
	var best_dist: float = max_dist
	for node in get_tree().get_nodes_in_group(group):
		if node is Node3D:
			var dist: float = (node as Node3D).global_position.distance_to(from_pos)
			if dist < best_dist:
				best_dist = dist
				best = node as Node3D
	return best


func _handle_interact_press() -> void:
	# G7: holding an object no longer blocks T. Talk, transit, board,
	# console, airlock and module interactions all work while
	# carrying; the held object stays held. (The grab system refuses
	# to silently store a mission-critical held object, and refuses
	# to store when the ray is on another interactable.)
	if _arm_active:
		_handle_arm_interact()
		return
	if _try_airlock_interact():
		return
	var target: Node3D = _aimed_node()
	# M5: hatch doors. An aimed door toggles. Near the deck hatch,
	# T toggles the deck door (an aimed NPC or board still wins).
	# Near the mouth with no aim, T toggles the tunnel hatch. The
	# deck itself is reached by floating through the passage:
	# there is no lerp from the port any more.
	var door_id: String = _passage_door_id_for(target)
	if door_id != "":
		if _toggle_passage_door(door_id):
			_show_subtitle("Ship", "Hatch opening." if _passage_door_open(door_id) else "Hatch closing.")
		return
	# M5: standing at the deck hatch with the door shut, T works
	# the door even when a crew member is in the aim line in front
	# of it (a talk would otherwise swallow the press and strand
	# the player outside a closed hatch). Talking to that crew
	# member needs one step back from the panel.
	var hatch_node_m5: Node3D = _hatch_panel_node()
	if hatch_node_m5 != null and not _passage_door_open("deck") and _player.global_position.distance_to(hatch_node_m5.global_position) < 1.6:
		_toggle_passage_door("deck")
		return
	if _on_station:
		var hatch_node: Node3D = _hatch_panel_node()
		if target != null and _find_npc_ancestor(target) == null and not (target.has_meta("board") or _has_ancestor_with_meta(target, "board")):
			if hatch_node != null and _player.global_position.distance_to(hatch_node.global_position) < 3.0:
				_toggle_passage_door("deck")
				return
		if target == null and hatch_node != null and _player.global_position.distance_to(hatch_node.global_position) < 3.0:
			_toggle_passage_door("deck")
			return
	if target == null and _passage != null and _player.global_position.distance_to(_passage.call("mouth_door_center")) < 3.0:
		_toggle_passage_door("mouth")
		return
	# M5 return transfer: after a station visit, T near the port
	# (outside the passage, off the deck) takes the docking
	# transfer back to the shuttle airlock.
	if target == null and _station_visited and not _on_station and not _in_station_passage():
		if _player.global_position.distance_to(_station_port_world_pos()) < 8.0:
			_return_to_shuttle()
			return
	if target != null:
		var fuel_node: Node = target
		while fuel_node != null:
			if fuel_node.has_meta("target_id") and String(fuel_node.get_meta("target_id")) == "fuel_pump":
				_refuel()
				return
			fuel_node = fuel_node.get_parent()
	# G3 proximity fallback: on EVA near the KESTREL-2 module, T works
	# even when the aim ray misses the module (its collider is Fix C's
	# scene work). Only when the module is the current objective.
	if _eva != null and bool(_eva.call("is_eva_active")):
		var module_node: Node3D = _module_node()
		if module_node != null:
			var mission_manager0: Node = get_node_or_null("/root/MissionManager")
			if mission_manager0 != null:
				var objective0: Dictionary = mission_manager0.call("get_current_objective")
				if String(objective0.get("target_id", "")) == "kestrel2_unit" and _player.global_position.distance_to(module_node.global_position) <= 4.5:
					_handle_module_interact(module_node)
					return
	# G13: the robotic arm toggles from near its base in the payload
	# bay (the arm scene has no collider to aim at). No other target
	# aimed at, player within 2.5 m of the arm base.
	if target == null and _arm != null and _player.global_position.distance_to(_arm.global_position) < 2.5 and not _on_station:
		_toggle_robotic_arm()
		return
	if target == null:
		# G6 fallback: nothing aimed at, but the player faces a crew
		# member. Talk to them; otherwise there is nothing to do.
		var facing: Node = _facing_npc()
		if facing != null and facing.has_method("talk"):
			_talk_to_npc(facing)
		return
	# Held-object generic interaction (G7/M8): if the player is
	# holding the object the current objective wants inspected/used,
	# T works on the held object without dropping it.
	if _grab_system != null and bool(_grab_system.call("is_holding")):
		var held: Node = _grab_system.call("get_held_object")
		if held is Node3D and _handle_held_object_interact(held as Node3D):
			return
	# Switches: the ray may hit the spawner duplicate static body first;
	# fall back to the nearest real switch Area3D near the hit point.
	var switch_node: Node = _find_actionable(target, "switch", "toggle")
	if switch_node != null:
		switch_node.call("toggle")
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null and audio.has_method("play_sfx"):
			audio.call("play_sfx", "switch")
		_show_subtitle("Ship", "Switch toggled.")
		# Maintenance (Doc 12.6): resetting a switch clears a reported
		# external module fault.
		var game_state: Node = get_node_or_null("/root/GameState")
		if game_state != null and bool(game_state.call("get_flag", "failed_module_active", false)):
			game_state.call("set_flag", "failed_module_active", false)
			_show_subtitle("Ship", "Module fault cleared.")
		return
	var npc_node: Node = _find_npc_ancestor(target)
	if npc_node != null and npc_node.has_method("talk"):
		_talk_to_npc(npc_node)
		return
	if target.has_meta("board") or _has_ancestor_with_meta(target, "board"):
		_clear_board_filter()
		_mode = GameMode.BOARD
		_set_player_active(false)
		_ui.show_mission_board()
		_hook_board_closed()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_complete_objective_if_current("check_board", "use", "mission_board")
		return
	if target.has_meta("console_id") or _has_ancestor_with_meta(target, "console_id"):
		_open_travel_picker(target)
		return
	# Cycle 2 NB-2: the comms console wins over a cabin activity
	# volume even when the ray's first hit is the activity area
	# (the old SpeakerArea fully contained the console). The console
	# check runs before the activity check in both dispatch and prompt.
	if _comms_console_aimed(target):
		_handle_comms_console()
		return
	var activity_node: Node = _find_activity_node(target)
	if activity_node != null:
		_do_cabin_activity(String(activity_node.get_meta("activity")), activity_node)
		return
	if target.is_in_group("mission_object"):
		if target.has_meta("module_id") and String(target.get_meta("module_id")) == "kestrel2_unit":
			_handle_module_interact(target)
			return
		_handle_generic_target_interact(target)
		return
	if target.has_meta("log_id"):
		_read_log(target)
		return
	if _handle_generic_target_interact(target):
		return
	if target.has_meta("oz_static_kind") and String(target.get_meta("oz_static_kind")) == "nav_display":
		_open_travel_picker(target)
		return
	if target.has_meta("oz_static_kind") and String(target.get_meta("oz_static_kind")) == "comms_console":
		_handle_comms_console()
		return


func _return_to_shuttle() -> void:
	# M5: the docking transfer back to the shuttle airlock, taken
	# from near the station port after a visit. The hatch leg
	# (deck <-> port) is flown through the passage; this hop
	# covers only the 400 m travel gap between the two craft.
	_on_station = false
	_station_visited = false
	_start_transit(AIRLOCK_POS)


func _in_station_passage() -> bool:
	# M5: the player is inside the transfer-tunnel volume
	# (station-local box around the bore), whatever _on_station
	# says. The passage node owns the same test; fall back to the
	# station live position so the check works even if the
	# passage failed to build.
	if _player == null:
		return false
	if _passage != null and _passage.has_method("is_in_passage"):
		return bool(_passage.call("is_in_passage", _player.global_position))
	var base: Vector3 = _station_live_position("meridian_station")
	if base == Vector3.INF:
		return false
	var local: Vector3 = _player.global_position - base
	return local.x > 2.9 and local.x < 5.1 and local.y > -0.1 and local.y < 2.8 and local.z > -17.0 and local.z < 7.35


func _update_passage_state() -> void:
	# M5: deck presence is positional, from the passage. Entering
	# the deck box out of the tunnel sets _on_station (with the
	# arrival line and pending discoveries); floating back out
	# through the hatch clears it. A position set directly into
	# the deck (harness, screenshots) does not flip the flag.
	if _player == null or _transit_active:
		return
	var in_passage: bool = _in_station_passage()
	var in_deck: bool = _inside_station_deck()
	if in_deck and not _on_station and _was_in_passage:
		_on_station = true
		_station_visited = true
		_show_subtitle("Ship", "You are aboard Meridian Station.")
		_deliver_pending_discovery()
	elif _on_station and in_passage and not in_deck:
		_on_station = false
		_show_subtitle("Ship", "Back in the transfer tunnel.")
	_was_in_passage = in_passage


func _passage_door_id_for(target: Node) -> String:
	# M5: walk up from the aimed node for a passage_door meta
	# (mouth leaf/area, or the HatchPanel deck door).
	var probe: Node = target
	while probe != null:
		if probe.has_meta("passage_door"):
			return String(probe.get_meta("passage_door"))
		probe = probe.get_parent()
	return ""


func _passage_door_open(door_id: String) -> bool:
	if _passage == null or not _passage.has_method("is_door_open"):
		return false
	if door_id == "mouth":
		return bool(_passage.call("is_door_open", "mouth_left"))
	return bool(_passage.call("is_door_open", door_id))


func _toggle_passage_door(door_id: String) -> bool:
	if _passage == null:
		return false
	if door_id == "mouth":
		var opening: bool = not _passage_door_open("mouth")
		if opening and not bool(_docked.get("meridian_station", false)) and not _in_station_passage() and not _on_station:
			_show_subtitle("Ship", "Dock at the port first. The tunnel hatch stays shut until the shuttle is docked.")
			return false
		return bool(_passage.call("toggle_mouth_doors"))
	if door_id == "deck":
		return bool(_passage.call("toggle_door", "deck"))
	return false


func _station_deck_position() -> Vector3:
	# T13: the deck target is computed from the live station node, not
	# a static offset, so rail drift (where it applies) cannot strand
	# the transit target away from the deck.
	# Cycle 3 (V3): the deck floor top is at local y = 0, so the
	# transit eye height is 1.0 m above the floor, with crew boots
	# on the floor below.
	return _station_live_position("meridian_station") + Vector3(4, 1.0, 10)


func _station_live_position(location_id: String) -> Vector3:
	if _world != null and _world.has_method("get_loaded_location"):
		var node: Node = _world.call("get_loaded_location", location_id)
		if node is Node3D:
			return (node as Node3D).global_position
	if _world != null:
		return _world.call("get_location_offset", location_id)
	return Vector3.INF


func _hatch_panel_node() -> Node3D:
	var station: Node = null
	if _world != null and _world.has_method("get_loaded_location"):
		station = _world.call("get_loaded_location", "meridian_station")
	if station == null:
		return null
	return station.find_child("HatchPanel", true, false) as Node3D


func _module_node() -> Node3D:
	for node in get_tree().get_nodes_in_group("mission_object"):
		if node is Node3D and node.has_meta("module_id") and String(node.get_meta("module_id")) == "kestrel2_unit":
			return node as Node3D
	return null


func _handle_held_object_interact(held: Node3D) -> bool:
	# G7: inspecting/using the held object for the current objective
	# without dropping it (the Lost Cargo inspect-then-grab trap).
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return false
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return false
	if not String(objective.get("type", "")) in ["inspect", "repair", "use", "calibrate", "custom"]:
		return false
	var ids: Array = _collect_target_ids(held)
	var target_id: String = String(objective.get("target_id", ""))
	if ids.has(target_id) or ids.has(String(objective.get("id", ""))):
		return _handle_generic_target_interact(held)
	return false


func _hook_board_closed() -> void:
	# G1: the board's `closed` signal has no listener in UIManager.
	# Main owns the game mode, so main connects it here (once) and
	# restores PLAYING on Close.
	if _ui == null:
		return
	for node in _ui.get_children():
		if node != null and node.has_signal("closed") and not node.is_connected("closed", _on_board_closed):
			node.connect("closed", _on_board_closed)


func _on_board_closed() -> void:
	# G1: Close returns to PLAYING, reactivates the player, shows the
	# HUD. No softlock, whether or not a mission was accepted.
	# U21: Esc closed the board during input dispatch; the same
	# press must not re-pause when _process runs this frame.
	if _mode == GameMode.BOARD:
		_pause_edge_suppressed = true
	_clear_board_filter()
	_mode = GameMode.PLAYING
	_ui.show_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_player_active(true)
	_update_hud_objective()


func _clear_board_filter() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("set_flag"):
		game_state.call("set_flag", "board_filter_npc", "")


func _toggle_robotic_arm() -> void:
	# G13: arm control from the flight deck / payload bay. T near the
	# arm base toggles it. While active the player is braced (movement
	# keys drive the arm joints, per the arm script) and the arm aims
	# at the nearest payload; T again grabs, or deactivates if nothing
	# is in gripper reach. The arm camera (X) shows the work up close.
	if _arm == null or not _arm.has_method("set_arm_active"):
		return
	_arm_active = not _arm_active
	_arm.call("set_arm_active", _arm_active)
	if _arm_active:
		_set_player_active(false)
		_show_subtitle("Ship", "Robotic arm active. Use movement keys to drive the joints; %s grabs the nearest payload, %s again releases control." % [_bound_key("interact"), _bound_key("interact")])
	else:
		_set_player_active(true)
		_show_subtitle("Ship", "Robotic arm parked.")


func _handle_arm_interact() -> void:
	# While the arm is active: T releases a held payload, else grabs
	# with the gripper when a payload is in reach, else parks the arm.
	if _arm != null and _arm.has_method("get_held") and _arm.call("get_held") != null:
		if _arm.has_method("release_payload"):
			_arm.call("release_payload")
		_show_subtitle("Ship", "Arm released the payload.")
		return
	if _arm != null and _arm.has_method("grab_payload"):
		if bool(_arm.call("grab_payload")):
			_show_subtitle("Ship", "Arm holding payload. Move the arm to carry it; %s releases it, %s again parks the arm." % [_bound_key("interact"), _bound_key("interact")])
			return
	_toggle_robotic_arm()


func _arm_nearest_payload() -> Node3D:
	if _arm == null or not _arm.has_method("get_end_effector_position"):
		return null
	var origin: Vector3 = _arm.call("get_end_effector_position")
	var best: Node3D = null
	var best_dist: float = 8.0
	for node in get_tree().get_nodes_in_group("physics_object"):
		if node is Node3D:
			var state: Variant = (node as Node3D).get("state")
			if state != null and String(state) != "loose" and String(state) != "damaged":
				continue
			var dist: float = (node as Node3D).global_position.distance_to(origin)
			if dist < best_dist:
				best_dist = dist
				best = node as Node3D
	return best


func _find_activity_node(target: Node3D) -> Node:
	var current: Node = target
	while current != null:
		if current.has_meta("activity"):
			return current
		current = current.get_parent()
	return null


func _comms_console_body() -> Node3D:
	# The comms console is a spawned StaticBody3D named
	# "comms_console" (object_spawner, data/physics_objects.json).
	for node in get_tree().get_nodes_in_group("interactable"):
		if node is Node3D and node.has_meta("oz_static_kind") and String(node.get_meta("oz_static_kind")) == "comms_console":
			return node as Node3D
	return null


func _comms_console_aimed(target: Node3D) -> bool:
	# True when the aim ray is on the console body itself, or on a
	# volume whose centre sits on the console (an activity area
	# overlapping the console must not swallow the console). The
	# 1.0 m target-centre test keeps a genuinely separate activity
	# volume (the relocated SpeakerArea, ~2.8 m away) from matching.
	if target == null:
		return false
	if target.has_meta("oz_static_kind") and String(target.get_meta("oz_static_kind")) == "comms_console":
		return true
	if _has_ancestor_with_meta(target, "oz_static_kind"):
		var current: Node = target
		while current != null:
			if current.has_meta("oz_static_kind") and String(current.get_meta("oz_static_kind")) == "comms_console":
				return true
			current = current.get_parent()
	var console: Node3D = _comms_console_body()
	if console == null or _player == null:
		return false
	if _player.global_position.distance_to(console.global_position) > 3.0:
		return false
	return target.global_position.distance_to(console.global_position) <= 1.0


func _activities_data() -> Dictionary:
	if FileAccess.file_exists("res://data/activities.json"):
		var file: FileAccess = FileAccess.open("res://data/activities.json", FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Dictionary:
				return parsed
	return {}


func _do_cabin_activity(activity_id: String, _node: Node) -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	var data: Dictionary = _activities_data()
	var activities: Array = data.get("activities", [])
	var activity: Dictionary = {}
	for entry in activities:
		if entry is Dictionary and String(entry.get("id", "")) == activity_id:
			activity = entry
	match activity_id:
		"eat", "drink":
			var consumes: Array = activity.get("consumes", [])
			var consumed: String = _consume_object(consumes)
			if consumed.is_empty():
				_show_subtitle("Ship", "Nothing loose to use. Check the stores.")
				return
			if game_state != null and game_state.has_method("add_buff"):
				game_state.call("add_buff", String(activity.get("buff", "")), float(activity.get("buff_seconds", 60.0)))
			_show_subtitle("Ship", "You %s. %s" % ["eat" if activity_id == "eat" else "drink", _display_name_for_id(consumed)])
		"rest":
			if game_state != null and game_state.has_method("add_buff"):
				game_state.call("add_buff", "rested", 120.0)
			_show_subtitle("Ship", "You rest in the bunk for a while. Steady hands.")
		"exercise":
			if game_state != null and game_state.has_method("add_buff"):
				game_state.call("add_buff", "warmed_up", 90.0)
			if game_state != null:
				game_state.call("set_flag", "exercised", true)
			_show_subtitle("Ship", "A short session on the bike. You feel warmed up.")
		"organise":
			var stored_count: int = 0
			if _grab_system != null and _grab_system.has_method("get_stored_count"):
				stored_count = int(_grab_system.call("get_stored_count"))
			if game_state != null:
				game_state.call("set_flag", "organised_storage", true)
			_show_subtitle("Ship", "Storage tidied. %d object(s) stored." % stored_count)
		"music":
			if game_state != null:
				var enabled: bool = not bool(game_state.get("music_enabled"))
				game_state.set("music_enabled", enabled)
				_show_subtitle("Ship", "Music " + ("on." if enabled else "off."))
				var audio: Node = get_node_or_null("/root/AudioManager")
				if audio != null and audio.has_method("set_music_enabled"):
					audio.call("set_music_enabled", enabled)
		"recordings":
			var recordings: Array = data.get("recordings", [])
			if recordings.is_empty():
				return
			# S21: the Reyes "good work on the last run" recording is
			# gated until at least one mission is complete; before
			# that it would praise a run that never happened. Skip
			# it (once per cycle) for a progress-neutral recording.
			var game_state_r: Node = get_node_or_null("/root/GameState")
			var any_done: bool = false
			if game_state_r != null and game_state_r.has_method("any_mission_completed"):
				any_done = bool(game_state_r.call("any_mission_completed"))
			var index: int = 0
			if game_state != null:
				index = int(game_state.call("get_flag", "recording_index", 0))
			var text: String = ""
			for attempt in range(recordings.size() + 1):
				text = String(recordings[(index + attempt) % recordings.size()])
				if any_done or not text.begins_with("Commander Reyes: Good work"):
					index = index + attempt
					break
			if game_state != null:
				game_state.call("set_flag", "recording_index", index + 1)
				if game_state.has_method("add_message"):
					game_state.call("add_message", "Recording", text)
			_show_subtitle("Recording", text)
			var audio2: Node = get_node_or_null("/root/AudioManager")
			if audio2 != null and audio2.has_method("play_sfx"):
				audio2.call("play_sfx", "radio_blip")
		"decorate":
			if game_state != null:
				var patches: Array = data.get("patches", ["MERIDIAN RUNNER"])
				var next_index: int = (int(game_state.get("patch_index")) + 1) % patches.size()
				game_state.set("patch_index", next_index)
				_apply_customisation()
				_show_subtitle("Ship", "Patch changed: " + String(patches[next_index]) + ".")
		"layout":
			if game_state != null:
				var next_layout: int = (int(game_state.get("cabin_layout")) + 1) % 3
				game_state.set("cabin_layout", next_layout)
				_apply_customisation()
				_show_subtitle("Ship", "Cabin layout %d of 3." % (next_layout + 1))
		"suit_accent":
			if game_state != null:
				var accents: Array = data.get("suit_accents", ["Grey"])
				var next_accent: int = (int(game_state.get("suit_accent")) + 1) % accents.size()
				game_state.set("suit_accent", next_accent)
				_apply_customisation()
				_show_subtitle("Ship", "Suit accent: " + String(accents[next_accent]) + ".")


func _consume_object(object_ids: Array) -> String:
	for object_id in object_ids:
		var node: Node3D = _find_object_by_id(String(object_id))
		if node == null:
			continue
		var state: Variant = node.get("state")
		if state != null and String(state) != "loose":
			continue
		if node.has_method("on_stored"):
			node.call("on_stored")
		var game_state: Node = get_node_or_null("/root/GameState")
		if game_state != null:
			game_state.call("set_flag", "consumed_" + String(object_id), true)
		_register_object_state(node, "stored")
		return String(object_id)
	return ""


func _apply_customisation() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null:
		return
	var shuttle: Node = find_child("ShuttleInterior", true, false)
	if shuttle == null:
		return
	var data: Dictionary = _activities_data()
	var patches: Array = data.get("patches", ["MERIDIAN RUNNER"])
	var patch_label: Node = shuttle.find_child("PatchLabel", true, false)
	if patch_label != null and patch_label.has_method("set_text"):
		patch_label.call("set_text", String(patches[int(game_state.get("patch_index")) % patches.size()]))
	var layouts: Array = [
		{"table": Vector3(0, -0.2, 1.2), "stool1": Vector3(-0.7, -0.85, 1.2), "stool2": Vector3(0.7, -0.85, 1.2)},
		{"table": Vector3(-1.5, -0.2, 1.2), "stool1": Vector3(-1.5, -0.85, 0.6), "stool2": Vector3(-1.5, -0.85, 1.8)},
		{"table": Vector3(0, -0.2, 0.2), "stool1": Vector3(-0.7, -0.85, 0.2), "stool2": Vector3(0.7, -0.85, 0.2)},
	]
	var layout: Dictionary = layouts[int(game_state.get("cabin_layout")) % layouts.size()]
	for node_name in ["table", "stool1", "stool2"]:
		var node: Node = shuttle.find_child("TableTop" if node_name == "table" else ("Stool1" if node_name == "stool1" else "Stool2"), true, false)
		if node is Node3D:
			(node as Node3D).position = layout[node_name]
	# Photo frames show the two most recent saved photos, if any.
	var frames: Array = ["PhotoFrame1", "PhotoFrame2"]
	var photos: Variant = game_state.get("photo_log")
	if photos is Array:
		var with_files: Array = []
		for entry in (photos as Array):
			if entry is Dictionary and not String(entry.get("file", "")).is_empty():
				with_files.append(entry)
		for i in frames.size():
			var frame: Node = shuttle.find_child(frames[i], true, false)
			if frame is Node3D and i < with_files.size():
				var file_path: String = String((with_files[with_files.size() - 1 - i] as Dictionary).get("file", ""))
				if FileAccess.file_exists(file_path):
					var image: Image = Image.load_from_file(file_path)
					if image != null and not image.is_empty():
						var material: StandardMaterial3D = StandardMaterial3D.new()
						material.albedo_texture = ImageTexture.create_from_image(image)
						material.roughness = 0.6
						(frame as MeshInstance3D).set_surface_override_material(0, material)
	# Storage Rack upgrade (Doc 11.5): show the extra rack if owned.
	var rack: Node = shuttle.find_child("StorageRackExtra", true, false)
	if rack is Node3D and game_state.has_method("has_upgrade"):
		(rack as Node3D).visible = bool(game_state.call("has_upgrade", "storage_rack"))
	# Suit accent is now visible: the first-person arms and the
	# external suit both tint with the chosen accent colour.
	var accent: Color = _suit_accent_color()
	var view_arms: Node = null
	if _player != null:
		view_arms = _player.get_node_or_null("Camera3D/ViewArms")
	if view_arms != null and view_arms.has_method("set_accent"):
		view_arms.call("set_accent", accent)
	if _external_suit != null and _external_suit.has_method("set_accent"):
		_external_suit.call("set_accent", accent)


func _find_actionable(target: Node3D, group: String, method: String) -> Node:
	var current: Node = target
	while current != null:
		if current.is_in_group(group) and current.has_method(method):
			return current
		current = current.get_parent()
	var near: Node3D = _nearest_in_group(group, 1.0, target.global_position)
	if near != null and near.has_method(method):
		return near
	return null


func _find_npc_ancestor(target: Node3D) -> Node:
	# G6: talk only when the ray actually hits the NPC (or an ancestor
	# of the hit node). The proximity fallback is gone from here; the
	# facing fallback lives in _facing_npc() and runs only when the
	# ray hits nothing at all.
	if target == null:
		return null
	var current: Node = target
	while current != null:
		if current.is_in_group("npc") and current.has_method("talk"):
			return current
		current = current.get_parent()
	return null


func _open_travel_picker(_target: Node3D) -> void:
	var choices: Array = ["Meridian Station", "Kestrel Hauler", "Satellite Worksite", "Debris Field", "Derelict Asset", "Work Platform"]
	_dialogue_npc = null
	_dialogue_data = {"kind": "travel"}
	_mode = GameMode.DIALOGUE
	_set_player_active(false)
	# Vehicle status (Doc 12.6): fuel, dock state, and cargo prep.
	# G10: the route cost for each destination is shown before any
	# fuel is charged (the charge lands on arrival, in _on_docked).
	var game_state: Node = get_node_or_null("/root/GameState")
	var status: String = ""
	if game_state != null:
		status = " Fuel %.0f. Docked: %s. Cargo prepped: %s." % [float(game_state.get("fuel")), "yes" if bool(_docked.get("meridian_station", false)) else "no", "yes" if bool(game_state.call("get_flag", "cargo_prepped", false)) else "no"]
		var cost_parts: Array = []
		var dest_ids: Array = ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]
		for dest_id in dest_ids:
			var dest_pos: Vector3 = _station_live_position(String(dest_id))
			if dest_pos != Vector3.INF:
				cost_parts.append(_display_name_for_id(String(dest_id)) + " %.0f" % clampf(_player.global_position.distance_to(dest_pos) / 25.0, 5.0, 40.0))
		if not cost_parts.is_empty():
			status += " Route costs (charged on arrival): " + ", ".join(cost_parts) + "."
	_ui.show_dialogue({"speaker": "Navigation", "text": "Set a route. Fly there in 6DoF and dock at the port." + status, "choices": choices})
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _is_signal_decision_pending(npc_node: Node) -> bool:
	# S7: the Unusual Signal report step is a decision, not a plain
	# talk. It is pending when the mission is active, the current
	# objective is report_okafor, the NPC is Okafor, and no decision
	# has been stored yet.
	if npc_node == null or String(npc_node.get("npc_id")) != "okafor":
		return false
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return false
	if String(mission_manager.call("get_current_mission_id")) != "unusual_signal":
		return false
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if String(objective.get("id", "")) != "report_okafor":
		return false
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("get_flag"):
		return String(game_state.call("get_flag", "signal_decision", "")) == ""
	return true


func _talk_to_npc(npc_node: Node) -> void:
	# S7 decision: at the report step, Okafor's dialogue is the three
	# decision choices, and the talk objective completes only when a
	# choice is picked (in _on_dialogue_choice), not on talk().
	if _is_signal_decision_pending(npc_node):
		var mission_manager_d: Node = get_node_or_null("/root/MissionManager")
		var options: Array = []
		if mission_manager_d != null:
			var mission_d: Dictionary = mission_manager_d.call("get_mission", "unusual_signal")
			options = mission_d.get("decision_options", [])
		var choices: Array = []
		for option in options:
			if option is Dictionary:
				choices.append(String(option.get("text", "")))
		if choices.is_empty():
			choices = ["Tell Reyes and Okafor everything", "Tell Okafor only", "Log it quietly"]
		_dialogue_npc = npc_node
		_dialogue_data = {"kind": "signal_decision", "npc_id": "okafor", "choices": choices}
		_mode = GameMode.DIALOGUE
		_set_player_active(false)
		_ui.show_dialogue({"speaker": "Dr. Okafor", "text": "So. The derelict, the logs, the signal. What do we tell the station?", "choices": choices})
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	var data: Dictionary = npc_node.call("talk")
	_dialogue_npc = npc_node
	_dialogue_data = data
	_mode = GameMode.DIALOGUE
	_set_player_active(false)
	var speaker: String = String(data.get("name", "Crew"))
	var text: String = String(data.get("greeting", ""))
	var choices: Array = []
	var job: String = String(data.get("job_offer", ""))
	if job != "":
		choices.append(job)
	var help: String = String(data.get("help", ""))
	if help != "":
		choices.append(help)
	choices.append("Goodbye")
	_ui.show_dialogue({"speaker": speaker, "text": text, "choices": choices})
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# S14/S6: pending completion/discovery lines are spoken as
	# subtitles when the conversation opens (the dialogue box shows
	# only the greeting). Pending flags were consumed by talk().
	var completion_line: String = String(data.get("completion_line", ""))
	if not completion_line.is_empty():
		_show_subtitle(speaker, completion_line)
	var discovery_line: String = String(data.get("discovery_line", ""))
	if not discovery_line.is_empty():
		_show_subtitle(speaker, discovery_line)
	_complete_talk_objective(npc_node)


func _on_dialogue_cancelled() -> void:
	# U21: Esc in a dialogue backs out. No route is set and no
	# choice is applied; _close_dialogue restores play.
	if _mode == GameMode.DIALOGUE:
		_close_dialogue()


func _on_dialogue_choice(index: int) -> void:
	if _dialogue_data.get("kind", "") == "pending_mission":
		var mission_id: String = String(_dialogue_data.get("mission_id", "a_loose_end"))
		var mission_manager_p: Node = get_node_or_null("/root/MissionManager")
		if index == 0 and mission_manager_p != null:
			_close_dialogue()
			mission_manager_p.call("start_mission", mission_id)
			_update_hud_objective()
			return
		_show_subtitle("Mission Control", "A Loose End stays on the mission board.")
		_close_dialogue()
		return
	if _dialogue_data.get("kind", "") == "signal_decision":
		_apply_signal_decision(index)
		return
	if _dialogue_data.get("kind", "") == "travel":
		var ids: Array = ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]
		if index >= 0 and index < ids.size():
			_set_nav_target(str(ids[index]))
		_close_dialogue()
		return
	if _dialogue_npc != null:
		if index == 0 and String(_dialogue_data.get("job_offer", "")) != "":
			# S20: the NPC acknowledges the choice, and the board
			# opens filtered to that NPC's jobs (hook in
			# MissionManager; the board display is Fix B's). Chen
			# never opens a board she cannot fill.
			var npc_id: String = String(_dialogue_npc.get("npc_id"))
			var npc_name: String = String(_dialogue_data.get("name", "Crew"))
			_show_subtitle(npc_name, "Let me show you what I need.")
			var mission_manager_j: Node = get_node_or_null("/root/MissionManager")
			var jobs: Array = []
			if mission_manager_j != null and mission_manager_j.has_method("get_npc_jobs"):
				jobs = mission_manager_j.call("get_npc_jobs", npc_id)
			if npc_id == "chen" and jobs.is_empty():
				_show_subtitle("Chen", "I have no errand ready yet. Check the board later, or ask the crew.")
				_close_dialogue()
				return
			var game_state_j: Node = get_node_or_null("/root/GameState")
			if jobs.is_empty():
				if game_state_j != null:
					game_state_j.call("set_flag", "board_filter_npc", "")
				_show_subtitle(npc_name, "Nothing specific from me right now. Here is the full board.")
			else:
				if game_state_j != null:
					game_state_j.call("set_flag", "board_filter_npc", npc_id)
			_mode = GameMode.BOARD
			_set_player_active(false)
			if _ui != null and _ui.has_method("hide_dialogue"):
				_ui.call("hide_dialogue")
			_ui.show_mission_board()
			_hook_board_closed()
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			return
		if index == 1 and String(_dialogue_data.get("help", "")) != "":
			_show_subtitle(String(_dialogue_data.get("name", "Crew")), String(_dialogue_data.get("help", "")))
			if _dialogue_npc != null:
				var game_state: Node = get_node_or_null("/root/GameState")
				if game_state != null and game_state.has_method("add_trust"):
					game_state.call("add_trust", String(_dialogue_npc.get("npc_id")), 1)
	_close_dialogue()


func _apply_signal_decision(index: int) -> void:
	# S7: store the decision, set the report flags the discovery
	# gates read, then complete the report objective. Each choice has
	# a distinct follow-up, applied at mission completion.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var decision_ids: Array = ["tell_all", "okafor_only", "log_quietly"]
	var decision_id: String = String(decision_ids[clampi(index, 0, decision_ids.size() - 1)])
	if mission_manager != null:
		var mission: Dictionary = mission_manager.call("get_mission", "unusual_signal")
		var options: Array = mission.get("decision_options", [])
		if index >= 0 and index < options.size() and options[index] is Dictionary:
			decision_id = String((options[index] as Dictionary).get("id", decision_id))
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("set_flag"):
		game_state.call("set_flag", "signal_decision", decision_id)
		match decision_id:
			"tell_all":
				game_state.call("set_flag", "signal_reported", true)
				game_state.call("set_flag", "signal_reported_to_station", true)
			"okafor_only":
				game_state.call("set_flag", "signal_reported", true)
				game_state.call("set_flag", "signal_reported_to_station", false)
			"log_quietly":
				game_state.call("set_flag", "signal_reported", false)
				game_state.call("set_flag", "signal_reported_to_station", false)
				game_state.call("set_flag", "signal_logged_quietly", true)
	_close_dialogue()
	if mission_manager != null:
		var objective: Dictionary = mission_manager.call("get_current_objective")
		if String(objective.get("id", "")) == "report_okafor":
			mission_manager.call("complete_objective", "report_okafor")


func _close_dialogue() -> void:
	if _mode == GameMode.DIALOGUE:
		# U21: Esc closed this dialogue during input dispatch; the
		# same press must not re-pause when _process runs this frame.
		_pause_edge_suppressed = true
	if _dialogue_npc != null and _dialogue_npc.has_method("end_talk"):
		_dialogue_npc.call("end_talk")
	_dialogue_npc = null
	_dialogue_data = {}
	if _ui != null and _ui.has_method("hide_dialogue"):
		_ui.call("hide_dialogue")
	_mode = GameMode.PLAYING
	_ui.show_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_player_active(true)


func _on_mission_accepted(mission_id: String) -> void:
	# Accepting from the board clears any pending auto-start offer
	# and any NPC board filter (S15/S20).
	_pending_mission = ""
	_pending_timer = 0.0
	_clear_board_filter()
	_show_subtitle("Mission Control", "Mission accepted: " + _display_name_for_id(mission_id))
	_update_hud_objective()
	_mode = GameMode.PLAYING
	_ui.show_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_player_active(true)


func _refuel() -> void:
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null:
		return
	if not bool(_docked.get("meridian_station", false)):
		_show_subtitle("Ship", "Refuel only while docked at Meridian Station.")
		return
	game_state.set("fuel", 100.0)
	_show_subtitle("Ship", "Fuel tanks full.")
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("save_game"):
		save_system.call("save_game")


func _set_nav_target(location_id: String) -> void:
	# G10/T19: fuel is charged for travel actually undertaken, never
	# silently on route set or mission completion. Setting a route
	# shows the cost first and stores it as pending; the charge lands
	# once, on docking at the destination (_on_docked). Re-setting
	# the same or another route replaces the pending cost instead of
	# charging again. Unknown destinations are rejected before any
	# charge or flag.
	if not _is_known_destination(location_id):
		_show_subtitle("Navigation", "Unknown destination: " + _display_name_for_id(location_id) + ". No route set, no fuel charged.")
		return
	_nav_target = location_id
	if _world != null:
		_nav_target_pos = _station_live_position(location_id)
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		var cost: float = clampf(_player.global_position.distance_to(_nav_target_pos) / 25.0, 5.0, 40.0)
		var fuel: float = float(game_state.get("fuel"))
		if fuel < cost:
			_nav_target = ""
			_route_cost = 0.0
			_show_subtitle("Navigation", "Not enough fuel: need %.0f, have %.0f. Refuel at the station pump." % [cost, fuel])
			return
		_route_cost = cost
		game_state.call("set_flag", "travelling", true)
		game_state.call("set_flag", "nav_target_id", location_id)
		game_state.call("set_flag", "nav_cost_pending", cost)
	_complete_objective_if_current("tutorial_nav", "use", "nav_console")
	_show_subtitle("Navigation", "Route set: " + _display_name_for_id(location_id) + ". Fuel cost %.0f, charged on arrival. Fly there and dock at the port." % _route_cost)


func _on_travel_requested(destination_id: String) -> void:
	_set_nav_target(destination_id)


func _eva_tether_length() -> float:
	if _eva != null and _eva.has_method("get_tether_length"):
		return float(_eva.call("get_tether_length"))
	return 12.0


func _try_airlock_interact() -> bool:
	if _player == null or _eva == null or _airlock == null:
		return false
	var near_hatch: bool = _player.global_position.distance_to(AIRLOCK_POS) < 1.8
	var near_exit: bool = _player.global_position.distance_to(EVA_EXIT_POS) < 2.2
	if _eva.call("is_eva_active"):
		if near_exit or near_hatch:
			_eva.call("end_eva")
			_player.global_position = AIRLOCK_POS
			_player.velocity = Vector3.ZERO
			_airlock.call("start_repressurise")
			_show_subtitle("Ship", "Back inside. Repressurising the airlock.")
			_complete_objective_if_current("tutorial_eva_return", "custom", "airlock")
			# T17 recovery: an O2-depleted mission failure restarts
			# at the last checkpoint once the player is safely inside.
			if _o2_fail_pending:
				_o2_fail_pending = false
				var mission_manager_r: Node = get_node_or_null("/root/MissionManager")
				if mission_manager_r != null and mission_manager_r.has_method("restart_at_checkpoint"):
					mission_manager_r.call("restart_at_checkpoint")
					_show_subtitle("Mission Control", "Mission restarted at the last checkpoint. Your suit is refilled.")
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio != null and audio.has_method("start_ambience"):
				audio.call("start_ambience", "interior")
			return true
		return false
	if not near_hatch:
		return false
	var airlock_state: String = String(_airlock.call("get_state"))
	if airlock_state == "pressurised":
		_eva.call("prepare_suit")
		_eva.call("attach_tether", _tether_anchor)
		_airlock.call("start_depressurise")
		var audio_prep: Node = get_node_or_null("/root/AudioManager")
		if audio_prep != null and audio_prep.has_method("play_sfx"):
			audio_prep.call("play_sfx", "velcro")
		_complete_objective_if_current("prep_suit", "custom", "eva_suit")
		_complete_objective_if_current("tutorial_suit_prep", "custom", "eva_suit")
		_show_subtitle("Ship", "Suit prepped, tether attached. Depressurising the airlock.")
		return true
	if airlock_state == "vacuum":
		if bool(_eva.call("start_eva")):
			_player.global_position = EVA_EXIT_POS
			_player.velocity = Vector3.ZERO
			_complete_objective_if_current("exit_airlock", "custom", "airlock")
			_complete_objective_if_current("tutorial_eva_exit", "custom", "airlock")
			_show_subtitle("Ship", "EVA. You are outside. Tether is %.0f metres. Watch your O2." % _eva_tether_length())
			var audio2: Node = get_node_or_null("/root/AudioManager")
			if audio2 != null and audio2.has_method("start_ambience"):
				audio2.call("start_ambience", "exterior")
			return true
	_show_subtitle("Ship", "Airlock is cycling. Wait for vacuum.")
	return true


func _collect_target_ids(target: Node) -> Array:
	var ids: Array = []
	var current: Node = target
	while current != null:
		for key in ["target_id", "module_id", "objective_id", "log_id"]:
			if current.has_meta(key):
				var value: String = String(current.get_meta(key))
				if not value.is_empty() and not ids.has(value):
					ids.append(value)
		if current is Node3D and (current as Node3D).name != "":
			ids.append((current as Node3D).name)
		var oid: Variant = current.get("object_id")
		if oid != null and String(oid) != "":
			ids.append(String(oid))
		current = current.get_parent()
	return ids


func _handle_generic_target_interact(target: Node3D) -> bool:
	# Generic completion for inspect / repair / use / calibrate / custom
	# objectives (Doc 09): any interactable whose metadata matches the
	# current objective's target completes it. Returns true if handled.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return false
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return false
	var objective_type: String = String(objective.get("type", ""))
	if not objective_type in ["inspect", "repair", "use", "calibrate", "custom"]:
		return false
	var target_id: String = String(objective.get("target_id", ""))
	var ids: Array = _collect_target_ids(target)
	# S12/G11: an optional objective of the current mission, used
	# while another objective is current, still counts: bonus credits,
	# marked done, never blocks or re-orders the required chain.
	if not ids.has(target_id) and not ids.has(String(objective.get("id", ""))):
		if mission_manager.has_method("get_current_mission_details"):
			var details: Dictionary = mission_manager.call("get_current_mission_details")
			for entry in details.get("objectives", []):
				if entry is Dictionary and bool(entry.get("optional", false)) and not bool(entry.get("done", false)):
					if ids.has(String(entry.get("target_id", ""))) or ids.has(String(entry.get("id", ""))):
						if String(entry.get("type", "")) in ["inspect", "repair", "use", "calibrate", "custom"]:
							if bool(mission_manager.call("complete_optional_objective", String(entry.get("id", "")))):
								_show_subtitle("Ship", "Optional objective complete: " + String(entry.get("text", "")) + " (+10 credits).")
								_update_hud_credits()
								return true
		return false
	var game_state: Node = get_node_or_null("/root/GameState")
	# G17: same-node double-press objectives get a distinct subtitle
	# and object state per step, so the second press does not read
	# like the first one repeated.
	match String(objective.get("id", "")):
		"setup_experiment":
			_show_subtitle("Ship", "Experiment set up. The kit is running; watch it, then log the result.")
			if game_state != null:
				game_state.call("set_flag", "science_kit_setup", true)
			mission_manager.call("complete_objective", String(objective.get("id", "")))
			return true
		"observe_experiment":
			_show_subtitle("Ship", "Result logged: the sample held steady. Report it to Dr. Okafor.")
			if game_state != null and bool(game_state.call("get_flag", "event_lost_experiment_active", false)):
				game_state.call("set_flag", "event_lost_experiment_active", false)
				_show_subtitle("Ship", "Experiment sample recovered.")
			mission_manager.call("complete_objective", String(objective.get("id", "")))
			return true
		"inspect_pod":
			_show_subtitle("Ship", "Pod inspected: one crew member inside, suit OK. Stabilise it next.")
			mission_manager.call("complete_objective", String(objective.get("id", "")))
			return true
		"stabilise_pod":
			_show_subtitle("Ship", "Pod stabilised: drift stopped, power holding.")
			if game_state != null:
				game_state.call("set_flag", "pod_stabilised", true)
			mission_manager.call("complete_objective", String(objective.get("id", "")))
			return true
	match objective_type:
		"inspect":
			var text: String = "Inspected."
			if target.has_meta("inspect_text"):
				text = String(target.get_meta("inspect_text"))
			elif _has_ancestor_with_meta(target, "inspect_text"):
				var current: Node = target
				while current != null:
					if current.has_meta("inspect_text"):
						text = String(current.get_meta("inspect_text"))
						break
					current = current.get_parent()
			_show_subtitle("Ship", text)
			if target_id == "science_kit" and game_state != null and bool(game_state.call("get_flag", "event_lost_experiment_active", false)):
				game_state.call("set_flag", "event_lost_experiment_active", false)
				_show_subtitle("Ship", "Experiment sample recovered.")
		"repair":
			if game_state != null:
				game_state.call("set_flag", "repaired_" + target_id, true)
			_show_subtitle("Ship", "Repaired: " + _display_name_for_id(target_id) + ".")
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio != null and audio.has_method("play_sfx"):
				audio.call("play_sfx", "repair")
			if target_id == "station_panel" and game_state != null and bool(game_state.call("get_flag", "event_station_power_issue_active", false)):
				game_state.call("set_flag", "event_station_power_issue_active", false)
				game_state.call("set_system", "power", true)
				_restore_station_light_strips()
				_show_subtitle("Ship", "Power bus reset. Station lights back.")
		"use":
			_show_subtitle("Ship", "Used: " + _display_name_for_id(target_id) + ".")
			var audio2: Node = get_node_or_null("/root/AudioManager")
			if audio2 != null and audio2.has_method("play_sfx"):
				audio2.call("play_sfx", "click")
		"calibrate":
			_show_subtitle("Camera", "Calibrated on the target.")
		"custom":
			_show_subtitle("Ship", "Done: " + String(objective.get("text", "")))
	mission_manager.call("complete_objective", String(objective.get("id", "")))
	return true


func _restore_station_light_strips() -> void:
	for node in get_tree().get_nodes_in_group("station_light_strip"):
		if node is Node3D:
			(node as Node3D).visible = true
	for node_name in ["WindowStripSocial", "WindowStripCommand"]:
		var node: Node = find_child(node_name, true, false)
		if node is Node3D:
			(node as Node3D).visible = true


func _read_log(target: Node) -> void:
	var log_id: String = String(target.get_meta("log_id"))
	var text: String = String(target.get_meta("log_text", "Old log. Hard to read."))
	_show_subtitle("Ship log", text)
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		if game_state.has_method("add_message"):
			game_state.call("add_message", "Ship log", text)
		if game_state.has_method("add_discovery"):
			game_state.call("add_discovery", log_id)
		if game_state.has_method("record_discovery"):
			# S19: the derelict log text is stored as a readable
			# discovery for the Discoveries view (Fix B display).
			game_state.call("record_discovery", log_id, text)
		game_state.call("set_flag", "read_" + log_id, true)
		if log_id.begins_with("derelict_log"):
			# S19: the vessel is named on first log read. Its name is
			# fictional, from the Unusual Signal briefing.
			if not bool(game_state.call("get_flag", "derelict_named", false)):
				game_state.call("set_flag", "derelict_named", true)
				_show_subtitle("Ship", "The vessel is the derelict survey vessel Meridian Star.")
		var read_count: int = 0
		for i in [1, 2, 3]:
			if bool(game_state.call("get_flag", "read_derelict_log_" + str(i), false)):
				read_count += 1
		if read_count >= 3:
			_complete_objective_if_current("inspect_logs", "inspect", "derelict_log")


func _handle_module_interact(target: Node3D) -> void:
	if _eva == null or not bool(_eva.call("is_eva_active")):
		_show_warning("EVA required. Use the airlock hatch inside the shuttle.")
		return
	if _player.global_position.distance_to(target.global_position) > 3.0 and not (_eva.has_method("get_replace_range") and _player.global_position.distance_to(target.global_position) <= float(_eva.call("get_replace_range"))):
		_show_warning("Too far from the module. Move closer.")
		return
	if _inspected_kestrel:
		if bool(_eva.call("replace_module", target)):
			_show_subtitle("Ship", "Module replaced. KESTREL-2 is back online.")
			var audio: Node = get_node_or_null("/root/AudioManager")
			if audio != null and audio.has_method("play_sfx"):
				audio.call("play_sfx", "repair")
		else:
			_show_warning("Module replacement failed. Stay within 3 metres.")
	else:
		_inspected_kestrel = true
		var game_state: Node = get_node_or_null("/root/GameState")
		if game_state != null:
			game_state.call("set_flag", "inspected_kestrel2_unit", true)
		_show_subtitle("Ship", "Module inspected: failed unit confirmed. Press %s again to replace it." % _bound_key("interact"))
		_complete_objective_if_current("inspect_unit", "inspect", "kestrel2_unit")
		# S13 tool-kit effect (Doc 11.5), by upgrade OR by Park's
		# equipment trust threshold: one press inspects AND replaces.
		if _park_equipment_granted():
			if bool(_eva.call("replace_module", target)):
				_show_subtitle("Ship", "Park trusts your EVA work: module replaced in the same pass.")
				var audio2: Node = get_node_or_null("/root/AudioManager")
				if audio2 != null and audio2.has_method("play_sfx"):
					audio2.call("play_sfx", "repair")


func _park_equipment_granted() -> bool:
	# S13: the Tool Kit upgrade, or Park's equipment trust threshold
	# (trust_effects in npc.gd), grants the one-press module replace.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null and game_state.has_method("has_upgrade") and bool(game_state.call("has_upgrade", "tool_kit")):
		return true
	for node in get_tree().get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == "park" and node.has_method("trust_effects"):
			return bool((node.call("trust_effects") as Dictionary).get("equipment_granted", false))
	return false


func _take_photo() -> void:
	if _photo == null:
		return
	var facing_earth: bool = _player.global_transform.basis.z.dot((EARTH_POS - _player.global_position).normalized()) < -0.3
	var label: String = "Earth view" if facing_earth else "Cabin photo"
	var location: String = "EVA" if (_eva != null and bool(_eva.call("is_eva_active"))) else "Meridian Runner"
	_photo.call("capture_photo", label, location)
	_show_subtitle("Camera", "Photo saved: " + label)
	_complete_photo_objective()
	# S12: the optional A Loose End camera test also counts on any
	# photo, with its bonus, while another objective is current.
	var mission_manager_p: Node = get_node_or_null("/root/MissionManager")
	if mission_manager_p != null and mission_manager_p.has_method("complete_optional_objective"):
		if bool(mission_manager_p.call("complete_optional_objective", "check_camera")):
			_update_hud_credits()


func _photo_target_position(target_id: String) -> Vector3:
	match target_id:
		"earth":
			return EARTH_POS
		"meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform":
			return _reach_position(target_id)
		"any", "":
			return Vector3.INF
	var node: Node3D = _find_object_by_id(target_id)
	if node != null:
		return node.global_position
	for candidate in get_tree().get_nodes_in_group("mission_object"):
		if candidate is Node3D and candidate.has_meta("object_id") and String(candidate.get_meta("object_id")) == target_id:
			return (candidate as Node3D).global_position
		if candidate is Node3D and candidate.has_meta("objective_id") and String(candidate.get_meta("objective_id")) == target_id:
			return (candidate as Node3D).global_position
	return Vector3.INF


func _photo_framing_angle_deg(target_pos: Vector3) -> float:
	if target_pos == Vector3.INF:
		return 0.0
	var to_target: Vector3 = (target_pos - _player.global_position).normalized()
	var forward: Vector3 = (-_player.global_transform.basis.z).normalized()
	return rad_to_deg(acos(clampf(forward.dot(to_target), -1.0, 1.0)))


func _photo_framing_limit_deg() -> float:
	# Camera System upgrade (Doc 11.5): wider framing tolerance.
	# Photography skill (Doc 11.3, level 2+): steadier framing.
	var limit: float = 25.0
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		if game_state.has_method("has_upgrade") and bool(game_state.call("has_upgrade", "camera_system")):
			limit += 15.0
		var skills: Variant = game_state.get("skills")
		if skills is Dictionary and int(skills.get("photo", 0)) >= 2:
			limit += 10.0
	return limit


func _check_objectives(delta: float) -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return
	var objective_id: String = String(objective.get("id", ""))
	var objective_type: String = String(objective.get("type", ""))
	var target_id: String = String(objective.get("target_id", ""))
	# U13: tutorial gates. The latches reset whenever the current
	# objective changes, so a drift or handrail touch from an
	# earlier objective cannot complete these.
	if objective_id != _current_objective_id:
		_current_objective_id = objective_id
		_drifted_once = false
		_touched_handrail = false
		_stop_timer = 0.0
	if objective_id == "stop_drift" and _player.velocity.length() > 0.5:
		_drifted_once = true
	if objective_id == "handrail_traverse" and _player != null and _nearest_in_group("handrail", 1.2, _player.global_position) != null:
		_touched_handrail = true
	match objective_id:
		"look_around":
			var yaw_pitch: Vector2 = Vector2(_player.rotation.y, _player.rotation.x)
			_look_total += yaw_pitch.distance_to(_last_yaw_pitch)
			_last_yaw_pitch = yaw_pitch
			if _look_total > 0.6:
				mission_manager.call("complete_objective", objective_id)
		"push_off":
			if _pushed_off_done:
				mission_manager.call("complete_objective", objective_id)
		"stop_drift":
			# U13: stopping only counts after actually drifting.
			if _drifted_once and _player.velocity.length() < 0.15:
				_stop_timer += delta
				if _stop_timer > 0.5:
					mission_manager.call("complete_objective", objective_id)
					_stop_timer = 0.0
			else:
				_stop_timer = 0.0
	if objective_type == "reach":
		var target_pos: Vector3 = _reach_position(target_id)
		# G9: location targets use a 20 m approach/port volume around
		# the LIVE location centre (the docking port sits 16 m out
		# and the deck ~11 m); object targets keep the 6 m radius.
		var reach_radius: float = 6.0
		if target_id in ["meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform"]:
			reach_radius = 20.0
		if target_pos != Vector3.INF and _player.global_position.distance_to(target_pos) < reach_radius:
			mission_manager.call("complete_objective", objective_id)
		elif target_id == "flight_deck" and _player.global_position.z < -2.0:
			mission_manager.call("complete_objective", objective_id)
		# U13: handrail_traverse completes only after handrail
		# contact AND reaching the middeck.
		elif target_id == "middeck" and _player.global_position.z > 0.5 and (objective_id != "handrail_traverse" or _touched_handrail):
			mission_manager.call("complete_objective", objective_id)
		elif target_id == "airlock" and _player.global_position.x > 2.2:
			mission_manager.call("complete_objective", objective_id)
		else:
			var target_obj: Node3D = _find_object_by_id(target_id)
			if target_obj != null and _player.global_position.distance_to(target_obj.global_position) < 3.0:
				mission_manager.call("complete_objective", objective_id)
	if objective_type == "dock" and bool(_docked_latched.get(target_id, false)):
		# G9 latch: a capture made before this objective became
		# current counts the moment the objective is current.
		_docked_latched.erase(target_id)
		mission_manager.call("complete_objective", objective_id)
	if objective_type == "deliver" and target_id == "station_social_area":
		# T4 place delivery: the errand case must be carried. Chen
		# hands it over when her talk objective completes
		# (carrying_errand_case flag); holding any object also counts.
		var game_state_p: Node = get_node_or_null("/root/GameState")
		var carrying: bool = false
		if game_state_p != null and bool(game_state_p.call("get_flag", "carrying_errand_case", false)):
			carrying = true
		if _grab_system != null and bool(_grab_system.call("is_holding")):
			carrying = true
		var deck_pos: Vector3 = _reach_position("meridian_station") + Vector3(4, 0, 10)
		if carrying and _player.global_position.distance_to(deck_pos) < 4.0:
			if game_state_p != null:
				game_state_p.call("set_flag", "carrying_errand_case", false)
			mission_manager.call("complete_objective", objective_id)
	if objective_type == "inspect" and _eva != null and bool(_eva.call("is_eva_active")):
		if target_id == "shuttle_hull" and _player.global_position.length() < 8.0:
			mission_manager.call("complete_objective", objective_id)
		elif target_id == "kestrel2_satellite" and _player.global_position.distance_to(_reach_position("satellite_worksite")) < 10.0:
			mission_manager.call("complete_objective", objective_id)
	_check_hoops()


func _check_hoops() -> void:
	# Zero-G hoops (Doc 08): the ball must cross the hoop plane, inside
	# the ring, in objective order. Hoops lie flat (TorusMesh axis +Y).
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null or _player == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty() or not String(objective.get("id", "")).begins_with("hoop_"):
		return
	var ball: Node3D = null
	for node in get_tree().get_nodes_in_group("physics_object"):
		if node is Node3D and (node as Node3D).name == "HoopBall":
			ball = node as Node3D
			break
	if ball == null:
		return
	for hoop in get_tree().get_nodes_in_group("mission_object"):
		if not (hoop is Node3D):
			continue
		var hoop_node: Node3D = hoop as Node3D
		if not hoop_node.has_meta("hoop_id"):
			continue
		var hoop_id: String = String(hoop_node.get_meta("hoop_id"))
		if hoop_id != String(objective.get("id", "")):
			continue
		var side: float = signf(ball.global_position.y - hoop_node.global_position.y)
		var prev: float = float(_hoop_prev_side.get(hoop_id, side))
		_hoop_prev_side[hoop_id] = side
		if side == 0.0 or prev == 0.0 or side == prev:
			continue
		var flat: Vector2 = Vector2(ball.global_position.x - hoop_node.global_position.x, ball.global_position.z - hoop_node.global_position.z)
		if flat.length() < 0.5:
			_show_subtitle("Ship", "Hoop! " + _display_name_for_id(hoop_id) + " scored.")
			mission_manager.call("complete_objective", hoop_id)


func _find_object_by_id(object_id: String) -> Node3D:
	for node in get_tree().get_nodes_in_group("physics_object"):
		if node is Node3D and _object_id_of(node) == object_id:
			return node as Node3D
	return null


func _reach_position(target_id: String) -> Vector3:
	# T13: location targets resolve to the LIVE loaded location node
	# position when available (the station is anchored; other sites
	# may rail-drift, and transit/deck targets must track them).
	if _world != null:
		match target_id:
			"meridian_station", "kestrel_hauler", "satellite_worksite", "debris_field", "derelict", "work_platform":
				return _station_live_position(target_id)
	return Vector3.INF


func _complete_objective_if_current(objective_id: String, objective_type: String, target_id: String) -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return
	if String(objective.get("id", "")) == objective_id:
		mission_manager.call("complete_objective", objective_id)
		return
	if String(objective.get("type", "")) == objective_type and String(objective.get("target_id", "")) == target_id:
		mission_manager.call("complete_objective", String(objective.get("id", "")))


func _on_npc_talked(npc_id: String) -> void:
	# S7 guard: the signal decision talk must NOT auto-complete the
	# report objective before a choice is picked. _talk_to_npc shows
	# the decision dialogue and _apply_signal_decision completes it.
	var npc_node: Node = null
	for node in get_tree().get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == npc_id:
			npc_node = node
			break
	if npc_node != null and _is_signal_decision_pending(npc_node):
		return
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return
	if String(objective.get("type", "")) == "talk" and String(objective.get("target_id", "")) == npc_id:
		# Chen hands the errand case over on her talk objective, so
		# the place delivery has something to carry (T4). This runs
		# here because talk() completes the objective before
		# _complete_talk_objective is reached.
		if npc_id == "chen" and String(objective.get("id", "")) == "talk_chen":
			var game_state_c: Node = get_node_or_null("/root/GameState")
			if game_state_c != null:
				game_state_c.call("set_flag", "carrying_errand_case", true)
		mission_manager.call("complete_objective", String(objective.get("id", "")))


func _parcel_in_hand(parcel_id: String, parcel_ids: Array) -> bool:
	# True when at least one of the named parcels is held by the
	# player, secured on a mount, or lying loose within reach of
	# the player. Missing objects count as not in hand.
	if _player == null:
		return false
	var ids: Array[String] = []
	if not parcel_id.is_empty():
		ids.append(parcel_id)
	for pid in parcel_ids:
		ids.append(String(pid))
	for pid in ids:
		var obj: Node3D = _find_object_by_id(pid)
		if obj == null:
			continue
		if _grab_system != null and bool(_grab_system.call("is_holding")) and _object_id_of(_grab_system.call("get_held_object")) == pid:
			return true
		var state: String = str(obj.get("state")) if obj.get("state") != null else ""
		if state == "secured":
			return true
		if state == "loose" and obj.global_position.distance_to(_player.global_position) <= 4.0:
			return true
	return false


func _complete_talk_objective(npc_node: Node) -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty():
		return
	if String(objective.get("type", "")) == "talk":
		var npc_id: String = String(npc_node.get("npc_id"))
		if String(objective.get("target_id", "")) == npc_id or String(objective.get("target_id", "")) == "":
			# S7 guard: the decision dialogue completes report_okafor;
			# a plain talk must not beat the choice.
			if _is_signal_decision_pending(npc_node):
				return
			# S18/S20: Chen hands the errand case over on her talk
			# objective, so the place delivery has something to carry.
			if npc_id == "chen" and String(objective.get("id", "")) == "talk_chen":
				var game_state_c: Node = get_node_or_null("/root/GameState")
				if game_state_c != null:
					game_state_c.call("set_flag", "carrying_errand_case", true)
					_show_subtitle("Chen", "Here is the case. Take it to the social area.")
			mission_manager.call("complete_objective", String(objective.get("id", "")))
		return
	# Deliver to a person: talking to the named NPC completes it, but
	# only with the parcel held or carried (T4). Otherwise the player
	# is told what is missing and the objective stays open.
	if String(objective.get("type", "")) == "deliver":
		var npc_id2: String = String(npc_node.get("npc_id"))
		if String(objective.get("target_id", "")) == npc_id2:
			# The parcel ids live on the deliver objective itself in
			# data (parcel_id / parcel_ids), not on the mission.
			var parcel_id: String = String(objective.get("parcel_id", ""))
			var parcel_ids: Array = objective.get("parcel_ids", [])
			var held_id: String = ""
			if _grab_system != null and bool(_grab_system.call("is_holding")):
				held_id = _object_id_of(_grab_system.call("get_held_object"))
			var game_state_d: Node = get_node_or_null("/root/GameState")
			var carried: bool = false
			if game_state_d != null:
				if not parcel_id.is_empty() and bool(game_state_d.call("get_flag", "carrying_" + parcel_id, false)):
					carried = true
				for pid in parcel_ids:
					if bool(game_state_d.call("get_flag", "carrying_" + String(pid), false)):
						carried = true
			# Cycle 2 NB-1 anchor: a set carrying flag alone is not
			# enough. At least one parcel must still be in the
			# player's possession: held, secured on a mount, or
			# lying loose within reach. A stale flag left over
			# from a parcel dropped far away, or from an object
			# that is gone, cannot complete a delivery.
			var has_parcel: bool = (carried or held_id == parcel_id or parcel_ids.has(held_id)) and _parcel_in_hand(parcel_id, parcel_ids)
			if not parcel_id.is_empty() or not parcel_ids.is_empty():
				if not has_parcel:
					var wanted: String = parcel_id
					if wanted.is_empty() and not parcel_ids.is_empty():
						wanted = String(parcel_ids[0])
					_show_subtitle("Ship", "You need the " + _display_name_for_id(wanted) + " to deliver. Pick it up first.")
					return
				if game_state_d != null:
					if not parcel_id.is_empty():
						game_state_d.call("set_flag", "carrying_" + parcel_id, false)
					for pid in parcel_ids:
						game_state_d.call("set_flag", "carrying_" + String(pid), false)
			# S14: the recipient's completion line lands with the
			# delivery, from data (radio-only NPCs included).
			var line: String = _npc_dialogue_line(npc_id2, "completion")
			if not line.is_empty():
				_show_subtitle(_npc_display_name_for(npc_id2), line)
			_show_subtitle("Ship", "Delivered.")
			mission_manager.call("complete_objective", String(objective.get("id", "")))


func _complete_photo_objective() -> void:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if objective.is_empty() or String(objective.get("type", "")) != "photo":
		return
	var objective_id: String = String(objective.get("id", ""))
	var target_id: String = String(objective.get("target_id", ""))
	if objective_id == "check_camera":
		# A Loose End camera test: any photo counts (Doc 09.3).
		mission_manager.call("complete_objective", objective_id)
		return
	var target_pos: Vector3 = _photo_target_position(target_id)
	if target_pos == Vector3.INF:
		mission_manager.call("complete_objective", objective_id)
		return
	# S16/G19: the sunrise photo only counts inside the sunrise
	# window. Outside it, the photo is saved but the objective stays
	# open, and the player is told to wait for the pass.
	if objective_id == "photo_earth_sunrise" and not _sunrise_active:
		_show_subtitle("Camera", "Not sunrise yet. The sunrise pass lights Earth for a short window each orbit; wait for the SUNRISE PASS comms line.")
		return
	var angle: float = _photo_framing_angle_deg(target_pos)
	if angle <= _photo_framing_limit_deg():
		mission_manager.call("complete_objective", objective_id)
	else:
		_show_subtitle("Camera", "Target not in frame (%.0f deg off). Aim at it and try again." % angle)


func _on_object_grabbed(obj: Node) -> void:
	var object_id: String = _object_id_of(obj)
	if object_id == "":
		return
	# T4/G7: grabbing a delivery parcel marks it carried, and marks
	# THAT parcel mission-critical so the grab system never silently
	# stores it on an interact press. Other objects stay storable.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state != null:
		game_state.call("set_flag", "carrying_" + object_id, true)
	var mission_manager_g: Node = get_node_or_null("/root/MissionManager")
	if mission_manager_g != null:
		var mission_g: Dictionary = mission_manager_g.call("get_current_mission")
		for entry in mission_g.get("objectives", []):
			if entry is Dictionary:
				var parcel_ids_g: Array = entry.get("parcel_ids", [])
				if String(entry.get("parcel_id", "")) == object_id or parcel_ids_g.has(object_id):
					if obj is Node:
						(obj as Node).set_meta("mission_critical", true)
					break
	# Cargo prep (Doc 12.6): grabbing a delivery case preps it, which
	# pays a small bonus on a clean delivery.
	if object_id == "payload_case" or object_id == "cargo_case":
		if game_state != null:
			game_state.call("set_flag", "cargo_prepped", true)
			_show_subtitle("Ship", "Cargo prepped for delivery.")
	_complete_objective_if_current("grab_" + object_id, "grab", object_id)
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if not objective.is_empty() and String(objective.get("type", "")) == "grab" and String(objective.get("target_id", "")) == object_id:
		mission_manager.call("complete_objective", String(objective.get("id", "")))


func _on_object_secured(obj: Node, _mount: Node) -> void:
	var object_id: String = _object_id_of(obj)
	_register_object_state(obj, "secured")
	if object_id == "":
		return
	_complete_objective_if_current("secure_" + object_id, "secure", object_id)
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if not objective.is_empty() and String(objective.get("type", "")) == "secure" and String(objective.get("target_id", "")) == object_id:
		mission_manager.call("complete_objective", String(objective.get("id", "")))


func _on_object_stored(obj: Node) -> void:
	# T4: storing a parcel clears its carried flag, so a stored parcel
	# cannot be delivered from a shelf.
	var object_id: String = _object_id_of(obj)
	if object_id != "":
		var game_state: Node = get_node_or_null("/root/GameState")
		if game_state != null:
			game_state.call("set_flag", "carrying_" + object_id, false)
	_register_object_state(obj, "stored")


func _register_object_state(obj: Node, state: String) -> void:
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system == null or not (obj is Node3D):
		return
	var object_id: String = _object_id_of(obj)
	if object_id == "":
		return
	save_system.call("register_object_state", object_id, state, (obj as Node3D).global_transform)


func _object_id_of(obj: Node) -> String:
	if obj == null:
		return ""
	var value: Variant = obj.get("object_id")
	if value != null:
		return String(value)
	if obj.has_meta("object_id"):
		return String(obj.get_meta("object_id"))
	return ""


func _on_pushed_off(_normal: Vector3) -> void:
	_pushed_off_done = true


func _on_mission_started(mission_id: String) -> void:
	# S4: a banner subtitle names the chapter the first time a
	# mission from that chapter starts. Board/tablet labels read the
	# same titles through MissionManager hooks (Fix B display).
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager != null and mission_manager.has_method("get_mission_chapter_title"):
		var chapter_title: String = String(mission_manager.call("get_mission_chapter_title", mission_id))
		var mission: Dictionary = mission_manager.call("get_mission", mission_id)
		var chapter: int = int(mission.get("chapter", 0))
		if chapter > 0 and not _announced_chapters.has(chapter):
			_announced_chapters.append(chapter)
			_show_subtitle("Mission", chapter_title + " — " + String(mission.get("title", mission_id)))
	# G3: a fresh Replace the Unit run starts un-inspected.
	if mission_id == "replace_the_unit":
		_inspected_kestrel = false
	# S11: issued equipment is announced on mission start (granted in
	# start_mission via has_equipment flags).
	if mission_manager != null and mission_manager.has_method("get_mission_equipment_status"):
		var equipment: Array = mission_manager.call("get_mission_equipment_status", mission_id)
		var issued: Array = []
		for entry in equipment:
			if entry is Dictionary and bool(entry.get("granted", false)):
				issued.append(String(entry.get("name", "")))
		if not issued.is_empty():
			_show_subtitle("Ship", "Equipment issued: " + ", ".join(issued) + ".")
	# S19: logs read before Unusual Signal started still count: the
	# pre-read flags are checked when inspect_logs becomes current
	# (in _on_objective_changed) and here for an already-current one.
	if mission_id == "unusual_signal":
		_apply_preread_logs()
	_update_hud_objective()


func _apply_preread_logs() -> void:
	# S19: already-read derelict logs count towards inspect_logs even
	# if they were read before the mission started.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var objective: Dictionary = mission_manager.call("get_current_objective")
	if String(objective.get("id", "")) != "inspect_logs":
		return
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null:
		return
	var read_count: int = 0
	for i in [1, 2, 3]:
		if bool(game_state.call("get_flag", "read_derelict_log_" + str(i), false)):
			read_count += 1
	if read_count >= 3:
		mission_manager.call("complete_objective", "inspect_logs")


func _on_objective_changed(text: String) -> void:
	_update_hud_objective()
	_show_subtitle("Mission", text)
	_trigger_chapter4_complication()
	_apply_preread_logs()


func _trigger_chapter4_complication() -> void:
	# S9: a genuine mid-mission complication with a visible
	# consequence, once per mission, when the key objective becomes
	# current. Lost Cargo: a debris warning plus a conflicting
	# priority from Haddad. Rescue Recovery: the pod loses power and
	# drifts until stabilised.
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	var mission_id: String = String(mission_manager.call("get_current_mission_id"))
	var objective: Dictionary = mission_manager.call("get_current_objective")
	var objective_id: String = String(objective.get("id", ""))
	var game_state: Node = get_node_or_null("/root/GameState")
	if mission_id == "lost_cargo" and objective_id == "find_cargo":
		if game_state != null and not bool(game_state.call("get_flag", "complication_lost_cargo", false)):
			game_state.call("set_flag", "complication_lost_cargo", true)
			var director: Node = get_node_or_null("/root/EventDirector")
			if director != null:
				director.call("request_event", "debris_warning")
			if game_state.has_method("add_message"):
				game_state.call("add_message", "Haddad", "New priority, Runner: the hauler wants that cargo found before anything else. The debris field is not waiting for you.")
			_show_subtitle("Haddad", "The hauler needs that cargo first. Everything else waits.")
	elif mission_id == "rescue_recovery" and objective_id == "stabilise_pod":
		if game_state != null and not bool(game_state.call("get_flag", "complication_rescue_pod", false)):
			game_state.call("set_flag", "complication_rescue_pod", true)
			_show_warning("Pod power failure: the rescue pod is drifting. Stabilise it before it goes dark.")
			if game_state.has_method("add_message"):
				game_state.call("add_message", "Mission Control", "The rescue pod just lost power and is drifting. Stabilise it before its beacon dies.")
			_complication_pod = _find_object_by_id("rescue_pod")
			if _complication_pod is RigidBody3D and String(_complication_pod.get("state")) == "loose":
				(_complication_pod as RigidBody3D).linear_velocity = Vector3(0.6, 0.2, 0.0)


func _on_mission_completed(mission_id: String, _rewards: Dictionary) -> void:
	_update_hud_objective()
	_update_hud_credits()
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var game_state: Node = get_node_or_null("/root/GameState")
	# S3: the follow-up is surfaced on completion, as a subtitle
	# spoken by the attributed giver/speaker AND a persistent tablet
	# message (the tablet Crew tab already renders GameState messages).
	var follow_up: String = ""
	var follow_up_speaker: String = ""
	var giver_id: String = ""
	if mission_manager != null:
		if mission_manager.has_method("get_mission_follow_up"):
			follow_up = String(mission_manager.call("get_mission_follow_up", mission_id))
		if mission_manager.has_method("get_mission_follow_up_speaker"):
			follow_up_speaker = String(mission_manager.call("get_mission_follow_up_speaker", mission_id))
		if mission_manager.has_method("get_mission_giver"):
			giver_id = String(mission_manager.call("get_mission_giver", mission_id))
	if follow_up_speaker.is_empty():
		follow_up_speaker = giver_id
	var speaker_name: String = _npc_display_name_for(follow_up_speaker) if not follow_up_speaker.is_empty() else "Mission Control"
	if not follow_up.is_empty():
		_show_subtitle(speaker_name, follow_up)
		if game_state != null and game_state.has_method("add_message"):
			game_state.call("add_message", speaker_name, follow_up)
	# S7 decision follow-up: the chosen report option adds its own
	# distinct text on Unusual Signal completion.
	if mission_id == "unusual_signal" and mission_manager != null:
		var mission: Dictionary = mission_manager.call("get_mission", mission_id)
		var decision_id: String = ""
		if game_state != null:
			decision_id = String(game_state.call("get_flag", "signal_decision", ""))
		for entry in mission.get("decision_followups", []):
			if entry is Dictionary and String(entry.get("id", "")) == decision_id:
				_show_subtitle(speaker_name, String(entry.get("text", "")))
				if game_state != null and game_state.has_method("add_message"):
					game_state.call("add_message", speaker_name, String(entry.get("text", "")))
				break
	# S14: the reaction goes to the mission GIVER (completion line +
	# +3 trust), not the nearest NPC. Nearest is only a fallback when
	# there is no giver or no giver node.
	var giver_node: Node = null
	for node in get_tree().get_nodes_in_group("npc"):
		if String(node.get("npc_id")) == giver_id:
			giver_node = node
			break
	if giver_node != null:
		var completion_line: String = ""
		if giver_node.has_method("consume_completion_line"):
			completion_line = String(giver_node.call("consume_completion_line"))
		if completion_line.is_empty() and giver_node.has_method("react_to"):
			completion_line = String(giver_node.call("react_to", "completion"))
		if not completion_line.is_empty():
			_show_subtitle(_npc_display_name(giver_node), completion_line)
		if game_state != null and game_state.has_method("add_trust"):
			game_state.call("add_trust", giver_id, 3)
	elif giver_id == "mission_control":
		var line: String = _npc_dialogue_line("mission_control", "completion")
		if not line.is_empty():
			_show_subtitle("Mission Control", line)
	else:
		var nearest: Node = _nearest_npc(20.0)
		if nearest != null and nearest.has_method("react_to"):
			var line: String = String(nearest.call("react_to", "completion"))
			if not line.is_empty():
				_show_subtitle(_npc_display_name(nearest), line)
			if game_state != null and game_state.has_method("add_trust"):
				game_state.call("add_trust", String(nearest.get("npc_id")), 3)
	# Late return: the giver still hears about it, as a subtitle.
	if mission_manager != null and mission_manager.has_method("get_mission_elapsed_s") and float(mission_manager.call("get_mission_elapsed_s")) > 600.0:
		var late_target: Node = giver_node
		if late_target == null:
			late_target = _nearest_npc(20.0)
		if late_target != null and late_target.has_method("react_to"):
			var late_line: String = String(late_target.call("react_to", "late"))
			if not late_line.is_empty():
				_show_subtitle(_npc_display_name(late_target), late_line)
	# S5: Lost Cargo ends with the signal beginning: Haddad's
	# discovery line, a Mission Control radio message, and the unlock
	# graph (data) makes Unusual Signal available.
	if mission_id == "lost_cargo":
		if game_state != null and game_state.has_method("add_message"):
			game_state.call("add_message", "Mission Control", "Runner, the faint repeating signal near the derelict is real and it is not ours. Keep your distance, document it, and report back. No contact attempts. Unusual Signal is on the board.")
		_show_subtitle("Mission Control", "That signal is real. Unusual Signal is on the mission board.")
		# Haddad's discovery line, delivered here as the scripted
		# beat (the report above is the report his line refers to).
		# The gated pending delivery in npc.gd stays for later talks.
		var haddad_node: Node = null
		for node in get_tree().get_nodes_in_group("npc"):
			if String(node.get("npc_id")) == "haddad":
				haddad_node = node
				break
		if haddad_node != null and haddad_node.has_method("react_to"):
			var haddad_line: String = String(haddad_node.call("react_to", "discovery"))
			if not haddad_line.is_empty():
				_show_subtitle("Haddad", haddad_line)
		if game_state != null:
			game_state.call("set_flag", "discovery_pending_haddad", false)
	# S21: campaign close after Unusual Signal. The signal stays
	# unexplained; free roam continues.
	if mission_id == "unusual_signal":
		if game_state != null:
			game_state.call("set_flag", "campaign_complete", true)
			if game_state.has_method("add_message"):
				game_state.call("add_message", "Mission Control", "The signal remains unexplained, and the station is still listening. Campaign complete. Free roam continues: side jobs, upgrades, and the crew are still here.")
		_show_subtitle("Mission Control", "The signal remains unexplained. Campaign complete. Free roam continues.")
	# T10: autosave on mission completion, so a completed mission is
	# never lost to a quit without saving.
	var save_system: Node = get_node_or_null("/root/SaveSystem")
	if save_system != null and save_system.has_method("save_game"):
		save_system.call("save_game")
	var event_director: Node = get_node_or_null("/root/EventDirector")
	if event_director != null:
		event_director.call("request_event", "mission_complete")
	if mission_id == "first_shift":
		# S15: announced with briefing + accept/decline, never
		# silently auto-started.
		_pending_mission = "a_loose_end"
		_pending_timer = 1.0
		_pending_announced = false
	elif mission_id == "a_loose_end":
		# S15: no unexplained nav target. Station Arrival is on the
		# board; the player chooses when to fly.
		_show_subtitle("Mission Control", "Station Arrival is on the mission board. Set a route to Meridian Station when you are ready.")


func _on_mission_failed(mission_id: String, reason: String) -> void:
	# T17: a failed mission is reported and the O2 failure waits for
	# recovery inside the airlock before restarting at checkpoint.
	_show_subtitle("Mission Control", "Mission failed: " + _display_name_for_id(mission_id) + " (" + reason + "). Return inside and the mission restarts at the last checkpoint.")
	if reason == "o2_empty":
		_o2_fail_pending = true
	_update_hud_objective()


func _on_o2_depleted() -> void:
	# T11/T17: O2 at zero. The HUD keeps the O2-EMPTY warning up
	# (see _update_hud_frame); an EVA mission fails forward so the
	# airlock return restarts it at the checkpoint.
	_show_warning("O2 EMPTY. Return to the airlock now.")
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null:
		return
	if not _is_eva_mission(String(mission_manager.call("get_current_mission_id"))):
		return
	mission_manager.call("fail_mission", "o2_empty")


func _is_eva_mission(mission_id: String) -> bool:
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	if mission_manager == null or mission_id.is_empty():
		return false
	var mission: Dictionary = mission_manager.call("get_mission", mission_id)
	for objective in mission.get("objectives", []):
		if objective is Dictionary and (String(objective.get("target_id", "")) in ["eva_suit", "airlock"] or String(objective.get("type", "")) == "eva"):
			return true
	return false


func _on_tether_taut(_distance: float) -> void:
	# Cycle 2 NB-3: the eva_controller signal carries the tether
	# distance, so the handler must accept it; with zero parameters
	# every emit errored and the warning never showed.
	# T11: the taut transition is said once per stretch, not every
	# frame; the EVA controller clears the flag on return to range.
	if _tether_taut_warned:
		return
	_tether_taut_warned = true
	_show_subtitle("Ship", "Tether taut. You are at full tether length.")


func comms_chatter_allowed() -> bool:
	# M7: chatter only while actually playing, with no dialogue,
	# tablet, board, pause, or transfer transit open. The tutorial
	# check lives in DynamicWorld (First Shift suppresses chatter).
	return _mode == GameMode.PLAYING and not _transit_active


func get_comms_context() -> Dictionary:
	# M7: current world state for state-tied comms chatter.
	var game_state: Node = get_node_or_null("/root/GameState")
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	var mission_id: String = ""
	if mission_manager != null and mission_manager.has_method("get_current_mission_id"):
		mission_id = String(mission_manager.call("get_current_mission_id"))
	var fuel: float = 100.0
	var power_issue: bool = false
	var module_fault: bool = false
	var travelling: bool = false
	if game_state != null:
		fuel = float(game_state.get("fuel"))
		if game_state.has_method("get_flag"):
			travelling = bool(game_state.call("get_flag", "travelling", false))
	if _dynamic_world != null and _dynamic_world.has_method("get_active_effects"):
		var effects: Dictionary = _dynamic_world.call("get_active_effects")
		power_issue = bool(effects.get("power_issue", false))
		module_fault = bool(effects.get("module_fault", false))
	var location: String = "shuttle"
	if _eva != null and bool(_eva.call("is_eva_active")):
		location = "eva"
	elif _on_station or _inside_station_deck():
		location = "station"
	elif _nav_target != "":
		location = "transit"
	var npc_radio: String = ""
	for npc_node in get_tree().get_nodes_in_group("npc"):
		if npc_node.has_method("is_on_radio") and bool(npc_node.call("is_on_radio")) and npc_node.has_method("get_display_name"):
			npc_radio = String(npc_node.call("get_display_name"))
			break
	var traffic_hold: bool = false
	if _dynamic_world != null and _dynamic_world.has_method("is_traffic_held"):
		traffic_hold = bool(_dynamic_world.call("is_traffic_held"))
	return {
		"mission_id": mission_id,
		"location": location,
		"fuel": fuel,
		"power_issue": power_issue,
		"module_fault": module_fault,
		"traffic_hold": traffic_hold,
		"sunrise_active": _sunrise_active,
		"travelling": travelling,
		"npc_radio": npc_radio,
	}


func _on_comms_chatter(speaker: String, text: String) -> void:
	# M7: a chatter line arrives as a subtitle (the message log
	# entry is written by DynamicWorld, so the tablet re-reads it).
	_show_subtitle(speaker, text)


func _on_event_triggered(event_id: String, description: String) -> void:
	# G14/U28: the event description (never the raw id) as an info
	# subtitle, plus an audible cue for the two events that must be
	# heard. Events are not hazards in themselves, so they are not
	# shown as warnings.
	_show_subtitle("Ship", description)
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		match event_id:
			"debris_warning":
				audio.call("play_sfx", "alarm_soft")
			"unusual_object":
				audio.call("play_sfx", "radio_blip")


func _on_eva_started() -> void:
	if _hud != null:
		_hud.call("set_eva_mode", true)


func _on_eva_ended() -> void:
	if _hud != null:
		_hud.call("set_eva_mode", false)


func _on_o2_warning(level: float) -> void:
	_show_warning("O2 low: %.0f percent. Return to the airlock." % level)


func _on_o2_critical(level: float) -> void:
	_show_warning("O2 critical: %.0f percent. Return now." % level)


func _on_module_replaced(_module_id: String) -> void:
	_show_subtitle("Ship", "KESTREL-2 module replaced.")
	# M7: replacing the unit clears the fault event, so the
	# worksite fault beacon and the fast welding spark stand down.
	var event_director: Node = get_node_or_null("/root/EventDirector")
	if event_director != null and event_director.has_method("clear_module_fault"):
		event_director.call("clear_module_fault")


func is_docking_advanced() -> bool:
	# G18: advanced docking is on when the Advanced Docking upgrade is
	# owned or the docking_advanced flag is set. Assisted is default.
	var game_state: Node = get_node_or_null("/root/GameState")
	if game_state == null:
		return false
	if game_state.has_method("has_upgrade") and bool(game_state.call("has_upgrade", "advanced_docking")):
		return true
	return bool(game_state.call("get_flag", "docking_advanced", false))


func _update_docking(_delta: float) -> void:
	if _player == null or _docking == null:
		return
	var any_in_range: bool = false
	for port in get_tree().get_nodes_in_group("dock_target"):
		if not (port is Node3D):
			continue
		var port_node: Node3D = port as Node3D
		var distance: float = _player.global_position.distance_to(port_node.global_position)
		if distance > 60.0:
			continue
		var dock_id: String = "dock"
		if port_node.has_meta("dock_id"):
			dock_id = String(port_node.get_meta("dock_id"))
		# M5: inside the transfer tunnel the docking assist must
		# not fight the zero-G controller, and the docked state
		# must not clear mid-transit (the deck is over 10 m out).
		if dock_id == "meridian_station" and _in_station_passage():
			continue
		any_in_range = true
		var advanced: bool = is_docking_advanced()
		_docking.call("set_assisted_mode", not advanced)
		var result: Dictionary = DockingScript.evaluate_dock(_player.velocity, _player.global_transform.basis, port_node.global_transform.basis, distance)
		if distance < 50.0 and not advanced:
			_player.velocity = _docking.call("apply_assist", _player.velocity, _player.global_transform.basis, port_node.global_transform.basis, _delta)
		# G8: visible alignment indicator in the docking readout.
		# Assisted captures in a ~37 degree cone (dot 0.80, the
		# docking node's own assisted threshold); advanced needs the
		# tight 0.95 cone. The indicator names the state plainly.
		var align_dot: float = float(result.get("alignment_dot", 0.0))
		var capture_dot: float = 0.80 if not advanced else 0.95
		var aligned: bool = align_dot > capture_dot
		# V22/G16: no docking readout inside the station deck, the
		# port is named in plain words, and the assisted-damping
		# cue is shown while assist is active. Cycle 2: the deck
		# test is positional, not only the _on_station flag, so
		# the readout never shows for a player standing in the
		# deck even when the position was set directly.
		if distance < 50.0 and _hud != null and not _on_station and not _inside_station_deck() and not _in_station_passage():
			var cue: String = "ALIGNED — capture ready" if aligned else "Align: face the port"
			if not advanced:
				cue += " | Assist on"
			_hud.call("set_docking", "Docking %s: dist %.1f m, speed %.2f m/s, align %.2f | %s" % [_display_name_for_id(dock_id), distance, _player.velocity.length(), align_dot, cue])
		if aligned and distance < 6.0 and _player.velocity.length() < 1.5 and not bool(_docked.get(dock_id, false)):
			# G8 approach-direction capture: facing the port inside
			# the cone, close and slow, captures through the docking
			# node, using its assisted/advanced threshold. Also
			# completes the tutorial alignment cue (G21).
			_complete_objective_if_current("tutorial_align", "dock", dock_id)
			_docking.call("capture_now", dock_id)
		if bool(result.get("capture_ready", false)):
			_docking.call("check_capture", _player.velocity, _player.global_transform.basis, port_node.global_transform.basis, distance, dock_id)
		# G9 latch housekeeping: flying more than 10 m from the port
		# clears both the docked state and any latched capture.
		if distance > 10.0 and bool(_docked.get(dock_id, false)):
			_docked[dock_id] = false
			_docked_latched.erase(dock_id)
			_docking.call("reset_capture")
	if (_on_station or _inside_station_deck() or _in_station_passage()) and _hud != null:
		_hud.call("set_docking", "")
	if not any_in_range and _hud != null:
		_hud.call("set_docking", "")


func _inside_station_deck() -> bool:
	# Cycle 2 V22: the social deck enclosure in station.tscn spans
	# local x 2.0-6.0, y -0.2-2.6, z 7.3-12.3 around the live station
	# position. A player inside that box is standing in the deck,
	# not approaching a port, whatever _on_station says.
	if _player == null:
		return false
	var base: Vector3 = _station_live_position("meridian_station")
	if base == Vector3.INF:
		return false
	var local: Vector3 = _player.global_position - base
	return local.x > 1.9 and local.x < 6.1 and local.y > -0.5 and local.y < 2.8 and local.z > 7.2 and local.z < 12.4


func _on_docked(dock_id: String) -> void:
	if bool(_docked.get(dock_id, false)):
		return
	_docked[dock_id] = true
	var game_state: Node = get_node_or_null("/root/GameState")
	var mission_manager: Node = get_node_or_null("/root/MissionManager")
	# G9/G10: the pending route cost is charged once, here, on
	# docking at the nav target. A capture that is not the current
	# dock objective is latched instead of wasted.
	var is_current_dock: bool = false
	if mission_manager != null:
		var objective: Dictionary = mission_manager.call("get_current_objective")
		is_current_dock = not objective.is_empty() and String(objective.get("type", "")) == "dock" and String(objective.get("target_id", "")) == dock_id
	if game_state != null:
		if _nav_target == dock_id and _route_cost > 0.0:
			var fuel: float = float(game_state.get("fuel"))
			game_state.set("fuel", maxf(0.0, fuel - _route_cost))
			_show_subtitle("Navigation", "Arrived at " + _display_name_for_id(dock_id) + ". Fuel charged: %.0f." % _route_cost)
			_route_cost = 0.0
		game_state.call("set_flag", "travelling", false)
		game_state.call("set_flag", "nav_target_id", "")
		game_state.call("set_flag", "nav_cost_pending", 0.0)
	_nav_target = ""
	_nav_target_pos = Vector3.ZERO
	if not is_current_dock:
		_docked_latched[dock_id] = true
	_show_subtitle("Ship", "Docked with " + _display_name_for_id(dock_id) + ". Secure.")
	if is_current_dock and mission_manager != null:
		var objective2: Dictionary = mission_manager.call("get_current_objective")
		mission_manager.call("complete_objective", String(objective2.get("id", "")))
	if dock_id == "meridian_station":
		_show_subtitle("Commander Reyes", "Welcome aboard Meridian Station. Check the mission board.")
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "dock_clunk")


func _update_eva_frame(_delta: float) -> void:
	if _eva == null or _player == null:
		return
	if bool(_eva.call("is_eva_active")):
		_eva.global_position = _player.global_position
		# T11: the taut warning re-arms once the tether is slack again.
		# The controller stores tether_taut as a GameState flag
		# ("tether_taut" is the signal's name on the controller, not a
		# property; reading it with get() errors every frame).
		var game_state_t: Node = get_node_or_null("/root/GameState")
		var taut: bool = false
		if game_state_t != null and game_state_t.has_method("get_flag"):
			taut = bool(game_state_t.call("get_flag", "tether_taut", false))
		if not taut:
			_tether_taut_warned = false


func _update_events(delta: float) -> void:
	_event_timer -= delta
	if _event_timer <= 0.0:
		_event_timer = 120.0
		var event_director: Node = get_node_or_null("/root/EventDirector")
		if event_director != null and _mode == GameMode.PLAYING:
			var context: String = "cabin"
			if _eva != null and bool(_eva.call("is_eva_active")):
				context = "eva"
			elif _nav_target != "":
				context = "travel"
			event_director.call("request_event", context)
