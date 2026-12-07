# Milestones — ORBIT ZERO (Godot 4.7.2)

Milestones M1–M8 are done one at a time, in order, each verified and
pushed on its own. This file records what each milestone changed,
the evidence that was actually run, and the limits that remain.
Nothing here calls the game realistic or finished.

## M1 — Art pipeline: replace primitive-looking geometry / art (7 Dec 2026)

Scope (from the milestone brief): a consistent spacecraft art
direction across the shuttle interior, flight deck, station deck,
satellite worksite, and suits. Layered geometry, believable
proportions, detailed PBR materials, proper lighting. No gameplay
systems, missions, or controls changed. No new locations or
missions. Multiplayer and VR stay excluded. No downloaded models,
textures, or animations. The Bandai BVH mocap data was not touched.

Art direction (Doc 15.1–15.3): grounded, cinematic, tactile.
Restrained colours, practical spacecraft materials, no neon.
Walls read as panels with fasteners, vents, ribs and cable runs;
exteriors read as structure with pods, trusses, guides and beacons;
suits read as layered equipment (shell, tanks, gauges, cuffs,
straps) rather than one flat colour per part.

### What changed (files)

- `tools/generate_textures.py` — regenerated all procedural PBR
  textures. The old `scratches()` drew long high-contrast diagonal
  dashes into the albedo AND the height map, which is why walls
  showed floating white/black streaks. It now draws short (4–12 px),
  axis-aligned, low-contrast scuffs, albedo only. `hull_worn` is a
  finer 4×4 welded-plate grid with square fasteners; `hull_painted`
  keeps its 6×6 panel grid with softer seams; normals are softer
  (strength 1.0 instead of 2.0). Two new texture sets:
  `solar_cell` (cell grid with bus lines) and `foil_gold`
  (crinkled gold insulation foil).
- `godot/assets/textures/*.png` — regenerated PNGs from the script
  above (36 files; no downloaded assets). New: `solar_cell_*`,
  `foil_gold_*` (each albedo + roughness + normal). The Godot
  `.import` files for the new textures are generated on import.
- `godot/assets/shaders/earth.gdshader` — finer coastlines
  (ridged high-frequency term, sharper land threshold), land
  graded by elevation (green lowlands, brown high ground, pale
  rock) instead of one mustard tone, a shallow coastal shelf,
  stretched thinner cloud streaks broken by a high-frequency
  term, softer terminator, and city lights faded out with
  distance so they no longer speckle the whole disc from
  station range.
- `godot/scripts/materials/materials.gd` — `hull_painted` /
  `hull_worn` now tile 2× with lower metallic (0.12 / 0.25) and
  softer normals (0.5); `metal_floor` metallic 0.70. New:
  `solar_cell()`, `foil_gold()`, `suit_shell()` (textured suit
  weave), `flat()` / `emissive()` cached detail materials, and
  `hull_worn_cargo()` (near-zero metallic for the hauler hull,
  which mirrored the sky into a hard dark-blue/beige split).
- `godot/scripts/world/art_detail.gd` (new) — runtime detail
  builder, applied once from `scripts/main.gd` after every
  location loads. It adds visual-only `M1_*` MeshInstance3D
  children (no collision, no groups except the `m1_detail` count
  group, no node moves): wall vents/ribs/equipment panels/cable
  runs and ceiling light fixtures in the shuttle; console
  buttons/knobs as children of the sloped console tops; fabric
  back pads (front and rear) on the seat backs; bay tank, guide
  rails and rack netting; station ring habitat pods and truss
  segments, module face panels, docking-port guides/beacons,
  deck table props, seat backs/cushions, console screen content
  bars, hatch wheel, ceiling beams; cargo hull bands, spine/keel,
  container corrugation, nose ring/guides/beacon, nozzle liners;
  satellite work deck under the EVA worker, foil blanket on the
  bus, dish feed/struts; denser debris wreckage cluster with
  mast/cable/beacon; derelict breach ribs/cable/foil; work
  platform hoop struts, deck rails, console bars, under-deck
  braces. Solar arrays (station, hauler, satellite) now use the
  `solar_cell` texture. One cool fill light each at the station
  exterior, hauler, debris field, derelict and work platform, and
  one warm fill in the shuttle middeck bunk corner. Existing
  nodes were not moved, except no node at all: the EVA tether,
  foothold plate, robotic arm, NPC markers, mission objects and
  all colliders keep their exact positions.
- `godot/scripts/npcs/suit_rig.gd` + `godot/scenes/npc/suit_rig.tscn`
  — suits: chest pack slimmed (0.28→0.22 m wide) and returned
  to the grey pack material (it was coloured with the crew
  accent, which made it read as an orange signboard); backpack
  slimmed (0.44→0.38 m) with two oxygen tanks and a handle;
  patch backing slimmed and labels smaller so role words fit;
  helmet shell made opaque white and shifted slightly back so
  the face sits in its opening (it previously showed through a
  tinted sphere as a skin-coloured ball); visor kept as the
  translucent gold visor the harness requires (alpha 0.38) with
  less gold emission wash; eyes larger and proud of the head,
  nose/brows added; textured suit shell on torso and limbs;
  chest gauge/status lights/dial, shoulder pads, elbow rings,
  cuffs, finger blocks, knee pads, boot toes/soles, hip pouches.
  No pivots, animation tracks, or colliders touched; the mocap
  clips and the Bandai data are untouched.
- `godot/scenes/shuttle_interior.tscn` — lighting only: flight
  deck omni 1.4→1.15, payload bay omni 1.8→1.5, ambient energy
  0.35→0.45. No node moved.
- `godot/scenes/world/station.tscn` — light-strip emission
  1.6→1.2 (less blown-out). No node moved.
- `godot/tests/harness.gd` — 9 new M1 checks, no existing check
  deleted or weakened (see Evidence).

### Evidence (all run by the M1 agent, 7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors
  (`Godot_v4.7.2-stable_linux.x86_64 --headless --import`).
- Harness: **166 passed, 0 failed** (157 before M1 + 9 new:
  `m1_detail_nodes_present`, `m1_detail_every_location`,
  `m1_materials_textured`, `m1_suit_packs_slim`,
  `m1_chest_pack_not_accent`, `m1_earth_fine_detail`,
  `m1_texture_no_bright_dashes`, `m1_station_ring_pods`,
  `m1_worksite_deck`).
- Screenshots: `tools/render_shots.gd` re-run under Xvfb /
  OpenGL3 three times, all 15 shots err=0 each time (7 in
  `verification/`, 8 in `council/fixC/`), every shot in the
  first two renders viewed by the M1 agent, and the fixed
  shots (helmet, EVA worksite, cargo, station approach)
  re-viewed in the final render. The first render exposed
  three M1 regressions, which were fixed and re-rendered: a
  gold foil band and two bus-face boxes floated off the
  satellite bus (removed), the hauler hull still split
  two-tone (reduced with the near-matte hull material and a
  stronger warm fill light above the hull; a sun/earthshine
  terminator across the cylinder remains, and is physically
  plausible), and the helmet still read as a skin-coloured
  ball (fixed with the opaque shell). The second render
  confirmed the helmet and EVA fixes; the third confirmed
  the cargo fill and the Earth city-light distance fade.
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,736,576 bytes (7 Dec 2026). The export
  ran 25 seconds under Xvfb without crashing (audio warnings
  only, no GPU on the VM), stopped by timeout; it was not
  played through, and macOS/Windows presets remain untested.

### Remaining limits (seen in the M1 agent's own screenshot check)

- Still toy-like overall: primitive-based geometry, capsule
  limbs, ball gloves, boxy seats and modules. Nothing here is
  judged realistic; only Vatsal on his Mac with a real GPU can
  judge the Forward+ look and frame rate.
- Earth: continents are now multiple and elevation-graded, but
  coastlines are still procedural noise, not recognisable
  geography; faint horizontal shader banding is visible in the
  close-up under software rendering; clouds are now very thin.
- Station: from the approach angle the ring still dominates
  and the modules still read as beige boxes; the camera-facing
  side is dark. Ring pods and lit windows help; the silhouette
  is still simple.
- Suits: the face is a hint (eyes/brows/mouth under the gold
  visor), not a readable face at conversation distance; limbs
  are still capsules and gloves are still balls. Astronaut
  fidelity (faces, hands, walk) belongs to M2.
- Flight deck: seat backs are still flat slabs from behind
  (fabric pads help from the front); the NAV/SYSTEMS screen
  text is still clipped at the edges (pre-existing screen
  rendering, not M1 scope); Earth still sits low/small in the
  window from the pilot seat.
