# RE-JUDGE R1: systems / story / UI regression (Cycle 1)

Judge only. No file in `~/workspace/orbit-zero-game/godot/` was edited. All
driving was done on a scratch copy at `/tmp/rejudge1-godot` with driver
scripts that exist only there. The original tree was verified byte-identical
afterwards (`diff -rq`, excluding the scratch `tools/` drivers), and the
player save data was restored byte-identical from the pre-run backup
(`/tmp/rejudge1-userdata-backup`; the corrupt-save md5 matches the pre-run
value, and no new save file remains).

## Method

Docs were re-extracted from
`~/workspace/user/files/ORBIT_ZERO_Updated_Game_Documentation_0_t7ez.zip`
to `/tmp/rejudge-docs`. The council review, all four judge findings files,
and the Cycle 1/2 sections of `GAP_AUDIT.md` were read in full.

Three driver runs played the real game (`scenes/main.tscn`, real autoloads)
under Xvfb at 1280x720 with software rendering, plus headless runs of the
same drivers:

- Main driver (`tools/rejudge1.gd`, scratch copy only): title screens,
  HUD, prompts, travel picker, fuel, then a fresh full playthrough of all
  21 missions in Doc 09 order, accepting each mission from the mission
  board, completing objectives only through the game's own handlers
  (interact presses, NPC talks, comms handler, travel picker, board
  Accept, photo capture, grab/secure calls, EVA airlock handler, docking
  ticks). Teleports were used only as stand-ins for the 400 m flights and
  the hatch transit, and are labelled as such in the log. The fallback
  counter records every use of a direct objective completion; headless
  smoke run 6 finished with 0 fallbacks. The rendered run finished with
  2 fallbacks, both explained below as driver artefacts, not game defects.
- Probe 2 (`tools/rejudge_probe2.gd`): the talk_control paths and the
  delivery parcel checks in isolation. Mission starts in the probes used
  `start_mission` with overwrite and are labelled SETUP; gating is proven
  by the main run, not by the probes.
- Probe 3 (`tools/rejudge_probe3.gd`): extra rendered screenshots
  (board, locked rows, EVA module, corrected grab prompt).

Logs: `/tmp/rejudge1-smoke6.log` (headless, 0 fallbacks),
`/tmp/rejudge1-rendered.log` (Xvfb, 2 artefact fallbacks),
`/tmp/rejudge1-probe2-rendered.log`, `/tmp/rejudge1-probe3b.log`.
Screenshots: `~/workspace/orbit-zero-game/council/rejudge1/`.

## Verdict table (15 cases)

