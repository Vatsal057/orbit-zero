# JUDGE 2 — Gameplay & Systems: Findings

**Judge:** JUDGE 2 (Gameplay & Systems), ORBIT ZERO council of judges.
**Date:** 2026-12-07 (IST). **Build:** Godot 4.7.2 project at `~/workspace/orbit-zero-game/godot/`.
**Method:** played the real game under Xvfb on a scratch copy only (`/tmp/judge2-godot`; the
original project and docs were never edited — verified: no driver/probe files exist in the
original tree). A SceneTree driver loaded the real main scene, pressed real actions
(`Input.action_press`, real `_handle_interact_press` dispatch), drove the real player
controller, grab system, mission manager, docking, EVA and save system, and captured
screenshots. Teleports were used ONLY as labelled stand-ins for long transit legs (400 m
flights), plus one bounded open-space flight segment that was flown for real (417 m →
370 m at the 6 m/s cap). All 21 missions were attempted. A second, focused probe run
settled the talk/board/secure questions (torso aim + dialogue-speaker logging, crew-dispersal
waits, hold-to-carry secure at the mount).

**Docs read in full:** Docs 01–18, `DECISIONS_AND_OPEN_QUESTIONS.md`, `GLOSSARY.md`,
`FUNCTION_INVENTORY.md`, `GAP_AUDIT.md`, `README.md`, all `godot/data/*.json`.
**Excluded (not findings):** multiplayer (P3), VR, Docs 19–21 (research), the rejected web
Space prototype. All names are fictional.

**Status key for the mission table.** `Completed` = finished end-to-end in a driven run.
`Blocked` = no completion path exists in play (hard blocker). `Blocked*` = blocked in the
scripted attempt, but a retry/completion path for the failing step is evidenced by a probe
or a sibling mission; the mission was still not completed end-to-end, and the underlying
defect is a numbered finding below. `Untested` = not driven at all (none).

## Mission-by-mission completion table