- Cargo vehicle: the hull split is reduced but the cylinder
  is still a smooth tube with flat containers; the end-on view
  is better (nose ring, guides, beacon) but still simple.
- EVA worksite: the worker now stands on a visible work deck
  over the panel, which reads better from the close-up angle
  but still overlaps the solar panel in plan view; the bus is
  still a plain cylinder with a foil cap.
- GAP_AUDIT.md: M1 changed no requirement status. Doc 15.1/15.2
  stays Partial (distinct station interiors in the plural, and
  straps, are still only partly covered) and 15.6 stays Partial
  (no cinematic moments). A mechanical recount of the audit
  body's status cells gives 167 cells, not the curated 136-row
  figure carried in the audit; the headline counts were left
  unchanged rather than overwritten with a differently-defined
  recount. See the "After Milestone M1" appendix in GAP_AUDIT.md.

## M2 — Astronaut models and animation (7 Dec 2026)

Scope (from the milestone brief): rebuild the crew suits so they
read as people at conversation/talk distance, improve blending
between the baked mocap clips and the procedural idle_float, and
give the EVA worker at the satellite worksite the same treatment.
No M3–M8 work. No external downloads. No pivot or animation-track
changes, so no mocap re-bake was needed. Multiplayer and VR stay
excluded. Fictional names only.

### What changed (files)

