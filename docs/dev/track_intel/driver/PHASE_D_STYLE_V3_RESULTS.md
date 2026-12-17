# #161 Phase D · driving style V3 (owner phone QA "DRIVING STYLE FEEDBACK") — results (2026-12-17)

Pre-registration: [`PHASE_D_PREREG_AMENDMENT_2.md`](PHASE_D_PREREG_AMENDMENT_2.md), committed in 3527b7b7 before the first
counted run. Two clarifications were committed before the runs they govern: transfer evaluation (23959ad3) and the final seed
1–3 measurement (215a9ab9). Everything below is from those runs.

The owner's feedback was:
- sustained corners are reasonable and rear-wall proximity is promising;
- approaches, drift initiation and especially transitions are too conservative;
- the car straightens and lifts between corners.

V3 had to make the driver more committed between corners, using real inputs and production physics, with zero collisions
and every v2 safety and generalisation rule kept.

## Verdicts

| car | profile | verdict | runs | valid | BEFORE run → AFTER run | style gates | fitness | contacts |
|---|---|---|---|---|---|---|---|---|
| KAIJU | PRO | CLEAN, NOT PRO STYLE | 70 | 24 | 1 → 52 | 6 → 7 of 15 | 1036.8 → 1064.8 | 0/0 → 0/0 |
| KAIJU | CONTENT | CLEAN, NOT CONTENT STYLE | 70 | 14 | 71 → 123 | 4 → 4 of 15 | 737.3 → 831.6 | 0/0 → 0/0 |
| KAIJU | SAFE | CLEAN, NOT SAFE STYLE | 60 | 18 | 141 → 189 | 4 → 10 of 15 | 1034.0 → 1070.7 | 0/0 → 0/0 |
| KITSUNE | PRO | CLEAN, NOT PRO STYLE | 70 | 16 | 1 → 66 | 8 → 9 of 15 | 1009.7 → 1052.2 | 0/0 → 0/0 |
| KITSUNE | CONTENT | CLEAN, NOT CONTENT STYLE | 70 | 4 | 71 → 127 | 3 → 4 of 15 | -53.0 → 509.5 | 1/0 → 0/0 |
| KITSUNE | SAFE | CLEAN, NOT SAFE STYLE | 60 | 60 | 141 → 171 | 6 → 13 of 15 | 1055.9 → 1090.3 | 0/0 → 0/0 |
| LADA | PRO | FAIL | 70 | 0 | 1 → 59 (tie: v2 kept) | 0 → 3 of 15 | -78.6 → -78.6 | 5/4 → 5/4 |
| LADA | CONTENT | FAIL | 70 | 0 | 71 → 126 | 2 → 3 of 15 | -76.0 → -75.6 | 3/4 → 3/4 |
| LADA | SAFE | CLEAN, NOT SAFE STYLE | 60 | 60 | 141 → 183 | 8 → 9 of 15 | 1033.2 → 1068.8 | 0/0 → 0/0 |

- **No profile is accepted.** No run passed every style gate of its profile, so no acceptance check (seeds 2, 3, 1) was
  triggered. Every A86 checkpoint is collision-free on the training seed and better than v2 under the pre-registered
  fitness: "CLEAN, NOT \<PROFILE\> STYLE".
- **What improved (A86 cars, seed 1):**
  - Changes of direction are shorter in five of six checkpoints: KAIJU PRO 1.26 → 0.93 s, KITSUNE PRO 1.25 → 1.03 s,
    KAIJU SAFE 1.79 → 1.38 s, KITSUNE SAFE 1.92 → 1.25 s.
  - The RPM drop per change is lower in five of six (KAIJU PRO 1182 → 806).
  - Drift continuity is higher in four of six (KAIJU PRO 88 → 92 %, KITSUNE SAFE 76 → 88 %).
  - Braking is lower in five of six (KITSUNE SAFE 5 → 2 %, KAIJU SAFE 14 → 8 %).
