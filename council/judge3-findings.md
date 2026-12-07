# JUDGE 3 — Visual & Art findings (ORBIT ZERO council)

Judge: Judge 3 (Visual & Art). Judge only; no file in
`~/workspace/orbit-zero-game/godot/` was edited. All new screenshots were
rendered from a scratch copy (`cp -r` to `/tmp/judge3-godot`, driver
`tools/judge3_shots.gd` written in the copy only, deleted with the copy's
purpose; the original `tools/render_shots.gd` was not touched).

## Method and limits

- Read fresh: Doc 15, Doc 05, Doc 06, Doc 02; `GAP_AUDIT.md`;
  `README.md`; `tools/render_shots.gd`; `scenes/npc/suit_rig.tscn`;
  `scenes/world/station.tscn`; `scenes/shuttle_interior.tscn`;
  `scripts/npcs/npc.gd`, `scripts/npcs/suit_rig.gd`,
  `assets/shaders/earth.gdshader`, `assets/shaders/stars.gdshader`,
  `scripts/materials/materials.gd`; the texture PNGs and
  `tools/generate_textures.py`.
- Viewed all 7 existing verification screenshots (01–07) first, then
  re-rendered 19 fresh shots (J01–J20, J19 out of order in the run)
  under Xvfb / OpenGL3 (Mesa llvmpipe, software rendering) with the
  pinned Godot 4.7.2 binary, moving the real Player camera exactly as
  `render_shots.gd` does. The crew was NOT staged: NPCs stayed where
  their schedules put them. Every fresh shot was viewed.
- Staged vs genuine: J01–J06, J09–J11, J19, J20 are genuine player
  viewpoints (spawn, seat, compartment and deck positions a player can
  float to). J07, J08, J12–J14, J16–J18 are approach-distance views
  from positions a player travels to. J10 is a genuine floated
  conversation viewpoint (2 m from the nearest NPC, at head height,
  which is how a zero-G conversation works). J03/J11 are closeups at
  distances a player floats to. No shot used a free camera outside the
  player.
- Render log (all shots err=0, 1280x720, actual camera position equal
  to the requested position): station base drifted to
  (2.0, 0.02, -400) on its rail; conversation NPC was Novak at
  (4.14, 0.04, -391.4); all six NPCs logged at y ≈ 0.0–0.04; EVA worker
  at (-156.75, 61.45, -348.8), i.e. worksite-local (2.2, 0.6, 1.2).
- LIMIT: everything here is software rendering under Xvfb/OpenGL3.
  The run itself warned "SDFGI is only available when using the
  Forward+ renderer", so Forward+ lighting, SDFGI, glow and shadows
  on a real GPU were NOT judged. Frame rate and real-GPU/Forward+
  look can only be judged by Vatsal on his Mac. What is judged here
  is geometry, texture, framing, staging and readability, which
  software rendering shows faithfully. Nothing in this report calls
  the game realistic.

## Screenshots (fresh, this pass)

All in `~/workspace/orbit-zero-game/council/judge3/`:

- J01 flight deck from spawn; J02 Earth window from the pilot seat;
  J03 NAV screen closeup; J04 middeck; J05 airlock; J06 payload bay;
  J07 station approach (~46 m); J08 station docking port (~18 m);
  J09 social deck, genuine entry viewpoint, unstaged crew;
  J10 conversation at 2 m (Novak); J11 deck wall closeup;
  J12 cargo vehicle approach; J13 cargo vehicle close;
  J14 satellite worksite approach; J15 EVA worker closeup;
  J16 debris field; J17 derelict; J18 work platform;
  J19 Earth from the EVA exit point; J20 social deck, reverse view.

## Findings

Severity: Blocker = unreadable/unusable view or geometry that breaks
the scene. Major = clearly broken/fake-looking geometry, texture,
lighting or framing a player will see constantly. Minor = small
visual slip.

### V1 — Blocker — Social-deck light strip blocks the entry view (Doc 15.1/15.2)

