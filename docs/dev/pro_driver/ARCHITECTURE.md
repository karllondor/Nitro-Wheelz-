# NITRO PRO DRIVER 1.0 — architecture (issue #157)

Isolated R&D LAB on `experiment/nitro-pro-driver-v1`. Not integrated into production; no
production file is modified. Everything lives in new files:

| Path | Role |
|---|---|
| `game/scripts/labs/pro_driver/pro_route.gd` (`NitroProRoute`) | Course → uniform 1 m station/offset frame: centre line, tangents, curvature, hard walls, paint (Cargo), jump/deck flags, ordered gates. Built from the course's own data (`NitroDriftTrack` samples, or the Park's Cargo Crossover layout + `site.resolve_contact`). |
| `pro_profiles.gd` | The three profiles as data tables of the same controller: `SAFE`, `PRO` (default), `CONTENT`. |
| `pro_planner.gd` (`NitroProPlan`) | Offline plan per course × car × profile: corners, racing/drift line, angle reference, zones, speed profile, clip windows. |
| `pro_controller.gd` (`NitroProController`) | The one shared driver: launch → drive (policy + optional anticipatory policy search) → shared recovery. Output = steer / throttle / brake / handbrake values. |
| `pro_input.gd` (`NitroProInput`) | The driver's hands: presses/releases the real InputMap actions only. |
| `pro_session.gd`, `pro_session_post.gd` (`NitroProSession`) | Narrow opt-in adapter onto a REAL `race.tscn` that was started normally: isolation, manual takeover, pause, reset, telemetry after each race tick, metrics, ghost take. |
| `pro_transfer.gd` (`NitroProTransfer`) | Park only: drives (real inputs) from the Park spawn to the Cargo start box on an A* path over the Park's own contact geometry, then presses the real START CARGO RUN action. Not part of the measured run. |
| `pro_metrics.gd` (`NitroProMetrics`) | Per-trial metrics and the machine acceptance gate (see `METRICS.md`). |
| `pro_ghost_recorder.gd` | Subclass of the production replay recorder that never writes the player's `last.nwr`. |
| `pro_fixtures.gd` | Course roster resolved to real IDs (see `COURSES.md`). |
| `pro_driver_lab.gd`, `game/scenes/labs/pro_driver_lab.tscn` | LAB entry (course, car, profile, strategy, seed; START / STOP / RESET / VIEW REPLAY). |
| `game/tests/pro_driver/*.gd` | `pd_trial` (headless trial runner), `pd_lifecycle_test`, `pd_lab_test`, `pd_render` (Replay Studio film renderer). |
| `tools/pro_driver/run_matrix.py`, `lab.sh`, `run_tests.sh` | Matrix runner with one isolated profile per worker; LAB launcher; test runner. |

## 1. What moves the car

