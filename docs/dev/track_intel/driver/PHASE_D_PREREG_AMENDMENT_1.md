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