| # | Mission | Status | Evidence |
|---|---|---|---|
| M1 | First Shift (`first_shift`) | Completed | Real inputs end-to-end: look, push-off (wall 0.94 m), stop, handrail, grab + secure toolbox, tablet, airlock. Credits 150 → 200. `02_01_first_shift_start.png`, `03_02_first_shift_done.png` |
| M2 | A Loose End (`a_loose_end`) | Completed | Grab + secure drifting camera, Earth-facing photo. Credits 200 → 240. Fuel silently charged 100 → 84 on completion (G10). `04_03_loose_end_done.png` |
| M3 | Station Arrival (`station_arrival`) | Blocked* | Reach (via station-centre pass), docking capture (2 m probe), transit, Reyes talk all verified; board opened only in probe P2 after crew dispersal; Close softlocks (G1); not completed end-to-end. `05_04_station_approach.png`, `06_05_docked_station.png`, `07_06_station_deck.png`, `probe_20_board_open.png` |
| M4 | Payload Delivery (`payload_delivery`) | Blocked* | Reach, grab, dock verified. Deliver failed in attempt (holding trap G7 + wrong-NPC talk G6). Deliver-by-talk pattern proven by M20. Not completed end-to-end |
| M5 | Outside Inspection (`outside_inspection`) | Completed | Suit prep, EVA out, hull + satellite proximity inspects, return. Credits 240 → 340. `08_07_eva_outside.png`, `09_08_back_inside.png` |
| M6 | Replace the Unit (`replace_the_unit`) | Blocked | Two T presses at the module: no effect, `replaced_flag=false`, still on `inspect_unit`. Module has no collider (G3). `10_09_kestrel_module.png` |
| M7 | Orbital Photography (`orbital_photography`) | Completed | 3 photos + talk to Okafor. Credits 340 → 430. Sunrise check absent (G19) |
| M8 | Lost Cargo (`lost_cargo`) | Blocked* | Inspect-then-grab trap reproduced live (G7); re-grab path proven in-run; deliver failed in attempt (G6). Deliver pattern proven by M20. Not completed end-to-end |
| M9 | Unusual Signal (`unusual_signal`) | Blocked | `talk_control` uncompletable: no `mission_control` NPC exists; all 6 crew talked, none advances it (G4). Downstream (logs, photo, report) verified via forced-objective probe; probe run completed the mission only with the first objective bypassed. `11_10_unusual_signal_blocked.png`, `12_11_derelict.png` |
| M10 | Cargo Delivery (`cargo_delivery`) | Blocked* | Grab verified; deliver failed in attempt (G6). Deliver pattern proven by M20. Not completed end-to-end |
| M11 | Small Repair (`repair_small`) | Blocked* | `talk_park_repair` failed in attempt (G6); probe P1 proves the same talk pattern completes on retry (Park, attempt 6). `repair_panel` step untested |
| M12 | Inspection (`inspection`) | Blocked* | Both fitting T presses hijacked (G6); probe P4 got no clear deck window in 48 dispersal ticks, so the inspect path was never exercised in clear conditions |
| M13 | Science Experiment (`science_experiment`) | Blocked* | Both science-kit T presses hijacked (G6); setup/observe path untested in clear conditions |
| M14 | Photo Earth (`photo_earth`) | Completed | Single Earth photo completed it. Credits 630 → 665 |
| M15 | Zero-G Hoops (`zero_g_hoops`) | Completed | Both hoops completed by ball plane-crossing. Credits 665 → 695. Throw-through-hoop path untested (see Notes). `13_12_hoops_platform.png` |
| M16 | Tool Recovery (`tool_recovery`) | Completed | Probe P3b: secure completed at 0.25 m from mount_01 while holding grab (hold-to-carry). Main-run failure was a teleport artefact (held object lagged 14 m) |
| M17 | Station Errand (`station_errand`) | Blocked* | `talk_chen` failed in attempt (G6); `carry_case` and optional `find_checklist` steps untested. Checklist is `optional: true` but the flag is ignored (G11) |
| M18 | Camera Calibration (`camera_calibration`) | Blocked* | Reach, calibrate (T at CalibrationTarget Area3D) and photo verified; `report_park` talk failed in attempt (G6; P1 pattern applies). Not completed end-to-end |
| M19 | Navigation Practice (`navigation_practice`) | Completed | 3 reach legs + dock probe. Credits 695 → 755 |
| M20 | Salvage Run (`salvage_run`) | Completed | 3 grabs + deliver to Haddad via talk. Credits 755 → 865. Reached only via direct start: at station rep 18 the board did not offer it (G2) |
| M21 | Rescue Recovery (`rescue_recovery`) | Blocked* | Inspect + stabilise (2nd T, same node) verified; `report_reyes` talk failed in attempt (G6; P1 pattern applies). Not completed end-to-end |

**Totals: Completed 9 · Blocked 2 · Blocked\* 10 · Untested 0.**

## Findings

### G1 — Blocker — Mission-board Close softlocks the game
- **Doc:** 09 (mission structure), 13 (HUD/UI), 17 (playtest checklist).
- **Evidence:** `scripts/ui/mission_board.gd:237-239` — `_on_close()` only hides the board and
  emits `closed`. A grep of all `scripts/` finds **no connection to the `closed` signal**
  anywhere (`main.gd`/`ui_manager.gd` never handle it; `_process` has no BOARD branch).
  Probe P2: board opened (mode 5), Close called via the real button handler → mode stayed **5**,
  `player physics=false`, no input path back. Screenshot `probe_20_board_open.png`.
  The only escape is accepting a mission. A player who opens the board to *check* it
  (exactly what M3 `check_board` asks for) and presses Close is frozen.
- **Fix required:** on `closed`, return to PLAYING mode, re-activate the player and show the
  HUD (same recovery as the pause-menu resume path), or remove the Close button until a
  working close path exists.
- **Verify:** open the board from the deck, press Close, confirm mode returns to PLAYING,
  the player moves, and T works again; repeat after accepting and after declining.

### G2 — Blocker — Mission-board gating hides 15 of 21 missions forever
- **Doc:** 09 (mission structure), 11 (progression/reputation gating).
- **Evidence:** `scripts/missions/mission_manager.gd:197-211` — `get_available_missions()`
  offers only starter missions (`first_shift`, `a_loose_end`), missions with flag
  `unlock_<mission_id>`, or already-started missions. In `data/missions.json` the only
  reward unlocks that name real mission ids are `station_arrival` (from First Shift) and
  `cargo_delivery` (from `payload_delivery`, itself unreachable); every other reward
  unlock names a non-mission flag (`side_jobs`, `station_social_area`, `camera_system_basic`,
  `unusual_signal_hint`, `discovery_log`, …). Live: after M1+M2 the board offered only
  `first_shift,a_loose_end,station_arrival`; at station reputation 18 it still did not offer
  `salvage_run` (whose `min_reputation` is only `{"station": 10}`), and `rescue_recovery`
  never appeared. Missions become board-visible only after being started by other means.
