# Task 02 · Cinematic Replay Studio

Task 02B updates the player controls and camera checks on this PR. [Current portrait comparison, video and acceptance results](v0167-task02b-player.md)

Single-player races now capture a replay after each physics update. Playback uses the recording in a separate visual scene. Opening the studio from a finish suspends the host race and returns the player to the same results board. The race does not run its scoring or persistence paths during playback.

**Review branch** `feat/v0167-cinematic-replay` starts at `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0`. The tested implementation is `f43f9b44aa9a0694a9f8b2f64f15fb0ce8919bbc`. The following evidence commit adds captures, measurements and a test for occlusion and world-fixed framing. The PR targets `integration/v0167-cinematic-environment-qa`. Executor was Codex, GPT-6 family. The requested selection was Astra at maximum effort. The session did not expose a more specific model identity or effort setting. [Issue #114](https://github.com/karllondor/Nitro-Wheelz-/issues/114) · [Draft PR #118](https://github.com/karllondor/Nitro-Wheelz-/pull/118)

## Shared entry points for Task 09

The recorder and studio are implemented on this branch. The game’s existing results and menu screens gain their buttons **when Task 09 applies the adapter**. In a disposable integration checkout the actual controls opened the studio, restored the original board, restarted the race, opened the library and enabled auto-save. Task 09 should reconcile the four proposed hunks with Task 03’s results layout. [Adapter patch](v0167-task02-replay/task09-entry-points.patch) · [Circuit results](v0167-task02-replay/results-benchmark_oval.webp) · [Open-route results](v0167-task02-replay/results-event_workshop_29.webp)

| Location in adapter | Interface |
| --- | --- |
| `race.gd` results builder | Supply a `watch_replay` Callable after the current take completes. |
| `race_results.gd` | WATCH REPLAY invokes that callable. RETRY invokes the existing restart action. The event editor and menu retain their actions. |
| `boot.gd` Leaderboards | REPLAY LIBRARY opens `res://scenes/replay/library.tscn`. |
| `nw_developer_panel.gd` Tools | AUTO-SAVE REPLAYS uses existing developer settings accessors and defaults to off. |

**Lighting and audio contracts.** Each pose stores lamp bits and actual reverse state separately. Playback uses the existing lamp `set_remote(bits)` interface and supports `set_replay_state(bits, reversing)` when Task 04 supplies it. The base lamp implementation renders position and brake lamps. A white reverse emitter depends on Task 04. A replay-owned drive-audio instance uses existing drive, wall contact, wall event, pause, deactivate and reset calls plus recorded synth RPM. Task 08 / #109 needs no code changes for this patch. Recordings include the time-of-day preset and track seed. The starting atmosphere exposes no recordable cloud-phase interface.

## Controls and storage

The first frame is paused. Play holds the replay clock and audio at that frame for the strip’s 220 ms exit animation. A free-viewport tap pauses immediately. The undrawn upper-left safe-area zone cycles cameras during clean playback, and `C` gives the desktop equivalent. The paused strip includes a scrubber, five-second jumps, speed selection, camera picker, Save and Back. Edit mode consumes orbit, two-finger pan and pinch. Apply retains the authored camera relative to the car by default, with a world-fixed option. Photo preview hides the strip at the selected time. [Five-second portrait controls clip](v0167-task02-replay/portrait-controls.mp4) · [Paused portrait](v0167-task02-replay/portrait-paused.webp) · [Manual editor](v0167-task02-replay/portrait-manual.webp) · [Photo frame](v0167-task02-replay/portrait-photo.webp)

AUTO picks from track curvature, recorded drift and contact timing, probes an approach, midpoint and exit, and checks visibility during playback. The OVAL montage used drone, trackside, orbit, low chase, chase, wheel and bumper shots. The manual cycle also includes top-down and close chase. The stage shares a single active viewport. [60-second AUTO montage](v0167-task02-replay/auto-60s.mp4) · [Clean landscape](v0167-task02-replay/pc-clean.webp) · [Clean portrait](v0167-task02-replay/portrait-clean.webp) · [Paused landscape](v0167-task02-replay/pc-paused.webp)

The NWRP v1 file stores packed 30 Hz frames, discontinuities and separate event streams. The library keeps the last completed run plus eight saved runs in `user://cinematic_replays`. A full library requires the player to confirm deletion of a selected saved run. Long runs keep the first ten minutes and display the limit. Files use SHA-256 checks, bounded reads and a temporary write followed by rename. The track file and car definition are identified by SHA-256, so a deleted or changed layout can make an older recording unavailable. The library preserves the file and shows the reason.

## Acceptance

Pinned engine was Godot 4.7.2.stable.official.ed1daf0bf, GL Compatibility. Capture screenshots are native rendered frames encoded as WebP. Both clips are silent visual captures. Runtime assertions exercised the actual studio, recorder and input routes. [Runtime excerpts](v0167-task02-replay/runtime.txt)

| Status | Check | Observation |
| --- | --- | --- |
| PASS | Drive, finish, serialize and reopen | Standard input actions drove Event workshop S-bends to its single finish in 56.667 s, 1,701 poses, 136,704 B. OVAL completed three laps in 81.575 s, 2,449 poses, 37 skid records, 197,554 B. The base game offers one finish on an open route and three laps on a closed circuit. |
| PASS | Transform and event fidelity | Disk streams equaled the originals. Start, middle and finish matched. Independent per-second observations checked position, quaternion, wheel angle, lamp state and RPM. Repeated seeks rebuilt identical skid triangle counts and smoke positions and consumed past impact events without replaying them. |
| PASS | Transport, camera switch and manual editing | The Linux export passed 36 assertions in each of 960×540 and 390×844. The bar hid before time advanced, ten consecutive upper-left switches kept the UI hidden, viewport tap paused, jumps clamped, a specific named shot applied and replay restarted at the end. Editing gestures, Apply, Cancel, still preview and retained car-relative framing passed. |
| PASS | Camera framing | The OVAL schedule held every full shot for 3–5 s, produced repeatable poses after reverse seeks and kept the car in front at 480 sample times over 60 s. A separate rendered-mesh obstruction test rejected a blocked detail shot. A world-fixed manual frame survived a seek. The montage contains 721 consecutive actual viewport frames at 12 fps, including both endpoints. |
| PASS | Last take, saved take and failures | Last and selected takes round-tripped. The library required confirmation for deletion, preserved other entries and returned from the studio. Tests exercised missing data, changed track, old version, truncated payload, invalid checksum, a full shelf and the long-run cap. |
| PASS | Results and save isolation with Task 09 adapter | WATCH REPLAY → Back → RETRY passed after both finishes. The current score remained equal. Checksums of driver, garage, developer settings, normal settings, saved track and local records/stars matched before and after viewing. Auto-save from Developer Tools and library entry from Leaderboards passed. |
| PASS | Five-minute recording | 36,000 real race physics ticks into the wall produced 9,001 poses, five recorded impacts and an 812,222 B file. Godot static allocation increased 1,786,158 B for the whole process between the test’s two snapshots. |
| PASS | Independent browser lane | Chromium 156.0.8078.79 ran the Web export with WebGL2/SwiftShader and passed the same 36 assertions. The native and Web QA exports used a disposable main scene and an embedded recording from the driving test. |
| PASS after retries | Foundation, protected art and regression suite | Nine Python tests passed. Project structure, protected hashes and base comparison passed. All 96 named engine checks including import and fresh/cold profiles completed across resumed runs, followed by competitive LAN, Park LAN and damage on/off with both host roles. Initial failures were net_race_test (0.88 m movement in 0.012 s), ui_desktop_layout_test (150 s timeout), and audio_lifecycle_test (5,632 of 6,142 samples). Each passed on retry with the same limits. |
| OPEN | Engine shutdown diagnostics | After the assertions passed, native export shutdown reported retained night_drift.ogg resources. One portrait run also retained an AudioStreamGeneratorPlayback reference. Browser shutdown reported a WebAudio currentTime access on null. Normal return to the results board and library passed. |
| NOT RUN | Device qualification | Android API 35/36 emulator, real phone and physical OS gesture/cutout interaction, Windows runtime, physical GPU, controller and audible output/latency. The portrait evidence is the Linux export in a 390×844 window. |

## Frame time

Debian 13, X11, Mesa 25.0.7 llvmpipe (LLVM 19.1.7), software GL, three raster threads. Runs used the same OVAL, seed 2201, red Lada, GOLDEN HOUR, fixed LOW profile, 640×360 output and 1280×720 logical canvas. Both race runs used CHASE, identical throttle and two 120 Hz physics ticks per frame. Each pass measured wall time between rendered frames after 30 warm-up frames, over the next 120 frames. AUTO playback has a different camera workload and is listed separately. Shared-host variance was substantial. [Frame-time CSV](v0167-task02-replay/frame-times.csv)

| Run order | Scene | p50 ms | p95 ms | Mean FPS | Process RSS KiB |
| --- | --- | ---: | ---: | ---: | ---: |
| 1 | Base race | 63.109 | 128.792 | 13.38 | 532,104 |
| 2 | Recording race | 55.395 | 69.362 | 17.68 | 510,008 |
| 3 | AUTO playback | 66.635 | 106.202 | 14.21 | 487,332 |
| 4 | Recording race | 59.122 | 92.553 | 15.95 | 509,104 |
| 5 | Base race | 71.979 | 104.798 | 12.56 | 503,508 |

## Files and reproduction

- Production changes are ten recorder-hook lines in `game/scripts/race/race.gd`, the two scenes `game/scenes/replay/{studio,library}.tscn`, and nine scripts in `game/scripts/replay/` with their Godot UIDs. They are `replay_take`, `replay_store`, `replay_recorder`, `replay_studio`, `replay_stage`, `replay_director`, `replay_sightlines`, `replay_effects` and `replay_library`.
- Tests in `game/tests/replay/` are `recording_test.gd`, `studio_test.gd/.tscn`, `storage_test.gd`, `capture_montage.gd` and `frame_time.gd`, with script UIDs. The companion handoff directory contains the adapter, eight screenshots, two clips, runtime excerpts and timing CSV. [PR file list](https://github.com/karllondor/Nitro-Wheelz-/pull/118/files)

Run from the repository root using the pinned Godot binary. A disposable profile isolates player files. The transport test uses the OVAL take produced by the recording test.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$(mktemp -d)"
export XDG_CACHE_HOME="$(mktemp -d)"
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 tools/check_project.py --base-ref 7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0
godot --headless --path game --editor --import
godot --headless --fixed-fps 60 --path game --script res://tests/replay/recording_test.gd
godot --headless --fixed-fps 60 --path game res://tests/replay/studio_test.tscn
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path game --script res://tests/replay/storage_test.gd
git apply --check docs/dev/handoffs/v0167-task02-replay/task09-entry-points.patch
bash tools/run_godot_checks.sh
```

To rehearse Task 09, apply the proposed patch in a disposable checkout and rerun the recording test with a fresh data directory and `REPLAY_TEST_TASK09=1`. For export checks, copy the resulting `cinematic_replays/last.nwr` into `game/tests/replay/fixture.nwr` in a disposable export project. Include `*.nwr` in its export filter and set its main scene to `res://tests/replay/studio_test.tscn`. Run the native export at both sizes and serve the Web export over HTTP. The source test can capture PNGs when `REPLAY_CAPTURE_DIR` is set.

To reproduce the films, run `res://tests/replay/capture_montage.gd` with a graphics driver, the recorded profile and a fresh `REPLAY_CAPTURE_DIR`. Use `--fixed-fps 12 --resolution 640x360` for AUTO, or `REPLAY_CONTROL_CLIP=1` and `--fixed-fps 30 --resolution 390x844` for the strip and manual controls. For timing, run the same `frame_time.gd` driver on the starting checkout and feature checkout with `REPLAY_BENCH=base`, `feature` or `studio`, `--disable-vsync --fixed-fps 60 --resolution 640x360`.

Task 09 owns the shared entry points and final device acceptance. Issue #114 stays open for owner review.
