# GAP AUDIT — ORBIT ZERO docs vs Godot build

Written 6 Dec 2026, before Phase 2 implementation, from a fresh read of
every gameplay doc in
`ORBIT_ZERO_Updated_Game_Documentation_0_t7ez.zip` (Docs 01–18,
`DECISIONS_AND_OPEN_QUESTIONS.md`, `GLOSSARY.md`) against the Godot 4.7.2
project in `godot/`. Evidence is a file plus function, scene node, or data
entry that was actually read. "No evidence" means grep over
`scripts/`, `scenes/`, and `data/` found nothing.

Status meanings: **Implemented** — the behaviour exists in code/data and
is exercised or directly readable. **Partial** — present in part, or
present but with no real effect, no reachable path, or a known broken
completion path. **Missing** — no evidence. **Excluded** — out of scope
by the docs or by the Phase 2 instruction, with the reason given.
**Not verified here** is recorded separately for things that exist in
code but cannot be judged on this VM (feel, frame rate, real-GPU look).

Docs 19–21 (competitive research, market/positioning analysis, research
sources) are research, not game features. They are not audited as
features and nothing from them is implemented as a feature.

Engine decision (was open question 1): Godot 4.7.2-stable, chosen by
Vatsal 6 Dec 2026. Platform: PC first; a Linux export builds. All names
in the build are fictional; no space-agency affiliation is implied.

## Counts (before Phase 2 implementation)

| Status | Rows |
|---|---|
| Implemented | 52 |
| Partial | 44 |
| Missing | 27 |
| Excluded | 6 |
| **Total rows** | **129** |

Counts after Phase 2 implementation are in the "After Phase 2" section
at the end of this file.

## Doc 01 — Game vision and design pillars

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 1.1 | Open-world shuttle life, zero-G physics governs play | Implemented | `scripts/player/player_controller.gd`, `scripts/physics/grab_system.gd`, main loop in `scripts/main.gd` |
| 1.3 | Freedom, world beyond missions, main + side missions, NPC routines, random encounters, progression, multiple approaches, sense of place | Partial | All present except multiple approaches (§9.6, row 9.6) and random encounters are flags-only (§10) |
| 1.4A | Freedom in orbit: explore, travel, work, photograph, float | Implemented | Missions, travel console, photo capture, free roam |
| 1.4B | Shuttle is home: persistent detailed space, not a menu | Implemented | `scenes/shuttle_interior.tscn`, persistence via SaveSystem |
| 1.4C | Zero gravity is the toy: inertia, handholds, thrusters, grab/throw/tether/secure | Implemented | Harness checks 1–14 pass |
| 1.4D | Living neighbourhood: stations, craft, NPCs, traffic, comms, maintenance, events | Partial | Traffic is far-field rail only; maintenance activity has no visible action (§12.5) |
| 1.4E | Missions give direction, not restriction; side/free roam stay open | Implemented | Missions are opt-in; free roam always available |
| 1.4F | Systems create stories: loose objects, failed systems, missed docking, improvised repair | Partial | Loose objects and failed systems exist; event effects are flags-only, so stories rarely change the visible world |
| 1.5 | Tone: grounded, adventurous, curious, occasionally humorous, cinematic | Implemented | Dialogue and briefings in `data/npcs.json`, `data/missions.json` |
| 1.7 | Boundaries: no crime/combat/punishing survival/full simulator/huge galaxy/training tool | Implemented | No such systems exist |
| 1.8 | Success criteria (playtesters enjoy shuttle, movement, discovery, NPCs, unscripted moments, keep exploring) | Not verified here | Human playtest only; no playtest recorded |

## Doc 02 — Open-world design

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 2.1 | Dense neighbourhood: shuttle, station, cargo vehicle, satellite worksite, debris/salvage area, discoverable/abandoned assets | Implemented | `scenes/world/` has all six location scenes; shuttle interior scene |
| 2.2 | Five world layers (home, local orbital, social, mission, discovery) | Implemented | Shuttle, WorldManager locations, NPCs/board, MissionManager, discoveries in GameState |
| 2.3 | Freedom model: main mission, side job, station visit, return, docking practice, Earth photos, derelict, help NPC, do nothing | Partial | Docking practice has no dedicated challenge (§8.2); the rest exist |
| 2.4 | Each location: visual identity, activity, interactable, reason to return, event/NPC hook | Partial | Debris field, derelict, and work platform have thin return reasons and few interactables; station and shuttle are dense |
| 2.5 | Readable region without invisible walls: routes, corridors, comms range, fuel/time constraints, nav aids | Partial | Routes and nav aids exist (travel console, map, nav target). Fuel, time, and comms-range constraints: no evidence |
| 2.6 | Simulation tiers: near full, local simplified, far cinematic, off-screen abstract | Partial | `scripts/world/world_manager.gd` tier labels + far-field rail; no streaming/LOD; tiers are not distance-driven |
| 2.7 | Discovery through NPCs, radio, boards, POIs, briefings, clues, curiosity | Implemented | Dialogue job offers, radio subtitles, mission board, tablet map, briefings, derelict logs |
| 2.8 | Reactivity: reputation, trust, mission availability, equipment access, repair costs, event selection | Partial | Reputation/trust tracked; mission availability is not gated (row 11.4); equipment access not gated; no repair-cost system |

## Doc 03 — Core loop and player fantasy

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 3.1 | Moment loop: observe, move, interact, solve/experiment, feedback, choose next | Implemented | HUD prompts, interaction dispatch, subtitles |
| 3.2 | Session loop: return, check messages/offers/status, choose, prepare, travel, perform, return/debrief, customise/rest | Partial | Messages review (§5.6) and customise (§11.6) are missing; the rest exist |
| 3.3 | Long-term loop: reputation, skills, unlocks, equipment, recurring NPCs, hidden stories, freedom | Partial | Skills are tracked but never awarded or read (row 11.2); hidden stories exist (derelict) |
| 3.4 | Session mix: quiet, physical, social, purposeful, surprise | Implemented | All five kinds of content exist |
| 3.5 | Food/water/sleep/exercise optional immersion only, no survival meters | Partial | No survival meters (good), but the activities themselves are missing (§5.6), so the immersion half is absent |
| 3.6 | Multiple approaches: thrusters or push-off; arm or EVA; NPC help or solo; repair or replace; optional objectives | Partial | Push-off/thrusters and optional objectives exist. Arm-or-EVA and repair-or-replace are text only (§9.6). NPC help: no evidence |
| 3.7 | Fun without objectives: toss/catch, precision movement, race, docking challenges, photos, explore, microgravity sports | Partial | Toss/catch, photos, explore exist. Racing: no evidence (multiplayer note only). Docking challenge: no dedicated challenge. Sports: hoops scoring missing (row 8.2) |

## Doc 04 — Zero gravity and physics

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 4.2 | 6DoF, translation and rotation independent | Implemented | `player_controller.gd`; harness `rotation_keeps_velocity` |
| 4.3 | Modes: free drift, push-off, handrail traversal, braced interaction, thruster translation, auto-stabilisation/auto-braking | Partial | Five modes implemented. Orientation stabilisation: no evidence (auto-brake only) |
| 4.4 | Object simulation: mass class, velocities, collision shape, grabbable/attachment points, state, mission-critical flag + recovery | Implemented | Mass classes, states, shapes exist (`physics_object.gd`). CORRECTION (Phase 2): the `mission_critical` flag DOES exist in both the script export and `data/physics_objects.json`, and `object_spawner.gd` applies it; recovery is via respawn flags in MissionManager. The pre-Phase-2 audit understated this. Remaining gap is only the recovery-policy wording, which is not surfaced in UI |
| 4.4 | Mass classes light/medium/heavy; heavy needs more effort, may need two hands or a brace | Partial | Throw power and hold stiffness differ by class (`grab_system.gd` THROW_POWER/HOLD_STIFFNESS). No two-hand or brace requirement |
| 4.5 | Verbs: grab, rotate, push, pull, throw, catch, attach, tether, store, inspect, use; momentum kept on release | Implemented | All verbs in grab_system/main dispatch; harness checks grab/release momentum |
| 4.6 | Systemic physics comedy/stories, not scripts | Implemented | Emergent from Jolt physics; no slapstick scripts |
| 4.7 | Tethers: attachment points, length, tension feedback, warning states; reliable handrails; recovery options | Partial | Tether length/tension/warnings implemented (`physics/tether.gd`, warn at 0.8, overextend at 1.0). Object tethering is a state only, no attach UI. Recovery: respawn/checkpoint exists |
| 4.8 | Performance: nearby full sim, sleep inactive, simple shapes, no long constraint chains, authored effects, profiling | Partial | Jolt sleep + simple shapes; no profiling evidence; no object-count guard |
| 4.9 | Comfort: adjustable acceleration, rotation, shake, sensitivity, orientation cues, auto-braking, reduced motion | Partial | Acceleration slider, sensitivity slider, reduced-motion shake gate, orientation HUD label, auto-brake. No separate rotation-speed or shake-amount setting |
| 4.10 | Acceptance: momentum persists; rotation independent; no teleport/explosion on grab; secure holds; heavy feels heavier; reliable stop | Implemented | All covered by harness checks 1–14 except "heavy feels heavier" (Partial, row 4.4) |

## Doc 05 — Interaction and shuttle interior

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 5.2 | Flight deck: nav, comms, monitoring, arm ops, seating, displays, windows | Partial | All except arm operations UI (arm is a separate guided sequence) and external cameras (§12.5) |
| 5.2 | Middeck/living: food, water, storage, sleeping bags, laptop, personal items, exercise equipment, camera, tablet | Partial | Exercise equipment: no node in `shuttle_interior.tscn`. Rest exist as bunks/sleeping bags, laptop/camera/tablet as objects |
| 5.2 | Airlock: hatch, suit storage, equipment checks, tether, pressure-cycle UI, tool racks | Partial | Hatch, suit prep, tether, pressure cycle exist. Suit storage and tool racks: no distinct nodes/evidence; pressure-cycle interface is the interact prompt, not a panel |
| 5.2 | Payload bay: cargo restraints, payloads, robotic arm, external cameras, handrails, work areas | Partial | Crates/rack/arm/handrails exist. External cameras: no evidence. Cargo restraints: crates are static scenery |
| 5.2 | Exterior: handrails, tether points, replaceable modules, satellites, work platforms | Implemented | All present as nodes/locations |
| 5.3 | Object types: decorative, inspectable, operable, physics, mission-critical, consumable, secured/mounted | Implemented | Consumables work via cabin eat/drink (Phase 2). Mission-critical flag exists and is wired (see corrected row 4.4) |
| 5.4 | Initial object set: laptop, camera, food, water, toolbox, screwdriver, flashlight, locker, switch, nav, comms, tablet, case, hatch, handrail | Implemented | All in `data/physics_objects.json` or as scene nodes |
| 5.5 | Verbs: grab, use, toggle, open, close, rotate, connect, disconnect, attach, detach, inspect, store, retrieve, brace, carry | Partial | Open/close: storage store/retrieve works with no door animation. Connect/disconnect: tether attach/detach works. Carry = held state. Rest implemented |
| 5.6 | Cabin activities: eat, drink, rest, exercise, organise, messages, recordings, photographs, mission plans | Missing | Eat, drink, exercise, recordings/music: no evidence. Rest, organise, messages: no activity action (bunks/locker/tablet exist as scenery/UI only). Photographs and mission plans implemented |
| 5.7 | Functional controls: switches change real state, screens show useful info | Implemented | `switch_panel.gd`, `screen_display.gd`, GameState systems |
| 5.8 | Environmental storytelling: patches, photos, labels, checklists, marks, recordings, crew objects | Partial | PatchPanel and checklist sheets exist as scenery. Personal photos display and recordings: no evidence |
| 5.9 | First interior slice: one room, window, handrail, locker, light/medium objects, laptop/screen, switch, hatch, short activity | Implemented | All present; First Shift is the short activity |

## Doc 06 — Orbital world and locations

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 6.2.1 | Player shuttle: home, storage, cockpit, preparation | Implemented | Interior + storage + screens |
| 6.2.2 | Station: social hub, shops/service counter, crew, science, mission board | Partial | Crew, science mission, board exist. Shops/service counter: no evidence (no purchase path, row 11.5) |
| 6.2.3 | Cargo vehicle: logistics and transport missions | Partial | Scene + delivery missions exist; no boarding, status, or cargo-prep interaction (§12.5) |
| 6.2.4 | Satellite worksite: repair, inspection, deployment | Partial | Repair/inspection exist. Deployment: no satellite-deployment action (payload delivery is a case delivery) |
| 6.2.5 | Debris field: retrieval, salvage, photography, navigation challenge | Partial | Retrieval (Lost Cargo) and photography exist. Salvage and navigation challenge: no evidence |
| 6.2.6 | Derelict asset: exploration and narrative discovery | Partial | Logs and photo objective exist; reading the logs has no UI/text path (no code reads `log_id` metadata) |
| 6.2.7 | Work platform: construction and maintenance tasks | Partial | Hoops geometry exists; construction/maintenance tasks: no evidence; hoop scoring missing |
| 6.3 | Location template fields (identity, arrival, activities, NPCs/services, interactables, hazards, hooks, discoveries, revisit reason) | Partial | Identity/arrival/hooks/discoveries implemented everywhere; activities, NPCs/services, hazards, and revisit reasons are thin outside the station |
| 6.4 | Station hosts crew routines, board, equipment services, science demos, social activities, training challenges, new destinations | Partial | Routines, board, science mission, errands exist. Equipment services, training challenges (hoops/nav practice), and destination unlocks via station: equipment services missing; destination access is via mission unlocks |
| 6.5 | Exploration rewards: photographs, logs, unusual objects, abandoned equipment, stories, mission leads | Partial | Photographs, logs (nodes), unusual object, leads via follow-up text exist. Abandoned equipment pickup: no evidence |
| 6.6 | Expansion (lunar orbit/surface, more craft) | Excluded | Post-launch ambition per the doc itself; not MVP |
| 6.7 | Density over distance | Implemented | Compact offsets in WorldManager |

