# JUDGE 5 — Technical & QA findings (ORBIT ZERO council)

Judge scope only: technical architecture, verification, QA. Judge only: no file
under `~/workspace/orbit-zero-game/godot/` was edited. All re-runs and probes
ran on a scratch copy at `/tmp/judge5-godot` (binary
`~/workspace/orbit-zero-game/tools/Godot_v4.7.2-stable_linux.x86_64`,
Godot 4.7.2-stable). The original tree was verified untouched afterwards
(`diff -rq` original vs scratch, excluding `.godot/`, differs only by the six
probe scripts added under `/tmp/judge5-godot/tests/`).

Docs read fresh: Doc 14 (Technical Architecture), Doc 18 (Risks/Validation),
Doc 17 (Backlog/Acceptance), plus `GAP_AUDIT.md`, `README.md`,
`CONTRACTS.md`, `project.godot`, `export_presets.cfg`, and `tests/harness.gd`
(read in full, 776 lines).

Excluded and NOT findings: multiplayer and VR (Doc 14.8 / Doc 17 P3, excluded
by instruction). Docs 19-21 are research, not features.

## Limits, stated honestly

- Frame rate and real-GPU look can only be judged by Vatsal on his Mac.
  This VM has 1.5 shared CPUs and software rendering (Mesa llvmpipe,
  OpenGL 3 Compatibility). The rendered-run numbers below prove the game
  loop runs without script errors under software rendering; they are NOT a
  frame-rate measurement and must not be quoted as one.
- No live-browser / real-input playthrough was possible from this judge
  seat. UI flows (title buttons, pause menu, tablet tabs, mission board)
  were verified by code read + direct API calls, not by clicking.
- The macOS and Windows export presets were not built or run here (see T18).

## Reproduced verification numbers (re-run by this judge, scratch copy)

| Check | Command | Result |
|---|---|---|
| Headless import | `Godot_v4.7.2-stable_linux.x86_64 --headless --import --quit --path /tmp/judge5-godot` | Exit **0**, 0 script/parse errors, no ERROR lines (`/tmp/judge5-import.log`) |
| Harness | `... --headless --script res://tests/harness.gd --path /tmp/judge5-godot` | Exit **0**, **79 passed, 0 failed** — the 79/0 claim reproduces exactly (`/tmp/judge5-harness.log`) |
| Harness exit noise | same run | 1 expected warning (EVA refused unprepped, `eva_controller.gd:156`); **8 ObjectDB instances leaked** at exit (see T16) |
| Exported Linux build, 60 s under Xvfb | `xvfb-run ... orbit-zero.x86_64 --rendering-driver opengl3` | Still running at 60 s, killed by `timeout` (exit 124 = timeout kill, not a crash). No crash, no script errors. **All audio missing** (see T2) |
| Editor project, 25 s under Xvfb (title screen) | `xvfb-run ... --path /tmp/judge5-godot --rendering-driver opengl3` | Still running, killed by `timeout` (exit 124). No script errors, **no audio warnings** (contrast with T2) |
| Rendered play driver, 60 frames under Xvfb | scratch `tests/judge5_render.gd`, OpenGL3 | Exit 0. Scene loaded 13.5 s, game started 22.2 s (warm cache; first run 24.1 s / 35.2 s). 60 frames avg **2562 ms**, p50 2611 ms, p95 3197 ms, max 4805 ms — software-rendering only, ~0.4 fps on this VM, NOT a Mac measurement. Thrust moved the player, photo/nav/event/camera paths ran, no script errors. **Photo PNG written** (`photo_1796606702.png`, photo log 1) — closes the GAP_AUDIT photo-file item on this VM |
| Probe suites | scratch `tests/judge5_probe.gd`, `judge5_probe2.gd`, `judge5_probe3.gd`, `judge5_stage1/2.gd` | See per-finding evidence below. Probe save files were deleted by the probes (`delete_save`) |
| Data files | `python3 json.load` over all 8 `data/*.json` | All valid JSON. 19 physics objects, 21 missions, 9 events, 8 upgrades, 7 NPC entries (6 physical crew + 1 radio-only) |
| Secrets scan | filename + pattern scan over the whole `orbit-zero-game/` tree (api keys, passwords, tokens, private keys, `.env`/`.pem`/`.key`) | **None found.** No executable files anywhere under `godot/` |
| Mocap files | `godot/tools/mocap_sources/` | 6 BVH files (plain ASCII text, unmodified per MANIFEST), `mocap_poses.json`, `MANIFEST.md` with repo URL, CC BY-NC 4.0, Kobayashi et al. 2023 citation, clip list, modification note. No executable shipped with them. README "Motion capture" section matches the MANIFEST. Attribution present and correct |
| Export presets | `export_presets.cfg` + `orbit-zero-builds/` | Linux preset only ever built: `orbit-zero.x86_64` 73,519,416 bytes + `orbit-zero.pck` 2,386,512 bytes, 7 Dec 01:12. Windows (preset.1) and macOS (preset.2) presets present, never built here; no macOS/Windows export templates installed on this VM (see T18) |

## What the harness actually covers (read in full)

`tests/harness.gd` (776 lines, 79 `_check` calls) loads the real main scene
with the real autoloads, calls `_start_game(true)`, and drives real systems.
It is a strong unit/integration suite for the happy paths. It is NOT a
playthrough, and the gaps below are where the Major findings live.