- **What did not change enough:**
  - **Straightening before OZ5 and OZ6 is still there.** The car still drops below 10° for 0.5–0.8 s before OZ5 and OZ6
    and starts a new slide (a re-initiation). Every checkpoint misses that gate.
  - **Initiation is not earlier.** The first slide still starts 4.5–9.5 m after the OZ2 entry for KAIJU (all three) and KITSUNE PRO, and at the entry for KITSUNE SAFE and CONTENT. The target was 5–10 m before it.
  - **The CONTENT checkpoints are no showcase.** KAIJU CONTENT holds 24° and KITSUNE CONTENT 24°, against a 40–55° band.
  - **KITSUNE CONTENT is a trade, not an improvement.** It is collision-free only by being slower (skill table −2…−23 %
    speed in 10 of 12 road-shape bins) and shows the behaviour the owner said must not be rewarded: 21 handbrake pulls and 30
    steering reversals a minute. See *Anti-cheat* below.
- **Robustness got worse for KAIJU.** Off the training seed, all three KAIJU V3 checkpoints have contacts. v2's KAIJU SAFE
  was clean on all three seeds. KITSUNE SAFE and LADA SAFE V3 stay clean on all three seeds.
- **LADA:** LADA SAFE improved and stays collision-free on all three seeds. Changes of direction take 2.17 → 2.00 s, braking falls 8 → 5 %, and on-throttle rises 73 → 84 %.
  - Its steering reversals doubled (4.8 → 9.5 a minute), still inside the SAFE target (≤ 10).
  - LADA PRO and CONTENT still FAIL: no collision-free run in 140 runs, 100 of them skill-stage runs. The v2 cause stands: the LADA cannot carry speed at PRO / CONTENT angles on this track (v2 results, "LADA OZ5").
  - LADA PRO keeps its v2 checkpoint, because the best V3 run only tied it (−78.6) and amendment 2 replaces a v2 checkpoint only when a V3 run beats it.
  - LADA CONTENT's V3 checkpoint (run 126) beats v2 by 0.4 fitness, with the same 3/4 contacts.

## What changed in the driving (the owner's measures)

Before = the v2 checkpoint re-driven, the first run of its profile. After = the final V3 checkpoint. Both are Ferropolis,
seed 1, measured by `nti_style_metrics.gd` from the per-tick inputs, yaw, speed and the engine model's revs.

![V3 before/after](figures/fig_style_v3_before_after.png)

| car | profile | transition (s) | <10° per transition (s) | yaw peak (°/s) | yaw mean (°/s) | min km/h in transition | OZ entry km/h | OZ exit km/h | on throttle | braking | coasting | RPM drop | 1st initiation vs OZ2 entry (m; − = after) | drift continuity | handbrake pulls | steer reversals /min |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KAIJU | PRO | 1.26 → 0.93 | 0.69 → 0.62 | 57.6 → 57.5 | 32.9 → 40.4 | 57 → 57 | 80 → 81 | 79 → 79 | 42 % → 47 % | 11 % → 10 % | 2 % → 4 % | 1182 → 806 | -8.3 → -9.5 | 88 % → 92 % | 4 → 4 | 5.5 → 5.5 |
| KAIJU | CONTENT | 1.29 → 1.35 | 0.98 → 1.00 | 60.2 → 49.5 | 40.6 → 39.2 | 55 → 61 | 75 → 75 | 69 → 69 | 22 % → 20 % | 10 % → 9 % | 11 % → 9 % | 948 → 618 | -4.5 → -4.5 | 65 % → 64 % | 7 → 7 | 8.1 → 8.1 |
| KAIJU | SAFE | 1.79 → 1.38 | 1.19 → 0.89 | 53.5 → 42.8 | 26.6 → 31.2 | 57 → 70 | 83 → 85 | 81 → 83 | 26 % → 24 % | 14 % → 8 % | 5 % → 3 % | 536 → 300 | -9.4 → -9.4 | 78 % → 87 % | 8 → 6 | 15.7 → 5.6 |
| KITSUNE | PRO | 1.25 → 1.03 | 0.83 → 0.70 | 50.9 → 55.6 | 42.0 → 37.2 | 58 → 60 | 81 → 79 | 81 → 78 | 68 % → 71 % | 5 % → 2 % | 2 % → 5 % | 940 → 579 | -6.2 → -6.2 | 88 % → 90 % | 1 → 4 | 5.8 → 5.6 |
| KITSUNE | CONTENT | 1.97 → 1.25 | 1.52 → 0.66 | 54.0 → 62.1 | 43.0 → 37.6 | 47 → 45 | 77 → 59 | 70 → 60 | 50 % → 31 % | 5 % → 14 % | 9 % → 11 % | 964 → 558 | -3.2 → 0.3 | 77 % → 57 % | 9 → 21 | 12.3 → 30.1 |
| KITSUNE | SAFE | 1.92 → 1.25 | 1.51 → 0.74 | 53.6 → 44.9 | 25.9 → 32.5 | 61 → 72 | 74 → 81 | 69 → 78 | 46 % → 77 % | 5 % → 2 % | 8 % → 1 % | 1824 → 2298 | -15.2 → 0.1 | 76 % → 88 % | 4 → 3 | 4.5 → 4.8 |
| LADA | PRO (run 59, not bundled) | – → 0.87 | – → 0.57 | – → 62.1 | – → 56.7 | – → 42 | 54 → 57 | 54 → 56 | 24 % → 21 % | 6 % → 1 % | 6 % → 9 % | – → 2579 | -21.1 → -22.5 | 34 % → 35 % | 16 → 10 | 19.3 → 17.7 |
| LADA | CONTENT | 2.69 → 2.79 | 1.81 → 2.14 | 56.3 → 58.1 | 41.9 → 41.5 | 28 → 26 | 56 → 55 | 56 → 56 | 42 % → 41 % | 9 % → 8 % | 5 % → 6 % | 954 → 594 | -27.5 → -27.5 | 47 % → 46 % | 16 → 15 | 21.0 → 22.3 |
| LADA | SAFE | 2.17 → 2.00 | 1.68 → 1.35 | 57.1 → 50.4 | 24.9 → 24.2 | 42 → 48 | 62 → 69 | 62 → 69 | 73 % → 84 % | 8 % → 5 % | 2 % → 1 % | 2434 → 2054 | -9.3 → -5.0 | 83 % → 84 % | 2 → 1 | 4.8 → 9.5 |