## Doc 07 — NPCs and living world

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 7.2 | Seven roles: commander, scientist, engineer, pilot, logistics, new astronaut, mission control operator | Implemented | All in `data/npcs.json` (6 on station + radio-only Mission Control) |
| 7.3 | Lightweight schedules: work, move, task/experiment, breaks, radio, event response | Partial | Work/break/radio schedule states with marker poses (`npc.gd`). No movement between areas (poses teleport on schedule advance); no event response hook |
| 7.4 | Conversations: offer jobs, explain systems, request help, react to completion, comment on discoveries, give access/equipment on trust | Partial | Job offers, help requests, completion follow-ups exist. System explanations: partial (help text in dialogue). Discovery comments: no evidence. Access/equipment on trust: no gating reads trust thresholds except greeting variants |
| 7.5 | Relationship values: trust, reputation, reliability, faction standing; no sprawling morality | Partial | Trust (flags, read for greetings), reputation (3 factions), standing (same dict). Reliability: no separate value. Trust is never increased by any code path (no `trust_` writes found) |
| 7.6 | Reactivity: restricted area, mishandling, help, completion, late return, discovery | Missing | No react function in `npc.gd`; no hooks in `main.gd` for any of the six triggers |
| 7.7 | 4–6 memorable NPCs, not dozens | Implemented | 6 + radio operator |

## Doc 08 — Activities and side content

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 8.2 | Everyday life: eat/drink, rest, exercise, organise, music/recordings, messages, decorate personal area | Missing | Same gap as §5.6; no activity actions exist |
| 8.2 | Zero-G play: throw/catch, precision placement, timed handrail traversal, floating targets, hoops, cargo time trials | Partial | Throw/catch and placement (secure mounts) exist. Timed traversal, floating targets, cargo time trials: no evidence. Hoops: geometry + mission only, no scoring |
| 8.2 | Exploration: photograph Earth, unusual objects, abandoned assets, crew logs, identify satellites/modules | Partial | Earth photos, unusual object, derelict exist. Crew-log reading UI missing; satellite/module identification is inspect objectives only |
| 8.2 | Professional work: repairs, cargo, inspection, science, camera calibration, navigation practice, rescue/recovery | Partial | Repairs, cargo, inspection, science exist as missions. Camera calibration, navigation practice: no evidence. Rescue/recovery: tool recovery + lost cargo only; no rescue mission |
| 8.2 | Social: talk, help NPC, training challenge, station event | Partial | Talk/help exist. Training challenge and station event participation: hoops broken; station events are flags-only |
| 8.3 | Drifting Camera example | Implemented | `a_loose_end` mission |
| 8.3 | Orbital Photographer example | Implemented | `orbital_photography` + `photo_earth` missions |
| 8.3 | Cargo Courier (fragile, no damage) | Partial | `payload_delivery` exists; no fragility/damage tracking on the case |
| 8.3 | Zero-G Hoops example | Partial | Mission + hoop geometry exist; ball-through-hoop detection missing, so the mission cannot complete |
| 8.3 | Tool Recovery example | Implemented | `tool_recovery` mission |
| 8.3 | Station Errand example | Implemented | `station_errand` mission |
| 8.4 | Rewards: credits, reputation, equipment access, photo entries, cosmetics, activity unlocks; not all mandatory | Partial | Credits, reputation, photo entries, unlocks exist. Equipment access and cosmetics: no evidence |

## Doc 09 — Missions and story campaign

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 9.1 | Mission structure: briefing, equipment, primary/optional objectives, complications, checkpoints, completion/rewards, follow-up | Partial | All except dynamic complications (events are not wired into missions) |
| 9.2 | Types: navigation, docking, cargo, deployment, repair, EVA, rescue/recovery, science, photography, station support, exploration | Partial | Navigation as a mission type: no dedicated mission. Deployment: partial (row 6.2.4). Rescue/recovery: partial (row 8.2). Rest implemented |
| 9.3.1 | Chapter 1 First Orbit | Implemented | `first_shift`, `a_loose_end` |
| 9.3.2 | Chapter 2 Orbital Neighbourhood | Implemented | `station_arrival`, `payload_delivery` + side jobs |
| 9.3.3 | Chapter 3 Outside Work | Implemented | `outside_inspection`, `replace_the_unit`, `orbital_photography` |
| 9.3.4 | Chapter 4 Complications (failures, discoveries, conflicting priorities) | Partial | Only `lost_cargo`; no failure sequence or conflicting-priority content |
| 9.3.5 | Chapter 5 The Discovery | Partial | Only `unusual_signal`; single mission, mystery thread ends at follow-up text |
| 9.4 | Main vs side; free roam between beats | Implemented | MissionManager + board + free roam |
| 9.5 | All 9 named missions | Partial | 8 completable. `unusual_signal` inspect-logs objective has no completion path (no log-reading code). `zero_g_hoops` is a side job, not a named mission, and cannot complete (row 8.3) |
| 9.6 | Approach flexibility: EVA/arm, repair/replace, solo/NPC-assisted, direct/safer route | Partial | EVA-or-arm and repair-or-replace appear in briefing text only; the completion path is EVA + replace. No NPC assist, no route choice |
| 9.7 | Pacing: calm, active, complication, resolution; not every mission an emergency | Implemented | Briefings/objectives alternate calm and active work; no forced emergencies |

## Doc 10 — Dynamic events and world reactivity

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 10.2 | Families: cabin, equipment, station, NPC requests, traffic, debris, discovery, mission complications, weather/lighting/observation | Partial | 8 of 9 in `data/events.json`. Weather/lighting/observation moments: no event family |
| 10.3 | All 9 example events | Partial | All 9 exist as data. Effects are flags + HUD/radio text only; no visible world change (EventDirector header comment admits this) |
| 10.4 | Director rules: context-aware, cooldowns, no stacking, no critical during animations, tools accessible, clear warnings, respect tutorial/accessibility, some purely atmospheric/funny | Partial | Cooldowns and no-stacking implemented (`event_director.gd`). Context filter exists. No animation-state, tool-access, tutorial, or accessibility guards in `request_event`/`trigger_event` |
| 10.5 | Consequences: reputation, trust, equipment condition, mission access, repair costs; no opaque punishment | Partial | Reputation changes exist. Trust never changes (row 7.5). Equipment condition: damaged state exists but events do not set it. Mission access gating: none. Repair costs: none |
| 10.6 | Fail-forward: recovery, checkpoints, spare tools, mission restart, explanations; no permanent loss of critical objects | Implemented | Checkpoints, `restart_at_checkpoint`, respawn flags, restart text; mission-critical respawn flagging |

## Doc 11 — Progression, economy, customisation

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 11.2 | Six progression tracks; skills unlock options/clarity, not remove challenge | Partial | Six tracks in GameState SKILL_TRACKS. No code awards skills and no code reads them |
| 11.3 | Currency + rewards: equipment, tools, improvements, storage, patches, photo equipment, access | Partial | Credits + unlocks exist. Equipment/tools/improvements/patches/photo equipment as rewards: no evidence beyond unlock flags |
| 11.4 | Reputation influences job availability, NPC responses, sensitive equipment access | Partial | Reputation is tracked and shown; NPC greetings vary by trust thresholds. Job availability is not gated (`get_available_missions` does not exist; board falls back to all missions). Equipment access gating: no evidence |
| 11.5 | Eight upgrades with real effects | Partial | All 8 in `data/upgrades.json` with flag-only effects. No code reads any `upgrade_*` flag. No purchase path exists (no buy code) |
| 11.6 | Customisation: patches/photos display, organise storage, layout options, suit accents/patches, personal crew area | Missing | No customisation actions or state. PatchPanel/checklists are static scenery; storage organise is store/retrieve only |
| 11.7 | Guardrails: no pay-to-win, no grind gates, rewards unlock play styles, free-roam discovery | Implemented | No monetisation; no grind gates; free-roam discoveries exist |

## Doc 12 — Vehicles, travel, docking

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 12.2 | Vehicle types: shuttle, cargo transporter, station service craft, inspection vehicle (later), visiting traffic | Partial | Shuttle and cargo vehicle scenes exist. Station service craft: no scene. Visiting traffic: far-field rail motion only. Inspection vehicle is "possible later" — excluded below |
| 12.3 | Travel: simplified routes, relative-motion displays, no full solar system | Implemented | Travel console + rail drift + docking relative-motion readout |
| 12.4 | Docking steps: identify, match motion, align, approach, capture, confirm secure | Partial | Identify/match/align/approach/capture in `docking.gd` + HUD. Confirm-secure step is a flag + subtitle, not a distinct step |
| 12.4 | Assisted and advanced modes | Implemented | `docking.gd` assisted_mode + `apply_assist`; advanced returns velocity untouched |
| 12.5 | Vehicle interaction: enter/exit, status, controls, cargo prep, secure equipment, maintenance, external cameras | Missing | None of the seven has code: no enter/exit, no status display, no cargo prep, no maintenance action, no external cameras. Travel console offers destinations only |
| 12.6 | Travel constraints: fuel, time, windows, comms range, safety; selective, not tedious | Missing | No fuel, time, window, range, or safety constraint code |
| 12.7 | Future vehicles for new mission types | Excluded | Explicitly after the core shuttle is compelling; not MVP |

## Doc 13 — UI/UX and accessibility

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 13.2 | HUD: objective, prompt, velocity/drift, orientation, suit status, tether, comms, warning, nav marker | Partial | Eight of nine in `hud.gd`. Navigation marker: no 3D waypoint marker; nav target exists as text + map only |
| 13.3 | Navigation: diegetic map/tablet, station directory, radio, optional waypoints, no permanent giant HUD | Partial | Tablet + schematic map exist. Station directory: no evidence. Optional waypoints: nav target only, no player-set waypoints |
| 13.4 | Discovery sources: NPCs, board, radio, mission computer, POIs, campaign events | Implemented | All six paths exist |
| 13.5 | Auto-braking | Implemented | GameState setting + player controller |
| 13.5 | Orientation stabilisation | Missing | No evidence in player controller or settings |
| 13.5 | Adjustable acceleration and rotation | Partial | Acceleration slider exists. Rotation: mouse sensitivity only; no separate rotation-speed setting |
| 13.5 | Reduced camera shake | Implemented | `reduced_motion` gates shake in player controller |
| 13.5 | Subtitles + speaker labels | Implemented | `hud.gd show_subtitle(speaker, text)` |
| 13.5 | High-contrast interaction prompts | Missing | No setting or style variant; prompts use one fixed style |
| 13.5 | Colour-independent warnings | Partial | Warnings are text (not colour-only) in HUD, but have no icon/shape marker distinguishing them from other text |
| 13.5 | Remappable controls | Partial | Bindings are data-driven (`data/controls.json`, `input_setup.gd`) but there is no remap UI and no code path to change a binding at runtime |
| 13.5 | Seated and standing options | Missing | No evidence anywhere |
| 13.5 | Reduced-motion mode | Implemented | Setting + shake/roll gating in player controller |
| 13.5 | Pause and resume | Implemented | Pause menu, GameMode.PAUSED |
| 13.6 | Onboarding: look, push-off, stop, handrails, grab, secure, device use, move between compartments; advanced later | Implemented | First Shift teaches all of them in order |

## Doc 14 — Technical architecture

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 14.2.01 | Player Controller | Implemented | `player_controller.gd` |
| 14.2.02 | Physics Simulation | Implemented | Jolt + grab_system + physics_object |
| 14.2.03 | Interaction Framework | Implemented | Interact dispatch in `main.gd` + groups |
| 14.2.04 | Object Registry and Persistence | Partial | ObjectSpawner + SaveSystem registry; only objects that call `register_object_state` persist; no scene scan |
| 14.2.05 | Inventory and Storage | Implemented | Held + stored states, storage group, retrieve |
| 14.2.06 | Shuttle Systems | Implemented | GameState shuttle_systems + switches + screens |
| 14.2.07 | Vehicle Controller | Partial | Player controller is the shuttle controller; no separate vehicle controller for other craft |
| 14.2.08 | Docking / Relative Navigation | Implemented | `docking.gd` |
| 14.2.09 | World Manager | Implemented | `world_manager.gd` |
| 14.2.10 | Location Streaming | Partial | Locations instantiate at offsets; no streaming in/out or LOD |
| 14.2.11 | NPC Scheduler and Dialogue | Implemented | `npc.gd` + dialogue_box + npcs.json |
| 14.2.12 | Mission Manager | Implemented | `mission_manager.gd` |
| 14.2.13 | Event Director | Implemented | `event_director.gd` |
| 14.2.14 | Reputation and Progression | Partial | Reputation + skill dicts exist; skills have no effect (row 11.2) |
| 14.2.15 | Economy and Rewards | Implemented | Credits + mission rewards + unlocks |
| 14.2.16 | UI/HUD | Implemented | hud/tablet/dialogue/board/pause/title/touch scenes |
| 14.2.17 | Audio | Partial | SFX + ambience exist; breathing and music missing (§15.4/15.5) |
| 14.2.18 | Save/Load | Partial | Save/load works for credits/reputation/unlocks/settings/photo log; mission step state is lost on Continue (see §14.7) |
| 14.3 | Data-driven content: interactables, NPCs, missions, locations, events, upgrades via data, not hard-coded one-offs | Partial | NPCs, missions, events, upgrades, objects, controls are JSON. Location offsets/scenes are constants in `world_manager.gd`; many interact handlers are hard-coded by id in `main.gd` |
| 14.4 | Object state model: mounted, stored, held, loose, tethered, in-use, damaged; validated transitions; mission-critical recoverability | Implemented | Seven states in `physics_object.gd` ("secured" for mounted); transitions validated in `set_state`. Recoverability via respawn flags; `mission_critical` flag exists in script, JSON and spawner (correction, see row 4.4). Fragile damage added in Phase 2 |
| 14.5 | Simulation tiers | Partial | Row 2.6 |
| 14.6 | Performance: limit bodies, sleep, simple shapes, stream, lightweight off-screen NPCs, profile, no full distant sim | Partial | Sleep + simple shapes + far-field rail. No profiling evidence; NPC `_process` runs for all NPCs regardless of distance |
| 14.7 | Save scope: campaign, mission states, reputation, unlocks, upgrades, cabin arrangement, photo/discovery log, selected object states; not every decorative transform | Partial | Campaign flags, reputation, unlocks, upgrades, photo/discovery logs, registered object states saved. Mission step state not restored (MissionManager has no `get_save_data`/`apply_save_data`; SaveSystem falls back to an informational copy; `_resume_mission` restarts the mission at step 0). Cabin arrangement: no evidence |
| 14.8 | Multiplayer | Excluded | Not MVP per the doc; needs networking that cannot be verified here |
| 14.9 | Privacy/telemetry: disclose, minimise, purpose-limited | Implemented | No telemetry code exists; nothing to disclose |