### Covered by the harness

| System | Harness checks |
|---|---|
| Player / 6DoF | Spawn position; thrust in all 6 axes; rotation keeps velocity; push-off; handrails present (>=4); rotate on all axes (yaw + roll) |
| Physics / grab | Grab; release keeps momentum; secure mount hold + freeze; storage store; screen text present |
| Switches / Earth | Switch flips a GameState system; Earth sun direction faces window; atmosphere shell; screens clear of window; Earth in spawn frustum |
| Missions | Step advance + next objective; mission index survives save/load; skill award on completion; hoop scoring; derelict log reading (via direct `complete_objective` calls — see T1) |
| Save/load | Save then load restores credits; mission index restores |
| Airlock / EVA | Depressurise/vacuum/hatch/repressurise; EVA refused unprepped; EVA start + O2 depletion + end; transit sequence moves player |
| Docking | Capture-ready vs fast approach; capture flag set |
| NPCs / dialogue | One NPC dialogue greeting; trust change; one reactivity line |
| Photo | `_take_photo` adds 1 photo-log entry (headless: log only, no file — by design) |
| Upgrades / skills | Purchase + credit deduction; storage capacity 6→10; EVA tether 12→18 m; docking skill damping; trust/reactivity |
| Events / fuel / cameras / arm | Power-issue event effect + comms skip; fuel cost + block + refuel; external camera cycle incl. arm camera; arm IK within tolerance; world tiers distance-driven; station enclosure + markers on deck |
| Accessibility | High-contrast `[!]` warning marker; seated mode + rotation speed; control remap rebind + persist |
| Crew / animation | 6 NPCs; AnimationPlayers + 5 clips present; >=3 distinct accents; limb pivot moves under `idle_float`; glide while moving; talk/wave on dialogue; react on hook; player arms (layer 2, >=4 meshes, cull mask 3); legs/boots; external suit (layer 4, animating); EVA worker at worksite |
| Mocap | Clips present; dense quaternion tracks (>10 keys); finite/unit/varying rotations, swing >20 deg; loop closure <=5 deg on talk/glide; hips position stripped; `idle_float` still procedural (3.2 s, 11 tracks); EVA worker plays `reach_inspect` |

### NOT covered by the harness (by system)

| System | Not covered |
|---|---|
| Player / input | Real keyboard/mouse input through the InputMap in live play; push/pull (H/J); held-object rotation; catch of a moving object; throw-and-catch as a loop; heavy-vs-light feel; handrail traversal movement (only presence); braced interaction |
| Physics | Fragile impact damage via a real collision (only direct logic in probe3 — see T12); damage while never grabbed; tether attach UI / `tether.gd` behaviour; object-count / performance guard |
| Storage | Capacity-full behaviour (6/10); retrieve order; storing a damaged object; stored-object persistence across Continue (transform restore is in `_apply_saved_object_states`, untested by harness) |
| Missions | Wrong-delivery paths; out-of-order objective completion; `talk_control` via real play (T1); EVA inspect/replace at the worksite at real distances; mission failure / `fail_mission` / `restart_at_checkpoint`; reputation gating (`min_reputation`); follow-up unlocks in live play; completing a mission while another is active |
| Save/load | Corrupt JSON; wrong/missing version; partial/minimal saves; repeated save/load cycles; quit mid-mission then Continue (fresh process); pause-menu Load (T6); old-save backward compatibility (T7); photo PNG file on a rendered run (verified separately by this judge, see above) |
| Airlock / EVA | Invalid transitions (verified separately by this judge — all blocked, see Verified-positive); O2 to 0 and beyond (T11); tether overextend feedback; EVA movement at range; airlock use while EVA active / mid-cycle |
| Docking / travel | Flying 400 m and docking in the live scene; advanced (unassisted) docking mode; docking at the wrong port vs the mission target; fuel double-charge / re-route (T5/T19); refuel after Continue in a fresh process; unknown destination id |
| NPCs | Schedules over time; trust-threshold gating (`trust_thresholds` in `npcs.json` is read only for the job-offer greeting threshold in `npc.gd:talk()`); repeated mishandling; restricted-zone trust loss in live play; dialogue choices end-to-end |
| Events | Cooldowns / round-robin fairness / high-pressure gap; director guards (First Shift / travelling / reduced motion); event effects on held/secured/stored objects (T3); station-power restore path; `delayed_radio` message content |
| UI flows | Title New Game / Continue / Settings button presses; pause menu Save/Load/Quit buttons; tablet tabs; mission board accept in live play; dialogue choice handling; touch controls (disclosed unverified in README) |
| Upgrades / activities | Purchase via board UI (only direct `purchase_upgrade`); upgrades other than the 4 tested (tool kit, science module, comms already covered via event skip, camera system framing, arm camera covered, nav display covered only via purchase); cabin activities other than exercise/eat (drink, rest, organise, music, recordings, decorate, layout, suit accent) |
| Audio | Any audio assertion (streams load from source in the harness run; the export failure in T2 is invisible to the harness); volume / music enable paths |
| Performance / exports | Frame rate, Forward+ on a real GPU, memory, object-count limits; macOS/Windows exports (T18); Linux export played through (only smoke-launched) |
| Excluded | Multiplayer, VR — correctly absent, not findings |

## Findings

