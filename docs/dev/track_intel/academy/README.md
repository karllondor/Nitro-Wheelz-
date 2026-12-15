# NITRO DRIVER ACADEMY — Phase C (#160), step 1: survey, layout PROPOSAL, calibration v1, boundary logic

> **2026-12-15 update (REF LAB 1.4):** the owner approved the five exercise types and the 10 m / 6 m margins but rejected the
> v1 placement below. Layout v2 (own space each, R56 placed), the LAB overlay in the app and Phase C step 2 (closed-loop
> controller, full maps, exercise drives) are in **`GATE_C_STEP2.md`**. The step-1 text below is kept as written.

**Status (step 1, superseded by GATE_C_STEP2.md): PROPOSAL, awaiting the owner's layout decision.** Nothing is painted or placed. `game/` is unchanged; everything here runs read-only from `tools/track_intel/academy/` against the real game scripts. Branch `claude/gracious-pascal-148eed`, based on REF LAB 1.3 (`baf69daa`).

## 1. What is on the pad now (survey)
`park_survey.gd` loads the real Park (race scene, free mode) and exports `park_footprint_survey.json`:
- the 340 × 260 m pad (corner R40);
- donuts R10 at (±105, 0), with cones at R13.5;
- eight large R19 at (−70, 80) and eight small R9 at (70, 80);
- the 7 m flattened-eight route at (0, −80);
- 80 cones, the 36 m logo and the start (0, 30);
- the access lanes: circuit in/out, parking, service and cargo;
- every solid prop and barrier near the pad: sign posts at the NW corner, and the cargo barrier on the east edge at x 169.8, z 97–160.

`evidence/park_before_topdown.jpg` is the in-game top-down render (5 px/m).

## 2. Proposed virtual exercises
Each exercise is virtual only, selectable, and one is active at a time. There are no new hard walls, and existing attractions are not moved.

- **Sizes come from the game.** The Builder corner is R = CELL_M/2 = 28 m (`track_grid.gd`). The widths are TRACK 24 m and ROAD 12 m.
- **Clearance targets.** At least 10 m of free asphalt to any existing feature, and at least 6 m to the painted pad edge line. Exercises in the same slot overlap on purpose, because only one is active at a time.
- **Measurement.** `plan_layout.py` measures clearances on a 0.5 m raster of the surveyed footprint and checks them against the corridor edges.

| slot | exercise | length m | result | nearest existing feature (m) | nearest other slot (m) | pad edge line (m) |
|---|---|---|---|---|---|---|
| NE | HAIRPIN R28 · ROAD 12 m (Builder U-turn) | 148 | FITS | circuit OUT keep-clear 14.1 | — | 24.9 |
| NE | CONSTANT ARC R28 · TRACK 24 m | 138 | FITS | route corridor 10.6 | — | 18.1 |
| NE | VIRTUAL WALL CLIP R20 (outer edge = virtual wall, clip window 0.25–1.0 m) | 87 | FITS | route corridor 19.8 | — | 20.3 |
| CW | S TRANSITION R28/R28 · ROAD 12 m (Builder chicane) | 128 | FITS | route corridor 20.2 | 101 | 41.8 |
| CE | DECREASING RADIUS R40 → R28 → R16 · ROAD 12 m | 113 | FITS | cargo access keep-clear 19.3 | 63.6 | 21.9 |
| NW | FAST SWEEPER R56 · TRACK 24 m | 148 | **DOES NOT FIT SAFELY** (3.6 m to the parking access) | | | |

The fast sweeper stays off the pad and is left to Sweepers or Driftwood, as the plan says. Figure: `evidence/academy_layout_proposal.jpg`; full quality is on Drive.

**Owner decisions needed:**
- **(a)** approve, move or drop each exercise;
- **(b)** paint the corridor edges, or show them only as a LAB overlay while the exercise is active (recommended, because the NE exercises overlap);
- **(c)** confirm the runoff targets.

## 3. Calibration v1 (`calibrate.gd`, `calibration/*.json`)
**Method.** A new drive model is built per probe and set up by the game's own `NitroCarCatalog.configure_model()`. It is stepped as `race.gd` does it: 120 Hz with 2 substeps, on a flat surface with no grade and no walls. Diagnostic start states are used in these probes only.

**Cars.**

| car | game variant / profile | runs |
|---|---|---|
| LADA RED | `red` → `lada_13b`, the reference handling | as configured by the game |
| KITSUNE | `a86_kitsune` | as configured by the game |
| KAIJU | `a86_kaiju` | #149 **BEFORE** (game default) and **AFTER** (the exact 1.2 `KAIJU_PATCH`, isolated, not merged) |

Each car gets a physics fingerprint: a hash of all tunables, optional tunables, real-power data, the drive_model.gd hash, the mode (ARCADE_PLUS) and the engine version.

**Probes (64 per car):**
- launch at full and half gas;
- braking from 72 and 100 km/h;
- skidpad: 4 steer × 4 gas × both directions;
- power-over drift: hold steer × gas × both directions;
- figure-eight flick and release recovery.

**Repeatability:** two independent runs give identical trace hashes for all 4 configurations.

| | LADA RED | KITSUNE | KAIJU BEFORE | KAIJU AFTER |
|---|---|---|---|---|
| 0–100 km/h, full gas (s) | 3.29 | 1.66 | 1.18 | 1.18 |
| stop from 100 km/h (m) | 18.6 | 17.8 | 18.6 | 18.6 |
| steady skidpad states | 20/32 | 24/32 | 32/32 | 32/32 |
| sustained open-loop drifts | 4/24 | 14/24 | 20/24 | 12/24 |
| spins (≥115°, scorer threshold) | 0 | 0 | 0 | 0 |
| release → drift angle < 5° (s) | 0.73 | 1.46 | 1.69 | 1.02 |

**Finding (open loop, to be confirmed closed loop).** With steady inputs, KAIJU BEFORE never settles below about a 38 m radius: speed keeps building, up to 130+ km/h. #149 AFTER holds steady states down to R 7 m at 27–47 km/h, which is the size of the Park exercises. LADA holds the tight radii.

**Not done yet:** angle–speed–radius envelopes need a closed-loop hold (target drift angle and radius). The open-loop flick only produced a clean transition for LADA and KAIJU AFTER. These are reported as NOT RUN, not as failures.

## 4. Virtual boundary logic (`nti_academy_boundary.gd`, `boundary_test.gd`: 12/0 PASS)
- **A breach only invalidates the run.** It records time, station, body point, overshoot, side and position, and never applies a collision.
- **Progress is branch-safe.** A windowed, forward-biased projection is used. On the real painted eights and the 7 m route, the station never steps more than 0.6 m; a naive nearest-point search would jump 60–314 m at the crossings.
- **Real drive-model runs through the proposed hairpin** (LADA RED body 4.17 × 1.91 m):

  | run | result |
  |---|---|
  | on the line | valid |
  | 2 m offset | valid |
  | started outside | invalid at s 0.1 |
  | entered too fast (24 m/s) | invalid at s 51.7 m, outside of the corner, front-right corner 0.02 m over |

  The virtual-wall clip distance is measured per tick.

## Gate C checklist
| item | status |
|---|---|
| repeatable calibration traces | PASS for open-loop v1. Closed-loop envelopes NOT RUN |
| boundary logic | PASS (12/0, LAB prototype, not wired into the Park) |
| no Park regressions | no `game/` change. Godot suite 130 PASS on the 1.3 code |
| owner-approved layout | **PENDING (this proposal)** |
| owner phone | NOT RUN |
