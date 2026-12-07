# ORBIT ZERO

A first-person zero-G shuttle game built in Godot 4. You are a new astronaut
aboard the shuttle Meridian Runner, docked near Meridian Station. Fly the
cabin in six degrees of freedom, grab and secure loose equipment, run the
First Shift tutorial, recover a drifting camera in A Loose End, go EVA to
repair the satellite KESTREL-2, take side jobs from the mission board, and
earn credits and reputation.

This is a work of fiction. All names are fictional. There is no affiliation
with or endorsement by any space agency. Multiplayer is excluded: it was
listed as a lower priority in the design documents and is not part of this
build.

## Godot version

Pinned: Godot **4.7.2-stable** only. Do not open this project in Godot 4.8
or any beta or release candidate. The Linux editor binary used to build and
verify this project on the build machine is in `tools/`.

## How to open on a Mac

1. Download Godot 4.7.2 macOS universal from godotengine.org (Releases,
   4.7.2-stable, the macOS Universal build).
2. Open Godot, choose Import, and select `project.godot` in this folder.
3. Press Play (F5). The title screen appears first. Choose New Game to start
   First Shift.
4. If the game opens in Compatibility rendering on an older Mac, it still
   runs. Forward+ is the primary renderer; Compatibility is the fallback
   already configured in `project.godot`. To switch: Project Settings,
   Rendering, Renderer, Rendering Method, then restart the editor.

## Controls

Keyboard and mouse are primary. Touch controls are included in the HUD and
are unverified on a phone.

| Action | Key |
|---|---|
| Thrust forward / back | W / S |
| Strafe left / right | A / D |
| Thrust up / down | Space / C (or Ctrl) |
| Roll left / right | Q / E |
| Look | Mouse |
| Brake hard toward zero velocity | Shift (hold) |
| Push off (braced or near a wall) | Space (press, while braced or near a wall) |
| Grab (hold) / drop (release) | F or left mouse |
| Throw held object | G or right mouse |
| Secure held object on a mount | R |
| Interact / use / store / retrieve | T or middle mouse |
| Push / pull an object at range | H / J |
| Rotate a held object | Arrow keys |
| Mission tablet | Tab |
| Take a photo | P |
| Flashlight | L |
| EVA tether attach / detach | V |
| Toggle auto-brake | B |
| Pause menu | Esc |
| Cycle camera (first-person / nose / station / arm) | X |
| Cycle camera: arm view needs the arm_camera upgrade | |

All actions are defined in the InputMap in `project.godot` and can be
remapped from the Settings tab. Sensitivity, acceleration and reduced motion
are adjustable in Settings.

## What is implemented

- Title screen, how-to-play, pause menu, HUD, mission tablet (Objectives,
  Map, Crew, Photos, Settings), dialogue box, mission board, touch controls.
- First-person 6DoF controller: translation and rotation are independent,
  turning does not redirect velocity. Free drift, push-off, handrail
  traversal, braced interaction, thruster with boost and fine control,
  auto-brake and stabilization.
- Physics objects in Jolt with light, medium and heavy mass classes: grab,
  rotate, push, pull, throw and catch, with momentum kept on release. Secure
  mounts hold objects. Storage opens, stores and retrieves, and the stored
  state persists in the save file.
- Functional switches: lights, power and comms change real system state,
  reflected on the flight deck screens. Screens show live nav, systems and
  comms data. Earth is visible through the flight deck window.
- One connected shuttle interior: flight deck, middeck and living area,
  airlock, payload bay, and the exterior hull area.
- First Shift tutorial and the A Loose End mission, with briefings, primary
  and optional objectives, checkpoints and credit rewards.
- Orbital neighbourhood: Meridian Station, the cargo vehicle Kestrel
  Hauler, the KESTREL-2 satellite worksite, a debris field, a derelict
  asset and a work platform. Travel through the nav console, skill-based
  docking with assisted and advanced modes, six crew NPCs with routines and
  dialogue, a mission board with side jobs (cargo delivery, repair,
  inspection, science, photography with a photo log, zero-G hoops, tool
  recovery, station errands), EVA with airlock cycle, suit prep, tether,
  oxygen, exterior movement, and satellite module inspection and
  replacement, dynamic events, credits, reputation, shuttle upgrades, and
  save and load to `user://orbit_zero_save.json`.
