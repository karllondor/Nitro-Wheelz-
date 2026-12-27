# Task 01 · Sky & Atmosphere 2.0

Draft PR [#116](https://github.com/karllondor/Nitro-Wheelz-/pull/116) targets `integration/v0167-cinematic-environment-qa`. [Issue #110 and claim](https://github.com/karllondor/Nitro-Wheelz-/issues/110#issuecomment-7439014736) remain open for owner acceptance. The branch is `feat/v0167-sky-atmosphere`, based on `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0`. Gameplay was tested at `35f69ade5533ae284fed1907b930b343cef011db`. The session identified as Codex, GPT-6 family. The dispatch requested Astra at maximum effort. Exact runtime variant and effort were unavailable.

![Four light-facing race skies on Fuji](v0167-task01-evidence/four-looks.webp)

## Matched gameplay captures

Each image shows the planning base on the left and Task 01 on the right. Each half is a native 960 × 540 framebuffer capture. Fuji Speedway Short shows the open horizon from both chase rigs. The Touge Club bridge supplies the fixed asphalt, underside, car and barrier shadow controls. TOP-DOWN retains its production orthographic lens and looks onto the road. Select a sky view to see the light-aligned disc above the landscape.

| Preset | Fuji TOP-DOWN | Fuji CHASE | Fuji CHASE CLOSE | Light-facing view |
| --- | --- | --- | --- | --- |
| DAWN | [Compare](v0167-task01-evidence/fuji-top-down-dawn.webp) | [Compare](v0167-task01-evidence/fuji-chase-dawn.webp) | [Compare](v0167-task01-evidence/fuji-chase-close-dawn.webp) | [Sky and horizon](v0167-task01-evidence/sky-dawn.webp) |
| DAY | [Compare](v0167-task01-evidence/fuji-top-down-day.webp) | [Compare](v0167-task01-evidence/fuji-chase-day.webp) | [Compare](v0167-task01-evidence/fuji-chase-close-day.webp) | [Sky and horizon](v0167-task01-evidence/sky-day.webp) |
| GOLDEN HOUR | [Compare](v0167-task01-evidence/fuji-top-down-golden-hour.webp) | [Compare](v0167-task01-evidence/fuji-chase-golden-hour.webp) | [Compare](v0167-task01-evidence/fuji-chase-close-golden-hour.webp) | [Sky and horizon](v0167-task01-evidence/sky-golden-hour.webp) |
| NIGHT | [Compare](v0167-task01-evidence/fuji-top-down-night.webp) | [Compare](v0167-task01-evidence/fuji-chase-night.webp) | [Compare](v0167-task01-evidence/fuji-chase-close-night.webp) | [Sky and horizon](v0167-task01-evidence/sky-night.webp) |

| Touge bridge | TOP-DOWN | CHASE | CHASE CLOSE |
| --- | --- | --- | --- |
| DAWN | [Compare](v0167-task01-evidence/touge-top-down-dawn.webp) | [Compare](v0167-task01-evidence/touge-chase-dawn.webp) | [Compare](v0167-task01-evidence/touge-chase-close-dawn.webp) |
| DAY | [Compare](v0167-task01-evidence/touge-top-down-day.webp) | [Compare](v0167-task01-evidence/touge-chase-day.webp) | [Compare](v0167-task01-evidence/touge-chase-close-day.webp) |
| GOLDEN HOUR | [Compare](v0167-task01-evidence/touge-top-down-golden-hour.webp) | [Compare](v0167-task01-evidence/touge-chase-golden-hour.webp) | [Compare](v0167-task01-evidence/touge-chase-close-golden-hour.webp) |
| NIGHT | [Compare](v0167-task01-evidence/touge-top-down-night.webp) | [Compare](v0167-task01-evidence/touge-chase-night.webp) | [Compare](v0167-task01-evidence/touge-chase-close-night.webp) |

## Rendering and interfaces

- DAWN grades peach at the horizon through pink into lavender. Cool fill separates the track from the warm 25° sun. DAY uses a blue zenith, pale distant haze and white cloud tops under the approved 45° light. GOLDEN HOUR places the descending disc on the 30° light ray amid apricot, coral and mauve. NIGHT has a navy gradient, sparse fixed stars and a luminous moon along the existing 48° direction. Moonlight and cool fill keep the road readable.
- `game/scripts/lighting/race_environment.gd` binds race-local resources and applies the selected preset. `race_atmosphere.gd` owns the palette, deterministic track/terrain seed and wind clock. The static sky shader drives the background and environment reflections. The ambient and fog colors come from the same look. Only preset changes update this sky material.
- A spatial shader projects one cloud field at 650 m world elevation. Independent winds move rotated, stretched noise banks at different scales. A low-frequency warp and a finer erosion sample break up the source texture. Clear pixels sample along the camera ray. Opaque pixels project from the actual surface toward the active light, so a bridge deck, road and valley below each receive a height-correct projection. Shadow attenuation is bounded to 6.6% at dawn, 10.5% by day and 8.2% at golden hour. One transparent draw composites the result before transparent scenery. NIGHT uses a sky-only shader at far depth and applies zero cloud attenuation to the road.
- The projection uses a resolved depth texture in the three daylight presets. Transparent surfaces rendered later do not contribute depth, and the projection approximates cloud dimming on opaque materials. The live gameplay, editor previews and exported Web fixture retain GL Compatibility. `developer/atmosphere_clouds=false` in `user://nitro_dev.cfg` disables the spatial draw at the next bind while retaining the four lighting skies. Task 09 can surface this existing config gate in shared UI if device qualification warrants it.
- Task 04 can keep calling `TimeOfDay.requires_headlights(preset)`, `RaceEnvironment.reflection(preset)` and `apply(preset, headlights)`. IDs and lamp multipliers in DAWN/DAY/GOLDEN_HOUR/NIGHT order are `0/1/2/3` and `0.58/1.00/0.78/0.31`. AUTO uses dawn and night. A lamp-only change preserves the current wind phase and sky material. `atmosphere_state()` returns a detached snapshot with `preset`, `seed`, `phase_seconds` and `clouds` for replay. The clock uses elapsed monotonic time scaled by engine speed and resets its tick reference on pause/resume. [Vehicle lighting handoff](https://github.com/karllondor/Nitro-Wheelz-/issues/46#issuecomment-7439296057)

## Files and review scope

| Area | Files |
| --- | --- |
| Lighting and replay state | `game/scripts/lighting/race_environment.gd`, `game/scripts/lighting/race_atmosphere.gd` |
| Shaders | `game/assets/shaders/race_atmosphere.gdshader`, `race_cloud_field.gdshaderinc`, `race_clouds.gdshader`, `race_cloud_sky_only.gdshader` |
| Godot tests and captures | `game/tests/v0167_atmosphere_capture.gd`, `v0167_cloud_projection_test.gd`, `v0167_cloud_projection_test.tscn` |
| Evidence | This handoff and `docs/dev/handoffs/v0167-task01-evidence/` contain the comparison script, trace, Web race driver, images, capture manifests and readings. New engine scripts and shaders include their Godot UID files. |

## Measurements

On the Linux software renderer, pooled frame time increased from **291.99 to 369.96 ms at p50** (+26.7%) and from **419.85 to 457.12 ms at p95** (+8.9%). Throughput fell from **3.45 to 3.04 FPS**. The largest p95 increase was in CHASE CLOSE. Physical GPU and mobile frame budgets still need measurement.

| Camera | p50 ms, base → Task 01 | p95 ms, base → Task 01 | FPS, base → Task 01 |
| --- | ---: | ---: | ---: |
| TOP-DOWN | 212.05 → 214.95 | 263.76 → 248.71 | 4.96 → 4.75 |
| CHASE | 347.01 → 386.99 | 457.28 → 441.99 | 2.99 → 2.66 |
| CHASE CLOSE | 359.31 → 411.50 | 403.71 → 497.83 | 3.00 → 2.50 |
| All 12 poses | 291.99 → 369.96 | 419.85 → 457.12 | 3.45 → 3.04 |

Godot 4.7.2-stable ran on a cloud Intel Xeon Platinum 8370C with Mesa 25.0.7 llvmpipe, native GL Compatibility, four CPU cores and four Mesa worker threads. Both revisions used the same frozen blue RYU, bridge station, 960 × 540 HIGH profile, 2× MSAA, 4096 submitted directional atlas, seed and warmed cache. After four warm-up frames per pose, the harness took 24 consecutive post-draw wall-clock intervals. Rows pool the 96 intervals per camera or all 288, use a linearly interpolated p95, and calculate FPS from total elapsed time. Each revision ran once in sequence after the other rendering and foundation jobs exited. [Per-preset timing and draw counts](v0167-task01-evidence/performance.csv)

Every pose added one visible draw and zero shadow primitives. Peak Godot-tracked video allocation increased from 74.16 to 75.81 MiB and peak sampled Godot allocator use from 86.87 to 87.11 MiB. Peak whole-process resident memory was 1,131.3 MiB on the base and 787.7 MiB on Task 01. RSS includes startup and driver memory, so this one observed decrease does not establish a steady-state memory saving.

### Shadow and cloud comparisons

The overhead mask compares the same DAY frame with directional shadows enabled and disabled. A pixel qualifies when shadowing reduces its RGB mean by more than 5 levels and 20%. Of 518,400 pixels, the base marked 93,163 and the candidate marked 91,517. Two newly crossed the threshold and 1,648 dropped below it. The asphalt receiver retained a lit/shadow response of 0.343/0.148 versus 0.331/0.114 on the base. Disabling the barrier caster changed 1,289 underside pixels by at least four channel levels versus 1,298 on the base. These checks quantify the change in shadow contrast with the new lighting. [Pixel measurements](v0167-task01-evidence/comparison.json) · [Restored bridge](v0167-task01-evidence/lower-repeat.webp)

The locked cloud camera sampled five points over a minute. The candidate wind clock went from 0.0005 s to 60.127 s. The start and end frames differed by an average of 11.55 channel levels out of 255, compared with 0.00 on the base. Cloud shapes move and change relative to one another across the sequence without an obvious repeating tile. [Watch the 60-second comparison](v0167-task01-evidence/cloud-minute.webp)

## Acceptance

| Check | Result |
| --- | --- |
| Fuji and Touge, four presets × three gameplay cameras | PASS. 24 matched pairs. The comparison checks position, orientation, lens and directional shadow settings at every station. |
| Clouds and replay phase | PASS. At 441 matched receiver/sky positions native GL correlation was 0.987 at 0 s and 0.991 at 60 s. Returning to phase zero reproduced the original framebuffer. The rebinding test retained one visible weather pass. [Probe readings](v0167-task01-evidence/checks.txt) |
| Static radiance | PASS. Native GL panorama bytes stayed identical while wind advanced and changed when the horizon color changed. Chromium counted 48 ordinary draws and zero cubemap draws in 16 advancing phases. The color-change control submitted 42 cubemap draws. [WebGL trace results](v0167-task01-evidence/checks.txt) |
| Directional shadows and road receivers | PASS for all 11 material receivers and all 12 shadow primitive counts. The overhead directional mask retained 98.23% intersection over union. Switching off the vehicle caster changed zero underside pixels in both revisions. Restoring the casters reproduced each original bridge frame exactly. [Overhead shadows disabled](v0167-task01-evidence/overhead-without-directional-shadows.webp) · [Bridge underside](v0167-task01-evidence/lower-stock.webp) |
| Night driving and Task 04 | PASS. Real Park AUTO minus OFF at the centre of the asphalt remained positive at 8, 12, 16, 20 and 24 m. The 8 m sample changed from +48.9 to +45.0 luminance levels, the 24 m sample from +25.9 to +23.1 on a 0–255 scale. The brighter night fill reduces relative contrast. The production Park switch/lamp test passed. [AUTO](v0167-task01-evidence/night-lamps-auto.webp) · [OFF](v0167-task01-evidence/night-lamps-off.webp) |
| Python, pinned import and foundation | PASS. Nine Python tests, the pinned native Godot import and the full foundation suite passed, including the two-process LAN tests with both host roles. Some foundation test processes logged object leaks at shutdown. [Recorded results](v0167-task01-evidence/checks.txt) |
| Protected paths | PASS. The trusted planning-base manifest check passed. The diff includes zero changes to protected art, lamp code, render profiles, project settings, CLASSIC vegetation, LAN enum/selection or release identity. |
| Native Linux and GLES | PASS on cloud software rasterization. An actual 390 × 844 OpenGL ES 3.2 framebuffer rendered all 12 Fuji combinations. Mesa logged an X11 shared-memory attachment warning on this lane. [Portrait matrix](v0167-task01-evidence/gles-portrait.webp) |
| Independent Chromium WebGL 2 | PASS for the atmosphere projection/radiance fixture. Software WebGL correlations were 0.988 and 0.992 at 0 s and 60 s. PASS for all 12 preset/camera combinations in the real Fuji race scene on the Chromium Web export. PASS for the full shipped-game browser lane on a fresh export, including keyboard driving, restart, Garage Menu, Park presets, lamps and camera cycling at 1280 × 720 and 800 × 600. The earlier attempt timed out taking a Garage Menu screenshot. The fresh run lit 15,353 forward-road pixels by at least five luminance levels with headlights enabled. [Browser measurements](v0167-task01-evidence/web-gameplay.json) [Web race matrix](v0167-task01-evidence/web-race-matrix.webp) · [Web race driver](v0167-task01-evidence/web-race-smoke.gd) |
| Android | PASS for the existing CI debug export and package/signer/versionCode check at the gameplay commit. The installable artifact upload and API 35/36 emulator jobs were skipped for this PR target. Local emulator and real phone runtime are NOT RUN. [Android job](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47528626671/job/145700648554) |
| Windows and hardware | PASS for CI Windows and Linux exports at the gameplay commit. Windows execution and performance on a physical GPU-equipped desktop or handset are NOT RUN. [Desktop job](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47528626695/job/145700648591) |

At evidence commit `a1603e6`, the [pinned Godot checks](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47530785680), [foundation checks](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47530785643), [Linux and Windows exports](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47530785672) and [Android debug build](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47530785741) also passed.

Task 09 can review the paired horizons and the steady-state cost, then qualify the cloud draw on target phones with the reversible gate. Owner sign-off on the visual grade and hardware performance is pending.

## Reproduction

Use the pinned Godot 4.7.2-stable on a GL display, isolated user data per run, and a shared warmed shader cache. Import each checkout first. Use the candidate capture driver by absolute path in both checkouts. Run the same driver on the frozen QA fixture and built-in Fuji circuit. The capture harness sets seed 1, CLASSIC vegetation, real tree shadows, fixed HIGH and the blue RYU. It freezes vehicle physics and foliage sway, holds the selected gameplay lens, and removes HUD/touch UI for comparable world readbacks.

```sh
export FIXTURE=/absolute/path/to/docs/dev/handoffs/v0166-task02b-evidence/fixtures/touge-route.json
export OUT_DIR=/absolute/path/to/touge-after REVISION="$(git rev-parse HEAD)"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2 CLOUD_MINUTE=1
godot --headless --path game --import
taskset -c 3,4 godot --path game --display-driver x11 --rendering-driver opengl3 \
  --audio-driver Dummy --disable-vsync --resolution 960x540 \
  --script /absolute/path/to/game/tests/v0167_atmosphere_capture.gd
```

Use `VISTA=1 CLOUD_MINUTE=0` with a fresh `OUT_DIR` for Fuji. For the timing pair, use fresh output directories, CPUs 0–3, `LP_NUM_THREADS=4` and `CLOUD_MINUTE=0`. Run the base followed by the candidate after the other test workloads exit. Record each timing process's peak resident memory in KiB in its `render.log` as `peak_rss_kib N`. Run `v0167-task01-evidence/compare.py TOUGE_BEFORE TOUGE_AFTER FUJI_BEFORE FUJI_AFTER TIMING_BEFORE TIMING_AFTER OUTPUT` with NumPy and Pillow to check all poses and build the comparison images and CSV. The [baseline](v0167-task01-evidence/timing-before.json.gz) and [candidate](v0167-task01-evidence/timing-after.json.gz) timing manifests retain the complete 24-frame timing series for each Touge pose, renderer settings, camera and light transforms. [Performance CSV](v0167-task01-evidence/performance.csv) · [Pixel comparisons](v0167-task01-evidence/comparison.json) · [Original PNG hashes](v0167-task01-evidence/frame-sha256.txt)

The independent GL probe runs as `godot --path game --rendering-driver opengl3 --resolution 960x540 res://tests/v0167_cloud_projection_test.tscn`. For the WebGL probe, export a disposable copy with that test scene as the main scene and the normal single-threaded Web preset. Load the export over loopback in Chromium with SwiftShader and install the supplied trace script as a page init script before navigation. The trace counts color cubemap attachments and draws into the currently bound framebuffer. The warm, moving and recolor markers delimit the steady-state window and its positive control. Chromium's panorama readback on this fixture returned identical data even for the forced color change. The Web test uses actual WebGL draw counts, while the native test also verifies different panorama bytes for its color control. [WebGL tracer](v0167-task01-evidence/webgl-trace.js)

For the exported Fuji smoke test, attach the [Web race driver](v0167-task01-evidence/web-race-smoke.gd) to a disposable main scene, export with the normal Web template and load at 640 × 360 in Chromium. The driver waits for the production terrain to finish binding. It selects the LOW profile and checks 12 distinct per-camera/preset snapshots. The Web image shows DAWN, DAY, GOLDEN HOUR and NIGHT left to right, with TOP-DOWN, CHASE and CHASE CLOSE from top to bottom.