Severity per brief: Blocker = crash, data loss, corrupted save, harness/import
failure. Major = error spam, broken edge case, untested-but-claimed area, save
incompatibility. Minor = warning noise, small QA gap.

### T1 — Major — `unusual_signal` mission is soft-locked: its first objective can never complete in real play (Doc 09.3, Doc 17 P1/P2)

Evidence: `data/missions.json`, mission `unusual_signal`, objective 1 is
`talk_control`, type `talk`, `target_id` `mission_control`. The only
completion paths are `_on_npc_talked` (`scripts/main.gd`, requires the
`talked_to` signal with matching `npc_id`) and `_complete_talk_objective`
(same match, or empty target). No NPC node with id `mission_control` exists
in the live scene: `_spawn_npcs` (`scripts/main.gd`) spawns only station
`npc_marker` nodes — 6 ids (`reyes`, `okafor`, `park`, `haddad`, `novak`,
`chen`), confirmed by probe (`npc_ids=[...]`, `mission_control_npc_present=false`).
`mission_control` in `data/npcs.json` is `dialogue_only`, location `radio`.
The comms console interact path (`scripts/main.gd`, `comms_console` branch)
only shows a subtitle and never emits `talked_to` or completes the
objective. Probe (`judge5_probe.gd`): starting `unusual_signal` and calling
`_complete_talk_objective` for every existing NPC leaves the current
objective at `talk_control`; calling `_on_npc_talked("mission_control")`
directly (an event that can never be emitted) advances it to
`reach_derelict` — proving the handler works and the emitter is missing.
The harness `derelict_log_reading` check passes only because it calls
`complete_objective("talk_control")` directly, bypassing play. The player
can abandon the mission via the mission board (`start_mission` overwrites),
so this is a dead 200-credit mission, not a game-level lock.

Fix required: give Mission Control a real completion path — e.g. make the
comms-console interact complete `talk_control` (and only that objective),
or spawn/route a radio-talk interaction. Do not just retarget the objective
to an existing NPC without checking the fiction (radio-only contact).

Verify: fresh play (or a probe driving only real interact paths): start
`unusual_signal`, use the comms console / radio path, confirm the objective
advances to `reach_derelict` with no direct `complete_objective` call; add a
harness check that starts the mission and completes `talk_control` through
the same path the player uses.

### T2 — Major — The exported Linux build has no audio at all: every SFX and all ambience fail to load in the .pck (Doc 15.4/15.5, Doc 14.2 Audio)

Evidence: 60 s Xvfb run of the shipped binary
(`orbit-zero-builds/linux/orbit-zero.x86_64`, 73,519,416 bytes +
`orbit-zero.pck` 2,386,512 bytes, 7 Dec 01:12) logs, verbatim:
`WARNING: AudioManager: missing audio file res://assets/audio/click.wav (silent)`
for all 12 SFX + `hum_loop`/`breath_loop`/`music_loop` (15 warnings), then
`WARNING: AudioManager: ambience unavailable (no hum_loop)`. Root cause:
`scripts/core/audio_manager.gd`, `_load_one()` uses
`FileAccess.file_exists("res://assets/audio/<name>.wav")` and parses the raw
WAV bytes. That works from a source checkout (editor/headless runs find the
files on disk) but raw `.wav` files are imported resources in an export —
they are not addressable as `res://` files inside the `.pck`. Proof of the
divergence: the same 25 s Xvfb run of the project from source logs zero
audio warnings, and the rendered probe run lists all 15 streams loaded
(`audio_streams=[click, switch, grab, throw, impact, latch, radio_blip,
alarm_soft, camera_shutter, dock_clunk, repair, velcro, hum_loop,
breath_loop, music_loop]`). The harness cannot catch this: it runs from
source, where the files exist. Every `play_sfx` call in the export is
therefore silent, including dock, repair, and radio cues, and there is no
interior hum, EVA breathing, or music.

Fix required: load the imported streams with `ResourceLoader.load()` /
`load("res://assets/audio/<name>.wav")` (returns `AudioStreamWAV`) instead
of `FileAccess` + hand parsing, keeping the silent-on-missing behaviour.
Then re-export and re-run the exported binary under Xvfb, confirming zero
missing-audio warnings.

Verify: exported-binary Xvfb run log contains no `AudioManager: missing`
warnings; a rendered probe (or Mac check) confirms SFX/ambience actually
play. Add an export-smoke check that greps the exported run log for the
missing-audio warnings.

### T3 — Major — Dynamic events ignore held / secured / stored object states and corrupt them (Doc 10.3, Doc 14.4 state model)

Evidence (three sub-cases, all probed live on the real scene):

1. Secured: toolbox secured via the harness-pattern secure path
   (`secured=true`, `frozen_check=true`, state `secured`). After
   `EventDirector.trigger_event("loose_toolbox")`, state is `loose`,
   `freeze=false`, position teleported near the player
   (`(-2.02,-0.5,-3.2)` mount → `(-1.51,-0.20,-3.10)`). Code:
   `scripts/missions/event_director.gd`, `_unsecure_one_object()` sets
   state `loose`, `freeze=false`, and teleports, with no state check.
   A secured object — which Doc 17 says must "remain attached" — is
   silently unsecured by a timer event.
