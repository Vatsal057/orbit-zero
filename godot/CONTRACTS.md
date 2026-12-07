# ORBIT ZERO — Godot 4 build contracts (READ BEFORE WRITING CODE)

Project: `~/workspace/orbit-zero-game/godot/` — Godot 4.7.2-stable ONLY.
Binary: `~/workspace/orbit-zero-game/tools/Godot_v4.7.2-stable_linux.x86_64`
Spec: `~/workspace/orbit-zero-game/FUNCTION_INVENTORY.md` (the 25-doc zip is the spec;
`/tmp/orbit_zero` is gone). Fictional names only. NO NASA affiliation. NO external
downloaded models/textures/audio. NO multiplayer. DO NOT touch the web Space
(slug orbit-zero). DO NOT commit/push. DO NOT use artifact tools.

## Parallel-work rules (mandatory)
- You own ONLY the files/folders named in your brief. Never edit another module's
  files, never edit `scenes/main.tscn`, never edit `project.godot` except to APPEND
  your own `[autoload]` entry (create your script file first, then append).
- NEVER run `godot --editor` / `--import` in the shared project dir: parallel
  imports corrupt `.godot/`. For import/run tests, copy the project to a private
  `/tmp/oz_<module>_<pid>` dir, test there, copy back ONLY your owned
  .gd/.tscn/.json/.png/.py files. Never copy `.godot/` back.
- Script validation: `godot --headless --check-only --script <file>` works per-file
  without import for most scripts (use a /tmp copy when it needs project context).
- GDScript 4.7 only. Typed where practical. No `class_name` except `OZMaterials`
  (module A). Everyone else: `preload()` by `res://` path. No deprecated APIs.
- Every script must parse clean. Every scene you deliver must be a valid .tscn
  that loads in a /tmp copy with `--headless --quit` import showing no errors
  for your files.
- End your report with: files created, exact commands you ran + results, what is
  stubbed, and a WIRING note (how the integrator instances your scene/script,
  node names, signals, public methods). Also leave a `WIRING.txt` in your folder.

## Shared conventions
- Units: metres. Shuttle interior centred near origin; flight deck at -Z, middeck
  +Z, airlock +X side, payload bay below (-Y), exterior outside the hull.
  World locations are separate scenes placed by the integrator / WorldManager at
  offsets (station at (0,0,-400), cargo vehicle (180,40,-300), satellite worksite
  (-160,60,-350), debris field (0,-80,-500), derelict (-320,-40,-450),
  work platform (120,-60,-380)). Use these offsets in your data, not new ones.
- Collision layers: 1 world/static, 2 player, 4 physics objects, 8 interactable
  areas, 16 NPC. Masks: player collides 1+4; physics objects collide 1+4+2.
- Groups: `handrail`, `interactable`, `physics_object`, `npc`, `secure_mount`,
  `storage`, `switch`, `screen`, `dock_target`, `tether_point`, `mission_object`.
- Forward is -Z of a node. Player camera looks down -Z.
- Tone: grounded, restrained colours, practical materials, no neon sci-fi.

## Input actions (names only; module B implements ensure_actions())
move_forward(W), move_back(S), move_left(A), move_right(D), move_up(Space),
move_down(Ctrl/C), roll_left(Q), roll_right(E), brake(Shift), grab(F or mouse left),
throw(G or mouse right), secure(R), interact(E? NO — interact is mouse middle /
key T to avoid clashing with roll; use key T + mouse button), push_off(F? NO —
push_off is Space while braced; document it), use_tablet(Tab), pause(Esc/P),
photo(P), sprint? none, toggle_flashlight(L), eva_tether(V).
NOTE: E is roll_right; interact MUST be T and middle-mouse. B owns this decision
and must document the final binding table in controls.md (its folder) AND in the
in-game how-to-play text (module D reads the same table from data/controls.json
if B writes it; otherwise D hard-codes the table B reports).
Mouse: mouse motion = look (yaw+pitch), wheel = roll trim? No: wheel adjusts
thrust. Touch: module D provides TouchControls overlay emitting the same actions
via Input.action_press/action_release.

