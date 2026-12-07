# RE-JUDGE R2 — Visual regression (Cycle 1 visual findings V1–V26)

Judge: Re-Judge R2 (visual regression). Judge only; nothing in
`~/workspace/orbit-zero-game/godot/` was edited. All render drivers
(`tools/rejudge2_shots.gd`, `rejudge2b_shots.gd`,
`rejudge2c_shots.gd`) were written in a scratch copy only
(`cp -r` to `/tmp/rejudge2-godot`). The original
`tools/render_shots.gd` was not touched.

## Method and limits

- Docs re-extracted first by this judge: unzipped
  `~/workspace/user/files/ORBIT_ZERO_Updated_Game_Documentation_0_t7ez.zip`
  to `/tmp/rejudge-docs` (25 files, Docs 01–21 plus manifest,
  glossary, decisions, README). Doc 15 (visual direction and
  ingredients), Doc 05 and Doc 06 were used as the visual
  reference. `council/judge3-findings.md` was read in full, and the
  Cycle 3 section of `godot/GAP_AUDIT.md` (Fix C changes, harness
  and admitted partials) was read in full.
- 37 fresh screenshots were rendered under Xvfb / OpenGL3
  (Mesa llvmpipe, software rendering) with the pinned Godot 4.7.2
  binary, moving the real Player camera exactly as
  `render_shots.gd` does. Every screenshot was viewed by this
  judge. All shots returned err=0 at 1280x720, and the render log
  confirmed each camera position equalled the requested position
  (station base (0, 0, -400), worksite drifted to
  (-158.02, 60.15, -350), cargo drifted to (182, 40.05, -300),
  debris (1.94, -79.76, -500), derelict (-318.09, -39.70, -450),
  platform (121.86, -59.64, -380); live bases were re-read for
  every exterior shot). Crew was NOT staged: NPC schedules were
  left running and all six NPCs logged at y = 0.00. The EVA worker
  logged at worksite-local (1.85, 0.35, 0.55), rotation.y 1.57.
