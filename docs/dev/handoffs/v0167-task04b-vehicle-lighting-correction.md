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