- Basic and clearly labelled: a guided robotic arm with inverse
  kinematics, cabin customisation (patches, photos, layout options) and
  a photo album.
- Phase 2 additions: cabin activities (eat, drink, rest, exercise,
  organise, music, recordings, decorating, layout, suit accent),
  upgrade purchases with real effects, skill and trust progression with
  reputation-gated jobs, NPC reactivity, dynamic event world effects,
  fuel and travel constraints, external cameras, a walkable station
  social deck, four more missions (camera calibration, navigation
  practice, salvage, rescue/recovery), hoop scoring, readable derelict
  logs, fragile cargo, and accessibility settings including a working
  control remap UI. See GAP_AUDIT.md.

## What is stubbed or simplified

Read this before judging the game. These are honest limits of this build:

- The station social deck is walkable (walls, ceiling and colliders around
  the deck, with the six crew, table, seats, consoles and mission board),
  reached by a scripted 2-second hatch transit from the docking port, not
  by walking through a modelled tunnel. Entering and leaving the deck
  locks input during the transit. Deck walls and ceiling use a
  double-sided interior material so they read from inside the deck.
- EVA transit is the same scripted hatch sequence: the airlock cycles,
  then the player is moved to the exterior point. There is no modelled
  open hatch the player floats through.
- The robotic arm has CCD inverse kinematics (`aim_at`, 30 iterations,
  0.15 m tolerance) for guided payload handling, plus manual joint
  control. It has no collision-aware pathing.
- Crew animation: four clips are baked from Bandai Namco Research
  motion-capture BVH data (CC BY-NC 4.0, see "Motion capture" below);
  `idle_float` is still procedural. No walk cycle (crew glide in
  zero-G), no facial animation; heads turn and nod, hands gesture,
  but faces do not change expression. No skeleton retargeting was
  used: BVH joint orientations were baked onto the pivot rig.
- The first-person suit arms are a viewmodel on a camera-only layer;
  they reach toward a held object and pull back on release. Legs and
  boots show when looking down. The full external suit shows only in
  external camera views. Suit accents tint the chest pack, stripe and
  forearm accents on crew, player arms and the external suit.
- Far-field travel is a simplified rail drift, not a full orbital
  simulation. World simulation tiers are distance-driven (near/far
  beyond 150 m); there is no streaming or LOD.
- Travel constraints: fuel is charged per route and refuelled at the
  station pump while docked. There are no comms-range, safety or time
  windows.
- Heavy objects have mass-class throw power and hold stiffness, but no
  two-hand or brace requirement. Object tethering is a state only, with
  no attach UI. Storage has a capacity cap (6, or 10 with the storage
  rack) but no door animation.
- Suit accent is a stored setting with a subtitle on change; there is
  no suit prop in the scene to tint, so the accent is not visible.
  Cabin layout presets move the table and stools only.
- The "no critical event during animations" director guard has nothing
  to hook: there are no scripted cutscene animations in this build.
  (Crew idle/glide/talk/react/wave clips exist, but no cutscenes.)
- Touch controls are included but unverified on a phone. Touch and
  mouse gestures are not remappable; the remap UI covers keyboard keys.
- No telemetry or statistics collection exists.
- Photo image files are saved only when a real viewport texture exists;
  headless runs save the log entry without a file. Whether the PNG
  files appear on a real run is only verifiable on a Mac.

## Animations and visible crew, 6 Dec 2026

`tools/generate_animations.gd` builds the saved library
`assets/animations/astronaut_library.res` (re-run it after editing the
poses). The rig is `scenes/npc/suit_rig.tscn` with
`scripts/npcs/suit_rig.gd`: helmet with visor and head inside, torso
with chest pack and backpack, shoulder/elbow and hip/knee pivots,
gloves, boots, per-crew accent colour and role patch. Clips:
idle_float (breathing, limb drift, head scan), glide (limbs trailing,
right arm reaching while moving between markers), talk (head turns to
the player, right-hand gestures), react (flinch on mishandling /
restricted-area reactions), wave (first greeting). `npc.gd` drives the
state machine: idle, glide while moving, talk while dialogue is open,
react on the reaction hook, wave on first greeting, facing the player
while talking. Two schedule markers per crew member (12 markers, 6
crew) let schedules glide them across the deck. First-person arms
(`scripts/player/player_suit.gd`, camera layer 2 only) and legs/boots
(`scripts/player/player_legs.gd`) use the same suit construction; the
full external suit (`ExternalSuit` in `main.gd`, layer 3 only) shows
in nose/station/arm camera views. One suited EVA worker
(`EVAWorker`, not an NPC, no dialogue) works at the satellite
worksite. Deck fill light and double-sided interior materials were
added so the crew read inside the deck. Screenshots 05 (social deck)
and 06 (EVA worker) were added to `tools/render_shots.gd`.