- `godot/scripts/npcs/suit_rig.gd` — all M2 suit work, runtime
  detail on the existing pivots (the same code serves the six
  crew NPCs, the EVA worker, and the player's external suit):
  torso slimmed (0.54→0.50 m wide) with yoke, chest/belly plates
  and side panels; limbs rebuilt as tapered cylinders with
  segment rings, thigh pockets, shin guards and calf plates,
  replacing the capsule meshes (the old M1 finger/cuff and boot
  toe/sole boxes are hidden, not deleted, because the new glove
  and boot shapes replace them); gloves are a palm with four
  fingers, a thumb and an accent cuff, not spheres; boots have
  toe cap, heel, sole, ankle cuff and accent band; hip/knee
  joint spheres flattened so they no longer read as balls at
  the knees. Backpack/PLSS: tank caps and bands, control box
  with dial and three status lights, antenna with tip lamp,
  side pouches, vent grille, on top of the M1 tanks/handle.
  Chest pack: unchanged slim grey M1 box (0.22 m, no wider
  stack); only face detail added (gauge needle, knob, label
  strip, two buttons). Face: sclera + pupil eyes (larger, proud
  of the head), larger nose/brows/mouth, chin; visor kept gold
  but subtler (alpha 0.38→0.28, emission 0.15→0.08, flatter
  bubble); the visor frame was a horizontal torus slicing the
  face at eye level and is now a vertical, shrunk, flattened,
  light-coloured ring hugging the helmet rim; the helmet stripe
  was lowered onto the helmet shell. A first version doubled
  the role patch (a name tape over the front patch) and made
  the frame a detached black hoop; both were fixed and
  re-rendered before push. Accent parts (arm patches, glove
  cuffs, boot bands) share the crew accent material, and
  `set_accent`/`set_patch` update them, so all six crew keep
  distinct accents (Reyes, Okafor, Park, Novak, Haddad, Chen)
  and role patches (CMD/SCI/ENG/PILOT/LOG/NEW) from
  `data/npcs.json`; the EVA worker keeps its teal accent and
  EVA patch. New detail is put on the rig's mesh layer, so the
  external suit's detail does not leak into first-person view.
  Animation: `play_animation` now crossfades every state change
  (0.22 s general, 0.35 s out of the one-shot wave/react clips),
  recorded in `get_last_blend_seconds()`; `npc.gd` states are
  unchanged and drive the same five clips. No animation track,
  pivot position, or library file was touched:
  `assets/animations/astronaut_library.res` and
  `tools/mocap_sources/mocap_poses.json` are byte-identical to
  M1, and the bake self-check was not re-run because no pose
  was re-baked. No walk cycle was added (see limits).
- `godot/tests/harness.gd` — 8 new M2 checks, no existing check
  deleted or weakened (one new check was itself corrected
  during the run: it first demanded the animated Hips y equal
  its rest value exactly, but idle_float legitimately bobs it
  0.92–0.98 m; the check now tests the fixed Shoulder/Hip pivot
  positions exactly and Hips x/z plus its bob range).
- `godot/tools/render_shots.gd` — one new shot,
  `08_m2_face_close.png`: the same rig in idle pose, camera
  1.2 m in front at head height.
- `godot/MILESTONES.md` — this record. `GAP_AUDIT.md` was left
  untouched: no recount was performed for M2, and the open
  discrepancy (167 status cells counted mechanically vs the
  136-row headline) stays recorded as unresolved; neither
  count is quoted here as definitive.

### Evidence (all run by the M2 agent, 7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors
  (`Godot_v4.7.2-stable_linux.x86_64 --headless --import`).
- Harness: **174 passed, 0 failed** (166 before M2 + 8 new:
  `m2_suit_parts_per_crew`, `m2_face_hint_visible`,
  `m2_pack_detail_no_stack`, `m2_pivots_unchanged`,
  `m2_accents_distinct` (all 6 accents distinct, not just 3),
  `m2_role_patches`, `m2_animation_blends_wired`,
  `m2_eva_worker_suited`).
- Screenshots: `tools/render_shots.gd` re-run under Xvfb /
  OpenGL3 twice, all 16 shots err=0 each time (8 in
  `verification/`, 8 in `council/fixC/`), and the M2 agent
  viewed the fixed shots itself: `08_m2_face_close.png` (close
  crew shot), `fixc_02_conversation_2m.png` (social deck at
  conversation distance), `fixc_06_eva_worker_close.png` (EVA
  worker at the worksite), `07_mocap_midpose.png` and
  `05_crew_social_deck.png`.
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,750,592 bytes (7 Dec 2026). The export
  ran 25 seconds under Xvfb without crashing (Vulkan fell
  back to OpenGL3, ALSA audio warnings only, dummy audio
  driver, no GPU on the VM), stopped by timeout; it was not
  played through, and macOS/Windows presets remain untested
  and unbuildable here.

### Remaining limits (seen in the M2 agent's own screenshot check)

- Still toy-like overall: the torso is still a box slab with
  plates on it, limbs are still simple tapered cylinders, and
  the face is a hint (eyes/nose/brows/mouth under the gold
  visor), not a readable face. Nothing here is judged
  realistic; only Vatsal on his Mac with a real GPU can judge
  the Forward+ look and frame rate.
- No walk cycle: the glide clip is still the baked walk mocap
  with legs damped to 20% and translation stripped, so crew
  drift between markers without stepping. Recorded honestly
  as still open rather than faked; it belongs to later
  animation work, not to a claimed M2 walk.
- The EVA worker is still only resolvable as a suited figure
  with teal accents at the worksite camera distance; its M2
  detail (fingers, pack dial, face) is verified by the
  harness, not by that distant shot.
- The first-person viewmodel arms (`scripts/player/`) were not
  rebuilt: they are still capsules, parked out of frame when
  idle. The external suit, which shares this rig, did get
  the M2 rebuild.
- GAP_AUDIT.md headline counts remain unreconciled (see above).

## M3 — Zero-G movement feel (7 Dec 2026)

Scope (from the milestone brief): make zero-G movement feel right,
tested by actually playing the built game, not by harness checks
alone. Tune thrust, damping, brake, push-off, rotation, camera
lean, collision behaviour at walls/consoles/handrails, and
stopping precision. Fix every unclear or missing movement prompt.
No M4-M8 work. No new missions or locations. No redesign of
missions, NPCs, or the world. No external downloads. Multiplayer
and VR stay excluded. Fictional names only.

### What changed (files)

- `godot/scripts/player/player_controller.gd` — movement tuning
  and fixes, all driven by what the playtest showed:
  thrust/brake/auto-brake strengths are now exports (values
  unchanged: thrust 6.0, brake 8.0, auto-brake 3.0).
  Push-off grace (new, 2.0 s): after a push-off, auto-brake
  stays off for 2.0 s so a push-off can cross the cabin;
  before this, auto-brake at 3.0 m/s^2 killed a 3 m/s
  push-off within about 1.5 m. A brake press or any thrust
  input ends the grace early. Push-off now also fires just
  after bumping a surface: the last collision normal is kept
  for 0.35 s and used when the aim ray reads no wall, and a
  push-off never slows a faster outward drift (velocity
  becomes the normal times the larger of the impulse and the
  existing outward speed). The Space press that triggers a
  push-off no longer also adds upward thrust or cancels the
  grace in the same frame. Handrail axis: derived from the
  rail mesh/collider longest dimension instead of always
  assuming local +X, which pulled the player sideways on the
  Z-running shuttle rails. Handrail proximity now measures
  distance to the nearest point on the rail segment, not to
  its centre. Rail pull-in: while more than 0.4 m off the rail
  line, perpendicular velocity is eased toward the rail
  (capped 1.2 m/s); without this, a player holding the
  deck-left rail drifted into the flight-deck console corner
  and was deflected sideways. Handrail mode still requires
  empty hands by design: grabbing an object while riding a
  rail drops rail mode and free flight resumes.
- `godot/data/physics_objects.json` — spawn positions only.
  The toolbox sat in the spawn-to-flight-deck corridor and
  clipped the capsule shoulder, sliding forward thrust
  downward (measured: velocity (0, -0.53, -0.13) instead of
  (0, 0, -3) after 0.5 s). Toolbox moved from (0, 0.9, -1.4)
  to (-1.35, 0.9, -1.4); the equipment case grazed the same
  corridor and moved from (-0.2, 1.0, 1.4) to (0.9, 1.0, 1.4).
- `godot/scripts/main.gd` — movement prompts in `_aim_prompt`
  (no mission logic changed). Aiming at nothing now names the
  held-object actions, the nearest loose object in the grab
  cone, the brake key while drifting, and the handrail key
  when slow beside a rail; aiming at plain structure names
  push-off within 1.2 m of a wall, then the handrail, then
  brake. Previously these fell through to an empty prompt, so
  the movement keys were never named on screen. The HUD
  velocity call now passes the player basis and auto-brake
  state. The orientation readout now reads pitch from the
  camera instead of the body (see below).
- `godot/scripts/ui/hud.gd` — `set_velocity` now shows speed,
  drift direction relative to facing ("drifting forward/back/
  up/down/left/right", "Stopped"), and "Auto-brake on/off",
  replacing the raw world xyz components, which were
  unreadable while turning.
- `godot/scripts/ui/title_screen.gd` — controls help wording
  corrected: push-off is for a wall (not only while braced),
  stopping is "hold Brake", and the help now states the
  push-off grace and the hold-grab rail slide.
  `data/controls.json` was already accurate and unchanged.
- `godot/tests/harness.gd` — 12 new M3 checks (no existing
  check deleted or weakened): tuning bounds, push-off grace,
  auto-brake resume after grace, push-off from the wall ray,
  handrail axis, handrail traverse, handrail stop, throw adds
  speed, push-off prompt, handrail prompt, velocity readout,
  and orientation pitch (see below).
- `godot/tools/playtest_m3.gd` — shipped, re-runnable
  playtest driver (see Evidence). Temporary probe scripts
  used during diagnosis were deleted; this driver is kept.

### Tuning values, before and after

- thrust_accel: 6.0, unchanged. The playtest showed clean
  linear acceleration (0 to 3.0 m/s in 0.5 m/s steps per
  1/12 s), so no change was warranted.
- push_off_impulse: 3.0, unchanged. Wall push-off measured
  3.01 m/s in play.
- brake_strength: hardcoded 8.0, now an export at 8.0.
  Brake from 1.13 m/s stopped in 0.07 m / 0.15 s.
- auto_brake_strength: hardcoded 3.0, now an export at 3.0.
  Auto-brake from 3.0 m/s stopped in 1.48 m / 1.00 s.
- push_off_grace_seconds: none, now 2.0. This is the one
  behaviour change: push-offs used to die to auto-brake
  almost at once.
- handrail_pull_accel 4.0, handrail_max_speed 2.5, max_speed
  6.0, camera lean 0.04 rad: all unchanged for lack of
  contrary playtest evidence. Rail slide capped at 2.5 m/s
  in the empty-hands run; rotation speed and lean were left
  alone.

### Playtest (driven in the real built game)

Method: `tools/playtest_m3.gd` under Xvfb with the OpenGL3
driver, loading the real main scene and starting the game,
then driving only simulated input: `Input.action_press` /
`release` for thrust, brake, grab, throw, secure, push, and
up/down, plus `apply_mouse_look` deltas for turning. No
position teleports after the game's own spawn; every move
between waypoints was flown through the real controller by
a pulsed steer (face the waypoint, thrust when aligned,
brake to stop). Five runs were made: the first two exposed
driver bugs (concurrent steering coroutines, then a
frame-counting timeout) and the toolbox corridor block; the
last three runs (logs `/tmp/m3_playtest_fixed2.log`,
`fixed3.log`, `fixed5.log`) produced the numbers below.
Run 5 is the final driver; runs 2 and 3 contribute the
empty-hands rail proof and the airlock entry respectively,
as noted.

- Thrust and stopping (P1/P3): forward thrust from spawn is
  now straight (no toolbox deflection). Auto-brake stop
  from 3.00 m/s: 1.48 m in 1.00 s. Brake key from 1.13 m/s:
  0.07 m in 0.15 s.
- Free drift (P2, auto-brake off): 1.20 m/s kept 1.13 m/s
  after 2.0 s in the clear flight-deck-to-middeck lane
  (free-drift damping only). An earlier run's drift decayed
  to zero because the lane crossed the console corner; the
  clean lane shows the damping is honest.
- Push-off (P4): facing the front wall squarely, aim-ray
  wall distance 0.35 m, Space gave velocity (0, 0.2, 3.0),
  speed 3.01. Drift samples: 2.96 m/s at 0.5 s, 2.92 at
  1.0 s, then 0 at 1.5 s at the middeck table (4.1 m of
  travel). The grace itself is proven by the harness, not
  by a mid-drift toggle in play: every in-cabin push-off
  reaches furniture inside the 2.0 s grace, so no open
  stretch exists in the cabin to show the toggle. EVA and
  open-space grace behaviour is untested.
- Handrail (P5): run 2, empty hands: rail detected, axis
  (0, 0, -1) along the deck-left rail, slide velocities
  converged to pure -Z and capped at 2.50 m/s, pull-in
  cleared the console corner, slide ended at the front
  wall. Runs 4-5: the drifting toolbox sat at the rail, so
  the grab press snatched it mid-slide; rail mode dropped
  (empty-hands guard) and free thrust reached 2.94 m/s
  before the wall. That is the designed guard, not a cap
  failure.
- Grab, carry, throw, push (P6): grab picked the toolbox
  (the cone can pick a neighbour instead of the nearest
  object; the driver tracks the object actually held).
  Carrying at 1.88 m/s, release gave the object 1.81 m/s,
  matching the player's momentum. Re-grab and throw added
  about 0.65 m/s along the aim. Push added about 0.55 m/s
  along the aim. Secure and store were not observed in free
  play: the released object drifted out of the 3 m grab
  range before the driver's re-grab. They are covered by
  the pre-existing harness checks `secure_mount_hold`,
  `secure_mount_frozen`, and the storage check, which all
  still pass.
- Rotation (P8): turning while drifting left the velocity
  direction unchanged: direction dot 1.000, speed preserved
  (1.86 to 1.86 in run 5, 1.99 to 1.99 in run 2). Run 3
  showed dot 0.626 because the drift lane grazed the
  console corner mid-turn; that was a collision slide, not
  rotation redirecting velocity.
- Airlock (P9): run 3 entered the chamber (x 2.88, z 1.05,
  y 0.15) through the right-wall opening. Run 5 approached
  on a sloppy line (z drifted to 1.32) and grounded on the
  frame edge, sliding without snagging; the exit and return
  legs then completed. The opening is tight: a 0.3 m line
  error grounds the capsule on the frame.
- Payload bay (P10): descending with C from the middeck
  stops at y -0.45, capsule rest height on the floor top
  (y -1.30). The floor hatch is visual only; the bay is not
  reachable by movement. Pre-existing world geometry, out
  of M3 scope to redesign; recorded honestly.
- Prompts seen on screen during play: "F: grab Toolbox" at
  spawn, "Shift: brake to stop" while drifting, "Space:
  push off" at the wall, "F: hold handrail — W / S to slide
  along it" beside a rail, "G: throw | R: secure on a mount
  | T: store at the locker" while holding, plus the radio
  and rest prompts. The velocity readout showed "Stopped",
  "Auto-brake on/off", and drift direction legibly in the
  screenshots.
- Orientation readout fix, found while viewing the playtest
  screenshots: the middeck shot showed the player looking
  down at the payload-bay floor while the HUD read "Pitch
  -0". Pitch was read from the body's rotation.x, which is
  always 0 because pitch lives on the camera. It now reads
  the camera pitch, with a new harness check
  (`m3_orientation_pitch`) proving the number moves when
  the view pitches.

### Evidence (all run by the M3 agent, 7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors
  (`Godot_v4.7.2-stable_linux.x86_64 --headless --import`).
- Harness: **186 passed, 0 failed** (174 before M3 + 12
  new: `m3_tuning_bounds`, `m3_push_off_grace`,
  `m3_auto_brake_resumes`, `m3_push_off_wall_ray`,
  `m3_handrail_axis`, `m3_handrail_traverse`,
  `m3_handrail_stop`, `m3_throw_adds_speed`,
  `m3_prompt_push_off`, `m3_prompt_handrail`,
  `m3_velocity_readout`, `m3_orientation_pitch`).
- Screenshots: `tools/render_shots.gd` re-run under Xvfb /
  OpenGL3, all 16 shots err=0 (8 in `verification/`, 8 in
  `council/fixC/`), and the M3 agent viewed the movement
  shots itself: `01_flight_deck.png` (re-rendered flight
  deck), `m3_01_flight_deck.png`, `m3_02_handrail.png`,
  `m3_03_held_object.png`, `m3_04_middeck.png`. The m3
  handrail and held-object shots are dark (the playtest
  ended those phases facing the unlit front-left corner)
  but show the prompts and held state; `m3_05_airlock.png`
  is from the playtest run and shows the airlock mouth,
  and was not separately viewed. The one benign error in
  the render log is the VM's missing ALSA audio device
  (dummy driver fallback), also seen in earlier passes.
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,772,548 bytes (7 Dec 2026). The export
  ran 60 seconds under Xvfb without crashing (stopped by
  timeout; ALSA audio warnings only, dummy audio driver,
  no GPU on the VM); it was not played through, and
  macOS/Windows presets remain untested and unbuildable
  here.

### Remaining limits

- Payload bay unreachable by movement (solid floor
  collider, visual-only hatch). Needs a world change in a
  later milestone, not a movement tune.
- The 2.0 s push-off grace is harness-proven but has no
  open in-cabin stretch to demonstrate a mid-drift toggle;
  EVA grace behaviour is untested.
- The airlock opening is tight enough that a 0.3 m line
  error grounds the capsule on its frame edge. Verified
  only by the simulated-input driver, not by hand.
- Secure and store were not exercised in free play (see
  above); they rest on harness checks.
- Touch controls, gamepad, and frame-rate feel cannot be
  verified on this VM; they are for Vatsal on his Mac, by
  name, rather than claimed fixed here.
- Still no walk cycle, face is a hint, torso/limbs are
  primitive-based, and the first-person viewmodel arms are
  still capsules (carried from the M2 record). Visuals are
  not judged realistic; only Vatsal on his Mac with a real
  GPU can judge the Forward+ look and frame rate.
- GAP_AUDIT.md headline counts remain unreconciled (see
  above); M3 did not recount them.

## M4 — Shuttle interior detail (7 Dec 2026)

Scope (from the milestone brief): make the shuttle feel lived
in — storage, food/drink, laptop/tablet and readable screens,
photos/personal area, clothing/kit, switches and panels that
read, purposeful clutter — across the flight deck, middeck,
airlock, and payload bay as far as reachable. Everything added
is interactable or set dressing flush to existing colliders.
No new missions or locations. No M5–M8 work. No external
downloads. The first-person viewmodel arms were not rebuilt.
Multiplayer and VR stay excluded. Fictional names only. The
Bandai mocap attribution / CC BY-NC 4.0 record
(`godot/tools/mocap_sources/MANIFEST.md`) is untouched, and no
mocap file was touched.

### What changed (files)

- `godot/scripts/world/art_detail.gd` — all M4 shuttle detail,
  in the M1 runtime pattern (visual-only `M4_*` children in a
  new `m4_detail` group, 161 nodes; no existing node moved, no
  collider moved). Flight deck: wall headset with band, cups
  and mic boom; flight-manual pouch with flap, straps and a
  legible label; console-pedestal pouch with pen, datapad and
  a live-looking screen bar; overhead checklist card with
  rules; seat side pouches, a kneeboard on the right seat, and
  floor foot straps; a status strip on each console-top front
  edge, clear of the M1 button rows. Middeck: two photo prints
  inside the existing photo frames (horizon band + sun + a
  caption each: "FIRST FLIGHT", "STATION RING"), bunk kit (a
  book on the top bunk, sweater with strap, earbuds case,
  water pouch clipped to the bunk frame, a blanket roll and
  paperback on the lower bunk), a towel on a wall hook, a
  hanging jacket with sleeves/collar/pocket/stripe on the
  back wall, a laundry bag, locker name tapes ("PERSONAL
  KIT", "EVA KIT"), duffel + mat roll + spare blanket on the
  locker tops with real colliders, a breaker panel with two
  rows of toggles, status dots and a "BUS A - BUS B" label,
  galley mugs on the shelf tops, drink pouches clipped to the
  shelf edge with straws, a thermos, an open laptop that is a
  child of TableTop so it follows the cabin layout cycle
  (screen with three status bars), and a ceiling cargo net
  with three stowed pouches. Airlock: EVA checklist board
  with a legible label and grease pencil, gloves on a shelf
  beside the suit locker, a tether coil on the locker door,
  boots with toes/cuffs and a real collider, and an O2 panel
  with gauge, status dot, hose coil and label. Payload bay
  (visual only; unreachable by movement): bench tools and
  parts tray, a work lamp, a "POTABLE WATER" drum with bands,
  a cable coil with tail, a strapped crate, a bay manifest
  board, and a hanging work lamp with cable. A new working
  switch: the life_support switch, under the flight-deck
  switch panel on the same wall, using the existing
  `switch_panel.gd` script, the "switch" group, and the
  `life_support` system metadata, so the main interact
  dispatch finds it like the other three switches. A first
  version put this switch on the airlock front wall at
  z -0.09, where the right wall hides it from every cabin
  sightline and no aim ray can reach it; the screenshot
  review caught this and the switch was moved to the cabin
  face of the right wall before push (see Evidence).
- `godot/scripts/shuttle/screen_display.gd` — a new "roster"
  screen kind for the middeck roster board: crew header, the
  six fictional crew names/roles from `data/npcs.json`
  (Reyes, Okafor, Park, Novak, Haddad, Chen), and the live
  clock, at a smaller size so all eight lines fit the board.
  The three existing kinds are unchanged.
- `godot/data/physics_objects.json` — four new grabbable
  physics objects (same generic `physics_object.gd` state
  machine, so grab/secure/store all apply): Crew logbook
  (tucked by the locker top), Kit bag (airlock floor corner),
  Spare headset (flight-deck floor corner), Photo prints
  (middeck back corner). All light/medium, recoverable, not
  mission-critical, placed outside the thrust corridors, the
  handrail lines, and the airlock transit path.
- `godot/tests/harness.gd` — 14 new M4 checks (no existing
  check deleted or weakened): detail node count, one named
  node per compartment, roster text live, life-support switch
  flips GameState and restores, new physics objects present,
  logbook grab/release, logbook secure/store/retrieve cycle,
  clearance from handrail segments, clearance from the
  airlock transit box, clearance from every physics spawn
  point, dressing colliders present, M3 tuning unchanged,
  bay detail in the bay, laptop parented to TableTop. The
  clearance checks use world-space AABBs computed corner by
  corner from each mesh (Godot 4.7 GDScript has no
  Transform3D AABB transform, and `get_transformed_aabb`
  does not exist — the first M4 harness run called it, errored
  on every node, and passed three clearance checks vacuously
  at 200/0; the helper was fixed, the checks then failed
  honestly twice, and the offending props were moved: the
  ceiling-net rails outboard, the net straps/pouches down,
  the locker tapes down the doors, and the bunk book onto
  the bunk).
- `godot/tools/render_shots.gd` — seven new M4 shots in
  `verification/`: flight deck, middeck, airlock, personal
  (photo prints), payload bay, roster straight-on, and the
  life-support switch with its prompt.
- `godot/MILESTONES.md` — this record. `GAP_AUDIT.md` was
  left untouched: no recount was performed for M4, and the
  open discrepancy (167 status cells counted mechanically vs
  the 136-row headline) stays recorded as unresolved;
  neither count is quoted here as definitive.

### Evidence (all run by the M4 agent, 7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors
  (`Godot_v4.7.2-stable_linux.x86_64 --headless --import`).
- Harness: **200 passed, 0 failed** (186 before M4 + 14 new,
  listed above), 0 script errors in the final run. The
  `m4_detail_nodes_present` check uses a >= 90 threshold; the
  measured count in a separate probe was 161 `m4_detail`
  nodes (M1 count 254, unchanged in kind).
- Screenshots: `tools/render_shots.gd` re-run under Xvfb /
  OpenGL3 twice, all 23 shots err=0 each time (8 in
  `verification/`, 8 in `council/fixC/`, 7 new M4 shots),
  and the M4 agent viewed all seven M4 shots itself. The
  roster board reads fully at 1.5 m ("CREW ROSTER", all six
  crew lines, live clock). The EVA checklist board reads
  ("EVA CHECK / O2 - TETHER / HATCH - SUIT"). The switch
  shot shows the "LIFE SUPPORT" label and lever with the HUD
  prompt "T: toggle switch", proving the aim dispatch reaches
  the moved switch in real play. The middeck shot shows the
  table laptop, bunks, shelves and ceiling net. The bay shot
  is dominated by the pre-existing robotic arm; the manifest
  board and cable coil are visible behind it.
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,809,188 bytes (7 Dec 2026). The export
  ran 60 seconds under Xvfb without crashing (stopped by
  timeout; ALSA audio warnings only, dummy audio driver,
  no GPU on the VM); it was not played through, and
  macOS/Windows presets remain untested and unbuildable
  here.

### Remaining limits (seen in the M4 agent's own screenshot check)

- Still toy-like overall: primitive-based geometry, flat
  seat backs with tan patches, the perforated dark floor
  texture, and boxy modules. Nothing here is judged
  realistic; only Vatsal on his Mac with a real GPU can
  judge the Forward+ look and frame rate.
- The photo prints are abstract colour blocks (horizon band
  + sun + caption), not photographic images; the captions
  are legible only at close range. The roster board and EVA
  board carry the readable text; the prints carry the
  personal-area suggestion only.
- The ceiling-net pouches read as stowed boxes; their straps
  are thin at distance. The payload-bay drum label and
  manifest text are legible only at close range, and the bay
  itself is still unreachable by movement (solid floor
  collider, visual-only hatch) — M4 added bay dressing
  only, as briefed.
- The first-person viewmodel arms are still capsules, there
  is still no walk cycle, the face is still a hint, and
  touch/gamepad/frame-rate feel cannot be verified on this
  VM (carried from the M2/M3 records).
- The life-support switch lever reads as a plain light slab;
  it toggles visibly via the systems screen and the switch
  state, not via a detailed lever mechanism.
- GAP_AUDIT.md headline counts remain unreconciled (see
  above); M4 did not recount them.

## M5 — Seamless station hatch (7 Dec 2026)

Scope (from the milestone brief): replace the scripted
port-to-deck lerp with a modelled passage the player floats
through under the real zero-G controller, from the Meridian
Station docking port to the social deck and back. No new
missions or locations. No M3 movement tuning change. No M4
detail moved except two M1 ring pods (see below). No external
downloads. Multiplayer and VR stay excluded. Fictional names
only. The Bandai mocap attribution / CC BY-NC 4.0 record
(`godot/tools/mocap_sources/MANIFEST.md`) is untouched, and no
mocap file was touched.

### What changed (files)

- `godot/scripts/world/station_passage.gd` (new) — builds the
  transfer tunnel at runtime in the M1/M4 pattern
  (`m5_passage` group). Station-local bore x 3.25–4.75,
  y 0.3–2.4, z −16.5–7.3, centreline y 1.35, alongside the
  spine: four wall segments with matching StaticBody
  colliders, rib frames at segment joints and at the ring
  (z −6) and spoke (z 0) crossings, ceiling light strips,
  four OmniLights, ceiling grips, two handrails in the
  existing `handrail` group (M3 handrail logic works
  unchanged), mouth collar torus and frame, guide truss and
  beacons toward the port, dark exterior side cladding on
  the exposed run, and "TRANSFER TUNNEL" / "STATION HATCH"
  labels. Doors: split sliding leaves at the mouth and the
  existing HatchPanel as a sliding deck door (drops into a
  floor pocket). The mouth door refuses to open from
  outside while undocked ("Dock at the port first...").
  The M1 deck-side hatch wheel and spokes are reparented
  onto HatchPanel so they travel with the door.
- `godot/scenes/world/station.tscn` — the social module mesh
  and collider and the deck front wall mesh and collider are
  split into shell segments around a real bore opening
  (x 3.25–4.75, y 0.3–2.4); HatchPanel is resized to
  1.5 × 2.1 and recentred at (4, 1.35, 7.30) with a door
  collider child. Command, Lab, and Cargo modules keep
  solid colliders and stay exterior-only.
- `godot/scripts/main.gd` — passage built in `_ready`;
  `_on_station` is now set and cleared positionally as the
  player floats through the hatch (entering the deck box
  out of the passage sets it, floating back out clears it);
  the old port-to-deck lerp entry branch and
  `_return_from_station()` are removed; the final hop from
  the port back to the shuttle airlock remains the existing
  docking-transfer lerp (see remaining limits). Docking
  assist/capture and the docking readout are suppressed
  while inside the passage. Hatch prompts at both ends name
  the hatch key; standing at a shut deck hatch, T works the
  door even when a crew member is in the aim line (a talk
  would otherwise swallow the press and strand the player
  outside a closed hatch — found in the first playtest).
  No M3 tuning value touched; no M4 detail moved.
- `godot/scripts/world/art_detail.gd` — the two +x ring pods
  (45 and 315 degrees) jutted through the tunnel wall into
  the bore, so the four-pod set now sits at 90/135/225/270
  degrees, leaving the tunnel side of the ring clear. Pods
  and their windows move together in the same loop. This is
  the only M1 art placement changed.
- `godot/tests/harness.gd` — 16 new M5 checks (passage
  present, colliders, handrails, bore clear, hatch opening,
  doors operable, door blocks-and-passes, no fall-through,
  prompts at both ends, port interact does not teleport to
  the deck, return transfer to the airlock, state sync,
  other modules solid, movement tuning unchanged, airlock
  cycle untouched, mouth-door dock gate). No existing check
  deleted or weakened.
- `godot/tools/render_shots.gd` — four new M5 shots
  (passage mid, mouth, deck hatch, passage back), hatches
  opened first.
- `godot/tools/playtest_m5.gd` (new) — drives the real game
  under Xvfb with simulated input through the passage both
  ways, tracking the largest single-frame step to prove no
  teleport. The mouth placement is stated test setup
  (docking capture is pre-existing and harness-covered);
  all passage movement is flown.

### Transit evidence (playtest, 7 Dec 2026)

Method: `tools/playtest_m5.gd` under Xvfb, OpenGL3,
simulated `Input.action_press`/`release` plus
`apply_mouse_look` deltas, pulsed steer toward waypoints.
One stated setup placement: docked at the port, player
placed at the mouth (4, 1.35, −418.6). Run 1 found the
NPC-in-the-aim-line bug above (prompt "talk to novak",
deck hatch never opened, outbound failed); the door
priority fix was applied and run 3 is the valid result.

Run 3: mouth hatch opened by T; player flew the tube
mouth → deck door (waypoints arrived, handrail prompt
seen mid-tube); deck hatch opened by T ("T: open hatch");
deck reached with `_on_station=true`, transit never
active, max single-frame step 0.035 m. Deck hatch closed
and reopened from the deck. Return tube leg flown back
to the mouth (`_on_station=false`, transit never active,
max step 0.035 m). Return hop: T at the port started the
docking transfer, player ended at AIRLOCK_POS
(3, 0, 1) exactly. OUTBOUND ok, RETURN-TUBE ok,
RETURN-HOP ok. No script errors.

### Verification (7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors.
- Harness: 216 passed, 0 failed (200 at M4 + 16 new M5),
  no script errors.
- Screenshots: all four M5 shots rendered err=0 at
  1280×720 under Xvfb/OpenGL3, and were viewed. The
  interior (m5_01, m5_04) reads as a clean lit corridor
  with handrails, light strips, ribs, and the deck visible
  through the open hatch at the far end; the deck-hatch
  shot (m5_03) reads as a real doorway, "STATION HATCH"
  over the opening, tunnel lit beyond. Still toy-like:
  flat panel walls, primitive geometry throughout, the
  mouth exterior (m5_02) reads busy — the collar ring
  dominates and pre-existing M1 exterior dressing
  (floating label plates, beacons, the port barrel) crowds
  the frame. The wall texture shows vent-like marks that
  read slightly text-like at a grazing angle in m5_04.
  Nothing is judged realistic; only Vatsal on his Mac with
  a real GPU can judge the Forward+ look and frame rate.
  Playtest shots m5p_01–m5p_03 (run 3) confirm the flown
  transit and the arrival subtitle, but two are poorly
  framed (deck arrival looks down at the player's own
  legs; mouth exit faces away from the station).
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,845,444 bytes (7 Dec 2026). The export
  ran 90 seconds under Xvfb without crashing (stopped by
  timeout; ALSA audio warnings only, dummy audio driver,
  no GPU on the VM); it was not played through, and
  macOS/Windows presets remain untested and unbuildable
  here.

### Remaining limits

- The 400 m shuttle-to-station gap is still crossed by the
  existing docking/EVA approach, and the final port →
  shuttle-airlock hop remains a transfer lerp
  (`_return_to_shuttle` → `_start_transit`). Only the
  hatch leg itself (port → deck, deck → port) is flown
  under the controller with no lerp.
- The mouth sits about 4.5 m from the docking-port centre
  in open space; the player floats that short exterior hop
  between the port and the mouth collar.
- Command, Lab, and Cargo modules are still solid boxes
  with no interiors — exterior-only, honestly, no
  invented modules. Only the social deck is floatable.
- The payload bay is still unreachable (solid floor
  collider, visual-only hatch) — carried from M4.
- The first-person viewmodel arms are still capsules, there
  is still no walk cycle, the face is still a hint, and
  touch/gamepad/frame-rate feel cannot be verified on this
  VM (carried from the M2/M3 records).
- GAP_AUDIT.md headline counts remain unreconciled (see
  above); M5 did not recount them.

## M6 — Save/load through complete sessions (7 Dec 2026)

Scope (from the milestone brief): prove save/load through
complete real sessions and fix every loss found. No new
missions, locations, or gameplay systems. No M3 movement
tuning change, no M5 passage behaviour change except where
a save/load bug required it. No external downloads.
Multiplayer and VR stay excluded. Fictional names only.
The Bandai mocap attribution / CC BY-NC 4.0 record
(`godot/tools/mocap_sources/MANIFEST.md`) is untouched, and
no mocap file was touched.

### Losses found before the fix

A code read plus a probe run before any edit showed the
session test would have failed on the first Continue:

- Continue always reset the player to the shuttle spawn
  (`SPAWN_POS`), discarding the saved player position,
  velocity, view, `_on_station`, docked state, passage
  door states, EVA O2/state, airlock state, and NPC
  positions.
- `GameState.buffs` was not written to or read from the
  save, so an active buff (for example `warmed_up` from
  exercise) vanished on Continue.
- Held objects came back loose instead of in hand; stored
  objects came back hidden and frozen but the grab
  system's stored list was never rebuilt, so
  `retrieve_stored()` could not hand them back.
- The save scan recorded no velocities, so a drifting
  object came back stopped.
- `EventDirector` cooldowns and the station power-issue
  world effect (dimmed deck light strips) were not
  restored, so an event could refire immediately after
  Continue and its visible effect vanished.

### Save format

The save stays version 1. M6 adds only optional sections:
a top-level `session_state`, a top-level `event_state`,
and `linear_velocity` / `angular_velocity` fields on
object entries. Saves without them load exactly as before
(the player spawns at the shuttle spawn; the harness
`m6_legacy_save_falls_back_to_spawn` check pins this).
Nothing old was renamed or removed. A version-2 file is
still rejected and backed up, as before.

### What changed (files)

- `godot/scripts/core/save_system.gd` — collects the new
  session state from live scene groups (player transform
  and velocity, camera pitch, held/stored ids, EVA,
  airlock, passage door states, NPC states, and main
  flags: `on_station`, `station_visited`,
  `was_in_passage`, `docked`, `docked_latched`,
  `sunrise_t`, event timer, arm state); writes
  `session_state` and `event_state` in `save_game()`;
  applies the event state and caches the session state
  in `load_game()`; velocities are scanned per object.
  Missing-file load and `delete_save()` clear the caches.
- `godot/scripts/main.gd` — `_start_game(false)`
  (Continue) and `restore_from_save()` (pause-menu Load)
  now apply saved object states, then the saved session
  state, and leave the player at the saved transform
  only when session state was restored, otherwise the
  shuttle spawn exactly as before. New
  `_apply_saved_session_state()` restores player
  transform/velocity/camera pitch, main flags, sunrise
  phase, event timer, arm state, passage doors (instant
  snap, so a sliding door cannot close through the
  player), EVA state and O2 (without refilling O2),
  airlock state (a mid-cycle state restarts its full 3 s
  cycle), NPC positions and schedule state, held-object
  re-grab (falling back to loose if the re-grab fails),
  and the stored list (falling back to the GameState
  `stored_objects` flag). A saved `_on_station=true`
  with the player standing in the shuttle is cleared as
  a self-heal. Object restore now also restores drift
  velocities for loose/damaged/tethered/in-use objects;
  no object is ever spawned on load, so load cannot
  duplicate one. New inert arg-gated hook
  `_maybe_run_session_verify_hook()` /
  `_run_session_verify_hook()`: only when the game is
  launched with the user arg `--oz-session-verify` (the
  built export ignores `--script`, so this is how the
  export itself proves a Continue leg), it Continues
  from the save file, writes restored-state telemetry
  to `user://m6_export_verify.json`, prints `[M6EXPORT]`
  lines, and quits. Normal play never reads the arg.
- `godot/scripts/core/game_state.gd` — `buffs` added to
  `to_dict()`; `from_dict()` restores buffs and prunes
  entries whose unix expiry has passed, so an expired
  buff cannot come back on Continue.
- `godot/scripts/missions/event_director.gd` — new
  `get_save_state()` / `apply_save_state()` (cooldowns,
  last event time/family, round-robin) and
  `restore_world_effects()` (re-dims the deck light
  strips when the station power-issue flag persists).
  Transient event markers are not restored; they expire
  on their own lifetimes.
- `godot/scripts/physics/grab_system.gd` — group
  `grab_system`; new `get_held_object_id()`,
  `get_stored_object_ids()`, `restore_held_object()`
  (re-grabs and snaps to the grab anchor), and
  `restore_stored_objects()` (rebuilds `_stored` only
  for objects actually in `stored` state).
- `godot/scripts/eva/eva_controller.gd` — group
  `eva_controller`; new `get_session_state()` /
  `restore_session_state()` (state and live O2, warning
  flags derived from restored O2).
- `godot/scripts/eva/airlock.gd` — group `airlock`; new
  `get_session_state()` / `restore_session_state()`.
- `godot/scripts/npcs/npc.gd` — new
  `get_session_state()` / `apply_session_state()`
  (position, `rotation_y`, schedule index/timer,
  `greeted`; the glide target is recomputed, so NPC
  comparison uses position and schedule index, not
  rotation).
- `godot/scripts/world/station_passage.gd` — group
  `station_passage`; new `get_door_states()` (commanded
  open flags, not slide fraction) and
  `restore_door_states()` (instant snap).
- `godot/tests/harness.gd` — 12 new M6 checks (see
  Verification). One pre-existing check setup was
  adjusted, not weakened: `cycle1_pause_load_restore`
  (T6) now places the player at the shuttle spawn
  before `save_game()`, because M6 restore returns the
  player to the saved position; the assertion itself
  (spawn position, credits 4242, started) is unchanged.
  No existing check was deleted or weakened.
- `godot/tools/playtest_m6.gd` (new) — the repeatable
  three-phase session driver (see Session test below).

### Session test (7 Dec 2026, three processes, full quit between phases)

Driver: `tools/playtest_m6.gd`, run with the project
binary under Xvfb/OpenGL3, modes `--m6-play`,
`--m6-station`, `--m6-verify`, each a separate process
that quits entirely before the next starts. The built
export cannot run `--script` (proved by probe: it
ignored the script and ran the normal game), so the
driver runs the real scene in the project binary, and
the export leg uses the arg-gated hook above. Save file:
`user://orbit_zero_save.json`, which is
`~/.local/share/godot/app_userdata/ORBIT ZERO/orbit_zero_save.json`
on this VM.

Run 1 (`--m6-play`, exit 0): new game; look-around
advanced the objective; push-off at the front wall;
toolbox grabbed and secured on its mount; a food packet
grabbed and stored at the locker; screwdriver grabbed
and held; test setup through real GameState APIs only
(credits +40, fuel set to 63.0, exercise activity plus a
`warmed_up` buff of 3600 s). Save point A written and
the process quit. Honest driver limits, logged at the
time: the three grab legs fell back to a direct
`try_grab()` call after the simulated-input grab did not
take within 12 frames of arrival, and the steering
approach timed out twice and placed the player at the
object/locker as labelled setup; the grab, secure, and
store outcomes themselves went through the real grab
system and input path. Before-save snapshot (A):

- Player (-1.1805, 0.4493, 0.7740), velocity
  (0.3, 0.0, -0.4), yaw 0.7 rad, pitch -0.35 rad,
  `_on_station=false`.
- Mission `first_shift`, objective index 4
  (`grab_toolbox`); completed `look_around`,
  `push_off`, `stop_drift`, `handrail_traverse`.
- Credits 190, fuel 63.0, `exercised` flag set,
  `warmed_up` buff present.
- Held: `screwdriver`; stored: `food_packet_2`;
  secured: `toolbox`.

Export leg (built export, Xvfb, `-- --oz-session-verify`,
exit 0): the export Continued from the save written by
run 1 and wrote `user://m6_export_verify.json`.
Compared with snapshot A: mission `first_shift` /
index 4 / `grab_toolbox`, credits 190, fuel 63.0, held
`screwdriver`, stored `food_packet_2`, secured
`toolbox`, `exercised` flag, `warmed_up` buff — all
exact. Player position 0.038 m from snapshot A, the
hook's own settle frames (the hook awaits frames
before writing telemetry while the restored velocity
drifts the player); not a restore error.

Run 2 (`--m6-station`, exit 0): fresh process,
Continue, synchronous compare against snapshot A
(VERIFIED: all compared fields match — position
0.05 m, velocity 0.2, pitch 0.1, mission, credits,
fuel 0.01, flags, buffs, EVA, held/stored, doors,
object count and per-object state/position, NPC
positions 0.6 m). Then the M5-style transit: docked,
tunnel flown, mouth and deck hatches opened, social
deck reached (`_on_station=true`); Chen talked to
(trust 0 -> 1 through the real dialogue choice
handler — the simulated interact press did not open
the dialogue, so the driver called `_talk_to_npc`
directly, logged at the time). Save point B written
and the process quit. Before-save snapshot (B):

- Player (4.0, 1.1509, -389.533), `_on_station=true`,
  passage doors mouth and deck both open.
- Mission `first_shift`, index 4, credits 190,
  fuel 63.0, `trust_chen` 1, held `screwdriver`,
  stored `food_packet_2`.

Run 3 (`--m6-verify`, exit 0): fresh process,
Continue, synchronous compare against snapshot B
(VERIFIED: all compared fields match). The test save
and the before-records were then cleaned up (no
pre-existing save had been backed up, so nothing was
restored). A first verify attempt had printed a
misleading second DONE line and exited 1 because
`quit(0)` does not halt a coroutine; the driver was
fixed with a `return` and all three runs were repeated
cleanly — the values above are from the repeated
runs.

Deliberately NOT restored, by design: far-location rail
time (`WorldManager._rail_time`, ±2 m cosmetic drift;
Meridian Station is anchored and does not rail-drift);
in-progress transit lerp state (the player is restored
at the saved mid-transit position with transit
inactive); external-camera index (first-person on
Continue); transient event markers; exact mid-cycle
airlock timing (restarts the full 3 s cycle); the
live-derived `_docked` dict, which `_update_docking`
clears when the player is more than 10 m from a port
by pre-existing design (docked persistence is only
checked synchronously before frames run).

### Verification (7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors.
- Harness: 228 passed, 0 failed (216 at M5 + 12 new
  M6 checks: `m6_save_file_sections`,
  `m6_continue_restores_session`,
  `m6_continue_view_and_drift`,
  `m6_held_object_restored`,
  `m6_secured_object_restored`,
  `m6_stored_object_restored`,
  `m6_drift_object_velocity`, `m6_eva_o2_restored`,
  `m6_event_cooldown_persisted`,
  `m6_no_duplication_on_load`,
  `m6_station_continue_on_deck`,
  `m6_legacy_save_falls_back_to_spawn`), no script
  errors. The M6 block runs two in-process Continue
  cycles (shuttle session, then station deck with
  docked flag and open deck hatch) plus a pre-M6 save
  falling back to the shuttle spawn.
- Screenshots: `render_shots.gd` under Xvfb/OpenGL3
  timed out at 280 s after 12 shots rendered err=0
  (software rendering is slow on this VM); the
  re-rendered `01_flight_deck.png` was viewed and
  shows no regression — clean deck, Earth in the
  window, HUD objective/credits/fuel. The five session
  shots `m6_01`–`m6_05` were viewed: the state
  evidence is in the HUD text (m6_02 shows Credits
  190, Fuel 63/100, Yaw 40 Pitch -20, objective
  "Grab the toolbox", prompt "R: secure Screwdriver
  on mount"; m6_05 shows the same credits/fuel on
  the deck at Yaw -177 Pitch -85; m6_03 shows the
  "You are aboard Meridian Station" subtitle). Two
  deck shots are poorly framed (looking down at the
  floor and the player's own legs), as with the M5
  playtest shots. Nothing is judged realistic; only
  Vatsal on his Mac with a real GPU can judge the
  Forward+ look and frame rate.
- Linux export: rebuilt with the existing preset and
  smoke-launched under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,891,384 bytes (7 Dec 2026). The
  export ran 45 seconds under Xvfb without crashing
  (stopped by timeout; ALSA/VSync warnings only, no
  script errors), and the `--oz-session-verify` leg
  above exercised a real Continue in the built
  export. It was not played through by hand, and
  macOS/Windows presets remain untested and
  unbuildable here.

### Remaining limits

- GAP_AUDIT.md headline counts remain unreconciled;
  M6 did not recount them.
- The 400 m shuttle-to-station gap, the final
  port-to-shuttle-airlock transfer lerp, solid
  Command/Lab/Cargo modules, the unreachable payload
  bay, capsule first-person arms, no walk cycle, the
  hint face, and unverifiable touch/gamepad/frame-rate
  feel are all carried unchanged from the M5 record.
- The SYSTEMS screen text clipped at the frame edge
  (pre-existing) is unchanged.
- The session driver steers with setup placements and
  direct-call fallbacks in places (logged); it proves
  save/load consistency, not hands-on input play.
  A human playthrough of save/Continue on the Mac is
  still owed before M6 is called finished by Vatsal.

## M7 — Dynamic world interactions (7 Dec 2026)

Scope (from the milestone brief): make the orbital
neighbourhood feel alive within existing systems. No new
locations, missions, or gameplay systems; deepen what
exists. No M3 movement tuning change, no M5 passage
behaviour change, and no M6 save/load behaviour change
except extending the M6 session state with the new
dynamic-world state (traffic phases, maintenance
positions, chatter pacing), which is what the brief
allows. No external downloads. Multiplayer and VR stay
excluded. Fictional names only. The Bandai mocap
attribution / CC BY-NC 4.0 record
(`godot/tools/mocap_sources/MANIFEST.md`) is untouched,
and no mocap file was touched.

### What changed (files)

- `godot/scripts/world/dynamic_world.gd` (new) — the
  M7 system, built by `main.gd` after every location is
  loaded. Traffic: three visual-only craft (hull, cab,
  solar panels, engine glow, red/green nav lights,
  blinking strobe, beacon; no collision) on three
  closed loops between existing locations (station
  loop, hauler run, worksite run) at 9/14/11 m/s,
  positioned by arc length along each loop, so motion
  is continuous with no teleport pops; a separation
  slow-down stops a craft rather than letting it pass
  through the player. Maintenance: a welding spark and
  a loose panel that gently rocks at the satellite
  worksite beside the replaceable KESTREL-2 module, a
  salvage drone that works the three `Salvage1/2/3`
  anchors in the debris field (4 s grapple dwell at
  each, green beacon while Salvage Run is current,
  parked with a steady beacon once it is complete),
  and a service pod on a slow circular exterior path
  around the station with a blinking beacon. Event
  effects: the power issue darkens the new port beacon
  and holds the service pod in place with a red
  beacon; the module fault lights a red beacon above
  the module and speeds the welding spark; a debris
  warning holds all traffic for 20 s with amber
  strobes. Comms chatter: radio lines chosen by
  current state (power issue, module fault, traffic
  hold, low fuel, sunrise pass, travelling, a crew
  member on radio check, on-station calm, current
  mission), first line at 45 s then every 75 s,
  suppressed during First Shift and while any
  dialogue/tablet/board UI is open, written to the
  GameState message log (so the tablet re-reads them)
  and shown as a subtitle by main. Session state:
  traffic distances, pod angle, drone anchor, chatter
  count/pacing, and traffic-hold remainder, restored
  by `apply_session_state()`. All effect state is
  re-read from GameState flags on a 0.5 s poll, so
  effects follow a load, a switch reset, and a module
  repair without a special restore path in each
  caller.
- `godot/scripts/missions/event_director.gd` — the
  bridge to DynamicWorld: `station_power_issue`
  darkens the port beacon/pod, `failed_module`
  lights the fault beacon, `debris_warning` holds
  traffic; new `clear_module_fault()` (called by
  main when the unit is replaced) and
  `get_active_effects()` (what the player can
  currently see of the active events);
  `restore_world_effects()` now also refreshes the
  DynamicWorld effects on load. No event id, family,
  cooldown, or fairness rule changed; the nine
  events in `data/events.json` are untouched.
- `godot/scripts/npcs/npc.gd` — schedule honesty:
  a comment records that each NPC's two deck markers
  alternate across the four schedule steps and the
  secondary corner serves both the break and the
  radio/observation steps at different times, so the
  place named in dialogue is always the current
  schedule entry and the glide target is always that
  step's marker. Greetings now name the routine step
  (break, radio check, or work place); Park names an
  open KESTREL-2 fault and Novak wishes the player
  well while a route is set, each only while the
  state holds. New event-aware `react_to` lines:
  Park answers a power issue, Novak answers a debris
  warning, in their own words. New
  `get_display_name()`, `get_routine_summary()`,
  `is_on_break()` / `is_on_radio()`, and a
  `schedule_changed` signal. No marker moved, no
  animation state or clip changed; all six crew keep
  their M2 accents and patches.
- `godot/scripts/main.gd` — creates the
  DynamicWorld, connects its `comms_chatter` signal
  to the subtitle display, adds
  `comms_chatter_allowed()` and
  `get_comms_context()` for the chatter gating and
  state, clears the module fault in
  `_on_module_replaced()`, resets the dynamic world
  in `_reset_session_state()`, restores its session
  section in `_apply_saved_session_state()`, and
  prefixes the HUD comms line with TRAFFIC HOLD
  while traffic is held. No movement, passage, or
  mission logic touched.
- `godot/scripts/core/save_system.gd` — collects
  the DynamicWorld session section in
  `collect_session_state()`, in the same group-lookup
  pattern as the M6 EVA/airlock state. The save
  stays version 1; the section is optional, and a
  save without it loads exactly as before.
- `godot/tests/harness.gd` — 15 new M7 checks, no
  existing check deleted or weakened (see Evidence).
- `godot/tools/playtest_m7.gd` (new) — two-phase
  quit/relaunch driver (`--m7-play` /
  `--m7-verify`), modelled on the M6 driver: traffic
  pass, NPC schedule change, event cycle, fault
  clearing through the real module-replaced handler,
  maintenance motion, chatter firing, and
  save/Continue restore of traffic phases, effects,
  and chatter pacing, with screenshots.
- `godot/tools/render_shots.gd` — four new M7
  shots in `verification/`: traffic on its lane,
  the deck with the power issue active, crew in
  changed routine positions (each crew member
  frozen at that step's real marker for the
  photo, the same staging convention shot 05
  uses, from a high hatch-end camera looking
  over the nearest crew member's head), and the
  worksite with the module fault active (closer
  camera on the module and worker).

### Evidence (all run by the M7 agent, 7 Dec 2026)

- Headless import: exit 0, 0 script/parse errors
  (`Godot_v4.7.2-stable_linux.x86_64 --headless --import`).
- Harness: **243 passed, 0 failed** (228 before M7
  + 15 new: `m7_dynamic_world_present`,
  `m7_traffic_moves_continuously`,
  `m7_traffic_clearance`, `m7_traffic_no_teleport`,
  `m7_event_power_visible`,
  `m7_event_fault_visible`, `m7_event_fault_clears`,
  `m7_event_traffic_hold`,
  `m7_npc_schedule_transition`,
  `m7_npc_greeting_schedule_aware`,
  `m7_npc_react_event_aware`,
  `m7_comms_line_state_tied`,
  `m7_comms_suppressed_and_paced`,
  `m7_maintenance_activity`,
  `m7_effects_survive_save_load`). One check first
  failed honestly and was fixed in the check, not
  the game: the traffic-hold deceleration is a
  real-time lerp, and headless frames carry
  near-zero delta, so the check now drives the
  DynamicWorld process with explicit half-second
  steps, as the airlock/EVA timers are driven
  elsewhere in the harness.
- Playtest (`tools/playtest_m7.gd`, Xvfb/OpenGL3):
  `--m7-play` RESULT failed=0 and `--m7-verify`
  RESULT failed=0, in separate processes with a
  real quit between them. Observed in the play log:
  traffic moved 144–224 m over one 120-frame
  window at 9/14/11 m/s (station_loop 3.7→147.7 m
  along its path, hauler_run 42.8→266.8 m,
  worksite_run 78.6→254.6 m); Reyes changed
  schedule `work @ Social deck, command table` →
  `break @ Social deck, break area` and glided
  (2.6, 0, -390.8) → (5.56, 0, -392.08); power and
  fault effects both true after the triggers, the
  fault false after the real module-replaced
  handler, then re-opened for the save leg; the
  salvage drone moved (11.87, -77.94, -503.78) →
  (-6.26, -82.96, -491.69) while the service pod
  held its angle (0.612) throughout the power
  issue, as designed; 16 chatter lines fired at
  the playtest-shortened 3 s pacing (labelled test
  setup; the shipped interval is 75 s, pinned by
  the harness), the last a Park power line. On
  Continue, traffic phases restored with 3.6/5.6/
  4.4 m drift, both effects still true, and the
  chatter count restored (16 saved, 17 read: one
  line legitimately fired during the verify
  frames, whose saved pacing left 1.4 s to the
  next line). Two playtest runs were killed and
  re-run while fixing the driver itself: the first
  hit the MissionManager overwrite guard (the
  mission switch now passes the documented
  deliberate-switch flag), the second exposed a
  wrong 120 m bound in the driver's traffic check
  and a schedule reading taken after a second
  timer step; neither changed game code.
- Screenshots: `tools/render_shots.gd` re-run
  under Xvfb/OpenGL3 three times (the first run
  timed out during the crew glide wait, the
  second produced a wall-filling frame from a
  side-wall camera position and a suit's back
  from an eye-level one; the third, with the
  high camera and frozen step-2 positions,
  completed). All 31 shots rendered err=0,
  including the four M7 shots. The playtest
  shots `m7_01_deck_routine.png`,
  `m7_02_worksite_fault.png`, and
  `m7_03_deck_after_load.png` also rendered
  err=0 at 1280x720.
- Linux export: rebuilt with the existing preset
  (`--export-release "Linux"`) and smoke-launched
  under Xvfb. Binary 73,519,416 bytes,
  `orbit-zero.pck` 2,937,344 bytes (7 Dec 2026).
  The export ran 30 seconds under Xvfb without
  crashing (ALSA audio warnings only, dummy
  audio driver, no GPU on the VM; 0 script
  errors in the log), stopped by timeout; it
  was not played through, and macOS/Windows
  presets remain untested and unbuildable here.

### Remaining limits (seen in the M7 agent's own screenshot check)

- Still toy-like overall; nothing here is judged
  realistic. The traffic craft reads as a small
  boxy vehicle with panels and a nav light, not
  as a finished spacecraft, and the station ring
  beside it is still simple geometry.
- The power-issue dim is proven by the harness
  (both deck light strips hidden, port beacon
  off) but is not obvious in the deck screenshot:
  the rest of the deck lighting stays up, so the
  deck still looks lit. The visible cue in play
  is the subtitle, the HUD comms line, and the
  dark exterior beacon, not a darkened deck.
- The worksite fault beacon and welding spark are
  small at any honest viewing distance and do not
  read clearly in a still screenshot; their
  presence and state changes are proven by the
  harness and playtest logs, not by the still.
- The first playtest deck-routine shot is badly
  framed: the hatch-end camera stands 1 m from
  Novak's primary marker and films a suit's back
  filling the frame. The final render_shots
  routine shot (high camera, crew frozen at
  their step-2 markers) shows all six crew in
  routine positions with readable patches, but
  the suits are still boxy, the faces are hints,
  and one nameplate ("Novak") renders oversized
  in the foreground. Crew routines remain
  glide-without-stepping (no walk cycle, carried
  from M2).
- Chatter lines repeat within a category (two
  lines per category, round-robin); over a long
  session the same Park power lines recur while
  the power issue stays open. The 75 s pacing and
  tutorial/UI suppression are the only
  anti-repetition measures.
- GAP_AUDIT.md: M7 changed no requirement status
  and performed no recount; the open discrepancy
  (167 status cells counted mechanically vs the
  136-row headline) stays recorded as unresolved,
  and neither count is quoted here as definitive.
