# JUDGE 4 — UI/UX & Accessibility findings (ORBIT ZERO council)

Judge scope only: HUD, tablet, dialogue/subtitles, mission board, interact
prompts, warnings, onboarding, discoverability, high-contrast prompts,
seated/standing, rotation speed, orientation stabilisation, keyboard remap
UI, text sizes/contrast, overlap/clipping. Multiplayer and VR are excluded
and were not judged. Docs 19-21 are research. Mouse/touch remapping is a
KNOWN gap (GAP_AUDIT Missing row 2) and is not re-reported as new, except
where the keyboard remap UI itself is affected (U20).

## Method

Read fresh, in full: Docs 01, 03, 05, 09, 13; GAP_AUDIT.md; README.md;
FUNCTION_INVENTORY.md; `scripts/ui/*.gd`; `scripts/core/input_setup.gd`;
`data/controls.json`; tablet/mission-board/dialogue code in
`scripts/main.gd`; plus `scripts/player/player_controller.gd`,
`scripts/missions/mission_manager.gd`, `scripts/shuttle/screen_display.gd`,
and the UI scenes in `scenes/ui/`.

Played the real game on a scratch copy only
(`cp -r ~/workspace/orbit-zero-game/godot /tmp/judge4-godot`; the original
was never edited). Five driver scripts in the copy
(`tools/judge4_a.gd`, `judge4_b.gd`, `judge4_c.gd`, `judge4_d1.gd`,
`judge4_d2.gd`, `judge4_d3.gd`) drove the main scene under
`xvfb-run` 1280x720 with the OpenGL 3 driver, using real mouse clicks
(`Input.parse_input_event`) and real key presses where stated. Screenshots
are in `~/workspace/orbit-zero-game/council/judge4/`. The pre-existing
`user://` save on this VM was backed up before the runs and restored
byte-identical afterwards; test photos written by the drivers were removed.

Findings marked CODE-ONLY were established by reading code/scenes/data
only, because the state could not be driven faithfully in the time
available; the evidence states exactly how far the playthrough got.
Everything else was observed in the running game. One driver artefact is
disclosed: an early run pressed Esc while the mission board was open via
a UIManager bypass (not the in-game interact path), leaving the tree
paused and contaminating later steps in that run. The affected claims
(travel-accept, photo tab) were re-tested clean in later runs; the
contaminated results are not filed as findings.

Severity: Blocker = player cannot learn or use a required control/UI.
Major = misleading/stale/overlapping UI, undiscoverable feature, or an
accessibility setting that does not work. Minor = wording/spacing slip.

## Findings

### U1 — Blocker — Doc 13.5 — Settings panel overflows the viewport; most accessibility settings are unreachable by mouse

Evidence: Play. Tablet Settings tab builds 39 rows (7 scene rows + rotation
slider + 4 check rows + header + 26 remap rows) into `SettingsBox` with no
`ScrollContainer` (`scenes/ui/tablet.tscn` has scroll containers only for
Crew and Photos). Driver row measurement at 1280x720: sensitivity/thrust/
auto-brake/reduced-motion/volume/touch rows sit at y=-391..-169 (above the
viewport), rotation/high-contrast/seated/stabilisation/music at y=-127..40,
remap rows from y=52 down to y=1193, the last 12 remap rows (photo onward)
below y=720. Screenshot `13_tablet_settings_top.png` shows remap rows
spilling over the tablet header, tab buttons and Close button, and past the
panel bottom edge. The panel grows to fit its content and is centred, so
both ends are clipped. A real click on the seated checkbox (y=-44) did
nothing.
Fix required: wrap `SettingsBox` in a `ScrollContainer`, cap the panel
height to the viewport, and keep the header/Close inside the panel.
Verify: open Settings at 1280x720; every row is reachable by mouse with no
overlap; screenshot shows the full panel inside the viewport.

### U2 — Blocker — Doc 13.2 — Velocity/drift and orientation HUD labels are positioned off-screen

