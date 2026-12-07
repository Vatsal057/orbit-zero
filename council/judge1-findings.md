# JUDGE 1 — Story & Continuity findings: ORBIT ZERO

Judge: Judge 1 (Story & Continuity). Judge only; no file in
`~/workspace/orbit-zero-game/godot/` or the original docs was edited.
All play was on a scratch copy: `cp -r ~/workspace/orbit-zero-game/godot /tmp/judge1-godot`,
driven under Xvfb with `tools/judge1_driver2.gd` (in the copy only) calling the real
main scene, `MissionManager`, NPC `talk()`, dialogue, mission board and tablet.
A first driver run was killed for slowness (software rendering under shared CPU);
the second run completed with exit 0 and drove: title, New Game, First Shift
(look / push-off / stop / traverse / grab by real objective checks), A Loose End,
Station Arrival (started, docked via the real dock handler, deck by teleport after
the hatch-transit interact press did not fire from the port position in the harness),
dialogue with all 6 crew, the mission board, a discovery trigger, high-trust
dialogue for all 6 crew, and objective chains for the other 18 missions.
Steps driven only through `MissionManager.complete_objective` / direct method calls
are labelled CODE/DATA-ONLY below and are never presented as input-driven play.
Steps that could not be driven in the harness are labelled exactly as far as they got.

Severity key (per brief): Blocker = story dead-end / contradiction that blocks or
confuses the campaign. Major = missing payoff, inconsistent briefing/outcome,
unexplained thread. Minor = wording / naming slip.

Doc references are to the 25-doc v2.0 set in
`/tmp/orbit-zero-docs/ORBIT_ZERO_Updated_Documentation/` (Docs 01-18 read in full;
Docs 19-21 skimmed only, research, not features). All names are fictional.

## Screenshots

All in `~/workspace/orbit-zero-game/council/judge1/`:

- `01_title.png` — title screen; no story setup beyond the fiction disclaimer.
- `02_first_shift_start.png` — First Shift start, flight deck.
- `04_after_first_shift.png` — after the First Shift objective chain.
- `05_docked_station.png` — docked at Meridian Station (harness dock-handler call).
- `06_station_deck.png` — station port position after the failed hatch-transit press.
- `07_dialogue_reyes.png` — Reyes dialogue: greeting + job/help buttons + Goodbye only.
- `08_mission_board.png` — mission board listing only 3 missions, no chapter/equipment.
- `09_crew_deck.png` — crew on the social deck.
- `10_board_final.png` — board after all missions were force-started in the harness.

Full driver logs: `/tmp/judge1-log2.txt` (838 lines, completed run) and
`/tmp/judge1-log.txt` (first, killed run). Key log lines are cited as
`log2:<line>` below where they are the evidence.

## Findings

### S1 — Blocker — Unusual Signal cannot be started/completed by any player action: its first objective, "Talk to Mission Control", has no completable path

- Doc section: Doc 09 §9.3.5 (Chapter 5 — The Discovery), §9.5 (Unusual Signal is a named mission), §9.1 (mission structure).
- Evidence:
  - `godot/data/missions.json:485-491` — objective `talk_control`, type `talk`, `target_id: "mission_control"`, text "Talk to Mission Control about the signal".
  - `godot/data/npcs.json` — `mission_control` has `"dialogue_only": true`, location `"radio"`, and no station/deck presence.
  - `godot/scripts/main.gd:154-175` (`_spawn_npcs`) spawns one NPC per `npc_marker` node in the station scene only. The station scene has markers for the 6 crew only (`godot/scenes/world/station.tscn`, MarkerReyes/MarkerOkafor/MarkerPark/MarkerHaddad/MarkerNovak/MarkerChen + second markers). No marker, and therefore no NPC node, exists for Mission Control.
  - Playthrough: driver log `NPCS spawned: ["reyes", "okafor", "park", "haddad", "novak", "chen"]`, `MISSION_CONTROL node present: false` (log2:24-25). With `unusual_signal` active at objective index 0, the driver talked to all 6 crew via the real `_talk_to_npc`; the objective index stayed 0 (`stuck=true`, log2:426-427).
  - The only other Mission Control contact, the flight-deck comms console, only shows a subtitle and never completes anything: `godot/scripts/main.gd:851-853` — `show_subtitle("Mission Control", "Meridian Control here. No new traffic. You are clear to work.")` with no objective call.
  - Completion code cannot help: `main.gd:1524-1533` (`_on_npc_talked`) and `1535-1546` (`_complete_talk_objective`) complete a `talk` objective only when the NPC id exactly equals the target id (`"mission_control"`), which no spawned NPC has.
- Consequence: the Chapter 5 finale is a dead end at its first step. The rest of the mission (derelict, logs, photo, report to Okafor) is unreachable in normal play. This contradicts GAP_AUDIT.md row 9.5, which claims the only broken Unusual Signal path is the log-reading objective; the log path (`_read_log`, `main.gd:1301-1318`) exists, but the mission can never reach it.
- Fix required: give Mission Control a real radio-talk path — e.g. interacting with the comms console (or a radio option in the tablet) while `talk_control` is current completes it and plays the Mission Control `discovery` line ("We see the signal too, faint and repeating. Keep your distance, document it, and report back. No contact attempts."). Do not silently re-target the objective to a crew member; the briefing names Mission Control.
- How to verify: fresh New Game, force/earn `unusual_signal` (after S2 is fixed), use the comms console, and confirm the objective advances to `reach_derelict`; confirm talking to all 6 crew does NOT advance it; confirm the Mission Control line is actually shown.

### S2 — Blocker — The campaign stalls after Station Arrival in normal play: 15 of 21 missions are never offered on the mission board