## Motion capture, 7 Dec 2026

Four clips (`glide`, `talk`, `react`, `wave`) plus a new
`reach_inspect` clip are baked from real motion-capture data, not
hand-posed. Source: Bandai Namco Research Motion Dataset 1, fetched as
individual BVH files from the official repository
(`github.com/BandaiNamcoResearchInc/Bandai-Namco-Research-Motiondataset`),
normal style only: `byebye` (wave), `respond` (talk), `guide`
(reach_inspect), `walk-back` (react), `walk` (glide). The dataset is
licensed **CC BY-NC 4.0** (non-commercial, attribution required);
commercial use needs separate permission. Citation: Kobayashi et al.
2023, arXiv:2306.08861. Full attribution, the clip list and the
modification note are in `tools/mocap_sources/MANIFEST.md`; the
unmodified BVH files are kept in `tools/mocap_sources/`.

Baking: `tools/bake_mocap.py` (stdlib only, text parsing only) computes
recorded global joint orientations from the BVH (rotation order
Rz*Rx*Ry, verified against the data) and bakes the local pivot
rotations that reproduce them, aligned so BVH frame 0 equals the rig
neutral pose, with BVH-to-Godot axes converted (BVH faces +Z, the rig
faces -Z). Zero-G adaptation: root translation stripped, leg motion
damped to 20% so legs trail instead of walking, pelvis damped to 50%.
`tools/generate_animations.gd` merges the baked tracks
(`tools/mocap_sources/mocap_poses.json`) into the saved library,
replacing the procedural clips of the same names. `idle_float` stays
procedural: the dataset has no idle clip. The EVA worker plays
`reach_inspect` on a loop. Screenshot 07 (`07_mocap_midpose.png`)
freezes the baked wave clip mid-gesture. The motion is real recorded
movement on primitive geometry; it does not make the suits look
realistic.

Verification after this pass (Cycle 2, Fix B, 7 Dec 2026), same
commands as before: headless import exit 0, 0 script/parse errors;
harness 128 passed, 0 failed (115 Cycle 1 checks plus 13 Cycle 2 UI
checks); UI drives on scratch copies under Xvfb with real injected
mouse/keyboard events, screenshots in `council/fixB/`; Linux export
rebuilt (`orbit-zero.x86_64` 73,519,416 bytes + `orbit-zero.pck`
2,498,160 bytes), smoke-launched under Xvfb for 30 seconds without
crashing, with zero missing-audio warnings in the exported log (the
audio manager now loads the imported streams; only the VM's
no-audio-hardware ALSA fallback lines appear). Harness exit shows 11
ObjectDB instances leaked on the final run (the count varies by run;
the checks create probe nodes and it does not affect the game).
macOS and Windows presets untested. The Cycle 1 section below keeps
its own 115-check figure as that cycle's measurement. What still
looks unfinished in the software renders is unchanged: flat/toy-like
geometry and blotchy generated textures; nothing here is judged
realistic.

Verification after this pass (Cycle 3, Fix C visual/art, 7 Dec 2026),
same commands as before: headless import exit 0, 0 script/parse
errors; harness 142 passed, 0 failed (115 Cycle 1 checks plus 13
Cycle 2 UI checks plus 14 Cycle 3 visual checks); all 7 verification
screenshots re-rendered and 8 new genuine-viewpoint shots added in
`council/fixC/` (deck entry, conversation at 2 m, pilot-seat window,
station approach, cargo close, EVA worker close, deck wall closeup,
payload bay). The deck floor, board, light strip, suits, window,
Earth shader, stars, and colliders were fixed procedurally with no
downloaded assets; the renders still show flat toy-like geometry,
capsule limbs, and a tether and work platform that do not read as
connected in the EVA close-up. Frame rate and the Forward+ look on a
real GPU remain for Vatsal to judge on his Mac.