Evidence: Play + code. `scenes/ui/hud.tscn` `BottomLeft` (Velocity +
Orientation labels) reports global rect (1296, 656, 504x52) at a 1280-wide
viewport, i.e. entirely right of the screen, in every run. No
velocity/orientation text appears in any HUD screenshot
(`04_hud_first_shift.png`, `05_subtitle_warning_default.png`,
`06_warning_high_contrast.png`, `18b_travel_accepted.png`), although the
labels' text values update correctly when read directly. The two Doc 13.2
HUD elements are therefore invisible in the running game at any width
(x = viewport width + 16).
Fix required: anchor `BottomLeft` to the bottom-left (anchors 0,1,0,1,
offsets 16/-64/520/-12 as intended).
Verify: re-run, print the rect (x must be 16), and screenshot while
drifting: "Velocity: … | Drift: …" and "Yaw … Pitch …" visible bottom-left.

### U3 — Blocker — Doc 13.3/12.3 — Travel picker offers 6 destinations but only 3 can be chosen

Evidence: Play + code. `_open_travel_picker` (`scripts/main.gd`) offers
Meridian Station, Kestrel Hauler, Satellite Worksite, Debris Field,
Derelict Asset, Work Platform, but `dialogue_box.gd:43` caps choices at
`mini(3, choices.size())`. Driver count: offered 6, shown 3
(`18_travel_picker.png` shows only the first three). Debris Field,
Derelict Asset and Work Platform cannot be selected as routes through
this UI at all.
Fix required: raise/remove the 3-choice cap for the travel picker, or
give travel its own picker UI listing all six.
Verify: open the travel picker; all six destination buttons are present
and each one sets the nav target (fuel charged, comms updated).

### U4 — Blocker — Doc 13.5/13.6 — Title-screen Settings starts a new game and wipes the in-memory state

Evidence: Play. Clicking Settings on the title screen calls
`_on_settings_requested` (`scripts/main.gd`), which, from TITLE with no
game started, calls `_start_game(true)`: `reset_to_defaults()`, starts
First Shift, opens the tablet over the live game (driver print: mode=3,
started=true, mission=first_shift, tablet visible; `03_title_settings.png`).
There is no return to the title screen from there except Pause > Quit to
Title, and any settings change in the tablet saves the reset state via
`SaveSystem.save_game`, overwriting the prior save. A player who only
wanted to adjust sensitivity or high-contrast before playing loses their
progress state.
Fix required: give the title screen its own settings UI that does not
start or reset a game, or open the tablet without resetting/starting.
Verify: from the title, change a setting, return to the title; Continue
still loads the previous save unchanged and no mission is started.

### U5 — Blocker — Doc 13.6 — How to Play is unreadable and cannot be closed with the mouse

