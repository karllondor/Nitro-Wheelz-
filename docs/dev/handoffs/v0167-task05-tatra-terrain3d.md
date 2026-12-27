# Task 05 · TATRA 2 3D

**Decision. Keep the prototype in its separate laboratory. Production integration is NO-GO.** Linux x86-64 and Windows x64 with ANGLE/D3D11 pass the functional lab gate. Terrain3D adds draw calls on both desktops and increases peak memory and load time on Linux. The Web trial is slower at the same pose and resolution. Android still needs a target-device run.

Issue [#112](https://github.com/karllondor/Nitro-Wheelz-/issues/112) · Draft [PR #115](https://github.com/karllondor/Nitro-Wheelz-/pull/115) · Branch `experiment/v0167-terrain3d-tatra` · Target `integration/v0167-cinematic-environment-qa`.

Dispatch base `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0` includes QA `84637c852740b5c3f50bee6a7d788e3371ace203` and both historical #106/#107 heads. The first two Linux pairs and unsigned APK comparison used `760b7bc002c71a472dda1284d48445b3d049a143`. Windows ANGLE and the Web selector-return fix were first tested at `6ab519407622651e980283d8cd3b4fec1ab0a9b4`. Final implementation `6eae51d30ee9dd7b41fbff59a53f3c05f078ba3e` passed a fresh Linux A/B rebuild and the Windows and Android qualification workflow. Executor was Codex, GPT-6 family. Dispatch requested Astra / Extra High. The session did not expose the serving variant or effort setting.

## What is playable

The selector launches the existing Tatry terrain backend or **TATRA 2 3D**. It uses a staged game outside `game/` and a separate desktop save directory. Both choices run the production race, input, handling, asphalt, barriers, CLASSIC scenery, red Lada, Chase camera, DAY and Standard graphics. The native variant uses Terrain3D for ground rendering and native terrain ray collisions. Road and bridge heights for the car still come from the shared production road solver.

The checked-in game has the `pl_tatry` landscape and the existing seed 1 / layout 11 regression recipe. Its track catalog has no fixed Tatry circuit. The duplicate fixture freezes that recipe with ID `gen_11`, including its tiles, coordinates and road elevations. Both Linux and Web traces match the same fixture SHA-256 `e16ca20b56cf64af2760bd0b290aaa81117cbb30bb943f1dab771632ef0a0537` and pose SHA-256 `e9d646a29722420ddc3e94ef49f714e3d56897f281da607c027df14c5b566e2d`. The car travelled 32.296 m in the timed drive.

The original game, protected art, shared catalog, settings, save schema and release identity have zero source diff from the dispatch base. An original-only build still runs the same saved circuit. The integration proposal exposes `tatra_terrain3d_lab` as an external, opt-in lab entry after target qualification. It requires no native library in the standard game. [Setup, controls and adapter contract](../../../labs/tatra_terrain3d/README.md)

[Playable lab selector](evidence/v0167-task05/selector.png)

## Platform qualification

| Target | Export | Runtime evidence | Decision |
|---|---|---|---|
| Linux x86-64 | PASS, 4.7.2 release plus upstream .so | PASS, native Linux executable on Mesa llvmpipe. Both variants drove and produced matched captures. Physical GPU performance NOT RUN. | GO for the standalone lab. NO-GO for production. |
| Android ARM64 | PASS, unsigned release-template inspection | PASS on API 35/36 x86-64 emulators. Both installed and ran ARM64-only builds using the guest's native bridge. Physical ARM64 phone NOT RUN. | NO-GO. Capture the same A/B on a target phone with sustained frame times and memory before enabling a selectable device entry. |
| Web wasm32 | PASS, independent non-threaded release with dynamic linking. Original-only uses the ordinary Web template. | PASS for driving, geometry and return to the selector on Chromium 156.0.8078.79, WebGL2/SwiftShader. Hardware browser NOT RUN. | NO-GO. The native variant reached 1.62 FPS on the final run versus 3.04 for the original. Hardware browser qualification is outstanding. |
| Windows x86-64 | PASS, PE32+ executable and release DLL | PASS on Windows Server 2022, ANGLE/D3D11 and Microsoft Basic Render Driver. Native WGL failed window creation for both variants. Physical GPU NOT RUN. | GO for the standalone lab with `--rendering-driver opengl3_angle`. NO-GO for native WGL and production. |

### Matched Linux evidence

![Original and Terrain3D, matched chase and circuit overview](evidence/v0167-task05/linux-comparison.png)

Each column shows the same car and camera transform. The native treatment shows brighter green ground and sharper light/dark separation on slopes. The road, kerbs, car and trackside placements align. The default Terrain3D material transfers the original terrain palette. The original ground shader's detail and granite strata still differ. The two rows exercise a close chase and the six-level clipmap from a distant viewpoint. No transition-in-motion visual sign-off was made.

Linux x86-64, AMD EPYC 9V74 VM, Mesa 25.0.7 llvmpipe LLVM 19.1.7, OpenGL 4.5 Compatibility, X11 dummy display. Each release process used 640×360, 1× scale, MSAA off, 30 warm-up and 120 measured frames. Each render advances two 120 Hz driving ticks. Frame times are monotonic wall-clock differences between draw-completion callbacks. FPS is measured frames divided by elapsed sample time. RSS is the process high-water mark sampled through `/proc` and includes initialization. Generation/load starts at selection and ends after the race and optional native conversion are ready. File staging and application boot are outside that timer.

| Run order | Backend | p50 / p95 ms | FPS | Peak RSS MiB | Generation/load ms | Native conversion ms | Draw calls / primitives, median |
|---|---|---:|---:|---:|---:|---:|---:|
| A then B | Original | 87.96 / 97.57 | 11.27 | 680.5 | 2,298 | — | 295 / 259,951 |
| A then B | Terrain3D | 91.83 / 109.76 | 10.61 | 728.6 | 2,643 | 606 | 345 / 254,663 |
| B then A | Terrain3D | 88.89 / 101.16 | 10.97 | 721.8 | 2,721 | 650 | 345 / 254,663 |
| B then A | Original | 87.95 / 102.56 | 11.12 | 681.9 | 2,152 | — | 295 / 259,951 |
| A then B, final rebuild | Original | 90.14 / 110.53 | 10.80 | 686.1 | 2,109 | — | 295 / 259,951 |
| A then B, final rebuild | Terrain3D | 86.74 / 97.85 | 11.32 | 728.6 | 2,521 | 590 | 345 / 254,663 |

For the 1% low, the reciprocal of the mean of the slowest two frames gives 9.31/6.67 FPS for original/native in the first pair, 8.32/6.77 FPS in the reversed pair and 6.94/7.44 FPS in the final rebuild. With 120 measured frames this statistic describes only two frames per run. Frame-time ordering varied across the three pairs.

Terrain3D added 50 median draw calls, 40–48 MiB peak RSS and 0.35–0.57 s of selection-to-drive time. The staged conversion first builds the existing terrain and scenery, then imports the field and retires only the original ground meshes in that run. These measurements apply to that prototype architecture. Both executables reported resources still in use during process shutdown. Repeated-load leak rate and physical GPU/VRAM were not measured. [Raw Linux samples and effective settings](evidence/v0167-task05/linux.json)

### Geometry and materials

- PASS. All 23,829 original 8 m elevation vertices matched exactly after import. The 2 m bilinear subdivision fits the original cut/fill surface. At all 816 centreline samples, real terrain-only physics rays hit, with a maximum 0.106 m difference from the original bilinear sampler and 0 m measured penetration above the road. Maximum sampled road grade was 6.44%. Car-to-road error was 0 m in the 300-tick drive.
- PASS. A control using the original 8 m spacing measured up to 1.724 m of off-grid collider error. Subdivision reduced that error; five exact centreline rays still missed with the upstream quarter-turn transforms. Using the mathematically exact quarter-turn basis for the native full-region shapes recovered all five. The benchmark probes the original coordinates directly.
- PASS. The detailed bounds use 36 regions, 128×128 vertices each, six geometry LODs, a 64-region shader budget, and control-map holes outside the source field. An off-road hole probe hit solid ground, opened an 8 m square, measured a miss, restored the square and recovered the same hit height within 5 mm. That demonstrates a single heightfield opening. A tunnel shell, roof or secondary road deck would need separate geometry. Debug Godot emitted a non-finite normal warning on hole rays even when the hit result was correctly empty.

### Android and Web

Android packaging used the Godot 4.7.2 release template, Android build-tools 35.0.0, target API 36 and minimum API 24. APK sizes were **64,663,298 bytes original** and **67,448,619 bytes native**, a **2,785,321-byte increase**. Both passed 16 KiB ZIP alignment. The native ELF identifies AArch64, Android 24, NDK r28b and 0x4000 LOAD alignment. Both APKs contain the required `libc++_shared.so`. The B package includes the expected Terrain3D library and both MIT notices. APKs were unsigned, retained locally for inspection and excluded from the PR and workflow artifacts. [Archive, binary digests and APK inventory](evidence/v0167-task05/dependency-inventory.json)

The hosted Android trials booted fresh Google APIs x86-64 guests and forced installation of the ARM64 ABI. Both guests reported `libndk_translation.so`; both games reported `arm64`. Each runner signed its two local trial APKs with an ephemeral key, then uninstalled each lane after the drive. The artifacts contain text diagnostics only. On the first instrumented pass the native variants reached 3.79 FPS on API 35 and 3.87 FPS on API 36, against 4.19 and 4.43 FPS for the originals. Both native runs passed all 816 rays. A 1 KiB Android log-line limit truncated the trailing fields and broke the first comparison parser. [First API 35 record](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47531158286/job/145708427899) · [First API 36 record](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47531158286/job/145708427953)

The final trials reconstructed the full report from shorter log records. Both pairs passed the fixture, pose, camera and quality comparisons at 480×854 portrait on the Android Emulator OpenGL ES Translator with SwiftShader. Both native runs passed the 816 rays and reversible opening. PSS is the maximum sampled Android proportional set size. The original ran first on each fresh guest, so shared shader cache warm-up affects the load comparison. [Full Android results and runner links](evidence/v0167-task05/android.json)

| Android guest | Backend | p50 / p95 ms | FPS | Peak sampled PSS MiB | Load / native conversion s | Median draws |
|---|---|---:|---:|---:|---:|---:|
| API 35 | Original | 314.5 / 412.7 | 3.05 | 517.1 | 59.61 / — | 217 |
| API 35 | Terrain3D | 372.3 / 414.0 | 2.63 | 667.3 | 33.44 / 2.74 | 229 |
| API 36 | Original | 311.9 / 377.1 | 3.12 | 474.2 | 66.56 / — | 217 |
| API 36 | Terrain3D | 371.7 / 420.7 | 2.64 | 620.8 | 33.43 / 2.28 | 229 |

The independent Web trial used a fresh Chromium context for each lane, the same 640×360 canvas and the same 30/120-frame interval. Original reached 3.02 FPS, 309.2/427.5 ms p50/p95, 7.759 s load, and 309 median draws. Terrain3D reached 1.70 FPS, 586.8/664.4 ms, 9.342 s load including 1.356 s conversion, and 359 median draws. Both completed the same trace; the native hole and ray probes passed. No request failed. Browser-process RSS was not collected. [Web results and page errors](evidence/v0167-task05/web.json)

Both initial benchmark exits triggered an audio `currentTime` exception while Godot shut down. The Web benchmark now returns to the live selector. A simultaneous stock browser test exhausted the first 240-second native watchdog during retesting. Repeating both exports with the renderer to themselves passed with zero page errors, zero failed requests and matching traces. On that final run the original measured 319.8/417.0 ms p50/p95 and Terrain3D measured 605.9/726.5 ms. [Final browser A/B](evidence/v0167-task05/web-return.json)

### Windows

The first driver attempt detected native OpenGL 4.6 via Mesa llvmpipe, then Godot failed to create its Windows GL window in both exports. Godot's bundled ANGLE/D3D11 Compatibility driver rendered both release executables on Microsoft Basic Render Driver. The native pair matched the Linux pose checksum, all 816 terrain rays and the hole open/restore check. [Native WGL diagnostic](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47529348836/job/145702835706) · [Passing Windows A/B and captures](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47530765413/job/145707215308)

The original measured 42.33/151.49 ms p50/p95, 19.39 FPS and 295 median draw calls. Terrain3D measured 45.75/190.22 ms, 15.86 FPS and 345 calls. The original loaded in 17.26 s on the first invocation. Terrain3D ran second, loading in 1.75 s with 508 ms of native conversion. Process order and shared shader caches limit interpretation of the Windows load times. [Raw Windows frames and settings](evidence/v0167-task05/windows.json)

The default-gated Windows build repeated the drive without `--qualify`. Original/native sampled process peak working sets were 674.4/716.8 MiB. Median frames were 44.91/45.96 ms and p95 was 167.36/192.80 ms. The two selector checks and both rendered exports passed. [Windows gate verification](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47531158286/job/145708427795)

## Acceptance and rollback

| Check | Result |
|---|---|
| Linux release A/B, launch by selector, missing-addon unavailable message and return to lab | PASS |
| Regenerate frozen fixture byte-for-byte with Godot 4.7.2; reject wrong archive digest | PASS |
| Original production save before and after physically detaching the staged addon | PASS. Stock `game/` drove 21.354 m each time. The save SHA-256 remained identical and `ClassDB` contained no Terrain3D. |
| Foundation negative controls and protected-art comparison | PASS. Nine Python tests and comparisons against both dispatch base and trusted main `59d2cb4`. |
| Independent stock production Web export without Terrain3D | PASS. The ordinary release template drove with keyboard input, cycled three cameras, exercised restart, garage, lighting and pause, and passed the 800×600 resize checks in Chromium. [Stock browser QA output](evidence/v0167-task05/stock-web.json) |
| Pinned import/smoke and production regression suite | PASS across two runs. The first run stopped at the audio refill assertion. The isolated rerun and the remainder of the suite passed, including two-process LAN. |
| Physical GPU, real phone, mobile thermals and long-run memory | NOT RUN |

The dependency is fetched only by `labs/tatra_terrain3d/stage.py`, which verifies the upstream release digest and admits only runtime components. MIT notices, pinned upstream source and godot-cpp commit are documented in the lab README. The runtime binary depends on libc/libm on Linux, KERNEL32/msvcrt on Windows, and the NDK runtime/libm/libdl/libc on Android. No Terrain3D resource belongs to the production Godot import tree. Removing the staged lab leaves both the original game and its save data independently usable.

The first production audio assertion measured a refill of 848 frames while rendering trials were active. The standalone rerun passed the fixed-block and refill budgets. The local regression record includes the initial failure and both subsequent passes. [Check output](evidence/v0167-task05/checks.txt)

Changes are confined to `labs/tatra_terrain3d/` (stager, selector, adapter, frozen fixture, licences and tests), `.github/workflows/tatra-terrain3d-lab.yml`, this handoff and `docs/dev/handoffs/evidence/v0167-task05/`. The game-dev CLI was unavailable on this host. Captures, timings and collision results came from the pinned Godot executable and release templates. [Complete file list](https://github.com/karllondor/Nitro-Wheelz-/pull/115/files)