Notes on the measures:
- **Yaw rate.** Peak yaw in a change of direction reached the production yaw-rate ceiling (`drive_model.gd`), before and
  after. Yaw use was 0.98–1.00 in every row, except LADA CONTENT at 0.96. A change of direction at a given speed cannot
  rotate faster.
  - The mean yaw in a change rose for KAIJU PRO (32.9 → 40.4°/s), KAIJU SAFE (26.6 → 31.2) and KITSUNE SAFE
    (25.9 → 32.5): the car stays nearer the ceiling for longer.
  - It fell for KITSUNE PRO (42.0 → 37.2) and KITSUNE CONTENT (43.0 → 37.6).
  - What V3 changed most is how little speed and revs a change costs.
- **Time below 10° between linked corners.** Across 259 linked changes of direction in collision-free runs (all cars, all
  profiles), the fastest spent 0.53 s below 10° and the shortest took 0.80 s.
  - PRO's targets (≤ 0.55 s below 10°, ≤ 1.0 s per change) were reached on single changes, not on both changes of a lap
    at once.
  - CONTENT's 0.5 s was never reached by a clean change.
- **Throttle continuity** (share of the drift section at ≥ 60 % throttle) rose for KAIJU PRO (42 → 47 %), KITSUNE PRO
  (68 → 71 %) and KITSUNE SAFE (46 → 77 %). It fell slightly for KAIJU CONTENT and SAFE, and sharply for KITSUNE CONTENT.
- **Initiation distance.** The first slide (OZ2) still begins after the zone entry: 4.5–9.5 m late for KAIJU PRO, CONTENT and
  SAFE and KITSUNE PRO. KITSUNE SAFE now starts at the entry (15 m late → 0), and KITSUNE CONTENT too (3 m late → 0); LADA
  SAFE 9 → 5 m late. OZ3, OZ4, OZ7 and OZ8 are entered already sliding (carried from the zone
  before). OZ5 and OZ6 are re-initiated after the straightening above.

## Before / after footage (same track positions)

The KAIJU checkpoints, rendered in the LAB's AI DRIVER mode (Movie Maker, chase camera, HIGH, telemetry on), before
(v2) and after (V3). Both clips are cut at the same judge stations, 300 m and 575 m: OZ4 → change of direction → OZ5 →
OZ6 → change of direction. The capture logs the frame at each station (`ai_driver_capture.gd --stations`). Each render
repeats its training run (render check below).