Evidence: Play. The How to Play panel is 1414 px tall, centred, so its top
and bottom run off a 720 px viewport (label rect y=-287..1010, panel
y=-347..1067, Close button at y=1020; `02_how_to_play.png` shows the
middle of the list with no title and no Close button). There is no scroll
container. The text is a verbatim dump of `data/controls.json`
descriptions, including internal jargon ("Module D UI", "secure_mount",
"state secured, persisted", "Module C EVA controller", "E is roll, never
interact", "CONTRACTS.md decision"). It also teaches no procedure: no
travel, docking, EVA, photo framing, remap, or seated/standing.
Fix required: put the text in a `ScrollContainer` with the Close button
pinned on-screen, and rewrite it as plain player-facing instructions.
Verify: at 1280x720 all text is readable by scrolling, Close is clickable
without leaving the overlay, and no module/contract jargon remains.

### U6 — Blocker — Doc 13.2/13.6 — No interact prompt for grabbing, the core verb; switch prompts also fail

Evidence: Play + code. `_aim_prompt` (`scripts/main.gd`) has branches for
switch, NPC, board, mission_object, storage and activities, but none for
loose physics objects and none for a held object near a mount. Aiming at
the toolbox with the interaction ray colliding with it returned prompt
`''` (`07_prompt_toolbox.png` shows no prompt line). Aiming at a switch
also returned `''` because the ray hits the `StructureColliders` static
body first, and the prompt code has no `_find_actionable` fallback (the
interact handler does). The player gets no on-screen cue that F grabs,
R secures, or what T will do to a switch.
Fix required: add prompt branches for grabbable objects, held objects
near mounts, and switches via the same fallback the interact handler
uses; include the currently bound key (see U9).
Verify: aim at the toolbox, a switch, and a mount while holding an object;
each shows a correct prompt naming the bound key.

### U7 — Major — Doc 13.5 — Pause > Settings opens a tablet that does not respond while paused

Evidence: Play. Clicking Settings in the pause menu opens the tablet with
the tree still paused (driver: paused=true, mode=TABLET, tablet visible;
`24_pause_settings.png` shows the pause panel over the tablet). The tablet
uses default (inherit) process mode while the pause menu is
`PROCESS_MODE_ALWAYS` (`scenes/ui/pause_menu.tscn` process_mode=3), so
tablet controls are frozen: a real click on the tablet Close button at
(979,124) left the tablet visible while paused; after Resume the same
click closed it. The player can still escape via Resume, but the settings
they opened the tablet to change cannot be changed from there.
Fix required: make the tablet process while paused when opened from the
pause menu, or replace pause Settings with a working pause-time settings
panel, or remove the Settings button from the pause menu.
Verify: from pause, open Settings, toggle a setting, and close the tablet
without using Resume first.

### U8 — Major — Doc 13.5 — "Show touch controls" toggle does nothing in the live game

Evidence: Play + code. Setting `touch_controls_enabled=true` in Settings
leaves the `TouchControls` node non-existent: nothing in the game calls
`UIManager.show_touch_controls()` (grep over `scripts/` finds only its
definition). The overlay only appeared when the driver called it
explicitly. The toggle therefore promises an alternative input path that
never arrives. When forced visible (`22_touch_controls.png`), the left
joystick has no visible stick graphic or drag area, so a touch player
would not know where to drag; the action buttons do render.
Fix required: instantiate/show/hide the touch overlay from the setting in
`main.gd`/tablet, and give the stick a visible base/knob.
Verify: toggle on → overlay visible with a visible stick; toggle off →
hidden; stick drag moves the player.

### U9 — Major — Doc 13.5 — Interact prompts hard-code "T" and lie after a remap

Evidence: Code + play. Every `_aim_prompt` string in `scripts/main.gd`
is a literal starting "T:" / "Hold T:", never built from the live
bindings. The remap itself works (see "Verified working" below), so after
remapping Interact the prompts still say T. The same applies to the
"Hold T: inspect" EVA prompt. Mouse alternatives (middle button) are
never mentioned.
Fix required: build prompt strings from
`InputSetupScript.get_bound_key("interact")` (and the other actions),
falling back to the mouse button where relevant.
Verify: remap Interact to another key, aim at a switch; the prompt names
the new key.

### U10 — Major — Doc 13.5 — The [!] warning marker only appears when high-contrast mode is already on

Evidence: Play + code. `hud.gd show_warning` adds the `[!]` prefix only
`if high_contrast` is true; high-contrast defaults off. Driver prints:
default `'WARNING: O2 low: 25 percent…'` vs high-contrast
`'[!] WARNING: O2 low: 25 percent…'` (shots `05`/`06`). The GAP_AUDIT
Phase-2 note claims the marker as implemented without this condition.
The "WARNING:" text prefix does keep warnings from being colour-only, so
this is partial, not total, but the shape marker — the part a player
scanning quickly would notice — is gated behind the very setting a player
who needs it may not have found (see U1).
Fix required: always prefix warnings with `[!] `.
Verify: with high-contrast off, a warning reads `[!] WARNING: …`.

### U11 — Major — Doc 13.2 — Comms label is overwritten by the nav target and double-prefixed

Evidence: Play + code. `_update_hud_frame` sets `comms_text` to
`"NAV: " + target` when a route is set, then `hud.set_comms` prepends
`"COMMS: "`, producing `COMMS: NAV: meridian_station`
(`18b_travel_accepted.png`). With no route it reads
`COMMS: COMMS OK` (double prefix; the scene default is `COMMS: ONLINE`,
a third variant). Setting a route destroys the comms-status readout
entirely, and the target is shown as a raw id (see U22).
Fix required: keep comms status in its own label and show the nav target
in a separate label (or in the docking readout) using the display name.
Verify: with a route set, comms status and destination are both readable
and neither is double-prefixed.

### U12 — Major — Doc 09.1/13.4 — Mission board offers the active mission with no state, and hides locked missions entirely

Evidence: Play + code. The board lists First Shift with an Accept button
while the player is on First Shift step 1 (`16_board_top.png`); accepting
calls `MissionManager.start_mission`, which resets the objective index to
0, silently restarting the mission. `_add_mission_row`
(`scripts/ui/mission_board.gd`) shows no Active/Completed state, no
mission type/chapter, no required equipment, and no optional objectives.
The gated list (`get_available_missions`) silently omits locked and
reputation-gated missions, so the player never learns a requirement
exists or what would unlock a job. Only one reputation-gated mission
exists in data (`salvage_run`, station 10).
Fix required: badge Active/Completed, disable Accept for the active and
completed missions (or confirm before restarting), and show locked
missions greyed with their requirement.
Verify: board shows Active on the current mission, Accept is disabled for
it, and a locked mission is visible with its requirement stated.

### U13 — Major — Doc 13.6/09.3 — First Shift never names the keys, and its steps can pass without the skill being learned

Evidence: Play + code + data. Objective texts in `data/missions.json`
("Push off from a handrail…", "Grab the toolbox", "Stop your drift…")
name no key. The HUD objective and tablet show the same text with no key
hint, and no contextual hint appears when the player is stuck. In the
driver, look/stop/reach steps completed from scripted teleports and
standing still: `_check_objectives` (`scripts/main.gd`) completes
`stop_drift` when velocity stays under 0.15 m/s for 0.5 s (no drift is
ever required), and `reach` objectives complete on coordinate thresholds
(middeck z>0.5, airlock x>2.2, distance<6 m) with no handrail contact
required, although the step is "Traverse the handrail". Advanced controls
(H/J push-pull, arrow-key held rotation, X cameras, B auto-brake toggle,
travel, docking, EVA procedure, photo framing) are taught nowhere in any
UI: How to Play lists raw bindings only (U5), and no in-game help screen
exists.
Fix required: put the bound key in each objective/prompt line; require
handrail contact for the traverse step and prior motion for the stop
step; add a short second-stage briefing (or tablet help page) covering
travel, docking, EVA and photo framing in the order they are needed.
Verify: a new player can complete every First Shift step from on-screen
text alone; the stop step cannot pass without first moving; handrail
traverse requires touching a handrail.

### U14 — Major — Doc 09.1/13.3 — Tablet Objectives tab shows only the current objective

Evidence: Play. `09_tablet_objectives.png` shows two lines ("Current
objective: Push off…") and an otherwise empty panel. `_refresh_objectives`
(`scripts/ui/tablet.gd`) shows only `get_current_objective()`; there is
no mission title, briefing, step count (e.g. step 2 of 8), optional
objectives, or rewards, although `MissionManager` exposes the index and
the full mission dict. The player cannot re-read the briefing or see what
comes next after starting a mission.
Fix required: list all objectives with done/current/optional markers,
plus mission title, briefing and rewards.
Verify: Objectives tab lists all 8 First Shift steps with progress and
the briefing text.

### U15 — Major — Doc 03.2/07.3 — Crew tab is a static roster with raw ids; messages are buried under it

Evidence: Play + code. `11_tablet_crew.png` lists name — role —
`(meridian_station)` / `(radio)` verbatim from `data/npcs.json`, with no
trust, reputation, schedule/whereabouts, or any live state, although the
data carries schedules and trust thresholds. Messages (the Doc 3.2
"check messages" step) live at the bottom of this same tab under a
"Messages:" heading, newest last, with no timestamps shown (the stored
entries have times), no unread indicator, and no hint anywhere that
messages live here. The fallback text in `tablet.gd` also omits one crew
role from the live list.
Fix required: human location names, live trust/reputation and current
schedule place per crew member, and messages newest-first with time
under their own heading (or a Messages tab), with an unread marker.
Verify: Crew tab shows trust/whereabouts that change as the player acts,
and a new message is visible at the top with its time.

### U16 — Major — Doc 13.3 — Map is not centred as labelled, labels overlap, and it cannot be used to navigate

Evidence: Play + code. `_to_map(Vector3.ZERO)` returns (421.9, 290.3) in
the 700x360 map control — bottom-right, not the centre — while the
footnote reads "Shuttle at centre" (`10_tablet_map.png`). The Meridian
Station and Work Platform labels overlap each other. Routes to all
locations are drawn identically with no legend; distances appear only
with the nav-display upgrade; there is no way to click a location or set
a waypoint, so the map cannot set the route the travel picker sets (and
the picker itself is capped, U3). No player-set waypoints exist, only the
single `nav_target_id` flag.
Fix required: centre the shuttle (or fix the footnote), separate the two
overlapping labels, and make locations clickable to set the nav target.
Verify: labels are legible with no overlap, the shuttle position matches
the footnote, and clicking a location sets the route.

### U17 — Major — Doc 13.2/13.5 — Dialogue box covers the subtitle/prompt zone, and its choices do not look like buttons

Evidence: Play. The dialogue box occupies (80, 490, 1120x206), fully
covering the HUD subtitle/prompt area (604..704). Subtitles stay visible
behind it and bleed through the 0.96-alpha panel between the choice rows
(`15_dialogue.png` shows the start subtitle faintly through the middle
choice). Choice buttons render as near-plain text lines with only a faint
strip, barely distinguishable from the dialogue text itself, and there is
no keyboard way to choose (see U21).
Fix required: suppress/hide the HUD subtitle while dialogue is open, and
give choice buttons a visible button treatment (border/fill/hover).
Verify: no subtitle is visible behind an open dialogue box, and choices
are recognisably buttons.

### U18 — Major — Doc 12.6 — No fuel readout anywhere; the player learns about fuel only by failing to travel

Evidence: Code + play. Fuel is charged per route (5–40, distance/25) and
blocks `_set_nav_target` with a subtitle when low, but no HUD label,
tablet field, or board field shows fuel (grep over `scripts/ui/` and
`scenes/ui/` finds no fuel display). The only place fuel appears is
inside the travel-picker dialogue text ("Fuel 100. Docked: no.…").
A player who has spent fuel on two routes has no way to check the tank
before the third.
Fix required: add a HUD fuel readout (and a low-fuel warning threshold).
Verify: HUD shows fuel; after setting a route the number drops by the
charged cost; at low fuel a warning appears before the player travels.

### U19 — Major — Doc 05.7 — Diegetic screens show fake or static data

Evidence: Play + code. `screen_display.gd` computes NAV altitude/velocity
as slow sine waves (408 KM / 7.67 KM/S, drifting to 409/7.68 between
screenshots) unrelated to player motion or position; the COMMS screen is
the constant text "SIGNAL STRONG" regardless of the comms system state;
the SYSTEMS screen lists power/lights/comms but omits life_support,
although four systems exist. Doc 5.7 requires screens to display useful
information or offer an interaction.
Fix required: drive NAV figures from real motion/position (or drop the
figures), make COMMS reflect the comms system state, and list all four
systems.
Verify: toggling a switch changes the matching screen line; NAV figures
change with player velocity.

### U20 — Major (CODE-ONLY for the conflict/hidden-binding parts) — Doc 13.5 — Remap UI has no conflict check, hides second bindings, and uses raw action names

Evidence: Code + one play measurement. `rebind_action`
(`scripts/core/input_setup.gd`) erases only the target action's key
events, with no check whether another action already uses the new key,
so two actions can silently share a key. `_key_name_for`
(`scripts/ui/tablet.gd`) returns only the first key event, so
`move_down` shows "C" while two key events (C + Ctrl) exist (driver
print: shown key 67, total key events 2); rebinding it erases both
bindings without warning. Row labels are raw `snake_case` action names
(`move_forward`, `use_tablet`) instead of the human descriptions in
`data/controls.json`. Esc cancels a rebind with no on-screen hint, and a
new key cannot be Esc. Mouse/touch remap is the known GAP_AUDIT gap and
is excluded from this finding.
Fix required: warn/offer swap on duplicate keys, show all bound keys per
action, use the descriptions from `controls.json`, and show "Esc cancels"
while capturing.
Verify: rebinding onto an occupied key warns; `move_down` shows both keys
and keeps Ctrl after a rebind of C.

### U21 — Major (part CODE-ONLY) — Doc 13.5 — No keyboard way to close modals or resume; no menu focus

Evidence: Play + code. Tab does not close the tablet (driver: tablet
still visible, mode TABLET after Tab). Esc does not resume pause (driver
D3: still paused after a second Esc; only the Resume button works).
Esc in dialogue/board modes has no handler: `main.gd _process` returns
before `_handle_edges` for any non-PLAYING mode, and neither
`dialogue_box.gd` nor `mission_board.gd` handles Esc (CODE-ONLY). No
control anywhere calls `grab_focus` (grep over scripts/scenes: none), so
keyboard-only menu navigation has no starting point, and Tab is already
taken by the tablet toggle.
Fix required: Esc closes dialogue/board/tablet and resumes pause; set
initial focus on each menu's first/primary control.
Verify: each modal can be opened and closed, and pause resumed, using
only the keyboard.

### U22 — Minor — Raw internal ids are shown to the player

Evidence: Play + code. Visible strings include `meridian_station` (comms
label, route subtitle, docking readout), `replace_the_unit` ("(requires:
replace_the_unit)" on the board, `17_board_bottom_upgrades.png`),
`meridian_station`/`radio` crew locations (`11_tablet_crew.png`), and
mission ids in "Mission complete: first_shift" / "Mission accepted:
<id>" subtitles (`scripts/main.gd` `_on_mission_completed`,
`_on_mission_accepted`).
Fix required: map ids to display names everywhere player-visible.
Verify: no underscore ids appear in HUD, subtitles, board, or tablet.

### U23 — Minor (CODE-ONLY for the overwrite timing) — Subtitle slot: one line, fixed 5 s, no queue or history

Evidence: Code. `hud.gd show_subtitle` uses one label with a fixed 5.0 s
duration regardless of length; a new subtitle overwrites the previous
one instantly with no queue and no re-read path (only some lines reach
GameState messages). `_on_mission_completed` (`scripts/main.gd`) calls
`show_subtitle` for "Mission complete" and then immediately again for
the NPC reaction, so the completion line is always overwritten in the
same handler. There is no subtitle size or on/off setting.
Fix required: queue subtitles, scale duration to length, and keep a
short subtitle log (e.g. on the tablet).
Verify: mission completion text stays readable before the reaction line
appears.

### U24 — Minor — Photos tab thumbnails are too small to review; no time, no enlarge

Evidence: Play. A real photo saved under Xvfb renders as a 48x32
thumbnail (`20_tablet_photos_one.png`); the row shows only
"label — location" with no timestamp although the entry stores one, and
there is no click-to-enlarge. The colour-swatch fallback in
`tablet.gd _photo_swatch` (solid block when no file exists) reads as a
broken image rather than a placeholder.
Fix required: larger thumbnails, click to enlarge, show capture time,
and a labelled placeholder instead of a bare colour block.
Verify: a photo can be reviewed at a readable size with its time shown.

### U25 — Minor — Mission board sections have no hierarchy and upgrade buttons clip at the panel edge

Evidence: Play. In `16_board_top.png`/`17_board_bottom_upgrades.png` the
"Meridian Station directory" and "Upgrades…" headers use the same size
and weight as body text; upgrade Buy/Locked buttons are cut at the right
edge of the scroll viewport; directory and upgrades sit at the bottom of
one long scroll after all missions with no way to jump to them.
Fix required: styled section headers, a button column inside the scroll
width, and separate sections/tabs for missions, directory and upgrades.
Verify: all buttons are fully visible and clickable at 720p; sections
are visually distinct.

### U26 — Minor — Tablet tabs have no active-tab indication

Evidence: Play + code. `show_tab` (`scripts/ui/tablet.gd`) changes only
panel visibility; tab buttons look identical in every state (plain text
in `03_title_settings.png`/`09_tablet_objectives.png`), so the player
cannot tell at a glance which tab is open.
Fix required: apply a distinct style/focus to the active tab button.
Verify: the active tab is visually distinct on every tab.

### U27 — Minor — Settings list order and range mismatches; settings apply only on tablet close

Evidence: Play + code. `_build_accessibility_rows` appends the remap rows
after the "Settings save automatically." note, so the note sits mid-list.
The rotation slider spans 0.5–2.5 while `GameState.apply_settings_dict`
clamps to 0.3–2.5. Rotation/seated/stabilisation only take effect once
the tablet closes and player physics resumes (driver D2: in-tablet
rotation stayed 1.00, after close 2.50, camera y -0.35), with no note
telling the player.
Fix required: move the note to the bottom, align the slider range with
the clamp, and note that changes apply on close (or apply live).
Verify: note is last, ranges match, and the behaviour is stated on screen.

### U28 — Minor — Warnings are used for non-warnings

Evidence: Code. `_on_docked` calls `show_warning("Docked: …")` and
`_on_event_triggered` calls `show_warning("Event: <raw id>")`, putting
success/info text through the warning channel. Combined with U10, a
player learns to ignore the warning slot.
Fix required: use an info subtitle for docking/events; reserve warnings
for hazards, with human event descriptions.
Verify: docking shows an info line, not a WARNING line.

### U29 — Minor — Orientation readout is yaw/pitch numbers only, with no roll or level cue

Evidence: Code + play (content only; position is U2). `_update_hud_frame`
sets orientation to `"Yaw %.0f Pitch %.0f"` from body rotation only: no
roll, no upright/level reference, hard to interpret while rolled in 6DoF.
Fix required: add roll and a simple level/upright cue once U2 is fixed.
Verify: rolling the player changes the readout and the level cue responds.

### U30 — Minor — How to Play ignores remaps and misstates Tab

Evidence: Code + play. `title_screen.gd _load_controls_text` reads
`data/controls.json` from disk, not the live InputMap/GameState bindings,
so after a remap it still shows the defaults. It also describes Tab as
"Open/close the tablet", but Tab never closes it (U21, play-verified).
Fix required: build How to Play from live bindings and describe Tab
accurately.
Verify: remap a key, reopen How to Play, and see the new key; Tab is
described as open-only with Close named as the way out.

## Checked and working (no finding)

- Subtitle legibility: white text with 6 px black outline stayed readable
  against the bright cabin wall (`05b_subtitle_bright_wall.png`) and the
  dark floor; no legibility finding is filed for subtitles/prompts
  against bright backgrounds.
- High-contrast prompt change itself works: prompts/objective/warning turn
  yellow with a heavier outline when the toggle is on (`06_warning_high_contrast.png`).
  Only the gating of the `[!]` marker (U10) and the reachability of the
  toggle (U1) are findings.
- Keyboard remap persists and takes effect for reachable rows: clicking
  move_forward, pressing J, produced bound key 74, saved
  `key_bindings: {move_forward: 74}` in `user://orbit_zero_save.json`,
  drove the player forward at 4.23 m/s on J and 0.00 on W (Run B).
- Seated/standing, stabilisation and rotation speed apply after the
  tablet closes: seated camera y -0.35, rotation_speed 2.50, stabilisation
  flag set (Run D2). The defect is reachability (U1), not the settings.
- Photo capture saves a real PNG and the Photos tab shows a real
  thumbnail (Run D1 log entry with `user://orbit_zero_photos/…png`).
- Dialogue speaker labels are present; the docking readout sits
  top-centre, separated from the prompt/subtitle zone (`19_docking_and_comms.png`
  shows the docking line with no overlap).
- Tablet Objectives/Map/Crew/Photos tabs show correct live content apart
  from the findings above (current objective text, schematic positions,
  crew roster, real photo thumbnail).

## Counts

- Blocker: 6 (U1–U6)
- Major: 15 (U7–U21)
- Minor: 9 (U22–U30)
- Total: 30

## First-time-player walkthrough (what a new player sees, in order, and where they get stuck)

The title screen is clean and readable: ORBIT ZERO, New Game, Continue,
How to Play, Settings, Quit. A careful player opens How to Play first and
is stuck immediately: a wall of internal jargon runs off the top and
bottom of the screen and the Close button is below the viewport (U5), so
they must guess how to leave (Esc does nothing here; the only way out is
clicking where Close should be, which is impossible — in practice they
would restart or click blindly). A player who instead clicks Settings is
started into the game without warning: the tablet opens over the live
cabin, First Shift is running, and the save now holds the reset state
(U4).

Starting New Game properly drops the player in the flight deck facing
Earth, with one subtitle ("you are go for First Shift") and one HUD
objective ("Look around…"). No controls reminder appears. Looking around
completes the first step silently; the next objective, "Push off from a
handrail", names no key, and nothing on screen says Space, or that
push-off only fires near a wall (U13). The player who reads How to Play
knows Space is up/push-off, but the player who did not is guessing, and
the interact prompt gives no help: aiming at objects shows nothing (U6),
including the toolbox they must grab two steps later. Standing still
completes the "stop your drift" step without drifting, and drifting past
a coordinate completes the "handrail traverse" without touching a
handrail, so the tutorial can be finished without learning either skill.

Opening the tablet (Tab) shows only the current objective with no
briefing, step count, or rewards (U14). The Map tab looks usable but its
labels overlap and the shuttle is not where the footnote says it is
(U16). The Crew tab is a bare roster with internal location ids, and
messages hide at its foot (U15). The Settings tab is the worst stop: the
panel has burst its bounds, the sensitivity and accessibility rows are
above the screen, remap rows spill over the header and Close button, and
the bottom remap rows are below the screen (U1). The one remap the
player can reach does work and persists (J drives forward, W stops),
but the rows for photo, flashlight, EVA tether, auto-brake, push/pull,
held rotation and camera cannot be clicked at all, and the prompts keep
saying "T:" after any remap (U9). Seated mode, stabilisation and rotation
speed cannot be reached here either; when set programmatically they do
work once the tablet closes.

Back in the cabin, the player has no velocity or orientation readout at
all: both labels sit off the right edge of the screen (U2), so judging
drift speed means guessing. The comms label reads "COMMS: COMMS OK" (U11)
and there is no fuel gauge (U18), so the first hint about fuel comes when
a route is refused. The flight-deck screens look authoritative but the
NAV figures are invented sine waves and the COMMS screen never changes
(U19).

Travel is discovered only by aiming at the nav console (no prompt names
it, U6) and choosing from a dialogue box whose choices look like plain
text (U17). Only three of six destinations exist in that box; the other
three are silently absent (U3). Setting a route replaces the comms label
with a raw id (U11). At the station, the mission board offers the very
mission the player is already on, with an Accept button that would
restart it (U12); upgrades and the station directory sit at the bottom
of one long scroll with clipped Buy buttons (U25).

Dialogue with crew works and is labelled, but the box covers the subtitle
area and the previous subtitle shows through it (U17), and there is no
keyboard way to answer or to close it, the tablet, or the board; Esc
only works from open play and does not resume pause (U21). Warnings
appear without the [!] marker unless high-contrast mode was already
found and switched on (U10), and the warning slot is also used for
"DOCKED" successes (U28). The pause menu's Settings button opens a
tablet that is frozen while paused (U7), and the touch-controls toggle
in Settings does nothing at all (U8). A player who enables high
contrast, finds the seated toggle, remaps a key, and learns the route
system can play the game — but every one of those paths requires either
prior knowledge from outside the game or stumbling past a broken,
clipped, or silent piece of UI first. The single most damaging cluster
is U1 + U2 + U5 + U6: the settings that would help a struggling player
are unreachable, the readouts that would teach drift are invisible, the
manual cannot be read or closed, and the game never prompts the core
grab verb.