Evidence: `council/judge3/J09_social_deck_entry.png` — the top third
of the frame is a flat pale-yellow band; crew heads and the far wall
top are hidden behind it. The same bar crosses the conversation view
diagonally in `J10_conversation_2m.png` and horizontally in
`J20_social_deck_reverse.png`. The staged shot 05 showed the same
defect, so it is not a staging artefact.
Scene/file: `scenes/world/station.tscn`, `WindowStripSocial`:
BoxMesh 3.0 × 0.18 × 0.12, emissive, at local (4, 0.6, 8.55) — waist
height, spanning the middle of a 4.1 m wide room, 0.65 m in front of
the hatch-end entry viewpoint. It is a floating bar, not a ceiling
fixture. (`WindowStripCommand` is a separate, correctly placed strip.)
Fix required: move the strip into the ceiling (local y ≈ 2.5),
recessed as a thin fixture, or replace it with a ceiling light panel
plus a small emissive strip on the ceiling only. It must never sit
between eye height and the far wall.
Verify: re-render the J09 entry viewpoint (station base + (4, 0.2,
7.9) looking at base + (4, 0.5, 11.5)) with unstaged crew; the top
third of the frame must be clear, crew heads visible, no glowing bar
crossing the frame.

### V2 — Blocker — Mission board (and station panel) sit outside the deck wall, invisible from inside (Doc 06.4, Doc 02.2)

Evidence: no mission board is visible on any deck wall in
`J09_social_deck_entry.png` or `J20_social_deck_reverse.png`, and
none is visible in staged shot 05 either.
Scene/file: `scenes/world/station.tscn`. `MissionBoard` is at local
(1.2, 0.6, 10.2); `WallLeft` inner face is at x = 2.005 (wall centre
1.93, thickness 0.15). The board (1.6 × 1.0 × 0.1) is entirely
0.8 m outside the room it serves. `StationPanel` at (1.8, 0.6, 9.0)
is likewise flush behind the same wall. `ScienceKit` at (2.2, 0.6,
10.6) is half-embedded in the wall.
Fix required: move `MissionBoard` and `StationPanel` inside the
enclosure (x ≥ 2.3), facing into the deck, with the board screen
readable from the table; pull `ScienceKit` clear of the wall.
Verify: a deck-centre shot must show the board face and its screen
text, and the panel face, both readable from inside the deck.

### V3 — Blocker — Everyone floats ~1.25 m above the deck floor; the deck has two floor levels (Doc 06.4, Doc 07)

Evidence: `J20_social_deck_reverse.png` — Novak's boots hang in
mid-air well above the visible blue-grey floor, beside a seat box
that does sit on the floor. In `J09_social_deck_entry.png` crew
boots align with console tops, not with any floor. Render log: all
six NPCs at y ≈ 0.0–0.04.
Scene/file: `scenes/world/station.tscn`, `SocialFloor` at local
(4, -1.35, 9.8), top face at y = -1.25; NPC markers at local y = 0;
`scripts/main.gd` station transit destination is (4, 0.2, 10). Feet
and floor disagree by ~1.25 m, and the player floats ~1.9 m above
the visible floor too.
Fix required: one consistent floor level — raise the floor mesh so
its top is at y ≈ 0 (the marker/transit height), and seat the
table, seats and consoles on that same floor. Do not just lower the
NPCs: the transit height, markers and furniture must agree.
Verify: a deck shot at entry height shows boots on the floor with no
visible gap, and the table/seats standing on the same surface the
crew stand on.

### V4 — Major — Earth is one blobby continent, not recognisable coastlines; clouds are a single white blob (Doc 15.2)

Evidence: `verification/03_earth_closeup.png` and
`council/judge3/J03_nav_screen_close.png`, `J19_earth_from_eva_exit.png`:
one large mustard-brown landmass dominates the disc, with smooth
rounded edges and no bays, islands or separate continents; one
white cloud blob sits on it; the atmosphere rim is a thick hard
blue crescent on the dark side. At work-platform distance
(`J18_work_platform.png`) Earth is a smooth blue egg with white
speckles.
Scene/file: `assets/shaders/earth.gdshader` — continents from
5-octave value-noise fbm with a 0.50–0.545 smoothstep; the comments
claim "sharper, finer fbm so land reads as coastlines", but the
render does not read that way at any distance in these shots.
Fix required: use real coastline data (a texture) or far
higher-frequency, multi-scale detail with broken coastlines and
separate landmasses; break clouds into scattered, wispy cover;
thin and soften the rim so it does not read as a painted crescent.
Verify: Earth closeup and window shots show several landmasses
with indented coasts, scattered clouds, and a thin rim; Vatsal
judges the final look on his Mac — do not declare it realistic
from software renders.

### V5 — Major — From the pilot seat, Earth is cut in half by the SYSTEMS screen and a bar crosses the window (Doc 05.2, Doc 15.1, Doc 17 Earth window)