- **Fix required:** make every mission reachable from the board: add real unlock flags
  (or chapter/reputation rules per Doc 11) for all 21 missions, and/or offer the next
  chapter's missions on completion of the previous one. Decide the intended gating and
  encode it in data, not just in code comments.
- **Verify:** fresh save, complete M1+M2+M3 through the board UI only, and confirm each
  subsequent mission appears on the board at the intended point; confirm `salvage_run`
  appears at station rep ≥ 10.

### G3 — Blocker — Replace the Unit is uncompletable: the module has no collider
- **Doc:** 04 (EVA repair), 09 (mission structure).
- **Evidence:** `scenes/world/satellite_worksite.tscn:135-146` — `ReplaceableModule` is a
  bare `Node3D` (metadata `module_id=kestrel2_unit`, group `mission_object`) with only
  `MeshInstance3D` children and **no collision shape**. `main.gd:839` routes module
  interaction only when the aim ray's collider is the module node; `_aimed_node()`
  returns the ray collider, and the ray passes through the mesh and hits the worksite
  `Colliders` StaticBody instead. `main.gd:1320` `_handle_module_interact` is therefore
  unreachable. Live M6: two T presses at 2 m from the module — no effect,
  `replaced_flag=false`, objective stuck on `inspect_unit`. Screenshot
  `10_09_kestrel_module.png`. The briefing's "EVA or robotic arm" alternative does not
  exist either (G13). The Tool Kit one-press path cannot rescue this: it sits behind the
  same unreachable handler.
- **Fix required:** give `ReplaceableModule` a collision shape (Area3D/StaticBody) on a
  ray-visible layer, or add a proximity-based module interaction within replace range.
- **Verify:** EVA to the worksite, aim at the module, T once (inspect subtitle + objective
  advances), T again (replace, `module_replaced` fires, Park talk completes the mission).

### G4 — Blocker — Unusual Signal is uncompletable: `mission_control` does not exist in play
- **Doc:** 09 (mission structure), 08 (NPCs).
- **Evidence:** `data/npcs.json:277` — `mission_control` is `dialogue_only: true` with no
  scene marker and no NPC node (6 NPC nodes exist: reyes, okafor, park, haddad, novak,
  chen). `data/missions.json` `unusual_signal` first objective is
  `talk_control`, type `talk`, `target_id: mission_control`. No radio/console path to
  Mission Control exists in code (grep: `mission_control` appears only in `npcs.json`,
  `missions.json`, and the reputation dict). Live M9: talked to all 6 crew; objective
  never advanced. Screenshot `11_10_unusual_signal_blocked.png`. Downstream objectives
  (derelict logs, photo, report) all work once the first objective is bypassed (probe).
- **Fix required:** either spawn a Mission Control contact (radio console / dialogue-only
  NPC reachable from the shuttle) or re-target `talk_control` to an existing NPC/console.
- **Verify:** start the mission fresh and complete `talk_control` in play, then the full
  mission end-to-end with no forced objectives.

### G5 — Blocker — No way back from the station deck: the hatch panel cannot be aimed at
- **Doc:** 06 (station transit), 12 (travel/docking).
- **Evidence:** `scenes/world/station.tscn:596-599` — `HatchPanel` is a bare
  `MeshInstance3D`, no collider, no children. `main.gd` `_handle_interact_press` steps
  back out of the station only when the aim ray's target has an ancestor named
  `HatchPanel` — impossible, since the ray can never hit it. Every `_transit_back`
  attempt in the driven runs failed (`on_station` stayed true); the driver recovered by
  teleporting to the shuttle and clearing the flag. A real player's only recovery is
  quit-to-title + Continue, losing unsaved progress. (Entering the station works:
  T with no target while docked, within 8 m of the port.)
