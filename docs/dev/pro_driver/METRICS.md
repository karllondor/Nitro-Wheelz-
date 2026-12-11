# NITRO PRO DRIVER 1.0 — metrics and acceptance (issue #157)

Version: `pd-metrics-1.0` (code: `game/scripts/labs/pro_driver/pro_metrics.gd`).
Thresholds are fixed here BEFORE the full matrix is measured. Any later change gets a new
version line in the change log at the end of this file, with the reason and the evidence.

## Where the numbers come from

* Every trial is the real `race.tscn` started normally (normal start/reset placement) with the
  selected course and car, SUMMER / dry asphalt, physics mode `ARCADE_PLUS` (recorded per trial).
* The driver only presses the InputMap actions (`steer_left`, `steer_right`, `throttle`, `brake`,
  `handbrake`, and `action_secondary` for the Park START CARGO RUN button). The race reads them
  exactly as it reads a keyboard, pad or touch player.
* Telemetry is sampled once per 120 Hz physics tick AFTER the race tick has resolved wall
  contact (a post-tick node with physics priority +100).
* Contact/clearance uses the course's own contact geometry: `NitroDriftTrack._probe_penetration`
  with the same `BODY_PROBES` and body half extents the race uses for the wall, or the Park's
  `site.resolve_contact` with the real body for Cargo Crossover.

## Per-trial metrics

| Metric | Definition |
|---|---|
| `completed` | Circuits: the race's own `finished` flag with all laps (3) in `lap_splits`. Routes: the race's finish. Cargo: the Park's own CARGO RUN `run_finished` with `valid = true` and `missed = 0`. |
| `checkpoint_order_valid` | Same as completed (the game's own lap / gate logic decides; the driver never decides validity). |
| `contacts` | Number of separate contact events: body clearance <= 0.02 m after the race tick (includes light touches below the race's 1.2 m/s impact threshold). |
| `impacts_reported` | Increase of the race's own `wall_collision_count` during the run. |
| `recoveries` / `spins` | Shared recovery layer activations (spin angle above the profile abort angle, reverse travel, stall). Logged with time, station, speed, angle. |
| `reversals` | Number of times the car's signed forward speed went below -0.3 m/s. |
| `offtrack_m` / `offtrack_s` | Cargo: distance/time with the car centre more than 0.6 m beyond the painted edge (the game's own drift scoring half-width). Circuits/routes have walls at the edge, so off-track = contact. |
| `drift_fraction` | Distance with the game's own drifting definition (`|drift_angle| >= 10 deg`, forward, `> 4 m/s`) divided by the distance driven inside planned drift zones (drift + transition). |
| `angle_deg` | p10 / p50 / p90 / max of `|drift_angle|` over drifting ticks. |
| `speed_kmh` | p10 / p50 / p90 / max / mean of speed. |
| `beta_tracking_rms_deg` | RMS of (actual angle - planned angle) inside drift zones. |
| `line_rms_m` | RMS lateral distance to the planned line. |
| `clip_error_m_*` | Per planned corner apex: smallest lateral error to the planned clip within +-3 m of the apex station. |
| `apex_inner_gap_m_mean` | Distance from the car centre to the inner boundary at the clip (smaller = tighter clip). |
| `min_clearance_m`, `min_clearance_drift_m`, `near_wall_drift_m` | Smallest body-to-boundary gap; inside drift zones; distance driven in drift zones within 1.0 m of a boundary (proximity, a style measure). |
| `transition_success` | Planned direction changes where the angle changes side and reaches half of the new reference within the zone + 1 s; `transition_time_s_p50`. |
| `steer_rate_rms`, `gas_rate_rms`, `steer_reversals_per_s` | Input smoothness (units/s; steering direction reversals per second). |
| `banked_score` | The game's own scorer (`lap_score` on circuits, CARGO RUN score on the Park). Diagnostic only. |
| `cpu.*` | Controller time per tick (mean, p95, max, microseconds), replan time, rollouts, frame time p50/p95, plan build time. |

## Acceptance

A trial is **clean** when: completed and valid, 0 contacts, 0 reported impacts, 0 recoveries,
0 off-track distance, 0 reversals and (Cargo) 0 short jumps.

A trial is **accepted** (eligible as a showcase candidate) when clean AND the profile's style
floor holds on courses with planned drift zones:

| Profile | drift_fraction | median angle | transition_success |
|---|---|---|---|
| SAFE DRIVER | — (grip) | — | — |
| PRO DRIFTER | >= 0.70 | >= 22 deg | >= 0.75 |
| CONTENT DRIVER | >= 0.75 | >= 26 deg | >= 0.75 |

Accepted is a machine gate only. `human_visual_review` stays `REQUIRED`: style is judged by the
Owner from rendered video. A recovered run is never accepted, even if it finished.

## Group verdicts (course x car x profile, >= 3 seeds)

* PASS: every seed accepted. PARTIAL: at least one accepted. FAIL: none accepted (the root cause
  is reported from the logged reject reasons and telemetry). BLOCKED: the trial could not run.
* best / median / worst are ordered by the documented rank value in `tools/pro_driver/run_matrix.py`
  (`rank_value`): completion, clean, accepted first, then penalties for contacts/recoveries/
  off-track, then drift fraction, median angle and time.

## Seeds

Seed 0 is the noiseless reference. Seeds >= 1 add a seeded launch reaction (0.05–0.35 s) and a
small Ornstein–Uhlenbeck hand tremor on steering/throttle (amplitude 0.018) — imperfection in the
DRIVER's hands only; the simulation itself is deterministic and untouched.

## Change log

* `pd-metrics-1.0` (2026-12-10): initial definitions and thresholds.
* 2026-12-11, measurement note (no definition or threshold change): on Cargo Crossover the
  sampled body clearance can miss a short touch that the Park's own contact resolver counts
  (`contacts` < `impacts_reported` in some trials). Both counts were already part of **clean**
  (0 contacts AND 0 reported impacts), so no trial was accepted on the under-reported number;
  reports list both.
