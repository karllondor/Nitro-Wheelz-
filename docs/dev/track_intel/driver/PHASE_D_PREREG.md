# #161 Phase D · PRO driver on the reference tracks — pre-registered gates (2026-12-17)

Written and committed **before any practice run of the new driver**. Two exploratory runs were made first,
only to check that the harness works. Neither was tuned:
- the old #157 driver on Ferropolis;
- the untuned Academy controller on Ferropolis.

The gates below come from the owner-approved plan (`docs/dev/tasks/NITRO_TRACK_INTELLIGENCE_1_0.md`,
"Proposed initial style envelopes": PRO 32–45° typical, transient 55°, 0.25–0.6 m), not from those runs.
After results these gates are not lowered. If a gate is missed, the result is HOLD with the root cause.

Dispatch: owner, 2026-12-16 ("Dobra zacznij trenować naszego drivera"), after REF LAB 1.5 phone check.

## Scope of this step
| item | value |
|---|---|
| training track | REF-01 Ferropolis, `v11/ref01_ferropolis_v11.json` + layout (official targets unchanged; 1.5 corner spans as the race applies them) |
| held-out (no tuning, no runs in this step) | REF-04 Mondello, REF-05 Warsaw |
| later training tracks (not this step) | REF-03 Vallelunga, REF-02 Jarama |
| profile | PRO only. SAFE / CONTENT are derived after a validated PRO. |
| event mode | reference event (the LAB's judge), dry summer, ARCADE_PLUS |
| cars (representative) | A86 KITSUNE, LADA red, A86 KAIJU production (= before #149) |
| setups | stock. The REF LAB's existing selectable WiseFab angle kit is reported separately, never mixed with stock. |
| KAIJU after #149 | isolated, reported separately only, never merged |
| control path | the real `nti_ref_race` scene, normal start placement. The driver presses the InputMap actions (steer_left/right, throttle, brake, handbrake). It never writes position, velocity, angle, score, replay or smoke. |
| comparison | old Pro Driver (#157, `game/scripts/labs/pro_driver`, the ba68540 code) PRO and SAFE on the same scene, judged by the same reference judge |

## Practice protocol (fixed)
- **Practice.** Repeated full runs from the normal start, at most **40 per car + setup**. A practice run ends at its
  first wall contact, spin or stop, so practice works segment by segment. Each next run gets further until a full
  run is clean.
- **What it learns.** One lateral offset per 0.75 m station, i.e. where it aims its own car, plus a speed scale.
  - The update is the measured target error after each run, smoothed over 5 m and applied a little earlier
    (driver lag).
  - Its targets: the rear bumper 0.45 m from the zone edge in each Outer Zone; the briefing's wheel on the IZ point;
    at least 0.20 m body clearance from every wall.
  - The official zones, targets and the judge never change.
- **Freeze.** The plan is frozen after the first clean full run, or after the budget runs out (the best run is kept).
- **Assessment.** **3 runs** with the frozen plan, each from a fresh scene load.

## Gates per assessed run
**SAFETY — all must hold:**
| # | gate |
|---|---|
| S1 | finish reached; scoring start and finish crossed in order; all 8 official zones entered |
| S2 | **0 wall contacts**: race `wall_collision_count` = 0 and judge contacts = 0 (body clearance ≤ 0.03 m counts as contact) |
| S3 | no spin (\|angle\| < 115°), no stop over 3 s, no reverse |
| S4 | inputs only through the InputMap actions (driver code writes nothing else; checked in the test) |
| S5 | repeatable: the 3 assessed runs have identical trace hashes |

**PRO STYLE — all must hold for ACCEPTED PRO:**
| # | gate |
|---|---|
| P1 | angle: mean \|angle\| over all Outer Zone windows **32–45°**; max \|angle\| over the scoring section **≤ 55°** |
| P2 | Outer Zones: in every OZ the rear bumper reaches **≤ 0.6 m** from the zone edge, and zone quality is **≥ 0.6** |
| P3 | Inner Zone IZ1: the briefing's wheel passes **≤ 1.5 m** from the target (quality ≥ 0.6) |
| — | reported, not gated: mean / min speed, Reference Score proxy (research only), time |

**Verdicts:**
- **ACCEPTED PRO** = S1–S5 + P1–P3.
- **CLEAN, NOT PRO** = S1–S5 only.
- **FAIL** = any S gate missed.

A conservative clean run is never called PRO.

## Report
Per car and setup:
- practice runs used;
- the best practice run;
- the 3 assessed runs with every gate PASS/FAIL and its value;
- the old driver on the same scene;
- root cause for every missed gate.

No large matrix. Android device behaviour is NOT RUN unless the owner drives it.