Only the production simulation. Every tick the session (physics priority −100, i.e. before
`race._physics_process` reads input) calls `NitroProInput.apply(steer, gas, brake, handbrake)`,
which does `Input.action_press/release` on `steer_left`, `steer_right`, `throttle`, `brake`,
`handbrake` (and `action_secondary` for the Park's START CARGO RUN button). The race then reads
those actions exactly as it reads a keyboard/pad/touch player and integrates its own
`NitroDriveModel`. There is no transform, velocity, grip, power, score or smoke write anywhere in
the LAB code; the trial runner fingerprints the race model's tunables before and after
(`physics_sha256`) and the lifecycle test asserts they are unchanged. Placement is the race's own
start position (`model.reset(track.start_position(), track.start_heading())`) and RESET is the
race's own `_reset_run()`.

## 2. Measured vehicle behaviour that shaped the design

Measured with the production `NitroDriveModel` configured by `CARS.configure_model` (probe scripts
were run headless; values reproduced by `NitroProPlan.identify_drift`):

* **Integration fidelity.** The model integrates almost identically at dt = 1/30 s and
  1/240 s (≤ 0.16 m position error over 1.3 s), so a 30 Hz private copy is a faithful predictor.
  One `step()` costs ≈ 3.3 µs.
* **Path control in a drift is speed control.** In an established slide the lateral
  acceleration is nearly constant for a car (it rises slowly with angle), so the drift radius is
  ≈ v²/a and barely responds to steering or throttle over half a second.
* **Angle vs lateral acceleration** (least-squares fit under drive, g ≥ 0.8):

| Car | a_grip m/s² | drive m/s² | a_drift (settled) | natural angle | a(β) = c0 + c1·β |
|---|---|---|---|---|---|
| red | 10.41 | 11.8 | 8.66 | 23.5° | 5.64 + 0.155 β |
| white | 10.41 | 13.3 | 8.96 | 23.9° | 5.99 + 0.164 β |
| e30 | 10.41 | 10.1 | 8.14 | 21.1° | 5.28 + 0.143 β |
| blue | 10.58 | 13.4 | 13.30 | 31.2° | 6.83 + 0.207 β |
| flame | 10.58 | 13.4 | 13.30 | 31.2° | 6.83 + 0.207 β (same driving profile as blue) |
| a86_kitsune | 10.75 | 20.1 | 14.75 | 27.5° | 9.15 + 0.181 β |
| a86_kaiju | 10.41 | 27.2 | 15.47 | 19.0° | 14.86 (flat) |

* **Weak cars cannot hold speed in a deep slide.** With a simple angle-holding controller at full
  throttle, red at ~34° decays to ~40 km/h (−3.4 km/h/s) and white/blue lose 7–12 km/h/s above 30°;
  only 10–21° drifts are steady states with constant inputs. Deep angles are driver-stabilised
  transients. Consequence: a slow slide tightens (R = v²/a) into the inside of the bend — the
  dominant failure mode during development.
* **Killing a slide.** Measured from a 20° slide: full countersteer turns the travel direction
  only 4–14° before grip returns (red), hands-off steering 35–43°. Strong cars (kaiju) recover
  only with the throttle nearly closed (≥ 0.3 throttle keeps the slide alive).

## 3. Planner (`NitroProPlan.build`, once per run, 0.3–1.2 s)

1. **Corners** from the course's own centre-line curvature (never from an invented line):
   curvature runs above 1/110 m⁻¹, gaps ≤ 5 m bridged, runs split at curvature minima, ≥ 15° of
   turn kept, apex at 55 % of the turn.
2. **Corridor** from the hard boundaries minus the body's lateral extent at the expected angle
   (`half_length·sin β + half_width·cos β`) and the profile clearance.
3. **Line**: outside–inside–outside keys per corner (bounded by the neighbouring corners), then
   an elastic-band optimisation towards minimum curvature (`line_pull`), twice (the second pass
   with the drift-angle corridor).
4. **Drift reference**: a corner is a drift corner when its turn ≥ the profile's `drift_turn_deg`
   and the drift speed `sqrt(a(β)·R_line)` ≥ `min_drift_kmh`. β = min(profile base, car natural
   angle + profile extra) ± 5° for long/short bends, clamped to the profile range. Short opposite
   flicks between two drift corners become transitions (linked drift). Zones: GRIP, DRIFT,
   TRANSITION, RELEASE, JUMP. The hold ends `exit_lead_s` (0.6 s) before the bend ends (never
   before the apex) because a slide keeps turning the car after the driver unwinds.
5. **Speed profile**: grip `sqrt(a_grip/κ)`, drift `sqrt(a(β)/κ)`, per-corner mean-radius cap,
   forward/backward passes with the car's measured drive and brake; jump approach cap.

## 4. Controller (one implementation, profile = parameters)

`tick()` at the fixed 120 Hz physics step: **launch** (seeded reaction delay for seeds ≥ 1) →
**drive** → **recover** when needed. Planning is separated from fast control: the policy is
evaluated every tick; the anticipatory search runs every 6 ticks.

**Policy** (`policy(model, station, params)`), evaluated on the travel direction (in a slide the
nose points elsewhere):

* Pure pursuit on the planned line (look-ahead 4 + 0.45·v m) → required path curvature.
* **Grip**: wheel angle from the pursuit curvature and the speed-dependent lock; throttle/brake
  to the planned speed; traction control (never feed an unplanned slide; throttle closes towards
  0.05 above 14 m/s when leaving one); no powered entry from the grip law; leaving a slide never
  steers further into the rotation (countersteer is free).
* **Initiation** (drift zone, ≥ 88 % of the planned drift speed): handbrake flick or power-over
  (a search parameter).
* **Hold**: the angle target is the plan's β, shifted by the path error expressed as lateral
  acceleration through the identified a(β) slope, and reduced while the car is slower than
  planned (a slow slide sheds angle to carry speed and never adds angle). Steering trims the
  angle (into the turn adds, countersteer removes); throttle chases the speed that puts the slide
  on the line (`v = sqrt(a_lat/κ)`), with angle priority and a light brake for overspeed.
* **Linked transition**: begun 0.6 s before the plan's sign change (feint: full lock to the new
  side, light throttle).
