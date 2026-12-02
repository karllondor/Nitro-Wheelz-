# Task C · Directional shadow continuity and low sun

[Task C draft PR #101](https://github.com/karllondor/Nitro-Wheelz-/pull/101) is stacked on [Task B PR #100](https://github.com/karllondor/Nitro-Wheelz-/pull/100) at `e04f511ef9c53167fc27687d5d2331a55c8b04d8`. The v0.1.64 reference is `qa-channel` at `49a888eaec43a7689fd55853491ec5d61917da88`. Codex identifies itself as GPT-6. The exact model variant and effort are unavailable. No subagents participated. [Owner assignment](https://github.com/karllondor/Nitro-Wheelz-/issues/48#issuecomment-7346433853) · [Task B claim release](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7348207786) · [Recovered owner QA report](https://github.com/karllondor/Nitro-Wheelz-/blob/892bf215825e8f861da19913767ffd579d14b399/docs/dev/owner-qa/v0164-mobile-quality-20261201/README.md)

## C1 · Tree shadows

A roadside cedar on the seed-1 Touge Club circuit physically intersects the sun ray 86.16 m uphill from asphalt at world position (26.793, 94.604, −69.507). At the original Golden Hour elevation of 17°, a four-metre chase-camera advance took the point from 31.72 to 27.90 m of view depth. The light, tree and receiver stayed fixed. The tree darkened the point by 0.095 luminance before the advance and by zero afterwards. The near directional cascade clipped upstream geometry. Extending its 20 m light-space near plane to 100 m recovered the shadow. Increasing tree culling bounds by 128 m and individually zeroing depth bias and normal bias left the dropout in place. Moving the split moved the failure. The shadow-distance fade starts beyond 94 m here, the trees have a 650 m visibility range, and the classic tree batch stayed loaded throughout. [Camera, caster bounds and observations](v0165-task-c-evidence/diagnosis/qa-base-road.json.gz) · [Task B negative control](v0165-task-c-evidence/diagnosis/b-negative-control.log)

Both classic and Forest Lab vegetation shaders now clamp upstream vertex depth just inside the orthographic light’s near plane during shadow rendering. This preserves each vertex’s projected XY, the cascade fit, light direction, map resolution and depth precision. The fix operates on existing casters. The same two poses now darken the asphalt by 0.095 and 0.091. [Matched approach](v0165-task-c-evidence/diagnosis/touge-tree.png) · [Discriminating controls](v0165-task-c-evidence/diagnosis/c1-road.log)

## C1 · RYU-32 roof and wheel arches

The factory GLB contains the single RYU32_Body mesh with 11,579 paint, 16,417 atlas and 464 transparent glass triangles. The four mounted wheels cast independently. Lada and Park use separate meshes and variant masks. The pinned GLES3 shadow pass supplies the main camera's LOD multiplier and origin but builds fresh render data without propagating its orthographic flag. The visible and shadow passes can therefore select substantially different detail behind the elevated camera. The original projected RYU body matched its coarsest 636-paint / 446-atlas triangle geometry in the fixed Fuji test. Holding the visible factory mesh and all wheels constant while substituting the detailed depth geometry restored the roof extension at low sun. [Pinned render-list and shadow-pass code](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/rasterizer_scene_gles3.cpp#L2319)

The RYU-only caster uses the second imported simplified index buffer of both opaque surfaces. Its 6,996 triangles retain the original arch cuts, roof, wing and underside. The bake welds positions, drops unused attributes and shares the factory surface cull materials. Bounds come from the original body. The visible source stops casting only after the depth mesh installs successfully. It uses the existing two opaque surfaces. Its triangle cost can increase relative to the erroneous coarsest shadow LOD. [Reproducible bake](../../../tools/task_c_bake_ryu_shadow.gd) · [RYU depth resource](../../../game/scripts/vehicles/shadow_meshes/ryu32.res)

Across 24 fixed-camera yaw poses at Fuji and Dawn 10°, the sum of absolute image-channel errors against the full-detail body fell from 2,290,759 to 137,959 (94.0%). Every heading improved. Repeated original frames had zero difference. These comparisons keep animated wheels unchanged. At 10°, 17° and 45°, separate side-on rays through the actual body and four mounted wheels found 81 missed opaque samples around the two arches with the coarsest body and three with the selected caster. All 2,054 physically clear samples stayed open. The ray maps show reference geometry in dark grey, corrected pixels in green and residual differences in red. [Roof comparison](v0165-task-c-evidence/diagnosis/ryu-body.png) · [All yaw errors](v0165-task-c-evidence/diagnosis/ryu-yaw-errors.json) · [Arch cross-sections](v0165-task-c-evidence/diagnosis/arch-rays.png) · [Ray counts](v0165-task-c-evidence/diagnosis/ryu-arches.log)

## C1 · Outside the track

At the Touge station, switching only the actual barrier's caster affects shoulder and terrain pixels. Its advertising band already has casting disabled. At 81 sampled off-track ground positions the camera ray was clear of the barrier, the ray toward the sun intersected its triangles, and disabling its caster brightened the receiver by more than 0.035. The same control found 95 independent samples at Fuji. Both sections retain legitimate terrain projections. An independent RYU control staged the car 9 m beyond the road edge, on the terrain. Hiding only its opaque body caster yielded 2,391 Fuji and 175 Touge off-road receiver samples with a clear view, a physical ray through its body and a luminance change above 0.035. The nearby kerb pose at Fuji produced no positive body witnesses under that criterion. [Fuji body control](v0165-task-c-evidence/diagnosis/outside-fuji-car.webp) · [Touge body control](v0165-task-c-evidence/diagnosis/outside-touge-car.webp)

The two exact locations from the owner’s recording could not be identified from the published report. The originals were requested. [Fuji barrier and control](v0165-task-c-evidence/diagnosis/outside-fuji.webp) · [Fuji log](v0165-task-c-evidence/diagnosis/fuji-wall.log) · [Touge barrier on, control and difference](v0165-task-c-evidence/diagnosis/outside-wall.webp)

## Reproduction

Use Godot 4.7.2 on a rendering GL Compatibility display. The local host was Debian 13 x86-64, Mesa 25.0.7 llvmpipe, Xorg dummy, four CPU cores and no hardware DRI device. Use isolated XDG data, config and cache directories. These tools select a developer profile and save a generated test track. The baseline uses explicit HIGH and 4096 submitted, trees on, native render scale and frozen vegetation sway and cloud drift. Fuji uses its bundled Pro circuit at arc 822.019679 m. Touge uses the repository's generated seed-1 Club circuit at arc 942.657099 m.

```sh
godot --headless --editor --path game --import
godot --headless --path game --script res://tests/task_c_arch_rays.gd
OUT_DIR=/tmp/nw-road godot --path game --audio-driver Dummy --rendering-driver opengl3 --resolution 540x960 --fixed-fps 60 --script res://tests/task_c_road_probe.gd
OUT_DIR=/tmp/nw-ryu godot --path game --audio-driver Dummy --rendering-driver opengl3 --resolution 540x960 --fixed-fps 60 --script res://tests/task_c_caster_probe.gd
TRACK=fuji CAR=blue OUT_DIR=/tmp/nw-fuji-blue godot --path game --audio-driver Dummy --rendering-driver opengl3 --resolution 384x640 --disable-vsync --fixed-fps 60 --script res://tests/task_c_shadow_capture.gd
```

Repeat the last command for both tracks and each of blue, white and e30, with separate output directories. CROSS_MOTION=1 exchanges the yaw and driving camera assignments. The motion replay advances the driving model at 240 Hz with 3 or 30 m/s entry speed and takes twelve camera samples at 12 Hz. The primary timings use 24 stationary intervals after warmup and exclude readbacks. They characterize this software host. Its timings cannot establish the Android performance budget. [QA reference matrix](v0165-task-c-evidence/baseline/measurements.csv) · [Fuji reference motion](v0165-task-c-evidence/baseline/fuji-motion.mp4) · [Touge reference motion](v0165-task-c-evidence/baseline/touge-motion.mp4)

## C1 capture coverage

The 4096 matrix covers 54 track, car, camera and preset combinations per primary stage. For every combination there are sixteen stationary headings and twelve frames at each of the two moving speeds across the primary and complementary runs. The complementary Task B and C1 sets matched all 1,638 recorded car/camera transforms, lens settings, speeds, cascade ranges and first splits. The primary QA reference and C1 matched their recorded station camera positions, preset rotations and framing in all 54 cases. At Fuji all eighteen Lada and E30 station images were byte-for-byte identical in RGB. At low sun on Touge the correction restores broad uphill tree projections for all three cars. The early primary C1 capture recorded the Task B parent revision with the C1 rendering changes present in the working tree. The complementary pass used the committed C1 revision. Headless import, eight foundation tests and 36 tool tests passed locally. GitHub foundation, Godot, desktop and Android build checks passed on the first C1 commit.

| 4096 evidence | Fuji Speedway Short | Touge Circuit |
| --- | --- | --- |
| C1 primary | [Motion](v0165-task-c-evidence/c1/fuji-motion.mp4) | [Motion](v0165-task-c-evidence/c1/touge-motion.mp4) |
| Before C1, complementary | [Motion](v0165-task-c-evidence/cross-base/fuji-motion.mp4) | [Motion](v0165-task-c-evidence/cross-base/touge-motion.mp4) |
| C1, complementary | [Motion](v0165-task-c-evidence/cross-c1/fuji-motion.mp4) | [Motion](v0165-task-c-evidence/cross-c1/touge-motion.mp4) |

[54 matched station differences](v0165-task-c-evidence/c1/matched-stations.csv) · [C1 measurements](v0165-task-c-evidence/c1/measurements.csv) · [C1 native logs, poses, frame intervals and hashes](v0165-task-c-evidence/c1/logs)

## C2 · Owner-selected elevations

C1 verification ended at `ae756460583366e21b2a7a8efcd2d7e1b45024f3`. C2 followed in `c897645bb406cbd43095fbfa7a2d5639e2b05d01`. A source comparison against C1 found exactly two changed production literals. Dawn went from 10° to 25° at azimuth +38°. Golden Hour went from 17° to 30° at azimuth −64°. DAY remains 45° at −50°, and NIGHT retains its 48° light at −21° and disabled directional shadows. The live Park regression switches through all four and checks each light’s physical direction. Light colours, energies, environment resources, fog, sky settings and materials retain their C1 values.

| Matched C1 → C2 captures | Fuji Speedway Short | Touge Circuit |
| --- | --- | --- |
| Stationary TOP and CHASE at both elevations | [Before and after](v0165-task-c-evidence/angles/fuji-stills.webp) | [Before and after](v0165-task-c-evidence/angles/touge-stills.webp) |
| Stationary yaw, slow CHASE and fast CHASE / CHASE CLOSE | [Paired motion](v0165-task-c-evidence/angles/fuji-matched.mp4) | [Paired motion](v0165-task-c-evidence/angles/touge-matched.mp4) |

The [24 original native PNGs](v0165-task-c-evidence/angles/native-stills) contain the full 384 × 640 TOP, CHASE and CHASE CLOSE views at both elevations on both tracks.

**Length and scene depth.** On a flat receiver, one metre of caster height projects 5.67 → 2.14 m at Dawn and 3.27 → 1.73 m at Golden Hour. The actual receiver, road camber and occluding geometry affect the visible tip. In the kerb captures, the median down-sun tip of the car-only mask moved inward by 35.8 native pixels at Fuji and 42.0 at Touge at Dawn across sixteen headings. The Golden Hour kerb medians were +0.22 and −0.01 px. These kerb measurements alone cannot demonstrate a Golden Hour length reduction. The paired Touge images show the large foreground tree bands receding off the road at the raised elevations. The nearer trees and the mountain remain distinguishable, and the cool Dawn and warm evening palettes remain visible. The physical change in the incidence of light alters the brightness of slopes. [Kerb shadow-tip measurements](v0165-task-c-evidence/angles/projected-tip.csv)

**Road-centre control.** With the same RYU, lens, light azimuths and track stations, the vehicle was moved from the kerb to the road centre. At Fuji the median tip moved inward by 35.0 px at Dawn and 16.5 px at Golden Hour. At Touge it moved by 44.2 and 17.0 px. All 64 combinations of track, preset and heading shortened. The upper rows show rendered crops and the lower rows isolate the car’s contribution by disabling only its shadow casters for the control. Set `ROAD_CENTRE=1` for this capture and pass `--road-centre` to the comparison tool. [Fuji paired body masks](v0165-task-c-evidence/angles/centre/fuji-body-masks.webp) · [Touge paired body masks](v0165-task-c-evidence/angles/centre/touge-body-masks.webp) · [All road-centre headings](v0165-task-c-evidence/angles/centre/projected-tip.csv)

Across all three cars, the full C1/C2 capture manifests matched 1,494 camera/vehicle poses and associated camera and cascade settings. All 498 DAY PNGs, including moving, rotating and caster-control frames, were byte-identical. [All six comparisons](v0165-task-c-evidence/angles/matrix-controls.csv)

**Edges and continuity.** At 384 × 640, the median 80%–20% edge transition at Fuji measured 2.55 → 2.41 px at Dawn and 2.00 → 2.12 px at Golden Hour. Touge measured 2.74 → 2.43 px and 1.89 → 2.16 px respectively. These are paired-scene measurements of real visible edges with stable luminance plateaus; different silhouettes yield different numbers of accepted samples. Every heading retained a measurable car-only mask. The dedicated cedar regression keeps the original 17° light, so that the angle change cannot conceal the C1 defect. [Transition widths and sample counts](v0165-task-c-evidence/angles/edge-width.csv) · [Measurement source](../../../tools/task_c_compare_captures.py)

Run `python3 tools/task_c_compare_captures.py /path/to/c1 /path/to/c2 /path/to/results` on matched raw capture roots. The script verifies the RYU poses, compares DAY screenshots and measures the projected 98th percentile and edge transitions. Native samples, logs and stills for the other two cars are in the [C2 matrix](v0165-task-c-evidence/c2).

## Dependency rehearsal

Task B #100 and UI foundation #95 both target the v0.1.64 QA reference. Task C #101 targets B. The creative and gameplay UI PRs #98 and #99 both target #95. A disposable checkout combined #98 (`bcb6cc37`) and #99 (`c876eaba`) over #95 (`650760cd`), followed by B and C2. Two conflicts needed an explicit resolution.

* In `tools/test_qa_runtime_ocr.py`, preserve both the #98 exit-during-retry check and #99’s delayed scene transition. The combined fixture accepts both arguments, blocks scheduling when exit-during-retry is active and retains both tests.
* In `docs/DEVELOPER_MODE.md`, retain the #98 menu location **Developer > Graphics > Render Quality** and Task B’s verified application-session LAB semantics. Leaving and re-entering a race retains LAB. Restarting the app restores AUTO.

There were no conflicts in the production rendering files. On the disposable combined sources all 27 OCR tests, pinned Godot import, the RYU ray regression and the live production lighting test passed. The local rehearsal did not update any integration branch. Recheck heads when preparing the single owner-approved QA candidate and run the complete platform suite on that candidate. [Rehearsal logs](v0165-task-c-evidence/integration)

## Performance and owner acceptance

The native observer recorded a complete 4096 × 4096 D16 directional framebuffer in all six C1 and six C2 primary runs. Mesa selected 4× multisampling for the requested 2× mode. The matrix has 24 stationary samples per view. Other capture processes shared the host for parts of the matrix, so use the following isolated gameplay measurements to compare costs. Task B’s 8192/16384 qualifications missed the 33.3 ms limit on this software adapter. No larger production atlas qualified. [Native GL record](v0165-task-c-evidence/c2/logs/fuji-blue.log) · [Task B qualification evidence](v0165-task-b-hardware-quality-lab.md)

The normal race physics, input, collisions and camera callbacks ran at fixed 60 Hz simulation, with wall time measured uncapped after eight warm-up frames and without readbacks during the sample. The RYU entered Fuji TOP at 3 m/s under Dawn and Touge CHASE at 30 m/s under Golden Hour. The 4096 native HIGH profile ran at 384 × 640. For each track two 60-frame runs per stage were ordered B, C1, C2, C2, C1, B, with no competing game or capture process. The six trajectories per track agreed within 1 cm and recorded zero collisions. FPS is frames divided by elapsed wall time. The software GPU timer reports driver work on the CPU. It cannot measure handset GPU time, power or thermal behavior.

| Circuit | Stage | FPS | Median ms | p95 ms | Visible draws (range) | Median shadow primitives | Median engine GPU ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fuji | B | 6.44 | 143.4 | 223.7 | 89–91 | 91,816 | 128.3 |
| Fuji | C1 | 6.76 | 143.7 | 169.6 | 89–91 | 103,444 | 130.2 |
| Fuji | C2 | 6.22 | 154.3 | 237.5 | 82–84 | 96,074 | 137.6 |
| Touge | B | 4.96 | 183.9 | 323.1 | 171–176 | 107,964 | 164.4 |
| Touge | C1 | 5.26 | 180.3 | 251.1 | 171–176 | 99,292 | 164.2 |
| Touge | C2 | 5.09 | 174.2 | 298.9 | 162–166 | 94,420 | 158.9 |

At fixed old angles, C1 kept the visible draw range stable on both routes. Its median shadow primitives increased by 11,628 on Fuji TOP and decreased by 8,672 in Touge CHASE relative to B. The C2 Fuji median wall frame was 10.6 ms slower than C1, while Touge was 6.1 ms faster. P95 increased on both from C1 to C2. The run-to-run timing spread is substantial on this software host. Two of the twelve completed runs (B and C2 on Fuji) reported two resources still in use during Godot shutdown after their last timing sample and screenshot. A follow-up Fuji run explicitly freed the race scene after sampling and exited cleanly. [Teardown rerun](v0165-task-c-evidence/checks/drive-teardown.log)

**FAIL** against the 33.3 ms wall-frame budget on llvmpipe. **NOT RUN** on physical Android, a hardware GPU or an Android emulator. Local hardware acceleration and an attached handset were unavailable. The PR’s Android check builds the candidate. Device acceptance still needs a physical 4096 replay of each circuit, a sustained performance check and the owner’s original two out-of-track locations. [Per-run FPS, frame times and draw statistics](v0165-task-c-evidence/drive/gameplay.csv) · [Raw frame records and engine logs](v0165-task-c-evidence/drive) · [Stationary C2 matrix](v0165-task-c-evidence/c2/measurements.csv)

To repeat the driving checks, use the same XDG isolation, native resolution, fixed simulation cadence and graphics flags as the capture command, and replace the script with `res://tests/task_c_drive.gd`. Set `TRACK=fuji` or `TRACK=touge`. The harness records 60 intervals per process in `OUT_DIR/drive.json`. Owner QA should check the uphill Touge cedar through the chase handover, the Fuji roof during a stationary yaw, the open underside at both approved elevations and the location of any suspected detached off-road shadow.
