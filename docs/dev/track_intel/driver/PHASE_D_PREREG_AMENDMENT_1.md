# #161 Phase D · Pre-registration amendment 1 — owner decision "PHASE D CONTINUE" (2026-12-17)

Written and committed **before any training run of this iteration**. It extends `PHASE_D_PREREG.md`. The
original gates and the REF-01 step-1 results (`PHASE_D_REF01_RESULTS.md`) stay as they are: same files, same
verdicts.

## Owner decision (the points this amendment implements)
1. **Option B approved.** "Measure the closest point of the rear bumper/corner against the actual physical wall
   boundary. Keep the existing production judge, player scoring and historical recordings unchanged."
2. **Continue training.** The first clean run is a baseline, not the end of training. Optimise:
   - drift angle;
   - rear bumper proximity;
   - entry / exit speed;
   - transition smoothness;
   - zone accuracy;
   - drift continuity;
   - overall score.

   Keep the best valid checkpoint, reject regressions and keep the history. **200 attempts per vehicle**, with
   early stopping when every acceptance criterion holds consistently.
3. **Vehicle configuration.** Report what was actually used:
   - steering kit;
   - tyres and grip;
   - KAIJU #149 BEFORE/AFTER;
   - calibration.

   Find out whether steering lock or grip limits the drift angle. Production physics stay unchanged.
4. **LADA.** Investigate OZ5 on its own. Give LADA its own speed plan, earlier transitions and throttle
   management. LADA does not copy KAIJU's speed profile.
5. **Profiles** (zero collisions in all of them):

   | profile | drift angle | rear clearance | priority |
   |---|---|---|---|
   | SAFE | 20–30° | 1–2 m | |
   | PRO | 32–45° | 0.3–0.6 m | |
   | CONTENT | 40–55° | 0.1–0.3 m | spectacular, controlled, aggressive transitions |
6. **Generalisation.** The driver learns principles and reads track geometry. No memorised Ferropolis replay and
   no track-specific steering sequence. Mondello and Warsaw stay unseen holdouts.
7. **LAB.** Fix the zero-score overlay. Add a selectable AI DRIVER mode with:
   - vehicle;
   - profile;
   - camera;
   - optional telemetry.
8. Preserve QA70 and main. No physics cheats. No production scoring changes.

## A. Rear clearance metric (option B) — research measure only
- **Body points.** The three rear body probes of the track's own contact model (`drift_track.gd` BODY_PROBES):
  - rear-left corner (−1, −1);
  - rear-right corner (−1, +1);
  - rear bumper centre (−1, 0).

  They are scaled by the loaded car's `body_half_length` / `body_half_width`.
- **Distance.** `track.wall_clearance` is the same function whose value ≤ 0.03 m is a wall contact. It is the gap
  from the body skin to the barrier face of the walls that are really there.
- **Per Outer Zone.** The value is the minimum over the ticks where the car's station is inside the zone window
  [s0, s1]. Only probes on the zone's side of the road centre count.

  The result is reported as `rear_wall_m` per OZ.
- **What does not change.** The production judge, player scoring, the reference judge's own OZ measure (the rear
  bumper centre to the zone edge) and every stored recording. The judge's numbers are still reported next to the
  new metric.

## B. Profile gates (per assessed run)
Safety gates S1–S5 are unchanged and apply to every profile: zero race wall contacts, zero judge contacts, no
spin, no stop, no reverse, all zones entered, finish reached.

| gate | SAFE | PRO | CONTENT |
|---|---|---|---|
| A1: mean \|angle\| over all OZ windows | 20–30° | 32–45° | 40–55° |
| A2: max \|angle\| over the scoring section | ≤ 40° | ≤ 55° (unchanged) | ≤ 65° |
| R: `rear_wall_m` in **every** OZ | 1.0–2.0 m | 0.3–0.6 m | 0.1–0.3 m |
| Z: every Inner Zone / Touch-and-go target (Ferropolis: IZ1), wheel distance / quality | ≤ 1.5 m / ≥ 0.6 | ≤ 1.5 m / ≥ 0.6 | ≤ 1.5 m / ≥ 0.6 |

