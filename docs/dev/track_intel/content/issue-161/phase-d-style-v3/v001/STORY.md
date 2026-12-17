# Teaching the AI to drift, part 3: drive between the corners like you mean it (#161 Phase D, driving style V3)

**Date:** 2026-12-17 · **Track:** REF-01 Ferropolis (REF LAB) · **Drive:** private story folder `01_STORIES/2026-12-17_ISSUE-161_PHASE-D-DRIVING-STYLE-V3` (id in `manifest.json`)

| beat | what happened | evidence |
|---|---|---|
| Before | The owner watched the trained driver on the phone. The sustained corners were good and the rear came close to the wall. Between the corners it drove like a careful road car: a late first slide, slow changes of direction, the car straightening and lifting before it set up the next corner. | owner phone QA "DRIVING STYLE FEEDBACK"; `PHASE_D_TRAINING_V2_RESULTS.md` |
| Measure it first | New measures from the per-tick telemetry: how long a change of direction takes, its peak and mean yaw, time below 10°, entry and exit speed, throttle share, RPM drop (from the engine model), where the first slide starts, and how much of the lap is a slide. Handbrake pulls and steering reversals are counted too, so wiggling the wheel or yanking the handbrake cannot score. | `nti_style_metrics.gd`; amendment 2 |
| The wall in the physics | Every change of direction, already in v2, reached the car's production yaw-rate ceiling. The car cannot rotate faster without changing the physics, which is not allowed. What can change is when the swing starts, and how much speed and revs a change costs. | amendment 2, section G |
| Rules before runs | SAFE, PRO and CONTENT got their own style targets: smooth and predictable; committed and quick; explosive. 16 new general numbers were added (swing timing and throttle, slide hold, initiation throttle, flick), with no per-corner data. 200 runs per car. All of it was committed before the first counted run. | `PHASE_D_PREREG_AMENDMENT_2.md` |
| 600 runs | Every A86 checkpoint ended collision-free on the training seed. Five of six take their changes of direction faster: KAIJU PRO 1.26 → 0.93 s, KITSUNE SAFE 1.92 → 1.25 s. They lose fewer revs and brake less. | `ref01-style-v3-before-after-chart` |
| Same corners, side by side | The KAIJU before / after runs were cut at the same two track positions (300 m and 575 m: OZ4 → OZ5 → OZ6). KAIJU SAFE now takes that stretch 1.7 s faster. It goes through the first change at 75 km/h instead of 50, at 19° of slide where it used to be almost straight. | videos `ref01-kaiju-{safe,pro,content}-before-after-*`; panels |
| What did not move | The car still straightens for half a second before OZ5 and OZ6, and the first slide still starts after the zone. CONTENT still holds about 24°, not 40–55°. No profile met all its style targets, so none is accepted. | `PHASE_D_STYLE_V3_RESULTS.md` |
| A trade the rules made | KITSUNE CONTENT became collision-free only by slowing down and using the handbrake 21 times a lap. The rules rank zero collisions first, so it is the checkpoint, flagged as not the driving the owner asked for. | `PHASE_D_STYLE_V3_RESULTS.md` (anti-cheat) |
| Off the training seed | Re-driven on seeds 2 and 3, KITSUNE SAFE and LADA SAFE stayed clean. KAIJU did not: its gains came from one seed. | seed table |
| In the app | REF LAB 1.8 (versionCode 9) carries the V3 checkpoints in the AI DRIVER mode, built and signed by CI. | CI run 50145092420 |

Honest limits:
- **No profile is accepted.** The straightening before OZ5 and OZ6 is still there. Removing it at PRO / CONTENT speed
  touched a wall in 7 of the 8 runs that tried.
- **The KAIJU gains are seed-specific.** All three KAIJU V3 checkpoints have contacts on seeds 2 or 3. v2's KAIJU SAFE
  was clean on all three.
- **The videos are cloud renders.** They show the runs, not phone FPS or feel. The owner's phone check of 1.8 decides
  whether it now looks like a drift competitor.