| KAIJU | time 300–575 m (s) | mean / min km/h | below 10° (s) | in a slide ≥ 15° | braking | OZ4 → OZ5 change: s, min km/h, RPM drop | OZ5 → OZ6 change: s, min km/h, RPM drop |
|---|---|---|---|---|---|---|---|
| PRO | 14.09 → 14.10 | 77 / 49 → 77 / 51 | 1.38 → 1.23 | 82 → 87 % | 13 → 14 % | 1.26 s, 49, 2363 → 0.99 s, 52, 712 | 1.26 s, 65, 0 → 0.87 s, 62, 899 |
| CONTENT | 13.98 → 14.23 | 71 / 39 → 71 / 39 | 3.89 → 3.92 | 63 → 64 % | 13 → 11 % | not linked (no slide into it) → not linked (no slide into it) | 1.29 s, 55, 948 → 1.35 s, 61, 618 |
| SAFE | 15.31 → 13.60 | 73 / 50 → 80 / 56 | 3.23 → 1.77 | 67 → 80 % | 18 → 11 % | 1.33 s, 50, 1073 → 1.16 s, 75, 601 | 2.25 s, 64, 0 → 1.59 s, 65, 0 |

- **What the clips show:**
  - **KAIJU SAFE** changed most. The same 275 m take 1.7 s less, the OZ4 → OZ5 change keeps 75 km/h instead of dropping to
    50, and the car spends 1.8 s below 10° instead of 3.2 s.
  - **KAIJU PRO** takes both changes faster (0.99 and 0.87 s against 1.26 and 1.26 s) and loses far fewer revs through
    OZ4 → OZ5. The stretch takes the same time.
  - **KAIJU CONTENT** barely changed: it is still not sliding into the OZ4 → OZ5 change (a re-initiation in OZ5), and
    only the OZ5 → OZ6 change keeps more speed (61 km/h minimum against 55).
- An RPM drop of 0 means the revs did not fall during the change.
- **Render check.** Each render finished within 0.02 s (two physics ticks) of its training run's lap time: PRO 29.07 /
  29.08 and 29.28 / 29.30 s; CONTENT 30.27 / 30.29 and 30.37 / 30.39 s; SAFE 30.15 / 30.17 and 28.74 / 28.76 s.
- **Files.** The Drive story folder `2026-12-17_ISSUE-161_PHASE-D-DRIVING-STYLE-V3` holds, for each KAIJU profile:
  - a side-by-side preview (two 540 × 960 halves above the metrics panel);
  - a sequential preview (before, then after, each labelled);
  - the metrics panel as a PNG.

  The Movie Maker originals (AVI) and the CRF 14 masters wait for the central uploader (see the Dev Log package).
- **Software render.** The clips are software renders (llvmpipe) in the cloud. They show the runs, not phone FPS.

## Runs, checkpoints and acceptance

| car | training runs (PRO / CONTENT / SAFE) | collision-free | of which skill-stage runs | transfer runs | final-measurement runs |
|---|---|---|---|---|---|
| KAIJU | 70 / 70 / 60 | 24 / 14 / 18 | 1 / 4 / 1 | 12 | 9 |
| KITSUNE | 70 / 70 / 60 | 16 / 4 / 60 | 2 / 32 / 1 | 12 | 9 |
| LADA | 70 / 70 / 60 | 0 / 0 / 60 | 50 / 50 / 1 | 8 (PRO on v2: not re-driven) | 6 (PRO on v2: not re-driven) |

- **Budget.** 200 training runs per car (PRO 70, CONTENT 70, SAFE 60), all used. The evaluation runs are separate, as
  pre-registered:
  - 12 transfer runs per car (REF-03 / REF-02, seeds 1–2), 8 for LADA;
  - 9 final-measurement runs per car (Ferropolis seeds 1–3), 6 for LADA.
  - The LADA PRO checkpoint is still v2, so it is not re-driven (amendment 2, F).