## Doc 15 — Art, audio, presentation

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 15.1/15.2 | Grounded cinematic look: black space, detailed Earth, surfaces/labels/rails/straps/storage, cockpit instruments, distinct station interiors, suit/tool design, wear | Partial | All except distinct station interiors (exterior deck only) and straps (no strap meshes noted). Earth/shaders/textures exist |
| 15.3 | Restrained colours, practical materials, no generic neon | Implemented | Palette and materials in `materials.gd` + textures |
| 15.4 | Interior audio: ventilation, hum, clicks, velcro/latches, tool contact, impacts, radio | Partial | Hum loop, clicks, latch, repair, impact, radio exist. Velcro: no SFX file or call |
| 15.4 | Exterior audio: suit breathing, radio, vibration/tactile cues, no ordinary atmospheric sound | Partial | Radio exists. Breathing: no SFX. Exterior ambience still plays the interior hum loop quieter (-12 dB), which is atmospheric sound outside |
| 15.5 | Music: sparse ambient free roam, minimal tension, restrained cues for Earth views/completion | Missing | No music files, player, or calls |
| 15.6 | Presentation: storytelling, readable animation, clear feedback, sparing cinematic moments, rarely take control | Partial | Storytelling/feedback exist. Readable animation: NPC bob/turn only. No cinematic camera moments; control is never taken (good) |

## Doc 16 — MVP and roadmap

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 16.2 | Milestone 0: engine, 6DoF, grab/release, handrails, physics perf, visual target | Implemented | Engine chosen; prototypes are the shipped systems; perf unprofiled (row 14.6) |
| 16.3 | Milestone 1: one room, window, handrail, locker, 8–12 objects, laptop/screen, switch, basic sound | Implemented | Exceeded: full connected interior, 19 spawned objects |
| 16.4 | Milestone 2: connected decks, controls, storage + persistence, one mission, save/load | Partial | All except mission-step persistence (row 14.7) |
| 16.5 | Milestone 3: EVA slice — airlock, suit prep, tether, exterior movement, satellite repair; tense but recoverable | Partial | All exist. EVA transit teleports through the hull wall instead of passing through an open hatch (`main.gd _try_airlock_interact` sets `global_position` directly) |
| 16.6 | Milestone 4: station, service/cargo vehicle, worksite, travel/docking, 4–6 NPCs, board + activity | Implemented | All present |
| 16.7 | Milestone 5: campaign chapter, side jobs, director, reputation, progression/upgrades, photography | Partial | Progression/upgrades are flag-only with no purchase path (rows 11.2/11.5) |
| 16.8 | Milestone 6: more content, locations, accessibility, performance, polish, QA | Partial | Accessibility incomplete (§13.5); performance unprofiled; QA is this audit + harness |
| 16.9 | MVP scope: interior, exterior work area, station/docking target, 6DoF, grabbing/securing, 10–15 objects, one mission, free roam, no multiplayer, no huge world, no solar system | Implemented | All present |
| 16.10 | Scope rule: no new locations until existing ones satisfy | Implemented | No new locations added in the repair pass |

## Doc 17 — Backlog and acceptance criteria

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 17.P0 | First-person controller: stable camera/input | Implemented | Player controller + camera |
| 17.P0 | 6DoF: independent translation/rotation | Implemented | Harness |
| 17.P0 | Push-off: reliable impulse | Implemented | Harness `push_off` |
| 17.P0 | Grab/release: smooth, predictable | Implemented | Harness |
| 17.P0 | Handrails: stabilise and traverse | Implemented | Handrail group + traversal objective |
| 17.P0 | Mass classes: light/heavy feel different | Partial | Row 4.4 |
| 17.P0 | Earth window: compelling view + orbital motion | Partial | View fixed in repair pass; orbital motion is Earth rotation only, no orbit progression |
| 17.P0 | Secure mounts: object stays attached | Implemented | Harness |
| 17.P1 | Storage: open, store, retrieve | Partial | Store/retrieve work; no open/close visual or door state |
| 17.P1 | Interactive screen: useful information | Implemented | Nav/systems/comms screens |
| 17.P1 | Switch panel: real system state | Implemented | Switches + GameState systems |
| 17.P1 | First mission: clear and completable | Implemented | First Shift completable via harness path |
| 17.P1 | Save/load: relevant state persists | Partial | Row 14.7 (mission step lost) |
| 17.P1 | EVA: tether + exterior movement | Implemented | Tether + EVA controller + O2 |
| 17.P2 | Station: navigable, with activities | Partial | Exterior social deck navigable; no walkable interior; board + NPC activities exist |
| 17.P2 | NPCs: routines + conversations | Implemented | Schedules + dialogue |
| 17.P2 | Mission board: jobs accepted and completed | Implemented | Board + MissionManager accept/complete |
| 17.P2 | Dynamic events: contextual, fair, cooldown-aware | Partial | Cooldowns + context + no-stack; no tutorial/accessibility guards; effects flags-only |
| 17.P2 | Reputation: actions change readable standing | Partial | Standing changes and is shown; no gating effect (row 11.4) |
| 17.P2 | Docking: assisted + advanced modes | Implemented | Both modes in docking.gd |
| 17.P3 | Robotic arm: guided payload handling | Partial | Guided 3-joint arm, scripted + manual rotation. No inverse kinematics (header comment in `robotic_arm.gd` says so) |
| 17.P3 | Cabin customisation: organise supported items | Missing | Row 11.6 |
| 17.P3 | Photo album: capture and review | Partial | Capture + text log in tablet Photos tab; no reviewable images (photo_capture.gd writes no image file) |
| 17.P3 | Multiplayer | Excluded | Row 14.8 |
| 17.C1–C12 | Playtest checklist items 1–12 (move, rotate, push-off/stop, grab/rotate/release, throw/catch, secure, storage, switch, screen, explore, Earth, short activity) | Partial | 11 of 12 are harness-verifiable and pass or are implemented. Throw-and-catch has no harness check; hoop/short-activity completion is broken for hoops only |
| 17.C13 | Play 15 minutes without constant prompts | Not verified here | Human playtest only |

## Doc 18 — Risks and validation

| # | Requirement (§) | Status | Evidence / gap |
|---|---|---|---|
| 18.3.1 | Physics toy test: room, objects, handrails, window | Implemented | Runnable in the build; harness covers it |
| 18.3.2 | Interior life test: storage, laptop, food, camera, switches | Partial | Runnable except food/drink/exercise activities are missing |
| 18.3.3 | Mission test: recover a drifting camera | Implemented | `a_loose_end` |
| 18.3.4 | EVA test: inspect and repair a satellite | Implemented | `outside_inspection` + `replace_the_unit` |
| 18.3.5 | Open-world test: travel, meet NPC, accept side job | Implemented | Travel + station + board |
| 18.4 | Validation gates (do not expand past a weak core loop) | Implemented | Process rule; this audit is the gate evidence for this pass |

## Exclusions (recorded with reasons)

1. **Multiplayer** (Doc 14.8, Doc 17 P3): explicitly not MVP; needs two
   players and networking that cannot be verified on this VM.
2. **VR** (open question 9): an open question only, not a specified
   function; no VR target or hardware here.
3. **Inspection vehicle** (Doc 12.2): "possible later feature" in the
   doc itself.
4. **Future vehicles / fleet** (Doc 12.7): explicitly after the core
   shuttle is compelling.
5. **Expansion regions** (Doc 06.6): lunar orbit/surface and other
   spacecraft are post-launch ambitions in the doc.
6. **Docs 19–21**: research/market analysis, not features.

## After Phase 2

Filled 6 Dec 2026, after implementation and re-verification.

Counts: before Phase 2 — Implemented 52, Partial 44, Missing 27,
Excluded 6 (total 129). After Phase 2 — Implemented 104, Partial 17,
Missing 2, Excluded 6 (total 129). The 6 exclusions are unchanged
(see "Exclusions" above): multiplayer, VR, inspection vehicle, future
vehicles, expansion regions, Docs 19-21.

Corrections to the pre-Phase-2 audit found during implementation:

- Row 4.4 (and rows 5.3, 14.4, which repeated it): the
  `mission_critical` flag DOES exist in the `physics_object.gd`
  export, in `data/physics_objects.json`, and the spawner applies it.
  The pre-Phase-2 audit understated this; the three rows are corrected
  in place above. The remaining gap there is only the recovery-policy
  wording, which is not surfaced in UI.
- Completion paths: the pre-Phase-2 audit overstated how many
  objectives were completable. `deliver`, generic `inspect`, `repair`,
  `use`, and `custom` objectives had NO completion path except the
  specific ones listed (talk, grab/secure, reach, dock, photo,
  `use_tablet`, `check_board`, `inspect_unit`), so side jobs
  `repair_small`, `inspection`, `science_experiment`,
  `station_errand`, `cargo_delivery`, `payload_delivery`,
  `lost_cargo`, and `tool_recovery` were uncompletable as written, as
  were `prep_suit`/`exit_airlock`, `inspect_hull`/`inspect_satellite`,
  and `calibrate`. Phase 2 added a generic target-interact handler
  plus the missing world nodes (station panel, fittings, checklist,
  science kit, payload/cargo cases, lost cargo/tool, salvage,
  stranded pod, calibration target), so these objectives now complete.
  Hoop scoring and derelict log reading were also broken and are now
  implemented. This is verified by harness checks `hoop_scoring` and
  `derelict_log_reading`.

Files changed in Phase 2 (Batches A-G; save format version stays 1,
backward compatible):

- `scripts/core/game_state.gd`: signals, messages, buffs, new settings
  vars, `has_upgrade`/`set_upgrade`/`purchase_upgrade`,
  `add_message`, `get_trust`/`add_trust`, `add_buff`/`has_buff`.
- `scripts/missions/mission_manager.gd`: skill awards on completion,
  `get_available_missions`, `get_save_data`/`apply_save_data`,
  `get_mission_elapsed_s`, upgrade/cargo/damage reward effects.
- `scripts/core/save_system.gd`: `scan_scene_states`,
  `deserialise_transform`.
- `scripts/main.gd`: mission resume without reset, saved object-state
  restore, photo framing gate, tool-kit effect, cabin activities and
  customisation, generic target-interact handler, log reading, hoop
  scoring, deliver objectives, airlock objective completion, NPC
  reactivity hooks, restricted-zone check, docking HUD separation,
  travel fuel, refuel, cargo prep, maintenance hook, external cameras,
  station transit sequence, station port helpers, arm scene wiring.
- `scripts/physics/grab_system.gd`: storage capacity cap.
- `scripts/physics/physics_object.gd`: fragile impact damage.
- `scripts/physics/tether.gd`: unchanged (already implemented).
- `scripts/docking/docking.gd`: flight-ops skill damping effect.
- `scripts/eva/eva_controller.gd`: tether/O2 getters with upgrade and
  buff effects, `get_replace_range` with engineering skill effect.
- `scripts/player/player_controller.gd`: seated mode, stabilisation,
  rotation speed, buff thrust effect, custom binding restore.
- `scripts/core/input_setup.gd`: `cycle_camera` action,
  `rebind_action`, `apply_custom_bindings`, `get_bound_key`.
- `scripts/ui/mission_board.gd`: upgrade purchase UI, gated mission
  list, station directory section.
- `scripts/ui/tablet.gd`: accessibility settings rows, working remap
  UI, photo thumbnails, messages in the Crew tab.
- `scripts/ui/tablet_map.gd`: nav-display route highlighting,
  waypoint diamonds, distance labels.
- `scripts/ui/hud.gd`: high-contrast prompts, `[!]` warning marker,
  docking readout, comms-clear text.
- `scripts/ui/photo_capture.gd`: PNG file saving with headless guard.
- `scripts/npcs/npc.gd`: `react_to`, `get_display_name`, nameplate
  distance hiding (Phase 1).