Verification after this pass (Council Cycle 2, second fix cycle,
Fix D, 7 Dec 2026), same commands as before: headless import exit 0,
0 script/parse errors; harness 157 passed, 0 failed (115 Cycle 1
checks plus 13 Cycle 2 UI checks plus 14 Cycle 3 visual checks plus
15 second-cycle checks; no existing check deleted or weakened). The
12 re-judge items were fixed: the delivery drop loophole (flag
cleared on release plus a possession anchor), the unreachable
comms console, the `tether_taut` signal error, mirrored diegetic
labels (flipped after renders from the player side, with the full
label audit), the seat-position pale bar and screen overlap,
docking-readout gating inside the deck, the airlock helmet/hose and
the stray target marker, the checklist text (now a readable quad
panel) and bunk bedding, named eat/suit prompts, the EVA worker,
tether, module mount and platform braces, and the folded parked
arm. The suit face in the visor is partial: visible at close range
in a software render, subtle at conversation distance. The NB-1,
NB-2, NB-3, and V22 cases were driven on a scratch copy under Xvfb;
proof screenshots in `council/fixD/`. The renders still show flat
toy-like geometry; nothing here is judged realistic.

Verification after this pass (Milestone M1, art pipeline,
7 Dec 2026), same commands as before: headless import exit 0,
0 script/parse errors; harness 166 passed, 0 failed (157 before
M1 plus 9 new M1 checks; no existing check deleted or
weakened). The art pipeline was replaced procedurally with no
downloaded assets: regenerated PBR textures (short low-contrast
scuffs instead of long diagonal dashes, finer hull plate grid,
new solar-cell and gold-foil texture sets), finer Earth shader
detail (elevation-graded land, thinner broken clouds, coastal
shelf, distance-faded city lights), a runtime detail builder
(`scripts/world/art_detail.gd`) adding visual-only layered
geometry to every location (vents, ribs, panels, cable runs,
light fixtures, ring pods and trusses, deck props, console
content, hull bands, work deck), slimmer suit packs with an
opaque helmet shell so the face sits in its opening, and
lighting trims. All 15 screenshots (7 in `verification/`, 8 in
`council/fixC/`) were re-rendered under Xvfb/OpenGL3 and viewed
by the M1 agent; the first render exposed a floating foil band
and bus boxes at the satellite worksite, a two-tone hauler hull,
and a skin-coloured-ball helmet, all fixed and re-rendered.
What still looks toy-like: primitive geometry, capsule limbs,
ball gloves, a procedural Earth with no recognisable geography,
and a station silhouette that still reads as boxes plus a ring.
Frame rate and the Forward+ look on a real GPU remain for
Vatsal to judge on his Mac. See `MILESTONES.md` for the M1
record and remaining limits.

## What was verified on the build machine

Godot 4.7.2-stable, headless, on a Linux VM with no GPU. Verified
6 Dec 2026, after the realism repair pass and the Phase 2 gap
implementation:

- `godot --headless --import` completes with exit 0 and no script errors.
  Command: `tools/Godot_v4.7.2-stable_linux.x86_64 --headless --import
  --quit --path godot`, run from `orbit-zero-game/`. Re-run after Phase 2
  with the same result.
