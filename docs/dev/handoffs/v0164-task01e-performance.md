# Task 01E · Factory Lada shadow workload

At the Touge kerb in CHASE / GOLDEN HOUR, a GL trace counted **103,762 → 96,052 triangles** submitted to the directional atlas per stationary frame, a **7.4% reduction**. Both revisions issued 56 atlas draws across two cascades. All **70 native-resolution race images** matched byte for byte, including close chase, nine 4 cm poses and the end of each driven sequence. Frame intervals varied by view and repetition. Physical GPU speedup remains unverified. [Raw trace](v0164-task01e-evidence/raw/scale-1/) · [Image index](v0164-task01e-evidence/frames.json)

![Full-size crops enlarged three times. Top row shows the rendered kerb. Bottom row isolates the car’s cast shadow, including self-shadow, at the same exposure.](v0164-task01e-evidence/touge-shadow-comparison.png)

## What the car submits

The normal white Lada and its four wheels account for 48,296 full-detail caster triangles at the current seed-1 Touge start. With tree shadows off the census is 48,296 / 57,800 (83.6%). With them on it is 48,296 / 153,552 (31.5%). The earlier 01A estimate was about 75%. These scene counts include geometry outside the view and precede material rejection, LOD selection and cascade overlap. The subsequent per-frame measurements use tree shadows **on**. [Off/on manifests and logs](v0164-task01e-evidence/raw/census/) · [01A census](v0163-task01-rendering.md)

