# Driver Academy gets its own space, and the driver starts driving it (#160, REF LAB 1.4)

**Date:** 2026-12-15 · **Build:** REF LAB 1.4, versionCode 5, LAB code `fa55a9fb` · **Drive:** `01_STORIES/2026-12-15_ISSUE-160_ACADEMY-PHASE-C-STEP2` (https://drive.google.com/drive/folders/1olyFMfDeiCu8RIN6RUw3x0XUmZq7Qiqr)

| beat | what happened | evidence |
|---|---|---|
| Before | The owner approved the five exercise types but rejected the placement: hairpin, arc and clip were three overlapping orange turns in one corner. | `academy-layout-v1-vs-v2` (left) |
| Attempt | A beam search over the whole pad (10° rotations, 2 m steps, both hands) with 10 m to every Park feature and every other exercise, 6 m to the edge line. Arc R28 at track width did not fit anywhere, even placed first. | `academy-layout-v2` |
| After | Five exercises, each in its own space; the fast sweeper R56 now fits in the free middle of the pad. Donuts, eights, route and access lanes untouched. | `academy-layout-v1-vs-v2` (right) |
| After | In the app: DRIVER ACADEMY in the hub opens the real Drift Park with only the chosen exercise drawn — corridor, start, finish, and on the clip exercise a red/white virtual wall with no collision. Crossing a line marks the run INVALID. | `ingame-academy-*` |
| Attempt | The drift driver (real steer/gas/brake/handbrake only) was mapped on 4 cars × 6 setups: 1440 circles, 0 spins. It holds 10–20° on most cars; KAIJU after #149 is the most controllable, KITSUNE barely slides. | `drift-maps-phase-c` |
| After | The same driver drove every exercise for every car, setup and profile: 348 of 360 runs valid, 0 spins. On the virtual wall it learned the line in a median of 3 practice runs: 58 of 72 ended 0.25–1.0 m from the wall with no contact; 9 still touched it. | `academy-drive-kaiju-after-pro` |

Not shown: no video of the driver in the rendered game (the drives run in the drive model, same physics, no rendering) and no owner phone run.