- A shipped harness, `tests/harness.gd`, runs 166 checks, 0 failures
  (115 Cycle 1 checks plus 13 Cycle 2 UI checks plus 14 Cycle 3
  visual checks plus 15 second-cycle checks plus 9 Milestone M1
  art checks; the current count as re-measured 7 Dec 2026 — the
  Cycle 1 section below keeps its own 115 figure as that cycle's
  measurement).
  Command: `tools/Godot_v4.7.2-stable_linux.x86_64 --headless --script
  res://tests/harness.gd`, run from `godot/`. It drives the real
  systems: spawn inside the cabin, 6DoF thrust in all six axes,
  rotation without velocity change, push-off, handrails, grab and
  release momentum, secure mount hold and freeze, switch state change,
  mission step advance, save then load restoring credits, airlock
  depressurise / hatch in vacuum / repressurise, EVA refused unprepped,
  EVA start with oxygen depletion, EVA end, docking capture ready and
  capture flag, NPC dialogue, Earth sun direction and atmosphere shell,
  NAV/SYSTEMS screens clear of the window, photo added to the log,
  Earth in the spawn camera frustum, rotation on all axes, mission
  step state surviving save and load, upgrade purchase and the
  storage, EVA tether and docking-skill effects, skill award on
  mission completion, trust changes and an NPC reactivity line, hoop
  scoring, derelict log reading, cabin exercise and eat buffs,
  high-contrast warning marker, seated mode and rotation speed
  settings, control remapping, event power effect and comms-upgrade
  skip, fuel travel cost and refuel, external camera cycling, arm IK
  reaching a target, station interior enclosure, the EVA/station
  transit sequence, distance-driven world tiers, storage store, and
  screen text present, HUD bottom-left anchoring, warning marker,
  dialogue choice count, remap keys and conflict handling, suit
  capacity readout, audio streams loaded, docking low-speed
  damping, subtitle queue, display names, tablet objectives,
  centred map, locked board rows, and First Shift gates. During the Phase 2 run two harness issues were
  found and fixed: a duplicated screens check (removed) and a station
  marker check that ignored the station's rail drift (now measured
  against the station node's actual position). A headless photo-save
  error (null viewport texture) was fixed by skipping file saving
  when the display server is headless. One warning remains at exit:
  11 ObjectDB instances leaked when the harness quits mid-scene on
  the final Cycle 2 run (the count varies by run). It does not
  affect the game.
- Engine renders were captured under Xvfb with the OpenGL 3 driver
  (software rendering, Mesa llvmpipe) by `tools/render_shots.gd`.
  Command: `xvfb-run -a --server-args="-screen 0 1280x720x24"
  tools/Godot_v4.7.2-stable_linux.x86_64 --path godot
  --rendering-driver opengl3 --script res://tools/render_shots.gd`,
  run from `orbit-zero-game/`. Seven screenshots are in
  `../verification/` (flight deck, Earth window, Earth close-up,
  station, crew social deck, EVA worker, mocap mid-pose) and eight
  genuine-viewpoint shots are in `../council/fixC/` (deck entry,
  conversation, pilot-seat window, station approach, cargo close,
  EVA worker close, deck wall closeup, payload bay).
  They prove the geometry, lighting, HUD and Earth shader render. They
  do not prove the game looks realistic.
- Linux export built 6 Dec 2026: `tools/Godot_v4.7.2-stable_linux.x86_64
  --headless --path godot --export-release "Linux"
  ../orbit-zero-builds/linux/orbit-zero.x86_64`. Output:
  `../orbit-zero-builds/linux/orbit-zero.x86_64` (71 MB) plus
  `orbit-zero.pck` (1.6 MB). Export templates were downloaded from the
  official Godot source only (godot-builds 4.7.2-stable release); the
  Linux release and debug templates were extracted to
  `~/.local/share/godot/export_templates/4.7.2.stable/`. The exported
  binary was smoke-launched under Xvfb for 25 seconds with the OpenGL 3
  driver and ran without crashing. It was not played through. The macOS
  and Windows presets in `export_presets.cfg` are untested. Re-exported
  after Phase 2 with the same command (output dir created first):
  `orbit-zero.x86_64` 73,519,416 bytes, `orbit-zero.pck` 1,933,020 bytes,
  and smoke-launched under Xvfb without crashing (audio-driver warnings
  only). It was not played through.

## Realism repair pass, 6 Dec 2026

What changed, and why:

- Earth window: the nose cap cone was covering the window from outside,
  so the window showed the cone's flat end as a grey oval. The nose cap
  was lowered to the underside of the nose (`shuttle_interior.tscn`),
  Earth was moved closer (`EARTH_POS` in `scripts/main.gd`), the Earth
  shader got sharper continents, deeper oceans, fewer clouds and a
  stronger atmosphere rim, and a separate atmosphere shell was added
  (`assets/shaders/atmosphere.gdshader`, `scenes/earth.tscn`). Earth
  is now visible through the window with blue oceans, clouds and rim.
