# #161 Phase D · driver training v2 (owner decision "PHASE D CONTINUE") — results (2026-12-17)

All gates, the fitness and the budget come from `PHASE_D_PREREG_AMENDMENT_1.md`. Amendments 1a–1e were each
written before the runs they govern, and no gate was changed after a result.

How every run was made:
- In the real `nti_ref_race` scene, from the normal start.
- The driver pressed only the InputMap actions.
- The unchanged REF LAB judge scored it, and the R gate used the option-B rear-clearance metric. Production
  physics, scoring, the judge and historical recordings are unchanged.
- Stock setup.
- Every run counts against 200 per car.
- REF-04 Mondello and REF-05 Warsaw had no run of any kind. The trainer now refuses them outright.

## Verdicts

| car | PRO (32–45°, rear 0.3–0.6 m) | SAFE (20–30°, rear 1–2 m) | CONTENT (40–55°, rear 0.1–0.3 m) |
|---|---|---|---|
| KAIJU (production, before #149) | **CLEAN, NOT PRO** — 8 collision-free runs; best misses A1 by 1° and R | **CLEAN, NOT SAFE** — 14 collision-free; best misses R only | **CLEAN, NOT CONTENT** — 1 collision-free run (174) at only 24.5°; misses A1 and R. Kept as the checkpoint (see *Checkpoint selection*) |
| KITSUNE | **CLEAN, NOT PRO** — 3 collision-free; run 84 passes A1 (32.7°) and misses R | **CLEAN, NOT SAFE** — 33 collision-free. Two runs passed **every** SAFE gate on seed 1; both failed acceptance on R at seeds 2/3 | **FAIL** — best run has 1 wall contact |
| LADA | **FAIL** — best run has 5 wall contacts | **CLEAN, NOT SAFE** — 18 collision-free (all after amendment 1d); best (run 140) misses R and Z | **FAIL** — best run has 3 wall contacts |

**No profile is ACCEPTED**, so every profile is HOLD with the root causes below. The first collision-free run was
treated as a baseline, not as the finish line (owner point 2). After it, training continued through every
authorised stage:
- PRO, then SAFE, then CONTENT on Ferropolis, 180 runs per car;
- the acceptance checks;
- the zero-shot transfer.

## Measurable progress

![training progress](figures/fig_train_progress.png)

Before the 1c series no car had a single collision-free run (47 / 37 / 23 runs for KAIJU / KITSUNE / LADA).

- **KAIJU**
  - First collision-free run: run 62.
  - PRO best fitness went from −70 (before 1c) to +92.5.
  - The PRO checkpoint has 0 contacts, a mean OZ angle of 31.0°, a mean of 81 km/h, angle-rate RMS 14 °/s and
    continuity 0.76.
- **KITSUNE**
  - First collision-free run: run 80.
  - PRO fitness went from −55 to +61.6; SAFE reached +105.4.
- **LADA**
  - First collision-free run: run 116, right after the vehicle-specific speed planning (1d), in SAFE.
  - SAFE best fitness: +75.1.

What moved each car:
1. **`horizon_s` (amendment 1c), how far ahead the controller simulates.** No run was collision-free before it.
   - KAIJU's first collision-free run used 1.32 s (the default is 1.2 s).
   - The checkpoints settled at 1.27–1.40 s for PRO and 2.4 s for KITSUNE SAFE.
   - Seeing one Outer Zone ahead is a general driving principle, not a track fact.
2. **The (1+1)-ES on the 14–15 general numbers**, with equal fitness accepted as a neutral move. 1/5-rule step
   control.
3. **For LADA, vehicle-specific speed planning (amendment 1d).** The car's own identified in-drift acceleration,
   and the largest angle it holds without losing speed. See "LADA OZ5" below.

Not every change helped:
- **The skill table (1a)** made the cars slower but not cleaner. Spins rose.
- **The lateral-bias learning (1b)** diverged: slide noise read as a systematic offset.
- Both are switched off in the final series. The code stays and is reported.

## Runs, checkpoints and acceptance

### Runs per car and series

| car | series | runs | PRO | SAFE | CONTENT | collision-free | all gates (seed 1) |
|---|---|---|---|---|---|---|---|
| KAIJU | 1 ES | 23 | 23 | 0 | 0 | 0 | 0 |
| KAIJU | 1a SKILL | 7 | 7 | 0 | 0 | 0 | 0 |
| KAIJU | diag | 4 | 3 | 1 | 0 | 0 | 0 |
| KAIJU | 1b SKILL+bias | 13 | 13 | 0 | 0 | 0 | 0 |
| KAIJU | 1c ES+horizon | 133 | 53 | 40 | 40 | 23 | 0 |
| KITSUNE | 1 ES | 17 | 17 | 0 | 0 | 0 | 0 |
| KITSUNE | 1a SKILL | 7 | 7 | 0 | 0 | 0 | 0 |
| KITSUNE | 1b SKILL+bias | 12 | 12 | 0 | 0 | 0 | 0 |
| KITSUNE | diag | 1 | 0 | 1 | 0 | 0 | 0 |
| KITSUNE | 1c ES+horizon | 143 | 63 | 40 | 40 | 36 | 2 |
| LADA | 1 ES | 11 | 11 | 0 | 0 | 0 | 0 |
| LADA | 1a SKILL | 4 | 4 | 0 | 0 | 0 | 0 |
| LADA | 1b SKILL+bias | 7 | 7 | 0 | 0 | 0 | 0 |
| LADA | diag | 1 | 0 | 1 | 0 | 0 | 0 |
| LADA | 1c ES+horizon | 31 | 31 | 0 | 0 | 0 | 0 |
| LADA | 1d speed only | 5 | 5 | 0 | 0 | 0 | 0 |
| LADA | 1d speed+angle | 121 | 41 | 40 | 40 | 18 | 0 |

### Final checkpoint per car and profile (best collision-free run, else highest fitness; Ferropolis seed 1)

| car | profile | run | series | fitness | contacts wall/judge | OZ mean / max angle | rear gap per OZ (m) | continuity | angle rate RMS (°/s) | km/h mean · OZ in/out | score | gates missed |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| KAIJU | PRO | 97 | 1c ES+horizon | 92.5 | 0/0 | 31.0 / 41.6 | 1.21 1.08 0.43 0.68 1.60 0.33 0.80 | 0.76 | 14 | 81 · 80/79 | 38.3 | A1,R |
| KAIJU | SAFE | 108 | 1c ES+horizon | 97.7 | 0/0 | 25.0 / 37.0 | 1.72 0.73 1.35 0.73 0.71 1.00 1.32 | 0.67 | 14 | 79 · 83/81 | 29.8 | R |
| KAIJU | CONTENT | 174 | 1c ES+horizon | -78.8 | 0/0 | 24.5 / 45.7 | 0.37 1.22 0.21 2.03 4.50 9.09 10.82 | 0.55 | 14 | 73 · 75/69 | 29.9 | A1,R |
| KITSUNE | PRO | 96 | 1c ES+horizon | 61.6 | 0/0 | 29.9 / 40.8 | 1.36 0.17 0.09 0.73 0.36 0.37 6.52 | 0.71 | 15 | 80 · 81/81 | 41.3 | A1,R |
| KITSUNE | SAFE | 121 | 1c ES+horizon | 105.4 | 0/0 | 22.5 / 29.8 | 1.32 1.07 1.13 1.76 0.96 1.11 1.36 | 0.70 | 12 | 75 · 74/69 | 33.9 | R |
| KITSUNE | CONTENT | 160 | 1c ES+horizon | -53.0 | 1/0 | 28.9 / 43.3 | 0.95 0.07 0.83 0.17 0.23 0.22 8.27 | 0.67 | 35 | 76 · 77/70 | 35.7 | A1,R,S2 |
| LADA | PRO | 28 | 1c ES+horizon | -78.6 | 5/4 | 15.8 / 55.7 | 0.16 0.86 1.16 0.27 0.31 2.76 8.82 | 0.31 | 100 | 50 · 54/54 | 24.1 | A1,A2,R,S2,S3 |
| LADA | SAFE | 140 | 1d speed+angle | 75.1 | 0/0 | 21.5 / 27.6 | 1.21 - 3.59 2.31 2.79 1.89 1.85 | 0.69 | 11 | 63 · 62/62 | 24.2 | R,Z |
| LADA | CONTENT | 142 | 1d speed+angle | -76.0 | 3/4 | 19.3 / 37.3 | 0.14 2.58 - 0.00 6.97 - - | 0.46 | 78 | 53 · 56/56 | 27.9 | A1,R,S2,S3 |

### All-gates runs and acceptance checks

- KITSUNE SAFE run 128 (seed 1, fitness 102.9, decision: rejected (regression))
- KITSUNE SAFE run 134 (seed 1, fitness 104.5, decision: rejected (regression))
  - acceptance run 181 = θ of KITSUNE SAFE run 134, seed 2: FAIL (missed: R; rear 1.37 1.18 1.79 1.76 1.47 0.88 1.38)
  - acceptance run 182 = θ of KITSUNE SAFE run 134, seed 3: FAIL (missed: R; rear 1.36 1.22 1.02 1.09 2.17 1.15 1.58)
  - acceptance run 183 = θ of KITSUNE SAFE run 134, seed 1: PASS (missed: none; rear 1.16 1.11 1.11 1.41 1.66 1.11 1.44)
  - acceptance run 184 = θ of KITSUNE SAFE run 128, seed 2: FAIL (missed: R; rear 1.20 2.02 1.74 2.51 2.22 0.95 1.59)
  - acceptance run 185 = θ of KITSUNE SAFE run 128, seed 3: FAIL (missed: R; rear 1.26 1.86 0.82 0.86 3.17 1.09 1.27)
  - acceptance run 186 = θ of KITSUNE SAFE run 128, seed 1: PASS (missed: none; rear 1.04 1.66 1.32 1.83 1.53 1.23 1.55)

Notes:
- Series `1d speed only` (5 runs) and `1d speed+angle` are LADA's amendment 1d. `diag` = diagnostic runs (counted).
- "collision-free" = finished, every zone entered, 0 wall and 0 judge contacts, no spin (S1–S3).
- The LADA PRO checkpoint (run 28) was saved mid-run as "CANDIDATE"; its final verdict by the trainer's own rule is
  FAIL (θ and hash unchanged, `verdict_note` in the file).


## Checkpoint selection

Owner point 2: *"Preserve the best valid checkpoint."* The final checkpoint of each car and profile is therefore the
**best collision-free run** (S1–S3) when one exists, and the highest-fitness run otherwise. The table above lists it.

- Eight of nine profiles are unchanged by this rule: the search's own checkpoint was already collision-free, or
  the profile had no collision-free run.
- **KAIJU CONTENT is the exception.** The search kept run 176 (fitness −53.0, 1 wall contact) and rejected run 174
  (fitness −78.8, 0 contacts) as a "regression". The pre-registered fitness allows that: an invalid run tops out
  near −50, but a valid run far outside the angle and rear bands can score lower. Run 174 is now the checkpoint
  ("CLEAN, NOT CONTENT").
  - It was re-driven from the new checkpoint file as run 194 (seed 1): same trace hash e3765f6d, 0/0 contacts.
    Run number 193 was not used.
  - Run 176's file is kept in `runs/REF-01-v2/checkpoints/` as `…_CONTENT__run176_fitness_checkpoint.json`.
  - The zero-shot transfer below drove run 176's θ; it was recorded before this selection.
- No gate, fitness term or recorded run was changed; only the choice among recorded runs.

## Why no profile is accepted (root causes)

1. **R (the rear-gap band) is the common miss**, in all three profiles.
   - **The trouble is the spread from one Outer Zone to the next, not the average.** KAIJU PRO's rear gaps run
     from 0.33 to 1.60 m across the seven Outer Zones, and the PRO band is 0.3–0.6 m. Every OZ has to sit inside
     a 0.3 m band.
   - **Seed noise alone breaks it.** KITSUNE SAFE run 134 passed every gate on seed 1, and seed 1 repeated
     bit-identically (acceptance runs 181–183). Seeds 2 and 3 differ only by a 0.05–0.35 s start delay and
     steering noise 0.018, yet one Outer Zone left the 1–2 m band in each: 0.88 m (seed 2) and 2.17 m (seed 3).
     Run 128 failed the same way, by more (runs 184–186): 0.82–0.95 m and 2.02–3.17 m.
   - **A lead to check (not pre-registered).** The #157 controller tracks a line and an angle, not the rear
     corner's distance to the wall. A feedback term on the measured rear gap would be the next controller step.
2. **A1 for PRO (mean OZ angle ≥ 32°).**
   - KAIJU holds 31.0° and KITSUNE 29.9° in their best PRO runs.
   - KITSUNE run 84 held 32.7° but its rear gaps missed R, and its fitness was lower than run 96.
   - The fitness trades a little angle for wall margin, which is what it was written to do.
3. **CONTENT (40–55°, rear 0.1–0.3 m).** KITSUNE has no collision-free run (its best has 1 contact). KAIJU has
   one, run 174, at 24.5°: clean only because it barely drifted.
   A 0.1–0.3 m target leaves no room for the seed noise above.
   The best-fitness CONTENT runs also held only a 32.6° (KAIJU, run 176) and 28.9° (KITSUNE) mean OZ angle while
   θ asked for 46–47°: at the angles this profile targets, the cars did not stay on the line.
4. **LADA PRO.** See below. LADA cannot carry speed at PRO angles on this track: it was identified on the model,
   not guessed.

## LADA OZ5 (owner point 4)

The full diagnosis is in `PHASE_D_PREREG_AMENDMENT_1.md` (amendment 1d) and in the vehicle report addendum.

![LADA OZ5 before and after](figures/fig_lada_oz5.png)

- **Before.**
  - The #157 planner assumed 0.6 × the straight-line drive inside every drift station.
  - LADA really gains 0.8–2.5 m/s² at 25° and nothing at 35°.
  - Its plan asked for 76 km/h in OZ5 and LADA reached 57 km/h.
  - The controller only starts a drift above 0.88 × the planned speed, so LADA never started one.
  - It drove on grip along a line placed for a drift, ran wide and hit the outside wall at s ≈ 381.
- **Speed only (runs 55–59).** LADA started drifting but could not hold 53°. It lost speed, rotated tighter than
  the road and crossed it wall to wall (9–21 contacts per run).
- **Speed and angle cap (runs 60–180).**
  - The plan caps the angle at what LADA holds without losing speed: about 35° at 50 km/h, 29° at 70 km/h.
  - The planned speed then follows LADA's own capability. LADA is not forced onto KAIJU's speed profile.
  - PRO did not become collision-free. Its best was −79.2, against −78.6 before. At PRO angles LADA still runs
    wide in OZ4/OZ5 and through the R→L transition.
  - SAFE produced LADA's first collision-free runs (18 of them). The best has 0 contacts at a 21.5°
    mean OZ angle and 63 km/h, and misses R and Z.
- **Earlier transitions and throttle management.** Three θ numbers shape every direction change:
  `trans_lead_m` (switch earlier than the geometry), `trans_len_m` (half-length of the angle crossover) and
  `trans_speed` (speed factor through the change). The swing therefore starts `lead + half-length` before the
  geometric switch. The untrained value is 8 m at full speed.

  | checkpoint | swing starts before the switch | speed through the change |
  |---|---|---|
  | LADA SAFE | 20.0 m (lead 0 + 20.0) | × 0.86 (throttle lift) |
  | KITSUNE SAFE | 22.5 m (lead 2.45 + 20.0) | × 1.05 |
  | KAIJU SAFE | 8.3 m (lead 3.9 + 4.4) | × 0.80 |
  | LADA PRO | 5.2 m | × 0.91 |
  | KITSUNE PRO / KAIJU PRO | 5.3 m / 3.7 m | × 1.03 / × 0.81 |

  LADA's collision-free SAFE driver begins unwinding 20 m early and lifts to 0.86 of the planned speed. Its own
  speed plan (1d) differs from KAIJU's: LADA SAFE drove a 63 km/h mean, KAIJU SAFE 79 km/h.

## Zero-shot transfer: REF-03 Vallelunga, REF-02 Jarama

The Ferropolis checkpoints were driven unchanged on the two authorised training tracks. Each plan is computed fresh
from that track's geometry and briefing, with no tuning there.

Contacts per run as wall / judge (a judge contact is a clearance ≤ 0.03 m). Bold = collision-free.

| car | profile | REF-03 Vallelunga seed 1 · 2 | REF-02 Jarama seed 1 · 2 | mean OZ angle (°) | mean km/h |
|---|---|---|---|---|---|
| KAIJU | PRO | 3/2 · 2/1 | 3/3 · 6/4 | 19–23 | 75–83 |
| KAIJU | SAFE | 4/4 · 2/1 | 1/1 · 3/1 | 17–23 | 83–87 |
| KAIJU | CONTENT | 7/7 · 6/4 | 3/3 · 2/3 | 20–24 | 66–83 |
| KITSUNE | PRO | 3/3 · 5/3 | 2/3 · 6/8 | 21–24 | 73–74 |
| KITSUNE | SAFE | **0/0** · 1/0 | 1/1 · **0/0** | 15–18 | 78–82 |
| KITSUNE | CONTENT | 3/5 · 4/3 | 4/4 · 6/7 | 16–24 | 64–76 |
| LADA | PRO | 9/10 · 10/10 | 9/9 · 8/11 | 12–14 | 45–52 |
| LADA | SAFE | 0/1 · 0/1 | 1/0 · 0/1 | 15–16 | 65–67 |
| LADA | CONTENT | 9/9 · 11/10 | 4/5 · 3/4 | 15–23 | 48–51 |

- **36 transfer runs, 12 per car, all finished and reached every zone.** The plan is built from each track's own
  geometry, so the driver found its way round tracks it had never seen.
- **The Ferropolis θ does not yet transfer safely.** 34 of 36 runs touched a wall or came within 0.03 m of one.
- **Two collision-free runs, both KITSUNE SAFE:** Vallelunga seed 1 (run 191) and Jarama seed 2 (run 194). Their
  other seeds had 1 contact each.
- **LADA SAFE came close.** No wall hit in three of its four runs, but each of those had one judge contact
  (clearance ≤ 0.03 m). It is not collision-free.
- **A reading, not a tested cause.** KITSUNE SAFE keeps the widest wall margin of all checkpoints
  (`clearance_m` 1.18 m; the others 0.08–0.60 m). Margins tuned to Ferropolis corners leave little room for
  different corner shapes. The angles also dropped (12–24° mean in the Outer Zones, against 16–33° for the same checkpoints at Ferropolis).
- **Holdouts.** REF-04 and REF-05 stay unseen.

## Generalisation safeguards

- **What is learned.** θ is 15 general numbers per car and profile: angle, wall gaps, margins, speed scales,
  transition lead / length / speed, controller weights, horizon and the in-drift identification blend.
  - There are no stations, no track names and no per-corner values.
  - The skill table is empty in every final checkpoint.
  - `nti_ai_driver_test` checks this.
- **How the plan is built.** Each plan comes from the track's geometry, the official briefing and the car's
  identified capability.
- **Holdouts.** REF-04 and REF-05: no runs, no tuning, no evaluation. `ref_train.gd` refuses them, and the LAB's
  AI DRIVER page locks them.

## REF LAB 1.7 (owner point 7)

- **AI DRIVER mode.** Pick track (REF-01 Ferropolis ★ trained; REF-02, REF-03, REF-06, REF-07; the holdouts are
  locked), car (KITSUNE / LADA / KAIJU), profile (SAFE / PRO / CONTENT), camera and an optional telemetry panel.
  - The panel shows the angle against the target, the speed, the rear-to-wall distance and the gap aim, and a
    TAKE OVER button.
  - The driver uses the trained checkpoint from `game/scripts/track_intel/driver/checkpoints/` and presses only the InputMap
    actions.
  - The recorder is off: an AI run is never stored as the owner's run. The result panel labels it
    "AI DRIVER RUN · not the player's run, not recorded".
- **Persistent zero-score overlay — fixed.** The REFERENCE RESULT panel no longer opens at the start, frozen at
  0, while a driver is attached. It opens at the finish.
- **Seen in the app.** Two offline renders started from the LAB hub's AI DRIVER page, exactly as the owner would:
  KAIJU PRO finished with PRO score 38.3 and LADA SAFE with 24.2, the same scores as their training runs (97 and
  140). Both were clean, and in both the result panel appeared only at the finish, labelled as the AI's run.
- **Build.** REF LAB 1.7, versionCode 8, CI run 50059983740 (game tree 84db487f): every test step and the signer /
  identity check PASS. The owner's phone check is pending.
- **Tests.** `nti_ai_driver_test` 30/30 PASS (including the nine bundled checkpoints) and `nti_driver_test` 16/16 PASS. The S4 input-only scan is clean;
  writes to the identification's offline model copies are listed separately.

## Vehicle configuration (owner point 3)

See `vehicle/VEHICLE_CONFIG_REPORT.md`. In short:
- Neither steering lock (WiseFab adds lock but no held angle) nor grip limits the angles at Ferropolis speeds.
- KAIJU AFTER #149 sheds speed in a slide. It is reported only, never merged.
- In-drift acceleration is the limit that matters for LADA (addendum).

## Remaining limitations

- **No accepted profile.** R (rear-gap band per Outer Zone) fails under seed noise. A1 for PRO is about 1–2°
  short. CONTENT has one collision-free run (KAIJU 174), at only 24.5°.
- **LADA PRO and LADA CONTENT** are not collision-free.
- **Transfer.** It is not safe zero-shot. Amendment 1 (section D) allows only the zero-shot check in this
  iteration. Training with REF-02 and REF-03 would need its own pre-registered stage and budget; the runs left
  here (KAIJU 7, KITSUNE 2, LADA 8) are too few. The holdouts wait for the validation stage after that.
- **The fitness ranks by score as well as by gates.** Two all-gates KITSUNE SAFE runs were not checkpoints;
  amendment 1e now sends every all-gates run to acceptance.
- **The fitness can rank a contact above a clean run.** A collision-free run far outside the angle / rear bands can
  score below a run with one contact (KAIJU CONTENT 174 vs 176). Proposal for the next iteration, to be written as
  an amendment before any run: every collision-free run ranks above every run with a contact.
- **Budget.** Every car stayed within its 200 runs: KAIJU 193 (180 Ferropolis + 12 transfer + 1 checkpoint
  verification), KITSUNE 198 (180 + 6 acceptance + 12 transfer), LADA 192 (180 + 12 transfer).

## Files

- **Histories.** Every run, with θ, gates, metrics, decision and trace hash: `runs/REF-01-v2/history_*.jsonl`.
- **Checkpoints.** The final ones (selection above) are in `runs/REF-01-v2/checkpoints/` and in the LAB at
  `game/scripts/track_intel/driver/checkpoints/`.
- **Tools.**
  - `tools/track_intel/driver/ref_train.gd`: the train, theta, accept and transfer modes.
  - `tools/track_intel/driver/accel_check.gd`
  - `tools/track_intel/driver/vehicle_envelope.gd`
  - `tools/track_intel/driver/ai_driver_capture.gd`