The red and white Ladas share a visible mesh. Its paint and atlas vertex shaders collapse vertices belonging to the other variant to the origin. Compatibility still submits their indices to each shadow cascade. The glass material uses alpha blending with no depth prepass. In the pinned GLES3 renderer that surface has no shadow pass. The factory vertex shaders also prevent Godot from substituting the ordinary imported `ArrayMesh.shadow_mesh`. [Factory shaders](../../../game/assets/shaders/nitro_car_atlas.gdshader) · [Godot GLES3 surface classification](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/rasterizer_scene_gles3.cpp#L255)

The bake applies the same variant operation to the actual imported positions, welds equal positions, then removes index triples with coincident vertices. It repeats this for every imported LOD and retains the switching distances, winding and per-surface culling. The original triangles inside the cabin still cast. At highest detail the body proxy contains **20,246 white**, **28,344 red**, or **17,906 split-bumper white** triangles. The regression test compares every surviving triangle against the current import at every level. [Bake](../../../tools/task01e_bake_shadow.gd) · [Geometry test](../../../game/tests/task01e_shadow_proxy_test.gd)

The vehicle loads its corresponding mesh and attaches one shadow-only child under the body. Both the ordinary car and the Park split model keep their wheel roll, steering, independent bumpers and soft contact plane. Park debris uses the same separate bumper geometry as before. Colour rendering still uses the original body and materials. The other factory cars and the two procedural car implementations follow their existing paths. [Vehicle integration](../../../game/scripts/vehicles/glb_car.gd) · [Factory catalogue](../../../game/scripts/vehicles/car_catalog.gd)

I rejected the **1,948-triangle** white body prototype. Using the coarsest authored geometry at all distances shortened the kerb shadow and altered self-shadow. The no-car-shadow control matched exactly. With the car casting, 1,887 pixels changed, isolated shadow mass fell **10.6%**, and overlap at an eight-level mean RGB threshold fell to **0.891**. Keeping each authored LOD restored **1.000** overlap across all 26 paired native poses. The rejected one-view process also reported resources in use on shutdown. Its log is included. [Rejected experiment](v0164-task01e-evidence/coarse/shadows.csv) · [Matched pose metrics](v0164-task01e-evidence/shadows.csv) · [4 cm sequence](v0164-task01e-evidence/touge-motion.webp)

## Race matrix

Godot 4.7.2.stable.official.ed1daf0bf, Debian 13 x86-64, Xorg dummy display, OpenGL 4.5 Core / Compatibility, Mesa 25.0.7 llvmpipe (LLVM 19.1.7, 256 bit). The cloud machine exposed an Intel Xeon Platinum 8370C, five logical CPUs and a four-CPU cgroup quota. Mesa used four worker threads. Host scheduling, clock frequency, power state and other tenants were uncontrolled. `--fixed-fps 60` fixed simulation time. The measured samples are real elapsed microseconds between completed render callbacks. Xorg reported that changing V-Sync was unsupported. The dedicated GL observation verified a complete 4096² D16 attachment (32 MiB nominal). Mesa supplied four samples for Godot’s 2× MSAA request. [GL observations and raw measurements](v0164-task01e-evidence/raw/scale-1/)

The scene matrix covers HIGH at native 960 × 540, stable track poses, DAY and GOLDEN HOUR, CHASE, TOP-DOWN and CHASE CLOSE. The generated Touge Club circuit uses seed 1 and station 942.657098650887 m. The bundled Fuji circuit uses 822.019679314659 m. Park uses the free-drive spawn. The scenario pauses autonomous race updates and freezes vegetation sway and cloud drift. Each driving sample advances the actual drive model four 1/240-second substeps from the same initial state, with 8 m/s starting speed, 65% throttle and 18% steering. It updates road height, steering, wheel roll and the race camera. All paired final positions and headings agree. Each batch has six settling frames and 24 timed intervals. Screenshots are taken outside the timed loops. P95 and p99 use nearest rank, so p99 is the longest of 24 intervals. [Capture harness](../../../game/tests/task01e_capture.gd) · [Raw base](v0164-task01e-evidence/raw/base/) · [Raw candidate](v0164-task01e-evidence/raw/candidate/)

The table gives the median of 18 per-view statistics for each workload. Times are milliseconds. The moving p95 and p99 increased in this pass even though the median fell. The candidate had a faster median in 13 of 18 stationary views and eight of 18 driving views. [36 paired rows](v0164-task01e-evidence/timings.csv)

| Workload | Median interval, base → candidate | P95, base → candidate | P99, base → candidate |
|---|---:|---:|---:|
| Stationary | 218.5 → 202.6 | 260.1 → 258.8 | 278.9 → 273.5 |
| Driving | 228.8 → 199.4 | 269.4 → 276.7 | 285.0 → 297.2 |

Each row below is one stationary view. Godot’s separate shadow draw counter reports zero on this backend. The GL trace above counts the actual calls. Godot counts some surfaces before checking whether their material participates in a pass, including glass. Across all 36 batches, visible primitive and draw-count medians matched. Shadow primitive medians fell by 406–15,884 per frame, depending on LOD and cascade coverage. The additional buffer raised the reported video-memory counter by **389,748 bytes** on the circuits and **351,378 bytes** in Park. Texture bytes matched. Physical GPU residency and GPU timings are unknown. [Counter samples and memory](v0164-task01e-evidence/timings.csv)

| Track and view | Visible draws | Visible primitives | Godot shadow primitives, base → candidate |
|---|---:|---:|---:|
| Touge · CHASE · GOLDEN HOUR | 200 | 164,838 | 103,994 → 96,052 |
| Touge · TOP-DOWN · DAY | 96 | 101,642 | 85,688 → 84,876 |
| Fuji · CHASE · GOLDEN HOUR | 146 | 198,410 | 137,476 → 129,534 |
| Park · CHASE · GOLDEN HOUR | 101 | 95,766 | 119,984 → 104,106 |
| Park · CHASE CLOSE · GOLDEN HOUR | 98 | 95,902 | 117,278 → 101,400 |

The current Touge forest adds 95,752 potential caster triangles in 154 MultiMesh batches covering 2,862 instances. Scenery groups instances by chunk and species for frustum and range culling. At the start, switching tree shadows on changed the visible draw counter from 160 to 178 and the shadow primitive counter from 61,108 to 85,712. A scene-wide merge would trade submissions for poorer culling. This experiment preserves the existing trees, batching and materials. [Forest implementation](../../../game/scripts/world/terrain/terrain_scenery.gd) · [Tree-on census](v0164-task01e-evidence/raw/census/trees-1-touge.json)

## Timing repeats and image scaling

For the separate traced Touge run I reversed the run order, candidate first. At native scale the stationary median went from 284.1 ms on the base to 339.6 ms on the candidate, reversing the 326.9 → 275.6 ms result in the main matrix. The driving repeat measured 287.4 → 286.1 ms. The shadow submission reduction repeated. These timings do not establish a consistent overall speedup.

For Fuji I repeated the two CHASE lighting presets in one loaded race, enabling exactly one of the original or proxy casters for each batch. Each arm ran twice with the starting arm reversed between presets. The pooled 48-interval stationary DAY median went from **304.6 → 314.5 ms** and the driving median from **307.9 → 363.7 ms**. In GOLDEN HOUR these were **274.8 → 264.7 ms** and **265.0 → 258.4 ms**. The DAY slowdown warrants a native-GPU check before promotion. [Ordered batch results](v0164-task01e-evidence/fuji-repeat.csv) · [Raw repeat](v0164-task01e-evidence/raw/fuji-repeat/)

The image-scale experiment holds HIGH lighting, CHASE / GOLDEN HOUR, atlas size, filtering and MSAA request fixed. A test-only viewport override changes the 3D buffer. The GL attachment observer confirmed 960 × 540, 1440 × 810 and 1920 × 1080 for 1×, 1.5× and 2×. The production LAB guard rejected llvmpipe with `real GPU not identified`. The 8192 and 16384 atlas workloads remain **NOT RUN** on this candidate. Production eligibility, fallback, persistence and the five menu selections are unchanged. [Production rejection](v0164-task01e-evidence/raw/lab-4096/base/driver.log) · [All five lifecycle checks](../../../game/tests/render_quality_test.gd)

| Test-only scale | Stationary median, base → candidate, ms | Driving median, base → candidate, ms | Paired lit and clear pixels |
|---|---:|---:|---|
| 1× | 284.1 → 339.6 | 287.4 → 286.1 | Identical |
| 1.5× | 455.6 → 407.6 | 455.6 → 403.0 | Identical |
| 2× | 572.3 → 564.7 | 674.0 → 574.7 | Identical |

Each scale has its own p95, p99 and raw samples. The GL observer adds logging, so compare within a row. Godot’s original native shadow count exceeded the traced total by 232 at this pose. The trace recorded 60,442 + 43,320 original triangles versus 52,732 + 43,320 candidate triangles, with 26 + 30 draws in both. Actual draw counts include instanced calls and triangle counts include instance multiplicity. [Native](v0164-task01e-evidence/scale-1/timings.csv) · [150%](v0164-task01e-evidence/scale-1.5/timings.csv) · [200%](v0164-task01e-evidence/scale-2.0/timings.csv) · [GLX instrument](v0164-task01e-evidence/shadow_draws.c)

## Integration and verification

The only modified production script is `game/scripts/vehicles/glb_car.gd`. Its three new resources live under the vehicle directory. The per-task files hold the bake, regressions, capture runners, images and measurements. The base is `86dc2808a9ccbd42da15fe44e669983481448b96`; the vehicle implementation is `4e56e4731cb78a5c266d019f88765bb7bdedb277`. One Codex agent (GPT-6, exact serving variant and reasoning effort unavailable) worked on `feat/v0164-task01e-performance` for `integration/v0164-rendering-qa`. This handoff makes no device acceptance claim for the owner’s moving-shadow report. [Dispatch](../dispatch/TASK-01E-PERFORMANCE.md) · [Issue 48](https://github.com/karllondor/Nitro-Wheelz-/issues/48) · [Owner phone evidence](https://github.com/karllondor/Nitro-Wheelz-/blob/659c8ebe2d93a33d203e60e36aab5602762f0683/docs/dev/qa/v0.1.59-shadow-seams/README.md)

**Coordinator QA patch.** The historical 01C and 01R developer capture scripts switch every car caster to OFF to obtain a clear frame. On a SHADOWS_ONLY mesh, OFF brings the geometry into the colour pass. The 01E capture hides the proxy during its clear frame. A coordinator patch gives both historical scripts the same treatment. On the candidate, the old 01C control differed from the reference by 3,003 pixels at the first pose. Its patched control matched exactly. The production race and the player-facing LAB modes need no integration hook. [QA-only patch](../integration/task01e-capture-controls.patch) · [Historical harness comparison](v0164-task01e-evidence/raw/legacy-controls/)

![Two Ladas in Park, detached bumper, wheel swap and white garage preview](v0164-task01e-evidence/park-and-garage.jpg)

| Verification | Result |
|---|---|
| Matched 4096 race renders | **PASS**. All 26 lit and 26 no-car-shadow frames plus 18 driving endpoints matched exactly. Nine adjacent Touge poses span 32 cm. |
| Park and garage | **PASS**. Both Ladas in one view, turned/rolling wheels, hanging and detached bumpers, moving debris and repair matched. All seven garage images matched, including wheel/paint changes and the other factory models. [Per-image differences](v0164-task01e-evidence/closeups.json) |
| 01B fixed-caster receivers | **PASS**. All 11 asphalt, paint, kerb, barrier and ground probes darkened on real software GL. [Probe log](v0164-task01e-evidence/raw/receiver/receiver.log) |
| Per-LOD geometry, fallback paths and assets | **PASS**. The geometry check passes on the candidate and fails on the base as expected. Eight foundation and 14 release-channel Python tests passed. The trusted-base asset comparison passed. [Check logs](v0164-task01e-evidence/checks/) |
| Pinned Godot suite | **PASS**. Import and all 84 headless specs ran, followed by the two-process race, Park and damage rounds. The suite includes all five LAB lifecycle checks, native image restoration and single-press pause navigation. The log retains the engine’s ObjectDB shutdown warnings. [Full local suite](v0164-task01e-evidence/checks/godot-suite.txt) |
| Extra X11 invocation of the headless render-quality spec | **FAIL on both base and candidate** with the same ten cascade-radius assertions during lens zoom at 960 × 540. Both X11 test processes also reported texture cleanup errors at exit. All five LAB options recorded their requested values and stayed at 4096 / native on this software adapter. The actual matched race images include both camera blends. [Base](v0164-task01e-evidence/checks/render-quality-x11-base.txt) · [Candidate](v0164-task01e-evidence/checks/render-quality-x11-candidate.txt) |
| Capture teardown | The main six race processes exited cleanly apart from the X11 V-Sync warning. Several short-lived capture processes reported resources in use after writing images, including the unchanged garage harness on both revisions. A verbose base Park capture identifies Ogg playback and the existing music resource. [Base verbose log](v0164-task01e-evidence/raw/damage-motion/base/park.log) |
| Device and release | **NOT RUN**. Physical Android, hardware GPU timings, 8K/16K allocations, Windows, browser and owner phone acceptance. The draft uses a CI-skip head commit because the repository’s pull-request workflow would build an APK. |

The 249 original captures are indexed with decoded-pixel hashes. Duplicate frames share lossless WebP storage. The raw measurements include the unsuccessful prototype, timing regressions and GL warnings. [Reproduction commands and evidence format](v0164-task01e-evidence/reproduce.md) · [Raw runs](v0164-task01e-evidence/raw/) · [Frame index](v0164-task01e-evidence/frames.json)
