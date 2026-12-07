# ORBIT ZERO — Full Function Inventory (from the 25-doc v2.0 zip)

Source: `workspace/user/files/ORBIT_ZERO_Updated_Game_Documentation_0_t7ez.zip`
Extracted 6 Dec 2026 to /tmp/orbit_zero. Engine and platform were UNDECIDED in the docs
(open questions 1-2). This inventory is engine-agnostic: it is the checklist for a
proper engine build, not the single-page web version (Space slug `orbit-zero`,
delivered 6 Dec, rejected by Vatsal as unrealistic / fake-looking).

## Design pillars (Doc 01)
A Freedom in orbit. B Shuttle is home. C Zero gravity is the toy. D Living orbital
neighbourhood. E Missions create direction, not restriction. F Systems create stories.
Tone: grounded, adventurous, curious, occasionally humorous, cinematic. NOT crime,
NOT combat-first, NOT punishing survival, NOT a certified simulator, NOT a galaxy.

## Core systems (Doc 14.2) — all to be built, data-driven (Doc 14.3), not hard-coded
1. Player Controller (6DoF, see below)
2. Physics Simulation (rigid bodies, mass classes, sleep inactive bodies, simple colliders)
3. Interaction Framework (verbs: grab, use, toggle, open, close, rotate, connect,
   disconnect, attach, detach, inspect, store, retrieve, brace, carry)
4. Object Registry and Persistence (states: mounted, stored, held, loose, tethered,
   in-use, damaged; mission-critical flag + recovery policy)
5. Inventory and Storage (lockers, equipment cases, store/retrieve)
6. Shuttle Systems (power, lights, comms, life support readouts; every switch changes
   a real system state; every screen shows useful info or an interaction)
7. Vehicle Controller (shuttle flight, simplified orbital routes, relative motion)
8. Docking / Relative Navigation (assisted + advanced modes)
9. World Manager + Location Streaming (simulation tiers: near / local / far / off-screen)
10. NPC Scheduler and Dialogue (routines, state-based off-screen)
11. Mission Manager (briefing, equipment, primary + optional objectives, complications,
    checkpoints, completion/reward, follow-up consequences)
12. Event Director (cooldowns, no stacked high-pressure events, fair, recoverable)
13. Reputation and Progression (trust, professional reputation, reliability, station standing)
14. Economy and Rewards (fictional credits; equipment, upgrades, patches, access)
15. UI/HUD (diegetic tablet/map first; compact HUD only where needed)
16. Audio (interior hum/clicks/velcro/impacts/radio; exterior suit breathing/radio only;
    sparse ambient music, minimal tension cues)
17. Save/Load (campaign, missions, reputation, unlocks, upgrades, cabin arrangement,
    photo/discovery log, selected object states; NOT every decorative transform)
18. Multiplayer — P3 only, NOT MVP. If ever added: explicit authority for movement,
    grabs, object ownership, mission state, physics replication.

## Player movement (Doc 04) — acceptance tests
- 6DoF: translation + rotation independent. Turning must NOT redirect velocity.
- Modes: free drift, push-off, handrail traversal, braced interaction, thruster
  translation, optional auto-stabilization / auto-braking.
- Release object: momentum persists. Rotate while drifting: velocity unchanged.
  Grab/release: no teleport, no explosive velocity. Secured object stays mounted.
  Heavy objects feel heavier. Player can stop with handrails or counter-thrust.
- Tethers: attachment points, length, tension feedback, warning states, recovery options.
- Comfort: adjustable acceleration/rotation, sensitivity, camera shake, orientation
  cues, reduced-motion mode.

## Shuttle interior (Doc 05) — flight deck, middeck/living, airlock, payload bay, exterior
Initial objects (15): laptop, camera, food packet, water bag, toolbox, screwdriver,
flashlight, storage locker, switch panel, navigation display, communications console,
mission tablet, equipment case, hatch, handrail. First slice: one connected room with
Earth window, handrail, locker, light + medium objects, laptop/screen, switch panel,
hatch, one short activity. Environmental storytelling: patches, photos, labels,
checklists, wear, recorded messages.

## World (Docs 02, 06) — dense neighbourhood, 7 locations
Player shuttle; orbital station (social hub); cargo vehicle; satellite worksite;
debris field; derelict asset; external work platform. Each location: visual identity,
arrival/departure, activity, NPCs/services, interactables, hazards, mission hooks,
discoveries, reason to return. Boundaries via routes, comms range, fuel/time, nav aids,
not invisible walls.

## NPCs (Doc 07) — 4-6 memorable, not dozens
Commander, Scientist, Engineer, Pilot, Logistics specialist, New astronaut,
Mission Control operator (radio). Lightweight schedules, concise contextual dialogue:
offer jobs, explain systems, request help, react to missions/discoveries, grant
access/equipment on trust. React to restricted areas, mishandled equipment, help,
completion, lateness, discoveries.