Phase 2 additions (6 Dec 2026): new action `cycle_camera` (X) cycles
first-person, nose, station and (with the arm_camera upgrade) arm cameras.
`auto_brake` toggle is B; push/pull are H/J; rotate held object is the arrow
keys; flashlight is L; EVA tether attach/detach is V. Runtime remapping is
supported: `InputSetupScript.rebind_action(action, keycode)` replaces the
keyboard events for an action (mouse events are kept); custom bindings are
stored in `GameState.key_bindings` and restored by the player controller in
`_ready` via `apply_custom_bindings`. The Settings tab in the tablet is the
remap UI. Seated mode lowers the camera 0.35 m; stabilisation slerps roll
back to yaw-only when no roll input is given; rotation speed is a 0.5–2.5
multiplier on mouse look. Fuel is spent by setting a nav target
(cost = distance/25, clamped 5–40) and restored to 100 at the station fuel
pump while docked.

## GameState autoload (module D owns scripts/core/game_state.gd, name GameState)
API others may call (guard with `is_instance_valid` / has_method only if you
must; prefer direct calls, integration verifies presence):
- vars: credits:int=150, reputation:Dictionary, flags:Dictionary,
  skills:Dictionary (flight_ops, eva, engineering, science, logistics, photo),
  upgrades:Dictionary, discovered:Array, photo_log:Array, shuttle_systems:Dictionary
  {lights:true, power:true, comms:true, life_support:true}
- signals: credits_changed(value), reputation_changed(faction,value),
  system_changed(system_name, enabled), flag_changed(key,value),
  message_added(speaker, text), upgrade_changed(id, owned)
- funcs: add_credits(n:int), add_reputation(faction:String,n:int),
  set_flag(k:String,v), get_flag(k:String,default=null),
  set_system(name:String,enabled:bool), get_system(name:String)->bool,
  add_photo(entry:Dictionary), add_discovery(id:String)
- Phase 2 additions (6 Dec 2026): vars `messages:Array` (persisted, capped
  at 30), session-only `buffs:Dictionary` (fed, hydrated, rested, warmed_up;
  `add_buff(name, seconds)`, `has_buff(name)`), settings vars
  `high_contrast`, `seated_mode`, `stabilisation`, `rotation_speed` (1.0),
  `music_enabled`, `fuel` (100.0), `key_bindings:Dictionary`,
  `suit_accent`, `cabin_layout`, `patch_index` (all reset in
  `reset_to_defaults()`, persisted via `get_settings_dict` /
  `apply_settings_dict`); `has_upgrade(id)`, `set_upgrade(id, owned)`,
  `purchase_upgrade(id, cost)` (checks owned/credits, deducts, sets flag
  `upgrade_<id>`), `add_message(speaker, text)`, `get_trust(npc_id)` /
  `add_trust(npc_id, n)` (reputation + `trust_<id>` flag). Mission
  completion awards the matching skill track when the reputation key is
  one of the six skill tracks. Settings are saved by SaveSystem;
  `fuel` is restored from settings.

## MissionManager autoload (module C owns, name MissionManager)
- funcs: load_missions(), start_mission(id:String)->bool, get_current_mission()->Dictionary,
  get_current_objective()->Dictionary, complete_objective(id:String),
  advance_objective(), complete_mission(), restart_at_checkpoint(),
  get_mission(id:String)->Dictionary
- Phase 2 additions (6 Dec 2026): `get_available_missions()` (starter
  missions, `unlock_<id>` flags, already-started missions, `min_reputation`
  gating from mission data), `get_save_data()` /
  `apply_save_data(data)` (current mission, objective index, completed ids,
  completed missions, start time, unlocks; index clamped to the objective
  list), `get_mission_elapsed_s()`. Mission step state now survives
  Continue via SaveSystem. New missions (21 total): camera_calibration,
  navigation_practice, salvage_run, rescue_recovery. Objective types added:
  `calibrate`, `hoop_1`, `hoop_2`, `inspect_logs`. `complete_mission`
  applies upgrade/buff effects: science_module +25 credits on
  science_experiment, prepped cargo +10 on payload/cargo delivery,
  payload_delivery loses 30 credits (floor 0) when the payload case is
  damaged (fragile impact over 4 m/s).
- signals: objective_changed(text:String), mission_started(id:String),
  mission_completed(id:String, rewards:Dictionary), mission_failed(id:String, reason:String)
- Data: data/missions.json — schema per mission:
  {"id","title","chapter","briefing","required_equipment":[],
   "objectives":[{"id","text","type","target_id":"","optional":false,"checkpoint":false}],
   "rewards":{"credits":0,"reputation":{},"unlocks":[]},"follow_up":""}
  Objective types: reach, grab, secure, use, talk, dock, repair, photo, deliver,
  inspect, custom. MissionManager tracks objective_index + completed ids in
  GameState.flags under "mission_<id>_objective_<n>".

