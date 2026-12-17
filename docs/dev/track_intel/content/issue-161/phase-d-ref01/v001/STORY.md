# Teaching the AI to drift Ferropolis — PRO driver, first training (#161 Phase D)

**Date:** 2026-12-17 · **Track:** REF-01 Ferropolis (REF LAB) · **Drive:** `01_STORIES/2026-12-17_ISSUE-161_PHASE-D-REF01-PRO-DRIVER` (https://drive.google.com/drive/folders/1AWOCTXo7ZO24IFNds0imr4Vaky_avB18)

| beat | what happened | evidence |
|---|---|---|
| Before | The old #157 AI driver finished Ferropolis with its PRO profile, but it hit the walls on all three cars. It followed its own line: no Outer Zone closer than 1.1 m, IZ1 missed by 6–15 m. Its SAFE profile was clean but barely slid (about 3°). | `ref01-kaiju-traces-before-after` (top panel) |
| Rules first | Before any practice run, the gates were written down and committed: safety S1–S5 (finish, no contact, no spin, inputs only, repeatable) and PRO style P1–P3 (angle 32–45°, rear bumper ≤ 0.6 m in every Outer Zone, IZ1 wheel ≤ 1.5 m). At most 40 practice runs per car. | `PHASE_D_PREREG.md` |
| Attempt | A new plan aimed at the official briefing: zone lines from each car's footprint, drift left through the hairpin, right through OZ5, left to the finish. Before any practice it already went close to the zones, but touched the wall 12 times (KAIJU). Practice then learned, after each run, where to aim and where to slow down. | `ref01-kaiju-traces-before-after` (middle panel), `ref01-practice-progression` |
| Twist | KITSUNE's first clean run did not repeat when the saved plan was assessed: 4 wall contacts. The cause was in the harness, not the car: the plan was saved rounded to 1 mm, and that was enough to change the run. Fixed; practice continued inside the same 40-run budget. | `PHASE_D_REF01_RESULTS.md` (Disclosures) |
| After | KAIJU (18 runs) and KITSUNE (26 runs) now finish clean: 0 contacts, the same trace in 3 fresh runs, and IZ1 hit within 0.4–0.9 m. LADA used all 40 runs and never got past the left→right switch into OZ5. | `ref01-kaiju-traces-before-after` (bottom panel), video `ref01-kaiju-ai-pro-assessed-topdown` |
| Not yet PRO | The angle is still too small (24–30° mean in the zones, 32° needed). The 0.6 m rule practically cannot be met without contact: at 32–45° the car's rear corner is about 0.75–0.95 m closer to the wall than its bumper centre, so 0.6 m needs about 54–55° (KITSUNE: over the 55° cap) with 0–2 cm to spare. That rule goes back to the owner. | `PHASE_D_REF01_RESULTS.md` (P2 geometry conflict) |

Honest limits: this is the AI driving in the real game scene, but in a cloud container. The video is an offline software render, so it shows the run but says nothing about phone FPS. The driver is not in the app yet. KITSUNE also shaped the controller during development (about 77 earlier runs), so it is not a blind test.
