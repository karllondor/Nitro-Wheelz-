# NITRO PRO DRIVER: PHYSICS EXPERIMENT 1.0, KAIJU TRANSITION & ENTRY AGGRESSION LAB

Parent #157 · Driver #161 · REF LAB #164. Owner authorisation of 2026-12-18 ("EXTENDED PHYSICS RESEARCH — 3 HOUR SPRINT").
Branch `claude/physics-lab-ref19` (isolated experimental branch, based on REF LAB 1.8 at `ede73a91`). Not merged.
Production physics, scoring, QA70, STABLE and `main` are unchanged. No V4 training. No track geometry changes.
Mondello (REF-04) and Warsaw (REF-05) were not run.

**This report stops at the OWNER PHYSICS DECISION GATE (end of the document).**

## 1. Verdict in one page

- **The yaw-rate ceiling binds the direction change, and nothing else in the model can speed it up.**
  - In a full-lock step steer, the peak yaw equals the production ceiling at every speed from 40 to 140 km/h
    (66 → 26 °/s). With the ceiling removed (diagnostic only), the same car reaches 85 → 76 °/s.
  - With identical recorded inputs, only the ceiling variants shorten the ±20° swing: B −15 %, C −20 %, D −20 %.
  - Every E–I variant stays within −3.2 % … +4.1 % of A, because the clamp is binding while they act.
  - The held-angle envelope at speed changes only with B or C.
- **Physics alone does not make the frozen V3 driver better.**
  - In closed loop on Ferropolis, no variant shortens KAIJU's transitions (A 1.30 s; B 1.76; C 1.40; D 1.59; J 1.83).
  - No variant clearly beats STOCK's 3/9 clean runs (H2 4/9, which is within noise).
  - B and C double the straightening time (3.6 → 7.7–8.2 s): the policy was trained on STOCK, over-rotates with the
    extra yaw and then straightens to catch the car.
  - D ADAPTIVE leaves the stock behaviour intact (straightening 3.9 s, recovery identical to A). Its gate opened in 14 of
    16 linked KAIJU transitions, so the extra yaw was used.
  - On KITSUNE and LADA, D shortens the closed-loop transitions (KITSUNE 1.30 → 1.14 s, LADA 1.87 → 1.45 s).
- **The late initiation (4.5–9.5 m) is driver planning, not physics.**
  - The V3 checkpoints start the initiation at the zone entry: the trained entry look-ahead `st_entry_lead_s` is
    0.00–0.02 s for KAIJU. The car then needs 0.2–0.45 s to build the 15° slide.
  - No physics variant initiated earlier in closed loop. Most initiated later (B −12.4 m, C −10.4 m, J −11.5 m against
    A −7.7 m at the first zone) because the planner used the faster rotation to wait longer.
- **The limit is a combination.**
  1. The physics ceiling sets the fastest possible direction change.
  2. The planner sets when the drift starts.
  3. The STOCK-trained policy cannot use more rotation without straightening.
- **Rankings** (details in §9):
  - best technical variant: **D ADAPTIVE**;
  - most spectacular: **C EXTREME +30 %**;
  - most controllable: **D ADAPTIVE**, with **E2 STEER LOCK +30 %** a close second on recovery and S-bends.
- **J COMBINED (D + E2)** gives the best Academy S-bends (R12 swing 1.96 → 1.05 s, lateral error 15.5 m). It does not
  beat D on the race track with the frozen driver: 2/9 clean, an E2 contact at s = 298 on PRO seed 1.
- **V4 recommendation:**
  - retrain the driver under D (one physics change only, LAB first);
  - open the initiation look-ahead with a pre-registered target;
  - keep B and C as showcase options only;
  - test J as a second arm only if the budget allows.

## 2. What was built (REF LAB 1.9, LAB package only)

### Files

- `game/scripts/track_intel/physics/nti_lab_physics.gd`
  - The variant catalogue: `apply(model, id)` returns a report of every parameter changed (from → to).
- `game/scripts/track_intel/physics/nti_lab_drive_model.gd`
  - A subclass of the production `drive_model.gd`. It overrides only `_yaw_rate_limit()` (B, C, D, J) and counts gate
    episodes. `drive_model.gd` itself is byte-identical.
- `nti_physics_telemetry.gd`
  - Optional 30 Hz telemetry CSV, OFF by default.
- Session, hub, AI and recorder integration:
  - The variant applies identically to the owner's car, the AI DRIVER's car and the AI's MPC predictor.
  - The recorder manifest stores the variant.
  - A recording replays only under its own variant.

### Variants

