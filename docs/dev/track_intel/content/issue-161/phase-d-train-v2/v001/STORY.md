# Teaching the AI to drift, part 2: from one clean lap to a driver you can watch (#161 Phase D, training v2)

**Date:** 2026-12-17 · **Track:** REF-01 Ferropolis (REF LAB) · **Drive:** private story folder `01_STORIES/2026-12-17_ISSUE-161_PHASE-D-TRAINING-V2` (id in `manifest.json`)

| beat | what happened | evidence |
|---|---|---|
| Before | The first training round ended with KITSUNE and KAIJU clean but not PRO, and LADA failing. The driver had learned one number per 0.75 m of Ferropolis. That works only on that track. | `PHASE_D_REF01_RESULTS.md` |
| New rules | The owner: measure the rear corner against the real wall, add SAFE / PRO / CONTENT profiles, all with zero collisions, and 200 runs per car. No memorised Ferropolis replay. Mondello and Warsaw stay unseen. Everything was written down before the first run (amendment 1). | `PHASE_D_PREREG_AMENDMENT_1.md` |
| The driver learns principles | Instead of a per-metre table, each car and profile learns 15 general numbers. They cover drift angle, wall gap, margins, speed scales, how early and how long a direction change takes, how far ahead it looks, and how it uses the car's own drift capability. A seeded evolution strategy tries one change per run and keeps it only if it is not worse. | `ref01-training-progress` |
| Dead ends | A table of "go slower here" by road shape made the cars slower, not cleaner. A learned sideways bias read slide noise as a real offset and pushed the line into the walls. Both are off now, and both are reported. | `ref01-training-progress` (series 1a, 1b) |
| The turn | Letting the controller look a bit further ahead (1.3–1.4 s instead of 1.2 s) gave the first collision-free laps. KAIJU's came at run 62, KITSUNE's at run 80. From there KAIJU PRO climbed to 0 contacts at 31° and 81 km/h. | `ref01-training-progress` |
| LADA's mystery | LADA never even started its drift in OZ5. The planner assumed every car gains speed in a slide. Measured on the real drive model, LADA gains almost nothing at 35°. The plan asked for 76 km/h, LADA managed 57, and the controller waits for 88 % of the plan before it drifts. Planning LADA's speed and angle from its own capability gave LADA its first collision-free laps (SAFE, best: 0 contacts at 63 km/h). | `ref01-lada-oz5-before-after`, video `ref01-lada-ai-driver-safe-chase` |
| So close | Two KITSUNE SAFE laps passed every SAFE gate. In the acceptance repeat with a slightly different start and steering noise, the rear gap left the 1–2 m band in one zone (0.88 m on seed 2, 2.17 m on seed 3). Not accepted. The rules stay as written. | `PHASE_D_TRAINING_V2_RESULTS.md` |
| Other tracks | The Ferropolis numbers were driven unchanged on Vallelunga and Jarama. The driver finished all 36 laps but touched walls in 34. The two clean ones were both KITSUNE SAFE: Vallelunga seed 1 and Jarama seed 2. Learning on more tracks needs its own pre-registered stage. | `PHASE_D_TRAINING_V2_RESULTS.md` (transfer) |
| Keep the clean one | The owner asked to keep the best *valid* checkpoint. For KAIJU CONTENT the search had kept a lap with one wall touch over the only clean CONTENT lap, because the clean lap barely drifted (24.5°). The clean lap is now the checkpoint; re-driven from its file, it repeated bit for bit. | `PHASE_D_TRAINING_V2_RESULTS.md` (checkpoint selection) |
| Watch it | REF LAB 1.7 has an AI DRIVER mode: pick the car, SAFE / PRO / CONTENT, the camera and live telemetry. The result panel no longer sits at 0 for the whole run. Started from the LAB hub like the owner would, KAIJU PRO finished with the same 38.3 PRO score as its training run, and LADA SAFE with the same 24.2 as its run 140: clean, 22–26° through the Outer Zones at its own 52–61 km/h. | videos `ref01-kaiju-ai-driver-pro-chase`, `ref01-lada-ai-driver-safe-chase`; stills `…-oz5`, `…-result` |

Honest limits:
- **No profile is accepted yet.** The rear-gap band breaks under small start differences. PRO is about 1–2° short
  of its 32° angle. CONTENT has one clean lap, and it barely drifts (24.5°).
- **The videos are cloud renders.** They were rendered offline in the LAB app's own scenes, so they show the runs
  but say nothing about phone FPS.
- **The app build.** REF LAB 1.7 (versionCode 8) is built and signed by CI; the owner's phone check is still to come.