- **Fix required:** give the hatch panel a collider (Area3D on a ray-visible layer) with
  the existing ancestor check, or add a proximity/key prompt for stepping back through
  the hatch.
- **Verify:** dock, transit in, press T at the hatch panel, confirm return to the shuttle
  at the pre-transit position with `_on_station=false`; repeat after talking to crew
  (G6 must not hijack it).

### G6 — Major — Nearest-NPC fallback hijacks T: aim is ignored within 2.5 m of any crew member
- **Doc:** 09 (objectives/talk), 13 (interaction prompts).
- **Evidence:** `main.gd:1043-1052` — `_find_npc_ancestor()` walks the *aimed* node's
  ancestors, then falls back unconditionally to `_nearest_in_group("npc", 2.5, player
  position)`. It runs **before** the board, console, activity and mission-object branches
  in `_handle_interact_press` (`main.gd:771+`). On the small deck, 6 crew glide between
  markers 1–2 m apart, so T near any deck object usually opens a dialogue with whoever
  happens to be nearest instead. Live: M3 board, 6/6 attempts → dialogue; M12/M13 fitting
  and science-kit presses → dialogue or nothing; probe P1 attempts 1–5 talked to Chen/Reyes
  while standing 1.6 m from Park facing her torso (speaker logged); probe P4: the Fitting1
  stand spot never cleared 2.6 m in 48 dispersal ticks, so T was never even attempted.
  Probe P1 attempt 6 (speaker=park) proves talk objectives *are* completable — by retrying
  until the fallback happens to pick the right person. That is the only reason M11/M17/
  M18/M21 are Blocked\* rather than Blocked.