- Flight deck: hull texture recoloured cooler with stronger panel seams
  and normals (`tools/generate_textures.py`, regenerated textures);
  ambient light cooled and dimmed, sun energy up, a blue earthshine
  light added from the window direction, the flight deck omni light
  given shadows, window glass made clearer, ceiling changed to dark
  metal (`shuttle_interior.tscn`). NAV/SYSTEMS screens were moved off
  the consoles to the front wall beside the window, angled toward the
  pilot, with centred, smaller Label3D text
  (`scripts/shuttle/screen_display.gd`), after two earlier positions
  proved unreadable (on the window, then hidden behind the seat backs).
- Station: ring reduced to fit its spokes, hull and label textures
  applied, window light strips and a docking beacon added, and the six
  crew markers moved onto a social deck attached to the social module
  instead of floating in open space (`scenes/world/station.tscn`).
  NPC nameplates now hide beyond 15 m (`scripts/npcs/npc.gd`) so they
  do not float over the station at docking range. The docking readout
  moved to its own top-centre HUD label (`scenes/ui/hud.tscn`,
  `scripts/ui/hud.gd`, `scripts/main.gd`) so it no longer overwrites
  the interact prompt.
- Verification tooling shipped: `tests/harness.gd` and
  `tools/render_shots.gd` (see above).

What still looks unfinished in the software renders: the wall panels
still show large soft beige-grey blotches from the generated hull
texture; the station's camera-facing side is dark and one solar panel
reads as detached from its angle; Earth landmasses are one blobby
continent shape, not recognisable coastlines. None of this is judged
realistic; only Vatsal can judge on his Mac with a real GPU.

## Phase 2 gap implementation, 6 Dec 2026

`GAP_AUDIT.md` in this folder is the docs-vs-code audit (Docs 01-18,
DECISIONS_AND_OPEN_QUESTIONS.md, GLOSSARY.md). Before Phase 2 it had
129 rows: 52 Implemented, 44 Partial, 27 Missing, 6 Excluded.
After Phase 2: 104 Implemented, 17 Partial, 2 Missing, 6 Excluded.
The excluded rows are multiplayer, VR, the inspection vehicle, future
vehicles, expansion regions, and Docs 19-21 (research, not features).
What was added:

- Persistence: mission step state survives Continue; the save system
  scans the whole physics-object scene on save and restores states and
  transforms on load; messages, fuel and the new settings persist.
- Skills, trust and gating: mission completion awards the matching
  skill track; trust changes through dialogue help, mission completion
  and mishandling; the mission board gates jobs by unlock flags and
  minimum reputation.
- Upgrades with real effects, buyable from the mission board:
  storage capacity, EVA tether length and oxygen, docking assist
  skill effect, photo framing limit, one-press module replacement
  with the tool kit, brighter nav-display route lines and a
  relative-motion readout, science bonus credits, comms upgrade
  skipping the delayed-radio event, arm camera view.
- Cabin activities: eat, drink, rest, exercise (with an exercise bike
  prop), organise storage, music on/off, recordings, patch, cabin
  layout presets and suit accent, driven by `data/activities.json`.
  Buffs affect thrust acceleration and oxygen depletion.
- Photo album: photos save a PNG file when a real viewport texture
  exists, and the tablet Photos tab shows real thumbnails with a
  colour-swatch fallback. Photo objectives need the target in frame.
- Accessibility: high-contrast prompts with a `[!]` warning marker,
  seated/standing camera height, orientation stabilisation, rotation
  speed slider, and a working control remap UI in the tablet Settings
  tab (keyboard keys; bindings persist in the save).
- Missions and activities: four new missions (camera calibration,
  navigation practice, salvage run, rescue/recovery); generic
  inspect/repair/use/calibrate/custom objective completion through
  interactable targets; hoop scoring; three readable derelict logs;
  deliver-to-person and deliver-to-place objectives; suit prep and
  airlock-exit objectives; fragile cargo that damages on hard impact
  and cuts the delivery reward.
- NPC reactivity: restricted-area, mishandling, help, completion, late
  return and discovery reactions, with trust changes.
- Dynamic events: real world effects (unsecured toolbox, drifting food
  packet, station power outage with dimmed window strips, failed
  module, moved science kit) and director guards for the tutorial,
  travelling and reduced motion.
