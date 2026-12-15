# NITRO DRIVER ACADEMY — Phase C (#160) step 2 · REF LAB 1.4 (2026-12-15)

Owner feedback of 2026-12-15 ("OWNER FEEDBACK — REF LAB 1.4 + DRIVER ACADEMY") answered here. Step 1 (survey, proposal v1,
calibration v1, boundary logic) is in `README.md` and stays as written.

## 1. Academy layout v2 — every exercise in its own space (self-approved against the owner's requirements)
The v1 proposal put HAIRPIN, CONSTANT ARC and VIRTUAL WALL CLIP in one NE slot (the three overlapping orange turns). The owner
rejected that placement and approved the exercise types, the 10 m / 6 m margins and a LAB overlay.

**Search** (`tools/track_intel/academy/plan_layout_v2.py`): beam search over the whole pad, rotations every 10°, positions every
2 m, both hands, ≥ 10 m from every existing feature (donuts with their cones, both eights, the route corridor, cones, logo,
player start, circuit in/out, parking, service and cargo access, props, barriers) **and from every other exercise**, ≥ 6 m from
the painted pad edge line. Margins were not lowered.

| # | exercise | origin · heading | nearest feature / exercise (m) | pad edge line (m) |
|---|---|---|---|---|
| 1 | FAST SWEEPER R56 · TRACK 24 m | (10, −40) · 100° | 10.6 (circuit OUT keep-clear) | 16.0 |
| 2 | S TRANSITION R28/R28 · ROAD 12 m | (66, 30) · 250° | 10.2 (eight small) | 6.7 |
| 3 | DECREASING RADIUS R40 → R28 → R16 · ROAD 12 m | (−108, −108) · 170° | 10.1 | 7.4 |
| 4 | HAIRPIN R28 · ROAD 12 m | (84, 110) · 100° | 10.4 (cargo access) | 6.2 |
| 5 | VIRTUAL WALL CLIP R20 (virtual wall on the outer edge) | (−142, 66) · 200° | 11.3 | 6.2 |

- **R56 retried after the reorganisation: it now fits** in the free central/north space with the approved margins (v1: 3.6 m to
  the parking access, rejected).
- **CONSTANT ARC R28 at TRACK 24 m does not fit anywhere** with 10 m / 6 m: tried placed first (whole free pad) and second.
  The same R28 180° Builder corner is the HAIRPIN at ROAD 12 m. It is listed as NOT PLACED in the hub and the layout file; no
  margin was lowered to force it in.
- Donuts, both eights, the route and every access lane keep their space; nothing is painted, placed or moved in the Park.
- **Independent re-check in the game test** (`nti_academy_test.gd`, from `park_layout.gd`, not the Python planner): every corridor
  ≥ 10 m from every Park feature and every other exercise (closest pair 25.2 m), ≥ 6 m from the edge line (round-end estimate).
- **Self-approval** (owner: "I may self-approve the revised layout if it meets the requirements"): own space each — yes; centre
  used — yes (sweeper and S); R56 retried without lowering margins — yes, fits; donuts / eights / route / access kept — yes;
  10 m / 6 m — yes; overlay only — yes. **Approved by the agent under that delegation; owner can still veto.**

Figures: `evidence/academy_layout_v1_vs_v2.jpg` (before / after), `evidence/academy_layout_v2.jpg`; data
`academy_layout_v2.json`; game file `game/scripts/track_intel/academy/academy_layout.json` (`export_layout.py`, byte-identical
on rerun).

## 2. LAB overlay in REF LAB 1.4
- Hub → **DRIVER ACADEMY** → one exercise → the real Drift Park in FREE DRIVE (`scenes/labs/nti_ref_academy.tscn` =
  `nti_ref_race.gd` + `nti_academy_session.gd`). The car is the one chosen in DRIVE, with CAR SETUP applied.
- Only the active exercise is drawn: translucent corridor, white edges, dashed centre line, green start, chequered finish;
  on the clip exercise a red/white VIRTUAL wall with a see-through curtain and the 0.25–1.0 m clip window. **No collision
  object** (test: 0 collision objects/shapes in the overlay, none added by any exercise).