- **Identical runs.** The ES keeps a candidate whose fitness is not lower. Several checkpoints are therefore a later run
  that drove bit for bit like an earlier one: the mutation only touched numbers with no effect on that drive.
  - KAIJU PRO: checkpoint run 52 = run 40.
  - KITSUNE PRO: 66 = 46.
  - KAIJU SAFE: 189 = 152, 164 and 167 (the same trace hash).
- **Probes.** The nine probes were tried once each per profile, from its first collision-free run. Results:
  - Probes that became the new best (fitness higher, clean):
    - KAIJU SAFE: early swing;
    - KITSUNE PRO: swing throttle;
    - KITSUNE SAFE: hold through the change, then swing throttle, then the combination of the seven probes that had raised
      the fitness (all but the early swing and the flick);
    - LADA SAFE: throttle commitment.
  - The KAIJU SAFE combination (early swing, hold, swing throttle) touched a wall (1/1).
  - Two more were logged "NEW BEST" only because the ES keeps equal fitness. They drove bit for bit like the start: the
    flick in KAIJU PRO, and swing throttle in LADA SAFE.
  - **KITSUNE SAFE:** every probe stayed clean.
  - **KAIJU CONTENT and KITSUNE CONTENT:** every probe touched a wall.
  - **Flick** (`st_flick_s` 0.25):
    - inert (the same trace hash as without it) in KAIJU PRO, KAIJU SAFE and LADA SAFE;
    - a slightly different, slightly slower drive in KITSUNE PRO and SAFE;
    - wall contacts in KAIJU and KITSUNE CONTENT.
    The ES never kept a flick value that changed the drive.
- **Where the gains came from (final θ against v2):**
  - **KAIJU PRO:**
    - longer linking (`link_s` 1.10 → 1.29);
    - a longer look-ahead (1.40 → 1.54 s);
    - a shallower swing-tap threshold (12 → 8.6°);
    - a higher speed weight (0.80 → 0.88).
  - **KITSUNE PRO:** swing throttle 0.35 → 0.70.
  - **KITSUNE SAFE:**
    - slide held 12 m through the change;
    - early swing;
    - linking 1.1 → 3.3 s;
    - DRIFT-pull throttle 0 → 0.41;
    - a throttle floor of 0.66;
    - brakes at 20 %;
    - 2° more angle.
  - **KAIJU SAFE:** early swing (lead 3.9 → 8 m, hold 11 m).
  - **KAIJU CONTENT:** only small throttle / brake changes.

## Why no profile reached its style targets

1. **The straightening before OZ5 / OZ6.** On Ferropolis the change of direction from OZ4 into OZ5 and from OZ5 into OZ6
   runs through a short grip gap in the plan (found in the development runs, `PHASE_D_PREREG_AMENDMENT_2.md` G).
   - Holding the slide through it (`trans_hold_m`) or starting the swing earlier (`trans_lead_m`) shortened the change in
     SAFE.
   - In PRO and CONTENT, at 75–81 km/h zone entry, the same two probes touched a wall in 7 of 8 runs. KAIJU PRO's early
     swing was clean but slower.
   - So every clean checkpoint keeps a 0.5–0.8 s straightening there, which the re-initiation gate (≤ 0 re-initiations)
     counts.
2. **Production yaw ceiling.** A change of direction already runs at the car's yaw limit (yaw use ≈ 1.00). Faster swings
   are not available without changing physics, which V3 must not do. The remaining time is speed and line, and the
   wall leaves little room for either.
3. **The angle and rear-gap gates of amendment 1 still fail.** A1 (PRO 32–45°, CONTENT 40–55°) and R (rear-wall band)
   fail on every PRO and CONTENT checkpoint, as in v2. More angle in the probes ("+5° on the throttle") touched walls in
   every A86 PRO and CONTENT profile (LADA PRO / CONTENT ran no probes: no collision-free start).
4. **One training seed.** The search ranks on seed 1 only. Its improvements are small enough that they do not carry to
   seeds 2 and 3 for KAIJU (see the seed table below).

## Final measurement: Ferropolis seeds 1, 2, 3

Wall / judge contacts per run (a judge contact is a clearance ≤ 0.03 m). Bold = collision-free. v2 = the baseline
re-drive of the v2 checkpoints on the same seeds.