- **Fix required:** talk only when the ray actually hits the NPC (or the NPC is the aimed
  target's ancestor); drop the proximity fallback, or restrict it to when the ray hits
  nothing at all. Show the aimed NPC's name in the prompt so the player knows who T will
  address.
- **Verify:** stand at the board/fitting/science kit with a crew member within 2.5 m but
  off-aim; T must use the aimed object. Stand aiming at a crew member's torso; T must talk
  to *that* member on the first press, 5/5 times. Re-run probes P1/P2/P4.

### G7 — Major — Pressing T while holding an object does nothing, and the game silently stores it instead
- **Doc:** 04 (grab/carry), 09 (deliver objectives), 12.6 (cargo prep).
- **Evidence:** `main.gd:771-773` — `_handle_interact_press` returns immediately when the
  grab system `is_holding()`, before airlock/NPC/board/switch handling. Separately,
  `grab_system.gd` `_physics_process` treats the same interact press as `store_held()`
  (store into nearby storage). Live M4: T while holding the payload case did nothing
  (`mode_before=1, mode_after=1, holding=true`), so transit-to-station while carrying was
  impossible; the subsequent talk teleported the player to the deck and the case ended up
  stored/dropped (`holding=false`), with the deliver objective uncompleted. Live M8: the
  `find_cargo` (inspect) → `grab_cargo` order is a trap — grabbing the cargo first leaves
  `find_cargo` current, and T-while-holding then does nothing, so the player must drop the
  cargo, inspect, and re-grab. Briefings say "Do not drop it" (`payload_delivery`) while
  the only way to talk or transit is to stop holding it. (Deliver itself completes by
  talking regardless of holding — proven by M20 — which makes the holding block purely
  obstructive.)
- **Fix required:** let T talk/transit/board while holding (carry through the interaction),
  or make deliver/transit explicitly work while holding; at minimum, never silently store
  a mission-critical held object on an interact press meant for something else. Reorder
  or reword M8 so inspect-then-grab is the only presented order.
- **Verify:** hold the payload case, dock, press T at the port (transit works, case still
  held), talk to Haddad (deliver completes, case held throughout). M8: grab first, then
  T inspects without dropping.

### G8 — Major — Docking capture demands exact orientation match, with no usable guidance
- **Doc:** 12 (docking), 04 (6DoF flight).
- **Evidence:** `scripts/world/docking.gd:15` — `ALIGNMENT_DOT_MIN = 0.95` on the dot of
  the two **-Z forward vectors**: the player must face (nearly) exactly the port's facing,
  not merely fly at the port. Aiming *at* the port with `look_at` fails: at 2.7 m and
  0.02 m/s the creep approach did not capture (approach offset put the dot at ≈0.936).
  Only the exactly-aligned 2 m probe captured. The HUD docking readout does show the
  align value, but the objective text ("Dock with Meridian Station") and the Doc 12
  assisted-mode description give no indication that orientation, not position, is the
  gate, and there is no alignment indicator in the world. Advanced docking mode (which
  would presumably relax this) is unreachable (G18).
- **Fix required:** relax the capture cone for assisted mode, add an explicit alignment
  indicator (e.g. reticle/colour change when aligned), and/or make capture use approach
  direction within a generous cone. Teach the alignment requirement in onboarding (G21).
- **Verify:** approach the port off-axis (aimed at it, 0.3 m/s, within 3 m) in assisted
  mode and confirm capture, or confirm a visible alignment cue appears before capture.

### G9 — Major — `reach_station` targets the station centre, not the approach; docking first wastes the capture
- **Doc:** 12 (travel/docking), 09 (objective text).
- **Evidence:** reach objectives complete within 6 m of the location offset
  (`world_manager.gd` offsets; `_check_objectives`). Meridian's offset is (0,0,-400) while
  its docking port sits 16 m away at local (0,0,-16) and the deck transit target is 10.8 m
  away — standing on the deck does **not** satisfy `reach_station`. The objective text says
  "Travel to the Meridian Station approach". A straight-line approach happens to pass
  through the centre, but an off-axis approach (as flown) reaches the port without ever
  satisfying reach; docking then fires `_on_docked` (`main.gd:1737`), which only completes
  a *current* dock objective, so the capture is silently wasted and the player must fly
  >10 m away (`main.gd:1731` clears `_docked`) and re-approach. Live M3: reach completed
  only after a deliberate centre pass; the creep capture that followed did not fire (G8).
- **Fix required:** retarget `reach_station` to the approach/port volume (or a generous
  radius around the station), and/or make docking completion latch so a capture while any
  earlier objective is current still counts when the dock objective becomes current.
- **Verify:** fly an off-axis approach to the port; confirm reach completes on approach and
  the subsequent capture completes the dock objective without a second approach.

### G10 — Major — Fuel is silently charged when a mission completes and when a route is merely set
- **Doc:** 12.7 (fuel/time/comms constraints).
- **Evidence:** `main.gd:1147-1161` — `_set_nav_target` deducts `clampf(distance/25, 5, 40)`
  immediately on *setting* a route; no travel is required and there is no refund if the
  player never flies. `_on_mission_completed` for `a_loose_end` calls `_set_nav_target(
  "meridian_station")` automatically. Live M2: fuel 100 → 84 (16 units) on completion,
  with no player choice, no prompt, and no subtitle explaining the charge. Fuel is finite
  (100) and refuel exists only at the station's exterior FuelPump while docked
  (`_refuel`, `main.gd`), a path that was not verified in play (see Notes).
- **Fix required:** charge fuel for travel actually undertaken (or on route confirmation
  with an explicit cost shown), never silently on mission completion; show the cost
  before deducting and confirm the refuel path is reachable in play.
- **Verify:** complete A Loose End and confirm fuel is unchanged until the player chooses
  to travel; set a route, confirm the cost is displayed first; fly the route and confirm
  the charge matches the display; refuel at the pump while docked.

### G11 — Major — `optional: true` objectives are ignored by all code: they are effectively mandatory
- **Doc:** 09 (mission structure — optional objectives).
- **Evidence:** grep of all `scripts/` for `optional` returns **nothing**: no code reads the
  flag. `data/missions.json` marks `check_camera` (`a_loose_end`, photo, last) and
  `find_checklist` (`station_errand`, inspect, last) `optional: true`. Both must be
  completed to finish their missions. `check_camera` happened to complete in M2 (any photo
  counts); `find_checklist` sits behind the G6 fallback at the Checklist Area3D and would
  block `station_errand` even though the data calls it optional.
- **Fix required:** honour the flag — optional objectives must be skippable (mission
  completes without them) and marked optional in the HUD/tablet; or remove the flag from
  data if the design intent is mandatory.
- **Verify:** complete `station_errand` without `find_checklist` and confirm completion;
  confirm the HUD/tablet marks optional objectives as optional.

### G12 — Major — No fail states and no recovery UI exist (fail-forward is unimplemented in play)
- **Doc:** 10 (dynamic events, fail-forward: recovery, checkpoints, spare tools, mission
  restart, never permanently lose campaign-critical objects).
- **Evidence:** `fail_mission` / `restart_at_checkpoint` have **no callers** anywhere in
  `scripts/` (only definitions/comments, e.g. `mission_manager.gd:355`). No mission can
  fail; there is no restart/checkpoint UI (pause menu offers resume/settings/quit only, per
  code read). O2 at 0 only sets the `o2_empty` flag and keeps prompting a return
  (`eva_controller.gd`, CODE/DATA-ONLY: the at-zero behaviour was not driven to 0 in the
  final run; O2 drain itself was observed live, 99.2 → 67.9 during a long EVA in an
  earlier driver run). Checkpoints exist in data (`checkpoint: true` on some objectives)
  but nothing in play uses them.
- **Fix required:** implement at least one real fail path (e.g. O2 depletion → rescue/
  mission-failed state with recovery) and a mission-restart-at-checkpoint action in the
  pause menu, per Doc 10.
- **Verify:** drain O2 to 0 in EVA and observe a fail/recovery flow (not a silent flag);
  open the pause menu mid-mission and restart at the last checkpoint, confirming the
  objective index resets correctly.

### G13 — Major — The robotic arm is inert: "EVA or robotic arm" is a false choice
- **Doc:** 04 (robotic arm), 09 (`replace_the_unit` briefing).
- **Evidence:** `set_arm_active` is **never called** anywhere in `scripts/`; the arm's CCD
  IK (`aim_at`) and `grab_payload` APIs exist but no in-game activation, UI, or keybind
  reaches them. Probe: `arm_active=false`, 3 joints, held object null, while the `aim_at`
  API itself moved the arm to within 0.10 m of a target — the mechanism works, nothing
  drives it. The `arm_camera` upgrade only adds a camera view (screenshot
  `16_15_arm_camera_view.png`). The M6 briefing promises the arm as an alternative to EVA;
  combined with G3, Replace the Unit has *no* working path at all.
- **Fix required:** wire an arm control (keybind/UI) that activates the arm and lets the
  player aim/grab/replace with it, or remove the arm option from the briefing.
- **Verify:** from the flight deck, activate the arm, drive it to the KESTREL-2 module, and
  complete the replace step without EVA.

### G14 — Major — Three of nine dynamic events produce no visible world change
- **Doc:** 10 (dynamic events must change the visible world).
- **Evidence:** `scripts/missions/event_director.gd` `_apply_world_effect` (code read) +
  live event probe (all 9 events forced in sequence): `loose_toolbox` moved the toolbox,
  `floating_food_packet` moved the food packet, `lost_experiment` moved the science kit,
  `station_power_issue` set power off, `delayed_radio` added a message (and is correctly
  skipped with the comms upgrade) — but `debris_warning` is a bare `pass`, `unusual_object`
  sets a flag only, and `npc_favour` sets a flag only (no effect found in `npc.gd` or
  dialogue). `failed_module` only sets `unlock_replace_the_unit` (a board flag, G2).
  The director itself fires on schedule (deterministic round-robin with cooldowns; a
  `station_power_issue` had already fired during the long M1–M21 run, leaving power off).
- **Fix required:** give each event a visible/audible world effect (debris warning: visible
  debris + HUD alert; unusual object: a visible object; NPC favour: a visible NPC reaction
  or message), or cut the flag-only events from the roster.
- **Verify:** trigger each event and screenshot the before/after world state; confirm a
  player-noticeable change for all 9.

### G15 — Major — Completed missions stay on the board and re-pay full rewards on replay
- **Doc:** 11 (progression/economy).
- **Evidence:** `get_available_missions()` includes already-started missions with no
  completed/excluded state, and `start_mission` resets `mission_<id>_completed` to false.
  Live: after all 21 missions were attempted, the board listed all 21 including completed
  ones with no Completed marking; re-running `cargo_delivery` through the manager calls
  re-paid its full reward (credits 865 → 935, +70) and set the completed flag again.
  Unlimited credit/reputation farming via replay.
- **Fix required:** mark completed missions on the board (Completed state, not re-accepting
  for full reward), or make replay pay nothing / a small repeat bonus, per a stated rule.
- **Verify:** complete a mission, open the board, confirm it shows Completed and cannot be
  re-accepted for full reward; confirm credits do not increase on re-accept.

### G16 — Minor — Assisted docking damping eats short thrust pulses; approach feels unresponsive
- **Doc:** 12 (assisted docking).
- **Evidence:** `main.gd` `_update_docking` applies `apply_assist` damping within 50 m
  whenever advanced mode is off (always — G18). In the first M3 creep attempt, 2-frame
  thrust pulses followed by braking made no progress (distance stuck ≈10 m); 12-frame
  pulses were needed to close. No feedback explains why short taps do nothing.
- **Fix required:** reduce damping at very low speeds, or surface a "docking assist active"
  cue; ensure single taps produce visible motion.
- **Verify:** from 10 m out, tap thrust once and confirm visible closing motion and a
  changed distance readout.

### G17 — Minor — Same-node double-press objectives give no distinct second action
- **Doc:** 09 (objective clarity).
- **Evidence:** `science_experiment` (`setup_experiment` use → `observe_results` inspect, both
  target `science_kit`, same T press) and `rescue_recovery` (`inspect_pod` → `stabilise_pod`,
  both target `stranded_pod`, same T press). Live M21: 1st T advanced inspect→stabilise,
  2nd T advanced stabilise→report with no visible difference between the presses (no
  distinct animation, subtitle, or state change observed). The generic handler completes
  both on the same aim. Players cannot tell the two steps apart.
- **Fix required:** give each step a distinct visible result (subtitle + object state
  change, e.g. kit lights / pod stabilised) and distinct objective text describing the
  second action.
- **Verify:** perform both steps and confirm a different subtitle/visual state after each.

### G18 — Major — Advanced docking mode is unreachable
- **Doc:** 12 (assisted + advanced docking modes).
- **Evidence:** `_update_docking` reads flag `docking_advanced`; grep finds **no code that
  ever sets it** (no upgrade, setting, or keybind). Assisted mode is therefore always on,
  and the advanced mode Doc 12 requires cannot be selected or tested. CODE/DATA-ONLY for
  the mode's behaviour (it cannot be entered); the absence of any setter is code fact.
- **Fix required:** add the intended unlock/selection for advanced mode (upgrade, setting,
  or console toggle) and document its behaviour difference.
- **Verify:** enable advanced mode, confirm `apply_assist` damping stops, and complete a
  docking in advanced mode.

### G19 — Minor — `photo_earth_sunrise` has no sunrise check: any Earth photo completes it
- **Doc:** 09 (mission objectives).
- **Evidence:** `_complete_photo_objective` (`main.gd`) has no time-of-day/sun-angle check
  for `photo_earth_sunrise` (unlike the framing-angle check used for other photo targets).
  Live M7: a single Earth-facing photo taken from the shuttle completed it. The objective
  text promises a sunrise shot; any Earth photo suffices.
- **Fix required:** add a sun-angle/time check, or rename the objective to match what it
  accepts ("Photograph Earth").
- **Verify:** photograph Earth with the sun out of frame and confirm the objective does not
  complete; photograph at sunrise geometry and confirm it does.

### G20 — Minor — Tablet Objectives tab shows only the current objective (no briefing, list, or optional marking)
- **Doc:** 13 (HUD/onboarding), 09 (mission structure).
- **Evidence:** `scripts/ui/tablet.gd` Objectives tab (code read, CODE/DATA-ONLY): only the
  current objective text is shown — no mission title/briefing, no objective list, no
  optional marking, no completed-step history. A player who forgets the briefing has no
  in-game way to re-read it (the board is the only briefing source, and reaching it is
  gated by G1/G6).
- **Fix required:** show the current mission's title, briefing, full objective list with
  done/current state, and optional marking on the tablet.
- **Verify:** open the tablet mid-mission and read the briefing and all objectives;
  confirm optional objectives are labelled.

### G21 — Major — First Shift never teaches the core loop: EVA exit, docking, fuel, and navigation
- **Doc:** 13 (onboarding), 17 (playtest checklist), 03 (session loop).
- **Evidence:** `data/missions.json` First Shift objectives cover look, push-off, stop,
  handrail, grab, secure, tablet, and reaching the airlock — but never the EVA hatch
  itself, suit prep, tether, docking, fuel, or the travel console. M3 then requires all
  of them: EVA exit through the hatch, a 400 m flight, docking capture, and station
  transit. In an earlier driver run, thrusting forward inside the shuttle pinned the
  player against the flight-deck wall (z ≈ −3.59, speed ≈ 0.1, 200 iterations) — the
  hull blocks interior flight and the only exit is the untaught hatch. Nothing in play
  explains the silent fuel charge (G10) or the docking alignment rule (G8) before the
  player meets them.
- **Fix required:** extend First Shift (or a second tutorial beat) to cover: opening the
  hatch and EVA exit/return, suit prep + tether, setting a nav target and its fuel cost,
  and a practice docking with the alignment cue.
- **Verify:** a first-time player (fresh save, no guidance) reaches the station, docks,
  and returns, using only in-game teaching; confirm each step is prompted before it is
  required.

## Verified working (no finding)

- **Save/load round-trip:** mid-mission state, credits (6030), fuel (42.0), settings
  (suit accent 2, cabin layout 1, patch 1), moved laptop transform, secured screwdriver
  state, and photo log (8) all survived save → Continue. Objective-index restore is
  code-verified (`MissionManager.get_save_data`/`apply_save_data`); index advancement
  across save was not exercised live because the setup objective never advanced (G6).
  Buffs are session-only by design (`game_state.gd:32`) and are not in the save dict.
- **Upgrades (7 of 8 observed live):** storage cap 6 → 10; camera framing 35° → 50°;
  EVA tether 12 m → 18 m and O2 100 → 125; science bonus +95 (70+25); nav-display HUD
  readout (screenshot `15_14_nav_display_upgrade.png`); arm-camera view cycle
  (screenshot `16_15_arm_camera_view.png`); comms skips the delayed-radio message.
  Tool Kit one-press replace untested (M6 is blocked upstream, G3).
- **EVA systems:** suit prep, tether requirement, O2 drain (0.5/s), airlock
  pressurise/depressurise/vacuum cycle, EVA exit/return — all worked in M5.
- **Hoops, logs, calibration target, photo framing, grab/secure/store, skills gating
  reads (docking damping, O2 drain, replace range, framing)** all behaved as coded in the
  driven runs.
- **Event director** fires on schedule with cooldowns and guards (First Shift/travel
  guards in code; a power event fired during the long run).

## Not fully verified (no defect claimed)

- **Hoop throw path:** M15 completed by ball plane-crossing; throwing the ball through a
  hoop was attempted once with an inconclusive result (ball ended at the second hoop's
  position). Throw-to-score is unproven.
- **Refuel at the station pump:** `_refuel` requires docked status and aiming at the
  exterior FuelPump Area3D; whether a player can aim at it (from EVA while docked) was not
  driven. Code path exists; play path unproven.
- **Tool Kit one-press replace:** untested (blocked upstream by G3).
- **Advanced docking behaviour:** unreachable (G18), so its handling is untested.
- **O2-at-zero behaviour:** not driven to 0 in the final run (CODE/DATA-ONLY, G12).

## Screenshots

All under `~/workspace/orbit-zero-game/council/judge2/`:
`01_00_title.png`, `02_01_first_shift_start.png`, `03_02_first_shift_done.png`,
`04_03_loose_end_done.png`, `05_04_station_approach.png`, `06_05_docked_station.png`,
`07_06_station_deck.png`, `08_07_eva_outside.png`, `09_08_back_inside.png`,
`10_09_kestrel_module.png`, `11_10_unusual_signal_blocked.png`, `12_11_derelict.png`,
`13_12_hoops_platform.png`, `14_13_all_missions_attempted.png`,
`15_14_nav_display_upgrade.png`, `16_15_arm_camera_view.png`, `17_16_after_continue.png`,
`probe_20_board_open.png`, `probe_21_probe_end.png`.

## Counts

- **Blocker: 5** (G1–G5)
- **Major: 12** (G6–G15, G18, G21)
- **Minor: 4** (G16, G17, G19, G20)
- **Total: 21 findings.** Completed missions: 9 of 21. Hard-blocked: 2. Attempt-blocked with an evidenced retry path: 10.