- Vehicles and travel: fuel cost per route, refuel at the station pump,
  cargo prep bonus, switch maintenance clearing a failed module,
  vehicle status in the travel picker, external cameras (nose,
  station, arm), and a station directory on the mission board.
- Station interior: an enclosed social deck the player can walk in,
  reached by the scripted hatch transit; a station directory and
  optional waypoint route lines on the tablet map.
- Robotic arm: CCD inverse kinematics for guided payload handling.
- Audio: velcro, suit breathing loop (exterior ambience only) and a
  sparse music loop (interior only, when enabled), generated by
  `tools/generate_audio.py`.

What remains Partial or Missing is listed in GAP_AUDIT.md and in
"What is stubbed or simplified" above. NOT VERIFIED HERE: the Doc 01.8
success criteria, playtest item 13 (15 minutes without constant
prompts), performance profiling, and photo file saving on a real run.
Only Vatsal can verify those, on his Mac.

## Council Cycle 1 fixes (Fix A: systems and story), 7 Dec 2026

A council review against Docs 07, 09, 10, 11 and 12 found the story
and systems gaps below. Fix A (this cycle) fixed the code and data
side; board/tablet display work belongs to Fix B and scene colliders
to Fix C, so display and collider claims are theirs, not here. No new
story threads, locations, or missions were invented.

What changed:

- Mission Control radio: the flight-deck comms console now talks to
  Mission Control and completes the radio-talk objective with the
  discovery line. Talking to crew never advances it. A
  `radio_talk_mission_control()` hook exists for the tablet radio
  option (Fix B display).
- Unlock chain: the Doc 09 chain in `data/missions.json` is now
  honoured end to end (station arrival unlocks payload delivery and
  side jobs, and so on to the signal). Reputation-gated jobs appear
  when the gate is met.
- Follow-ups: every mission's follow-up text now shows as a subtitle
  spoken by the attributed NPC and is stored as a persistent tablet
  message.
- Chapters: Doc 09 chapter titles are in data, a banner names the
  chapter on the first mission from it, and the board/tablet can
  label chapters from the same titles.
- Discovery lines are gated on actual reporting, delivered once on
  the next talk or deck return, with no raw id suffix.
- The Unusual Signal decision is implemented: tell everyone, tell
  Okafor only, or log quietly, each with its own follow-up and a
  stored flag. The signal beginning after Lost Cargo (follow-up,
  Haddad line, radio message) is wired.
- Chapter 4 complications are real mid-mission beats: a debris
  warning plus a conflicting priority in Lost Cargo, and a pod
  power failure with visible drift in Rescue Recovery.
- Equipment is granted on mission acceptance and announced; optional
  objectives are skipped on advance and pay their bonus when done.
  Trust thresholds have visible effects (Reyes access, Park
  equipment effect). Completion reactions go to the mission giver.
  A Loose End is announced with accept/decline, never silently
  auto-started, and starting a mission never silently overwrites
  another.
- Sunrise is a real window: a 180 second cycle, the first 45 seconds
  a sunrise pass named in the HUD comms line. The sunrise photo only
  counts inside it.
- Wording slips fixed (Kestrel Hauler vs KESTREL-2, salvage standing
  gate, tablet check, Chen handover, "Mission Control" wording).
  Rescue occupant and derelict vessel are named; already-read logs
  count; discoveries are recorded for the Discoveries view. NPC job
  offers filter the board to that NPC's jobs (Chen never opens an
  empty jobs board). Player introduction, the gated Reyes recording,
  and a campaign-close line after Unusual Signal are in.
- Board Close no longer softlocks: closing restores play, the
  player, and the HUD. Completed missions show Completed and cannot
  be re-accepted for full reward (repeatable side jobs stay
  re-acceptable). The module interaction works through the ray path
  and a proximity fallback on EVA; the hatch returns the player to
  the shuttle through the panel or proximity. Talk respects aim
  (facing fallback only). T works while holding, and
  mission-critical held objects are never silently stored.
- Docking: wider assisted capture cone, approach capture when facing
  the port, a visible alignment indicator, live-position reach
  targets with a 20 m approach volume, and a latch so a capture made
  before its objective is current is not wasted.
- Fuel: charged only for travel undertaken, cost shown before
  deducting, charged once on arrival, unknown destinations rejected
  before any charge. Refuel works at the pump and through the
  comms console while docked at the station.