| car | profile | V3 seed 1 | V3 seed 2 | V3 seed 3 | v2 seed 1 | v2 seed 2 | v2 seed 3 |
|---|---|---|---|---|---|---|---|
| KAIJU | PRO | **0/0** | 2/2 | 1/2 | **0/0** | 2/0 | **0/0** |
| KAIJU | CONTENT | **0/0** | 1/1 | 2/2 | **0/0** | 2/3 | 2/2 |
| KAIJU | SAFE | **0/0** | 1/1 | 0/1 | **0/0** | **0/0** | **0/0** |
| KITSUNE | PRO | **0/0** | 2/4 | 1/0 | **0/0** | 3/2 | 3/5 |
| KITSUNE | CONTENT | **0/0** | 6/5 | 7/7 | 1/0 | 2/2 | 1/2 |
| KITSUNE | SAFE | **0/0** | **0/0** | **0/0** | **0/0** | **0/0** | **0/0** |
| LADA | PRO | v2 kept (not re-driven) |  |  | 5/4 | 9/10 | 8/8 |
| LADA | CONTENT | 3/4 | 6/5 | 5/5 | 3/4 | 5/4 | 5/5 |
| LADA | SAFE | **0/0** | **0/0** | **0/0** | **0/0** | **0/0** | **0/0** |

- **Seed 1 repeats the training run.** Every V3 seed-1 run has the same trace hash and fitness as its training checkpoint (8 of 8).
- **Collision-free on all three seeds:** KITSUNE SAFE and LADA SAFE, as in v2. KAIJU SAFE was clean on all three in v2, and V3 is clean only on seed 1 (seed 2 1/1, seed 3 0/1): a robustness regression.
- **KITSUNE PRO** is a little better off seed 1 than v2 (2/4 and 1/0 against 3/2 and 3/5). **KITSUNE CONTENT** is worse (6/5 and 7/7 against 2/2 and 1/2). **KAIJU PRO** went from 2/0 and 0/0 to 2/2 and 1/2.
- None of this changes a verdict: the verdicts come from the search (amendment 2, F); these runs are measurement only.

## Zero-shot transfer: REF-03 Vallelunga, REF-02 Jarama

The V3 checkpoints, driven unchanged, seeds 1 and 2. The v2 columns are from `PHASE_D_TRAINING_V2_RESULTS.md`.

| car | profile | V3 REF-03 s1 | V3 REF-03 s2 | V3 REF-02 s1 | V3 REF-02 s2 | v2 REF-03 s1 · s2 | v2 REF-02 s1 · s2 |
|---|---|---|---|---|---|---|---|
| KAIJU | PRO | 6/6 | 4/3 | 4/4 | 4/5 | 3/2 · 2/1 | 3/3 · 6/4 |
| KAIJU | CONTENT | 3/2 | 6/7 | 4/5 | 4/3 | 7/7 · 6/4 | 3/3 · 2/3 |
| KAIJU | SAFE | 4/5 | 4/3 | 1/1 | 5/4 | 4/4 · 2/1 | 1/1 · 3/1 |
| KITSUNE | PRO | 3/1 | 7/6 | 3/3 | 4/3 | 3/3 · 5/3 | 2/3 · 6/8 |
| KITSUNE | CONTENT | 6/6 | 6/4 | **0/0** | 2/3 | 3/5 · 4/3 | 4/4 · 6/7 |
| KITSUNE | SAFE | **0/0** | 1/0 | 1/1 | 1/0 | **0/0** · 1/0 | 1/1 · **0/0** |
| LADA | PRO | v2 kept (not re-driven) |  |  |  | 9/10 · 10/10 | 9/9 · 8/11 |
| LADA | CONTENT | 8/10 | 11/11 | 3/4 | 3/5 | 9/9 · 11/10 | 4/5 · 3/4 |
| LADA | SAFE | **0/0** | 0/1 | 1/1 | **0/0** | 0/1 · 0/1 | 1/0 · 0/1 |

- **Collision-free transfer runs:** 4 of 32 for the re-driven V3 checkpoints, against 2 of 32 for the same profiles in v2 (LADA PRO, still on v2, is not counted).
  - V3's clean runs are KITSUNE SAFE REF-03 s1, KITSUNE CONTENT REF-02 s1, and LADA SAFE REF-03 s1 and REF-02 s2.
