# Is the car or the driver the limit? A physics lab for the drifting AI (#164 REF LAB 1.9, PHYSICS EXPERIMENT 1.0)

**Date:** 2026-12-18 / 19.

**Car / track:** KAIJU (plus KITSUNE and LADA) on REF-01 Ferropolis in the REF LAB, and the Academy manoeuvres.

**Drive:** private story folder `01_STORIES/2026-12-19_ISSUE-164_PHYSICS-EXPERIMENT-1`. The id is in `manifest.json`.

| beat | what happened | evidence |
|---|---|---|
| The question | After V3 every change of direction hit the car's yaw-rate ceiling. The first slide still started late. Was the car, the driver or both holding it back? | `PHASE_D_STYLE_V3_RESULTS.md` |
| A lab, not a new car | REF LAB 1.9 got a PHYSICS LAB page. Production physics stay untouched; each option changes one existing number of the drive model, shown on screen from → to. The options: B +15 % and C +30 % on the yaw ceiling everywhere; D +30 % only while the car swings from one drift into the other; E–I steering lock, entry kick, inertia, damping, countersteer assist, regrip, power in a slide, engine braking. There is no teleport, no heading writes and no hidden grip. | `nti_lab_physics.gd`; PHYSICS LAB test 61/61 |
| Same inputs, different physics | The trained driver's exact inputs were recorded once and replayed under every option. Only the ceiling options made the swing faster (−15 to −20 %). Every other option stayed within a few per cent, because the ceiling clamps the rotation first. D got C's speed with a third of C's over-rotation. | transition telemetry chart; swing-time chart |
| The wall has a slope | Full lock from a straight: the peak rotation equals the ceiling at every speed, 66 °/s at 40 km/h down to 26 °/s at 140 km/h. Without the ceiling the car would do about 80 °/s. | step-steer chart |
| The driver didn't take the gift | The frozen V3 driver ran every option on the track (3 profiles × 3 starts). With B or C it over-rotated, then straightened for twice as long. With D it drove like on STOCK: D's boost opened in 14 of 16 changes, but KAIJU's changes did not get shorter. On KITSUNE and LADA they did (−12 % and −22 %). | results tables, every run listed |
| The late first slide | That one is not physics. The trained driver starts the slide at the zone entry: its look-ahead stayed at zero. More rotation even let it wait longer. | results §7 |
| Who is easier to drive | In the Academy (S-bends, recovery): B and C miss the line by about 50 m and overshoot the recovery by 26–31°. D, J and STOCK stay at 16–18 m and 4°. | controllability chart |
| In the app | REF LAB 1.9 (versionCode 10), built and signed by CI. A–D, ADVANCED E–J, RESET TO STOCK and a technical panel, for DRIVE, AI DRIVER and the Academy. | CI run 50427106534 |
| Footage | KAIJU PRO on A / B / C / D, chase camera, the same corners (OZ4 → OZ6) in a 2×2 split. These are four real AI runs, so they differ; B's run hits the wall and its label says so. | 2×2 preview; individual cuts |

Honest limits:
- **Nothing is decided.** The report stops at the owner's physics decision gate. The recommendation is D, plus
  retraining the driver for it.
- **Small samples.** With nine runs per option, STOCK itself is clean in only three, so the clean-run counts are noisy.
- **Cloud renders.** The videos show the runs, not the phone feel. Only the owner's phone test of 1.9 can say whether D
  feels better.