2. Held: toolbox held (`try_grab` true). After the same event,
   `holding_after=true`, position stays at the grab anchor
   (`(0.28,0.31,-1.15)`), but `physics_object` state reads `loose`
   while `GrabSystem.held_object` is still set — state and holder
   disagree, and the event's "drifting toolbox" never materialises.
3. Stored: food packet stored (`stored=true`, `stored_count=1`, state
   `stored`, `visible=false`). After
   `trigger_event("floating_food_packet")`, the invisible stored object
   is teleported (`(-0.77,0.15,-0.30)` → `(-2.30,0.40,0.30)`) while
   remaining `stored`/`visible=false`. Code: `_drift_object_near_player()`
   teleports with no state/freeze check.

Fix required: in both effect helpers, skip objects whose state is `held`,
`secured`, or `stored` (and, for the toolbox event, prefer a genuinely
loose toolbox or spawn the drifting copy the event text describes in
`data/events.json`: "spawn a loose toolbox object"). If the design intends
events to defeat securing, that must be a stated rule with player feedback,
not a silent teleport.

Verify: probe/harness checks for all three states: secure the toolbox,
store the packet, hold an object, trigger both events, assert state,
freeze, visibility, and position are unchanged (or the intended feedback
appears).

### T4 — Major — Delivery objectives complete by talking / arriving, with no check that the player carries the parcel (Doc 09.3, Doc 03.2)

Evidence: probe (`judge5_probe.gd`): `payload_delivery` advanced to
`deliver_payload` (target `haddad`), player at spawn `(0,0.2,-0.5)`,
`holding=false`, parcel still at the hauler. Calling
`_main._complete_talk_objective(haddad)` completed the mission
(`mission_cleared=true`, credits 150→270, full 120 reward). Code:
`scripts/main.gd`, `_complete_talk_objective()` completes a `deliver`
objective on matching `npc_id` alone, and `_talk_to_npc()` calls it on
every talk, before any dialogue choice. Delivering to the wrong person is
correctly blocked (talking to `reyes` leaves `deliver_payload` current).
The place-delivery variant has the same hole: `_check_objectives()` completes
`deliver` to `station_social_area` on player proximity alone
(`distance < 4.0`), e.g. `station_errand` `carry_case`, regardless of what
is carried. The fragile penalty (T12) is the only delivery check, and it
only reduces the reward.

Fix required: require the delivery object to be held (or recently
delivered/stored with the recipient) when a `deliver` objective completes:
check `GrabSystem.is_holding()` + held object id, or a "carrying parcel"
flag set on grab and cleared on completion. Apply to both person and
place deliveries.

Verify: probe/harness: talk to Haddad empty-handed → objective does not
complete; carry the case to Haddad → completes; arrive at the social area
empty-handed → `carry_case` does not complete.

### T5 — Major — Quitting mid-travel then Continue loses the route but keeps the fuel charge and the `travelling` flag (Doc 12.7, Doc 14.7)

Evidence: two-process probe. Stage 1 (fresh process): `_set_nav_target`
charges fuel 100→84.02, sets `travelling=true`, `save_game()` returns true.
Stage 2 (fresh process): `_start_game(false)` (Continue) reports
`nav_target=''`, `travelling=true`, `fuel=84.02`, `_docked={}`. The route
(`_nav_target`, session-only in `scripts/main.gd`) is not saved; the flag
(`GameState.flags`, saved) and the charge (saved in settings) persist.
Consequences: the player paid for a route they no longer have, and
high-pressure events stay suppressed (`EventDirector.request_event` skips
them while `travelling` is true) until the next successful dock — which
also clears the flag only via `_on_docked`. In the same process,
quit-to-title + Continue keeps the stale route instead (probe1:
`nav_target='meridian_station'` after `_quit_to_title` + `_start_game(false)`),
so the two quit paths behave differently.

Fix required: persist the nav target (or clear `travelling` on load when no
route is restored), and refund-or-restore consistently: either save
`_nav_target`/`_nav_target_pos` in the save file and restore them on
Continue, or clear `travelling` in `_start_game(false)` when no route is
restored. Pick one and make both quit paths agree.

Verify: two-process probe: set route → save → quit process → Continue in a
fresh process → assert route present with fuel already charged and
`travelling=true`, OR route absent with `travelling=false` (and fuel
refunded/restored per the chosen rule); repeat for same-process
quit-to-title + Continue.

### T6 — Major — Pause-menu Load restores credits/flags only; player and object positions stay stale, behind a "Loaded." message (Doc 14.7, Doc 17 P1 save/load)

Evidence: code: `scripts/ui/pause_menu.gd`, `_on_load()` calls only
`SaveSystem.load_game()` and sets the status label to `"Loaded."`.
`load_game()` restores `GameState`/`MissionManager` state and the scanned
object-state dictionary, but nothing in the pause path calls
`_apply_saved_object_states()`, moves the player, clears `_docked` /
`_nav_target`, or refreshes the HUD — all of which only `_start_game(false)`
in `scripts/main.gd` does. Probe (`judge5_probe.gd`): save at credits 500,
player `(0,0.2,-0.5)`, laptop `(0,0.2,-1.0)`; move player and laptop to
`(9,9,9)`, set credits 5; `load_game()` returns true, credits restore to
500, but player and laptop remain at `(9,9,9)`. A player who "loads" from
pause mid-mission gets restored mission progress in the wrong place with
the wrong world state.