| Case | Verdict | Play evidence |
|---|---|---|
| 1 talk_control via comms console / radio | PASS, qualified | Tablet Crew tab "Radio: talk to Mission Control" button press advanced `talk_control` to `reach_derelict` and played the Mission Control discovery line ("We see the signal too, faint and repeating..."). Talking to all 6 crew first did NOT advance it. The flight-deck comms console path itself is dead: see NB-2. Shot 24. |
| 2 board gating, 21 missions, Doc 09 order, salvage at rep 10 | PASS | Fresh playthrough: all 21 missions offered in Doc 09 order (9 named missions, then 12 side jobs), each accepted from the board and completed. Salvage Run was locked at station rep 0, 5 and 8 (chain reason), offered at rep 18, and completed. Its `min_reputation: {station: 10}` gate is enforced in `get_available_missions`; the below-10 locked display with the reputation reason is unreachable in natural play because Station Arrival grants +10 station rep at the same moment it unlocks Salvage Run, so that reason text was verified in code only. Shots 09, 10, 11, 20. |
| 3 follow_up shown + persistent in tablet | PASS | All 21 follow-up texts found in the subtitle log and/or GameState messages on completion. First Shift and Unusual Signal follow-ups also found in the tablet control dump across the Crew and Objectives tabs ("On completion: ..."). Shot 12 shows the tablet open; the entry sits below the visible scroll area in that frame. |
| 4 board Close returns to PLAYING | PASS | Mode BOARD (5) to PLAYING (1), player active, board hidden, player moved after Close. No softlock. Shot 17. |
| 5 Replace the Unit inspect-then-replace in EVA | PASS | On EVA, the aim ray hit `ReplaceableModule` (Area3D, layer 8) on the first offset from all four sides, prompt "Hold T: inspect \| T again: replace module". Inspect then replace completed through T presses, subtitle "Module replaced. KESTREL-2 is back online.", Park confirmation talk completed the mission. Shot 13 (board overlay present, see screenshot notes). |
| 6 hatch return deck to shuttle | PASS | T at the deck hatch returned the player to the shuttle spawn and cleared `_on_station`. Works through the proximity/no-aim fallback in `_handle_interact_press`: `HatchPanel` in `station.tscn` is still a bare MeshInstance3D with no collider, so the ray never hits it (Minor residual, not a fail). Shot 15, 16. |
| 7 optional objectives skippable | PASS | A Loose End completed in 3 steps without `check_camera`; Station Errand completed in 2 steps without `find_checklist`. Both missions recorded `skipped_flag=true` for the optional objective and still completed with full rewards. |
| 8 deliveries require the parcel | PASS, qualified | Talking to Haddad with the parcel never carried (flag cleared, hands empty) left `deliver_case` open and showed the refusal line ("You need the Cargo case..."). But a grabbed-then-dropped parcel still counts: see NB-1. Shot 25. |
| 9 fuel charged on arrival only, cost shown first | PASS | Setting a route left fuel unchanged (100 to 100); unknown destination rejected with the route unchanged. Docking charged exactly the pending cost once (15.98). The travel picker header lists all six costs with "(charged on arrival)". Shot 08, 18. |
| 10 pause Load full restore; quit-mid-travel route restore | PASS | Pause Load restored credits and the laptop position, status "Loaded.", mode PLAYING; the player is placed at SPAWN_POS by design (saves do not store position). Quitting mid-travel restored route `meridian_station` with the travelling flag set and fuel unchanged until arrival. Shot 19. |
| 11 settings reachable, How to Play readable/closable, title Settings starts no game | PASS | Title Settings opened the panel without starting a game (mode stayed TITLE, no mission, no save). How to Play: plain-language text, Close button on screen at 1280x720, closes. Settings panel 760x560 with a working scrollbar; the last row scrolls into view. Shots 02, 03, 06, 07. |
| 12 travel picker shows 6 destinations | PASS | Six choices: Meridian Station, Kestrel Hauler, Satellite Worksite, Debris Field, Derelict Asset, Work Platform. Picking index 5 set nav target `work_platform`. Shot 08. |
| 13 grab prompts appear | PASS | "F: grab Toolbox" and "T: toggle lights switch" confirmed in headless and rendered runs. The rendered main-run line read STILL BROKEN for the toolbox prompt; that was a driver artefact (the player drifted between the toolbox placement and the player teleport at slow rendered frame rates, so the ray aimed at empty space). A corrected capture (toolbox placed in front of the camera after the player settled) shows the prompt in both the log and shot 05b. The secure prompt ("R: secure Toolbox on mount") appeared in an earlier smoke run and its code path is intact; it did not appear in the later runs' capture geometry (held-object position vs mount distance), so it is geometry-sensitive, not absent. |
| 14 HUD velocity/orientation visible; fuel readout visible | PASS | BottomLeft rect (16, 656), "Velocity: 1.53 m/s \| Drift: (1.50, 0.30, 0.00)", "Yaw 29 Pitch 11 Roll 17 \| Level", "Fuel: 100 / 100", all on screen while drifting. Shot 04. |
| 15 chapter titles/banners | PASS | `get_mission_chapter_title` returned the correct Doc 09 chapter for all 21 missions (Chapter 1 First Orbit, Chapter 2 Orbital Neighbourhood, Chapter 3 Outside Work, Chapter 4 Complications, Chapter 5 The Discovery). Board rows carry the chapter label, and chapter banners appear in the subtitle log on mission start. Shots 09, 20. |

## Council Blockers: 12 unique, all confirmed fixed

S1/G4/T1 talk_control: fixed via the tablet radio path (console route
dead, NB-2). S2/G2 board gating: fixed. S3 follow_up: fixed. G1 board
Close: fixed. G3 Replace the Unit: fixed. G5 hatch return: fixed (via
fallback; collider still missing). U1 settings overflow: fixed. U2 HUD
off-screen: fixed. U3 travel picker capped at 3: fixed (6 shown). U4
title Settings starts a game: fixed. U5 How to Play: fixed. U6 prompts:
fixed (see case 13 note on the secure prompt).

The rendered run's 2 fallbacks were driver artefacts, stated plainly:
during `cargo_delivery` the player was still holding a `food_packet`
grabbed earlier, so `try_grab` correctly took the nearest object and the
grab dispatch reported the wrong held id; the headless run (0 fallbacks)
and probe 2 (grab plus deliver through dispatch) prove the game path.

## NEW findings

