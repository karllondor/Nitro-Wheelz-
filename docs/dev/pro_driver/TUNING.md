# NITRO PRO DRIVER 1.0 — tuning log after the first matrix (issue #157)

Version change: `pd-controller-1.0` / `pd-profiles-1.0` (commit `dd921815846d356d657ec1092d685adae0ec018e`)
→ `pd-controller-1.1` / `pd-profiles-1.1`. The metrics (`pd-metrics-1.0`) and the acceptance
thresholds in `METRICS.md` did **not** change.

## Why another iteration

The full matrix at `dd92181` was stopped after 84 of 252 anticipatory (`mpc`) trials, which
covered all of Sweepers and 21 Fuji trials. PRO DRIFTER on Sweepers came out at 6 clean and
3 accepted of 21. Most contacts were single touches between stations 155 and 212 m, in the long
bend before the start line. The partial results are kept as a diagnostic, not as delivery
evidence. Every delivered number comes from the final SHA (see `RESULTS.md`).

## Diagnosis (traced run: Sweepers, white, PRO, seed 3)

A per-tick trace of the controller showed the following chain:

* The car entered the long right-hander at 70–72 km/h. The plan wanted 62 km/h. The car built the
  extra speed itself with throttle during initiation and the early hold.
* The planned line moves about 9 m toward the inside over 30 m. A slide at that speed holds a
  radius v²/a that is about 30 % too wide, so the car stayed 4–10 m outside its line.
* About 1.3 s before the touch, every parameter variant of the policy search predicted wall
  contact within its 1.2 s horizon (cost above 4000). After that the car could only pick the
  least bad option, and released the slide into the outside wall.

Telemetry from all PRO trials showed a deeper cause. In the drift zones the cars **held 14–20°**,
but the plan **asked for 24–36°**, and the cars were slower than planned for 60–80 % of the
drift distance on Sweepers. The planner adds `beta_extra` degrees on top of each car's measured
natural steady angle. It then plans the speed from the identified a(β), so a deeper angle also
means a faster planned speed. The cars could not hold that pair. They ran slow and shed angle
through the speed-deficit rule (up to 14°), then ran wide. The plan was not feasible.

## Experiments (PRO DRIFTER, 7 cars × seeds 1–3, anticipatory strategy, real race scene)

Each variant ran in an isolated copy of the project, with switches read from the environment.
None of those switches exist in the delivered code. Counts are out of 21 trials per course.

| Variant | Sweepers clean / accepted / contacts | Touge clean / accepted / contacts | Kept? |
|---|---|---|---|
| baseline `dd92181` | 6 / 3 / 22 | 10 / 1 / 15 | — |
| e1: trail-brake into the entry; hold speed capped at 1.06 × plan; more angle when fast; left-foot brake | 8 / 1 / 21 | – | no: less drift |
| e2: left-foot brake against the plan speed only | 6 / 0 / 27 | – | no |
| e3: emergency candidate set (large moves when every variant predicts contact) | 6 / 3 / 21 | 10 / 1 / 15 | no: no effect |
| e4: e1 + e3 | 8 / 2 / 31 | 7 / 2 / 14 | no |
| e5: PRO `beta_extra` 6 → 2 (feasible angle and speed pair) | 14 / 5 / 9 | 13 / 1 / 6 | yes |
| e6: gentler speed-deficit angle shedding (0.5°/km/h, max 8°; was 0.8, max 14°) | 7 / 3 / 24 | 9 / 0 / 32 | with e5 |
| **e7: e5 + e6 (adopted)** | **19 / 4 / 2** | **13 / 0 / 15** | **yes** |
| e8: e7 + angle gain 0.5 (was 0.35) | 14 / 4 / 8 | 9 / 0 / 18 | no |
| e9: e7 + 3° angle bias in the controller | 17 / 6 / 5 | 11 / 0 / 6 | no: more contacts on Sweepers |

CONTENT DRIVER (7 cars × seeds 1–3, Sweepers / Touge clean of 21):

| Variant | Sweepers clean / contacts | Touge clean / contacts |
|---|---|---|
| baseline `dd92181` | 2 / 95 | – |
| shedding change only (`beta_extra` 10) | 0 / 102 | 0 / 70 |
| `beta_extra` 6 | 1 / 77 | 4 / 40 |
| `beta_extra` 6 + PRO clearance and wall weight | 0 / 62 | 2 / 33 |

CONTENT was left at its 1.0 definition. Only the shared hold-law change applies to it. None of
the CONTENT variants produced an accepted run: its root cause is a style target (26° median
angle, ≥ 0.75 drift fraction, 0.6 m clearance) that the controller cannot hold without contact
on these courses. The results report this as FAIL with that root cause.

## What 1.1 changes

* `pro_profiles.gd`: PRO `beta_extra` 6.0 → 2.0.
* `pro_controller.gd`: the hold law's speed-deficit angle shedding changes from
  `min(14, 0.8 × deficit_kmh)` to `min(8, 0.5 × deficit_kmh)`.

Nothing else changed: the input contract, physics, tracks, metrics and thresholds are untouched.
Remaining style misses are mostly median angles of 20–22° against the 22° PRO floor, and drift
fractions of 0.65–0.70 against 0.70 on the Touge. They are reported as such, not hidden.