- Judging = `nti_academy_boundary.gd` (moved into `game/`, boundary test still 12/0): crossing an edge marks the run INVALID
  with body point and station; the car is never pushed or blocked. HUD: exercise, VALID/INVALID, progress, angle, speed,
  closest approach to the virtual wall; ◀ / TO START / ▶ (TO START = the Park recovery pattern). No progression is saved.
- `nti_academy_test.gd`: 57/0 (layout re-check, real scene on the real Park, VALID centre runs, INVALID edge runs, clip
  0.54 m counted, hub page).

## 3. Driver training — closed-loop controller, maps, transitions, exercises
**Controller** (`game/scripts/track_intel/academy/nti_drift_controller.gd`): reads the path geometry (curvature ahead, 5-point
smoothing), plans the drift direction per point (straights shorter than 45 m between turns are driven sideways; opposite
turns swing at mid-straight), and drives **only through steer / gas / brake / handbrake** into the unchanged
`drive_model.step` at 120 Hz (2 substeps, as race.gd). Gas PI-D holds the drift angle, steering tracks path curvature,
speed is capped by v = √(a·R) ahead, handbrake pulse for entry, spin guard. Profiles SAFE β18/limit 45, PRO β28/60,
CONTENT β38/72. No position, velocity or angle is ever written by the controller.

**Per-car tuning**: seeded random search per car on stock (2 circles + the PRO large eight), refined per setup; gains in
`phase_c/drift_maps.json`.

**Maps** (`tools/track_intel/academy/drift_maps.gd`): 4 cars (LADA red, A86 KITSUNE, KAIJU before #149, KAIJU after #149 =
the exact 1.2 KAIJU_PATCH, isolated, not merged) × 6 setups (stock, Odessa CNC, WiseFab, tyres grip, tyres loose rear,
WiseFab + grip) × target β {10…50°} × R {8…48 m} × both directions = **1440 circles, 0 spins, every config repeat-identical**;
plus figure-eights SAFE/PRO/CONTENT on R19 and R9 per config. Figure: `evidence/drift_maps_phase_c.jpg`.

**Academy drives** (`tools/track_intel/academy/academy_drive.gd`): the controller drives all five exercises for every car ×
setup × profile = **360 runs: 348 VALID, 0 spins, 1 DNF, repeat-identical**. VIRTUAL WALL CLIP with practice runs (the line
moves by the measured error, ≤ 5 runs): **58/72 in the 0.25–1.0 m window with no contact**, median closest approach 0.70 m,
median 3 practice runs; 9/72 final runs still went over the virtual wall (reported, not hidden). Figure:
`evidence/academy_drive_kaiju_after_pro.jpg`. Data: `phase_c/academy_drive.json`.