- `scripts/missions/event_director.gd`: world effects, director
  guards, comms-upgrade skip.
- `scripts/world/world_manager.gd`: distance-driven simulation tiers.
- `scripts/world/robotic_arm.gd`: CCD inverse kinematics `aim_at`.
- `scripts/core/audio_manager.gd`: breath and music loops, exterior
  ambience rule, velcro SFX, `set_music_enabled`.
- `scripts/shuttle/screen_display.gd`: centred, smaller text (Phase 1).
- Scenes: `scenes/shuttle_interior.tscn` (activity areas, exercise
  bike, photo frames, patch label, extra storage rack),
  `scenes/world/station.tscn` (interior enclosure, station panel,
  fittings, checklist, science kit, fuel pump, restricted zone,
  light strips, beacon, social deck — Phases 1 and 2),
  `scenes/world/cargo_vehicle.tscn` (payload/cargo cases),
  `scenes/world/debris_field.tscn` (lost cargo/tool, salvage,
  stranded pod), `scenes/world/satellite_worksite.tscn`
  (calibration target), `scenes/world/derelict_asset.tscn` (log
  targets and text), `scenes/robotic_arm.tscn` (arm camera).
- Data: `data/missions.json` (4 new missions, 21 total),
  `data/activities.json` (new), `data/station_directory.json` (new),
  `data/controls.json` (`cycle_camera` action).
- Tools: `tools/generate_audio.py` (velcro, breath_loop, music_loop);
  regenerated `assets/audio/` (15 WAVs).
- Tests: `tests/harness.gd` extended from 31 to 60 checks (one
  duplicated screens check removed during the run; see README).
- Docs: `README.md`, `CONTRACTS.md`, this audit.

Re-verification (6 Dec 2026, same commands as Phase 1): harness
60 passed, 0 failed; `godot --headless --import` exit 0, no script
errors; 4 screenshots re-rendered under Xvfb/OpenGL3 into
`../verification/`; Linux export re-attempted and built (73,519,416
byte binary + 1,933,020 byte pck), smoke-launched under Xvfb without
crashing, not played through. macOS/Windows presets untested.

Rows still Partial after Phase 2 (17):

1. Heavy objects: no two-hand or brace requirement (Doc 04.4).
2. Object tethering: state only, no attach UI (Doc 04.5).
3. Storage: no door animation (Doc 05).
4. Suit accents: setting + subtitle only, no suit prop to tint (Doc 11.6).
5. Station interior: enclosed deck + scripted hatch transit, no
   modelled tunnel walk (Doc 06).
6. Hoops: scoring implemented; throw-and-catch has no dedicated
   harness check (Doc 08).
7. Event guard "no critical event during animations": no scripted
   animations exist, so the guard is N/A (Doc 10).
8. Cabin layout: 3 presets move the table and stools only (Doc 11.6).
9. Enter/exit other vehicles: shuttle/station transit only; the
   cargo vehicle is not enterable (Doc 12.6).
10. Travel constraints: fuel implemented; comms-range, safety and
    time windows not implemented (Doc 12.7).
11. Rotation/acceleration adjustment: sensitivity + rotation-speed
    sliders only, no separate acceleration curve editor (Doc 13.3).
12. Simulation tiers: distance-driven near/far only, no streaming
    or LOD (Doc 14).
13. Music: sparse loop, interior only, when enabled (Doc 15).
14. Performance: not profiled on this VM (Doc 14.7).
15. Doc 01.8 success criteria: human judgement only, NOT VERIFIED HERE.
16. Playtest checklist item 13 (15 minutes without constant prompts):
    human playtest only, NOT VERIFIED HERE.
17. Photo file saving: code is real, but headless runs save no file;
    whether PNGs appear on a real run is NOT VERIFIED HERE (Mac only).

Rows still Missing after Phase 2 (2):

1. Telemetry/statistics collection (Doc 14): not implemented; no
   tracking by design.
2. Remapping of mouse buttons and touch gestures (Doc 13.3): the
   remap UI covers keyboard keys only; mouse bindings are preserved
   and touch gestures are fixed.

Nothing in this audit claims the game is complete or realistic; only
Vatsal can judge that, on his Mac with a real GPU.

## After Animations (Phase 3, 6 Dec 2026)

Crew visibility and animation were Missing/Partial in the rows above
and are now implemented; the original 129 rows and their history are
not rewritten. New rows added here (3), all Implemented:

| # | Requirement | Status | Evidence / gap |
|---|---|---|---|
| A.1 | Articulated, visible, distinguishable crew (Doc 07, Doc 15.1 suit design) | Implemented | `scenes/npc/suit_rig.tscn` + `scripts/npcs/suit_rig.gd`: helmet/visor/head, torso/chest pack/backpack, shoulder/elbow and hip/knee pivots, gloves, boots; accent colour + role patch from `data/npcs.json` (6 distinct accents). Harness: `npc_animation_players`, `suit_accents_distinct`. |
| A.2 | Readable crew animation: idle, travel, talk, react, greet (Doc 15.6) | Implemented | Saved library `assets/animations/astronaut_library.res` (built by `tools/generate_animations.gd`): idle_float, glide, talk, react, wave, driven by AnimationPlayer on the rig pivots; state machine in `scripts/npcs/npc.gd` (glide while moving between 2 markers per crew member, talk + face player while dialogue is open, react on mishandling/restricted, wave on first greeting). Harness: `npc_animations_exist`, `npc_limb_animates`, `npc_glide_while_moving`, `npc_talk_animation`, `npc_react_animation`. No walk cycle (zero-G glide), no facial animation; motion-capture/hand-keyed character animation does not exist. |
| A.3 | Player-visible suit: first-person arms/legs and an EVA figure (Doc 05.2, Doc 15.1) | Implemented | `scenes/player.tscn` ViewArms (`scripts/player/player_suit.gd`, reach on grab, camera layer 2) and Legs (`scripts/player/player_legs.gd`, boots visible looking down); `ExternalSuit` rig on layer 3 in `scripts/main.gd`, shown in external cameras; `EVAWorker` rig at the satellite worksite (not an NPC, no dialogue/mission). Harness: `player_arms_visible`, `player_legs_visible`, `eva_external_suit`, `eva_worker_present`. Screenshots `05_crew_social_deck.png` (framing imperfect: light strip crosses the frame, one crew back fills part of it) and `06_eva_suit.png`. |

Rows changed by this phase:

- Row 4 in "Rows still Partial after Phase 2" (suit accents, Doc 11.6):
  now Implemented for visibility: the accent tints the chest pack,
  stripe and forearm accents on crew suits, player arms and the
  external suit, applied from the suit-accent setting in
  `scripts/main.gd` (`_suit_accent_color`, `_apply_customisation`).
  The accent setting itself is unchanged.
- Row 7 in "Rows still Partial after Phase 2" (event guard, Doc 10):
  still Partial/N/A for cutscenes: crew clips exist, but there are
  still no scripted cutscene animations for the guard to hook.
- Row 7.3 (schedules, Doc 07): movement between deck areas now
  happens (glide between two markers per crew member, inside the
  social deck only); still Partial for movement between station
  areas/modules, which do not exist as walkable spaces.

Updated counts: total 132 rows — Implemented 108, Partial 16,
Missing 2, Excluded 6. Arithmetic: start 104/17/2/6 (129); the suit
accent row moves Partial to Implemented (+1 Implemented, -1
Partial); the 3 new rows A.1-A.3 are Implemented (+3). Row 15.6
stays Partial overall (no cinematic moments).

Re-verification (6 Dec 2026): harness 72 passed, 0 failed (11 new
checks); headless import exit 0, 0 script/parse errors; 6
screenshots re-rendered under Xvfb/OpenGL3; Linux export rebuilt
(73,519,416 byte binary + 1,984,388 byte pck), smoke-launched 25
seconds without crashing, not played through. macOS/Windows presets
untested. ObjectDB leak count at harness exit: 8, unchanged from
Phase 2.

## After Mocap (Phase 4, 7 Dec 2026)

Four crew clips are now baked from real Bandai Namco Research BVH
motion capture (CC BY-NC 4.0, attribution + Kobayashi et al. 2023
citation in `tools/mocap_sources/MANIFEST.md` and README). The
original 132 rows and their history are not rewritten. New rows added
here (4), all Implemented:

| # | Requirement | Status | Evidence / gap |
|---|---|---|---|
| M.1 | Mocap-baked crew motion: wave, glide, talk, react (Doc 15.6) | Implemented | `tools/bake_mocap.py` (stdlib BVH parser, global-orientation bake, axis conversion documented) + `tools/mocap_sources/mocap_poses.json` merged by `tools/generate_animations.gd` into `assets/animations/astronaut_library.res` (wave 4.00 s, talk 3.50 s, react 1.00 s, glide 6.47 s; dense quaternion tracks). Harness: `mocap_clips_present`, `mocap_dense_tracks`, `mocap_finite_varying`, `mocap_loop_closure`. No skeleton retargeting used. |
| M.2 | Mocap reach/inspect motion on the EVA worker | Implemented | `reach_inspect` (2.83 s, from `guide`) in the same library; `EVAWorker` in `scripts/main.gd` starts with `reach_inspect`, rig falls back to `idle_float` if the clip is absent. Harness: `mocap_reach_inspect_worker`. Screenshot `06_eva_suit.png`. |
| M.3 | Zero-G adaptation of mocap: no ground walking | Implemented | Root translation stripped (Hips position fixed), leg motion damped to 20%, pelvis to 50% in `bake_mocap.py`. Harness: `mocap_hips_stripped`. |
| M.4 | Mocap attribution and licence recorded with the build | Implemented | `tools/mocap_sources/MANIFEST.md` (repo URL, CC BY-NC 4.0, citation, modification note, clip list) + README "Motion capture" section. Unmodified BVH files kept in `tools/mocap_sources/`. |

Rows changed by this phase:

- Row A.2 (readable crew animation): glide/talk/react/wave are now
  mocap-baked; `idle_float` REMAINS procedural (no idle clip exists in
  either Bandai dataset) and is verified as such by harness check
  `mocap_idle_procedural`. Row 15.6 stays Partial overall (no
  cinematic moments).

Updated counts: total 136 rows — Implemented 112, Partial 16,
Missing 2, Excluded 6. Arithmetic: start 108/16/2/6 (132); the 4 new
rows M.1-M.4 are Implemented (+4).

Re-verification (7 Dec 2026): harness 79 passed, 0 failed (7 new
mocap checks); headless import exit 0, 0 script/parse errors; 7
screenshots re-rendered under Xvfb/OpenGL3 including new
`07_mocap_midpose.png` (baked wave frozen mid-gesture; pose verified
in-engine, geometry still primitive/toy-like); Linux export rebuilt
(73,519,416 byte binary + 2,386,512 byte pck), smoke-launched 20
seconds under Xvfb without crashing (audio warnings only), not played
through. macOS/Windows presets untested.
ObjectDB leak count at harness exit: 8, unchanged.

## After Council Cycle 1 (Fix A: systems and story), 7 Dec 2026

Council review (COUNCIL_REVIEW.md, council/judge1/2/5-findings.md)
against Docs 07, 09, 10, 11, 12. Fix A owned `scripts/main.gd`,
`scripts/missions/mission_manager.gd`, `scripts/missions/event_director.gd`,
`scripts/core/game_state.gd`, `scripts/core/save_system.gd`,
`scripts/eva/eva_controller.gd`, `scripts/world/docking.gd`,
`scripts/world/robotic_arm.gd`, `scripts/world/world_manager.gd`
(rail-drift fix only), `scripts/npcs/npc.gd` (dialogue/trust/reaction),
`scripts/physics/physics_object.gd` (fragile connect only),
`scripts/physics/grab_system.gd` (held-state interaction only), all
`data/*.json`, `scripts/ui/pause_menu.gd` (Load restore only), and in
`scripts/ui/mission_board.gd` only the Close softlock and
availability/completed logic. Board/tablet display, scene colliders,
and the title screen belong to other fix agents and are NOT claimed
here. No new story threads, locations, or missions were invented. Row
statuses below are NOT re-scored row by row; this section records the
finding-level changes with file evidence. Row count unchanged: 136.

Changes by finding (evidence is the file plus function/data entry):

- S1/T1/G4 Mission Control radio: real radio-talk path through the
  flight-deck comms console (`main.gd` `_handle_comms_console`,
  `_radio_talk_mission_control`, public hook `radio_talk_mission_control`
  for the tablet button, which Fix B owns) completes `talk_control` and
  plays the Mission Control `discovery` line from `data/npcs.json`.
  Talking to crew never advances it (`_complete_talk_objective` /
  `_on_npc_talked` only complete talk/deliver objectives).
