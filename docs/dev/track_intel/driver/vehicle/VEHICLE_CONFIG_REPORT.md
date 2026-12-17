# #161 Phase D · vehicle configuration and drift envelope (owner point 3), 2026-12-17

**Method.** Measured on the production drive model:
- `NitroDriveModel` + `car_catalog.configure_model`;
- the REF LAB's own setup steps, used read-only: `nti_vehicle_setup.KAIJU_PATCH` and `nti_ref_stance.kit_lock_add` /
  `grip_factor`.

**No physics value was changed.** Tool: `tools/track_intel/driver/vehicle_envelope.gd`. Data:
`vehicle_envelope.json`.

## Configuration used in training (all Phase D runs)
| item | used |
|---|---|
| setup | **stock**: the REF LAB vehicle setup is not active in training (`nitro/ref_lab/vehicle_setup_enabled` false), so camber, spacers and kit have no effect |
| steering | STANDARD: no kit |
| tyres / grip | production values; the default stance gives a grip factor of exactly 1.0 |
| KAIJU | production = **BEFORE #149**: `slide_drive_accel_limit` 0, `powered_handbrake_grip` 0, `slide_yaw_damping` 0 |
| calibration | the #157 planner identifies each car's drift capability from its own drive model at plan time: a(β) fit, natural angle. Phase C drift maps are not used by the MPC driver. |

## Effective parameters
Lock values are the maximum steering angle in degrees at 0 / 40 / 60 / 72 km/h. Grip and #149 columns are the
production values.