- Robotic arm: T near the arm base activates it; the arm aims at the
  nearest payload and T grabs/releases. Advanced docking is reachable
  through a new Advanced Docking upgrade (100 credits, requires
  Station Arrival) or the `docking_advanced` flag; assisted stays
  the default.
- First Shift now teaches suit prep, EVA exit/return, nav cost, and
  practice docking through tutorial objectives.
- Events: all 9 produce a visible or audible world change, and never
  corrupt held, secured, or stored objects. Deliveries require the
  parcel held or carried. Quit-mid-travel restores the route on
  Continue. Pause Load performs the full restore. Save compatibility
  policy: v1 loads; missing/v0 saves migrate preserving absent
  keys (a minimal save never grants 150 credits); future versions
  are rejected and backed up, GameState untouched. Session state
  fully resets on quit-to-title and New Game. Objectives complete
  only when current. Save happens on quit-to-title and on mission
  completion. Fragile objects connect their impact signal in
  `_ready`. The station no longer rail-drifts. O2 depletion fails
  an EVA mission and returning inside restarts it at the checkpoint;
  O2-EMPTY stays warned on the HUD with a live tether length.
  Mishandling always costs trust.

Remaining limits from this cycle: quitting the application from the
title screen itself does not save (title screen not owned by Fix A);
there is no pause-menu restart button (recovery restart is automatic
on returning inside); the fragile damage threshold was not retuned;
HUD text can overlap (objective / comms / docking lines) — display
work for Fix B. A Cycle 1 regression found and fixed during
playthrough verification: the EVA frame update read the controller's
`tether_taut` signal as a property and errored every frame while on
EVA; it now reads the GameState flag.

Verification: headless import exit 0, 0 script/parse errors; harness
115 passed, 0 failed (36 new Cycle 1 checks; the two fuel checks were
updated to the charge-on-arrival rule under the same names).
Playthrough on a scratch copy under Xvfb: all 21 missions accepted
through the board in Doc 09 order and completed through the game's
handlers, 0 fallbacks on the final run, including save/Continue,
quit-mid-travel, pause Load, EVA, docking, and arm paths. Screenshots
in `council/fixA/`. The driver teleports between objectives rather
than flying the 400 m legs in real time; flying, docking feel, and
real-player use of the module collider still need a human run.

## What only Vatsal can verify on his Mac

- Realism: textures, lighting, materials and the overall look on a real
  display with a GPU. The build machine renders in software, so colours
  and detail there are not the final word.
- Frame rate, Forward+ rendering, SDFGI, shadows and glow on Apple
  silicon.
- Mouse and keyboard feel, and touch controls on a phone.
- macOS and Windows exports. A Linux export was built and smoke-launched
  on the build machine (see above); the macOS and Windows presets in
  `export_presets.cfg` are untested.

## Project layout

- `project.godot`: project settings, InputMap, autoloads (GameState,
  SaveSystem, AudioManager, MissionManager, EventDirector), Jolt physics.
- `scenes/`: main scene, shuttle interior, player, NPCs, world locations,
  UI scenes, Earth.
- `scripts/`: player controller, physics, missions, NPCs, EVA, docking,
  UI, audio, save system, materials.
- `data/`: missions, NPCs, events, upgrades, physics objects, controls,
  all JSON. Content is data driven, not hard coded one-offs.
- `assets/textures/`: PNG textures generated by `tools/generate_textures.py`
  (seeded, reproducible). No downloaded textures.
- `assets/audio/`: WAV files generated by `tools/generate_audio.py`.
  No downloaded audio.
- `assets/shaders/`: Earth and stars shaders, written for this project.
- `tools/`: texture and audio generation scripts, and the Godot editor
  binary used on the build machine.
- `CONTRACTS.md`: the integration contracts the modules were built to
  (input names, collision layers, world coordinates, save format).

## Reproducing the textures and audio

```sh
python3 tools/generate_textures.py
python3 tools/generate_audio.py
```

Both scripts are in the repo and need no network access.

## Credits

Built from the ORBIT ZERO design documentation supplied by Vatsal
Vaghasiya. All code, geometry, textures, shaders and audio in this project
were written or generated for this project. No external models, textures
or audio were downloaded or copied.
