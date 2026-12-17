# #161 Phase D · PRO driver on REF-01 Ferropolis — results (2026-12-17)

These results are judged against the gates pre-registered in `PHASE_D_PREREG.md` (@ `0bd2c858`). The gates were
not changed after the results. All runs were made in the real `nti_ref_race` scene from the normal start. The
driver pressed only the InputMap actions, and the REF LAB reference judge (unchanged) scored every run.

## Verdicts

| car (stock) | practice runs used | frozen at | assessment (3 fresh loads) | verdict |
|---|---|---|---|---|
| A86 KITSUNE | 26 / 40 | run 26 (first clean run after the harness fix, see "Disclosures") | 3 identical runs, 0 contacts | **CLEAN, NOT PRO** |
| A86 KAIJU (production, before #149) | 18 / 40 | run 18 (first clean run) | 3 identical runs, 0 contacts | **CLEAN, NOT PRO** |
| LADA red | 40 / 40 | budget used up: best run 26 (reached 375 m) | 3 identical runs, 5 race / 7 judge contacts | **FAIL** |

**No car is ACCEPTED PRO, so PRO is on HOLD.** There are two root causes:
- **P2 conflicts with S2 and P1.** P2 asks for a rear bumper 0.6 m or closer from the wall, with no contact and a
  drift angle of 55° or less. The cars' own footprint makes that almost impossible (see "P2 geometry conflict").
  This is a defect in the pre-registration. The owner decides about it; the gate stays as written.
- **P1: the angle is too low.** The mean angle in the Outer Zones is 23.5° (KITSUNE) and 29.7° (KAIJU); the gate is
  32–45°.
- LADA also misses the safety gates (see "LADA").

SAFE and CONTENT are not derived, because there is no validated PRO yet. The held-out tracks (REF-04 Mondello,
REF-05 Warsaw) had no runs and no tuning.

## The driver

The driver is the #157 Pro Driver, used unchanged: its session, input path, isolation, safety layer and MPC
controller (`game/scripts/labs/pro_driver`, the ba68540 code). It tracks a new plan for the reference track:
- `nti_ref_pro_session.gd` extends `pro_session.gd`. It swaps in the plan below and sets two profile numbers for
  every car: `clearance_m` 0.35 and `line_pull` 0.05. These two values were chosen while developing on KITSUNE and
  were used unchanged for LADA and KAIJU.
- `nti_ref_pro_plan.gd` extends `pro_planner.gd`. It replaces the #157 target line and drift reference with the
  briefing:
  - The target line is the official reference line, moved by the plan's learned offset per 0.75 m station. It
    starts from the **zone line** (`nti_ref_plan.gd`):
    - In each Outer Zone, the rear bumper sits as close to the edge as a 0.20 m body clearance allows.
    - At IZ1, the briefing's wheel is aimed 0.9 m inside the target.
  - The drift direction follows the briefing: left through IZ1–OZ4, right through OZ5, left through OZ6–OZ8. The
    transitions are at the first curvature change between the zones. Every Outer Zone window has a drift reference
    of at least the profile's base angle.
- Practice (`tools/track_intel/driver/ref_train.gd --mode practice --controller mpc`) learns two things per
  station after each run:
  - the lateral offset, from the measured target errors (zone gap, IZ wheel, 0.20 m body clearance);
  - the speed scale, which is 6 % slower over the 40 m before a failure.

The official zones, targets, judge and track never change.

An earlier controller was built on the Phase C Academy drift-hold controller (`nti_pro_controller.gd`,
`nti_ref_driver.gd`). It never got through the hairpin (OZ2–OZ4) and was replaced by the #157 MPC path. Its files
stay in the tree for the record; nothing loads them.

## Assessed runs (all gates per run; the 3 runs of each car are identical)

### A86 KITSUNE — CLEAN, NOT PRO (plan `plans/plan_REF-01_a86_kitsune_stock.json`)

| gate | result | value |
|---|---|---|
| S1 | PASS | finished, all 8 zones entered |
| S2 | PASS | race walls 0, judge contacts 0, min body clearance 0.10 m (s 222) |
| S3 | PASS | no spin, no stop, no reverse |
| S4 | PASS | input-only scan, `nti_driver_test` |
| S5 | PASS | trace hash `f88ba2eb86bf` ×3 (= practice run 26) |
| P1 | FAIL | OZ mean 23.5°, max 37.2° |
| P2 | FAIL | rear-bumper gap / quality: OZ2 1.11/0.22, OZ3 1.12/0.29, OZ4 2.53/0.01, OZ5 8.84/0.00, OZ6 1.35/0.12, OZ7 1.85/0.17, OZ8 4.46/0.00 |
| P3 | PASS | IZ1 wheel 0.90 m / quality 0.84 |

Other numbers: 31.5 s, mean speed 75 km/h, Reference Score proxy 31.9 (research only).

### A86 KAIJU (production) — CLEAN, NOT PRO (plan `plans/plan_REF-01_a86_kaiju_stock.json`)

| gate | result | value |
|---|---|---|
| S1 | PASS | finished, all 8 zones entered |
| S2 | PASS | race walls 0, judge contacts 0, min body clearance 0.27 m (s 368) |
| S3 | PASS | no spin, no stop, no reverse |
| S4 | PASS | input-only scan, `nti_driver_test` |
| S5 | PASS | trace hash `7914f7cb6a1b` ×3 (= practice run 18) |
| P1 | FAIL | OZ mean 29.7°, max 40.9° |
| P2 | FAIL | OZ2 1.38/0.19, OZ3 1.15/0.26, OZ4 1.30/0.61, OZ5 1.24/0.13, OZ6 1.49/0.04, OZ7 1.75/0.13, OZ8 3.72/0.00 |
| P3 | PASS | IZ1 wheel 0.37 m / quality 1.00 |

Other numbers: 30.8 s, mean speed 78 km/h, Reference Score proxy 35.9 (research only).

### LADA red — FAIL (plan `plans/plan_REF-01_red_stock.json`, the best of 40, not clean)

| gate | result | value |
|---|---|---|
| S1 | PASS | finished, all 8 zones entered |
| S2 | FAIL | race walls 5, judge contacts 7, min clearance 0.00 m |
| S3 | FAIL | reverse after a wall hit |
| S5 | PASS | trace hash `44020ba9dc99` ×3 |
| P1 | FAIL | OZ mean 17.5°, max 83.7° |
| P2 | FAIL | OZ2 1.14/0.20, OZ3 11.58/0.00, OZ4 14.32/0.00, OZ5 1.40/0.08, OZ6 0.97/0.28, OZ7 1.85/0.20, OZ8 21.07/0.00 |
| P3 | PASS | IZ1 wheel 0.97 m / quality 0.81 |

**Root cause (from the per-tick telemetry of assessment run 1):** the switch from the left hairpin (OZ2–OZ4) to
the right-hander (OZ5):
- At s 373–375, in a right slide at 40°, the car's path turns tighter than the road. Its velocity ends up almost
  across the road: d goes from −0.1 to +9.6 m while s moves 2 m. It hits the inside (right) wall at 35 km/h.
- In 40 practice runs, LADA never got past 375 m. The runs ended in three clusters: about 215–226 m (OZ2 entry),
  about 327–341 m (hairpin exit) and 369–375 m (OZ5 entry).
- The practice learns only the line and the speed. That was not enough here; the controller's transition needs
  work for this car.

## Old driver (#157, unchanged) on the same scene and judge — one run each

| car | profile | result | S gates | OZ mean / max angle | IZ1 wheel | ref score |
|---|---|---|---|---|---|---|
| KITSUNE | PRO | finish, 1 race / 1 judge contact, reverse | FAIL | 17.8° / 41.1° | 15.2 m | 10.8 |
| KITSUNE | SAFE | finish, 0 / 0 | clean (one run) | 3.4° / 10.7° | 7.3 m | 11.4 |
| LADA | PRO | finish, 0 / 1 | FAIL | 19.8° / 37.0° | 15.5 m | 18.2 |
| LADA | SAFE | finish, 0 / 0 | clean (one run) | 3.2° / 10.7° | 6.4 m | 9.7 |
| KAIJU | PRO | finish, 3 / 2, reverse | FAIL | 15.1° / 88.3° | 12.6 m | 13.3 |
| KAIJU | SAFE | finish, 0 / 0 | clean (one run) | 3.4° / 11.8° | 7.1 m | 11.4 |

The old driver follows its own line, not the briefing:
- Its closest Outer Zone gaps are 1.1–1.7 m: LADA PRO at OZ2, and KAIJU PRO at OZ2 and OZ3.
- KITSUNE PRO never gets closer than 7.2 m.
- The SAFE runs stay 15–21 m away.
- It misses IZ1 by 6–15 m.

The new driver:
- **KITSUNE and KAIJU:** finishes with no contact, at a higher angle and score, passing IZ1 within 0.4–0.9 m;
- **LADA:** does not finish cleanly. The old SAFE driver does (at about 3°).

## P2 geometry conflict (pre-registration defect)

P2 measures the **rear-bumper centre**. The car's corner is what touches the wall. At drift angle β, the outer rear
corner is `half_width · cos β` closer to the wall than the bumper centre. The judge counts contact at a body
clearance of 0.03 m or less, which is a corner at most 0.02 m past the edge, because the barrier sits 0.10 m outside
the edge and the skin is 0.05 m. So the smallest rear-bumper gap without contact is `half_width · cos β − 0.02`.

| car (half width m) | β 32° | β 38° | β 45° | β 55° | β needed for 0.6 m with no contact |
|---|---|---|---|---|---|
| KITSUNE (1.0945) | 0.91 m | 0.84 m | 0.75 m | 0.61 m | **55.5°** (over the P1 cap of 55°) |
| LADA (1.0503) | 0.87 m | 0.81 m | 0.72 m | 0.58 m | 53.8° |
| KAIJU (1.0710) | 0.89 m | 0.82 m | 0.74 m | 0.59 m | 54.6° |

What this means:
- **KITSUNE:** P2 (≤ 0.6 m) together with S2 (no contact) and P1 (max 55°) is impossible.
- **LADA and KAIJU:** it is possible only above about 54°, at the very top of the P1 window, with 0–0.02 m to spare.
- With the practice's 0.20 m body-clearance margin, the smallest gap is about 0.95–1.0 m at 38–40°.
- The measured runs agree:
  - every clean run had OZ gaps of 0.97 m or more;
  - the one assessed run with a 0.87 m gap (KITSUNE assessment #1, OZ3) had 4 race / 6 judge contacts.

The gate is not lowered. The owner can choose one of these:
- **(a)** Keep P2 as written. PRO stays on HOLD for every car, and work continues on P1 (angle) and LADA only.
- **(b)** Amend P2 to measure the closest body point. For example: "the outer rear corner reaches ≤ 0.6 m from the
  edge", or "rear bumper ≤ half_width · cos β + 0.6 m". The judge stays unchanged.
- **(c)** Change the reference judge's Outer Zone measure to the closest body point. This also changes how owner
  runs are scored, so it is the owner's call.

## Disclosures

- **Development runs.** Before the final controller, KITSUNE on Ferropolis was used for about 77 practice runs with
  the Academy-based controller (12 + 20 + 20 + 25), plus diagnostic runs that were not counted one by one. These
  runs shaped the controller, so KITSUNE is not a blind test. LADA and KAIJU had only exploratory runs before the
  pre-registration (listed there) and their own 40-run practice.
- **KITSUNE assessment #1 = FAIL, then more practice.**
  - The first MPC practice series (runs 1–20) had a clean run 19. After it, the harness ran one more run (run 20,
    DNF at 220 m), because it did not yet stop at the first clean run.
  - The plan saved for run 19 was assessed with 3 fresh loads: FIN, 4 race / 6 judge contacts, a reverse, max angle
    50.7°, trace `6c0dbc737a5f` ×3. Verdict **FAIL**.
  - Root cause: a harness defect. Practice drove the plan with full float offsets, but saved it as JSON rounded to
    1 mm. The 1 mm differences changed the closed-loop run. Evidence: practice run 21, started from the saved file,
    hit the wall at 301 m, where assessment #1 first touched (302 m).
  - The harness was fixed: every practice run now drives the plan's JSON form, so the frozen file is exactly the
    plan that was driven (`nti_driver_test` checks the round trip). The first clean run now ends practice.
  - Practice continued from the saved plan as runs 21–26, inside the same 40-run budget. Run 26 was clean, and
    assessment #2 gave **CLEAN, NOT PRO**.
  - Both assessments are reported. The owner decides which one counts.
- **Common to all cars:** the speed-scale floor (0.55), the learning gains and the two profile numbers were set
  during KITSUNE development.

## Found on the way (not fixed, outside this step)

**The #157 isolation flag opens the LAB result panel.**
- The #157 session sets `race.results_open = true` when it engages, so that no record, star or result is written.
  The REF LAB session (`nti_ref_session.gd`) reads that flag as "results are open".
- At the start of every AI run it therefore shows its REFERENCE RESULT panel, frozen at NOT_STARTED / 0.0, for the
  whole run.
- It is visual only: the judge, the score and the trace are not affected.
- It must be fixed before an AI DRIVER view goes into the hub. The video capture closes the panel the way its own
  HIDE THIS PANEL button does.

## Evidence and reproduction

- Frozen plans: `docs/dev/track_intel/driver/plans/`. Run results (practice, assessment, old driver, as JSON):
  `docs/dev/track_intel/driver/runs/REF-01/`.
- Test `game/tests/track_intel/nti_driver_test.gd`: 15/0 PASS. It covers:
  - the S4 input-only scan, including a self-test of the scanner;
  - the #157 base's isolation writes;
  - the plan JSON round trip;
  - a real-scene drive with pressed actions;
  - repeatability across two fresh loads.
- Godot 4.7.2.stable.official, headless, `--fixed-fps 120`, Dummy audio, a fresh user-data directory per process.
- Video: the assessed KAIJU run, rendered with Movie Maker by `tools/track_intel/driver/ref_driver_capture.gd`
  (1080×1920, 60 fps). The render prints the trace hash `7914f7cb6a1b`, the same as the assessment. It is filed in
  the Dev Log package `docs/dev/track_intel/content/issue-161/phase-d-ref01/v001/`.

```
cd game
godot --headless --fixed-fps 120 --audio-driver Dummy --path . --script <abs>/tools/track_intel/driver/ref_train.gd -- \
  --mode practice --controller mpc --track REF-01 --cars a86_kaiju --runs 40 --out <dir>
godot ... -- --mode assess --controller mpc --track REF-01 --cars a86_kaiju --plan <dir>/plan_REF-01_a86_kaiju_stock.json --out <dir2>
godot ... -- --mode old --track REF-01 --cars a86_kitsune,red,a86_kaiju --profiles PRO,SAFE --strategy mpc --out <dir3>
# KITSUNE continuation: --start-plan <first series plan> --first 21
```

### Files in `runs/REF-01/`

The `.log` files are the console lines of each run. The `.json` files are the harness results: every gate input,
the zones and the trace hash.

| file | what |
|---|---|
| `kitsune_practice_01-20.*` | first MPC practice series (run 19 clean, run 20 extra) |
| `kitsune_plan_assessment_1.json` / `kitsune_assessment_1.json` | the plan saved for run 19 and its FAIL assessment |
| `kitsune_practice_21-26.*` / `kitsune_assessment_2.json` | the continued practice and the CLEAN, NOT PRO assessment |
| `kaiju_practice.*` / `kaiju_assessment.json` | KAIJU practice (18 runs) and assessment |
| `lada_practice.*` / `lada_assessment.json` | LADA practice (40 runs) and assessment |
| `kaiju_baseline_no_practice.json` | the new driver on the zone line before any practice (KAIJU), shown in the trace figure |
| `old_driver_pro_safe.json` | the #157 driver, PRO and SAFE, 3 cars |