| car / config | lock | front grip | rear grip | rear slide grip | countersteer assist | #149 slide terms |
|---|---|---|---|---|---|---|
| LADA stock | 35.5 / 28.0 / 24.3 / 22.0 | 6.15 | 5.95 | 0.60 | 0.66 | 0 / 0 / 0 |
| LADA WiseFab | 52.0 / 40.3 / 34.5 / 31.0 | 6.15 | 5.95 | 0.60 | 0.66 | 0 / 0 / 0 |
| KITSUNE stock | 37.0 / 29.2 / 25.3 / 23.0 | 6.45 | 6.05 | 0.63 | 0.70 | 0 / 0 / 0 |
| KITSUNE WiseFab | 53.5 / 41.6 / 35.6 / 32.0 | 6.45 | 6.05 | 0.63 | 0.70 | 0 / 0 / 0 |
| KAIJU stock (BEFORE #149) | 36.0 / 28.2 / 24.3 / 22.0 | 6.15 | 5.95 | 0.56 | 0.56 | 0 / 0 / 0 |
| KAIJU AFTER #149 | 36.0 / 28.2 / 24.3 / 22.0 | 6.15 | 5.95 | 0.56 | 0.56 | 4.6 / 0.45 / 2.35 |
| any car, "loose rear" stance (camber −3 / −7, spacer 20 / 0) | as stock | ×1.02 | ×0.95 | ×0.95 | as stock | — |

The WiseFab kit adds 16.5 / 9 / 3.5° of lock at rest / 72 km/h / 162 km/h.

## Does steering lock or grip limit the drift angle? **No, not at Ferropolis speeds.**
**Closed-loop envelope.** A simple feedback driver (steer and throttle react to the angle error; throttle and a
little brake hold the entry speed) holds a target angle for 1.5 s within ±4° (worst 8°). The table gives the
largest angle it held in each speed band:

| car / config | 30–40 km/h | 40–50 | 50–60 | 60–70 | 70–85 |
|---|---|---|---|---|---|
| LADA stock | 45° | 40° | 50° | 45° | — |
| LADA WiseFab | 45° | 45° | 50° | 45° | — |
| KITSUNE stock | — | 55° | 50° | 45° | 25° |
| KITSUNE WiseFab | — | 55° | 45° | 40° | 30° |
| KAIJU stock (BEFORE #149) | — | 55° | 50° | 45° | 40° |
| KAIJU WiseFab | — | 55° | 50° | 45° | 40° |
| KAIJU loose rear | — | 55° | 50° | 45° | 40° |
| KAIJU AFTER #149 | 25° | — | — | — | — |

"—" means no held case in that band.

**Findings:**
- **Lock.** All three stock cars hold PRO angles (32–45°) at 40–70 km/h and CONTENT angles (40–55°) at
  40–60 km/h. The WiseFab kit adds lock but not held angle. In the held cases the front wheels were never on the
  lock: the model's countersteer assist and yaw-rate limit settle the slide below the lock. **Steering lock is not
  the limit.**
- **Grip.** Looser rear tyres change the held angle by at most ±5°. **Grip is not the limit.**
- **KAIJU AFTER #149.** The added slide drive limit and yaw damping make the slide shed speed. This simple driver
  held only 25° at 30–40 km/h. #149 is reported here only and never merged (owner rule).
- **Open loop.** With constant steer and throttle, stable slides settle at most:

  | car | max stable angle | speed |
  |---|---|---|
  | KITSUNE | 37° | 70–80 km/h |
  | KAIJU stock | 30° | 90–100 km/h (it gains speed in a slide under power) |
  | LADA | 26° | 50–60 km/h |

  Larger angles need active control.

**Conclusion.** The angles the profiles ask for are within what the stock cars can physically hold. In
Ferropolis runs the limit is the driver: planning and control. The REF-01 diagnosis (amendment 1b) shows:
- the controller does not start or hold the planned angle (median angle error 22.6°);
- it runs wide of its line (median 1.44 m);
- KAIJU's speed runs away in a slide.

Nothing in the physics was changed to make the driver pass.

## Addendum (amendment 1d) — speed in a drift, and why LADA fails OZ5
The angle envelope above does not say how much speed a car can **gain** while it holds a drift. That decides
whether a planned speed is reachable inside a long Outer Zone.

`tools/track_intel/driver/accel_check.gd` measures it on the production drive model, stock and read-only. It flicks
the car into a slide, holds the angle with steering feedback and constant gas, and takes the best dv/dt over one
held second. Data: `accel_check.json`.

| car | straight 0–100 km/h | in drift, 25° (40/55/70 km/h) | in drift, 35° | #157 planner assumes in drift |
|---|---|---|---|---|
| LADA | 3.3 s | 2.5 / 1.8 / 0.8 m/s² | 0.3 / −0.3 / −1.1 m/s² | 5.5 / 5.0 / 4.3 m/s² |
| KITSUNE | 1.65 s | 6.8 / 6.0 / 4.7 m/s² | 1.0 / 0.5 / −0.4 m/s² | 10.0 / 9.4 / 8.6 m/s² |
| KAIJU | 1.17 s | 10.1 / 9.7 / 4.9 m/s² | not kept by the simple hold | 13.8 / 13.1 / 12.3 m/s² |

- On a straight the #157 planner is conservative for every car. It assumes about 10 % less acceleration than the
  car has.
- In a drift it is optimistic for every car. It assumes 0.6 × the straight-line value. LADA has the least drive
  (11.8 m/s² against KAIJU's 27), so the gap is largest for LADA. At 35° and above, LADA cannot gain speed at all.

**LADA OZ5 failure (1c PRO best, run 28).**
- **Speed and angle.** LADA reached 57 km/h against a planned 76 km/h, and held 12° against a planned 53°.
- **Why no drift.** The #157 controller starts a drift only above 0.88 × the planned speed. LADA never got there.
  It drove on grip along a line placed for a drift, ran wide and hit the outside wall at s ≈ 381.
- **Planning fix (amendment 1d, θ `drift_acc_id`).** With the car's own in-drift acceleration in the plan,
  LADA starts the drift. At the planned 53° it then loses speed and rotates tighter than the road, so the plan also
  caps the angle at what the car can hold without losing speed: about 35° at 50 km/h and 29° at 70 km/h for LADA.
- **Other cars.** KITSUNE's OZ5 problem has the same root, milder. At 85 km/h it held 31–37° about 7 % under the
  planned speed and turned tighter than the road, from the outer edge to the inner wall. KITSUNE's 1c checkpoints
  plan without this change (`drift_acc_id` = 0).