Evidence: `council/judge3/J02_earth_window_seat.png` — from the
right seat position (0.85, 0.2, -2.2), only the lower-right quadrant
of Earth is visible, at the window's lower-right corner; the
SYSTEMS panel covers the window's right side and Earth behind it;
a pale horizontal bar cuts across the full width of the frame at
mid-height, in front of both the window and the screen, hiding
Earth's lower half. From spawn (J01) Earth is small and centred
like a picture on a TV screen.
Scene/file: `scenes/shuttle_interior.tscn` — window aperture
x ±1.02, y 0.08–1.02 at z = -4; `NavScreen`/`SystemsScreen` at
(±1.42, 0.45, -3.8), angled, overlapping the window aperture from
the seat viewpoint; the bar is the overhead ceiling handrail/pipe
run (`HandrailCeiling`/`CeilingPipe*`, y ≈ 1.2) passing within ~1 m
of the camera.
Fix required: move both screens fully clear of the window aperture
(onto the consoles or the side walls); enlarge the window and/or
move Earth lower and closer so the disc fills it from the seat;
keep any overhead rail out of the seat sightline to the window.
Verify: a shot from each seat position shows the whole Earth disc
through the window with no screen or bar overlapping it.

### V6 — Major — At conversation distance the suits have bowling-ball heads, no faces, capsule limbs with joint gaps, and a clipped patch (Doc 15.2, Doc 07)

Evidence: `council/judge3/J10_conversation_2m.png` (Novak, 2 m) —
the head is a featureless dark-blue sphere; no face, no visor
reflection, no head shape inside it; the torso is a white box with
a blue stripe and a blue chest-pack box; the patch reads "PILC"
(the "PILOT" label is clipped at the torso edge); arms are a white
capsule, a grey capsule and a black sphere with visible gaps at
shoulder/elbow; legs are capsules with a gap at the knee. The
staged `verification/07_mocap_midpose.png` shows the same figure
front-on: blue sphere head, box torso, orange signboard chest pack,
detached-looking capsule limbs. The mocap pose is real movement on
primitive geometry; it does not make the suit read as a suit.
Scene/file: `scenes/npc/suit_rig.tscn` — `Visor` is an opaque dark
sphere (albedo 0.08/0.12/0.16) enclosing the skin `Head` sphere, so
a face can never be seen; `PatchLabel` Label3D sits on the chest
pack; limbs are `CapsuleMesh`/`SphereMesh` primitives.
Fix required: a transparent visor with a visible face/head inside
(or a gold-tinted visor that reads as a visor, not a ball);
suit segmentation, seams, hoses, gloves and boots that connect at
the joints; size the patch label to fit the pack. Keep the
per-crew accent, and make it visible from behind too (backpack
stripe or helmet marking — see V7: crew mostly present their
backs to an entering player).
Verify: a 2 m front shot of a crew member shows a face in the
visor, "PILOT" fully legible, and no daylight gaps at
shoulder/elbow/knee; a rear shot shows the accent.

### V7 — Major — Nameplates overlap, stack and clip; the talk prompt floats with no target (Doc 07, Doc 13.2, Doc 15.6)