- **KAIJU** touches walls in all 12 transfer runs, as in v2 (12 of 12).
- **LADA SAFE** had one contact in every v2 transfer run (0/1, 0/1, 1/0, 0/1); V3 is clean in two of four.
- Transfer chooses nothing: no checkpoint is selected or tuned on these tracks.

## Anti-cheat (owner: "do not reward artificial steering oscillations, unnecessary handbrake usage or uncontrolled spins")

- **How the rules work.**
  - Every handbrake pull beyond 1 + transitions + re-initiations costs 10 fitness points.
  - Every second of handbrake beyond 0.35 s per allowed pull costs 10.
  - Every unlinked change of direction costs 20, and every slide flip outside a change costs 30.
  - Steering reversals per minute have their own target (SAFE ≤ 10, PRO and CONTENT ≤ 12).
  - Spins already invalidate a run (S3).
- **Effect.** No accepted or style-passing run exists, so no oscillation or handbrake pattern was rewarded with a verdict.
  - Five of six A86 checkpoints keep 4.8–8.1 steering reversals a minute and 3–7 handbrake pulls a lap.
  - KAIJU SAFE fell from 15.7 to 5.6 reversals a minute. LADA SAFE rose from 4.8 to 9.5, inside the SAFE target.
- **The exception: KITSUNE CONTENT.** Its v2 checkpoint had one wall contact. The pre-registered order puts a
  collision-free run first, and the only collision-free KITSUNE CONTENT runs came from the skill stage. The skill stage
  slowed the car by 2–23 % in 10 of its 12 road-shape bins.
  - Its checkpoint (run 127) is clean, but it pulls the handbrake 21 times and reverses the steering 30 times a minute,
    at 59 km/h OZ entry instead of 77.
  - The style penalty counts all of this (344 points; it fails 11 of 15 style gates, `handbrake_use` and
    `steer_rev_per_min` among them), but zero collisions rank first by design.
  - It is the checkpoint by the rule, and it is flagged here: it is not the driving the owner asked for.

## Generalisation safeguards