| car | setup | circles held / 60 | max steady β | eight transitions smooth | Academy runs VALID (3 profiles × 5) | clip in 0.25–1.0 m window |
|---|---|---|---|---|---|---|
| LADA red | stock | 8 | 19° | 17/38 | 15/15 | 3/3 |
| LADA red | Odessa CNC | 3 | 17° | 16/39 | 13/15 | 1/3 |
| LADA red | WiseFab | 7 | 19° | 13/46 | 15/15 | 3/3 |
| LADA red | tyres grip −3/−3, 20/20 | 6 | 19° | 15/44 | 15/15 | 3/3 |
| LADA red | tyres loose rear −3/−7, 20/0 | 2 | 20° | 11/37 | 14/15 | 1/3 |
| LADA red | WiseFab + tyres grip | 12 | 21° | 19/49 | 15/15 | 3/3 |
| A86 KITSUNE | stock | 4 | 9° | 0/46 | 14/15 | 2/3 |
| A86 KITSUNE | Odessa CNC | 4 | 10° | 1/46 | 15/15 | 3/3 |
| A86 KITSUNE | WiseFab | 4 | 9° | 1/43 | 15/15 | 3/3 |
| A86 KITSUNE | tyres grip −3/−3, 20/20 | 2 | 7° | 1/54 | 15/15 | 3/3 |
| A86 KITSUNE | tyres loose rear −3/−7, 20/0 | 0 | 5° | 2/61 | 15/15 | 3/3 |
| A86 KITSUNE | WiseFab + tyres grip | 10 | 12° | 1/51 | 15/15 | 3/3 |
| KAIJU before #149 | stock | 0 | 4° | 0/46 | 15/15 | 3/3 |
| KAIJU before #149 | Odessa CNC | 16 | 37° | 8/49 | 10/15 | 1/3 |
| KAIJU before #149 | WiseFab | 6 | 19° | 0/57 | 14/15 | 0/3 |
| KAIJU before #149 | tyres grip −3/−3, 20/20 | 2 | 10° | 0/36 | 15/15 | 3/3 |
| KAIJU before #149 | tyres loose rear −3/−7, 20/0 | 0 | 4° | 0/27 | 14/15 | 2/3 |
| KAIJU before #149 | WiseFab + tyres grip | 0 | 3° | 0/53 | 15/15 | 3/3 |
| KAIJU after #149 | stock | 12 | 19° | 29/45 | 15/15 | 3/3 |
| KAIJU after #149 | Odessa CNC | 13 | 18° | 29/41 | 15/15 | 2/3 |
| KAIJU after #149 | WiseFab | 6 | 18° | 33/42 | 15/15 | 3/3 |
| KAIJU after #149 | tyres grip −3/−3, 20/20 | 14 | 19° | 25/48 | 15/15 | 2/3 |
| KAIJU after #149 | tyres loose rear −3/−7, 20/0 | 16 | 20° | 20/42 | 14/15 | 2/3 |
| KAIJU after #149 | WiseFab + tyres grip | 14 | 19° | 31/42 | 15/15 | 3/3 |

### What the numbers say (honest)
- **KAIJU after #149** is the most controllable: steady drifts 10–20° from R8 to R32 on every setup, 20–33 smooth
  eight transitions per setup, 89/90 Academy runs VALID.
- **KAIJU before #149** only holds drift with the Odessa CNC kit (up to 37°, the largest steady angle measured); stock and the
  tyre setups stay near grip (≤ 4°), confirming the open-loop finding of step 1.
- **LADA** holds 10–21°; **KITSUNE** only 5–12° — with this model the A86 KITSUNE does not sustain large angles.
- **The PRO (28°) and CONTENT (38°) angle targets are above what most cars hold steadily** under this controller (max steady
  β ≈ 19–21° for LADA and KAIJU after). In the exercise runs the target is capped at each car's measured map (no cheating),
  so PRO/CONTENT currently drive like SAFE+. Mean angle over the exercises is 8° (max ~20–25° in the corners).
- **Eight transitions**: 272/1082 smooth overall; KAIJU after 167/260. The R19 eight still shows 3–7 m lateral error at the
  crossing — not solved yet.

## Gate C (step 2)
| item | status |
|---|---|
| layout: own space each, centre used, R56 retried, margins kept | **PASS** (self-approved under the owner's delegation; arc R28 TRACK not placed) |
| LAB overlay, one exercise, no physical obstacle | **PASS** (academy test 57/0) |
| repeatable closed-loop maps per car incl. WiseFab, tyres, KAIJU before/after | **PASS** (1440 circles, 0 spins, repeat-identical) |
| controller holds a target drift | **PARTIAL**: holds 10–20° on most cars, not the PRO/CONTENT angles |
| smooth figure-eight transitions | **PARTIAL**: KAIJU after 64 %, other cars low |
| precise wall approach without contact (virtual wall) | **PARTIAL**: 58/72 in window, 9/72 contact |
| SAFE / PRO / CONTENT profiles kept | **PASS** |
| owner phone | NOT RUN |

**Next stage (per plan, not started here):** raise sustained angle (entry and gas strategy per car, KITSUNE especially),
transition timing on R19, approach-line learning that converges in ≤ 3 runs with 0 contacts, then the same driver on the
reference circuits (REF LAB tracks) with real walls.