* **Release**: a slide below 78 % of the planned speed, or travelling across the road, is
  released and the bend finished in grip.

**Strategies** (compared in the matrix):

* `feedback` — the policy with nominal parameters (lightweight baseline, ~45 µs/tick).
* `mpc` — bounded predictive policy search: every 6 ticks, ~15 parameter variants (lateral offset,
  speed scale, angle offset, steer bias, throttle bias, initiation mode, release) are rolled out
  closed-loop for 1.2 s on a private copy of the car's model (dt 1/30, the race's own tunables
  copied in; `predictor_physics_sha256` equals the race's) and scored for line, angle, speed,
  footprint clearance, Cargo paint, jump alignment, spin/reverse/stall, time-to-wall and progress.
  The cheapest variant (with hysteresis) drives until the next search.

**Shared recovery** (all profiles, logged): spin angle beyond the profile abort, reverse travel,
stall (> 1.6 s) or no launch. Sliding → countersteer to travel; otherwise point at the line 8 m
ahead, reverse out when facing away, nose against a boundary or pushing against an obstacle with
no motion. A recovered run is never accepted.

## 5. Isolation (why the owner's data is never touched)

* Every LAB/test/matrix process runs with its own `XDG_DATA_HOME` and refuses to start without
  `user://NITRO_PRO_DRIVER_LAB_PROFILE`.
* `race.results_open = true` for the whole run → the results/record/star path never runs; a
  reset re-applies it immediately and ends the measured run as `reset` (invalid).
* The replay recorder is the production recorder subclass that never writes `last.nwr`; Cargo
  best runs are not persisted (`cargo_run.persist = false`).
* Car selection via `nitro/car_variant` (never the garage writer), track via
  `nitro/selected_track`, Park mode `free`. SUMMER / ARCADE_PLUS are the isolated profile's
  defaults and are recorded in every result (`env`).
* The lifecycle test checks that no file appears in `user://` outside the LAB folder.

## 6. Ghost Factory and Content Quality Gate

* `NitroProSession.ghost_take()` returns the production recorder's own take (completed lap take,
  or the Park snapshot) with `meta.pro_driver = {autonomous, demonstration, profile, seed,
  strategy, controller/session versions, accepted, course}`; `save_ghost()` writes it with the
  production `ReplayStore.save` into the LAB profile's library. No new replay format; stars,
  unlocks, records and leaderboards are never touched.
* Matrix trials (`pd_trial.gd`) copy each saved replay next to the trial result
  (`<trial>.nwr`, with `ghost_file`, `ghost_sha256`, `ghost_frames`, `ghost_seconds` in the JSON)
  and then erase it from the LAB library with `ReplayStore.erase_saved`, so the production
  8-replay library limit never refuses a later trial's save. The LAB scene keeps its replays in
  the library so VIEW REPLAY can open them.
* Replay bytes: car motion, impacts and skid marks are bit-identical between two runs of the same
  trial; the header's `created` time and the sky/cloud phase in the visuals block are not.
* Gate: `pro_metrics` rejects incomplete/invalid runs, contacts (measured and game-reported),
  recoveries/spins, reversals, off-track and style-floor misses. `human_visual_review` is always
  `REQUIRED`; rendered films come from the real Replay Studio (`pd_render.gd`, AUTO director).

## 7. Manual takeover, pause, reset, lifecycle

Any real key, pad button/axis (> 0.35), touch or mouse press disengages the driver at once and
releases every action (PAUSE/`ui_cancel` excepted: the driver pauses with the race and releases
its inputs). STOP = `session.stop()`. RESET = the race's own reset. Leaving the tree releases all
actions. All covered by `pd_lifecycle_test` and `pd_lab_test`.
