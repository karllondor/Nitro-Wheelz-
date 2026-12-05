# Task 01B · Atmosphere polish

Task 01B continues [draft PR #116](https://github.com/karllondor/Nitro-Wheelz-/pull/116) on `feat/v0167-sky-atmosphere`. The review compares the original atmosphere at `7eeff8d`, the previous PR at `9557ad7`, and polished gameplay at `03f02e18b5d9b841c9b77b01c57b887c4856088d` with animated clouds enabled and disabled. Keep [#110](https://github.com/karllondor/Nitro-Wheelz-/issues/110) open for visual acceptance. The executor reported Codex, GPT-6 family. The dispatch requested Astra/High. The variant and effort were unavailable to verify.

![Four polished Fuji horizons](v0167-task01b-evidence/four-skies.webp)

## Capture gallery

Each comparison has four native 960 × 540 images. The top row shows the original atmosphere and the previous PR. The bottom row shows Task 01B with animated clouds ON and OFF. The gameplay cameras retain their production transforms and lenses. The supplemental horizon looks toward the real directional light. Fuji uses the same fixed station as Task 01. Its original image set comes from the archived Task 01 run at the same SHA and pose. All other gameplay comparisons were captured for this revision.

| Fuji Speedway Short | TOP-DOWN | CHASE | CHASE CLOSE | Light-facing horizon |
| --- | --- | --- | --- | --- |
| DAWN | [Compare](v0167-task01b-evidence/fuji-top-down-dawn.webp) | [Compare](v0167-task01b-evidence/fuji-chase-dawn.webp) | [Compare](v0167-task01b-evidence/fuji-chase-close-dawn.webp) | [Horizon](v0167-task01b-evidence/fuji-sky-dawn.webp) |
| DAY | [Compare](v0167-task01b-evidence/fuji-top-down-day.webp) | [Compare](v0167-task01b-evidence/fuji-chase-day.webp) | [Compare](v0167-task01b-evidence/fuji-chase-close-day.webp) | [Horizon](v0167-task01b-evidence/fuji-sky-day.webp) |
| GOLDEN HOUR | [Compare](v0167-task01b-evidence/fuji-top-down-golden-hour.webp) | [Compare](v0167-task01b-evidence/fuji-chase-golden-hour.webp) | [Compare](v0167-task01b-evidence/fuji-chase-close-golden-hour.webp) | [Horizon](v0167-task01b-evidence/fuji-sky-golden-hour.webp) |
| NIGHT | [Compare](v0167-task01b-evidence/fuji-top-down-night.webp) | [Compare](v0167-task01b-evidence/fuji-chase-night.webp) | [Compare](v0167-task01b-evidence/fuji-chase-close-night.webp) | [Horizon](v0167-task01b-evidence/fuji-sky-night.webp) |

| Touge Club bridge | TOP-DOWN | CHASE | CHASE CLOSE |
| --- | --- | --- | --- |
| DAWN | [Compare](v0167-task01b-evidence/touge-top-down-dawn.webp) | [Compare](v0167-task01b-evidence/touge-chase-dawn.webp) | [Compare](v0167-task01b-evidence/touge-chase-close-dawn.webp) |
| DAY | [Compare](v0167-task01b-evidence/touge-top-down-day.webp) | [Compare](v0167-task01b-evidence/touge-chase-day.webp) | [Compare](v0167-task01b-evidence/touge-chase-close-day.webp) |
| GOLDEN HOUR | [Compare](v0167-task01b-evidence/touge-top-down-golden-hour.webp) | [Compare](v0167-task01b-evidence/touge-chase-golden-hour.webp) | [Compare](v0167-task01b-evidence/touge-chase-close-golden-hour.webp) |
| NIGHT | [Compare](v0167-task01b-evidence/touge-top-down-night.webp) | [Compare](v0167-task01b-evidence/touge-chase-night.webp) | [Compare](v0167-task01b-evidence/touge-chase-close-night.webp) |

## Visual changes

DAWN keeps the 25° sunrise and cool ambient fill. A less saturated middle-sky pink, warmer pale cloud tops and a softer peach sun bring the lavender and horizon apart. DAY keeps the blue grade and 45° afternoon direction. GOLDEN HOUR retains its orange, coral and mauve palette and 30° sun. NIGHT keeps the moon, fixed stars, fog, ambient and moonlight values.

The shader samples two independently moving cloud banks. The first contains warped cumulus density and two density gradients. The second stretches and rotates a finer high layer. Tilting the gradients toward the actual light gives the banks a bright side and a denser underside. Both the visible sky and the opaque receivers use the same world coordinates, wind phase and coverage function. Foreground shadows use a 128 × 128 mip of the packed field to soften detail. The sky keeps the full mip chain. The source is the project's existing cloud texture. [Reproducible bake](v0167-task01b-evidence/bake-clouds.py)

### Pink road markings

Fuji's bright strip is the FLICK transfer zone. The event generator assigns it `#ec78ad` and emits it on the batched Road paint mesh. Hiding that mesh changed 67,596 of 67,763 candidate pink pixels in the lower dawn view (99.75%). Restoring it reproduced each visible frame exactly. The softer dawn light lowered mean HSV saturation on the identified paint from 0.626 to 0.596. In the sampled sky band it fell from 0.209 to 0.170. The FLICK pigment, zone bounds, mesh and judging rules retain their original definitions. [Paint visible and hidden](v0167-task01b-evidence/transfer-zone.webp) · [Generator palette](../../../game/scripts/events/event_paint.gd)

### Vehicle Lighting 04B

The comparison used the actual lamp script from Task 04B PR #117 at `36ab6a1feeb9c640d8a014eefc3b54cb1f7ad9a9` in two disposable checkouts, one with each atmosphere. NIGHT retains the 48° directional light at 0.16, ambient at 0.33, the 0.31 vehicle reflection multiplier and zero cloud dimming on opaque surfaces. The 5 × 5 asphalt probes stayed positive with AUTO versus OFF. [Lamp captures](v0167-task01b-evidence/night-lamps.webp) · [Task 04B coordination](https://github.com/karllondor/Nitro-Wheelz-/pull/117#issuecomment-7441187250)

| Park forward distance | Previous AUTO−OFF | Polished AUTO−OFF |
| --- | ---: | ---: |
| 8 m | 23.5 | 23.6 |
| 12 m | 23.4 | 23.6 |
| 16 m | 20.8 | 21.0 |
| 20 m | 19.6 | 19.7 |
| 24 m | 16.8 | 16.9 |

Values are mean luminance differences on a 0–255 scale. Task 04B retains ownership of the lamps and vehicle materials.

## Software rendering measurements

Godot 4.7.2 ran in GL Compatibility at 960 × 540 on a cloud Intel Xeon Platinum 8370C using Mesa llvmpipe, four CPU cores and four Mesa workers. HIGH, 2× MSAA, the submitted 4096 atlas, CLASSIC vegetation, seed 1, the blue RYU and the Touge bridge station were fixed. Each of the 12 poses supplied 24 post-draw wall-clock intervals after four warm-up frames. Each state ran twice in fresh processes with a shared warmed shader cache. Enabled wind ran during timing intervals. The screenshots use a fixed 12-second phase. The second block reversed the first block's order. Each pooled row contains 576 intervals. P95 uses linear interpolation and FPS is computed from total elapsed time.

| Atmosphere | p50 ms | p95 ms | FPS | Block A / B p50 ms | Peak RSS A / B MiB | Tracked video MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Original | 312.85 | 397.66 | 3.47 | 322.1 / 281.6 | 713.9 / 712.7 | 74.16 |
| Previous PR | 363.48 | 607.02 | 2.98 | 366.9 / 336.6 | 743.6 / 742.6 | 75.81 |
| Polished ON | 344.48 | 444.09 | 3.20 | 344.5 / 331.2 | 749.3 / 742.0 | 77.14 |
| Polished OFF | 331.23 | 415.07 | 3.46 | 318.8 / 332.0 | 728.1 / 717.2 | 75.16 |

The polished ON median was **5.2% lower than the previous PR** and **10.1% higher than the original** in these runs. The OFF median was 3.8% lower than ON. Previous-PR p95 varied from 420 to 664 ms between blocks, so the pooled tail should be read with that variability in mind. Tracked video allocation peaked at 77.14 MiB with clouds on, 1.33 MiB above the previous PR. Pooled frame times combine unlike camera workloads, so the per-pose CSV and two block medians matter when interpreting small differences. The historical 26.7% figure came from the earlier Task 01 run. [Per-pose CSV](v0167-task01b-evidence/per-pose.csv) · [All raw frame intervals and directional settings](v0167-task01b-evidence/timings.json.gz)

### What costs time

The shader controls keep the real DAY/CHASE pose and substitute one shader at a time. The blend control draws the same transparent quad with constant opacity. The depth control makes opacity depend on an actual framebuffer depth read. The field restores production shading. Each entry pools two 24-frame measurements in mirrored order.

| DAY / CHASE p50 ms | Hidden | Flat blend | Depth-dependent blend | Full cloud field |
| --- | ---: | ---: | ---: | ---: |
| Previous PR | 370.86 | 372.16 | 393.22 | 406.01 |
| Polished | 363.75 | 380.19 | 376.33 | 377.44 |

At this fixed pose the full cloud pass added 35.15 ms over hidden in the previous PR and 13.69 ms after polish. The polished constant-blend and depth controls overlapped in the samples, so these timings cannot resolve the depth fetch by itself. The previous field had four noise texture fetches. The polished field uses two. The opaque path also moves the UV rotation and projection into the quad vertices and uses an explicit mip level. Daylight still needs a resolved depth sample to place shadows correctly on the road, car and bridge. NIGHT uses hardware depth testing for the sky and skips the unused draw in the down-looking orthographic view. Frame times include driver and scene costs. Differences between adjacent controls are estimates of whole-frame cost on this host. [Control samples](v0167-task01b-evidence/timings.json.gz)

With clouds hidden, replacing the visible sky with a flat clear measured 368.1 vs 363.5 ms by DAY and 253.5 vs 252.2 ms by NIGHT. Disabling scene-wide sky reflections produced 217.6 ms by NIGHT. The mean absolute channel difference was 0.128/255 across the frame and 0.487/255 in the central car region. In DAY that car-region difference was 4.55/255. The shipped change retains scene-wide sky reflections in all three daylight presets. NIGHT retains the existing vehicle material reflections and cool diffuse exposure. [Pixel and timing measurements](v0167-task01b-evidence/measurements.json)

## Developer Mode and replay

Task 09 can initialize the switch from `RaceEnvironment.animated_clouds_enabled()`. While racing, call the active binding's `set_animated_clouds_enabled(enabled)` and use its returned Godot `Error` to acknowledge a successful change. From a menu with no active race, the same setter can be called on a new binding. It saves `developer/atmosphere_clouds` in `user://nitro_dev.cfg`. It defaults to ON. On a save error the active state stays at the last successful value.

OFF removes the overlay and stops its wind clock. ON resumes at the held phase. Preset, sky, directional light, ambient, fog and headlight mode survive both operations. A NIGHT TOP-DOWN camera omits the sky-only draw because all its rays fall below the shader's horizon cutoff. An enabled layer still reports `clouds=true` to replay in that view. Switching to a view of the sky makes it render again. Task 09 owns the Developer Mode control. [Task 09 integration issue](https://github.com/karllondor/Nitro-Wheelz-/issues/113)

## Regression evidence

| Check | Result |
| --- | --- |
| Native Linux GL | PASS for the live switch before bind, during pause and after resume, persisted preference, phase restoration, stable radiance and light-facing moon/stars. [Readings](v0167-task01b-evidence/checks.txt) |
| Sky and cloud shadows | PASS across 441 paired receiver/sky samples at 0 and 60 s, with byte-identical rewind. The separate motion camera sampled an actual 60.48 s wind phase. [Minute sequence](v0167-task01b-evidence/minute.webp) |
| Directional regressions | PASS. All eight 12-pose timing traversals matched camera and sun transforms, shadow settings, atlas and shadow primitive counts. The DAY overhead mask retained 99.86% overlap with the previous PR. Vehicle shadows changed 0 underside pixels at the four-level threshold. Restoring casters restored the exact images. All eleven surface receivers passed. ON added one visible draw to 11 poses and zero in NIGHT TOP-DOWN. OFF added zero across all 12. |
| Independent Chromium WebGL2 | PASS. The exported Fuji race rendered four presets in all three cameras. The GPU probe advanced 16 cloud phases with zero additional cubemap draws. Recoloring the static sky triggered 42 cubemap draws. [Browser matrix](v0167-task01b-evidence/web-race.webp) |
| OpenGL ES portrait | PASS. The real Fuji race rendered all 12 combinations at 390 × 844 on Mesa GLES. Mesa reported X11 shared-memory attachment errors on this lane. Each captured framebuffer had the requested size and scene content. [Portrait matrix](v0167-task01b-evidence/portrait.webp) |
| Gameplay and protected resources | PASS for production lighting, Task 04B lamps, environment polish, scoring paint/retry checks, nine Python tests and the trusted art gate. [Check results](v0167-task01b-evidence/checks.txt) |
| Device qualification | Physical desktop GPU and phone timings, Windows runtime and Android API 35/36 execution are NOT RUN in this workspace. These cloud software timings do not establish a hardware frame budget. [PR checks](https://github.com/karllondor/Nitro-Wheelz-/pull/116/checks) |

The initial browser probe started its wind interval immediately after switching from NIGHT to DAY and counted the queued DAY radiance update. The probe now warms the selected preset for eight rendered frames before advancing wind. Its separate sky-recolor control still measures a deliberate update.

The native probe passed, then Godot intermittently reported two resources in use during process shutdown. Verbose output identified both as the existing background music and its Ogg packet sequence. A two-worker repeat exited cleanly.

At gameplay commit `03f02e1`, GitHub Actions passed the [pinned Godot import and smoke suite](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47542718810), [foundation checks](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47542718787), [Linux and Windows builds](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47542718785) and [Android debug build](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47542718771).

## Reproduction

Use the pinned Godot 4.7.2-stable and isolated user data for each run. For Touge set `FIXTURE` to the absolute path of `docs/dev/handoffs/v0166-task02b-evidence/fixtures/touge-route.json`. Set `OUT_DIR` to a fresh directory, `REVISION` to the checkout SHA and `CLOUDS_ENABLED` to 1 or 0 on Task 01B. Use the earlier capture driver at `9557ad7` for the original and previous-PR timing runs. All timing variants call the same repository `_measure()` implementation. Give Mesa four workers with `LP_NUM_THREADS=4`.

```sh
taskset -c 0-3 godot --path game --display-driver x11 --rendering-driver opengl3 \
  --audio-driver Dummy --disable-vsync --resolution 960x540 \
  --script /absolute/path/to/game/tests/v0167_atmosphere_capture.gd
```

Set `VISTA=1 PAINT_CONTROL=1` for the Fuji camera and paint controls. Set `CLOUD_MINUTE=1` for the fixed 60-second camera. For the cost controls, use `v0167_cloud_cost_capture.gd` on the same Touge fixture. Set `PROFILE_SKY=1` to test sky drawing and environment reflections independently. The projection regression runs with a GL display as `godot --path game res://tests/v0167_cloud_projection_test.tscn`. Its Web export uses the same test scene and the [WebGL draw tracer](v0167-task01-evidence/webgl-trace.js).

For the Park beam check, run the [lamp probe](v0167-task01b-evidence/park-lamp-probe.gd) as the Godot script against each atmosphere with the Task 04B lamp script at the SHA above. Set `OUT_DIR` and keep the same viewport and camera for both checks.

For the comparison script, name timing directories `a-original`, `a-previous`, `a-on`, `a-off` and the matching `b-*` runs. Write process peak RSS as `peak_rss_kib N` in each `render.log`. Name the extra captures `vista-previous`, `final-vista-on`, `final-vista-off`, `cost-previous`, `cost-final` and `cost-static`. Run `analyze.py RUN_ROOT ORIGINAL_FUJI OUTPUT` with NumPy and Pillow. It checks frame poses, directional settings, atlas, draw counts and restorations before producing the gallery and tables. [Analysis script](v0167-task01b-evidence/analyze.py)

Gameplay files are [race_atmosphere.gd](../../../game/scripts/lighting/race_atmosphere.gd), [race_environment.gd](../../../game/scripts/lighting/race_environment.gd), the [static sky shader](../../../game/assets/shaders/race_atmosphere.gdshader), the [shared cloud field shader](../../../game/assets/shaders/race_cloud_field.gdshaderinc) and its [packed texture](../../../game/assets/shaders/race_cloud_banks.png) and [import settings](../../../game/assets/shaders/race_cloud_banks.png.import). Other changes are capture drivers, tests and these evidence files. The measurements use the repository's Godot harnesses. The optional game-dev CLI was unavailable.