Fix required: make pause Load perform the same restore as Continue
(player position, object states/transforms, dock/nav state, HUD refresh),
or remove/relabel the pause Load button so it does not promise a full
restore. At minimum, do not print "Loaded." for a partial restore.

Verify: probe driving the pause menu's load path (or the shared restore
function): save → move → load → assert player position, a moved object's
position/state, and the HUD objective match the saved state.

### T7 — Major — Save-version gate rejects every non-v1 save as "corrupt", contradicting the documented "old saves load" behaviour; a minimal v1 save silently resets credits to 150 (Doc 14.7, CONTRACTS.md Save)

Evidence: `scripts/core/save_system.gd`, `load_game()`:
`if int(data.get("version", 0)) != SAVE_VERSION: back up as corrupt, return false, GameState untouched`. Probe: a save with no `version` key
(pre-versioning format, version reads as 0) → `load=false`, credits
unchanged, corrupt backup written; `version: 2` → same rejection. Yet
`CONTRACTS.md` states "Save format version stays 1; `from_dict` fills
missing keys, so old saves load" — `from_dict` tolerance is unreachable
for any save that lacks `version == 1`, because the gate fires first.
Separately, a well-formed v1 save containing only `{"version": 1,
"settings": {}}` loads successfully and resets credits to 150
(`scripts/core/game_state.gd`, `from_dict()`: `credits = int(data.get("credits", 150))`),
silently granting starting credits to a save that never recorded them.
Corrupt JSON itself is handled safely (backup + `false` + untouched state,
verified by probe) — that part is correct and is not the finding.

Fix required: decide the real compatibility policy and implement it:
either accept version-0/missing-version saves by migrating through
`from_dict` (with explicit defaults), or document that only v1 loads and
remove the "old saves load" claim. For partial v1 saves, do not default
missing `credits` to 150 — preserve the current value or reject the save
as incomplete, and log which keys were missing.

Verify: harness/probe save-compat matrix: no-version, v0, v1-full, v1-minimal,
v2, corrupt JSON, truncated JSON — assert load result, credits, and backup
behaviour for each, per the documented policy.

### T8 — Major — Session state is not reset by `_start_game`: `_on_station` (and friends) leak across quit-to-title and New Game (Doc 14.2/14.7)

Evidence: probe (`judge5_probe.gd`): set `_main._on_station = true`
(simulating a station transit), call `_quit_to_title()`, then
`_start_game(true)` (New Game) → `_on_station` is still `true`, while the
player spawns at `SPAWN_POS` in the shuttle. Code: `scripts/main.gd`,
`_start_game(true)` resets only `_pushed_off_done`, `_look_total`,
`_inspected_kestrel`, and `_docked`; it never resets `_on_station`,
`_pre_transit_pos`, `_nav_target`, `_transit_active`, `_pending_mission`,
`_event_timer`, `_camera_index`, or `_hoop_prev_side`. `_quit_to_title()`
likewise resets none of them. `_on_station=true` changes interact dispatch
(hatch-panel return path) and transit behaviour for a player who is
physically in the shuttle.

Fix required: reset all session-only vars in one place called by both
`_start_game(new_game)` branches and `_quit_to_title()` (or initialise
them in `_start_game` unconditionally before the new/continue split).

Verify: probe: transit to the station (or set the vars), quit to title,
start New Game, assert `_on_station=false`, `_nav_target=""`,
`_transit_active=false`, `_pending_mission=""`; same for Continue.

### T9 — Major — `MissionManager.complete_objective` jumps out of order, skipping intermediate objectives (Doc 09, Doc 17 P1)

Evidence: `scripts/missions/mission_manager.gd`, `complete_objective()`:
if the named id is not current, it scans the objective list, sets
`_objective_index` to that entry, marks it, and advances — intermediate
objectives are never marked complete and their flags are never set.
Probe (`judge5_probe2.gd`): `first_shift` at index 0 (`look_around`);
`complete_objective("secure_toolbox")` → index 6, current `use_tablet`,
skipping `push_off`, `stop_drift`, `handrail_traverse`, `grab_toolbox`.
Real-play reachability: the guarded dispatch paths
(`_complete_objective_if_current`, `_handle_generic_target_interact`) only
complete the current objective, but the EVA paths do not guard:
`eva_controller._complete_objective_for()` and `replace_module()` call
`complete_objective("<derived id>")` for whatever module the player
inspects/replaces, and `_on_docked`/`_check_objectives` can complete a
later objective's id if its trigger fires early. Skipped steps also lose
their checkpoint/flag state, so a later `restart_at_checkpoint` or save
sees a gap.

Fix required: `complete_objective` must only complete the current
objective (warn + ignore otherwise), or, if out-of-order completion is
intended, mark every skipped objective complete (flags + `_completed_ids`)
and document that rule. Guard the EVA call sites to the current objective.

Verify: probe: with `first_shift` at index 0, call the EVA inspect/replace
and dock paths for later objectives and assert the index does not jump;
add a harness check that `complete_objective` with a non-current id leaves
the index unchanged (or marks skipped steps, per the chosen rule).

### T10 — Major — No save on quit: quitting from pause or the title screen silently discards all unsaved progress (Doc 17 P1, Doc 18.2 "recover from mistakes")