| id | name | what changes (only this) |
|---|---|---|
| A | STOCK | nothing (production physics, 1.8 baseline; default) |
| B | SPORT +15 % | yaw-rate ceiling ×1.15 at every speed |
| C | EXTREME +30 % | yaw-rate ceiling ×1.30 at every speed |
| D | ADAPTIVE | ceiling up to ×1.30 only during a deliberate change of drift direction, toward the new direction (gate below) |
| E1 / E2 | STEER LOCK +15 / +30 % | front-wheel lock at speed (`steer_lock_mid_deg`, `steer_lock_high_deg`); lock at rest unchanged |
| F1 / F2 | ENTRY KICK +25 / +50 % | `power_entry_kick` (the model's only throttle-transient yaw term) |
| G1 / G2 | INERTIA −13 / −23 % | `yaw_torque_gain` ×1.15 / ×1.30 (= 1 / yaw inertia) |
| G3 / G4 | YAW DAMPING −25 / −50 % | `yaw_damping` ×0.75 / ×0.50 |
| H1 / H2 | CS ASSIST −25 / −50 % | `countersteer_assist` ×0.75 / ×0.50 |
| H3 | REGRIP SLOWER +50 % | `reattach_seconds` ×1.5 |
| I1 / I2 | SLIDE DRIVE 96 / 100 % | `slide_drive_factor` 0.92 → 0.96 / 1.0 (a declared power change in a slide, measured on purpose) |
| I3 | LIFT DECEL −50 % | `engine_brake_decel` ×0.5 |
| J | COMBINED D+E2 | D's adaptive ceiling + E2's lock at speed (chosen after A–I, rule in §8) |

### What the variants do not do

- No teleport, heading writes, forced drift angle or sideways velocity.
- No grip, drive-force, brake or top-speed change, except I1 / I2, which are declared.
- The test `nti_physics_lab_test.gd` guards this (61/61).

### D ADAPTIVE gate

The design was frozen before the closed-loop runs. The gate opens when all of these hold:

- steer ≥ 0.45 toward the new side;
- the old-side drift was ≥ 15° within the last 1.0 s;
- the yaw already turns toward the new side;
- the car is drifting (≥ 6° or slide ≥ 0.25);
- speed ≥ 8 m/s;
- the new-side angle is < 22°;
- the 0.6 s refractory period has passed, and the direction differs from the last episode.

Once open:

- It ramps in over 0.12 s and out over 0.25 s.
- It stays open for at most 1.2 s, and closes when the new-side angle reaches 22°, when the steer goes back, or when
  speed drops below 8 m/s.
- The boost applies only to yaw toward the new direction: it is a higher limit, never a force.

One detection fix was made before measurement and is disclosed:

- The first gate needed a steer reversal within 0.6 s.
- The V3 driver centres the steering for about 1.4 s first, so the gate opened on only 1 of 2 PRO transitions.
- The yaw-direction confirmation replaced it. The gains (+30 %, ramps) were not changed.

### What the model does not have (not invented)

- **Steering response:** a fixed slew of 18 rad/s (23 rad/s back toward centre). These are literals in `step()`. Full
  lock takes about 0.03 s, so the slew is not a limit at 120 Hz.
- **Input filter:** there is none between the touch joystick and `step()`.
- **Load transfer:** there is no load-transfer state. Axle grips are constants. The only load-like terms are the brake
  literal (the rear cap is multiplied by 1 − 0.30 × brake) and `power_entry_kick`, which is why F stands in for
  "weight transfer".
- **Hands-off recovery:** the recovery torque (2.7) and the extra damping (0.6) are literals.

## 3. Production physics inspection (owner item 01)

`drive_model.gd`, KAIJU in ARCADE_PLUS (real power off) on the Ferropolis stock setup.

| item | what the code does | KAIJU value | bottleneck? |
|---|---|---|---|
| Yaw-rate ceiling | `clamp((yaw_lateral_budget + slide_yaw_bonus·slide) / max(v, 3), 0.29, 2.25)` rad/s, applied after the yaw integration: a 1/v law | 13.5 + 2.6·slide | **Yes.** It binds in every fast transition (§4). |
| Yaw integration | yaw_accel = (front − rear lateral) × `yaw_torque_gain` + kicks + recovery, then `yaw_damping`, then the ceiling clamp | gain 0.5, damping 1.16 | Not while the clamp binds (G shows ±3 %). |
| Steering lock | speed-scheduled: rest / mid / high | 36° / 22° / 8° → 28.2° at 40, 24.3° at 60, 22.0° at 72 km/h | Partly. It limits the catch, not the swing (E). |
| Steering response | literal slew of 18 / 23 rad/s | – | No. |
| Countersteer assist | lerps the front wheels toward the travel direction by `countersteer_assist` × slide fraction | 0.56 | No for the swing. It shapes the hold (H). |
| Stabilisation / re-grip | rear re-attaches over `reattach_seconds`; hands-off recovery torque and damping (literals) | 0.52 s | No. |
| Throttle rotation | `power_entry_kick` (power-on entry); drive force × `slide_drive_factor` in a slide | 0.34; 0.92 | No. The kick is not triggered by the V3 inputs (F1 = A exactly). |
| Handbrake | handbrake grip and the flick yaw impulse | `flick_yaw_impulse` 0.52 | Not tested separately (unchanged in every variant). |
| Engine braking | `engine_brake_decel` on lift-off | 1.6 m/s² | No (I3: swing +0.2 %). |
| Weight transfer | not modelled (see above) | – | – |
| Speed limits | top speed and drive force unchanged in every variant | drive_accel 27.23 | – |

## 4. Physics capability: identical inputs (TEST 1, open loop)

### Method

- `tools/track_intel/physics/open_loop.gd` records the frozen V3 KAIJU checkpoint's real per-tick inputs in the LAB race
  under STOCK.
- It replays them unchanged:
  1. **in the race under every variant:** the inputs no longer fit the car, so contacts appear;
  2. **in pure-model windows:** 144 ticks before each drift sign change, 360 ticks long, from the identical recorded
     state.
- **Validations:**
  - the record reproduces the checkpoint hash (b2077ba8f5968bdd for PRO s1);
  - the A race replay reproduces the record hash;
  - the A window replay matches the record to 0.0007 m (rounding).
- One window, SAFE s2 at s = 495, sits on a contact (A error 7.8 m) and is excluded.

### Results

All variants, the seed-1 recordings of SAFE / PRO / CONTENT (5 valid swing windows):

| var | windows | swing +20°→−20° s | vs A | below 10° s | peak yaw °/s | extra new-side angle vs A | heading off A at window end | race replay contacts (PRO / SAFE / CONTENT: count @ first s) |
|---|---|---|---|---|---|---|---|---|
| A | 5 | 1.77 | – | 0.81 | 50.9 | – | 0.0° | 0 / 0 / 0 |
| B | 5 | 1.50 | −14.9 % | 0.71 | 58.1 | +7.9° | 13.8° | 6 @ 327 / 4 @ 345 / 4 @ 356 |
| C | 5 | 1.41 | −20.0 % | 0.66 | 64.8 | +15.7° | 26.2° | 1 @ 277 / 3 @ 336 / 5 @ 245 |
| **D** | 5 | **1.42** | **−19.7 %** | 0.66 | 61.0 | **+4.8°** | **10.7°** | 4 @ 512 / 5 @ 490 / 1 @ 559 |
| E1 | 5 | 1.78 | +0.5 % | 0.83 | 50.6 | +0.1° | 4.3° | 5 @ 109 / 6 @ 110 / 10 @ 110 |
| E2 | 5 | 1.78 | +0.7 % | 0.85 | 50.3 | +0.1° | 7.5° | 5 @ 102 / 3 @ 100 / 4 @ 101 |
| F1 | 5 | 1.77 | 0.0 % | 0.81 | 50.9 | 0.0° | 0.0° | 0 / 0 / 0 |
| F2 | 5 | 1.77 | 0.0 % | 0.81 | 50.9 | 0.0° | 0.0° | 0 / 0 / 6 @ 375 |
| G1 | 5 | 1.74 | −1.8 % | 0.80 | 51.2 | +0.2° | 1.3° | 5 @ 103 / 6 @ 102 / 4 @ 103 |
| G2 | 5 | 1.72 | −3.2 % | 0.80 | 51.4 | +0.4° | 2.2° | 8 @ 103 / 5 @ 100 / 4 @ 99 |
| G3 | 5 | 1.74 | −1.7 % | 0.78 | 51.3 | 0.0° | 1.8° | 4 @ 103 / 8 @ 102 / 6 @ 104 |
| G4 | 5 | 1.72 | −2.9 % | 0.74 | 51.7 | −0.2° | 4.4° | 4 @ 98 / 5 @ 96 / 7 @ 98 |
| H1 | 5 | 1.80 | +2.2 % | 0.81 | 51.2 | −0.7° | 1.3° | 3 @ 401 / 2 @ 362 / 5 @ 348 |
| H2 | 5 | 1.84 | +4.1 % | 0.82 | 51.3 | −1.3° | 2.3° | 3 @ 301 / 5 @ 354 / 5 @ 343 |
| H3 | 5 | 1.75 | −1.4 % | 0.80 | 51.1 | +0.2° | 0.5° | 4 @ 361 / 3 @ 470 / 4 @ 343 |
| I1 | 5 | 1.79 | +0.9 % | 0.81 | 50.7 | −0.6° | 0.8° | 4 @ 287 / 4 @ 279 / 6 @ 259 |
| I2 | 5 | 1.80 | +1.9 % | 0.81 | 50.6 | −1.2° | 1.7° | 5 @ 273 / 5 @ 275 / 6 @ 213 |
| I3 | 5 | 1.77 | +0.2 % | 0.81 | 50.7 | −0.1° | 0.2° | 3 @ 328 / 3 @ 333 / 7 @ 252 |
| J | 4 | 1.33 | −21.5 % | 0.61 | 62.0 | +6.4° | 20.8° | 4 @ 102 / 3 @ 100 / 4 @ 101 |

What the table shows:

- **All nine recordings (seeds 1–3, 10 valid windows):**
  - B −13.5 % (−3.2 … −23.9 %);
  - C −19.4 % (−3.2 … −33.1 %);
  - D −18.2 % (−3.1 … −30.7 %).
- **D gives C's swing with a third of C's over-rotation.** The gate closes at 22° on the new side, which C cannot do.
  Fig. 3 shows one transition: same input, D's yaw follows C while the gate is open, then falls back. The new-side
  angle ends at 34° against C's 49°.
- **Why the E–I race replays hit a wall:**
  - E and G hit the wall near s ≈ 100: with more lock or less inertia, the same input is no longer the right input.
  - F1 is identical to A because the V3 inputs never trigger the entry-kick term.
  - The race-replay contacts show that a STOCK-trained input sequence fits no other physics. They are not a safety
    ranking.

![Fig. 3](figures/fig3_transition_telemetry.png)

### Speed–angle capability (research items 1, 2, 4, 5)

Fig. 1 shows the step steer. Fig. 2 shows the swing time against speed with the ceiling bound.

![Fig. 1](figures/fig1_stepsteer_ceiling.png)

![Fig. 2](figures/fig2_swing_time_vs_speed.png)

**Fastest possible direction change.** The bound is the drift change divided by the sliding yaw ceiling, with the path
held. A real swing also turns the path, so it is slower: the measured ±20° swings sit 0.3–1.0 s above the bound.

| km/h | ceiling, sliding (A) | +30 % (C; D and J in the gate) | +35° → −35°, A | +35° → −35°, +30 % | ±20°, A |
|---|---|---|---|---|---|
| 40 | 83 °/s | 108 °/s | 0.84 s | 0.65 s | 0.48 s |
| 50 | 66 | 86 | 1.05 | 0.81 | 0.60 |
| 60 | 55 | 72 | 1.26 | 0.97 | 0.72 |
| 70 | 47 | 62 | 1.48 | 1.14 | 0.84 |
| 80 | 42 | 54 | 1.69 | 1.30 | 0.96 |
| 90 | 37 | 48 | 1.90 | 1.46 | 1.08 |
| 100 | 33 | 43 | 2.11 | 1.62 | 1.20 |
| 120 | 28 | 36 | 2.53 | 1.95 | 1.45 |

**Max held drift angle** (closed-loop hold, vehicle envelope, KAIJU stock setup; target grid 5°, max 55°; nothing held
at 30–40 km/h):

| km/h | A, D, E1–I3, J | B | C |
|---|---|---|---|
| 40–50 | 55° | 55° | 55° |
| 50–60 | 50° | 55° | 50° |
| 60–70 | 45° | 55° | 55° |
| 70–85 | 40° | 50° | 50° |

**Answers to research items 1, 2, 4 and 5:**

- **Item 4: is high-speed rotational authority artificially reduced?** Yes. The ceiling falls with 1/v:
  - 66 °/s at 40 km/h, 37 °/s at 100 km/h, 26 °/s at 140 km/h in the step steer;
  - the model without it reaches 85 / 81 / 76 °/s.
  - It is a deliberate arcade stabiliser. Raising it everywhere (B, C) costs controllability (§6).
- **Item 2: KAIJU's limits on the stock setup:**
  - it holds 55° at 40–50 km/h and 40° at 70–85 km/h;
  - +35° → −35° cannot be faster than 1.26 s at 60 km/h or 1.69 s at 80 km/h;
  - the V3 OZ4 → OZ5 change (about 1.0–1.3 s at 50–62 km/h) is already close to that bound.
- **Item 1:** the radius depends on the ceiling too: the yaw needed to hold a drift on radius R is v / R. At a fixed
  ceiling, a higher speed forces a larger radius or a smaller angle. The Academy controller could not hold KAIJU
  circles in the drift map (0/60 cells, as in Phase C), so no radius map is offered.

## 5. The frozen V3 driver on each physics (TEST 2, closed loop)

### Setup

- `ref_train.gd --mode theta` in the real LAB race scene on Ferropolis.
- Frozen V3 checkpoints, no optimisation.
- 3 profiles × seeds 1–3 (three starting conditions) per variant.
- The variant applies to the car and to the AI's predictor.
- STOCK reproduces the V3 checkpoint hashes.

### KAIJU, every variant (9 runs each)

Every run is listed individually in [PHYSICS_EXPERIMENT_1_RUNS.md](PHYSICS_EXPERIMENT_1_RUNS.md).

| var | clean | runs with contact | spins | REF score | OZ angle ° | transition s | below 10° s | after reversal to 10° opposite s | peak yaw °/s | min km/h | yaw above the stock ceiling s/run | straightening s | initiation m before zone (mean) | throttle mean | brake share | RPM drop | steer flips in drift |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **A** | **3** | 6 | 0 | 33.3 | 27.0 | **1.30** | 0.89 | 3.10 | 55.3 | 56.5 | 0.25 | 3.59 | 42.0 | 0.48 | 0.08 | 814 | 3.4 |
| B | 1 | 8 | 0 | 34.8 | 24.1 | 1.76 | 1.29 | 2.75 | 68.8 | 41.7 | 8.70 | 7.69 | 33.1 | 0.47 | 0.12 | 1266 | 5.3 |
| C | 2 | 7 | 0 | 32.1 | 24.3 | 1.40 | 0.94 | 2.22 | 76.9 | 50.7 | 8.01 | 8.16 | 34.7 | 0.47 | 0.10 | 749 | 5.2 |
| **D** | 2 | 7 | 0 | 33.7 | 26.8 | 1.59 | 1.09 | 2.67 | 58.2 | 55.5 | 1.10 | 3.93 | 40.6 | 0.46 | 0.08 | 944 | 3.7 |
| E1 | 3 | 6 | 0 | 33.7 | 26.7 | 1.58 | 1.17 | 3.17 | 53.6 | 48.3 | 0.27 | 3.55 | 39.7 | 0.48 | 0.09 | 1112 | 3.7 |
| **E2** | **3** | 6 | 0 | 33.0 | 27.8 | 1.61 | 0.95 | 2.30 | 53.9 | 57.0 | 0.27 | **2.53** | 38.1 | 0.48 | 0.08 | 912 | 3.4 |
| F1 | 1 | 8 | 0 | 32.1 | 27.0 | 1.23 | 0.86 | 2.44 | 54.7 | 54.8 | 0.24 | 4.23 | 41.7 | 0.47 | 0.08 | 936 | 4.9 |
| F2 | 1 | 8 | 0 | 33.3 | 26.0 | 1.54 | 1.08 | 2.74 | 60.2 | 50.0 | 0.24 | 4.30 | 40.1 | 0.46 | 0.07 | 1112 | 3.7 |
| G1 | 0 | 9 | 0 | 33.9 | 23.4 | 1.90 | 1.41 | 2.83 | 72.2 | 42.8 | 0.38 | 5.91 | 34.5 | 0.44 | 0.09 | 1591 | 4.7 |
| G2 | 2 | 7 | 0 | 34.3 | 27.2 | 2.01 | 1.51 | 2.77 | 61.5 | 45.3 | 0.32 | 4.88 | 34.7 | 0.45 | 0.10 | 1407 | 7.4 |
| G3 | 1 | 8 | 0 | 27.4 | 27.8 | 1.83 | 1.33 | 3.13 | 63.8 | 44.1 | 0.28 | 3.83 | 35.8 | 0.44 | 0.11 | 1332 | 6.0 |
| G4 | 1 | 8 | 0 | 30.0 | 22.5 | 1.79 | 1.27 | 3.03 | 69.8 | 39.0 | 0.28 | 6.69 | 26.0 | 0.43 | 0.07 | 1355 | 6.4 |
| H1 | 0 | 9 | 0 | 31.1 | 25.3 | 1.70 | 1.24 | 2.97 | 60.0 | 52.4 | 0.35 | 3.67 | 35.7 | 0.46 | 0.07 | 1150 | 5.8 |
| H2 | 4 | 5 | 0 | 30.6 | 24.8 | 1.65 | 1.13 | 2.35 | 55.9 | 49.3 | 0.23 | 3.72 | 39.5 | 0.47 | 0.08 | 830 | 5.3 |
| H3 | 2 | 7 | 0 | 33.7 | 25.3 | 2.15 | 1.47 | 2.73 | 59.7 | 51.0 | 0.20 | 5.59 | 34.6 | 0.44 | 0.10 | 1484 | 3.8 |
| I1 | 1 | 8 | 0 | 30.9 | 25.1 | 1.51 | 1.07 | 2.94 | 55.5 | 51.9 | 0.25 | 4.16 | 37.0 | 0.44 | 0.09 | 1251 | 4.6 |
| I2 | 2 | 7 | 0 | 32.5 | 24.7 | 1.74 | 1.24 | 3.39 | 57.1 | 54.3 | 0.36 | 4.16 | 35.8 | 0.45 | 0.10 | 796 | 4.2 |
| I3 | 3 | 6 | 0 | 33.5 | 24.8 | 1.83 | 1.39 | 2.94 | 59.8 | 45.6 | 0.29 | 5.48 | 36.9 | 0.46 | 0.10 | 1279 | 3.8 |
| J | 2 | 7 | 0 | 33.0 | 26.5 | 1.83 | 1.27 | 2.54 | 71.2 | 51.0 | 1.82 | 3.77 | 33.8 | 0.48 | 0.09 | 1267 | 3.9 |

How to read it:

- **STOCK itself is noisy.** A is clean only on seed 1 of each profile; seeds 2 and 3 touch a wall at s ≈ 230–611.
  With 9 runs, 2 against 3 clean runs is not a difference.
- No variant has more spins than A (zero everywhere). Every run finished.

**Is the extra yaw used?**

- B and C spend 8–9 s per run above the stock ceiling, against 0.25 s for A. That is mostly in held drifts, not in
  transitions.
- D spends 1.1 s and J 1.8 s, almost all in transitions:
  - D's gate opened in 14 of 16 linked KAIJU transitions, and J's in 13 of 18;
  - KITSUNE: D 16/18, J 13/17;
  - LADA: D 5/12, J 8/12.
- B and C have no gate.

### Per phase, KAIJU

APPROACH (zone entry km/h) · INITIATION (m before the zone; first zone) · DIRECTION CHANGE · SUSTAINED · EXIT:

| var | entry km/h | initiation mean / first zone m | change s | change min km/h | RPM drop | zone angle ° | continuity | rear < 0.3 m zones/run | exit km/h | straightening s |
|---|---|---|---|---|---|---|---|---|---|---|
| A | 79.6 | 42.0 / −7.7 | 1.30 | 56.5 | 814 | 27.0 | 0.77 | 0.4 | 76.2 | 3.59 |
| B | 78.1 | 33.1 / −12.4 | 1.76 | 41.7 | 1266 | 24.1 | 0.62 | – | 74.3 | 7.69 |
| C | 78.1 | 34.6 / −10.4 | 1.40 | 50.7 | 749 | 24.3 | 0.60 | – | 70.4 | 8.16 |
| D | 78.0 | 40.6 / −7.7 | 1.59 | 55.5 | 944 | 26.8 | 0.74 | – | 74.5 | 3.93 |
| E2 | 78.0 | 38.1 / −11.5 | 1.61 | 57.0 | 912 | 27.8 | 0.80 | – | 75.9 | 2.53 |
| J | 78.7 | 33.8 / −11.5 | 1.83 | 51.0 | 1267 | 26.5 | 0.77 | 0.7 | 76.5 | 3.77 |

The full per-phase tables for all 19 variants and the three cars are in the RUNS file.

**Individual failures (not hidden by the means):**

- **D, KAIJU PRO seed 1:**
  - The second linked change took 2.89 s. The gate opened, but the car straightened before the new side.
  - The first change took 0.99 s, equal to A.
- **J, KAIJU PRO seed 1:** a contact at s = 298, identical to E2's. The larger lock at speed puts the V3 line into the
  OZ4 wall.
- **B, KAIJU PRO seed 1:** a chain of contacts from s = 253 to 302 and beyond.
- **C, KAIJU PRO seed 1:** clean, but with 7.7 s of straightening against A's 1.2 s.

### Cross-vehicle (P3): KITSUNE and LADA, frozen V3 checkpoints

LADA PRO has no V3 checkpoint, so LADA ran SAFE and CONTENT. C ran only SAFE and PRO (KITSUNE) and SAFE (LADA).

| car | var | runs | clean | transition s | below 10° s | peak yaw °/s | min km/h | straightening s | initiation, first zone m |
|---|---|---|---|---|---|---|---|---|---|
| KITSUNE | A | 9 | **5** | 1.30 | 0.85 | 61.8 | 53.1 | 6.61 | −0.9 |
| KITSUNE | C | 6 | 3 | 1.46 | 0.93 | 59.0 | 62.1 | 9.00 | −3.1 |
| KITSUNE | D | 9 | 3 | **1.14** | 0.70 | 74.6 | 53.6 | 9.90 | −0.8 |
| KITSUNE | J | 9 | 3 | **1.07** | 0.70 | 74.8 | 54.1 | 9.30 | −6.7 |
| LADA | A | 6 | 3 | 1.87 | 1.32 | 55.6 | 43.7 | 9.54 | −11.5 |
| LADA | C | 3 | 3 | 1.83 | 1.07 | 60.2 | 51.7 | 4.18 | −5.2 |
| LADA | D | 6 | 3 | **1.45** | 0.98 | 64.6 | 48.2 | 10.19 | −8.7 |
| LADA | J | 6 | 3 | 1.56 | 1.02 | 64.5 | 47.4 | 10.30 | −14.7 |

- KITSUNE: D and J shorten the change by 12–18 %, but 3/9 runs are clean against STOCK's 5/9.
- LADA: D shortens the change by 22 % with the same 3/6 clean runs.

## 6. Academy manoeuvres (validation: figure-eight, S-bends, constant radius, hairpin, recovery)

### Setup

- `tools/track_intel/physics/manoeuvres.gd`: pure drive model with the Academy controller, using the same stock gains
  (Phase C maps) for every variant.
- Figure-eights: R19 and R9, three profiles each.
- S-bends: R12, R20, R32 and R48, 35° target.
- Constant radius: R24.
- Hairpin: R9.
- Recovery: 300° on R20, then hands straight.
- Determinism: A, D and E2 run twice give identical results.

### Results

| var | eight swing s (R19 S/P/C · R9 S/P/C) | S-bend swing R12 / R20 / R32 / R48 s | S-bend max lateral error m | circle β SD ° | hairpin s | recovery settle s / overshoot ° | spins |
|---|---|---|---|---|---|---|---|
| A | 1.73 / – / 1.51 · 0.85 / 0.96 / – | 1.96 / – / – / – | 17.3 | 8.0 | 9.52 | 0.72 / 4.1 | 0 |
| B | 1.35 / 2.16 / – · 0.79 / 1.68 / 1.31 | 1.23 / 1.29 / 1.39 / – | 50.4 | 9.5 | 9.53 | 1.78 / 26.2 | 0 |
| C | 1.20 / 1.28 / – · 0.77 / 1.51 / 1.26 | 1.36 / 1.53 / 1.34 / – | 46.8 | 10.9 | 9.13 | – / 31.3 | 0 |
| D | 1.11 / 1.61 / 1.46 · 0.81 / 0.79 / – | 1.60 / 1.51 / – / – | 17.8 | 8.0 | 9.52 | 0.72 / 4.1 | 0 |
| E2 | 1.72 / – / – · 1.16 / – / – | 1.30 / – / – / – | 15.5 | 8.1 | 9.43 | 0.70 / 4.5 | 0 |
| G4 | 1.57 / 1.91 / – · 0.68 / 1.43 / – | 2.21 / 1.81 / – / – | 28.6 | 9.7 | 9.09 | 0.87 / 17.9 | 0 |
| H2 | 1.21 / – / – · 1.06 / 1.13 / 1.94 | 1.73 / – / – / – | 41.1 | 8.1 | 9.45 | 0.74 / 8.8 | 0 |
| J | 1.16 / 1.53 / – · 1.14 / – / – | **1.05** / 1.53 / – / – | **15.5** | 8.1 | 9.44 | 0.70 / 4.5 | 0 |
| no ceiling (diagnostic) | 1.20 / 1.58 / – · 0.77 / 1.68 / 1.27 | 1.59 / 1.38 / 1.08 / 1.36 | 43.6 | 11.5 | 9.13 | – / 85.3 | 0 |

How to read it:

- "–" means the controller made no full ±20° swing there. That is not a failure: these are closed-loop manoeuvres, so
  each variant drives a different pattern.
- All 20 rows are in `data/manoeuvres_kaiju_summary.json`. Fig. 4 shows the controllability measures for every
  variant.

![Fig. 4](figures/fig4_controllability.png)

**Straight-line stability and recovery:**

- D recovers exactly like A (0.72 s, 4.1°), and J nearly so (0.70 s, 4.5°).
- In the unit tests, D's gate never opens on a slalom without a held drift, nor in a held drift (0 episodes).
- B, C and G4 overshoot by 18–31°. The car without a ceiling overshoots by 85°.

## 7. Remaining research items (3, 6, 7, 8)

### Item 3: why initiation is 4.5–9.5 m late

- **It is planning.** The V3 controller starts the initiation when the plan says "drift zone": `st_entry_lead_s` is
  0.019 s for PRO and 0 for SAFE and CONTENT.
- The slide counts from 15°. At about 80 km/h, building 15° takes 0.2–0.45 s, which is 4.5–9.5 m.
- Physics changes cannot move the trigger. In closed loop they made the planner wait longer:
  - first zone: A −7.7 m; D −7.7 m; B −12.4 m; C −10.4 m; J −11.5 m;
  - because the faster rotation catches up later.
- Earlier initiation needs the planner to look further ahead: the existing `st_entry_lead_s` and flick dimensions,
  with a pre-registered target.

### Item 6: where momentum is lost

- **Mostly in the transitions and the straightening between OZ4 → OZ5 → OZ6.**
  - In closed loop: zone entry 79.6 km/h, minimum in the change 56.5 km/h, RPM drop 814 (A).
  - With identical inputs, the variants barely change the minimum speed: −0.5 to −1.3 km/h for B, C and D in the
    windows.
  - So the speed loss is in the inputs: the lift (`st_trans_gas` 0.35), the handbrake taps and the straightening.
    It is not in the ceiling.
- B and C cost momentum (minimum 41.7 / 50.7 km/h) because the driver straightens to catch the extra rotation.

### Item 7: controllability with mobile joystick inputs

- The touch joystick reaches `step()` unfiltered, and the steering slews to full lock in about 0.03 s. A thumb flick
  is full lock.
- With B and C, every mistaken input rotates the car 15–30 % more:
  - recovery overshoot 26–31° instead of 4°;
  - S-bend lateral error ×2.7–2.9.
- D acts only after a held drift of ≥ 15° on the old side, with the steer and the yaw already reversing. A wobble on
  the straight or in a held drift cannot open it, and its recovery is identical to STOCK.
- **No human input was tested here.** The owner's phone QA on the 1.9 APK is the joystick test.

### Item 8: KITSUNE and LADA

- Run (§5): D's transition gain carries over, larger than on KAIJU in closed loop.
- KITSUNE loses clean runs (5/9 → 3/9). LADA does not (3/6).

## 8. J COMBINED: how it was chosen

### The rule

The rule was written before J was run (also in `nti_lab_physics.gd`):

1. Take every variant that shortened the identical-input swing by ≥ 10 % with less over-rotation than C. Only D
   qualifies: B −15 % but +7.9°; C is the reference; E–I are −3 … +4 %.
2. Add at most one E–I group that kept STOCK's 3/9 clean runs and lowered the straightening time. Only E2 qualifies:
   3/9, 2.53 s against 3.59 s. E1 and I3 also had 3/9, but E1 lowered the straightening by only 0.04 s and I3 raised
   it to 5.48 s.
3. Stack no maximum: no static ceiling, no inertia, damping, assist or power change.

### Results

| | A | D (best single) | J |
|---|---|---|---|
| open-loop swing vs A | – | −19.7 % | −21.5 % (4 windows) |
| open-loop heading off A at window end | – | 10.7° | 20.8° (the lock changes the identical input's effect) |
| KAIJU closed loop clean | 3/9 | 2/9 | 2/9 |
| KAIJU closed-loop transition | 1.30 s | 1.59 s | 1.83 s |
| KAIJU straightening | 3.59 s | 3.93 s | 3.77 s |
| Academy S-bend R12 swing / lateral error | 1.96 s / 17.3 m | 1.60 s / 17.8 m | **1.05 s / 15.5 m** |
| recovery | 0.72 s / 4.1° | 0.72 s / 4.1° | 0.70 s / 4.5° |
| KITSUNE transition (clean) | 1.30 s (5/9) | 1.14 s (3/9) | 1.07 s (3/9) |
| LADA transition (clean) | 1.87 s (3/6) | 1.45 s (3/6) | 1.56 s (3/6) |

J helps the Academy controller, which re-plans every tick. It does not help the frozen race driver.

## 9. Rankings (no automatic "fastest wins")

1. **Best technical variant: D ADAPTIVE.**
   - It is the only change that gives the physical transition gain (−18 to −20 % swing with identical inputs) and
     keeps the rest of the car STOCK: recovery, straight line, sustained drift (circle β SD 8.0 = A), held-angle
     envelope, S-bend tracking.
   - In closed loop with the STOCK-trained driver it is neutral on KAIJU and faster on KITSUNE and LADA.
2. **Most spectacular: C EXTREME +30 %.**
   - Peak yaw 77 °/s (A 55).
   - Holds 50–55° up to 85 km/h (A: 45° at 60–70 km/h, 40° at 70–85 km/h).
   - +16° more angle from identical inputs.
   - The price: straightening ×2.3, recovery overshoot 31°, S-bend error ×2.7.
   - B is the same story, a little smaller.
3. **Most controllable: D ADAPTIVE**, tied on the measures with E2 STEER LOCK +30 %.
   - E2 had the shortest straightening in closed loop (2.53 s), STOCK's clean count and one of the smallest S-bend
     errors (15.5 m), but it gives no transition gain.
   - H2 had 4/9 clean runs, but transitions 27 % longer and an S-bend error of 41 m. Its clean count is within noise.

## 10. Bottleneck verdict and V4 recommendation

### Verdict: a combination

1. **Physics:** the 1/v yaw ceiling sets the fastest direction change and the held angle at speed. Of the parameters
   the model has, only the ceiling moves the swing.
2. **Driver planning:** the initiation is triggered at the zone entry (look-ahead ≈ 0). That alone explains the
   4.5–9.5 m.
3. **Controller policy:** the V3 θ were trained on STOCK. They waste extra rotation (B, C: over-rotate, then straighten)
   and do not time the catch for D's faster swing on KAIJU.

### V4 recommendation (for the owner's decision; nothing started)

- **Physics:** adopt **D ADAPTIVE** as the V4 training physics, in the LAB only. Production stays STOCK until a separate
  production decision after the owner's phone QA.
- **Training:** retrain θ under D, with the same protocol and budget as V3 (pre-registered amendment, Ferropolis, seeds
  1–3, held-out tracks untouched). Two additions:
  - open `st_entry_lead_s` and the flick with a pre-registered target of "initiate 5–10 m before the zone";
  - keep the predictor exact (D is already mirrored in the MPC predictor).
- **Optional second arm:** J (D + E2), only if the budget allows. It may help the catch after training, but
  frozen-driver evidence does not support it today.
- **Do not adopt:**
  - B or C (controllability);
  - any E–I variant alone (no transition gain);
  - I1 / I2 (a power change in a slide);
  - G3 / G4 (less damping: overshoot).

## 11. REF LAB 1.9 APK (versionCode 10)

- **Package:** `com.karllondor.nitrowheelz.lab.ref`, the same signing key as 1.8. It installs as an update.
- **Build:** CI run 50427106534 (success), workflow `NITRO REF LAB APK` on `claude/physics-lab-ref19` at e8f0691a.
  - Built from game source `c0e4e0aa`, whose `game/` tree is identical to the branch head's.
  - Artifact `NITRO-REF-LAB-10-e8f0691a…`, retained until 2027-01-18.
  - APK `NITRO-REF-LAB_v0.1.70-lab-ref.10_code10_c0e4e0a.apk`, 154 567 889 bytes.
  - SHA-256 `281068a09f43a795d4a5626a58bc4caf4b3a7503af2386484a542e0f018a1cb1`.
  - versionName 0.1.70-lab-ref.10, versionCode 10.
  - Signer certificate SHA-256 `cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2` (CN=Nitro Wheelz
    Debug), the same as 1.8. CI states "PASS: APK identity - same package, same certificate, versionCode not lower:
    installs as an update".
  - CI tests in the same run:
    - reference 612/0, union 147/0, setup PASS;
    - Academy 57/0, AI DRIVER 34/0, driver 16/0;
    - PHYSICS LAB 61/0.
- **What the app offers:**
  - **PHYSICS LAB** page (hub menu):
    - A–D segments (default A STOCK);
    - an ADVANCED selector for E1–I3 and J;
    - RESET TO STOCK;
    - a technical panel listing every changed parameter, from → to, for the selected car;
    - the TELEMETRY toggle (OFF by default).
  - The active variant shows on the menu, DRIVE and AI DRIVER pages and on the race HUD card ("PHYSICS A STOCK", or the
    variant in gold with "· LAB").
  - It works in DRIVE (manual), AI DRIVER and the ACADEMY.
  - TAKE OVER, WiseFab, setup, cameras and recordings are unchanged.
  - A recording replays only under its own variant.
- **What to know when testing:** the variant resets to STOCK when the app restarts.

## 12. Footage

### What was rendered

- KAIJU PRO, CHASE camera, in the LAB's AI DRIVER mode, rendered once per variant (A, B, C, D) with
  `ai_driver_capture.gd --physics <V>`.
- Godot Movie Maker, 1080 × 1920, 60 fps.
- Each clip is the closed-loop run under that variant, so the four clips differ. The comparison is the same corners:
  OZ4 → OZ5 → OZ6, cut at the judge stations 300 m and 625 m. The 2×2 split holds a shorter clip's last frame.

### Render check

Each render finishes within 0.02 s of its closed-loop seed-1 run (`data/footage_report_kaiju_pro_abcd.json`), so it
repeats that run.

| variant | render finish | closed loop | cut 300 → 625 m | wall contacts in the run | linked changes (s) |
|---|---|---|---|---|---|
| A STOCK | 29.28 s | 29.30 s | 16.77 s | none | 0.99, 0.87 |
| B SPORT +15 % | 33.07 s | 33.09 s | 18.9 s | **253, 281, 281, 292, 301, 302, 496 m** (labelled in the clip) | 0.94 |
| C EXTREME +30 % | 30.43 s | 30.45 s | 16.95 s | none | 1.06 |
| D ADAPTIVE | 29.93 s | 29.95 s | 17.4 s | none | 0.99, 2.89 |

### Where the files are

- Drive: the 2×2 preview, four per-variant previews and the four charts (story folder `2026-12-19_ISSUE-164_PHYSICS-EXPERIMENT-1`).
- The Movie Maker originals and the CRF 14 masters wait for the central uploader. See the Dev Log package
  `docs/dev/track_intel/content/issue-164/physics-experiment-1/v001/`.

### Not rendered

TOP-DOWN, the figure-eight and the identical-input (open-loop) clips were not rendered, to avoid repeated video
rendering. The open-loop comparison is in Fig. 3 instead.

## 13. Limitations

- **Small closed-loop samples.** With 9 runs per variant (6 for LADA), clean counts of 2, 3 and 4 are within noise.
  STOCK itself is clean in 3/9.
- **Frozen driver.** The closed loop measures the STOCK-trained V3 policy on new physics, not each variant's potential.
- **Open-loop replays.** Identical inputs stop fitting once lock or inertia changes: E and G hit the wall at s ≈ 100 in
  race replays. The physics comparison is the pure-model windows.
- **No KAIJU radius map.** The Academy controller cannot hold KAIJU circles (0/60, as in Phase C).
- **Coarse held-angle envelope.** The target grid is 5°, capped at 55°.
- **No human joystick test** in this sprint.
- **J was defined after A–I were measured**, by the rule in §8, which was written before J ran. **D's gate detection was
  fixed once** before measurement (§2).
- **Footage:** chase only, one closed-loop take per variant.

## 14. Reproduce

```bash
# from game/, Godot 4.7.2, headless 120 Hz
# closed loop (per variant, car, profile)
godot --headless --fixed-fps 120 --audio-driver Dummy --path . --script res://../tools/track_intel/driver/ref_train.gd -- \
  --track REF-01 --cars a86_kaiju --mode theta \
  --theta ../docs/dev/track_intel/driver/runs/REF-01-v3/checkpoints/theta_REF-01_a86_kaiju_PRO.json \
  --seeds 1,2,3 --physics D --out <dir>
# open loop (record under STOCK, replay under each variant)
godot ... --script res://../tools/track_intel/physics/open_loop.gd -- --car a86_kaiju --profile PRO --seed 1 --variants A,B,C,D --out <dir>
# Academy manoeuvres / held-angle envelope
godot ... --script res://../tools/track_intel/physics/manoeuvres.gd -- --car a86_kaiju --variants A,B,C,D --out <dir>
godot ... --script res://../tools/track_intel/driver/vehicle_envelope.gd -- --physics D --cars a86_kaiju --stock-only --out <dir>
# tables and figures
python3 tools/track_intel/physics/analysis/px_analyze.py <closed-loop root> a86_kaiju
python3 tools/track_intel/physics/analysis/px_openloop.py <open-loop root>
```

The analysis scripts read the run directories of this sprint (paths at the top of each script). Their outputs are in
`data/`. Unit test: `game/tests/track_intel/nti_physics_lab_test.gd` (61/61).

---

## OWNER PHYSICS DECISION GATE

Nothing below is started. Please choose one:

| option | physics for V4 training (LAB) | what V4 trains | production |
|---|---|---|---|
| **G1** | A STOCK | the driver only: initiation look-ahead, flick, catch timing | unchanged |
| **G2 (recommended)** | **D ADAPTIVE** | retrain under D, plus the initiation look-ahead target | unchanged until a separate decision |
| G3 | D (main) and J (second arm) | as G2, two arms | unchanged |
| G4 | none yet | more physics research first (for example a load-transfer model, which does not exist today) | unchanged |

Phone QA checklist for the decision, REF LAB 1.9:

1. KAIJU, DRIVE, A → D: the S-bends of the Academy and OZ4 → OZ5. Does D feel faster through the change without a
   wobble on the straight?
2. C: is the extra rotation spectacular or just hard to catch?
3. AI DRIVER on A / C / D: watch OZ4 → OZ6.
