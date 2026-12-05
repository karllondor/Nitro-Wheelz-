# Task 04 · Vehicle Lighting 2.0

The Compatibility rig uses two 64.8 m headlights with a 22° angular radius and one short downward red rear spot. STOP raises both lens and pavement output in the same update. A distinct white rear lens state is ready for the drivetrain adapter below. [Issue #46 dispatch](https://github.com/karllondor/Nitro-Wheelz-/issues/46#issuecomment-7438820658) · [Task 04 claim](https://github.com/karllondor/Nitro-Wheelz-/issues/46#issuecomment-7439017751)

| Revision | Value |
| --- | --- |
| Feature branch | `feat/v0167-vehicle-lighting` |
| Starting commit | `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0` |
| Lighting and test implementation | `53ffacb7b85730d74280cb7228c6a794adbee13d` |
| Draft PR target | `integration/v0167-cinematic-environment-qa` |
| Runtime | Godot 4.7.2.stable.official.ed1daf0bf, GL Compatibility |
| Executor | Codex, GPT-6 family. Sol 6.2 / High was the dispatch selection. The precise runtime variant is unverified. |

Both #106 and #107 heads are ancestors of the pinned base. The base includes QA v0.1.66. The production diff is confined to `game/scripts/lighting/car_lamps.gd`. The remaining files are two focused test/capture scripts and their UIDs, two calibration assertions in the existing production lighting test, the reverse integration patch, and this handoff with captures and samples. Historical draft #88 touches the shadow-fit assertions elsewhere in that test file. [PR #88](https://github.com/karllondor/Nitro-Wheelz-/pull/88)

## Optics and measured reach

Each front spot keeps 15.2 energy and 0.72 distance attenuation. The 22° cone uses 4° down, 10° outward toe and 2.6 angular attenuation so each pool develops a near-field peak before the pools blend farther down the pavement. The 25° alternative brightened the center more and narrowed the visible dip. The tail/STOP spot has 2.65 m range, a 40° radius and 49° down. Tail energy is 1.35 and STOP energy is 4.5. White reverse uses lens emission only. There are at most three active vehicle spots per car and they cast no shadows. `set_rear_spill_enabled(false)` disables the rear ground contribution independently of state and lenses.

The A/B used the same pearl-white Lada, Park pavement and NIGHT exposure on Linux, fixed LOW quality, at 960×540. Distances are forward of the vehicle origin and changes are averages of a 3×3 pixel region relative to lamps OFF, in 8-bit luminance units. Centerline effective reach is the final sampled distance at +2 or more, a reproducible comparison threshold. At lateral offsets of ±2 m the 22° setup met that threshold at 56 m. [Park beam captures](evidence/v0167-task04/park-beam-comparison.jpg)

| Sample | Stock 18.5° / 54 m | Selected 22° / 64.8 m | Alternate 25° / 64.8 m |
| --- | ---: | ---: | ---: |
| 6 m forward, left / center / right | +2.5 / +39.1 / +2.5 | +21.9 / +7.1 / +21.0 | +24.0 / +15.8 / +23.0 |
| 15 m forward, 6 m left / right | +0.0 / +0.0 | +9.7 / +9.8 | +11.1 / +11.2 |
| 50 / 54 / 56 m forward, center | +3.7 / +0.4 / +0.0 | +4.7 / +2.7 / +1.9 | +5.5 / +3.3 / +2.1 |
| Centerline effective reach | 50 m | 54 m | 56 m |

The Testandori straight into the corner uses the production asphalt, kerbs, sponsor barriers and roadside scenery. The wider beam reveals more of the approach and verge. The stock center is brighter in the mid-field, which is the visible trade-off for the wider shoulder coverage and separated pools. [Testandori captures](evidence/v0167-task04/testandori-receivers.jpg)

At 3.1 m behind the vehicle origin, average red-channel gain was +9.4 for tail and +23.4 for STOP. At 4 m it was +2.6 and +7.6. The staged 2.4 m deck registered +23.1 on the upper STOP sample and +0.0 on the lower asphalt sample. The scope of that result is the measured deck and pose. Task 06 owns validation of tighter layered geometry and different grades. [Rear lamp states](evidence/v0167-task04/park-rear-states.jpg) · [Raised deck comparison](evidence/v0167-task04/park-raised-deck.jpg)

All five catalog variants have source-local front, rear and reverse mount references. The FLAME fallback lens aligns to the existing fascia curvature, which was checked against mesh intersections. Future models can supply mirrored lens centers in metres before race visual scale, with `-Z` forward. A textured GLB can use the existing atlas emission mask for front and red rear lenses. Brake and reverse keep independent emitters. [Model lens captures](evidence/v0167-task04/production-lens-fit.jpg)

## Reverse and replay integration

Production race calls still use the three-argument form of `set_local`. The fourth argument accepts **resolved drivetrain reverse** and defaults to false. The [Task 09 integration patch](v0167-task04-reverse-integration.patch) adds `NitroDriveModel.reverse_lamps_on()` and passes it to the rig after the active physics update. Reverse comes from the arcade drivetrain's negative motor torque path. The signal stays on while that selection coasts backward and clears at a stop, on forward intent, or at reset. Passive rollback and forward braking leave the white lamps off. The patch is supplied for application by the owners of the two production paths. The draft's ordinary race entry points will show reverse lamps after that patch is integrated.

The replay recorder samples `lamps.get_replay_state()` after physics. It returns `{"lamp_bits": int, "reverse": bool}`. The playback rig calls `lamps.set_replay_state(lamp_bits, reverse)` on each sampled change and after seek. Older replay data can omit the reverse argument. The returned boolean reports a change of the position/headlight bit so the caller can refresh the road-lighting context. Position is 1 and BRAKING is 2 in the lamp API. LAN V6 carries those states at flags 16 and 32. `set_remote` retains the two-bit mask and clears the independent reverse visual. A future wire change belongs to Task 09 after compatibility review.

Task 01 confirmed the existing time-of-day IDs, DAWN/NIGHT AUTO policy and reflection multiplier as the shared interface. Repeat the same NIGHT/DAWN exposure A/B with the combined atmosphere before owner acceptance. [Task 01 coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/110#issuecomment-7439126820)

## Performance

Debian 13 Cloud VM, AMD EPYC 7763, Mesa 25.0.7 llvmpipe. Park, white Lada, parked CHASE, NIGHT, STOP held, fixed LOW at 960×540. The script restores the stock optics and switches off rear spill for the stock sample. Six alternating-condition windows each use 45 warm-up frames and 120 measured frames. These are medians of the three windows per condition. Resident memory includes the shared in-process resources loaded for both conditions. [Raw renderer samples](evidence/v0167-task04/renderer-samples.txt)

| Optics | p50 | p95 | FPS at p50 | Process RSS | Draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stock | 49.10 ms | 68.42 ms | 20.4 | 563.2 MiB | 115 |
| Candidate | 52.64 ms | 64.77 ms | 19.0 | 562.2 MiB | 115 |

The candidate added 3.54 ms to median frame time in this software test. Both profiles tracked 102.9 MiB of Godot allocations. The Xorg driver declined the VSync override. After all six windows, shutdown logged two retained resources. A verbose rerun identified them as the existing NIGHT music Ogg stream and its packet sequence. Device-specific frame time, thermals and sustained GPU performance require Android review.

## Acceptance and reproduction

| Check | Result |
| --- | --- |
| Python foundation and approved art | PASS · 9 Python tests. Structure/manifest passes against the pinned base and `origin/main`. |
| Pinned import and Godot suite | PASS across split runs · Godot import, 95 specs and the race, Park and damage loopback scenarios. The initial run stopped at the audio fill threshold. `audio_lifecycle_test` passed standalone on both the pinned base and the candidate, and the remaining suite specs passed on resume. |
| Native GL matrix | PASS · DAWN, DAY, GOLDEN HOUR and NIGHT in TOP-DOWN, CHASE and CHASE CLOSE for all five catalog variants. |
| Web release export and Chromium | PASS · Chromium 156 with WebGL2/SwiftShader. The repo runtime check cycled all cameras and presets, verified NIGHT AUTO/OFF/ON and both DAY brake lenses, then repeated camera and pause controls at 800×600. NIGHT AUTO and ON each lit 22,011 additional asphalt pixels in the capture mask. |
| Scene-based beam, pavement, receiver and lens checks | PASS · Fixed-exposure Park A/B and Testandori corner; front and rear lens views, rear STOP, OFF-mode braking and raised-deck comparison. |
| Focused lamp and replay test | PASS · All modes/presets, mask, same-update STOP, independent reverse and seek restore, reversible spill. Repeated with the legacy procedural car option. |
| Proposed production reverse wiring | PASS · Applied in a separate checkout. Forward brake, powered reverse, reverse coasting, forward intent and passive rollback exercised through `NitroRace._physics_process`. |
| LAN protocol V6 | PASS · Two real loopback ENet processes, both Park host roles, preset switching and lamp state sync. Repeated with one peer on the pinned baseline and the other on the candidate. |
| Physical phones and Wi-Fi peers | NOT RUN · No handset or physical LAN pair. |
| Android API 35 / 36 emulator | NOT RUN · No SDK, emulator or KVM acceleration in this workspace. |
| Native Windows and hardware GPU | NOT RUN · The available renderer was Linux software GL. |
| Combined Task 01 atmosphere | NOT RUN · Task 01 and Task 04 have isolated branches. |

Gameplay camera captures by car. [Lada Red](evidence/v0167-task04/park-cameras-red.jpg) · [Lada White](evidence/v0167-task04/park-cameras-white.jpg) · [RYU-32](evidence/v0167-task04/park-cameras-blue.jpg) · [E30](evidence/v0167-task04/park-cameras-e30.jpg) · [FLAME](evidence/v0167-task04/park-cameras-flame.jpg)

The browser check used the local pinned Godot Web export and `tools/qa_web_browser.py`. The JSON records the runtime's preset transitions, camera transitions, and separate left/right brake-lens signals. [Chromium NIGHT modes](evidence/v0167-task04/web-night-lamp-modes.jpg) · [Chromium QA measurements](evidence/v0167-task04/web-runtime-summary.json)

From the repository root, run the focused test and verify the proposed patch. Run the second test invocation on a disposable checkout with the patch applied.

```sh
godot --headless --path game --script res://tests/vehicle_lighting_task04_test.gd
git apply --check docs/dev/handoffs/v0167-task04-reverse-integration.patch
git apply docs/dev/handoffs/v0167-task04-reverse-integration.patch
godot --headless --path game --script res://tests/vehicle_lighting_task04_test.gd -- integration-patch
```

For captures, use a GL display and an isolated `XDG_DATA_HOME`. Set `[developer] shadow_quality=6` in that profile's `godot/app_userdata/Nitro Wheelz/nitro_dev.cfg` to fix LOW quality and prevent the AUTO governor from changing the comparison mid-run. Run the command without a mode for the camera and rear matrix, or with `probe`, `receivers` or `perf` for the matching evidence set.

```sh
godot --path game --audio-driver Dummy --disable-vsync --resolution 960x540 \
  --script res://tests/capture_vehicle_lighting_task04.gd -- /absolute/output probe
```