### NB-1 Major: delivery completes empty-handed after dropping the parcel

Evidence (probe 2, headless and rendered, identical): grab the cargo
case (flag `carrying_cargo_case` set), drop it 60 m away, walk to Haddad
empty-handed and talk. The mission completes, the flag clears, and the
reward pays (credits 220). The deliver check in `_complete_talk_objective`
accepts the carrying flag alone; nothing clears the flag on release or
drop (`_on_object_stored` clears it, release does not). The never-carried
refusal works, so this is a loophole, not a missing check: a player can
complete every parcel delivery without the parcel in hand.

Fix: clear `carrying_<parcel>` when the object is released/dropped, or
require `is_holding()` with the matching held id at talk time (keeping
the flag only for the stored case, which already clears it). Check all
deliver missions (`lost_cargo`, `cargo_delivery`, `salvage_run`,
`station_errand`, `rescue_recovery`) use the same path.

### NB-2 Major: comms console can never be used; SpeakerArea swallows the ray

Evidence (probe 2, headless and rendered, identical): the comms console
is a StaticBody3D (0.6 x 0.8 x 0.5) at (1.9, 1.0, 0.8) spawned from
`data/physics_objects.json` with meta `oz_static_kind=comms_console`.
`SpeakerArea` (activity `music`) is a 0.8 x 0.8 x 0.8 Area3D centred on
the exact same point, so its box fully contains the console box. From
all four approach offsets the ray hit `SpeakerArea`, the prompt read
"T: music on/off", and T toggled music. The activity check in
`_handle_interact_press` runs before the `comms_console` branch, and
there is no no-aim fallback to the console, so `_handle_comms_console`
is unreachable in real play. This refutes the Cycle 1 claim as written
("real radio-talk path through the flight-deck comms console"); the
objective is completable only through the tablet radio button. Shot 23
shows the music prompt while the objective asks the player to talk to
Mission Control.

Fix: move `SpeakerArea` off the console (or shrink it so the console
face is hittable), or route the console before the activity check, or
add a console entry to the tablet/nearby prompt. Also give the console
a visible label so the player can find it.

### NB-3 Major: tether_taut signal errors on every emit; the warning never shows

Evidence: `eva_controller.gd` declares `signal tether_taut(distance:
float)` and emits it with the distance, but `main.gd` connects it to
`func _on_tether_taut()` with zero parameters. Every emit logs
"Method expected 0 argument(s), but called with 1" and the handler
never runs, so the "Tether taut" subtitle never appears. Seen 8 times
in smoke run 5, 7 times in smoke run 6, once in the rendered run
(fewer EVA frames at software-rendering speed).

Fix: change the handler to `func _on_tether_taut(_distance: float)`.

## Minor residuals (not Blockers, not new Majors)

- Hatch return prompt is empty when the aim ray hits deck geometry: the
  hatch branch in `_aim_prompt` only fires with no aim target, while the
  return itself works through the fallback. The player gets no prompt
  for the return.
- `HatchPanel` still has no collider (see case 6). The return works;
  aiming at the panel does nothing visible.
- Secure prompt is geometry-sensitive (see case 13). The code path
  exists; the prompt needs the held object within 2.2 m of a mount,
  which the driver only sometimes achieved.

## Screenshot notes (honest labelling)

`council/rejudge1/`: 01 title, 02 title settings, 03 How to Play,
04 HUD drifting, 05 toolbox prompt attempt (no prompt visible; the
valid capture is 05b), 05b grab prompt visible, 06 tablet Settings tab,
07 settings bottom, 08 travel picker, 09 board top with chapter labels,
10 transit view at Station Arrival start (not a board shot; the name
is misleading), 11 board scrolled to the shop section with Locked/Buy
entries (not the Salvage Run row), 12 tablet Objectives tab, 13 EVA
mission with the board overlay still open (probe close call used a
nonexistent method; the module ray-hit and prompt evidence is in the
probe 3 log), 14 same overlay state before replacement (replacement
itself is evidenced by the main-run log), 15 station deck, 16 hatch
return, 17 board Close, 18 fuel on arrival, 19 pause Load, 20 chapter
board, 21 tablet Objectives, 22 final state with board overlay,
23 comms console showing the music prompt, 24 tablet radio button
after a successful radio talk, 25 delivery refusal state.

## Counts

Council Blockers confirmed fixed: 12. Council Blockers still broken: 0.
New Blockers: none. New Majors found: 3, NB-1 (delivery drop loophole),
NB-2 (comms console unreachable), NB-3 (tether_taut signal error).