- **θ.** 31 general numbers per car and profile (amendment 1's 15 plus 16 style numbers). There are no stations, no
  track names and no per-corner values. `nti_ai_driver_test` checks this and that the neutral style numbers reproduce the
  #157 behaviour.
- **Skill table.** Neutral in every checkpoint except KITSUNE CONTENT (12 road-shape bins, no stations; see above).
- **Holdouts.** REF-04 Mondello and REF-05 Warsaw: no runs, no tuning, no evaluation. The trainer refuses them, and the
  AI DRIVER page locks them.
- **Production code unchanged.** Production physics, judge, scoring, car profiles and recordings are untouched, and so
  are the #157 files. The V3 driver is an NTI subclass (`nti_style_controller.gd`) that presses the InputMap actions only.

## REF LAB 1.8 (versionCode 9)

- **App.** REF LAB 1.8, package `com.karllondor.nitrowheelz.lab.ref`, versionCode 9 (1.7 = versionCode 8). It installs over 1.7 and keeps the same signer.
- **What changed.** The AI DRIVER mode bundles the V3 checkpoints:
  - KAIJU and KITSUNE: PRO, CONTENT and SAFE;
  - LADA: SAFE and CONTENT.
  LADA PRO keeps its 1.7 checkpoint. The hub heading reads REF LAB 1.8 and the AI DRIVER page adds a 1.8 note; nothing
  else in the app changed.
- **Code.** `game/` = commit 7e84af0a. The CI workflow `nti-ref-lab-apk.yml` builds that tree (SOURCE_COMMIT 7e84af0a, versionCode 9). CI run 50145092420 on 2eac7624: SUCCESS.
  - The source-commit check, scope and every test passed: `nti_reference_test` 612/0, `nti_ref_vehicle_setup`, `nti_reference_union_test` 147/0, `nti_academy_test` 57/0, `nti_ai_driver_test` 34/0 and `nti_driver_test` 16/0.
  - APK `NITRO-REF-LAB_v0.1.70-lab-ref.9_code9_7e84af0.apk`, versionName 0.1.70-lab-ref.9, signer SHA-256 cd1ae2a4…7be2.
  - APK SHA-256 ac87f480a3d635e05788230cb2a3b6f84e4e5dc7177f4537128ab07aa0bb00e8.
  - Actions artifact 17159036234 (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50145092420
- **Tests on that tree (local, Godot 4.7.2):**
  - `nti_ai_driver_test` 34/0, `nti_driver_test` 16/0, `nti_academy_test` 57/0;
  - `nti_reference_test` 612/0, `nti_reference_union_test` 147/0, `nti_ref_vehicle_setup` 64/0;
  - `scope_check` PASS.
- **Production untouched.** QA70, main, STABLE and their package names, signers and versionCodes are untouched.

## Remaining limitations and owner decisions

1. **The straightening before OZ5 and OZ6 is the main open problem.** Every checkpoint still drops below 10° for 0.5–0.8 s there. Removing it at PRO / CONTENT speed touched walls in 7 of the 8 PRO / CONTENT hold and early-swing probes.
   - Fixing it needs either a plan change (the grip gap between OZ4 → OZ5 and OZ5 → OZ6) or a slower entry.
   - The owner asked for momentum between corners, so a slower entry goes against the brief. This is an owner
     decision and is not tuned here.
2. **CONTENT has no showcase checkpoint.** KAIJU and KITSUNE CONTENT hold about 24°, not 40–55°. KITSUNE CONTENT's checkpoint is clean only because it is slower, and it uses the handbrake and steering the owner said not to reward.
   - Option A: keep it as the rule's checkpoint (bundled in 1.8, flagged).
   - Option B: bundle the v2 KITSUNE CONTENT checkpoint instead, which has one wall contact.
   - The owner decides.
3. **Robustness off the training seed.** The search ranks on seed 1. KAIJU's V3 gains do not hold on seeds 2 and 3, and KAIJU SAFE lost its three-seed clean record.
   - A multi-seed fitness (worst of seeds 1–3) would triple the cost per run.
   - It would need a new pre-registration and budget.
4. **LADA PRO and CONTENT** remain FAIL (the v2 cause: the LADA cannot carry speed at PRO / CONTENT angles on Ferropolis).
5. **The production yaw ceiling bounds the changes of direction.** Faster flicks need more yaw than the physics allows; V3 does not change physics.
6. **Owner phone QA of 1.8 is the acceptance step for the driving feel.** The numbers above cannot say whether it now "looks like a professional drift competitor".

## Files

- `game/scripts/track_intel/driver/nti_style_metrics.gd`: the style measures, targets and anti-cheat (nti-style-1).
- `game/scripts/track_intel/driver/nti_style_controller.gd`: the V3 controller (subclass of the #157 MPC controller).
- `game/scripts/track_intel/driver/nti_driver_theta.gd`: θ v2 (31 numbers); `nti_ref_pro_plan.gd`: the slide hold.
- `tools/track_intel/driver/ref_train.gd`: `--amend 2` training (probes, style-focused ES, acceptance).
- `tools/track_intel/driver/ai_driver_capture.gd`: `--stations` marks for same-position cuts.
- `docs/dev/track_intel/driver/runs/REF-01-v3/`: training histories, evaluation histories (`eval/`), final checkpoints,
  development runs (`dev_runs.json`) and `runs_summary.json`.
- `docs/dev/track_intel/driver/figures/fig_style_v3_before_after.png`.
- Footage: Drive story folder `2026-12-17_ISSUE-161_PHASE-D-DRIVING-STYLE-V3` (see the Dev Log package).

## Disclosures

- **Development runs** (before the pre-registration; never checkpoint candidates) are listed in amendment 2, section G.
  That covers the 27 baseline re-drives, the single development runs and one 12-run trainer dry run.
- **Footage pipeline test.** The footage assembly was first tested on the v2 render against itself (a dry run, not
  published).
- **KAIJU CONTENT panel.** Its first assembly stopped on the OZ4 → OZ5 change, which is not linked in either run (no data
  for the duration rows). The panel script now shows a "linked" row instead. The clips were assembled again from the same
  renders, with no new render.
- **The seed 1–3 and transfer clarifications** were added to amendment 2 after the counted training had started, before
  any run they govern.