Evidence: `save_game()` callers in the codebase are only: pause-menu Save
button, tablet settings save, and `_refuel()`. Neither
`scripts/main.gd` `_quit_to_title()` nor `scripts/ui/title_screen.gd`
`_on_quit()` (`get_tree().quit()`) saves or warns. There is no autosave
on mission completion, docking, or quit. A player who plays 20 minutes,
never opens the pause Save button, and quits from pause loses everything
since the last explicit save — and Continue then restarts from the old
save (or, with no save file, the Continue button is disabled entirely).

Fix required: save on quit-to-title (or prompt "Save before quitting?")
and on application quit, or document prominently that progress is only
kept via explicit Save. The silent path is the defect, not the absence of
autosave per se.

Verify: probe: play, advance a mission, quit via the pause/menu path
without explicit save, relaunch, Continue → assert the advanced state is
present (or the prompt appeared).

### T11 — Minor — O2 at 0 has no consequence beyond flags; `o2_empty` and `tether_taut` are write-only, and `tether_taut` never clears (Doc 04.7, Doc 18.2)

Evidence: `scripts/eva/eva_controller.gd`, `_process()`: O2 depletes at
0.5/s, warns at 30 (`o2_warning`), prompts return at 10 (`o2_critical`),
and at 0 "never hard-fails: hold at 0, flag `o2_empty`, keep prompting
return". Probe: after 240 s of `_process` time, `o2=0.0`, state stays
`eva`, warnings fired once each (`warns=1, crits=1`), `o2_empty=true`,
and the player can remain at 0 O2 indefinitely; `end_eva` + `start_eva`
refills to 100. Grep: `o2_empty` is read nowhere outside the controller
and `WIRING_C.txt`; `tether_taut` signal has no listener in `main.gd`/`hud.gd`
(the controller emits it and sets flag `tether_taut=true`, which is never
set false — probe: flag stays true after returning inside tether range).
The HUD O2 readout updates only via `set_suit` in the per-frame HUD update,
with no distinct empty state. This matches the documented "never
hard-fail" design, so it is Minor, not a missing feature — but Doc 18.2
asks whether players "understand how to recover from mistakes", and at 0
O2 the only recovery signal is the one-time critical warning.

Fix required: confirm the design intent with Vatsal (no-fail vs forced
return). At minimum: clear `tether_taut` when back in range, surface a
persistent "O2 EMPTY — return to airlock" HUD state at 0, and connect or
remove the `tether_taut` signal.

Verify: EVA probe to 0 O2 asserting HUD text/flag state; tether probe
asserting the flag clears on return; or a recorded design decision that
no-fail is intended.

### T12 — Minor — Fragile cargo: damage signal is not connected until the first state change, and a standing medium throw cannot reach the damage threshold (Doc 09.3, Doc 04.4)

Evidence: `scripts/physics/physics_object.gd`, `set_state()` connects
`body_entered` only when the object has the `fragile` meta, and returns
early when the new state equals the current state. Probe: the
`payload_case` (hand-placed in `cargo_vehicle.tscn`, `metadata/fragile =
true`, initial state `loose`) has `body_entered` NOT connected before any
state change — so an object that is never grabbed, or one moved by an
event teleport (which sets no state), cannot be damaged by collision at
all. Once grabbed, the connection exists and real impacts work: probe3
wall-throw (player velocity −2 m/s + medium throw 3.5) → state `damaged`,
`damaged_payload_case=true`, and completing `payload_delivery` in the
same session pays 90 instead of 120 (penalty works). Correction to an
earlier hypothesis: the flag name is consistent — `physics_object` sets
`damaged_<object_id>` = `damaged_payload_case`, exactly what
`MissionManager.complete_mission()` reads; a flag-mismatch theory was
tested and disproved (probe3 delta 90). Remaining gap is tuning: medium
throw power is 3.5 (`grab_system.gd`, `THROW_POWER`) vs the 4.0 m/s damage
threshold, so a standing throw (probe2 trial 0: state stays `loose`, no
damage) can never damage the medium case; the player must already be
moving (max speed 6.0, `player_controller.gd`).

Fix required: connect `body_entered` in `_ready()` for fragile objects
(or whenever the meta is present), independent of state changes; review
the 4.0 threshold against throw powers so a deliberate hard throw from
rest can damage fragile cargo, or document that motion is required.

Verify: probe: fragile object with no prior grab, collided at >4 m/s
relative speed → damaged + flag; standing medium throw at a wall →
damaged (or documented otherwise).

### T13 — Minor — Station rail drift (±2 m) moves the deck and dock ports away from the static positions the transit and deck logic assume (Doc 06, Doc 14.6)

Evidence: `scripts/world/world_manager.gd`, `_process()`: far locations
drift `position = base + (cos(angle)*2.0, sin(angle)*1.0, 0)` at
`angle = _rail_time * 0.02`. Probe: over 200 × 0.5 s simulated steps, the
station node's distance from its offset `(0,0,-400)` reaches 2.00 m.
Transit and deck targets use the static offset
(`_reach_position("meridian_station")`, `+ Vector3(4,0.2,10)`), not the
live node position, and the player standing on the deck does not ride
the rail — so the deck slowly slides under/away from the player and the
dock ports drift relative to the docking evaluation (which uses live
port positions). The effect is slow and small; whether it is visible or
felt needs a Mac check.

Fix required: either exclude the station (or its deck/dock children)
from rail drift, or compute transit/deck/dock targets from the live
station node position, or parent the on-station player transform to the
drifting frame. At minimum, measure the live offset at transit time.