The owner set A1 and R. The A2 caps for SAFE and CONTENT are mine (A1 upper bound + 10°), set now, before any run.

**Verdicts per profile:**
- **ACCEPTED \<profile\>** = S1–S5 + A1 + A2 + R + Z.
- **CLEAN, NOT \<profile\>** = S gates only.
- **FAIL** = any S gate missed.

**"Consistently" = acceptance check.** The checkpoint is driven with the controller's input-noise seeds **1, 2 and
3** (the #157 controller's human-like launch delay and steering noise differ per seed), each from a fresh scene
load. Seed 1 is then driven once more: its trace hash must equal the first seed-1 run (S5). All four runs must
pass every gate of the profile.

## C. Training protocol (replaces per-station practice for this iteration)
- **What the driver learns: a general parameter vector θ per car and profile** (13 numbers, no station, no track
  name, no per-corner value):
  - `beta_deg`: the drift angle held in Outer Zones;
  - `rear_gap_m`: the rear-corner wall gap it aims at;
  - `clearance_m`: the body-to-wall margin of the corridor;
  - `line_pull`: how hard it follows the zone line;
  - `a_lat_scale`: the corner speed as a fraction of the car's identified drift capability;
  - `a_brake_scale`: entry braking;
  - `entry_s`: the time it takes to build up a drift;
  - `trans_lead_m`: how much earlier the direction change starts than the geometric switch;
  - `trans_len_m`: the length of the angle crossover;
  - `trans_speed`: the speed factor through a direction change (throttle management);
  - `w_beta` and `w_clear`: the controller's angle and wall weights;
  - `iz_inset_m`: the inner-target aim.
- **How the plan is built.** Every run computes it fresh from the track's geometry, the official briefing zones, the
  walls, the car's footprint and its identified drift capability (the #157 planner), plus θ. The REF-01 step-1
  per-station offsets and speed scales are **not** used. The same θ drives any track.
- **Optimiser.** A seeded (1+1) evolution strategy with per-parameter step sizes and the 1/5 success rule.
  - The start point is the REF-01 step-1 settings.
  - Each candidate is one full run with seed 1. It does not stop at a contact, so a failed run still reports how far
    it got and what it hit.
  - A candidate replaces the checkpoint only if its fitness is higher. Regressions are rejected and logged.
  - When a valid checkpoint passes every gate of its profile on seed 1, the acceptance check above runs.
  - When that check passes, the profile **stops early**.
- **Fitness.** It steers the search only. Acceptance is decided by the gates in B, never by the fitness.

  | case | fitness |
  |---|---|
  | invalid run (any S1–S3 miss) | −100 + 50 × the fraction of the scoring section completed − 5 × contacts |
  | valid run | 100 − penalties + bonuses |

  Penalties and bonuses for a valid run:
  - angle: 2 per degree outside A1, plus 1 per degree above A2;
  - rear proximity: 40 × the mean over OZs of the distance from `rear_wall_m` to the R band (m);
  - zone accuracy: 10 × (1 − IZ quality) + 10 × (1 − mean judge OZ quality);
  - drift continuity: 10 × (1 − the fraction of the scoring section held at \|angle\| ≥ 15°);
  - transition smoothness: 0.05 × the angle-rate RMS above 40 °/s;
  - entry / exit speed: +0.1 × mean scoring speed (km/h);
  - overall score: +0.3 × the Reference Score proxy.
- **Budget: at most 200 runs per vehicle.** Every run of that car counts: training candidates, acceptance runs and
  transfer evaluations.

  | use | runs |
  |---|---|
  | Ferropolis training | ≤ 180 |
  | PRO first | ≤ 100 |
  | then SAFE, warm-started from the best PRO θ | ≤ 40 |
  | then CONTENT, warm-started from the best PRO θ | ≤ 40 |
  | transfer evaluation | ≤ 20 |

  A profile's unused runs carry over to the next profile.
- **Records.** Every run is logged in a history file: θ, gates, metrics, fitness, accepted or rejected, trace hash.
  The best checkpoint per car and profile is saved as θ JSON.
- **Configuration.** Stock setup: no steering kit, production tyres and grip. KAIJU is the production car
  (= BEFORE #149). Steering kit, tyre and #149 effects are measured offline on the drive model (vehicle report) and
  never mixed into the stock results.

## D. Stages
1. Ferropolis (REF-01) training, three cars, SAFE / PRO / CONTENT.
2. Transfer to the authorised training tracks REF-03 Vallelunga and REF-02 Jarama. The Ferropolis θ is driven
   unchanged, as a **zero-shot generalisation check** (no tuning there in this iteration).
3. Held-out REF-04 Mondello and REF-05 Warsaw: **no runs** in this iteration. They wait for the validation stage.

Gates are not lowered after results. A missed gate is HOLD with its root cause.

## Amendment 1a — written after the first 51 runs, before the restarted training (2026-12-17)
**What happened.** The first ES series under section C used:

| car | runs |
|---|---|
| KAIJU | 23 |
| KITSUNE | 17 |
| LADA | 11 |

Every run had wall contacts:

| car | fitness range | contacts per run |
|---|---|---|
| KAIJU | −70 to −135 | 2–5 |
| KITSUNE | −60 to −150 | — |
| LADA | −105 to −195 | 5–14 |

The θ search alone did not remove the contacts:
- they happened at many places (OZ2–OZ7 and both direction changes);
- the invalid-run fitness counted contacts in steps of 5, so the search sat on flat plateaus.

These 51 runs stay in the history and **count against the 180 Ferropolis runs** of each car.

**Changes (no gate changes):**
1. **Skill table: a second, general thing the driver learns.**
   - 12 road-shape bins: the tightest radius within ±10 m (> 150 / 80–150 / 45–80 / < 45 m) × the distance to a
     change of drift direction (< 15 / 15–40 / > 40 m).
   - Each bin holds a speed factor and an extra wall margin.
   - A contact (a near miss < 0.10 m counts 0.4) lowers the speed factor by 5 % and adds 0.05 m of margin in the
     bins of the 25 m that led to it. Limits: factor ≥ 0.6, margin ≤ 0.6 m.
   - It is indexed by road shape, never by station. The same shape on any track gets the same treatment, so this
     is a learned driving principle, not a replay.
2. **Two alternating stages per profile, inside the same budget.**
   - SKILL: θ is fixed and the table learns from contacts until a run is valid, at most 12 runs in a row.
   - ES: the table is fixed and θ is mutated. A candidate with equal fitness is accepted as a neutral move; a lower
     one is rejected as a regression. After 10 invalid candidates in a row, the search goes back to SKILL from the
     checkpoint.
3. **Invalid-run fitness:** −100 + 50 × progress − 3 × contacts − 20 × seconds in contact. Smoother, so the search
   can tell "slightly scraped" from "hit hard".
4. **`a_lat_scale` mutation step:** 0.04 → 0.06.
5. **Remaining budget per car** (180 − the runs already used): KAIJU 157, KITSUNE 163, LADA 169.

   | profile | share |
   |---|---|
   | PRO | 100 − the runs already used |
   | SAFE | 40 |
   | CONTENT | 40 |

   Unused runs carry over.

The checkpoint now holds θ and the skill table (`theta_REF-01_<car>_<profile>.json`).

## Amendment 1b — written after 72 runs, before the next restart (2026-12-17)
**What happened under 1a.** The SKILL stage only slowed the car down and widened its margin. That made things
worse: more spins and reverses, and as many contacts as before.

| car | runs under 1a |
|---|---|
| KAIJU | 7 |
| KITSUNE | 7 |
| LADA | 4 |

**Diagnosis on KAIJU.** I ran three diagnostic runs with planned-line telemetry; they count in KAIJU's budget.
- **The controller does not track the plan.**
  - In the scoring section the median lateral error to the planned line is 1.44 m (p90 6.65 m), and the median
    angle error is 22.6°.
  - In OZ3–OZ4 the car held 9–13° against a 43° plan. It ran 1.4–1.6 m wide and touched the outer wall.
- **The drift does not start.** The #157 controller only initiates a drift above 0.88 × the planned speed, and
  the car was below that.
- **Speed in a slide runs away.** KAIJU went 20 km/h over the planned speed in OZ7, because the car accelerates
  in a slide.
- **Slowing down alone does not help.** Two diagnostic runs at `a_lat_scale` 0.74 and 0.66 still had 6 contacts
  each.

**Change.** The skill table also learns a **lateral bias** per road-shape bin:
- **The signal.** Over a run, the mean distance the car ran **outside** its planned drift line in that bin.
  Outside is the side the tail points to.
- **The update.** bias += 0.6 × that mean, limited to −1…3 m. The next plan moves the drift line inside by the
  bias wherever that road shape occurs.
- **Why this is not a replay.** It is the step-1 practice idea (aim where the car actually goes), indexed by road
  shape instead of by station. It is a correction of the car-and-controller system that transfers to any track.
- **Gentler speed rule.** The speed factor from a contact is now −3 % (was −5 %).
- **Longer SKILL stage.** At most 20 runs in a row.

**Budget.** The diagnostic runs count:

| car | runs used | PRO share now | SAFE | CONTENT |
|---|---|---|---|---|
| KAIJU | 33 | 67 | 40 | 40 |
| KITSUNE | 24 | 76 | 40 | 40 |
| LADA | 15 | 85 | 40 | 40 |

All 180 Ferropolis runs per car are counted. Gates unchanged.

## Amendment 1c — written after 103 runs, before the final series (2026-12-17)
**What happened under 1b.** The lateral bias learning diverged.

| car | runs under 1b | fitness under 1b | fitness under 1 |
|---|---|---|---|
| KAIJU | 12 | −92 to −199 | best −70 |
| KITSUNE | 12 | — | — |
| LADA | 7 | — | — |

In runs with spins the mean "outside" error per bin was −5 to −9 m. That is noise from the slides, not a
systematic offset. The bias ran to its −1 m limit and pushed the line toward the walls.

**SAFE defaults hit the walls too.** One SAFE run per car, counted: 2–6 contacts each, even aiming 1.5 m from
the wall.

**Root cause.** The controller does not establish the planned angle, so the car's path is wider than the plan by
more than any margin set so far. This is the #157 controller's tracking, not the targets.

**Final series for this iteration:**
1. **SKILL stage switched off** (`--no-skill 1`). The skill table code stays and is reported. Checkpoints of this
   series carry an empty table.
2. **θ gets one more general number:** `horizon_s`, how far ahead the #157 controller simulates its candidates.
   - The default is 1.2 s (#157: 36 × 1/30 s). The range is 0.8–2.4 s.
   - A drift at 75 km/h covers 25 m in 1.2 s, about one Outer Zone. Seeing further ahead is a general driving
     principle, not a track fact. θ now has 14 numbers.
3. **ES as in section C**, with equal fitness accepted as a neutral move and the 1a fitness for invalid runs.
4. **Remaining budget.** Every run so far counts, the diagnostics included:

   | car | runs used | PRO | SAFE | CONTENT |
   |---|---|---|---|---|
   | KAIJU | 46 | 54 | 40 | 40 |
   | KITSUNE | 37 | 63 | 40 | 40 |
   | LADA | 23 | 77 | 40 | 40 |

   180 Ferropolis runs per car in total.

Gates unchanged.

## Amendment 1d — LADA only, written after LADA run 54, before its restart (2026-12-17)
KAIJU and KITSUNE keep the 1c series unchanged.

**LADA OZ5 finding (owner point 4).** The 1c PRO best (run 28) ran OZ5 at 57 km/h against a planned 76 km/h,
at 12° against a planned 53°.
- The #157 controller starts a drift only above 0.88 × the planned speed. LADA never reached it, so it never
  drifted in OZ5.
- It drove on grip along a line placed for a drift, ran wide and hit the outside wall at s ≈ 381.
- The planned speed was out of reach because the #157 planner assumes the car gains 0.6 × its straight-line
  acceleration inside every drift station.
- `tools/track_intel/driver/accel_check.gd` measured the in-drift acceleration on the production drive model
  (`docs/dev/track_intel/driver/vehicle/accel_check.json`):

  | car | 25° | 35° | planner assumes |
  |---|---|---|---|
  | LADA | 0.8–2.5 m/s² | −1.1 to +0.3 m/s² | 4.3–5.5 m/s² |
  | KITSUNE | 4.7–6.8 m/s² | −0.4 to +1.0 m/s² | 8.6–10 m/s² |
  | KAIJU | 4.9–10.1 m/s² | (the simple hold cannot keep 35°) | 12–14 m/s² |

  On the straight the planner is conservative for all three cars (it assumes ≈ 10 % less than measured).

**Vehicle-specific speed planning.** θ gets a 15th general number, `drift_acc_id` (0–1, step 0.15), which blends
from #157's assumption (0) to the car's own identified in-drift capability (1). The capability is from
`nti_drift_accel.gd`: the production model, read-only, about 0.1 s per car, cached.
- **Speed.** In drift and transition stations the forward (acceleration) pass uses the identified in-drift
  acceleration at the planned angle and speed. It is never above #157's value.
- **Angle.** The planned angle is capped at the largest angle the car can hold without losing speed at the
  planned speed (never below 25°). For LADA that is about 35° at 50 km/h and 29° at 70 km/h. KITSUNE is capped
  only above about 65 km/h (34°). KAIJU is never capped.
- **Corner speed.** A capped station's corner speed follows the lower angle's lateral acceleration.
- **Default.** θ without the key is unchanged (0), so every 1c checkpoint plans exactly as before.
- **S4 input-only scan (`nti_driver_test.gd`).** The identification steps its own offline `NitroDriveModel` copies
  and sets their start speed, as the #157 planner's `identify_drift` does. The S4 scan now lists writes to a copy
  that the same file creates with `NitroDriveModel.new()` and never adds to the scene, and allows them. A new
  check requires that the identification file mentions no race, scene tree or `Input`. Every other write is
  still an S4 failure.

**The speed part alone was tried first.** Runs 55–59 used it without the angle cap:

| | angle | OZ5 speed | contacts |
|---|---|---|---|
| runs 55–59 | about 53° | 40–45 km/h | 9–21 per run |
| best 1c run | — | — | 5 |

LADA initiated the drift but could not keep 53° at those speeds: it lost speed, rotated tighter than the road and
crossed it wall to wall. That is what added the angle cap. All five runs are counted.

**Restart.**
- LADA PRO starts again from the 1c best θ with `drift_acc_id = 1` (`--used 59 --shares 41,40,40`, ES seed 164).
- SAFE and CONTENT follow with warm starts as in section C. ES can move `drift_acc_id` like any other number.
- Gates unchanged. 180 Ferropolis runs per car in total.

## Amendment 1e — acceptance by gates, not by fitness; written before any acceptance run (2026-12-17)
**What happened.** Two KITSUNE SAFE runs passed every SAFE gate on seed 1: run 128 (fitness 102.92) and run 134
(104.45).
- Neither was the checkpoint. Run 121 (105.41) had a higher fitness and misses R in one Outer Zone (0.96 m
  against the 1–2 m band).
- Section C started the acceptance check only for a new checkpoint, so these two runs were never checked.
- That conflicts with section C's own rule: *acceptance is decided by the gates, never by the fitness.*

**Change.**
1. **From now on**, every run that passes all gates of its profile goes to the acceptance check, whether or not it
   is the checkpoint. The check is seeds 2, 3, 1, and seed 1 must repeat the trace hash.
   - If the check passes, that θ becomes the profile's checkpoint with verdict ACCEPTED.
   - The fitness checkpoint is kept in the history.
   - This is in `ref_train.gd`. The three training processes already running keep the section C rule until they
     end.
2. **Runs before this amendment.** Each all-gates run that was not checked gets the same check afterwards
   (`ref_train.gd --mode accept --history … --run N`), highest fitness first, until one passes or the car's budget
   is spent. Every check run counts against the 200-run cap of that car. Once Ferropolis training has used its 180,
   the check runs come out of the 20-run transfer allowance.
3. Gates, fitness and the profile budgets are unchanged.