Evidence: `J10_conversation_2m.png` — "Pilot Novak" and "Dr. Okaf…"
overlap at the same screen height (Okafor stands directly behind
Novak; his name is clipped by the wall edge). `J09_social_deck_entry.png`
— "Astronaut Chen" is cut by the light-strip band, "Logistics
Specialist" shows without its surname. Staged shot 05 is worse:
six nameplates stacked into one illegible pile. The "T: talk"
prompt floats over the table in J09 and over Novak's thigh in J10,
with nothing tying it to a person.
Scene/file: `scenes/npc/npc.tscn` `Nameplate` (billboard Label3D,
pixel_size 0.01 in scene, forced to 0.0035 / font 48 in
`scripts/npcs/npc.gd`); crew markers form two depth-aligned
columns (local x 2.4–2.6 and 5.4–5.6, z 7.9–12.2), so from the
hatch end crew stand directly behind each other.
Fix required: stagger nameplates vertically and shrink them;
hide a nameplate when another crew member is directly in front of
it or beyond ~6 m; use shorter display names; anchor the talk
prompt to its target (or show the target's name in the prompt).
Verify: deck shots with all six crew present show every nameplate
fully readable with no overlap, and the talk prompt names its
target.

### V8 — Major — The worn-hull texture is grey ovals on brown stalks: it reads as mushrooms, not wear (Doc 15.2)

Evidence: `J09_social_deck_entry.png` and `J20_social_deck_reverse.png`
— every deck wall is covered in large grey ovals on long brown
stems with pixelated edges. `J05_airlock.png` — one oval on a stalk
stands right of the hatch. The source texture itself,
`assets/textures/hull_worn_albedo.png`, viewed directly, is a beige
field with 9 grey ellipses, each with a brown line running down
from it, plus scratches.
Scene/file: `tools/generate_textures.py`, `hull_worn()`: "exposed-metal
patches (irregular ellipses) + rust streaks" — an ellipse plus a
straight rust line below it. Used at uv scale 1 over 4–5 m walls
(`mat_interior` in `scenes/world/station.tscn`, normal_scale 1.2),
so the motif repeats at mushroom size.
Fix required: remove the ellipse-plus-streak motif entirely;
replace with panel seams, fasteners, scuffs and edge wear that
cannot read as an object; regenerate the texture set; reduce the
normal scale. Check the texture PNG itself before re-shipping.
Verify: deck-wall, ceiling and airlock shots show no ovals or
stalks, and the regenerated `hull_worn_albedo.png` contains no
ellipse/streak shapes.

### V9 — Major — Painted hull walls are blotchy beige; at close range the texture is a blur with dotted scratches (Doc 15.2)

Evidence: `J01_flight_deck_spawn.png`, `J02_earth_window_seat.png`,
`J05_airlock.png` — large soft grey-beige cloud blotches across
the walls, reading as stains, with a rivet grid. `J11_deck_wall_closeup.png`
(0.67 m from the wall) — flat beige blur, one thick dark seam,
and scratches rendered as dashed pixel staircases.
Scene/file: `tools/generate_textures.py`, `hull_painted()` — grime
mask (`grime > 0.68`) darkens large soft areas; `scratches()` draws
1 px lines; `scripts/materials/materials.gd` uses uv_scale 1.0, so
one texture stretches over a whole 4–5 m wall.
Fix required: tighter, crisper panel grid with per-panel tint kept
subtle; remove the large grime blotches or confine wear to seams
and lower edges; increase texel density (higher repeat) so a wall
at 0.7 m is not a blur; draw scratches at texture resolution so
they do not staircase.
Verify: a 0.7 m wall closeup shows crisp seams and fasteners with
no blotch and no dotted scratches, and the flight-deck shot reads
as painted panels, not stained plaster.

### V10 — Major — The station exterior is boxes plus an oversized floating ring, with panels that read as disconnected planks; the camera side is in darkness (Doc 06.2.2, Doc 02.4, Doc 15.2)

Evidence: `J07_station_approach_50m.png` — beige box cluster,
a silver torus encircling it with empty space inside the ring, one
thin blue plank floating to the right with a visible gap, centre
module a black void. `J08_station_docking_port.png` — end-on, the
blue ring dominates, modules are flat blue boxes behind it, solar
panels are thin lines extending sideways with no visible
connection, the docking beacon is one mint dot, the port is a grey
disc with no guides or labels. `verification/04_station.png`
agrees.
Scene/file: `scenes/world/station.tscn` — `Ring` torus inner 6.5 /
outer 8.0 around 5 × 3 × 6 modules; `SolarPanelL/R` 8 × 0.1 × 3 at
(±12, 0, -6) with no boom or strut node anywhere in the scene;
spokes only 5.2 long; no window, label or light-strip geometry
that reads at approach distance; the sun lights one side only and
there is no fill on the approach side.
Fix required: connect the panels to the spine/ring with visible
booms; fit the ring to the modules or give it a purpose that
reads (docking ring, habitat ring with windows); add windows,
hull labels, docking-port guides and lights; add a soft fill
(earthshine) so the approach side is not a black void.
Verify: approach and port shots show one connected station, panels
attached by structure, and an identifiable, lit docking port.

### V11 — Major — The cargo vehicle is a smooth featureless cylinder with a harsh two-tone split; containers and panels read as floating boxes (Doc 06.2.3, Doc 02.4)

Evidence: `J13_cargo_close.png` — a smooth blue cylinder, top deep
blue, underside pure white, with no panel lines, markings or
texture; the nose is a blue dome plus a grey ring and a blank blue
disc; two tan container boxes sit beside the hull with the
junction unreadable in shadow, reading as stuck-on/floating; the
solar panel is a flat blue plank with no strut; small tan/grey
cubes float above the hull. `J12_cargo_approach.png` (docking
approach, end-on) — a blue/white disc with a grey ring, two tiny
boxes and thin lines: not identifiable as a cargo vehicle.
Scene/file: `scenes/world/cargo_vehicle.tscn` — hull cylinder
radius 2.0, length 12, nose sphere; containers 1.8 × 1.8 × 3.5 at
x ±2.4 (embedded 0.5 m into the hull, but with no mount geometry
the join does not read); panels 5 × 0.1 × 2 at x ±7 with no struts.
Fix required: hull panel lines, markings and a label; visible
container mounts/rails; panel booms; a detailed docking port with
alignment guides. The end-on docking view must identify the craft
and its port.
Verify: close and end-on approach shots show mounts, markings and
an identifiable port, with no floating boxes.

### V12 — Major — Flight-deck seats are flat grey boxes; consoles are blank slabs with loose cubes (Doc 05.2, Doc 15.2)

Evidence: `J01_flight_deck_spawn.png` — two seat backs are plain
grey slabs with a small brown patch, on single black legs, with no
cushion, contour, harness or headrest shape. `J03_nav_screen_close.png`
— the console top is a blank cream slab with two small black/white
cubes sitting on it (the buttons), floating slightly, with no
instruments, labels or bezels.
Scene/file: `scenes/shuttle_interior.tscn` — `SeatBackL/R`
(angled boxes), `SeatBaseL/R`, `ConsoleTopL/R`, `ConsoleBtnL0/1`
small boxes.
Fix required: shape the seats (contoured back/base, cushion
material, harness straps, headrest); give consoles instrument
faces, bezels, labels and buttons seated into the panel.
Verify: spawn and seat shots show recognisable pilot seats and
instrumented consoles.

### V13 — Major — The payload bay reads empty, and an unidentifiable black mass fills half the view (Doc 05.2)

Evidence: `council/judge3/J06_payload_bay.png` — bare beige walls
(with the V8 ovals), perforated floor and ceiling, one dark cube
and one beige box, and a huge unlit black curved mass filling the
right half of the frame, unidentifiable in the shot. No cargo
restraints, no secured payloads, no readable robotic arm, no work
area detail. (Camera position was confirmed unchanged in the
render log, so this is the bay as the player sees it, not a
teleport error.)
Scene/file: `scenes/shuttle_interior.tscn` bay (floor y -3.26,
walls, two crates, one rack) and `scenes/robotic_arm.tscn`
(base at (1.2, -2.2, 0.5) in `scripts/main.gd`; the folded arm is
the likely source of the black mass, but it does not read as an
arm in the shot).
Fix required: identify the black mass, light and shape it so it
reads as the parked arm (or move the parked arm clear of the
entry sightline); add restrained cargo, straps, rails and labels
so the bay reads as a working bay, not an empty box.
Verify: a bay shot from the hatch shows the arm, secured crates
and restraints, with no dominant unreadable black mass.

### V14 — Major — The EVA worker is a dark silhouette standing on a solar panel, untethered, beside a white-box satellite (Doc 06.2.4, Doc 15.2)

Evidence: `J15_eva_worker_close.png` — the worker is almost a
black silhouette against black space (front side unlit): torso a
black box, head a black sphere, no suit detail; he stands with
both boots flat on the blue solar panel itself; no tether line to
the satellite is visible; the satellite bus is a white box with a
blue top, a leaning grey antenna cylinder, and loose-looking
planks. `J14_worksite_approach.png` — the dark slab below the bus
(the work platform) reads as a detached solar panel floating with
a gap under the bus, because it has no visible struts.
Scene/file: `scripts/main.gd` `_spawn_eva_worker()` places the rig
at worksite-local (2.2, 0.6, 1.2), facing the bus from the panel;
`scenes/world/satellite_worksite.tscn` — bus 2 × 2 × 2, panels
4.2 × 0.08 × 1.6, work platform 3 × 0.2 × 2 at (0, -2, 1.5) with no
connecting structure.
Fix required: a soft fill/earthshine light on the EVA side so the
suit reads; place the worker at the bus module on footholds, with
a visible tether to the satellite; give the satellite panel
struts, a readable replaceable module and tool detail; connect the
work platform to the bus with visible structure.
Verify: a 3 m worker closeup shows suit detail, a tether, and work
at the module — not a silhouette standing on a panel.

### V15 — Major — Stars are grey rectangles and dashes, not points of light (Doc 15.2)

Evidence: visible in every exterior shot, clearest in
`J03_nav_screen_close.png`, `J07_station_approach_50m.png`,
`J14_worksite_approach.png` and `J19_earth_from_eva_exit.png` —
the sky is scattered with small grey rectangles, dashes and
squares.
Scene/file: `assets/shaders/stars.gdshader` — direction is
quantised into cells (`floor(d * 160.0)`) and each lit cell fills
a whole cell, so stars render as blocky rectangles, worse under
software rendering but structural to the shader.
Fix required: round, soft point stars with varied brightness and
size; do not fill whole quantised cells.
Verify: exterior shots show point stars with no rectangular or
dashed shapes at 1280 × 720.

### V16 — Major — The first-person arms and legs read as smooth balloons intruding into every shot (Doc 15.2, Doc 05.2)

Evidence: bottom corners of J01–J06, J09–J11 and the blue domes
at the bottom of every exterior shot (J07, J12, J14, J16–J19) —
white capsules tipped with dark-blue spheres (arms/gloves) and
blue domes (legs/boots), with no fingers, cuffs, suit seams or
boot shape. They are visible even when the player is doing
nothing, including in space, where they read as balloons.
Scene/file: `scenes/player.tscn` — `ViewArms` capsule/sphere
primitives on the camera, `Legs` (`scripts/player/player_legs.gd`).
Fix required: suit-detailed arms (gloves, cuffs, accent) that read
as arms; park the arms lower/out of frame when idle and not
holding anything; show legs only when looking down.
Verify: spawn and exterior shots either show recognisable suit
arms or a clean frame without balloon shapes at the corners.

### V17 — Minor — The airlock hatch is a blank grey disc; no suit storage or tool racks are visible (Doc 05.2)

Evidence: `J05_airlock.png` — the hatch is a featureless metallic
disc filling the end wall, with no wheel, handle, hinge, label,
pressure gauge or window; two bare pipes run above it; a small
black shelf with a silver torus floats to one side; an orange
sphere (a loose physics object) intrudes at the lower left. No
suit storage or tool rack can be seen.
Scene/file: `scenes/shuttle_interior.tscn`, `AirlockHatch`
(cylinder face), airlock walls; Doc 05.2 requires hatch, suit
storage, equipment checks, tether, pressure-cycle interface and
tool racks.
Fix required: hatch hardware and labelling, a pressure indicator,
and visible suit-storage/tool-rack props.
Verify: an airlock shot shows hatch hardware and the storage/rack
props, with no loose object intruding into the frame by default.

### V18 — Minor — The middeck checklist text is clipped and oversized; bunks read as wall crates; the table is bare (Doc 05.2, Doc 05.8)

Evidence: `J04_middeck.png` — the checklist sheet fills the left
third of the frame with text running off its own edge
("PRE-FLIGHT", "HATCH SEALE…", "POWER — MA…", "O2 21% NOM…");
sleeping bags are flat grey boxes mounted on the wall; the table
is a bare white slab; one stool is a fabric-textured cube.
Scene/file: `scenes/shuttle_interior.tscn` — `ChecklistSheet`,
`ChecklistSheet2` (label-texture planes), `BunkFrame*`,
`SleepingBag*`, `TableTop`.
Fix required: size the checklist planes to their panels and wrap
the text inside them; give bunks bedding shape and straps that
read as bunks; put ordinary objects on the table.
Verify: a middeck shot shows the full checklist text inside its
panel and bunks that read as bunks.

### V19 — Minor — The debris field has no visual identity at approach distance (Doc 06.2.5, Doc 02.4)

Evidence: `J16_debris_field.png` — about six tiny beige/blue boxes
scattered in a black void, indistinguishable from the rectangular
stars (V15); no cluster, no landmark, no lost cargo or pod
identifiable at 20 m.
Scene/file: `scenes/world/debris_field.tscn` — 20+ pieces of
0.2–0.6 m spread over ±20 m, plus a case and a pod, all small and
unlit at approach range.
Fix required: a denser, more varied wreckage cluster with a
recognisable centrepiece, and a nav cue; pieces must read as
wreckage, not specks, at approach distance.
Verify: an approach shot shows a recognisable field with
identifiable wreckage.

### V20 — Minor — The derelict reads as a clean blue toy, not a wreck; its logs and unusual object are invisible as such (Doc 06.2.6)

Evidence: `J17_derelict.png` — two flat blue boxes (one darker,
rotated 18°), one tilted blue panel, a thin antenna line, and a
small brown sphere stuck on the hull face like a rivet. No torn
edges, scorch, exposed structure, drift damage or lighting that
says "abandoned"; no log marker or unusual object is identifiable.
Scene/file: `scenes/world/derelict_asset.tscn` — `HullMain`
6 × 2.5 × 3, `HullBroken` 3 × 2 × 2.5, panels, 0.5 × 0.35 log
meshes, `UnusualObject` sphere radius 0.3.
Fix required: damage geometry (torn/offset panels, exposed
interior, scorch variation), visible log markers and a distinct
unusual object.
Verify: approach and close shots show damage and identifiable
logs/object.

### V21 — Minor — The work platform reads as a table; the hoops float unsupported and are barely visible (Doc 06.2.7)

Evidence: `J18_work_platform.png` — a dark-blue flat slab on two
thin legs, thin grey rail lines, two small blue tori floating
above it (edge-on, reading as flat discs), a small ball and a
dark console box with a teal top.
Scene/file: `scenes/world/work_platform.tscn` — platform
8 × 0.3 × 6, four 0.3 truss posts, hoops (torus inner 0.55 /
outer 0.7) at y 2.2 with no supports.
Fix required: real truss structure under and around the deck,
supported hoops in a contrasting colour, a readable console.
Verify: an approach shot shows a structure, not a table, with
clearly visible hoops.

### V22 — Minor — The HUD docking readout shows internal snake_case ids in every view, including inside the station deck (Doc 15.6, Doc 13.2)

Evidence: "Docking meridian_station: dist 24.2 m…" across the top
of `J09_social_deck_entry.png` and `J10_conversation_2m.png`;
"Docking kestrel_hauler…" in `J12_cargo_approach.png` /
`J13_cargo_close.png`. The readout is present in interior shots
where no docking is happening, with a negative alignment value
(-1.00) that reads as an error.
Scene/file: HUD docking label (`scripts/ui/hud.gd`,
`scripts/main.gd` docking readout), fed the internal location id.
Fix required: display names ("Meridian Station", "Kestrel
Hauler"); show the readout only while approaching/docking.
Verify: deck and flight-deck shots show no internal ids and no
docking readout when not docking.

### V23 — Minor — From spawn, the Earth window reads as a framed TV picture, not a window (Doc 05.9, Doc 15.6)

Evidence: `J01_flight_deck_spawn.png` — Earth is a small disc
centred in a black rectangle with a thick frame, flanked by two
black screen rectangles; there is no window depth, mullion or
sense of looking through a hull opening.
Scene/file: `scenes/shuttle_interior.tscn` window frame boxes
around a flat `WindowGlass` plane; Earth at (0, 14, -160),
radius 20 (`scenes/earth.tscn`).
Fix required: a larger aperture with frame depth, and Earth
larger/closer so it fills the window from the spawn viewpoint
(see also V5 for the seat view).
Verify: a spawn shot reads as looking through a window at a
planet, not at a screen showing one.

### V24 — Minor — The chest pack reads as an oversized signboard (Doc 15.2)

Evidence: `J10_conversation_2m.png`, `verification/07_mocap_midpose.png`,
`J15_eva_worker_close.png` — the chest pack is a large flat box
covering most of the torso front, and the patch text sits on it
like a placard ("PILC", "OZ", "EVA"). From the side (J09) the
pack plus the grey backpack make the torso a stack of boxes.
Scene/file: `scenes/npc/suit_rig.tscn` — chest pack
0.34 × 0.22 × 0.08 on a 0.54 × 0.62 torso; backpack
0.44 × 0.52 × 0.16.
Fix required: slim the pack, integrate it into the torso with
straps and detail, and keep the patch small and bordered.
Verify: front and side shots at 2 m show a suit torso, not a
signboard stack.

### V25 — Minor — Social-deck furniture is bare boxes: blank table, box seats, blank teal console slabs (Doc 06.4, Doc 15.2)

Evidence: `J09_social_deck_entry.png` / `J20_social_deck_reverse.png` —
a bare white disc table with a blue rim and nothing on it; seats
are brown boxes with teal slabs; console screens are blank teal
rectangles.
Scene/file: `scenes/world/station.tscn` — `SocialTable`
(cylinder), `Seat1–4` (0.6 cubes), `Console1/2` with
`ConsoleScreen1/2` (plain emissive material, no content).
Fix required: table props, shaped seats, console screens with
readable content or clear off-state.
Verify: a deck shot shows furnished, used-looking furniture.

### V26 — Minor — Interact prompts are screen-centre text with no indication of their target (Doc 13.2, Doc 15.6)

Evidence: "T: talk" over the table (J09), over a thigh (J10),
"T: rest" mid-air (J04), "T: suit accent" with no visible target
(J05). The prompt is always at screen centre regardless of what
the player is facing, so in a room with six crew it does not say
who or what will be used.
Scene/file: HUD prompt label (`scripts/ui/hud.gd`
`set_prompt`); prompts are set from the interaction ray in
`scripts/main.gd`.
Fix required: name the target in the prompt ("T: talk to Pilot
Novak") or add a reticle/highlight on the target.
Verify: deck and cabin shots show prompts that identify their
target.

## Checked and not found (visual scope)

- Through-wall sightlines: none observed. The deck is enclosed in
  J09/J20 (no space visible through wall joints), the shuttle
  hull is solid in J19, and nameplates are correctly occluded by
  nearer geometry in J20 ("ilot Novak" is a clipped-by-occlusion
  fragment, covered by V7).
- Grey ovals: confirmed present and sourced (V8); the "mushroom"
  reading is not an artefact of one shot — the motif is in the
  texture file itself.
- Walk cycle: cannot be judged from stills, and none is claimed:
  per README the crew glide in zero-G and there is no walk cycle
  by design. Not counted as a finding. Motion quality of the
  mocap clips (glide/talk/react/wave/reach_inspect) was not judged
  from stills; only the frozen mid-pose in shot 07 was viewed, and
  it shows real raised-forearm posing on primitive geometry.
- No faces: verified — see V6. No facial animation exists by
  design (README), and no face is visible at any distance because
  the visor is opaque.
- Screens: the NAV/SYSTEMS text IS readable at ~1.2 m (J03) —
  that part of the earlier readability fix held. The checklist
  sheet (V18) and the mission board (V2) are the readability
  failures, not the flight-deck screens.
- Accent colours: the six accents in `data/npcs.json` are distinct
  hues and do distinguish crew at close range from the front
  (blue Novak vs purple-striped Park in J09/J10, teal EVA worker
  in J15). They fail from behind, where only a thin stripe shows
  and all backpacks are identical grey boxes — folded into V6.

## Counts

- Blockers: 3 (V1, V2, V3)
- Majors: 13 (V4–V16)
- Minors: 10 (V17–V26)
- Total findings: 26

## Overall assessment (honest)

This is not a realistic-looking game, and in software rendering it
does not read as a grounded, cinematic spacecraft either (Doc 15.1).
What the player actually sees, constantly, is: beige walls covered
in stains and grey mushroom shapes; flat grey box seats and blank
consoles; a small blobby Earth behind a TV-like window frame that
is half-covered from the pilot's seat; a station made of boxes
with a hula-hoop ring and planks that look unattached; a cargo
craft that is a smooth two-tone tube; and a social deck whose
ceiling light is a bar across the player's face, whose mission
board is behind a wall, whose floor is a metre below everyone's
feet, and whose crew are capsule-limbed figures with bowling-ball
heads, overlapping name tags, and their backs to the door.

The parts that work visually are narrow: the flight-deck screens
are readable up close; the deck is at least enclosed; the crew
accents do separate people at close range from the front; the
Earth rim reads as atmosphere from outside. The mocap baking is
real recorded motion, and the frozen wave pose in shot 07 proves
the clips drive the rig — but motion cannot rescue geometry that
is boxes, capsules and spheres, and no still in this pass shows a
suit, a station, a satellite or a room that would be mistaken for
a real or filmic object at the distance the player actually uses
it.

The three blockers (light strip, board behind the wall, floating
floor level) should be fixed before any polish pass, because they
make the social hub — the game's main social space — unreadable
and incoherent on entry. After them, the highest-value work is
the texture set (V8/V9: the mushroom ovals and the blotches poison
every interior), the suits at conversation distance (V6/V7), and
Earth (V4/V5). None of this can be signed off as realistic from
this VM: SDFGI/Forward+ rendering was unavailable here, so Vatsal
must re-judge lighting, materials and frame rate on his Mac after
the geometry and texture fixes land, with fresh screenshots from
the same genuine viewpoints used here.