- Doc section: Doc 09 §9.3 (5-chapter outline), §9.4 (main vs side, free roam between beats), §9.5 (all 9 named missions).
- Evidence:
  - Unlock rule: `godot/scripts/missions/mission_manager.gd:201-224` (`get_available_missions`) offers a mission only if it is a starter (`first_shift`, `a_loose_end`), already started, or has flag `unlock_<id>` set. The only code that sets such flags is mission completion (`mission_manager.gd:330-338`, from each mission's `rewards.unlocks`) and one event (`godot/scripts/missions/event_director.gd:210`, `failed_module` sets `unlock_replace_the_unit`).
  - Unlock graph from `godot/data/missions.json` (verified by script over the data file): `first_shift` unlocks `station_arrival` (+ non-mission `mission_board`); `a_loose_end` unlocks only `camera_system_basic`; `station_arrival` unlocks only `side_jobs`/`station_social_area` (not mission ids); `outside_inspection` unlocks `replace_the_unit`; `replace_the_unit` unlocks `orbital_photography`; `payload_delivery` unlocks `cargo_delivery`; `lost_cargo` unlocks only `unusual_signal_hint` (see S5); `unusual_signal` unlocks only `discovery_log`. No mission's rewards unlock `payload_delivery`, `outside_inspection`, `lost_cargo`, `unusual_signal`, `repair_small`, `inspection`, `science_experiment`, `photo_earth`, `zero_g_hoops`, `tool_recovery`, `station_errand`, `camera_calibration`, `navigation_practice`, `salvage_run`, or `rescue_recovery` — 15 missions with no unlock source at all.
  - Board fallback does not rescue this: `godot/scripts/ui/mission_board.gd:218-228` (`_load_missions`) falls back to the full data file only when the gated list is empty, and the gated list is never empty because the two starters are always present.
  - Playthrough: `AVAIL fresh: ["first_shift", "a_loose_end"]` (log2:33); after completing First Shift and A Loose End, `AVAIL: ["first_shift", "a_loose_end", "station_arrival"]` (log2:121); the board screenshot `08_mission_board.png` shows exactly those three rows and nothing else, with no chapter or equipment information. (In the harness, `station_arrival` itself was then clobbered by the pending auto-start described in S15, so its own completion in normal order was not driven to the end; the unlock analysis above is code + data and does not depend on that.)
  - Reachable in normal play, at most: `first_shift`, `a_loose_end`, `station_arrival`, plus `replace_the_unit` only if the random `failed_module` event fires, plus `orbital_photography` after that. Chapters 3 (Outside Work), 4 (Complications) and 5 (The Discovery) therefore have no reliable path, and 11 side jobs are never offered.
- Fix required: define the intended unlock chain in data, following Doc 09 §9.3: e.g. `station_arrival` unlocks `payload_delivery` and the side-job set; `payload_delivery` unlocks `outside_inspection`; `outside_inspection` → `replace_the_unit` (already) → `orbital_photography` (already) → `lost_cargo` → `unusual_signal`; side jobs unlock on the `station_arrival` completion flag. Keep the `salvage_run` reputation gate (see S18) but make the mission visible/locked-with-reason rather than invisible.
- How to verify: fresh playthrough with no direct `start_mission` calls; after each named mission completes, open the board and confirm the next chapter mission is listed and acceptable; confirm all 9 Doc 09 §9.5 named missions are reachable in order, and confirm the board never shows only the two starters after Station Arrival.

### S3 — Blocker — No mission's `follow_up` text is ever shown to the player: every story payoff and follow-up consequence in the data is invisible

- Doc section: Doc 09 §9.1 (mission structure includes "Follow-up consequences"), §9.3.
- Evidence:
  - All 21 missions carry a `follow_up` string (`godot/data/missions.json:6, 93, 145, 197, 251, 314, 372, 426, 480, 543, 577, 613, 648, 692, 720, 764, 809, 851, 901, 951, 1012`). A grep over the whole `godot/` tree finds `follow_up` only in `data/missions.json`, the `CONTRACTS.md` schema, and `WIRING_C.txt`. No script, scene, test, or UI file ever reads the field. `MissionManager.complete_mission` (`mission_manager.gd:307-345`) applies credits/reputation/unlocks and emits `mission_completed`, but never touches `follow_up`.
  - What the player actually sees on completion: `godot/scripts/main.gd:1647-1651` (`_on_mission_completed`) shows only `show_subtitle("Mission Control", "Mission complete: " + mission_id)` — the internal id, not the title — plus, if an NPC happens to be within 20 m, that NPC's generic `completion` line (see S14). UI dumps from the playthrough (tablet Objectives/Crew, board, HUD) contain no `follow_up` text for any mission.
  - This single defect hides: the First Shift → Reyes handoff; Okafor's photography invitation after A Loose End; Park's KESTREL-2 replacement hook after Outside Inspection; the entire Lost Cargo → signal hint (S5); and the Unusual Signal open ending ("What it is remains open. The station will be talking about this for a while."). GAP_AUDIT.md row 9.1 marks follow-up as implemented; it is data-only.
- Fix required: on mission completion, surface the `follow_up` text in the game: a Mission Control / ship-log subtitle, a persistent message in the tablet Crew tab (Messages), and, where the text is attributed to a named NPC, that NPC's spoken line on next talk. Do not delete or rewrite the texts to fit the bug; wire the field.
- How to verify: complete each of the 21 missions (after S1/S2 are fixed, in normal order) and confirm its exact `follow_up` text appears in a subtitle and remains readable in the tablet; add a regression check that `follow_up` is read by code (grep + a harness check completing a mission and asserting the text was shown/stored).

### S4 — Major — Chapter boundaries are invisible: the `chapter` field is data-only and no chapter name ever appears in the game

- Doc section: Doc 09 §9.3 (Chapter 1 First Orbit; Chapter 2 Orbital Neighbourhood; Chapter 3 Outside Work; Chapter 4 Complications; Chapter 5 The Discovery).
- Evidence:
  - `godot/data/missions.json` assigns every mission a `chapter` (1-5). No script reads the `chapter` key (grep over `scripts/`, `tests/`, `tools/render_shots.gd`: no hits). The board (`mission_board.gd:156-180`) shows title + briefing + credits only. The tablet Objectives tab (`godot/scripts/ui/tablet.gd:261-274`, `_refresh_objectives`) shows only the current objective text, or "Mission: <title>". The HUD (`main.gd:581-593`, `_update_hud_objective`) shows only the objective text. No chapter banner, title card, or grouping exists anywhere.
  - Playthrough: chapter numbers were visible only in driver state logs (`chapter=1.0/2.0/3.0/4.0/5.0`); no screenshot or UI dump contains a chapter name. The driver state after completing all chains shows `mission=` empty and objective "Free roam" with no indication that Chapter 5 ended (see also S21).
- Fix required: show the chapter name when a mission from a new chapter starts (banner/subtitle, e.g. "Chapter 3 — Outside Work"), group or label missions by chapter on the board, and show "Chapter N — <name>" alongside the mission title in the tablet. Use the Doc 09 §9.3 titles verbatim.
- How to verify: start the first mission of each chapter in normal order and screenshot the chapter banner; open the board/tablet and confirm the chapter label is present; confirm `chapter` is read by code.

### S5 — Major — The Unusual Signal thread has no in-game beginning: the only links to it are an invisible `follow_up` and an unread flag

- Doc section: Doc 09 §9.3.5, §9.5; Doc 06 §6.5 (exploration rewards: unusual objects, logs, mission leads); Doc 02 §2.7 (discovery through NPCs, radio, boards, briefings, clues).
- Evidence:
  - The intended start is `lost_cargo`'s follow-up: "Among the debris you notice something that does not belong to any manifest. Haddad notices it too, and says nothing yet." (`missions.json:426`) — invisible per S3. Its reward unlock is `unusual_signal_hint` (`missions.json:424-428` rewards), but `unusual_signal_hint` is never read by any script or scene (grep: zero hits outside `missions.json`), and it does not unlock `unusual_signal` itself (see S2).
  - No other in-game mention precedes the mission: no briefing, NPC greeting/job line, radio message, board text, recording, or event names the signal before `unusual_signal`'s own briefing. The `unusual_object` dynamic event (`godot/data/events.json`, id `unusual_object`) only sets flag `unusual_object_active` (`event_director.gd:206-207`) and adds nothing to the discovery log; it never mentions a signal.
  - NPC `discovery` lines (see S6) are the only other signal mentions, and they fire only after a derelict log is read — i.e. after the thread has already started for the player.
- Fix required: make the thread start visibly: after Lost Cargo completes, show its follow-up (S3), have Haddad say her discovery line, and add a Mission Control radio message / board entry that unlocks `unusual_signal` (fix S2 at the same time). The player should be able to answer "how did I hear about the signal?" from something they saw in the game.
- How to verify: complete Lost Cargo in normal order and confirm a visible hint appears (subtitle + message + Haddad line) and `unusual_signal` becomes available on the board; confirm no signal mention appears before Lost Cargo except the intended foreshadowing, if any is added deliberately.

### S6 — Major — NPC discovery lines about the signal are premature, range-gated so they usually never fire, and leak a raw data id

- Doc section: Doc 07 §7.4 (NPCs "comment on discoveries"), §7.6 (react to discovering something unusual); Doc 09 §9.3.5.
- Evidence:
  - All 7 NPCs have a `discovery` line in `godot/data/npcs.json` that presupposes a report the player has not made: Reyes "I have read your report twice" (npcs.json, Reyes dialogue); Okafor "The signal repeats too neatly to be noise"; Park "Bring me pictures before you touch anything"; Novak "I have flown past that derelict twice. Both times the signal was there. Both times I said nothing. Now you know too."; Haddad "I am keeping a copy of your report"; Chen "I saw the signal log too."; Mission Control "No contact attempts." These lines are generic: the same line fires for any discovery id, with no distinction between reading log 1 and reporting to Okafor.
  - Delivery: `godot/scripts/main.gd:751-756` (`_on_discovery_added`) shows the line only from the nearest NPC within 25 m, appending `" [" + discovery_id + "]"`. The only caller that adds discoveries is `_read_log` (`main.gd:1301-1318`), which runs at the derelict asset at approximately (-320, -40, -450) (`godot/scripts/world/world_manager.gd:15`), hundreds of metres from the station crew — so in normal play no NPC is within 25 m when a log is read and the line is silently dropped. Discoveries are de-duplicated (`game_state.gd:127-131`), so returning to the deck later does not re-trigger the reaction.
  - Playthrough: with the player teleported onto the deck, calling `add_discovery("derelict_log_1")` produced the subtitle "Pilot Novak: I have flown past that derelict twice. Both times the signal was there. Both times I said nothing. Now you know too. [derelict_log_1]" (log2, after-discovery dump) — proving the line, the premature "Now you know too" framing, and the raw `[derelict_log_1]` leak. In the same run, reading all three logs at the derelict (log2:533-538) produced no discovery subtitle in the state logs.
- Fix required: gate each discovery line on the story state it presupposes (Reyes/Haddad report lines only after `report_okafor` / after the player actually reports; Novak's line only as a deliberate confession, not as a generic reaction); deliver discovery reactions when the player next talks to the NPC or returns to the deck, not only within 25 m at read time; remove the raw `[id]` suffix from player-facing text. Alternatively, move the signal discussion into proper dialogue choices after the report (see S7).
- How to verify: read the derelict logs at the derelict, return to the deck, and confirm a sensible, non-premature reaction is available (dialogue or subtitle) without a raw id; confirm Reyes/Haddad do not claim to have read a report before any report exists.

### S7 — Major — Unusual Signal promises a decision ("decide what to tell the station") that does not exist; the report goes only to Okafor and nobody else reacts

- Doc section: Doc 09 §9.1 (follow-up consequences), §9.3.5, §9.6 (approach flexibility); Doc 07 §7.4.
- Evidence:
  - Briefing, `missions.json:478`: "Go and look, read the crew logs, and decide what to tell the station. Keep a grounded head."
  - There is no decision mechanic: dialogue choices are only the NPC's job-offer line, help line, and "Goodbye" (`main.gd:1070-1090`, `_talk_to_npc`; `dialogue_box.gd` shows at most 3 buttons). `_on_dialogue_choice` (`main.gd:1094-1112`) handles only travel choices, opening the board, or showing the help subtitle. The final objective `report_okafor` (`missions.json:517-523`) is a plain `talk` objective completed by talking to Okafor at all (`_complete_talk_objective`, `main.gd:1535-1546`) — no report text is shown, and Reyes and Mission Control are never told. The mission's follow-up ("The station will be talking about this for a while") is invisible (S3) and no NPC dialogue changes after completion: NPC `talk()` returns the same greeting/job/help/completion/discovery dict regardless of mission completion (verified in the playthrough: low-trust and high-trust dicts differ only in greeting; `npc.gd:300-360`).
- Fix required: either implement the decision (a choice at report time — e.g. tell Reyes + Okafor, tell Okafor only, or log it quietly — with distinct follow-up text and a stored flag that changes at least one later NPC line), or rewrite the briefing to remove the decision promise ("Report what you found to Dr. Okafor" only). Do not leave a promised choice with a linear outcome.
- How to verify: play Unusual Signal to the report step (after S1 is fixed), confirm a choice is offered and each choice produces different, visible follow-up text and a different later NPC reaction (or confirm the briefing no longer promises a decision).

### S8 — Major — Replace the Unit briefing promises EVA-or-arm and repair-or-replace; the game requires EVA and replacement

- Doc section: Doc 09 §9.5, §9.6 (multiple solutions: "EVA or robotic arm, repair or module replacement").
- Evidence:
  - Briefing, `missions.json:312`: "Go out on EVA, or use the robotic arm if you prefer, and replace the damaged module with the spare. Repair or replace: your call, but the satellite has to work again."
  - Code: `main.gd:1320-1345` (`_handle_module_interact`) refuses the interaction unless EVA is active ("EVA required. Use the airlock hatch inside the shuttle."), and the only success path is `replace_module` on the EVA controller, which completes `replace_unit` (`godot/scripts/eva/eva_controller.gd:265-283`). There is no robotic-arm completion path for this objective and no repair-only completion: the first interact only inspects (`_inspected_kestrel` flag), the second replaces. GAP_AUDIT.md row 9.6 already records this as Partial ("appear in briefing text only; the completion path is EVA + replace").
  - Secondary: the final objective `confirm_unit` (`missions.json:343-349`, "Confirm the unit is working with Park") requires travelling back to the station, but neither the briefing nor the objective text says Park is on Meridian Station or how to get there; the tablet Crew tab lists Park's location only as `meridian_station` (npcs.json location field).
- Fix required: either implement the arm path and a repair-only path (inspect + repair completes the objective with a different outcome line), or rewrite the briefing to state the actual requirement ("Go out on EVA and replace the damaged module"). Add a direction line for the Park confirmation step.
- How to verify: attempt the mission via the robotic arm and via repair-only (after any fix) and confirm completion; or confirm the briefing text matches the single EVA+replace path. CODE/DATA-ONLY for the arm/repair attempts: the harness completed this mission via `complete_objective` chains (log2:398-403) and did not drive the arm path.

### S9 — Major — Chapter 4 ("Complications") contains no complications: one cargo run and one unreachable rescue, no failure sequence, no conflicting priorities

- Doc section: Doc 09 §9.3.4 ("A sequence of equipment failures, unexpected discoveries, and conflicting priorities challenges the player's skills and relationships"), §9.1 ("Possible dynamic complications").
- Evidence:
  - Chapter 4 missions in data: only `lost_cargo` (`missions.json:424`) and `rescue_recovery` (`missions.json:1010`). Neither involves an equipment failure, and neither presents a choice between conflicting priorities. `rescue_recovery` is additionally unreachable in normal play (S2).
  - No mission in `missions.json` has a complications field, and no script mentions complications (grep: zero hits). Dynamic events are never wired into missions: `main.gd:1668` requests an event only on mission completion, and `main.gd:1776` on a 120-second ambient timer; `event_director.gd` effects are flags/HUD text. The `failed_module` event exists but only sets flags (`event_director.gd:206-213`).
  - The one Chapter 4 discovery beat — Lost Cargo's unmanifested object (S5) — is invisible (S3), so Chapter 4 as played is a single routine cargo recovery.
- Fix required: add at least one genuine Chapter 4 complication beat (e.g. a mid-mission equipment failure the player must diagnose, or two NPC requests arriving at once with a visible trade-off and different follow-up lines), wired into a mission rather than the ambient timer, or re-scope the chapter description in the docs to match what the game does. Do not present Chapter 4 as "Complications" while it contains only routine work.
- How to verify: play Chapter 4 in normal order and confirm a failure or conflicting-priority event fires inside a mission, with a visible choice/consequence; confirm the chapter title shown to the player (S4) matches the content.

### S10 — Major — Briefings are single-shot and unrecoverable: after accepting, the player can never re-read the briefing, mission title, or objective list

- Doc section: Doc 09 §9.1 (briefing and motivation), §9.4; Doc 13 §13.2 (current objective HUD), §13.4 (mission discovery).
- Evidence:
  - The board is the only place a briefing appears, and only before accepting: `mission_board.gd:156-180` shows title + briefing + "Reward: N credits" + Accept, with no chapter, equipment, or objective list. Screenshot `08_mission_board.png` confirms this presentation.
  - After accepting, the tablet shows only the current objective text (`tablet.gd:261-274`: "Current objective:\n<text>", or "Mission: <title>\nNo active objective."), the HUD shows only the objective text (`main.gd:581-593`), and the mission-start subtitle shows only the first objective text (`_on_objective_changed`, `main.gd:1642-1645`). There is no "briefing" view anywhere. A player who accepts a mission, does side work, and returns cannot recover what they were asked to do or why — particularly damaging for `unusual_signal` ("decide what to tell the station") and `salvage_run` (reputation gate, S18).
  - Playthrough: tablet dumps at start, mid-First-Shift, and at the end all show only "Current objective: ..." / "No active mission." with no briefing text.
- Fix required: the tablet Objectives tab must show, for the current mission: title, chapter (S4), briefing, required equipment (S11), and the full objective list with completed/current states. The HUD should show the mission title alongside the objective.
- How to verify: accept any mission, open the tablet mid-mission, and confirm briefing + full objective list are readable; confirm the same after completing the mission (history / last-mission briefing) or that the follow-up (S3) is shown instead.

### S11 — Major — Required equipment is listed in data but never shown, checked, or granted; missions can be started and completed without it

- Doc section: Doc 09 §9.1 (mission structure includes "Required equipment").
- Evidence:
  - `required_equipment` appears in `missions.json` for 10 missions (e.g. `first_shift: ["mission_tablet"]`; `outside_inspection: ["eva_suit", "tether"]`; `replace_the_unit: ["eva_suit", "tether", "spare_unit", "toolkit"]`; `unusual_signal: ["camera", "tether"]`; `science_experiment: ["science_kit"]`). No script reads the `required_equipment` key (grep: zero hits outside the data file and schema). The board does not display it, the tablet does not display it, and `start_mission` / `complete_objective` never check it.
  - Consequences in play: `outside_inspection`'s `prep_suit` objective completed in the harness via the airlock interact (`_try_airlock_interact`, `main.gd:1190-1210`) regardless of any equipment state; photo objectives complete on framing angle alone (see S16) with no camera-equipment check; the `toolkit`/`spare_unit` named in Replace the Unit are never visibly obtained. The player is told "Stay tethered. Watch your oxygen" with no visible tether/equipment requirement being enforced or explained.
- Fix required: show required equipment on the board and in the tablet, and either gate acceptance with a clear message (and a way to obtain the equipment), or grant/check the equipment at the relevant step and remove the field where it is meaningless. Do not leave a requirement that the game ignores.
- How to verify: open the board for an equipment mission and confirm the equipment is listed; attempt the mission without the equipment (or with it) and confirm the game responds as documented (gate message or auto-provision), not silence.

### S12 — Major — "Optional" objectives are mandatory: the two optional objectives sit last in their chains and the mission cannot complete without them

- Doc section: Doc 09 §9.1 (primary vs optional objectives).
- Evidence:
  - Only two objectives in all 21 missions are marked optional: `a_loose_end.check_camera` ("Check the camera still works (take a test photo)", `missions.json:122-128`, `"optional": true`) and `station_errand.find_checklist` (`missions.json:830-836`, `"optional": true`). Both are the last objective in their mission.
  - `MissionManager` has no optional handling: grep for `optional` over `scripts/` returns zero hits; `advance_objective` (`mission_manager.gd:290-303`) advances strictly by one and completes the mission only when the index passes the last objective. The playthrough completed A Loose End only after `check_camera` (log2:287-292 chain: find/grab/secure/check_camera). There is no skip, bonus, or "complete without optional" path.
- Fix required: implement optional semantics — the mission completes when all required objectives are done; completing an optional objective grants its bonus (credits/reputation/photo) and is recorded; skipping it is explicit and visible. Or remove the `optional` flag and present both steps as required. Do not label a step optional that gates completion.
- How to verify: complete A Loose End's required steps without the test photo and confirm the mission completes (with the optional step still available for its bonus, or explicitly skipped); confirm the same for Station Errand's checklist.

### S13 — Major — Trust and "access on trust" promises have no effect: trust thresholds for access/equipment are never read

- Doc section: Doc 07 §7.4 ("Give access or equipment based on trust"), §7.5 (trust / reputation / reliability / station standing); Doc 11 §11.4.
- Evidence:
  - Every NPC defines `trust_thresholds` (`access` 30-60, `equipment` 20-40, `job_offer` 5-20) in `npcs.json`. Only `job_offer` is ever read, and only to switch the greeting: `npc.gd:305-309` — if trust >= `job_offer`, show `greeting_high_trust`. `access` and `equipment` thresholds are never read by any script. `GameState.get_trust` (`game_state.gd:161-165`) has no callers; trust is only changed by +1 on choosing an NPC's help line (`main.gd:1108-1109`), +2 to the nearest NPC on mission completion (`main.gd:1659-1660`), and -1 on restricted-area entry (`main.gd:734-735`).
  - The promise is repeated to the player: station directory, `godot/data/station_directory.json` — "Command deck: Station command. Commander Reyes works here and grants access on trust."; tablet Crew fallback text (`tablet.gd:15-20`) — "Commander — station command. Offers jobs, grants access on trust." No access is ever granted or withheld on trust in the game; board gating uses unlock flags + `min_reputation` only (S2), and upgrades use credits + mission completion (`mission_board.gd:120-150`).
  - Playthrough: raising every NPC's trust by +25 and station reputation by +40 switched all six greetings to their high-trust variants (log2:372-377) but changed no access, equipment, or board offering in the UI dumps.
- Fix required: wire the thresholds to something the player can see (e.g. equipment/area access, or a trust-gated job), or rewrite the directory/tablet/dialogue lines to remove the access promise. The high-trust greeting alone does not satisfy Doc 07 §7.4.
- How to verify: raise trust past each NPC's `access`/`equipment` thresholds and confirm a visible access/equipment change (or confirm the lines no longer promise it); confirm a harness check reads the `access`/`equipment` thresholds.

### S14 — Major — Mission-completion reactions go to the nearest NPC, not the mission giver, and NPC completion lines are never spoken in conversation

- Doc section: Doc 07 §7.4 (react to completed missions), §7.6; Doc 09 §9.1 (completion and reward logic).
- Evidence:
  - `main.gd:1647-1666` (`_on_mission_completed`): the reactor is `_nearest_npc(20.0)` — whoever happens to be closest, or nobody if the player is in the shuttle or at a worksite (NPCs live on the station deck). That NPC's generic `completion` line is shown as a subtitle and it gains +2 trust, regardless of who gave the mission. The mission's own follow-up speaker (Park for Outside Inspection, Okafor for photography, Haddad for deliveries) never speaks.
  - In conversation, `completion` and `discovery` lines are never shown: `_talk_to_npc` (`main.gd:1070-1090`) displays only greeting + job-offer button + help button + Goodbye (screenshot `07_dialogue_reyes.png` and its UI dump confirm the three buttons). The `talk()` dict (`npc.gd:318-340`) carries `completion`/`discovery`, but the dialogue UI never renders them. Deliver-to-person objectives likewise complete with only the subtitle "Delivered." (`main.gd:1547-1553`), with no line from Haddad/Park/Okafor.
  - Playthrough: all chain completions in the harness showed only "Mission complete: <id>"-style state changes in logs; no giver-specific completion line appeared in any UI dump, because completions happened away from the deck.
- Fix required: route the completion reaction to the mission's giver NPC (add a `giver` field to mission data, or map by mission), show that NPC's `completion` line on completion and on next talk, and make deliver objectives produce a line from the recipient. Keep the nearest-NPC fallback only when no giver is defined.
- How to verify: complete Payload Delivery and confirm Haddad's completion line ("Delivered intact and on time...") appears; complete Orbital Photography and confirm Okafor's line appears; confirm talking to the giver afterwards repeats/acknowledges the completion.

### S15 — Major — A Loose End auto-starts silently after First Shift, and the pending-start mechanism can overwrite the player's current mission

- Doc section: Doc 09 §9.4 (main missions advance the campaign; free roam between beats); Doc 03 §3.2 (session loop: check messages/offers, choose a mission).
- Evidence:
  - `main.gd:1670-1672`: on `first_shift` completion, `_pending_mission = "a_loose_end"`, `_pending_timer = 1.0`. `main.gd:522-530` (`_process`) then calls `start_mission("a_loose_end")` after 1 second, with no briefing, no announcement, and no accept/decline choice. The player only learns the new mission from the HUD objective text changing to "Find the drifting camera in the cabin". A Loose End's briefing ("The camera has come loose...") is therefore never shown in normal play, since the board is bypassed.
  - Overwrite mechanism: `MissionManager.start_mission` (`mission_manager.gd:176-190`) unconditionally resets `_current_id`, `_objective_index`, and `_completed_ids`, with no guard for an already-active mission. In the harness this fired while `station_arrival` was current: after First Shift completed during an objective chain, later `_process` ticks fired the pending start and replaced `station_arrival` (idx 0, `reach_station`) with `a_loose_end` (idx 0, `find_camera`) — log2:126-131, and the HUD in screenshots `07`/`08` shows "Objective: Find the drifting camera in the cabin" while the player is docked at the station talking to Reyes. In normal play the 1-second window makes this exact clobber unlikely (the player cannot reach the board that fast), but the mechanism is real and the silent auto-start affects every player. `start_mission` is also callable from the board at any time with the same overwrite behaviour.
  - Related: after A Loose End completes, `main.gd:1673-1674` calls `_set_nav_target("meridian_station")` (charging fuel and setting a route) without starting `station_arrival` or telling the player why — the player is routed to the station with no mission active.
- Fix required: announce the new mission with its briefing and an accept/decline (or at minimum a "New mission: A Loose End" banner + briefing subtitle); clear/expire `_pending_mission` if the player starts another mission first, and guard `start_mission` against overwriting an active, incomplete mission (or confirm replacement explicitly). After A Loose End, either start `station_arrival` explicitly or tell the player to accept it on the board instead of silently setting a nav target.
- How to verify: complete First Shift and confirm a briefing/announcement for A Loose End appears with a choice; start another mission within the pending window (or simulate the pending fire) and confirm the current mission is not silently replaced; confirm no unexplained nav target is set after A Loose End.

### S16 — Major — "Photograph Earth at sunrise" cannot be a sunrise photograph: there is no sunrise state and the check is framing-only

- Doc section: Doc 09 §9.5 (Orbital Photography); Doc 15 §15.2 (Earth, sunrise); Doc 05 §5.6 (photography).
- Evidence:
  - Briefing, `missions.json:370`: "Dr. Okafor wants photographs: Earth at sunrise, the station against Earth, and one free subject of your choice." Follow-up, `missions.json:372`: "She says the sunrise shot is the best she has seen from a shuttle window."
  - Photo completion, `main.gd:1555-1575` (`_complete_photo_objective`): the only check is the framing angle to the target position (`_photo_framing_angle_deg` vs `_photo_framing_limit_deg`); there is no sun-position, terminator, or time-of-day check. The only "clock" in the game is the shuttle screen's real-world clock (`godot/scripts/shuttle/screen_display.gd:56`, `_clock_text`); Earth lighting is a fixed sun direction (`main.gd:82-88`). Any Earth-facing photo therefore counts as the "sunrise" shot, and the player has no way to know when (or whether) it is sunrise. The repeatable `photo_earth` follow-up ("No two sunrises look the same up here.", `missions.json:692`) makes the same unrepresentable claim.
- Fix required: either implement a visible sunrise state (a sun/terminator cycle or a "sunrise pass" window the HUD/tablet announces, with the objective checkable only then), or rewrite the objective to what the game checks ("Photograph Earth", with the sunrise wording removed from briefing and follow-up). Do not keep a condition the player cannot perceive or satisfy deliberately.
- How to verify: attempt the sunrise objective at different sun/Earth orientations and confirm the game distinguishes sunrise from non-sunrise (or confirm the wording no longer claims sunrise); confirm the follow-up text matches the new wording. CODE/DATA-ONLY for the check itself: the harness completed Orbital Photography via `complete_objective` chains (log2:407-412), not via aimed photos; the framing-only conclusion is from reading `_complete_photo_objective`.

### S17 — Minor — NPC schedule places contradict where the crew actually are; one schedule puts Novak on the player's shuttle

- Doc section: Doc 07 §7.3 (lightweight schedules: work areas, breaks, radio).
- Evidence:
  - Schedules in `npcs.json` list: Command module, Science module, Engineering module, Cargo module, Earth observation window, Training area, Work platform (exterior), Docking area, and for Novak "Flight deck, shuttle / docking area" (`npcs.json:151`). In the game, all 6 NPCs only glide between two markers each inside the single social deck (`station.tscn` markers at local (2.4-5.6, 0, 7.9-12.2)); there are no walkable command/science/engineering/cargo/training modules, no work-platform NPC presence, and Novak is never on the shuttle flight deck. `npc.gd:230-256` (`_apply_schedule_pose`) moves NPCs only between their markers, ignoring the schedule `place` strings except for the state label.
  - The schedule place is returned by `talk()` (`npc.gd:330-340`) but is never displayed in the dialogue UI (see S14), so the contradiction is currently invisible in play and visible only in data — but any future schedule display (or the tablet, which already lists NPC locations as `meridian_station` for all six) would surface it. Chen's "Command module, shadowing Reyes" (`npcs.json:254`) is likewise never observable: Chen never stands with Reyes by schedule logic, only by marker coincidence.
- Fix required: align schedule `place` strings with places that exist in the build (social-deck areas, e.g. "Social deck", "Mission board", "Observation window" if labelled as such), and remove or correct Novak's shuttle flight-deck entry. If schedules are later displayed, verify the displayed place matches the NPC's actual position.
- How to verify: read `npcs.json` schedules against the station scene markers; talk to each NPC and confirm any displayed schedule/place matches where they are standing. (Checked in data + marker positions; schedule display itself was not observed because no UI shows it.)

### S18 — Minor — Wording slips that confuse a first-time player

- Doc section: Doc 09 §9.1 (briefings), Doc 07 §7.2 (roles), Doc 13 §13.6 (onboarding).
- Evidence:
  - (a) Salvage Run briefing, `missions.json:949`: "The station needs ten standing before it trusts you with this run." "Ten standing" is meaningless to the player. The real gate is `min_reputation: {"station": 10}` (`missions.json:953-955`), which is never explained: locked missions are simply hidden from the board (S2), so the player never learns the requirement or their standing. Fix: "The station only trusts couriers with a station standing of 10 or more for this run" and show the gate/standing on the board.
  - (b) The comms console says "Meridian Control here" (`main.gd:852`) while every other line, the NPC data, and the tablet say "Mission Control". Fix: use "Mission Control" consistently.
  - (c) "Kestrel Hauler" (cargo vehicle) vs "KESTREL-2" (satellite) are near-identical names used back-to-back in Chapters 2-3 (`missions.json:195, 249, 312`) with no text distinguishing a hauler from a satellite. The travel picker does list them separately ("Kestrel Hauler" vs "Satellite Worksite", `main.gd:1056`), so this is a confusion risk, not a proven misdirection. Fix: add one distinguishing phrase in the Payload Delivery briefing ("the cargo vehicle Kestrel Hauler — not the KESTREL-2 satellite").
  - (d) First Shift briefing, `missions.json:4`: "check the mission tablet before you go anywhere" — but the tablet objective (`use_tablet`) is 7th of 8, after traversing to the middeck, grabbing and securing the toolbox (`missions.json:7-75` objective order). Fix: move the tablet objective earlier, or change the briefing to "check the mission tablet before you leave the shuttle".
  - (e) Station Errand briefing, `missions.json:807`: "carry a case across the station, find a missing checklist, and check in with the crew." There is no "check in with the crew" objective; the objectives are talk to Chen, deliver to a place (`station_social_area`, `missions.json:822-828`), and the optional checklist (S12). The delivery destination is unnamed in the briefing. Fix: name the destination ("carry the case to the social area") and either add the check-in step or remove it from the briefing.
- How to verify: re-read each briefing in the board/tablet after the fix and confirm the wording matches the objective list and the gate/place it names; confirm "Meridian Control" no longer appears.

### S19 — Minor — The rescue and the derelict threads end anonymously: an unnamed pod occupant, unnamed derelict crew, and no way to revisit discoveries

- Doc section: Doc 09 §9.3.4/§9.3.5; Doc 06 §6.5 (crew logs as exploration reward); Doc 08 §8.2 (discover crew logs).
- Evidence:
  - Rescue: briefing, `missions.json:1010`: "one crew member aboard" — no name, no voice, no identity. Pod inspect text, `godot/scenes/world/debris_field.tscn:768`: "Stranded pod: one crew member inside, suit OK. Stabilise it, then report." Follow-up, `missions.json:1012`: "The crew member sends thanks." — the thanks are never delivered by anyone (see S3/S14), and the occupant never appears as an NPC or in any later line. The thread opens and closes anonymously.
  - Derelict logs: `godot/scenes/world/derelict_asset.tscn` (Log1/Log2/Log3 metadata) — three one-line logs with no vessel name, crew names, dates, or organisation; "the storm" (Log 2) is unexplained (a solar storm is never mentioned elsewhere). The content is internally consistent with the grounded mystery (see "Coherent" below) but thin: the player learns nothing about who the derelict belonged to or what happened to its crew, beyond "nobody came" and "leaving the beacon on".
  - Re-reading: `_read_log` (`main.gd:1301-1318`) completes `inspect_logs` only when that objective is current, even though the `read_derelict_log_N` flags persist. A player who reads the logs before `inspect_logs` becomes current (e.g. by visiting the derelict early in free roam) must interact with each log again for the objective to register — CODE/DATA-ONLY, from reading `_read_log`; the harness read the logs while `reach_derelict` was current (log2:533-538, index stayed 1) and completed the objective later via `complete_objective`, so the re-read requirement was not play-verified. Mitigation: log texts are stored as messages and remain readable in the tablet Crew tab (Messages), capped at 30 (`game_state.gd:152-158`), but the `discovered` list itself (`game_state.gd:29, 199, 215`) has no UI: the `discovery_log` unlock from Unusual Signal is never read by any code, and there is no Discoveries tab.
- Fix required: name the rescued occupant (or explicitly keep them anonymous for a stated reason and have Reyes name them in the follow-up); give the derelict a vessel/expedition name and dates in at least one log; make already-read logs count when `inspect_logs` becomes current (check flags on objective advance); add the discovery log to the tablet (or state that messages are the log). Keep the mystery open (see "Coherent") — naming the vessel is not the same as explaining the signal.
- How to verify: read the logs out of order and confirm the objective completes without re-reading; complete Rescue and confirm the occupant is named in the follow-up; open the tablet and confirm discoveries are re-readable after leaving the derelict.

### S20 — Minor — Every NPC's first dialogue choice opens the same global board, including Chen's "I do not have jobs to offer yet"

- Doc section: Doc 07 §7.4 (offer jobs, request help); Doc 13 §13.4 (mission discovery via NPCs).
- Evidence:
  - `_on_dialogue_choice` (`main.gd:1094-1112`): choosing index 0 (the job-offer line) always opens the mission board, regardless of NPC. The job-offer texts promise NPC-specific work — Park: "one satellite unit that needs replacing" (npcs.json, Park); Okafor: "photographs and careful experiment runs"; Novak: "cargo runs when Haddad is short a courier" — but the board shows the same gated global list (S2), with no mapping from NPC to offered job, and no NPC acknowledgement when the board opens. Chen's job-offer line is "I do not have jobs to offer yet, but I have errands, and I am grateful for help with every one of them." (npcs.json, Chen) — yet its button opens the board exactly like the others, including jobs Chen cannot offer. Choosing the help line only shows a subtitle and +1 trust (`main.gd:1104-1110`); the NPC never responds further.
  - Playthrough: Reyes dialogue dump (log2 dialogue-reyes) shows the job line as a full-sentence button; choosing it opened the board (screenshot `08_mission_board.png`).
- Fix required: either make the first choice NPC-specific (filter/highlight that NPC's jobs on the board, or open a short NPC-specific offer), or change Chen's line/button so it does not promise a board it cannot fill (e.g. a "Chen's errand" choice that starts `station_errand` when available). At minimum, have the NPC acknowledge the choice in a subtitle before the board opens.
- How to verify: talk to each NPC, choose the job line, and confirm the board content or acknowledgement is NPC-specific (or Chen's choice no longer opens the generic board); confirm Park's satellite-unit offer and Okafor's experiment offer lead to the corresponding missions when available (after S2).

### S21 — Minor — No introduction for the player and no acknowledgement that the campaign has ended

- Doc section: Doc 01 §1.6 (player fantasy: "an astronaut building a career and reputation"); Doc 03 §3.2 (session loop begins "Wake or return to the shuttle"); Doc 09 §9.3.5.
- Evidence:
  - Title screen (`godot/scenes/ui/title_screen.tscn:38,45`) says only "ORBIT ZERO" / "A fictional story in low Earth orbit. No NASA affiliation." No name, rank, posting, or reason for being aboard is ever given; the first spoken line is Mission Control's "Meridian Runner, you are go for First Shift. Take your time." (`main.gd:316`). The player is a "new astronaut" by implication only (Doc 11 §11.1), while Chen is explicitly "New astronaut, first posting" (npcs.json, Chen) — the player's seniority relative to Chen, and why Commander Reyes is "expecting" the player (First Shift follow-up, invisible per S3), is never established.
  - Recordings can run ahead of the story: the cabin "Play recording" activity cycles the three recordings in `data/activities.json` in order with no progress gate (`main.gd:918-934`), so Reyes's "Good work on the last run. The station crew noticed." can play before the player has completed any run. CODE/DATA-ONLY (activity not driven in the harness; conclusion from reading the ungated cycle).
  - Ending: after the final chain in the harness, the state was `mission=` empty, HUD "Free roam", credits 1995 (log2:543, 838) — no finale text, no "campaign complete", no Chapter 5 close. Combined with S3/S4, a player who finishes Unusual Signal (once S1/S2 are fixed) receives only "Mission complete: unusual_signal" and repeatable side jobs, with no signal that the story arc is over or deliberately left open.
- Fix required: add a short opening setup (one or two lines on the title screen or as the first Mission Control message: who the player is, first posting aboard Meridian Runner, reporting to Reyes); gate the Reyes recording until at least one mission is complete (or rewrite it to be progress-neutral); add a brief campaign-close line after Unusual Signal completes, stating plainly that the signal remains unexplained and the station will keep working (matching the Doc 09 §9.3.5 open-thread intent, now actually shown via S3).
- How to verify: New Game → confirm the opening setup is shown before First Shift; play the recordings before any mission and confirm no "last run" praise; complete Unusual Signal and confirm a closing line appears.

## Counts

- Blocker: 3 (S1, S2, S3)
- Major: 13 (S4, S5, S6, S7, S8, S9, S10, S11, S12, S13, S14, S15, S16)
- Minor: 5 (S17, S18, S19, S20, S21)
- Total: 21 findings

## Which story threads are coherent and which are not

**Coherent in the data (intent is sound; the game fails to deliver it):**

- The 5-chapter assignment of missions in `missions.json` matches the Doc 09 §9.3 outline: Ch1 First Orbit (`first_shift`, `a_loose_end`); Ch2 Orbital Neighbourhood (`station_arrival`, `payload_delivery` + side jobs); Ch3 Outside Work (`outside_inspection`, `replace_the_unit`, `orbital_photography`); Ch4 Complications (`lost_cargo`, `rescue_recovery`); Ch5 The Discovery (`unusual_signal`). The chapter structure itself is not contradictory — it is invisible (S4) and unreachable (S2).
- The signal mystery's content is internally consistent and grounded, as Doc 09 §9.3.5 intends: the derelict logs ("the signal is not ours", "started after the storm", "Do not trust the easy explanation"), the briefing's "Keep a grounded head", and the open follow-up ("What it is remains open") do not contradict each other and introduce no aliens, contact, or ungrounded claims. The open ending is NOT a defect in itself; the defects are that the player cannot reach it (S1, S2), is never told the thread started (S5), and never sees the ending text (S3).
- NPC roles match Doc 07 §7.2 exactly (Commander, Scientist, Engineer, Pilot, Logistics Specialist, New Astronaut, radio-only Mission Control), and no NPC contradicts another's role or greeting. Low-trust and high-trust greeting dicts for all 6 crew were read in play and are role-consistent; high-trust greetings switch correctly once trust passes each NPC's `job_offer` threshold.
- The intended payoff chains exist in data and are coherent: A Loose End → Okafor photography (follow-up → Orbital Photography); Outside Inspection → Replace the Unit (follow-up names the failed unit); Lost Cargo → Unusual Signal (follow-up + hint flag). They fail only because follow-ups are never shown (S3) and unlocks are missing (S2, S5).
- First Shift's objective order matches the Doc 13 §13.6 onboarding order (look, push-off, stop, handrail, grab, secure, device, move) and was verified advancing in that order by real objective checks in the playthrough (log2:103-113, look → push-off → stop → traverse → grab; secure required a `complete_objective` chain step in the harness — see "How the playthrough was driven" below).
- Place/craft naming is consistent throughout: Meridian Runner (shuttle), Meridian Station, Kestrel Hauler, KESTREL-2, derelict asset, debris field, work platform are used with the same meanings in missions, NPC lines, and the travel picker, apart from the slips in S18.
- The dynamic-event set in `data/events.json` matches the Doc 10 §10.3 examples and does not contradict any mission story; the `unusual_object` event does not name or spoil the signal.

**Not coherent as played (the player cannot follow them):**

- The campaign arc as a whole: Chapters 3-5 are unreachable (S2), Chapter 5 is blocked at its first objective even if reached (S1), chapter boundaries are invisible (S4), and every follow-up consequence is invisible (S3). A first-time player following only what the game shows reaches Station Arrival and then has no further story.
- The Unusual Signal thread: no beginning (S5), premature/gated NPC reactions (S6), a promised decision that does not exist (S7), and an ending that is never shown (S3). The thread is coherent on paper and incoherent in play.
- NPC relationships: trust is promised to grant access/equipment (S13), completion reactions are misattributed to the nearest NPC (S14), schedules describe places the crew never occupy (S17), and job offers do not map to jobs (S20). The crew read as consistent personalities in their static lines, but the game does not let those lines respond to what the player actually did.
- Mission promises vs outcomes: EVA-or-arm / repair-or-replace (S8), sunrise photography (S16), required equipment (S11), optional objectives (S12), and the Chapter 4 "Complications" label (S9) all promise more than the game delivers. Briefings themselves are unrecoverable after accepting (S10), so the player cannot even re-check what was promised.

## Checked and found no story issue (with how)

- NPC role/greeting consistency: read `talk()` dicts for all 6 crew at trust 0 and after +25 trust/+40 station reputation in the running game; greetings, roles, job offers, help, completion, and discovery lines are all role-consistent and no NPC contradicts another's role or schedule role. (Discovery-line timeline problems are S6, not role contradictions.)
- Mission-vs-Doc-09.5 named missions: all 9 named missions exist in `missions.json` with matching titles/briefings/objectives (First Shift, A Loose End, Station Arrival, Payload Delivery, Outside Inspection, Replace the Unit, Orbital Photography, Lost Cargo, Unusual Signal). Their absence in play is an unlock/completion defect (S1, S2), not missing data.
- Mission objective chains: all 21 missions' objectives complete in order through `MissionManager.complete_objective` with correct credit/reputation rewards (driver state logs show credits rising 150 → 1995 and reputation tracks accumulating across all chains; every mission ended with an empty current mission). Where a chain step was also driven by a real interaction (First Shift look/push/stop/traverse/grab; Outside Inspection airlock prep advancing `prep_suit` → `exit_airlock`; derelict `_read_log` flagging all three logs), that is stated in the finding or here.
- Derelict log internal consistency: read all three log texts from the scene metadata and via `_read_log` in play; they agree with each other and with the briefing (signal not theirs, source unfound, beacon left on). Thinness/anonymity is S19, not contradiction.
- No other contradictions found between NPC lines and mission briefings beyond S6/S18: Reyes's "calm station", Okafor's "patience/data" lines, Park's tool lines, Novak's flying lines, Haddad's label/seal/destination lines, and Chen's newcomer lines all match their briefings and roles. No mission promises a named sequel mission that is missing from data, apart from the follow-up/unlock links covered by S2/S3/S5.
- Multiplayer and VR were excluded from findings per the brief (Docs: multiplayer P3/not MVP; VR an open question). Docs 19-21 were skimmed only and produced no story findings, as instructed (research, not features).

## How the playthrough was driven (limits, stated plainly)

- Real-game driving: title → New Game; First Shift look/push-off/stop/traverse/grab advanced by the game's own `_check_objectives`/`_process` checks; toolbox grab via the real `GrabSystem.try_grab` (succeeded); tablet use via the real `_show_tablet`; Outside Inspection suit prep via the real `_try_airlock_interact` (advanced `prep_suit` → `exit_airlock`); all 6 crew `talk()` dicts read at low and high trust; Reyes dialogue + board opened via the real `_talk_to_npc`/`_on_dialogue_choice`; derelict logs read via the real `_read_log` on the real log nodes; discovery trigger via the real `add_discovery`.
- CODE/DATA-ONLY (direct method calls, not input play): completing most objective chains via `MissionManager.complete_objective`; starting the 18 non-starter missions via `start_mission` (to inspect their text/completion at all, since S2 blocks them); docking via `_on_docked`; deck access by teleport after the hatch-transit interact press did not fire from the port position in the harness (transit code itself was not judged broken — it was not successfully driven); `secure_held` for the toolbox returned false from the harness position, so First Shift's secure step was completed via the objective chain; the robotic-arm and repair-only paths for Replace the Unit, aimed sunrise photos, the re-read requirement for derelict logs, and the recordings cycle were assessed from code + data, not driven.
- The hatch-transit press, docking capture evaluation, and EVA exterior movement were not fully driven by simulated input in this harness; no story finding depends on them except where explicitly labelled.
- Known visual defects (blotchy walls, blobby Earth, toy-like station, social-deck framing, primitive suits, no walk cycle, no faces) were not re-reported, per the brief.