Verify: probe asserting station-node position vs transit target stay
within tolerance over simulated time, and a Mac visual check of the deck
while standing on it.

### T14 — Minor — HUD suit readout misreports upgraded capacity: O2 clamped to 100% and tether length hardcoded to 12 m (Doc 11.5, Doc 13)

Evidence: `scripts/ui/hud.gd`, `set_suit()`: O2 text is
`clampf(o2_percent, 0.0, 100.0)` — with the EVA Carrier upgrade the
capacity is 125 (`eva_controller.get_o2_capacity()`), so the label reads
100% until O2 falls below 100. `scripts/main.gd` HUD update passes
`"Tether %.1f m / 12 m"` hardcoded, while `get_tether_length()` returns
18.0 with the same upgrade. Both are display-only; the underlying values
are correct (harness `upgrade_eva_tether` passes).

Fix required: pass capacity and tether length into `set_suit` (or read
them from the EVA controller) and format against the live values.

Verify: with the EVA Carrier upgrade, start EVA and assert the HUD shows
125% (or "125/125") and "/ 18 m".

### T15 — Minor — README verification claims are stale and self-contradictory; GAP_AUDIT counts cannot be independently recounted from the file (Doc 17 Definition of Done: documentation)

Evidence: `README.md` states the harness runs "60 checks" (verified
section, also "4 ObjectDB instances leaked"), "72 passed" (mocap section),
while the current harness runs 79 checks and this judge reproduced 79/0
with 8 leaks. `GAP_AUDIT.md` tail arithmetic (132 rows → +4 mocap rows =
136; Implemented 108+4=112, Partial 16, Missing 2, Excluded 6) is
internally consistent and its M.1–M.4 rows exist, but a naive recount by
grepping the whole file (`| Implemented |` 92, `| Partial |` 94, etc.)
does not reproduce those numbers because the file retains historical
quoted rows alongside the live tables. The 112/16/2/6 claim is therefore
taken on the tail section's word, not independently verified.

Fix required: update the README verified section to 79 checks / 8 leaks
(or the current numbers at fix time), delete the superseded 60/72 claims,
and either make `GAP_AUDIT.md` machine-countable (one live table) or add
the counting method beside the counts.

Verify: grep the README for a single harness count matching the harness
`RESULT` line; recount the audit by its stated method.

### T16 — Minor — ObjectDB leaks at exit on every run, count varies by path (8 harness, 4 Continue-only) (Doc 14, Doc 18 validation)

Evidence: harness exit: `WARNING: 8 ObjectDB instances were leaked at
exit`; fresh-process Continue-only probe (stage 2): `4 ObjectDB instances
were leaked`. No crash or visible defect was observed in any run; the
leaks appear on `quit()` with the scene still alive (harness quits
mid-scene; a fresh `EVAController` node is created and freed in the
harness EVA section). The count varying by path suggests more than one
leak source, and no `--verbose` identification was run.

Fix required: run the harness with `--verbose`, identify the leaked
object types, and free/queue-free the scene + manually created nodes
before `quit()`. If the leaks are Godot-exit noise with no growth over
repeated save/load cycles, record that with the verbose output.

Verify: harness exit log shows `0 ObjectDB instances were leaked`, or a
verbose listing filed as accepted noise with evidence.

### T17 — Minor — `fail_mission` / `mission_failed` is dead code: no caller, no listener (Doc 09, Doc 17)

Evidence: grep over `scripts/`: `mission_failed` appears only in the
signal declaration and `fail_mission()` in
`scripts/missions/mission_manager.gd`; nothing calls `fail_mission()` and
nothing connects to `mission_failed`. Mission failure therefore has no
in-game path; recovery is only via `restart_at_checkpoint()` (also
uncalled by any UI/harness path found) and abandoning via the board.

Fix required: either wire a real failure condition + UI response, or
remove the dead API and document that missions fail forward only.

Verify: grep shows a caller and a listener, or the API is gone.

### T18 — Minor — macOS/Windows export presets are present but untested, and cannot even be built on this VM: no macOS/Windows export templates are installed (Doc 14, Doc 16)

Evidence: `export_presets.cfg` has three presets: Linux (preset.0),
Windows (preset.1, `orbit-zero.exe`), macOS (preset.2,
`ORBIT ZERO.app`, architecture=1). `orbit-zero-builds/` contains only
`linux/`. `~/.local/share/godot/export_templates/4.7.2.stable/` contains
only `linux_debug`/`linux_release` (+ symlinks). The README discloses
"macOS and Windows presets untested", which is accurate — this finding
records the stronger fact that they are unbuildable here, so the first
macOS/Windows export attempt (on Vatsal's Mac, or after downloading
templates) is entirely unproven, including icon, signing/notarisation,
and the `Forward Plus` renderer path. Do not treat the Linux smoke run
as export coverage.

