# Task 04B · Vehicle lighting correction

| Revision | Value |
| --- | --- |
| Branch | `feat/v0167-vehicle-lighting` |
| Reviewed baseline | `d0473c350e44f668c8a8a61a9374fd7a5abdfc1b` |
| Correction source | `255ebe679580eb22ae6f79308852f903eecb43ba` |
| Draft | [PR #117](https://github.com/karllondor/Nitro-Wheelz-/pull/117) |
| Runtime | Godot 4.7.2.stable.official.ed1daf0bf, GL Compatibility |
| Executor | Codex, GPT-6 family. Sol 6.2 / High was requested. The exact deployed variant is unverified. |

## Exported Linux brake test

The failed job reported left/right red excess of 49.5859375/48.8602941 for released, handbrake, both inputs and service brake. A local release export from the exact failed source reproduced those values with the original Xvfb/XTest script. The four PNG files were byte-identical and had SHA-256 `93e237899c9c06a3d97f76b3217c5f963d16dc08a337771070d733b64dcc2e0e`. The measurement sampled one presented frame across four input states. The software renderer recorded intermittent long frames, and the original script sampled after fixed sleeps of 320, 220 and 210 ms. [Failed Linux job](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47529954282/job/145704681189) · [Local reproduced measurements](evidence/v0167-task04b/linux-original-failure.json)

The corrected script uses the OS keyboard and the existing left/right geometry and +8.0 red-excess requirement. It sends each input combination from a verified released image, holds the keys during observation, and allows a bounded time for the rendered response. Each case also checks that both lamps clear on release. Missing input, one dark lamp, a frozen frame and a lamp that never clears all still fail. The runtime captures the final image and the per-state signals, including elapsed time and poll counts. The production input path and lamp lens materials are unchanged.

The corrected observer passed with the original shipped executable under a deliberately stalled X11 presentation. The original timing sequence captured four byte-identical frames during the stall. With real keys held by the corrected observer, the original executable measured 143.51/133.94 for handbrake, 165.12/159.59 for both inputs, and 152.95/140.61 for service brake. The first lit sample took 51 polls and 5.96 s after the minimum hold in that stressed run. The same physics-tick brake checks pass without the display delay. [Original executable with corrected observer](evidence/v0167-task04b/linux-original-corrected-observer.json)

The corrected export passed the full `tools/qa_linux_runtime.py` flow on Xvfb with X11 mouse and keyboard. The first DAY handbrake frame took 39 polls and 4.28 s after the minimum hold on llvmpipe. Subsequent lit samples matched on the first poll. These presentation timings are for this software setup. The test still checks both actual lamp clusters in every displayed state. [Linux before/after captures](evidence/v0167-task04b/shipped-linux-brake-ab.jpg) · [Corrected export measurements](evidence/v0167-task04b/linux-corrected-runtime.json)

| DAY, vehicle lights OFF | Left red excess | Right red excess |
| --- | ---: | ---: |
| Released | 49.59 | 48.86 |
| Handbrake | 143.51 | 133.94 |
| Combined | 165.64 | 160.57 |
| Service brake | 165.37 | 162.28 |

## Matched night comparison

Each headlight uses 25.8 energy, up from 15.2. Angular shaping, distance attenuation, aim and 64.8 m nominal reach are unchanged. The Park A/B holds track, white Lada, pose, camera, NIGHT exposure and LOW render quality constant at 960×540. Each value is the 3×3 mean luma8 gain versus lamps off. The left and right samples are 2 m either side of the vehicle centerline. [Park comparison](evidence/v0167-task04b/park-beam-ab.jpg) · [Raw Park samples](evidence/v0167-task04b/park-beam-samples.txt)

| Measurement | Before 22° | Corrected 22° | Corrected 25° |
| --- | ---: | ---: | ---: |
| 6 m, left / center / right | 21.9 / 7.1 / 21.0 | 31.4 / 10.9 / 30.3 | 34.1 / 23.2 / 33.0 |
| 10 m, left / center / right | 29.5 / 17.6 / 28.8 | 41.9 / 26.1 / 40.8 | 42.2 / 30.6 / 40.9 |
| 20 m, 6 m left / right | 11.7 / 11.7 | 17.6 / 17.8 | 18.6 / 18.7 |
| 40 / 54 / 58 m, centerline | 8.1 / 2.7 / 1.1 | 12.9 / 4.4 / 2.1 | 14.1 / 5.2 / 2.2 |
| Effective centerline reach at +2 luma8 | 54 m | 58 m | 58 m |

The 22° setting gives clearer separation at 6–10 m. The 25° setup gives a little more centerline and shoulder gain. Testandori CHASE captures compare both against the original rig on the same straight and corner. A disposable checkout of Task 01 at `9557ad7a545e3cf1a6fb8c60a3e01a9318a14237` repeated the A/B at fixed phase and NIGHT exposure. Its 10 m left/right gains increased from 26.4/25.5 to 38.1/37.1 with 22°. The existing preset, AUTO and reflection interfaces carry through to the combined lighting. [Testandori with both atmospheres](evidence/v0167-task04b/testandori-atmosphere-ab.jpg) · [Task 01 samples](evidence/v0167-task04b/task01-beam-samples.txt) · [Task 01 coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/110#issuecomment-7441093391)

Rear tail and STOP energies are 2.4 and 7.2. At 3.1 m behind the vehicle origin, tail red gain increased from +9.4 to +14.9 and STOP from +23.4 to +32.2. At 4 m, corresponding gains rose from +2.6/+7.6 to +4.3/+11.2. The 2.65 m downward spot is still shadowless. The raised-deck control measured +31.8 red on the deck and +0.0 on the lower asphalt. All comparisons retain two headlight spots and one rear spot. [Rear spill and deck captures](evidence/v0167-task04b/park-rear-spill-ab.jpg) · [Raw rear samples](evidence/v0167-task04b/rear-spill-samples.txt)

## Frame-time comparison

Linux Debian 13, AMD EPYC 7763, Mesa 25.0.7 llvmpipe, Park NIGHT CHASE, white Lada with STOP, LOW at 960×540. The capture script alternated original and corrected energy values with the same lights active in both. Each of six windows used 45 warm-up frames and 120 measured frames. Values are medians of the three windows for each condition. [Renderer measurements](evidence/v0167-task04b/frame-time-samples.txt)

| Configuration | p50 | p95 | FPS at p50 | Process RSS | Draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Before | 48.14 ms | 57.83 ms | 20.8 | 562.8 MiB | 115 |
| Corrected | 50.64 ms | 60.33 ms | 19.7 | 562.8 MiB | 115 |

This software run measured +2.50 ms at both p50 and p95. Godot tracked 102.9 MiB in both conditions. After all samples, shutdown logged the existing music resource warning documented in the Task 04 benchmark. Hardware GPU and phone frame time still need device qualification. [Task 04 performance context](v0167-task04-vehicle-lighting.md#performance)

## Integration

The live reverse adapter still applies to the pinned product and Task 02's current branch. The focused test exercised forward braking, powered reverse, reverse coasting, forward intent and passive rollback through the patched race. Task 02's stage already passes `Take.REVERSE` and `Take.LAMPS` to `set_replay_state`. Task 09 should source those existing fields from `race.lamps.get_replay_state()` after physics. The Task 02 recorder currently sets `Take.REVERSE` from signed velocity, which can light the white lenses on passive rollback. A disposable replay checkout at `47cbedfd667b357d068e95c75e6a492340d97e63` with the live reverse adapter and that recorder change passed backward and forward seeks, simultaneous brake and reverse, reverse coasting and passive rollback. Race, drivetrain and replay wiring belong to their existing task owners. [Reverse adapter](v0167-task04-reverse-integration.patch) · [Task 02 coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/114#issuecomment-7441094356)

The only product code changed is `game/scripts/lighting/car_lamps.gd`. The remaining changes are the shared exported-runtime observer, its negative controls, the lighting regression and capture drivers, and task evidence. The artwork registry, assets, audio, LAN payload and project settings pass the protected-base comparison.

## Verification and reproduction

| Check | Result |
| --- | --- |
| Python foundation and protected art | PASS · 9 foundation tests and trusted-base comparison. |
| Exported-runtime guard tests | PASS · 32 OCR and input/observation tests, including four brake observation controls. |
| Pinned native export and unchanged-input scenario | PASS · Godot Linux release executable with the production X11 runtime driver. |
| Integrated reverse and replay contract | PASS · Focused lamp and production lighting tests, live reverse adapter, and Task 02 recorder and stage test in separate checkouts. |
| Android and remote Linux build jobs | [Exact-head PR checks](https://github.com/karllondor/Nitro-Wheelz-/pull/117/checks) |
| Android handset and hardware GPU performance | NOT RUN · This workspace used Linux software GL. |

Run `python3 tools/test_qa_runtime_ocr.py` and the Linux export steps from `.github/workflows/desktop-export.yml`. With an isolated profile, set `[developer] shadow_quality=6` in `nitro_dev.cfg` and use the capture script on a GL display. Replace `probe` with `receivers`, `rear`, or `perf` for the other comparisons.

```sh
godot --path game --audio-driver Dummy --disable-vsync --resolution 960x540 \
  --script res://tests/capture_vehicle_lighting_task04.gd -- /absolute/output probe correction
```

## Follow-up · Two rear light pools

Each rear cluster now has its own shadowless spotlight at the model's lens position. The 29° cones point down and slightly outward, with a 2.65 m range. Position and STOP energy per light are 3.2 and 12.0. At 3.1 m behind the white Lada, the previous STOP light added 32.2 red-channel units in the center. The new pair adds 46.9 on the left and 45.8 on the right, with 0.0 between the samples. Both lights switch together on the existing STOP state. [Matched before/after](evidence/v0167-task04b/rear-stop-split.jpg) · [Red-channel measurements](evidence/v0167-task04b/rear-stop-split-samples.txt)

The raised-deck control measured +42.9/+41.0 at the two upper asphalt samples and +0.0 at all three lower samples. Godot's production lighting test, per-car lamp test with both GLB and procedural cars, and the disposable-checkout reverse integration probe passed. Run the capture command above with `rear correction` to reproduce the pixel checks.

In the matched 960×540 llvmpipe benchmark with STOP held, p50 and p95 were 50.05/56.66 ms for the central spill and 51.48/61.44 ms for the pair. Both conditions reported 115 draw calls and 102.9 MiB of tracked allocations. [Frame-time samples](evidence/v0167-task04b/rear-stop-split-performance.txt)

## Follow-up · Owner's overhead night reference

The wider illuminated corridor comes from near-neutral white light, a 6.5° downward aim and a slower distance falloff. The two existing 64.8 m spots use energy 55 each. At a 22° radius, both lobes remain distinct near the car and overlap farther along the road. The 25° alternative fills in more of the space between them. Night exposure and the asphalt shader are unchanged. The four vehicle spots still use zero shadow maps. [Testandori overhead comparison](evidence/v0167-task04b/reference-top-ab.jpg) · [Rear three-quarter comparison](evidence/v0167-task04b/reference-side-ab.jpg)

The paired red spill uses two 33° cones with 4.8 position energy and 16.0 STOP energy per lens. At 3.1 m behind the white Lada on Testandori, the left and right STOP samples rose from +40.1/+42.6 to +48.1/+51.3 red-channel units. The center stayed at +0.0. At 4 m, the two samples rose from +3.2/+3.3 to +12.8/+13.2. The Park raised-deck test measured +50.3/+48.8 on the deck and +0.0 at all three lower asphalt samples. [Testandori samples](evidence/v0167-task04b/reference-testandori-samples.txt) · [Park STOP and deck samples](evidence/v0167-task04b/reference-park-rear-samples.txt)

These Park values are 3×3 mean luma8 gains over lights off, sampled at the same NIGHT exposure, LOW profile and 1280×720. Distances are measured from the vehicle origin. Left and right at 6 m are measured 2 m either side of the centerline. [Park samples](evidence/v0167-task04b/reference-park-beam-samples.txt)

| Measurement | Prior 22° | New 22° | New 25° |
| --- | ---: | ---: | ---: |
| 6 m, left / center / right | 31.6 / 9.5 / 30.5 | 61.7 / 37.8 / 59.5 | 66.5 / 58.2 / 64.0 |
| 40 m, center | 12.7 | 39.4 | 43.0 |
| Last sampled centerline point at +2 luma8 | 58 m | 62 m | 62 m |

The white Lada rendered all four presets and three gameplay cameras. The candidate passed the five-model lamp state test, production lighting and race smoke tests, the protected-art comparison and the X11 raised-deck control. The existing Task 09 reverse adapter passed in a disposable checkout. Task 02's recorder and stage passed forward and backward seeks with the candidate lamp rig and the resolved drivetrain-state adapter. The fixed-phase run with the existing Task 01 draft at `9557ad7a545e3cf1a6fb8c60a3e01a9318a14237` measured +51.8 luma8 at 30 m on the centerline, up from +13.5. [Task 01 samples](evidence/v0167-task04b/reference-task01-samples.txt) · [Task 09 reverse adapter](v0167-task04-reverse-integration.patch) · [Pull request checks](https://github.com/karllondor/Nitro-Wheelz-/pull/117/checks)

Use the capture command above at 1280×720 with `reference` for the Testandori comparison and `probe correction` for the Park measurements. Use `perf reference` at 960×540 to compare the published headlight and rear pair against the candidate with both rear lamps active in each condition.

## Follow-up · Visible red pavement from overhead

The previous two rear spots painted small patches under the bumper. Their red contribution was measurable but hard to see in the wide overhead frame. At NIGHT the cones have a 43° angular radius and aim down at 34° with 8° outward toe, so two bright areas start under the left and right lamps and their softer edges meet farther behind. Night position lamps use energy 22 per cone and STOP uses 48. Each light retains its 2.65 m range and shadowless setup. [Matched position and STOP comparison](evidence/v0167-task04b/rear-night-footprint-ab.jpg)

At the same Testandori camera, NIGHT exposure and LOW render quality, the number of asphalt pixels with a red gain more than 12 levels above the stronger green or blue gain rose from 275 to 1,945 with position lamps and from 688 to 2,198 with STOP. The comparison uses the same 110×60 region behind the bumper and subtracts its lamps-off frame. At 3.1 m the new STOP red bias measured +71.8/+2.2/+76.6 on the left, center and right. At 4 m the two edges meet, giving the center +33.2 with position lamps and +51.3 with STOP. [Testandori and Park samples](evidence/v0167-task04b/rear-night-footprint-samples.txt)

The `reference` capture now checks the overhead position and STOP footprints with real brake input. The Park stacked-road control measured +91.0 and +88.0 at the upper left and right samples and zero at all three lower samples. The five-model lamp test, production lighting and protected-art checks passed locally. [Exact-head build checks](https://github.com/karllondor/Nitro-Wheelz-/pull/117/checks)

The first export with this profile applied in full daylight failed the Linux lens acceptance. The handbrake and combined-brakes screenshots show lit lenses, but the widened and brighter red pavement extended the detected car bounds, shifting the sample boxes below both lenses. Bright presets now retain the previously shipped short spill. The rear pair interpolates toward the night profile using the reflection level already supplied by the race, LAN and replay. The exported-runtime observer and its thresholds are unchanged. [Original Linux samples and their detected boxes](evidence/v0167-task04b/rear-day-observer-boxes.jpg)

At NIGHT CHASE, the rear-only comparison at 960×540 LOW measured p50/p95 of 45.68/52.87 ms before and 46.65/57.95 ms afterward on Debian 13 with Mesa llvmpipe. Each value is the median of three 120-frame windows following 45 warm-up frames. Both profiles had 115 draw calls and 103.0 MiB of tracked allocations. [Frame-time samples](evidence/v0167-task04b/rear-night-footprint-performance.txt)

## Follow-up · Brighter position lamps and soft STOP halos

At NIGHT, the position lamps now use the previous STOP lens brightness and pavement spill. Braking increases lens emission and raises the spill energy from 48 to 86 per lamp. Each STOP lens gets a soft, depth-tested red halo on its own camera-facing quad. The rear-view angle fades the effect, and the existing low-light blend keeps the daylight lens calibration. [Previous STOP, new position lamps and new STOP at matched exposure](evidence/v0167-task04b/rear-stop-halo-comparison.jpg)

On Testandori at 3.1 m behind the vehicle, the left/right pavement red bias was +71.8/+76.6 for the previous STOP and the new position lamps. New STOP measured +92.7/+99.0. The raised Park deck received red light from both lamps, and all three lower asphalt samples measured zero. The focused five-model test checks that each night STOP halo responds to state changes and that position lamps, standalone reverse and daylight omit it. [Capture measurements](evidence/v0167-task04b/rear-stop-halo-samples.txt)
