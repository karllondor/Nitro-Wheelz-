# REF LAB 1.6 — the track loads completely before the first drive (#164)

**Date:** 2026-12-17 · **Build:** REF LAB 1.6, versionCode 7 · **Drive:** `01_STORIES/2026-12-17_ISSUE-164_REF-LAB-1-6` (https://drive.google.com/drive/folders/1r3rqnpadQ_AHuwIZ9QjGB7ehzCGI5jcO)

| beat | what happened | evidence |
|---|---|---|
| Before | Owner on 1.5: "looks OK, it stutters a bit at the start". The track should finish loading before the first drive can start. | owner message, 2026-12-16 |
| Measure | A start-up probe (xvfb, software renderer, fresh shader cache) timed every frame from load. In 1.5 the overlay, HUD and recorder were built, and the materials were compiled, only after the screen closed. The AUTO quality governor also stepped down during the first seconds of driving. First frame after drivable: 233 ms (Ferropolis), 247 ms (Warsaw). Worst Warsaw frame while driving: 1628 ms. | `ref_lab_1_6/startup_before_1_5.json`, `startup_auto_quality_order_1_5.txt` |
| After | The LOADING TRACK screen stays up across the scene change. Under it, the session builds everything, draws every material once (whole-track overview, skid strip, both cameras) and takes the AUTO decisions. Then the pedals come back. First frames 28–43 ms on both tracks, worst Warsaw frame 137 ms. The cost is a longer load on the software renderer. | `ref-lab-1-6-first-frames` (chart), `startup_after_1_6.json` |

Not shown: no phone video and no phone load time. Only the owner's phone can show whether the start is smooth now (NOT RUN). The chart comes from a software renderer in a cloud container, not a phone.