## EventDirector (module C owns, autoload EventDirector)
- funcs: request_event(context:String)->void (picks fair event, respects cooldowns),
  trigger_event(id:String), get_cooldown(id:String)->float
- Data: data/events.json [{"id","family","context":[],"cooldown_s":120,
  "description":"","effect":""}]. Effects are implemented as GameState flags +
  world changes the integrator wires; keep effects simple (spawn loose object,
  flag, radio message via HUD).
- Phase 2 additions (6 Dec 2026): `request_event` skips high-pressure
  families during First Shift, while the `travelling` flag is set, or
  (traffic family only) while reduced motion is on. `trigger_event`
  applies real world effects: loose_toolbox unsecures the toolbox,
  floating_food_packet drifts a food packet near the player,
  station_power_issue switches the power system off and dims the station
  window strips (restored by repairing the station panel),
  failed_module sets a fault cleared by toggling any switch,
  lost_experiment moves the science kit, unusual_object and npc_favour
  set active flags, delayed_radio adds a delayed message (skipped
  entirely when the comms upgrade is owned). There are no scripted
  cutscene animations, so the "no critical event during animations"
  guard has nothing to hook (recorded as N/A).

## AudioManager autoload (module D owns, name AudioManager)
- funcs: play_sfx(name:String), play_radio(text:String), start_ambience(mode:String),
  stop_ambience(), set_volume_db(v:float). All must be safe headless (no crash
  when no audio server). SFX names: click, switch, grab, throw, impact, latch,
  radio_blip, alarm_soft, camera_shutter, dock_clunk, repair, velcro.
- Phase 2 additions (6 Dec 2026): loops `hum_loop`, `breath_loop`,
  `music_loop` (generated by tools/generate_audio.py). `start_ambience("exterior")`
  stops the hum and plays only the breath loop at -9 dB (no ordinary
  atmospheric sound outside, Doc 15.4); interior/station play the hum
  (-6 dB / -9 dB). `set_music_enabled(b)` / `is_music_playing()`:
  sparse music plays only when enabled AND the ambience mode is interior,
  at -18 dB.

## Materials (module A owns scripts/materials/materials.gd, class_name OZMaterials)
Static funcs returning StandardMaterial3D with texture maps:
hull_painted(), hull_worn(), metal_floor(), metal_dark(), metal_light(),
fabric(), plastic_dark(), plastic_light(), glass(), screen_off(), rubber(),
label_material(). Other modules: use `OZMaterials.hull_painted()` etc. via
preload("res://scripts/materials/materials.gd") and call the static funcs.
If a material func is missing at integration time, fall back to a
StandardMaterial3D with roughness 0.6-0.9, metallic 0.0-0.8 — never flat
unshaded / untextured-only colours for large surfaces.

## Physics objects (module B owns data/physics_objects.json + spawner)
Schema: [{"id","label","mass_class":"light|medium|heavy","mass":float,
"mesh":"box|cylinder|sphere|case|bottle|tool","size":[x,y,z],
"spawn_pos":[x,y,z],"spawn_rot":[x,y,z],"mission_critical":bool,
"recoverable":true,"state":"loose"}]
Mass: light 0.3-0.8, medium 1.5-3.0, heavy 5-9. RigidBody3D, Jolt, continuous
CD on, can_sleep on, linear/angular damp 0.05/0.1. States via metadata +
GameState flags for persistence (secured/stored/held/loose/tethered/in-use/damaged).

## Save (module D owns SaveSystem, autoload SaveSystem)
File: user://orbit_zero_save.json. save_game()/load_game()->bool/delete_save().
Contents: GameState vars, MissionManager progress, shuttle system states,
physics object states (id->state+transform for secured/stored only),
settings (sensitivity, auto_brake, reduced_motion, volume), photo_log.
Phase 2 additions (6 Dec 2026): `scan_scene_states()` walks group
`physics_object` and records every spawned object's state + global
transform before writing (decorative non-physics nodes are skipped by
design); `deserialise_transform(data)` rebuilds a Transform3D from the
saved dict. Mission progress is saved/restored via
MissionManager.get_save_data/apply_save_data (step state survives
Continue). Settings now also include high_contrast, seated_mode,
stabilisation, rotation_speed, music_enabled, fuel, key_bindings,
suit_accent, cabin_layout, patch_index; messages are persisted.
Save format version stays 1; `from_dict` fills missing keys, so old
saves load. Photo image files (when a real viewport texture exists)
go to `user://orbit_zero_photos/photo_<unix>.png` and are referenced
from the photo log entry's `file` field; headless runs save no file.