- Genuine viewpoints: spawn, both pilot seats (Judge 3's exact
  seat positions), NAV closeup, middeck, airlock, payload bay
  (two angles), deck entry at eye height, deck reverse, deck
  board view, wall closeup (two attempts), conversation at 2 m
  (front, computed from the NPC's facing direction, in-bounds),
  suit rear, station approach and docking port, cargo approach /
  close / port, EVA worker at 3 m (two angles), worksite
  approach, debris approach and close, derelict approach and
  close, work-platform approach and close, Earth closeup and
  from the EVA exit side, plus centre/forward seat diagnostics
  and a checklist closeup.
- Two viewpoint failures are recorded honestly and are NOT used
  as evidence: `r2_15_deck_wall_closeup.png` aimed at the wall
  from 0.75 m but landed on the Mission Board face (the board
  protrudes at x 2.35, z 10.2), so it shows the board, not the
  wall — it was re-shot as `r2_34` at a bare wall stretch
  (z 8.2). `r2_33_conv_rear.png` placed the camera outside the
  deck (the NPC faced the hatch wall, so its "rear" position was
  past the wall) and shows only wall panels; rear-accent
  evidence instead comes from `r2_17`, `r2_32` (Reyes, back
  view) and `r2_12`. `r2_16` (first conversation attempt) used
  the facing sign backwards and shows crew backs from inside
  furniture; the corrected front shot is `r2_32`. The
  look-down legs shot (`r2_09`) did not hold its pitch: the
  player controller reset the camera over the settle frames, so
  no legs are visible in it and the legs part of V16 is
  unverified by this pass (see V16).
- LIMIT, as in Judge 3: software rendering under Xvfb/OpenGL3.
  The run warned "SDFGI is only available when using the
  Forward+ renderer", so Forward+ lighting, SDFGI, glow and
  shadows on a real GPU were NOT judged. Frame rate and
  real-GPU/Forward+ look can only be judged by Vatsal on his
  Mac. What is judged here is geometry, texture, framing,
  staging and readability, which software rendering shows
  faithfully. Nothing in this report calls the game realistic.

## Screenshots (fresh, this pass)

All in `~/workspace/orbit-zero-game/council/rejudge2/`:

- `r2_01_spawn.png`, `r2_02_pilot_seat_right.png`,
  `r2_03_pilot_seat_left.png`, `r2_04_nav_closeup.png`,
  `r2_05_middeck.png`, `r2_06_airlock.png`,
  `r2_07_payload_bay.png`, `r2_08_payload_bay_side.png`,
  `r2_09_look_down_legs.png`, `r2_10_earth_closeup.png`,
  `r2_11_earth_eva_exit.png`, `r2_12_deck_entry.png`,
  `r2_13_deck_reverse.png`, `r2_14_deck_board.png`,
  `r2_15_deck_wall_closeup.png` (board face, see above),
  `r2_16_conversation_2m.png` (backs, superseded),
  `r2_17_suit_rear_2m.png`, `r2_18_station_approach.png`,
  `r2_19_station_port.png`, `r2_20_cargo_approach.png`,
  `r2_21_cargo_close.png`, `r2_22_cargo_port_close.png`,
  `r2_23_eva_worker_3m.png`,
  `r2_24_eva_worker_tether_side.png`,
  `r2_25_worksite_approach.png`, `r2_26_debris_approach.png`,
  `r2_27_debris_close.png`, `r2_28_derelict_approach.png`,
  `r2_29_derelict_close.png`, `r2_30_platform_approach.png`,
  `r2_31_platform_close.png`, `r2_32_conv_front.png`,
  `r2_33_conv_rear.png` (failed viewpoint, see above),
  `r2_34_wall_closeup_bare.png`,
  `r2_35_checklist_close.png`, `r2_36_seat_forward.png`,
  `r2_37_seat_centre.png`.

## Verdicts

Verdict scale: FIXED means the finding's core defect is no longer
visible at the verify viewpoint Judge 3 specified; a residual
cosmetic issue is noted in the same row and does not by itself
reopen the finding. STILL BROKEN means the core defect is still
visible, even where Fix C improved part of it; the improvement
is credited in the row. The known partials from GAP_AUDIT.md
(V6 face-in-visor, V13 arm mass, V14 tether/module/platform,
V19/V20/V21 coverage) were all re-rendered here and are
confirmed or refuted on fresh evidence below.

| # | Severity | Verdict | Evidence (fresh screenshots) |
|---|---|---|---|
| V1 | Blocker | FIXED | `r2_12_deck_entry.png`: no bar at eye height; the strip now runs along the ceiling (`r2_14`, `r2_17`) and reads as a ceiling fixture. Crew heads and the far wall are visible on entry. |
| V2 | Blocker | FIXED | `r2_12`, `r2_14`: Mission Board is inside the deck on the left wall, teal face with legible `MISSION BOARD` title, seen from the entry and from the table; `POWER BUS` panel beside it, face readable. No mission rows on the 3D board, by design per GAP_AUDIT (readable list stays in the HUD board). |
| V3 | Blocker | FIXED | `r2_17`, `r2_32`: crew boots sit on the single grey floor with no visible gap; table, seats and consoles stand on the same floor. Render log: all six NPCs at y = 0.00, floor top at y = 0. The floating-floor defect is gone. |
| V4 | Major | STILL BROKEN (improved) | `r2_10_earth_closeup.png`: several separate landmasses and 2–3 broken cloud patches instead of one blob; rim thinner at the top. But the land is flat mustard with smooth rounded blob edges, no indented coastlines, bays or islands; clouds are still blobs; faint horizontal banding crosses the ocean. `r2_11` shows the same blob-coast Earth at distance. The "recognisable coastlines" requirement is not met. |
| V5 | Major | STILL BROKEN | `r2_02` / `r2_03` (Judge 3's exact seat positions, (0.85, 0.2, -2.2) and (-0.85, 0.2, -2.2)): an unidentified pale flat bar cuts horizontally across the full frame and slices Earth in half, and the SYSTEMS/NAV screen still overlaps the window edge (clipped at the frame edge). Fix C's seat shot (`fixc_03`, camera at -2.6 aimed up at Earth) avoids the bar; the centre diagnostic `r2_37` and forward diagnostic `r2_36` are also clean. So the defect survives at the specified seat positions, exactly as Judge 3 specified the verify. The bar's scene identity could not be established from the shots and is not guessed here. |
| V6 | Major | STILL BROKEN (known partial confirmed) | `r2_32_conv_front.png` (Novak, 2 m, front): the head is a tan/gold sphere inside a clear helmet bubble with a dark visor band — no face, no eyes discernible, matching GAP_AUDIT's own admission ("the face and eyes are not discernible"). Arms/legs are still white/grey capsules with black sphere hands and visible gaps at shoulder/elbow/knee. Fixed sub-part: `PILOT` is now fully legible on the chest patch. Accent stripes and the patch read from behind (`r2_17`, `r2_32` Reyes). |
| V7 | Major | FIXED (residual) | `r2_12`, `r2_32`: nameplates are short single words, staggered, and do not overlap each other; no stacked pile. Residual: in `r2_14` at close range, `Novak` overlaps the COMMS HUD text at the top right and `Park` overlaps the objective line at the top left (GAP_AUDIT admits one such overlap). Plates themselves stay readable. |
| V8 | Major | FIXED | No grey ovals or brown stalks in any interior shot (`r2_01`, `r2_12`, `r2_34`, `r2_05`, `r2_06`). `r2_34_wall_closeup_bare.png` at 0.75 m shows flat beige panels, one seam and dash scratches, with no ellipse/streak motif. |
| V9 | Major | STILL BROKEN (improved) | The large grime blotches are gone; at room distance the walls read as a panel grid (`r2_01`, `r2_37`). At 0.75 m (`r2_34`), the wall is still a flat beige blur: one dark seam line, a blank white label plate, almost no fasteners, and scratches still render as dotted/staircase dashes. The "crisp seams and fasteners, no dotted scratches" requirement is not met at close range. |
| V10 | Major | FIXED (residual) | `r2_18_station_approach.png`: one connected, lit station — spokes meet the ring, solar panels have booms/braces, lit windows, mast and white guide sticks, approach side lit. `r2_19_station_port.png`: ring, grey/brown port disc, mint beacon, guides and a small `DOCKING` label; the station name label is unreadably small and panels read as thin lines end-on. Residual: the ring is still oversized with empty interior and the modules still read as flat-shaded boxes with a smooth torus, as GAP_AUDIT admits. |
| V11 | Major | STILL BROKEN (improved close-up) | `r2_21_cargo_close.png`: hull seams/rings, container clamps and black straps, panel boom, thrusters — a real improvement, and the harsh two-tone split is softened. But `r2_20_cargo_approach.png` (end-on) is still a smooth blue dome with a grey ring and blank blue disc, `DOCK` label below, containers as plain boxes behind it — not identifiable as a cargo vehicle, no markings readable; `CARGO` labels are tiny in `r2_21`/`r2_22`, and the teal port guides in `r2_22` float detached from the hull. The end-on criterion is not met. |
| V12 | Major | STILL BROKEN (improved) | `r2_36`: the left seat reads as a chair from the front (bolsters, brown patches), but `r2_01`/`r2_37` from behind show flat grey textured boxes on single legs with brown patches, still crate-like; no harness reads from behind. Consoles in `r2_37` are still blank teal slabs with two loose cubes each (the "buttons" sit on the slab, not seated into an instrument face); the readable NAV/SYSTEMS content lives on the separate wall screens (`r2_04`, glyph overlap still visible there — see NB5). |
| V13 | Major | STILL BROKEN (known partial confirmed) | `r2_07`/`r2_08`: the bay is brighter, the floor reads as grating, crates/rails/tie-downs are present. But the parked arm still fills the right half of the hatch view as a huge black mass with a giant orange hook/torus that does not read as an arm, and `ARM STOW` / `PAYLOAD BAY` labels read mirrored (see NB1). GAP_AUDIT admits the arm "still reads as a large dark mass" — confirmed. |
| V14 | Major | STILL BROKEN (known partial confirmed) | `r2_23` (3 m) and `r2_24` (tether side): the worker is lit and suit detail reads (teal stripes, backpack, visor band). But the worker still stands with both boots on the blue solar panel itself (foothold stirrups sit on the panel); no tether line reads — at most a thick dark waist-height bar in `r2_24` that ends mid-air at a tan block and reads as a plank, not a tether; the tan replaceable module is still a floating box beside the bus; the work platform below still reads as a detached slab with a gap (`r2_25`). All three partials GAP_AUDIT lists for V14 are confirmed. |
| V15 | Major | FIXED | `r2_10`, `r2_11`, `r2_18`, `r2_25`: stars are small round points of varied brightness. No grey rectangles, dashes or squares at 1280x720 in any exterior shot. |
| V16 | Major | FIXED (legs unverified) | No balloon arms or blue leg domes intrude in any level interior or exterior shot (`r2_01`–`r2_08`, `r2_12`, `r2_18`, `r2_25`): the viewmodel is parked/hidden when idle and empty-handed, as designed. The legs-when-looking-down part could NOT be verified: `r2_09` did not hold its downward pitch (see Method), so no legs appear in it and no claim is made about them. |
| V17 | Minor | STILL BROKEN (improved, new defect) | `r2_06`: hatch wheel, spokes, hinges, pressure gauge and a suit locker / tool rack are present — the blank disc is gone. But `AIRLOCK` and `PRESSURE 101 KPA` read mirrored/reversed from the cabin side (see NB1), the locker reads as a dark slab with a cylinder and no visible helmet/hose, and the orange physics sphere still intrudes at the bottom-left corner (also in `r2_05`). |
| V18 | Minor | STILL BROKEN (improved) | Table props are present (`r2_05`: mug, data pad, packet; prompt `T: eat`). But no checklist text is readable in any shot: `r2_05` shows no checklist sheet in the middeck view, and `r2_35_checklist_close.png` (1.3 m from the sheet position) shows only blank light wall panels and the bunk boxes, with no text. Bunks still read as flat grey wall boxes with black tops (`r2_05`, `r2_35`). |
| V19 | Minor | STILL BROKEN (coverage rendered here) | `r2_26_debris_approach.png` (~20 m) and `r2_27_debris_close.png` (~8 m), which Fix C did not render: a denser cluster of ~12 clean beige/blue boxes and planks around one beige centre cube with a blue plank and a teal sphere; a small `DEBRIS FIELD` label. No torn wreckage, scorch, cables, pod or case reads as wreckage at approach distance; the pieces still read as clean coloured boxes. |
| V20 | Minor | FIXED (residual) | `r2_28_derelict_approach.png` and `r2_29_derelict_close.png`, which Fix C did not render: brown/dark torn and tilted panels, emissive teal log frames with yellow beacons, bent antenna lines, and a distinct gold ringed signal object. No longer a clean blue toy. Residual: at close range a huge blank light-blue panel fills the top-right of `r2_29` and the loose panels read as disconnected sheets; the breach interior is not clearly identifiable. |
| V21 | Minor | FIXED (residual) | `r2_30_platform_approach.png`, which Fix C did not render: X-braced truss under the deck, orange rails, two clearly visible glowing amber hoops, console with teal top. It reads as a structure, not a table. Residual: in `r2_31_platform_close.png` the hoops read as floating amber discs with no visible support posts, and no solid deck plate is visible from that angle. |
| V22 | Minor | STILL BROKEN | Display names are fixed everywhere (`Meridian Station`, `Kestrel Hauler` in `r2_12`–`r2_14`, `r2_18`–`r2_22`; no snake_case ids seen). But the docking readout is still shown in interior shots where no docking is happening — inside the social deck in `r2_12` (`dist 24.3 m, align -1.00`), `r2_13` (`ALIGNED — capture ready` while standing in the deck), `r2_14`, `r2_32` — with negative/zero alignment values that read as errors. The "show only while approaching/docking" requirement is not met. |
| V23 | Minor | FIXED (residual) | `r2_01_spawn.png` and `r2_37_seat_centre.png`: the window now has frame depth, side reveals and a sill, Earth fills most of the aperture, and it reads as looking through a hull opening rather than at a TV. Residual: the centre mullion exactly bisects the Earth disc in both shots, since Earth is centred on x = 0. |
| V24 | Minor | STILL BROKEN (improved) | `r2_32` (front) and `r2_24` (EVA): the patch is smaller, bordered and fully legible (`PILOT`, `EVA`, `CMD` on the back). But the chest pack is still a flat box covering the torso front, and with the grey backpack the torso still reads as a stack of boxes from the front and side. |
| V25 | Minor | STILL BROKEN (improved) | `r2_12`/`r2_14`: the table has props (cup, box, pad), consoles carry `CREW`/`CARGO` labels, bezels and a glowing strip (`r2_17`). But the seats are still plain brown boxes from behind and from the entry (the large brown boxes flanking `r2_12`), and console screens show at most a label and a glow, with no readable content. GAP_AUDIT admits seats "still read as plain boxes" from behind — confirmed. |
| V26 | Minor | FIXED (residual) | Prompts name their targets in the Judge 3 scenario: `T: talk to chen/novak/reyes` (`r2_12`–`r2_14`, `r2_32`), `T: mission board` (`r2_15`), `T: robotic arm` (`r2_07`). Residual: `T: eat` (`r2_05`) and `T: suit accent` (`r2_06`) still do not name the object they act on. |

## Known partials — summary

- V6 face-in-visor: CONFIRMED still broken. No face or eyes in
  `r2_32`; GAP_AUDIT's admission stands.
- V13 arm mass: CONFIRMED still broken. Black mass plus orange
  hook in `r2_07`/`r2_08`.
- V14 tether/module/platform: CONFIRMED still broken on all
  three parts (`r2_23`–`r2_25`): tether does not read, module
  floats, platform detached; worker still stands on the panel.
- V19/V20/V21 screenshot coverage: RENDERED HERE.
  V19 still broken, V20 and V21 fixed on their approach
  criteria (see table).

## New visual defects found this pass

- NB1 — NEW, Major: mirrored diegetic labels. `AIRLOCK` and
  `PRESSURE 101 KPA` read backwards in `r2_06_airlock.png`;
  `ARM STOW` and `PAYLOAD BAY` read backwards/mirrored in
  `r2_08_payload_bay_side.png`. The label planes face away
  from the side the player reads them from. This is
  introduced by the Fix C labelling work; no mirrored label
  was reported by Judge 3. Fix: flip the label planes (or
  their text) so they read correctly from the cabin/bay side
  the player stands on, and check every other new Fix C
  label the same way.
- NB2 — Observation, not a new finding: the pale bar in
  `r2_02`/`r2_03` is unidentified from the shots (absent at
  the centre and forward seat positions, `r2_36`/`r2_37`).
  It is counted under V5, not as a separate finding.
- NB3 — Observation: in `r2_13_deck_reverse.png` a crew
  member gliding close to the camera fills the right half of
  the frame with a black backpack silhouette; unstaged crew
  can block the reverse deck view. Not counted as a finding:
  it is a consequence of free-floating crew, not a defect
  in the room.
- NB4 — Residual, pre-existing: the loose orange physics
  sphere still intrudes into the middeck (`r2_05`, right
  edge) and airlock (`r2_06`, bottom left) frames, as Judge 3
  noted for the airlock.
- NB5 — Residual, pre-existing (Fix B): diegetic NAV/SYSTEMS
  screen text still shows overlapping/clipped glyphs
  (`SPD 0 0 M/S`, `PWR ON' .GT ON` in `r2_04`, `r2_37`).
  GAP_AUDIT notes this rendering is Fix B's
  `screen_display.gd`, untouched by Fix C.
- NB6 — Minor observation: faint horizontal banding is
  visible across Earth's ocean in `r2_10_earth_closeup.png`
  (shader banding under software rendering; confirm on a
  real GPU before treating it as a defect).

No new Blocker-severity defect beyond the three original
Blockers was found. NB1 is the one genuinely new defect; it
is Major, not Blocker, because it affects label readability
in two compartments rather than making a view unusable.

## Counts

- Blockers: 3 confirmed FIXED (V1, V2, V3), 0 still broken.
- Majors (V4–V16): 5 fixed (V7, V8, V10, V15, V16), 8 still
  broken (V4, V5, V6, V9, V11, V12, V13, V14).
- Minors (V17–V26): 4 fixed (V20, V21, V23, V26), 6 still
  broken (V17, V18, V19, V22, V24, V25).
- Total: 12 of 26 confirmed FIXED, 14 of 26 STILL BROKEN.
- Fix C's claim that all 26 are fixed is REFUTED: 14 findings
  still show their core defect on fresh screenshots from
  genuine player viewpoints, including 8 Majors.

## Overall assessment (honest)

The three Blockers are genuinely fixed, and that matters: the
social deck is now enterable and readable — the ceiling light
no longer crosses the player's face, the mission board and
panel are inside the room with legible titles, and everyone
stands on the same floor. The texture poison is gone (no
mushroom ovals, no blotch), the stars are points, the
first-person balloons are parked, the station reads as one
connected lit shape on approach, and the derelict and work
platform — never screenshot by Fix C — do read as a damaged
object and a truss structure on approach.

But the game does not look proper yet at the viewpoints a
player actually uses. From the pilot's seat at Judge 3's
exact positions, a pale bar still slices Earth in half and a
screen still overlaps the window. At conversation distance
the crew still have no faces, capsule limbs with joint gaps,
and box torsos with box packs; the patch text is legible now,
but that is the only part of the suit that reads as finished.
The payload bay's parked arm is still a black mass with a
giant orange hook, the EVA worker still stands on a solar
panel with no readable tether beside a floating box, the
cargo craft still reads as a blank disc end-on, Earth still
has blob coasts, and the walls at arm's length are still
flat beige with dotted scratches. Two compartments now carry
backwards labels. A player spending time in the deck, the
cabin and at the worksite will see these constantly; they
are not edge cases.

What remains is therefore not polish: it is the suits at
conversation distance (V6/V24), the seat-window sightline
(V5), Earth (V4), the EVA worksite staging (V14), the
payload-bay arm (V13), and close-range wall/console/seat
detail (V9/V12/V25), plus the mirrored labels (NB1) and the
docking-readout gating (V22). None of this can be signed off
as realistic from this VM: SDFGI/Forward+ rendering, glow,
shadows and frame rate were unavailable here, so Vatsal must
re-judge lighting, materials and frame rate on his Mac after
the geometry and staging fixes land, from the same genuine
viewpoints used here.