## Activities (Doc 08)
Everyday: eat/drink, rest, exercise, organise cabin, music/recordings, messages,
decorate personal area. Zero-G play: throw/catch, precision placement, handrail
time trial, floating targets, microgravity hoops, cargo time trial. Exploration:
photograph Earth, find unusual objects, inspect derelict, crew logs, identify
satellites/modules. Professional: repairs, cargo delivery, inspection, science,
camera calibration, navigation practice, rescue/recovery. Social: talk, help NPC,
training challenge, station event. Named examples: Drifting Camera, Orbital
Photographer, Cargo Courier, Zero-G Hoops, Tool Recovery, Station Errand.

## Missions / campaign (Doc 09) — 5 chapters
Ch1 First Orbit, Ch2 Orbital Neighbourhood, Ch3 Outside Work, Ch4 Complications,
Ch5 The Discovery (abandoned asset / unusual signal, grounded tone).
Types: navigation, docking, cargo, satellite deployment, repair, EVA, rescue,
science, photography, station support, exploration. Examples: First Shift,
A Loose End, Station Arrival, Payload Delivery, Outside Inspection, Replace the
Unit, Orbital Photography, Lost Cargo, Unusual Signal. Multiple approaches where
practical (EVA or robotic arm, repair or replace, solo or NPC-assisted).

## Dynamic events (Doc 10)
Families: cabin, equipment, station, NPC requests, traffic, debris alerts,
discoveries, mission complications, lighting/observation moments. Examples:
loose toolbox, floating food packet, station power issue, delayed radio message,
debris warning, unusual object, failed external module, lost experiment, NPC favour.
Fail-forward: recovery, checkpoints, spare critical tools, mission restart, clear
explanations, never permanently lose campaign-critical objects.

## Progression / economy / customisation (Doc 11)
Tracks: flight ops, EVA/external, engineering/repairs, science/exploration,
logistics/cargo, photography/observation. Upgrades: nav display, camera system,
storage rack, tool kit, EVA carrier, robotic-arm camera, science module, comms.
Customisation: patches/photos, tool/storage organisation, cabin layout options,
suit accents/patches, crew area. No pay-to-win, no grind for basic movement.

## Vehicles / travel / docking (Doc 12)
Shuttle first; cargo transporter, station service craft, small inspection vehicle
later; visiting craft as traffic. Docking steps: identify, match relative motion,
align, approach within limits, capture, confirm secure.

## UI/UX / accessibility (Doc 13)
HUD: objective (optional), interaction prompt, velocity/drift, orientation, suit
status (EVA), tether, comms, warnings, nav marker on request. Discovery via NPCs,
radio, station boards/terminals, POIs, briefings, clues, curiosity. Accessibility:
auto-braking, stabilisation, adjustable accel/rotation, reduced shake, subtitles +
speaker labels, high-contrast prompts, colour-independent warnings, remappable
controls, seated/standing, reduced motion, pause/resume. Onboarding: look, push-off,
stop, handrails, grab, secure, device use, move between compartments; advanced
controls only after basics.

## Art / audio / presentation (Doc 15) — why the web version looked fake
Grounded cinematic realism, restrained colours, practical materials, NO generic
neon sci-fi. Deep black space, detailed Earth (clouds, atmosphere, sunrise,
night-side lights), worn shuttle surfaces, labels, fasteners, rails, straps,
readable instruments, distinct station interiors, believable suits/tools.
Proper build needs: real modelled geometry (not flat primitives), PBR materials
(albedo + roughness + metalness + normal maps), real-time shadows, sun/Earth
lighting, reflections, wear/grime, and baked/real-time GI or equivalent. The web
version used flat procedural colours and no PBR, which is why it read as fake.

## Backlog priorities (Doc 17)
P0: first-person controller, 6DoF, push-off, grab/release, handrails, mass classes,
Earth window, secure mounts.
P1: storage, interactive screen, switch panel, first mission, save/load, EVA.
P2: station, NPCs, mission board, dynamic events, reputation, docking.
P3: robotic arm, cabin customisation, photo album, multiplayer.

## Risks (Doc 18)
Zero-G confusing; physics chaotic; empty world; scope explosion; checklist interior;
lifeless NPCs; repetitive missions; performance; realism overwhelming players.
Gates: do not proceed to the next milestone if core movement/interaction is not fun.

## Status
- Web MVP (Space orbit-zero): built 6 Dec 2026, rejected as unrealistic. Keep as
  playable prototype only; do NOT present it as the proper game.
- Proper engine build: NOT started. Engine/platform decision pending (docs open Q1/Q2).
  Next milestone on engine choice: realistic shuttle interior + 6DoF + physics
  objects + First Shift + A Loose End, with engine-rendered screenshots judged by
  Vatsal before any world expansion.