Fix required: on a machine with the templates (Vatsal's Mac for macOS),
build both presets, smoke-launch each, and record sizes + launch logs;
add the template-download step to the README build notes if the VM is to
build them.

Verify: build logs + launch logs for all three presets, filed with the
release.

### T19 — Minor — Every route set charges fuel with no refund, including re-setting the same route and invalid destinations (Doc 12.7)

Evidence: `scripts/main.gd`, `_set_nav_target()`: cost is deducted
immediately on route set (`fuel - cost`, cost clamped 5–40), before any
flying or docking, and again on every re-set. Probe: fuel 100 →
84.02 → 68.04 for two identical sets. `WorldManager.get_location_offset()`
returns `Vector3.ZERO` (shuttle origin) for an unknown id, so an invalid
destination still charges the minimum 5 fuel and sets `travelling=true`
with no reachable target. (The auto-route after `a_loose_end` in
`_on_mission_completed` also charges via the same path.) Fuel is
plentiful (100, free refuel while docked), so impact is low, but the
charge-before-travel + no-refund rule means a misclick or a re-route
costs fuel for nothing.

Fix required: charge on docking/arrival (or refund on re-route/cancel),
and reject unknown destination ids before charging.

Verify: probe: set route twice → fuel charged once; set unknown id →
rejected with no charge and no `travelling` flag.

### T20 — Minor — Mishandling near NPCs has no trust consequence and is rate-limited into silence; the restricted-zone reaction does cost trust (Doc 07.6)

Evidence: `scripts/main.gd`, `_on_object_released()`: a release at
≥3 m/s within 5 m of an NPC shows the `mishandling` line but changes no
trust. `_check_restricted_zone()` does `add_trust(npc, -1)` for the
`restricted` reaction. `scripts/npcs/npc.gd`, `react_to()`: a 10 s
per-NPC rate limit returns `""` for every repeat — probe: first
`react_to("mishandling")` returns "Careful with that…", the immediate
second returns `""`. Repeatedly throwing objects past the same crew
member therefore produces one line, then nothing, with no standing
consequence.

Fix required: decide the intended consequence (trust loss on mishandling
like the restricted zone, escalating lines, or explicitly none) and
implement it consistently; if the 10 s limit is intended, keep it but
make the first reaction carry the consequence.

Verify: probe: throw near an NPC twice → assert the documented trust/line
behaviour both times.

### T21 — Minor — Performance is unprofiled: no profiling code, no frame/object guards (Doc 14.6, Doc 18.1 "Performance degrades")

Evidence: grep over `scripts/` + `project.godot` for profiling/FPS hooks:
none. `GAP_AUDIT.md` lists performance as Partial ("not profiled on this
VM"). The scene is non-trivial (964 nodes in the live tree incl. 45
physics objects, 6 locations always loaded, Jolt physics at 60 ticks/s,
`project.godot` Forward Plus + MSAA 2x) with no object-count guard, no
streaming/LOD (tiers are near/far labels + rail only, Doc 14.6), and no
recorded profile on any hardware. This judge's only timing evidence is
software rendering on a 1.5-CPU VM (scene load 13.5 s, ~0.4 fps over 60
frames), which says nothing about Mac performance and must not be used
as such.

Fix required: profile on the Mac (frame time, physics time, draw calls,
memory) over a 15-minute session covering cabin, EVA, docking, and the
station deck; record the numbers; add an object-count guard or streaming
only if profiling shows a need.

Verify: a dated profile note with Mac hardware, build, scene, and numbers,
referenced from `GAP_AUDIT.md`.

## Verified-positive (tested, works — do not regress)

- Import exit 0, harness 79/0 (reproduced). All 8 data JSON files valid.
- Airlock invalid transitions all blocked (probe): hatch in
  pressurised state, repressurise from pressurised, double-depressurise
  all return false; valid cycle passes (harness).
- Fragile penalty works on a real impact (probe3): wall throw →
  `damaged` + flag; `payload_delivery` pays 90, not 120, in the same
  session; the damage flag survives grab/release (state returns to
  `loose`, flag persists).
- Wrong-person delivery blocked (probe): talking to Reyes does not
  complete `deliver_payload` for Haddad.
- Zero-credit safety (probe): purchase with 0 credits fails, credits
  stay 0; `add_credits(-999)` floors at 0, no debt.
- Corrupt-save safety (probe): corrupt JSON → `load_game` false, backup
  written to `orbit_zero_save.corrupt.json`, GameState untouched.
- Repeated save/load stable (probe): 20 save/mutate/load cycles restore
  credits 321 every time.
- Fuel block + refuel (harness + probe): fuel 1.0 blocks travel; fuel
  exactly equal to cost is allowed and drains to ~0; refuel restores 100
  while docked.
- O2 warnings fire (probe): warning at 30, critical at 10, exactly once
  each; O2 refills on EVA restart.
- NPC reactivity rate limit works as coded (probe T20); restricted-zone
  path exists with trust cost.
- Station-power restore path exists in code
  (`_restore_station_light_strips`, called on `station_panel` repair);
  not probed live — do not claim it verified.
- No secrets/credentials in the project; mocap attribution complete;
  no executables in the project or mocap sources.
- Photo PNG file writing verified on a rendered run (see reproduced
  numbers above).

## Counts

- Blocker: **0**
- Major: **10** (T1–T10)
- Minor: **11** (T11–T21)
- Total findings: **21**

No Blockers were found: nothing crashed, no save was corrupted by the
game itself, and the harness/import claims reproduce exactly. The two
highest-priority fixes are T1 (dead mission) and T2 (silent export);
T3–T10 are all save/state integrity issues that should be fixed before
the build is presented as complete. Everything in T11–T21 is small,
but T15/T16/T18 are documentation/verification hygiene that will
otherwise keep producing false confidence in future rounds.