- S2/G2 unlock graph: the Doc 09 chain already lived in
  `rewards.unlocks` in `data/missions.json` (first_shift ->
  station_arrival; station_arrival -> payload_delivery + side jobs;
  payload_delivery -> outside_inspection; outside_inspection ->
  replace_the_unit; replace_the_unit -> orbital_photography;
  orbital_photography -> lost_cargo; lost_cargo -> unusual_signal +
  rescue_recovery). Verified end to end by harness check
  `cycle1_unlock_chain` and the playthrough driver. Reputation gate:
  `salvage_run` requires station standing 10
  (`min_reputation` in data); `get_available_missions` enforces it and
  `get_locked_missions` reports the reason (display is Fix B's).
- S3 follow-ups: `main.gd` `_on_mission_completed` shows every
  mission's `follow_up` as a subtitle spoken by the giver /
  `follow_up_speaker` and stores it as a persistent `GameState`
  message (tablet Crew tab renders messages; display is Fix B's).
- S4 chapters: `data/missions.json` top-level `chapters` (Doc 09
  titles verbatim); `mission_manager.gd` `_load_chapter_titles`,
  `get_chapter_title`, `get_mission_chapter_title`; banner subtitle on
  the first start of a mission from a new chapter
  (`main.gd` `_on_mission_started`, `_announced_chapters`).
- S5 signal beginning: Lost Cargo completion shows the follow-up plus
  Haddad's discovery line plus a Mission Control radio message
  (`_on_mission_completed`); `unusual_signal` becomes available via
  the unlock graph. Harness: `cycle1_signal_beginning`.
- S6 discovery gating: `npc.gd` `_discovery_gate_ok`,
  `consume_discovery_line` (once, gated, no raw `[id]` suffix);
  `main.gd` `_on_discovery_added` sets per-NPC pending flags,
  delivered on next talk or deck return (`_deliver_pending_discovery`).
  Harness: `cycle1_discovery_gated`, `cycle1_discovery_after_report`.
- S7 decision: implemented, not rewritten away. `unusual_signal`
  gained `decision_options` / `decision_followups` in
  `data/missions.json`; Okafor's report step shows the 3-choice
  dialogue (`main.gd` `_is_signal_decision_pending`,
  `_apply_signal_decision`); flags `signal_decision`,
  `signal_reported`, `signal_reported_to_station`,
  `signal_logged_quietly` are stored; the objective cannot complete
  before a choice. Harness: `cycle1_signal_decision`.
- S8 Replace the Unit: briefing rewritten in data to state EVA +
  replace, and the Park return step is directed to Meridian Station /
  Park on the social deck (`confirm_unit` text). No arm/repair
  completion path is claimed for the module itself.
- S9 Chapter 4 complication: genuine mid-mission beats in
  `main.gd` `_trigger_chapter4_complication` (called from
  `_on_objective_changed`): Lost Cargo `find_cargo` fires a debris
  warning plus a conflicting-priority Haddad message; Rescue Recovery
  `stabilise_pod` fires a pod power-failure warning/message plus one
  visible drift of the loose pod. Harness:
  `cycle1_chapter4_complication`.
- S11 equipment: granted, not silently required.
  `mission_manager.gd` `start_mission` sets `has_equipment_<id>`
  flags; `get_required_equipment` / `get_mission_equipment_status`
  expose them; `main.gd` announces issued equipment on mission start.
  Harness: `cycle1_equipment_grant`.
- S12/G11 optionals: `advance_objective` skips optional objectives
  and records the skip flag; `complete_optional_objective` awards the
  `bonus_credits` (10) for `check_camera` (A Loose End) and
  `find_checklist` (Station Errand). Harness:
  `cycle1_optional_bonus_skip`.
- S13 trust: thresholds unchanged (high/late-game by design).
  `npc.gd` `trust_effects` reads live trust; Reyes access threshold
  clears the restricted zone without warning/trust loss
  (`main.gd` `_check_restricted_zone`); Park equipment threshold
  grants the one-press module replace (`_park_equipment_granted`).
  Giver completion trust is +3. Harness: `cycle1_trust_effects`.
- S14 completion reactions: routed to the mission giver
  (`_on_mission_completed`; giver `completion` line via
  `consume_completion_line`, radio-only Mission Control included via
  data lookup); nearest NPC only as fallback. Deliver-to-person
  objectives show the recipient's completion line.
- S15 auto-start: no silent start. First Shift completion sets a
  pending offer announced with briefing + Accept/Decline
  (`_announce_pending_mission`); `start_mission` refuses to overwrite
  a different active mission without `allow_overwrite=true`; after A
  Loose End there is no unexplained nav target (subtitle + board
  pointer instead). Harness: `cycle1_overwrite_guard`.
- S16/G19 sunrise: a real visible window, not a rename. 180 s cycle,
  first 45 s is the sunrise pass (`main.gd` `_update_sunrise`,
  `is_sunrise_window`, `sunrise_time_remaining_s`,
  `set_sunrise_window` test hook); HUD comms line shows SUNRISE PASS;
  `photo_earth_sunrise` completes only inside the window with framing.
  Harness: `cycle1_sunrise_gate`.
- S18 wording slips (a)-(e): fixed in `data/missions.json`
  (payload briefing names the Kestrel Hauler vs the KESTREL-2
  satellite; salvage briefing states the 10+ standing gate;
  first_shift briefing says to check the mission tablet; station
  errand briefing says the case is handed over by Chen and drops the
  check-in promise) and in code (comms console says "Mission Control",
  `main.gd` `_handle_comms_console`). Harness:
  `cycle1_briefing_wording`.
- S19: rescue occupant named "Pilot Mara Iversen" in the
  `rescue_recovery` follow-up; derelict named "the derelict survey
  vessel Meridian Star" in the `unusual_signal` briefing plus a
  vessel-name subtitle on first log read (`_read_log`);
  already-read logs count via pre-read flags
  (`_apply_preread_logs`); `GameState.record_discovery` /
  `get_discoveries` feed the Discoveries view (display is Fix B's).
  Harness: `cycle1_discoveries_hook`.
- S20 NPC jobs: job choice shows an acknowledgement and opens the
  board filtered to that NPC's `offers` from `data/npcs.json`
  (`mission_manager.gd` `get_npc_jobs`, `board_filter_npc` flag;
  board filter logic in `mission_board.gd` `_load_missions`). Chen
  with no available errand does not open a jobs-promising board.
  Harness: `cycle1_npc_jobs`.
- S21 introduction/recording/campaign close: New Game shows the
  player-introduction subtitle + message (`_start_game`); the Reyes
  "good work on the last run" recording is skipped until a mission
  completes (`_do_cabin_activity`, gated on
  `any_mission_completed`); Unusual Signal completion sets
  `campaign_complete` with a campaign-close subtitle + message.
  Harness: `cycle1_recording_gated`,
  `cycle1_recording_after_mission`.
- G1 board Close: `main.gd` hooks the board `closed` signal
  (`_hook_board_closed`, `_on_board_closed`) and restores PLAYING,
  player active, HUD shown, mouse captured. Board `_on_close` itself
  unchanged (hide + emit). Harness: `cycle1_details_and_board_close`.
- G3 module: `_handle_module_interact` works through the ray path
  once Fix C's collider exists, plus a proximity fallback in
  `_handle_interact_press` when the module is the current objective
  and the player is within 4.5 m on EVA; `_inspected_kestrel` resets
  when Replace the Unit starts. Playthrough: inspect + replace
  completed through the handler path (EVA required, see below).
- G5 hatch back: `_return_from_station` via the hatch panel ray hit,
  proximity to the `HatchPanel` node, or no-aim-target near the deck
  entry; falls back to `SPAWN_POS` if the entry position was lost;
  `_on_station=false` before transit.
- G6 aim-respecting talk: `_find_npc_ancestor` no longer falls back
  to the nearest NPC; `_facing_npc` (facing dot > 0.5, within 2.5 m)
  runs only when the ray hits nothing, for both dispatch and the aim
  prompt (which names the NPC). Harness:
  `cycle1_aim_respecting_talk`.
- G7 holding: the early `is_holding()` return in
  `_handle_interact_press` is gone; T talks/transits/boards while
  holding; a held-object generic-interact path fixes the Lost Cargo
  grab-first trap; `grab_system.gd` refuses to store a
  mission-critical held object and refuses to store when the ray is
  on another interactable. Harness: `cycle1_holding_and_events`.
- G8 docking: assisted capture cone relaxed to dot 0.80 in
  `docking.gd` `check_capture` (advanced keeps 0.95); approach
  capture via `capture_now` when facing the port inside the cone,
  close and slow; the HUD docking readout carries an alignment
  indicator ("ALIGNED — capture ready" / "Align: face the port").
  Harness: `cycle1_docking_cone`.
- G9 reach/latch: `_reach_position` resolves live location nodes
  (T13 complement); location reach radius is 20 m around the live
  centre; a capture that is not the current dock objective latches
  (`_docked_latched`, consumed when the objective becomes current;
  cleared beyond 10 m). Harness: `cycle1_dock_latch`.
- G10/T19 fuel: charge only for travel undertaken. `_set_nav_target`
  validates the destination first (unknown rejected, no charge),
  shows the cost (travel picker lists every route cost; subtitle on
  set says "charged on arrival"), stores it pending
  (`nav_cost_pending`); `_on_docked` charges exactly once at the nav
  target; re-setting replaces the pending cost. Refuel works at the
  pump while docked AND through the comms console while docked at
  the station (the exterior pump cannot be aimed at from inside).
  The old harness fuel assertions (immediate charge on set) were
  UPDATED to the new rule under the same check names
  (`fuel_travel_cost`, `fuel_block_and_refuel`); this is a
  behaviour-change update, not a weakening. Harness: both pass.
- G13 robotic arm: activation via T near the arm base (no collider
  to aim at, no new keybind: `input_setup.gd` is not owned by Fix A);
  while active the player is braced, the arm auto-aims at the nearest
  loose payload, T grabs/releases, T again parks it
  (`main.gd` `_toggle_robotic_arm`, `_handle_arm_interact`,
  `_arm_nearest_payload`; `robotic_arm.gd` `grab_payload` refuses
  unless the arm is active). Playthrough: arm grab completed through
  the handler. Arm module-replace is NOT claimed.
- G14 events: every one of the 9 events now has a world effect in
  `event_director.gd` `_apply_world_effect` (debris_warning: red
  marker; unusual_object: cyan marker + discovery; failed_module:
  Mission Control radio message; npc_favour: named NPC message +
  flag; others unchanged in substance, all with markers/state).
  `main.gd` `_on_event_triggered` shows the description (not the raw
  id) with `alarm_soft` / `radio_blip` cues. Harness:
  `cycle1_event_marker`.
- G15 completed missions: excluded from `get_available_missions`;
  `start_mission` refuses completed non-repeatable missions; the
  board shows Completed + disabled Accept
  (`mission_board.gd` `_add_mission_row`, `_on_accept` refuses to
  close/emit on a refused start) and no longer falls back to the
  full data file (which re-offered completed/locked missions).
  Repeatable side jobs (`repeatable: true` in data) stay
  re-acceptable: a fresh start clears the completed flag so the run
  pays normally, while `complete_mission`'s double-pay guard still
  protects a single run. Harness: `cycle1_no_reaccept`.
- G18 advanced docking: reachable by owning the new
  `advanced_docking` upgrade (100 credits, requires
  `station_arrival`; 9th upgrade in `data/upgrades.json` — Doc 11
  lists 8, this is a deliberate addition) or the
  `docking_advanced` flag; `main.gd` `is_docking_advanced` drives
  assisted damping off. Assisted is the default. Harness:
  `cycle1_advanced_docking`.
- G21 onboarding: First Shift extended in data with 5 tutorial
  objectives (suit prep, EVA exit, EVA return, nav use, docking
  alignment) + rewritten briefing; code hooks complete them through
  the airlock handler, `_set_nav_target`, and `_update_docking`.
  Playthrough: all 5 completed through handlers.
- T3 events skip held/secured/stored objects
  (`event_director.gd` `_object_state`, `_unsecure_one_object`,
  `_drift_object_near_player`). Harness:
  `cycle1_holding_and_events`.
- T4 parcels: deliver-to-person requires the parcel held or carried
  (`carrying_<parcel>` flag set on grab, cleared on deliver/store);
  `parcel_id` / `parcel_ids` live on the deliver OBJECTIVES in data
  (not the mission); place delivery to the social area requires
  Chen's handover flag or a held object. Empty-handed delivery is
  refused with a subtitle naming the missing parcel. Harness:
  `cycle1_parcel_required`.
- T5 quit-mid-travel: route persisted in GameState flags
  (`travelling`, `nav_target_id`, `nav_cost_pending`);
  `_restore_route_from_flags` restores it on Continue, or clears a
  travelling flag with no route. Harness: `cycle1_route_restore`;
  playthrough: quit-mid-travel round trip verified.
- T6 pause Load: `main.gd` `restore_from_save` performs the full
  Continue-style restore; `pause_menu.gd` `_on_load` calls it via
  the scene root with an honest fallback message (never "Loaded."
  for a partial restore). Harness: `cycle1_pause_load_restore`.
- T7 save compatibility (documented policy): version 1 loads;
  missing/version-0 saves migrate through `from_dict`, which
  overwrites a field ONLY if the save contains it (a minimal v1
  save never grants 150 credits — `game_state.gd` `from_dict`
  preserves absent keys, including `credits`); version >1 or <0 is
  rejected, backed up, GameState untouched (`save_system.gd`
  `load_game`). Harness: `cycle1_save_versions`.
- T8 session reset: `main.gd` `_reset_session_state` resets every
  session-only var (including `_on_station`, `_pre_transit_pos`,
  `_nav_target`, `_route_cost`, `_pending_mission`, `_event_timer`,
  `_camera_index`, `_inspected_kestrel`, `_docked`, dock latch,
  sunrise/arm state, `_announced_chapters`); called at the start of
  both `_start_game` branches and in `_quit_to_title`. Harness:
  `cycle1_session_reset`.
- T9 current-only completion: `complete_objective` completes only
  the current objective (out-of-order calls warn and are ignored);
  EVA call sites (`_complete_objective_for`, `replace_module`)
  guarded the same way. Harness: `cycle1_current_only`.
- T10 save on quit: `_quit_to_title` saves first (if a game was
  started); autosave on mission completion. KNOWN REMAINING GAP:
  quitting the application from the title screen itself
  (`title_screen.gd`, not owned by Fix A) still does not save.
- T11 O2-at-zero: persistent O2-EMPTY HUD warning re-asserted every
  frame while EVA O2 is 0 (`_update_hud_frame`, live tether length
  via `get_tether_length`); `tether_taut` flag clears on return to
  range (EVA controller) and the taut warning re-arms in
  `_update_eva_frame`. A Cycle 1 regression found during playthrough
  verification and fixed in this cycle: `_update_eva_frame` read
  `_eva.get("tether_taut")`, but `tether_taut` is the controller's
  SIGNAL name, not a property, which errored every frame while EVA
  was active; it now reads the GameState `tether_taut` flag the
  controller sets. No hard fail on O2 depletion by design; the
  fail-forward flow is T17.
- T12 fragile: `body_entered` connected in `physics_object.gd`
  `_ready()` for fragile objects, not only on first state change.
  Threshold tuning NOT changed (ownership limited to the connect):
  a standing medium throw (3.5) still cannot reach the 4.0 damage
  threshold; motion is required to damage. Harness:
  `cycle1_fragile_connected`.
- T13 rail drift: `meridian_station` excluded from far-field rail
  drift (`world_manager.gd`); deck/dock/transit targets compute from
  the live station node (`main.gd` `_station_live_position`,
  `_station_deck_position`, `_reach_position`). Harness:
  `cycle1_station_anchored`.
- T17 fail/restart: O2 depletion fails an EVA mission
  (`fail_mission("o2_empty")`, mission kept for recovery);
  `main.gd` listens to `mission_failed`, and returning inside
  through the airlock calls `restart_at_checkpoint` with a subtitle.
  No pause-menu restart button (pause menu ownership is Load-only
  and the scene belongs to Fix C); recovery restart is automatic on
  return inside. Harness: `cycle1_o2_fail_restart`.
- T20 mishandling: `_on_object_released` applies -1 trust to the
  nearest NPC on every fast release near crew, regardless of the
  NPC reaction line's 10 s rate limit. Harness:
  `cycle1_mishandling_trust`.

Deliberate non-changes / limits (not claimed fixed):

- Tablet radio button, locked-mission board display, tablet
  Discoveries/briefing/equipment display: Fix B owns the display;
  Fix A supplied the code/data hooks listed above.
- G3/G5 scene colliders: Fix C owns the scenes; Fix A supplied ray
  logic plus proximity fallbacks, verified through the handler path
  on a scratch copy.
- Title-screen quit save (T10 remainder), pause-menu restart button
  (T17 remainder), T12 threshold tuning: outside Fix A ownership, as
  noted above.
- S17 schedules, G16 docking damping feel, G17 same-node
  double-press, G20 tablet display, T2 export audio, T14 HUD suit
  readout (beyond the one live-tether-length line), T15/T16/T18/T21:
  not assigned to Fix A; untouched.
- HUD text overlap (objective / comms / docking lines) visible in
  the Cycle 1 screenshots is a display-layout matter for Fix B; no
  HUD layout was changed by Fix A except the mission-title prefix
  on the objective line and the SUNRISE PASS comms text.

Re-verification (7 Dec 2026): headless import exit 0, 0 script/parse
errors; harness 115 passed, 0 failed (36 new Cycle 1 checks; the
fuel checks were updated to the charge-on-arrival rule under the
same names, and three mission-switching harness calls gained
`allow_overwrite=true`). ObjectDB leak count at harness exit: 15
(was 8; the new checks create event markers and probe nodes — markers
expire through the director's `_process` and are not game leaks).
Playthrough on a scratch copy under Xvfb (driver script, not shipped;
original project untouched by play): all 21 missions accepted through
the board UI path in Doc 09 order and completed, 0 handler fallbacks
on the final run; save/Continue round trip, quit-mid-travel route
restore, and pause Load restore all verified in-run; EVA + docking +
arm paths exercised through handlers. Screenshots in
`council/fixA/` (flight deck, board with Completed marking, station
deck, EVA, module replaced, sunrise photo, arm, free roam). The
driver teleports the player between objectives (it does not fly the
400 m legs in real time); flying, docking feel, and the module
collider in a real player's hands remain for human verification.

## After Council Cycle 2 (Fix B: UI/UX and accessibility display), 7 Dec 2026

Council review (COUNCIL_REVIEW.md, council/judge4-findings.md U1-U30,
council/judge5-findings.md T2/T10/T14/T15/T17, council/judge1-findings.md
S4/S10/S17/S18/S19/S20/S1, council/judge2-findings.md G16/G17/G20,
council/judge3-findings.md V22/V26) against Doc 13. Fix B owned
`scripts/ui/*.gd`, `scripts/core/audio_manager.gd` (T2 only),
`scripts/core/input_setup.gd` (remap fix only), `scripts/main.gd`
DISPLAY PARTS ONLY, `scripts/world/docking.gd` DAMPING ONLY,
`data/npcs.json` schedule place strings only, and
`scripts/shuttle/screen_display.gd`. No `.tscn` scene, shader,
texture, mission, save, EVA, NPC, or physics file was edited; layout
and scene defects were fixed in code at runtime. Fix A hooks were
used, not rewired. No new story threads, locations, or missions were
invented. Row statuses below are NOT re-scored row by row; this
section records the finding-level changes with file evidence. Row
count unchanged: 136.

Changes by finding (evidence is the file plus function/data entry):

- U1 settings overflow: tablet SettingsBox wrapped in a code-created
  ScrollContainer (horizontal scroll disabled, panel capped to
  viewport minus 24 px) in `tablet.gd`; every row reachable at
  1280x720, verified by wheel-scroll drive screenshots top and
  bottom. Harness: no new check (layout is drive-verified).
- U2 HUD anchor: `hud.gd` `_ready` enforces BottomLeft anchors and
  offsets (x=16) in code; drive screenshot measures its global rect
  at (16, 656) at 1280x720, visible while drifting. Harness:
  `cycle2_hud_bottom_left`.
- U3 travel picker: the 3-choice cap is gone — `dialogue_box.gd`
  shows every choice, and `show_dialogue` grows the panel upward to
  fit them (`_fit_panel_height`, capped on screen), so all 6
  destinations are visible and clickable at 720p (drive screenshot
  17b). Harness: `cycle2_dialogue_all_choices`.
- U4 title Settings standalone: `title_screen.gd` builds its own
  settings overlay in code; it neither resets nor starts a game.
  Settings load from the save file's 11 settings keys only (never
  fuel/key bindings) and persist by merging only those keys back
  into the existing save JSON, never via `SaveSystem.save_game()`.
  Verified by an isolated probe (PASS: load applies, merge keeps
  fuel 33.0 / key bindings / credits 250, no file created when no
  save exists). Harness: no new check (probe-verified).
- U5/U30 How to Play: ScrollContainer plus pinned Close, panel
  capped to viewport minus 32 px, text rebuilt from LIVE bindings
  on every open in plain player language (no module jargon), Tab
  described as open/close. Drive screenshot 02. Harness: no new
  check (drive-verified).
- U6/V26 prompts: `main.gd` `_aim_prompt` rewritten from bound
  keys, mirroring the interact handler's dispatch including the
  `_find_actionable` switch fallback; new branches name the target
  (grabbable object, held object near a secure mount, switches by
  system, travel console, comms console, fuel pump, hatch return,
  robotic-arm base, NPC by name). Harness: no new check
  (drive/code-verified).
- U7 pause Settings: tablet `process_mode = ALWAYS` in `tablet.gd`;
  pause Settings opens the tablet over the paused tree and closing
  it returns to the pause menu (mode PAUSED, tree stays paused) via
  `main.gd` `_on_tablet_closed`. Drive steps 46/48.
- U8 touch controls: `touch_controls.gd` `_make_stick_visible`
  corrects the stick area anchors in code (the scene anchors it
  bottom-right with +24 px, measured off screen at x=1304) to
  bottom-left above the HUD readout, with a ringed base, rounded
  knob, and drag hint; mouse drag drives the stick too, and
  `refresh_visibility` re-checks the toggle. Drive: stick vector
  (0, -0.675) after a real mouse drag, released back to zero.
- U9 prompts from bindings: all prompts and objective hints use
  `InputSetupScript.get_bound_key()` / `get_bound_keys()`
  (`main.gd` `_bound_key`, `_objective_key_hint`); correct after
  remap (drive: Interact remapped to Y, prompts follow).
- U10 warning marker: `hud.gd` `show_warning` always prefixes
  `[!] WARNING:`. Harness: `cycle2_warning_marker_always`.
- U11 comms/nav labels: separate Fuel and Nav labels in the HUD
  TopRight (`hud.gd` `set_fuel`/`set_nav`); comms text is plain
  status with the prefix added once; nav shows display names and
  distance only while a route is set. Drive screenshots 05/15d.
- U12 board badges: `mission_board.gd` rows show chapter label,
  title plus [ACTIVE]/[COMPLETED]/[LOCKED] badge, giver display
  name, briefing, equipment display names with granted status,
  objective counts, rewards; Accept disabled for active/completed
  non-repeatable missions; locked missions listed greyed with
  their Fix A reason. Harness: `cycle2_board_locked`.
- U13 First Shift: objective text names the bound key per step;
  `main.gd` `_check_objectives` gates `stop_drift` on prior drift
  and `handrail_traverse` on handrail contact plus the middeck
  reach; tablet Objectives adds the second-stage briefing
  (travel/docking/EVA/photos with live keys). Harness:
  `cycle2_first_shift_gates`.
- U14/S10/G20 tablet Objectives: title, chapter title, briefing,
  full objective list with done/current/optional/skipped markers,
  equipment with issued status, rewards, follow-up. Harness:
  `cycle2_tablet_objectives_full`.
- U15/U22 Crew tab: human locations, live trust and schedule
  place/state from NPC nodes, station/crew standing header,
  messages newest-first with stored time and an unread hint,
  recent-subtitle log. Display names throughout (V22).
- U16 map: `tablet_map.gd` rebuilt as a fitted schematic after the
  drive showed the true-offset mapping pushing far dots off the
  panel and piling labels on one clamped line. Fixed fractional
  positions (shuttle exactly at centre), labels centred on their
  dots on alternating rows with measured widths, distances on a
  second line; clicking a location sets the route (tablet handler
  gained a scene-root fallback for embeddings where
  `current_scene` is null). Drive 5b: real click sets
  `meridian_station`. Harness: `cycle2_map_centred`.
- U17 dialogue/subtitles: choice buttons styled as buttons with
  focus and number keys; HUD suppresses subtitles while dialogue
  is open and resumes the queue on close (`hud.gd`
  `set_dialogue_open`, `ui_manager.gd`); Esc cancels via
  `dialogue_cancelled`. Harness: `cycle2_subtitle_queue`.
- U18 fuel: HUD fuel readout every frame plus a one-shot low-fuel
  warning below 20, re-armed above 25 (`main.gd`
  `_update_hud_frame`). Drive screenshot 06.
- U19 diegetic screens: `screen_display.gd` NAV shows real
  speed/position from the player body plus altitude, zero figures
  with no player present; COMMS reflects the comms system;
  SYSTEMS lists all four systems plus the clock. Drive screenshot
  05 (flight-deck screens in frame).
- U20 remap: all keys per action shown ("C / Ctrl"), human labels
  from `controls.json` descriptions, "Esc cancels" hint, conflict
  swaps the other action to this action's old key with a status
  message (refused if no old key to swap), scoped to game actions
  only, and a confirmation message on a plain rebind
  (`tablet.gd`). `input_setup.gd` `rebind_action` replaces the
  first keyboard event IN PLACE (a harness run caught it rotating
  through and eating secondary keys). Harness:
  `cycle2_remap_all_keys`; drive 3: real clicks, Interact to Y,
  Grab to Y swaps Interact to F with status text.
- U21 Esc/focus: Esc closes the tablet, dialogue, board, How to
  Play, title overlays, and resumes pause; initial focus via
  `grab_focus` on menus. A drive-found bug is fixed in `main.gd`:
  an Esc that closed a modal was re-read by `_handle_edges` in
  the same frame and immediately re-paused the game
  (`_pause_edge_suppressed`, set by the close paths and the mode
  restore, cleared at the end of `_process`). Drive 2/5b confirm
  Esc-close returns to PLAYING, never to PAUSED.
- S4 chapter labels: board and tablet show chapter titles via
  Fix A's `get_mission_chapter_title` (display half).
- S19 Discoveries: tablet Objectives renders a Discoveries
  section from Fix A's `get_discoveries()` (display half).
- S20 board filtering: NPC-filtered view shows a "Jobs from
  <Name>" header, a "Show all jobs" button, and an explicit empty
  message; Chen (no jobs) never opens an empty promising board
  (Fix A behaviour, display half here).
- S1 tablet radio button: Crew tab "Radio: talk to Mission
  Control" button calls Fix A's `radio_talk_mission_control()`
  hook (display half).
- S17 schedules: `data/npcs.json` place strings rewritten to
  social-deck areas only (25 changed lines, verified by diff;
  durations, states, dialogue untouched); Novak's shuttle entry
  removed; Park's break entries aligned to the break area.
- G16 docking damping: `docking.gd` `apply_assist` rate scales
  down below 0.35 m/s (full damping above); the readout adds an
  "Assist on" cue within 50 m. Harness:
  `cycle2_docking_low_speed_damping`.
- G17 same-node steps: `main.gd` `_handle_generic_target_interact`
  gives `setup_experiment`/`observe_experiment`/`inspect_pod`/
  `stabilise_pod` distinct subtitles plus GameState flags before
  the generic match.
- V22 display names: `main.gd` `_display_name_for_id` used in HUD,
  subtitles, board, crew, travel costs, completion and event text;
  no snake_case ids in player-visible text.
- T2 export audio: `audio_manager.gd` `_load_one` loads the
  imported stream via `ResourceLoader.load()` (hand-rolled WAV
  parser kept as fallback only). Re-exported Linux build:
  all 15 audio `.import` files in the `.pck`, exported run log
  has zero missing-audio warnings. Harness:
  `cycle2_audio_streams_loaded`.
- T14 suit readout: `hud.gd` `set_suit` shows O2 against the live
  capacity passed from `main.gd` (`_eva.get_o2_capacity()`, 125
  upgraded), never clamped to 100; tether against the live length.
  Harness: `cycle2_suit_capacity`.
- T15 README: single current verification count (see README.md;
  harness 128 passed, 0 failed, 11 ObjectDB leaks as re-measured
  on the final run, 7 Dec 2026).
- T10 remainder: title Quit warns when title settings changed
  with no save file to keep them in ("Quit anyway" / "Go back");
  quits directly otherwise (`title_screen.gd`).
- T17 remainder: pause menu "Restart at Checkpoint" button built
  in code, wired to Fix A's `restart_at_checkpoint()`; on success
  it resumes with a status line, on no active mission it reports
  that (`pause_menu.gd`).
- U23 subtitles: queue with length-scaled duration (3 s +
  length/55, clamped 3-9 s), 8-entry log, subtitle log on the
  Crew tab. Harness: `cycle2_subtitle_queue`.
- U24 Photos: 160x106 thumbnails as clickable buttons,
  click-to-enlarge overlay with caption and capture time,
  labelled placeholder instead of a bare swatch.
- U25 board hierarchy: styled section headers, separators,
  upgrade buttons fully inside the scroll width (horizontal
  scroll disabled).
- U26 active tab: font-colour indication plus focus on the active
  tab button.
- U27 settings note: moved last, apply-on-close wording, rotation
  slider minimum corrected to 0.3 to match the GameState clamp.
- U28 docking/events as info subtitles, not WARNING
  (`main.gd`); genuine hazards (pod complication) stay warnings.
- U29 orientation: roll plus upright cue ("Level"/"Tilted") in
  the HUD readout.
- U18/U25/U26/U27/U29/U30: see U18, U25, U26, U27, U5 above;
  U30 is the live-bindings How to Play text (see U5).

Deliberate non-changes / limits (not claimed fixed):

- No scene (`.tscn`) file was edited; scene-owned layout defects
  (tablet panel size, dialogue box height, touch stick anchors,
  board scroll width) were corrected in code at runtime, which
  is why the fixes live in the scripts listed above. Fix C owns
  the scenes and may move these corrections into the scenes.
- The map is a fitted schematic, not a true-scale plot: the true
  offsets cannot fit a shuttle-centred panel, so positions are
  schematic fractions in the true relative directions with true
  distances as text. A true-scale map would need a larger panel
  or a pan/zoom map, which is scene and feature work beyond
  this cycle.
- Title Quit with a save file present quits directly (settings
  are already persisted by the merge); the warning covers only
  the changed-settings-with-no-save case.
- macOS/Windows exports remain untested/unbuildable on this VM
  (T18, out of scope); only the Linux export was rebuilt.
- Touch controls are still unverified on a real phone (the
  overlay's own header note stands); the stick, buttons, and
  drag were verified with real mouse input under Xvfb only.
- The diegetic screens were verified in the flight-deck camera
  frame (screenshot 05); no separate close-up framing run was
  needed once the figures were visible there.

Re-verification (7 Dec 2026): headless import exit 0, 0 script/parse
errors; harness 128 passed, 0 failed (115 Cycle 1 checks plus 13
Cycle 2 checks; no existing check deleted or weakened). ObjectDB
leak count at harness exit: 11 on the final run (it varies by run:
4-17 across the cycle's runs; the checks create probe nodes and the
count is not a game leak). UI drives on scratch copies under Xvfb
with real injected mouse/keyboard events (drivers are scratch-only,
never in the shipped project): title, How to Play, title settings,
HUD while drifting, low fuel, tablet all 5 tabs, settings scrolled
top and bottom, remap plus conflict swap, dialogue, board
(locked/active/completed), travel picker (6 destinations, all
visible, number-key pick), pause plus pause settings plus return
to pause, touch controls on/dragged/off, fuel readout, diegetic
screens. Screenshots in `council/fixB/` (01-24, plus 09b/09c/09d,
12b/13b/14b, 15b/15c/15d, 17b, 21b/21c, 24b). Linux export rebuilt
(`orbit-zero.x86_64` 73,519,416 bytes + `orbit-zero.pck`
2,498,160 bytes, in `orbit-zero-game/orbit-zero-builds/linux/`),
smoke-launched under Xvfb for 30 seconds without crashing; the
exported log has zero missing-audio warnings (only the VM's
no-audio-hardware ALSA fallback lines). Not played through by a
human; flying, docking feel, and real-player use remain for human
verification.

## After Council Cycle 3 (Fix C: visual and art), 7 Dec 2026

Council review (COUNCIL_REVIEW.md, council/judge3-findings.md V1-V26,
council/judge2-findings.md G3/G5) against Doc 15 as summarised in
this audit (the Doc 15 source folder was not present on the build
machine, so the Doc 15 rows in this file were the reference used).
Fix C owned all `scenes/*.tscn` and `scenes/**/*.tscn`,
`scripts/npcs/suit_rig.gd`, `scripts/player/player_suit.gd` and
`player_legs.gd` (parking and detail only), `tools/generate_textures.py`
plus `assets/textures`, `assets/shaders` plus `scripts/earth.gd`,
`tools/render_shots.gd` (shots only), and exactly two spots in
`scripts/main.gd` (hatch transit destination, EVA worker spawn and
tether). No mission, core, EVA, UI, or world script was edited, no
`data/*.json` file was edited, and no new location or mission was
invented. One small edit to `scripts/npcs/npc.gd` was needed for V7
(nameplate text, stagger, range and occlusion hiding); that file was
not in the named ownership list and was not in the forbidden list,
and the edit is flagged here so it is not missed. Fix A and Fix B
fixes were preserved; no existing harness check was deleted or
weakened. Row statuses below are NOT re-scored row by row; this
section records the finding-level changes with file evidence. Row
count unchanged: 136.

Changes by finding (evidence is the file plus function or node):

- V1 light strip: `WindowStripSocial` moved to y 2.52, just under
  the ceiling, with a dark recess box, in `scenes/world/station.tscn`.
  The strip no longer crosses the entry view at eye height; it reads
  as a ceiling light in the new entry, conversation, and table
  screenshots. Harness: `cycle3_light_strip_ceiling`.
- V2 board and panel: `MissionBoard`, `StationPanel`, and
  `ScienceKit` moved inside the deck wall (x 2.35) in
  `scenes/world/station.tscn`, with the board and panel yawed to
  face into the deck. The first yaw used the wrong sign (a probe
  showed the board basis z pointing at the wall, so the screen
  faced the wall and the deck saw the blank back); the yaw was
  flipped and re-rendered, and the board now shows its teal screen
  and a `MISSION BOARD` title label from the table, with a
  `POWER BUS` title on the panel. The 3D board carries no mission
  rows by design; the readable mission list stays in the HUD board
  from Fix B. The checklist moved onto the back wall. Harness:
  `cycle3_board_inside_wall`.
- V3 one floor: `SocialFloor` raised so its top is local y 0, and
  the table, seats, and consoles raised onto it, in
  `scenes/world/station.tscn`; markers were already at y 0.
  `main.gd` `_station_deck_position` now returns the station
  position plus (4, 1.0, 10), eye height above the raised floor.
  Crew boots sit on the floor with no gap in the new screenshots.
  Harness: `cycle3_floor_top_zero`, `cycle3_markers_on_floor`,
  `cycle3_transit_agrees_with_floor`.
- V4 Earth: `assets/shaders/earth.gdshader` rewritten with domain
  warping, three continent scales, separate island landmasses from
  an independent field masked to ocean, and broken cloud cover from
  two multiplied scales; the atmosphere rim is thinner and softer
  (fresnel pow 3.5, emission 0.30) and the atmosphere shader rim is
  pow 3.0. The Earth sphere radius grew from 20 to 26 in
  `scenes/earth.tscn`; its position was not moved (main.gd was not
  an allowed edit for this). Everything is procedural; no coastline
  or texture data was downloaded. The close-up screenshot shows
  several landmasses and broken cloud patches instead of one blob.
  Harness: `cycle3_earth_shader_detail`, `cycle3_earth_enlarged`.
- V5 and V23 window: the aperture widened to x plus/minus 1.30 and
  y 0.02 to 1.10, with mullion, protruding sill, and side reveals,
  in `scenes/shuttle_interior.tscn`; the NAV and SYSTEMS screens
  moved outboard to x plus/minus 1.78, clear of the aperture;
  ceiling pipes moved outboard and the ceiling handrail moved
  behind the seats. The first pilot-seat shot put the camera
  inside the seat back (its top edge filled the frame); the camera
  was moved ahead of the seat back and the re-render shows the
  whole Earth disc through the window with both screens clear.
  Harness: no new check (framing is screenshot-verified; the
  existing `screens_clear_of_window` check still passes).
- V6 suits: `scenes/npc/suit_rig.tscn` gained a translucent gold
  visor with frame, eye boxes behind it, joint spheres, collar and
  neck rings, belt, seams, hoses, arm and backpack stripes, helmet
  stripe, and front and back patches; pivots are untouched so the
  animation and mocap tracks still apply. `suit_rig.gd`
  `_apply_accent` now tints the new stripes and sets both patch
  labels. In the Compatibility renders the visor reads as a dark
  visor band, not as a transparent visor with a visible face; the
  face and eyes are not discernible at render distance, and that
  limit stands. Accent and patches read from behind. Harness:
  `cycle3_visor_gold_translucent`.
- V7 nameplates: `scenes/npc/npc.tscn` nameplate shrunk
  (pixel_size 0.0022, font 40, outline 8) and `scripts/npcs/npc.gd`
  now shows only the last word of each name, staggers plate heights,
  and hides plates beyond about 6 m or when a raycast from the
  camera is occluded. Plates in the new screenshots are short,
  staggered, and do not overlap at deck viewpoints; one plate
  briefly overlaps HUD text at the top of one frame. Harness:
  `cycle3_nameplate_short_small`.
- V8 hull texture: the grey-ellipse and brown-streak motif was
  removed from `hull_worn()` in `tools/generate_textures.py`
  (welded seams, weld lines, square fasteners, seam-hugging scuffs,
  small rectangular plates only) and all 30 PNGs were regenerated
  and inspected as images; a pixel probe finds 0 ellipse-fill and
  0 rust pixels. Harness: `cycle3_texture_no_ellipse_motif`.
- V9 painted walls: `hull_painted()` now uses a 6x6 panel grid
  with per-panel tint, seam rivets, and wear at seams and edges
  only, with no grime blotch; scratch width doubled so marks read
  continuous; `label_sheet()` text shortened so checklist text fits
  its border. Scene materials use gentler normal scales and higher
  texel density. The walls still read as flat panels with scattered
  scratch dashes at close range. Harness: no new check beyond the
  texture probe in V8.
- V10 station exterior: spokes lengthened to meet the existing
  ring band and the two Z spokes rotated onto the Z axis, plus
  solar panel booms and braces, module windows, ring windows and
  pods, comms mast, docking guides, labels, and two fill lights on
  the approach side, in `scenes/world/station.tscn`. Shrinking the
  ring was rejected because it would cut the module corners. The
  approach screenshot shows one connected, lit station; from other
  angles it still reads as flat-shaded boxes and a smooth torus.
- V11 cargo vehicle: textured hull material, hull rings and seams,
  hull windows, `KESTREL HAULER` and `CARGO 1-4` labels, container
  clamps and straps, panel booms and braces, and a detailed port
  with guides and beacon, in
  `scenes/world/cargo_vehicle.tscn`. Labels are small at the
  rendered distance. An edit error put the new texture
  `ext_resource` lines before the scene header, which broke the
  scene load until the header order was fixed; no scene content
  was lost, and the harness parcel check that depended on the
  cargo scene passes again.
- V12 seats and consoles: cushions, headrests, harness straps, and
  side bolsters on the seats; emissive instrument faces with
  strips, bezels, seated buttons, and `NAV`/`SYS` labels on the
  consoles, in `scenes/shuttle_interior.tscn`. Seats still read as
  blocky from behind.
- V13 payload bay: brighter bay light plus a work light, crate
  straps, floor rails, tie-downs, a third crate, a bench, bay
  labels, and arm identification (accent bands, joint spheres,
  gripper light, base ring, `ROBOTIC ARM` label) in
  `scenes/shuttle_interior.tscn` and `scenes/robotic_arm.tscn`.
  The bay is lit and the floor reads as grating; the parked arm
  still reads as a large dark mass from the bay camera angle.
- V14 EVA worker: two fill lights on the EVA side, panel booms and
  braces, bus label and grille, foothold stirrups, tool box and
  wrench, platform struts and ladder, in
  `scenes/world/satellite_worksite.tscn`; `main.gd`
  `_spawn_eva_worker` moved the worker to the bus module face with
  a tether cylinder and hook. The worker is lit and at the bus in
  the new close-up, but the tether is thin and not clearly visible,
  the module still reads as a floating box beside the bus, and the
  work platform still reads as detached below. Those read as
  partial, not fixed.
- V15 stars: `assets/shaders/stars.gdshader` rewritten to draw
  round soft point stars (two layers, random in-cell offset,
  smoothstep disc falloff, varied brightness and tint) with no
  cell fill. Harness: `cycle3_star_shader_points`.
- V16 first-person arms and legs: suit detail added to the arms
  and legs in `scenes/player.tscn`; `player_suit.gd` parks the arms
  out of frame when idle and empty-handed (hiding the node once
  parked) and `player_legs.gd` shows legs only when the camera
  pitches down past 0.30 rad. Harness: `cycle3_viewmodel_parked`
  (forces the idle, level, empty-handed state first).
- V17 airlock: hatch wheel, spokes, hinges, `AIRLOCK` label,
  pressure gauge and `PRESSURE 101 KPA` indicator, suit locker with
  helmet and hose, and a tool rack, in
  `scenes/shuttle_interior.tscn`.
- V18 checklist and bunks: checklist sheets shrunk and set flush
  to their walls with backing frames, bunk pillows, blanket folds,
  second straps, and table objects (mug, data pad, food packet),
  in `scenes/shuttle_interior.tscn`.
- V19 debris field: the 24 rigid-body pieces clustered and
  enlarged, plus a wreck centrepiece, 8 static wreck pieces, and a
  `DEBRIS FIELD` label, in `scenes/world/debris_field.tscn`.
  Mission nodes were not moved. No dedicated screenshot covered
  the debris field this cycle; the change is scene-inspection
  verified only.
- V20 derelict: torn panels, scorch plates, an exposed breach with
  dark interior, pipes, a bent antenna, emissive log frames and
  beacons, and a distinct signal-source object with ring and
  label, in `scenes/world/derelict_asset.tscn`. No dedicated
  screenshot covered the derelict this cycle.
- V21 work platform: truss X-bracing, mid-level frame, hoop
  support posts and crossbars, hoops recoloured to contrasting
  emissive amber, and a readable console with `HOOPS READY` label,
  in `scenes/world/work_platform.tscn`. No dedicated screenshot
  covered the platform this cycle.
- V24 chest pack: slimmed and integrated with straps, detail
  block, emissive light, and a small bordered patch sized to the
  pack, in `scenes/npc/suit_rig.tscn` (see also V6).
- V25 deck furniture: table props, seat backs and cushions,
  console bezels, `CREW`/`CARGO` labels, and button rows, in
  `scenes/world/station.tscn`. From behind, seats still read as
  plain boxes.
- G3 module collider: `ReplaceableModule` in
  `scenes/world/satellite_worksite.tscn` is now an Area3D on layer
  8 with its group and metadata kept and a `ModuleShape` child, so
  the existing ray and EVA logic finds it. Harness:
  `cycle3_module_collider`.
- G5 hatch collider: `HatchPanel` in `scenes/world/station.tscn`
  moved to standing height with hardware and labels, and gained a
  child Area3D `HatchPanelArea` on layer 8 with a shape, so the
  ancestor walk in `main.gd` finds it. Harness:
  `cycle3_hatch_collider`.
- V22 display names and V26 prompt naming (Fix B): verify-only.
  Both hold in the new screenshots: HUD readouts say `Meridian
  Station` and `Kestrel Hauler`, and prompts name their target
  (`talk to haddad`, `talk to novak`, `robotic arm`). No re-fix
  was made. Screen text on the diegetic SYSTEMS panel still shows
  overlapping glyphs in places; that rendering is Fix B's
  `screen_display.gd`, untouched here.

Re-verification (7 Dec 2026): headless import exit 0, 0 script/parse
errors, re-run after the final scene edits; harness 142 passed, 0
failed (115 Cycle 1 checks plus 13 Cycle 2 checks plus 14 Cycle 3
checks; no existing check deleted or weakened, and the one existing
check that names a transit destination passes its own explicit
destination, unaffected by the V3 destination change). All 7
verification screenshots were re-rendered and 8 new genuine-viewpoint
shots were added in `council/fixC/` (deck entry, conversation at
2 m, pilot-seat window, station approach, cargo close, EVA worker
close, deck wall closeup, payload bay) with
`tools/render_shots.gd`, run under Xvfb with the OpenGL 3 driver
(software rendering, Mesa llvmpipe); every shot was viewed. What the
renders show, plainly: the deck is no longer blotchy and the crew
stand on the floor, the window reads as a window with the whole
Earth disc visible, Earth has several landmasses and broken clouds,
and the station reads as one connected lit shape from the approach
side. What still looks unfinished: flat toy-like geometry
throughout, capsule limbs and boxy suits, seats that read as crates
from behind, a dark arm mass in the bay, a tether that does not read
in the EVA close-up, and a floating module box and detached work
platform. Nothing here is judged realistic. Frame rate and the
Forward+ look on a real GPU can only be judged by Vatsal on his Mac;
macOS and Windows exports remain untested on this VM.
## After Council Cycle 2, second fix cycle (Fix D), 7 Dec 2026

Scope: the 12 re-judge items only (NB-1, NB-2, NB-3, NB1, V5, V22,
V17, V18, V26 residual, V14, V13, V6). No new locations, missions, or
story threads. No external downloads. Mocap files and attribution
untouched. Nothing committed or pushed.

- NB-1 (delivery drop loophole): `_on_object_released` in
  `scripts/main.gd` now clears the `carrying_<parcel>` flag, and the
  deliver-talk check in `_complete_talk_objective` additionally
  requires a possession anchor: at least one parcel held, secured on
  a mount, or lying loose within reach. The abstract Chen handover
  (`station_errand`, no physical parcel) is unchanged. Driven on a
  scratch copy under Xvfb: grab the cargo case, drop it 60 m away,
  empty-handed talk leaves `deliver_case` open, the mission
  uncompleted, and credits unchanged at 150. A stale-flag probe
  refuses all four person-deliver missions (payload, lost cargo,
  cargo delivery, salvage run).
- NB-2 (comms console unreachable): `SpeakerArea` moved off the
  console to (2.02, 1.05, -2.0), 2.8 m from the console centre; the
  console branch already ran before the activity check, and a
  `COMMS` label was added at the console. Driven on a scratch copy:
  aiming at the console shows `T: radio Mission Control` and
  pressing interact advances `talk_control` to `reach_derelict`.
- NB-3 (`tether_taut` signal error): `_on_tether_taut` now takes
  the emitted float distance. Driven on a scratch copy through the
  real controller path (EVA started, controller placed 20 m from
  its anchor, `_process` run): the warning flag and the GameState
  `tether_taut` flag both set, with zero script errors in the log.
- NB1 (mirrored diegetic labels): renders from the player side
  proved AIRLOCK, PRESSURE 101 KPA, ARM STOW, ROBOTIC ARM, the
  PAYLOAD HATCH floor label, and all four CARGO container labels
  mirrored; each was flipped to face its viewer, and the buried
  KESTREL HAULER name label was moved onto the bare hull flank
  forward of the containers, where it now reads. Audited every
  other Fix C label the same way: PAYLOAD BAY, KESTREL-2,
  KESTREL-2 UNIT, MISSION BOARD, DEBRIS FIELD, SIGNAL SOURCE,
  MERIDIAN STATION, DOCKING, the deck CREW/CARGO console labels,
  and the station hatch labels all read correctly and were left
  alone. Two labels were found by pattern only, not by a clean
  render (station name at approach distance, deck console labels
  behind crew), and are recorded as pattern-verified.
- V5 (pale bar / screens at the seats): the bar was the seat backs
  themselves, 0.02 m ahead of the eye point at Judge 3's exact seat
  positions. Seat backs, headrests, and harness straps moved behind
  the eye point; NAV/SYSTEMS screens moved outboard to x +/-1.98
  and, after a render showed the panels buried in the front wall
  (only floating text visible), forward to z -3.86, clear of the
  wall face. Re-rendered from both seat positions: no bar, Earth
  clean through the window, and the SYSTEMS panel fully visible
  with its text.
- V22 (docking readout gating): the readout is suppressed inside
  the station deck by a positional test, not only the docked flag.
  Driven: standing in the deck shows an empty docking readout;
  approaching the port still shows it.
- V17 (airlock locker / loose sphere): the suit helmet now stands
  proud of the locker front in opaque light metal with a dark
  visor band, and the hose sits in front of the wall. The orange
  sphere was the robotic arm's target marker; it now sits mounted
  on the bay rack.
- V18 (checklist / bunks): the checklist sheet faced along the
  wall and sat half-hidden behind the top bunk's sleeping bag. It
  was turned to face the cabin, raised clear of the bedding, and
  rebuilt as a flat quad after BoxMesh side faces showed only an
  edge strip of the texture; the shared label material gained a
  mild emission of its own texture so the print reads in the
  cabin's shadow. Close-up renders now show the full wrapped text
  (MERIDIAN RUNNER, CABIN CHECKLIST - REV C, pre-flight items,
  CAUTION box). Blankets were added over both bunks with the
  straps riding over them, so the bunks read as bunks.
- V26 residual: eat and suit-accent prompts name their targets
  (`eat Food Packet`, `change your suit accent colour`), verified
  in renders and by harness.
- V14 (EVA worksite): the worker stands on a new foothold plate
  (with a support strut to the bus face) at the foothold rings,
  feet clear of the solar panel; the tether is a thick emissive
  cylinder from the suit backpack to an enlarged, bright hardpoint
  ring on the bus face; the module gained a larger mount plate,
  bolts, and a support strut; the work platform gained diagonal
  braces to the bus. Renders show the tether reading as a line
  from suit to hardpoint and the platform visibly connected.
- V13 (parked arm): the arm now parks folded along the bay floor
  toward the front wall (base on the floor, light metal, orange
  joint stripes), after the first fold attempt aimed it out
  through the bay's back wall and stalled the IK check; the
  corrected fold converges (remaining 0.07 m) and the arm reads
  unmistakably as a robotic arm from the bay entry, with the
  ROBOTIC ARM label facing the bay.
- V6 (face in the visor): attempted. Eyes moved proud of the head
  sphere, a mouth line added, visor alpha 0.55 to 0.38 with a
  narrower band. The face IS visible in a software render at
  close range (0.9 m: eyes and mouth discernible through the
  visor), but it is subtle and not prominent at conversation
  distance (1.6 m), where the suit still reads as a helmet first.
  Recorded as partial, not as fixed.

Re-verification (7 Dec 2026): headless import exit 0, 0 script/parse
errors, re-run after the final scene edits; harness 157 passed, 0
failed (115 Cycle 1 checks plus 13 Cycle 2 checks plus 14 Cycle 3
checks plus 15 Cycle 2 second-cycle checks; no existing check
deleted or weakened). The NB-1, NB-2, NB-3, and V22 cases were
also driven on a scratch copy under Xvfb (not by code reading
alone), with zero script errors. Proof screenshots in
`council/fixD/` (seat, folded arm, labels, comms console, EVA
braces/tether, checklist close-up and 1.3 m, face close-up, hauler
labels), every shot viewed. What still looks unfinished: flat
toy-like geometry throughout, capsule limbs and boxy suits, and
the suit face stays subtle at conversation distance. Nothing here
is judged realistic. Frame rate and the Forward+ look on a real
GPU can only be judged by Vatsal on his Mac; macOS and Windows
exports remain untested on this VM.

## After Milestone M1 (art pipeline), 7 Dec 2026

M1 replaced the art pipeline only: regenerated procedural PBR
textures (no long diagonal scratches), finer Earth shader detail,
a runtime detail builder (`scripts/world/art_detail.gd`) adding
visual-only layered geometry to every location, slimmer suit
packs with an opaque helmet shell so the face sits in its
opening, and lighting trims. No gameplay system, mission,
control, collider, interactable, NPC marker, or mission object
was changed; no node was moved. The Bandai BVH data is untouched.

No requirement row changed status in this milestone. Row
15.1/15.2 stays Partial (distinct station interiors in the
plural and straps are still only partly covered; the social deck
interior gained furniture, vents, and props but remains one
interior). Row 15.6 stays Partial (no cinematic moments).
Audio rows 15.4/15.5 are untouched by M1.

Counts: a mechanical recount of the audit-body tables in this
file (Docs 01-18 plus the exclusions table, lines 40-337,
counting every row that carries a status cell) gives 167 status
cells: Implemented 71, Partial 82, Missing 10, Excluded 3,
Not verified here 1. That does not match the curated figure
carried in earlier sections (136 rows: 112 Implemented, 16
Partial, 2 Missing, 6 Excluded), because the row set the
curated figure counts was never defined in the file and the
audit body has grown sub-rows since. The headline counts were
therefore left unchanged by M1 rather than overwritten with a
differently-defined recount; reconciling the two counts is open
work for a later audit pass, not an M1 art decision.

Re-verification (7 Dec 2026): harness 166 passed, 0 failed
(157 before M1 + 9 new M1 checks, no existing check deleted or
weakened); headless import exit 0, 0 script/parse errors; 15
screenshots re-rendered under Xvfb/OpenGL3 and viewed by the M1
agent (first render exposed a floating foil band and bus boxes
at the satellite worksite, a two-tone hauler hull, and a
skin-coloured-ball helmet; all three were fixed and the shots
re-rendered and re-viewed). Linux export rebuilt with the
existing preset and smoke-launched under Xvfb (sizes in
MILESTONES.md / the M1 report). Not played through; frame rate
and the Forward+ look can only be judged by Vatsal on his Mac.
macOS/Windows presets remain untested. Visuals remain
toy-like in places; see MILESTONES.md for the shot-by-shot
limits.
