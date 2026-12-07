# COUNCIL REVIEW — ORBIT ZERO (7 Dec 2026)

Five judges played the real game from scratch copies under Xvfb, driving the
real systems. Harness checks alone were not treated as a playtest. The
judges' full evidence, screenshots, and per-finding fixes live in
`council/judge1-findings.md` … `council/judge5-findings.md` and
`council/judge1/` … `council/judge4/`. This file consolidates them.

## Counts (as judged, before fixes)

| Judge | Blocker | Major | Minor | Total |
|---|---|---|---|---|
| 1 Story & Continuity | 3 | 13 | 5 | 21 |
| 2 Gameplay & Systems | 5 | 12 | 4 | 21 |
| 3 Visual & Art | 3 | 13 | 10 | 26 |
| 4 UI/UX & Accessibility | 6 | 15 | 9 | 30 |
| 5 Technical & QA | 0 | 10 | 11 | 21 |
| **Total** | **17** | **63** | **39** | **119** |

Reproduced baseline (Judge 5, scratch copy): headless import exit 0,
harness 79 passed / 0 failed (8 ObjectDB leaks), Linux export
smoke-launched under Xvfb with NO audio in the export (T2). Software
rendering on this VM ran ~0.4 fps; frame rate and real-GPU look can only
be judged by Vatsal on his Mac.

## Duplicate / overlapping findings (one fix each)

- Mission Control talk objective uncompletable: S1 = T1 = G4.
- Board gating hides 15 of 21 missions: S2 = G2 (U12 covers board state display).
- Follow-up text never shown: S3 (also S5, S14, S19 consequences).
- Optional objectives mandatory: S12 = G11.
- Sunrise photo has no sunrise check: S16 = G19.
- Tablet shows only current objective: S10 = G20 = U14.
- Board offers active/completed missions, no state: U12 + G15.
- Raw snake_case ids shown to player: V22 = U22.
- Events flag-only / corrupt held objects: G14 + T3 (related, two fixes).
- Chapter boundaries invisible: S4. Trust thresholds inert: S13.
- All other findings are distinct as numbered by their judge.

## Dispositions

- Cycle 1 (systems/story, Fix A): S1–S16, S18–S21, G1–G15, G18, G21,
  T1, T3–T10, T12, T17, T19, T20. Blockers and softlocks first.
- Cycle 2 (UI/UX, Fix B): U1–U30 except U12/U14 already covered in
  Cycle 1 data work (B owns the board/tablet display), plus V22/U22
  display-name mapping, V26 prompt naming, and the main.gd items C
  hands off (floor-level transit target, HUD docking names).
- Cycle 3 (visual/art, Fix C): V1–V26 except V22/V26 (B), including
  scene colliders for G3/G5 and the station.tscn board/floor fixes.
  C runs after A/B only for scene files it owns; its main.gd handoffs
  go to B.
- Deferred / not fixed in this phase (recorded, not hidden): multiplayer
  and VR (excluded by the docs, P3 / open question); telemetry and
  mouse/touch remapping (the 2 Missing GAP rows; keyboard remap only);
  macOS/Windows exports (cannot be built on this VM, T18); a real
  walk cycle, faces, and cinematic moments (no skeleton/mocap source
  for them; procedural clips only); a modelled hatch tunnel (scripted
  transit stays, per the phase brief).

## Fix cycles

Cycle 1 and Cycle 2/3 results are recorded in GAP_AUDIT.md and README.md
by the fix agents; the re-judge verdicts are in
`council/rejudge-cycle1.md` and `council/rejudge-cycle2.md`.

## Re-judge (Cycle 1) and second fix cycle (Fix D)

Re-judge R1 (systems/UI, `council/rejudge-cycle1-systems.md`): all 12
unique council Blockers confirmed fixed through real play, 0 still
broken, 3 new Majors (NB-1 delivery drop loophole, NB-2 comms console
unreachable, NB-3 tether_taut signal error). Re-judge R2 (visual,
`council/rejudge-cycle1-visual.md`): 3 visual Blockers confirmed fixed,
12 of 26 visual findings fixed, 14 still broken, 1 new Major (NB1
mirrored labels). Fix D addressed NB-1, NB-2, NB-3, NB1, V5, V22, V17,
V18, V26, V14, V13, and V6 (partial: face visible at 0.9 m, subtle at
conversation distance). Final harness: 157 passed, 0 failed, verified
by the coordinator. Remaining visual Majors are fidelity limits of
procedural primitives under software rendering, recorded in
GAP_AUDIT.md; frame rate and real-GPU look can only be judged by
Vatsal on his Mac. The last GAP_AUDIT stated row total is 136
(Implemented 112, Partial 16, Missing 2, Excluded 6); the council
cycle sections were appended without a recount.
