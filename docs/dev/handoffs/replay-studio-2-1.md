# Replay Studio 2.1 · Cinematic Director

Branch `agent/replay-studio-2-1`, based on QA 0.1.69 at `634836da509bf833c24d3d9f1f8c7696a07d659c`. Related work includes #114, #16 and the optional Black Box service in #130/#131. Godot 4.7.2.

**CONTENT_PLAN** Capture a native portrait frame from the original race and its saved line at the same time and camera. Preserve evidence of the old smoke and tyre intersection, then show the corrected contact, alternate cars and a clean FPV shot on that line. Use a disposable player profile. Record exact media provenance and device limitations.

**WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Media Workflow 2.1. The initial v001 captures were staged locally before Drive delivery.

## Initial 2.1 checkpoint and compatibility

The implementation and focused regressions are at `fc94214a277a7b2c8bf2cf236f6fcf0da6458793`. It follows `9d7b2447fdf847bf93293e473c5bc05b99d1712f`. Work used the current QA branch in a dedicated worktree. Model identity available to the session was Codex, GPT-6 family. The precise serving variant was unavailable. Coordination was checked against #114, its integrated #118 implementation, the audio work and the #130/#131 Black Box draft. This checkpoint was first recorded locally and later incorporated into draft #140.

- Swapping replaces the display car, fitted wheels, garage material and livery selections, event-driven lamps and engine profile. A new synthesizer uses the take's RPM, throttle and other driving inputs. The paused player labels the selected engine as synthesized. Wrapping back restores the recorded cosmetics.
- The chassis uses the original pose stream and the director keeps its active shot. Wheel spin converts the recorded signed radius to each upright's radius. The original replay, results, records and skid ribbons remain independent of model choice.
- NWR v3 appends exact smoke transition times and optional signed wheel radius. v1/v2 use their original flags and model fitment. A changed catalog model opens with a notice. The existing layout hash and corrupt-file checks still apply.
- The HUD and Studio share safe-area coordinates and diagnostic rectangles. Each corner uses 27% of the safe width and 14% of the safe height. Visible controls receive the touch first. The player distinguishes taps from drags, multitouch, manual editing, photo preview and open menus. The diagnostics overlay uses the actual rectangles and is hidden for a photo.
- DRONE precomputes lateral position, heading, lead and bank from the recorded clock with 9° entry and 4° release thresholds. It resets at cuts and samples consistently on reverse seeks. A terrain and scenery query checks the camera and its near-plane footprint. Camera selection and AUTO include DRONE. The previous wide shot is retained.
- REPORT BUG uses the service installed by Black Box. The check with the actual #131 addon/autoload at `6f8de20be4e5a06f362704fb36c5505c2380f5c6` opened its existing review panel with the playhead paused at 5.0 s. No diagnostic report was submitted.

## Matched live and replay capture

Both full-quality runs used the production solo scene on `benchmark_oval`, seed 2201, the original red factory car, DAY, the same driver inputs and the same 57° camera transform. The framebuffer was 1080 × 1920 at native scale on the explicit ULTRA profile. The software renderer used the supported 4096 shadow atlas. Each pair includes a stopped live frame and the saved replay opened and sought to the same 5.000 s.

| Measurement | QA 0.1.69 | Replay Studio 2.1 |
| --- | --- | --- |
| Live / replay simulation | 36 particles per rear wheel for 1.15 s / 10 reconstructed puffs for 0.90 s | Shared native CPU particles, 36 per rear wheel for 1.15 s, common tint/alpha ramp, texture, spreading, size, billboarding and depth ordering |
| Wheel position and seek | Independent emitter offsets and replay FX model | Rear hubs from the selected fitted model. Recent smoke reconstructed from the recording clock before the seeked frame is shown. |
| Live inputs at 5.000 s | Drift −22.203566°, 9019.539 RPM, throttle 0.85, handbrake on, active slip and smoke | Same live values. Replay sample −22.203566°, 9019.539 RPM and throttle 0.85. The audio slip formula gives 0.60. The live test counted 39 emitting ticks. |
| Mean absolute RGB difference between live and replay | 59.69 on a 0–255 scale | 0.1154 in the same smoke region, source pixels x=50…599 and y=1250…1719 |

Small differences remain between 30 Hz recorded poses and 120 Hz live physics. Legacy smoke edges can only be reconstructed at their recorded cadence. The fixed camera images include both original source renders for independent inspection.

The road draws its asphalt 0.050 m above the physics reference. The old visual pivots used the lower reference, and the visual body suspension moved the wheels through the road. Each wheel now measures its tyre profile once and fits its upright to the rendered asphalt triangle at its actual hub. The contact calculation includes scale, camber, wheel dimensions and body pose. The live Park stunt suspension continues to own its multi-level contact.

Across three Oval laps, a baseline and a fresh recording had 2449 matching timestamps, positions, quaternions, spins, RPM, inputs for gas/brakes, speeds, drift values and flags. Marks, impacts and environmental visual streams were byte-identical. Visual steer differed by at most 0.0000001491 rad. Open-route duration was 56.667 s and three-lap duration was 81.575 s on both branches. The live handling model, solver, results and renderer settings were outside the implementation diff.

## Tests and limits

Native checks used Debian 13 x86_64, Godot 4.7.2, Mesa 25.0.7 GL Compatibility / llvmpipe. Godot Movie Writer rendered the cinematics at a fixed 30 fps. Offline render cadence is independent of real-time device performance.

| Check | Result |
| --- | --- |
| Car swap and resource lifetime | 35 swaps, five full rounds of seven. The original NWR hash and selected camera stayed stable. The native run held 174 nodes, 366 resources, 14 cached scenes and 17 converted materials. Tracked render memory stayed at 270,314,306 B on the final AUTO run. The explicit ULTRA session held 359,870,726 B. Warm static heap changed by 660 B between rounds two and five in both sessions. |
| Real tyre contact | Maximum distance of a visible tyre vertex from the asphalt plane at the lowest point was 1.186 mm across seven cars on the Oval and 0.938 mm on a 12% gradient with suspension pitch/roll. |
| Player and director | 106 native assertions passed at 405 × 720, including toolbar fit, simulated asymmetric safe insets, taps and swipes, seek, pause, camera changes, edited photo export and preservation. A 60 s AUTO pass at 30 samples/s had zero offscreen, obstructed or unscheduled cuts. Maximum within-shot step was 0.4064 m or 1.279°. A forced blocked shot selected an alternative. Additional fixtures cover left/right drift, straightening, stopped/reversing, barriers, bridge deck and a native MultiMesh tree. |
| Full-quality video | 1080 × 1920, 180 clean frames at exactly 30 fps, 6.000 s, stereo 48 kHz. Both the original 199 PNGs plus WAV and a lossless playable master are provided for each aspect. Decoding both masters produced the same pixel and audio sample hashes as their originals. |
| Full Godot suite | `bash tools/run_godot_checks.sh` exited 0. All 112 logged stages completed, including import, physics, rendering, controls and the replay suite. Two-process LAN scenarios for races, Park and ghost/damage completed with both host roles. The local archive contains the complete output in `qa/full2.log`. |
| Foundation | 9 Python tests passed. The protected-art and project validation passed against origin/main. |
| Platform acceptance | No physical Android, Android photo picker, mobile GPU frame-time, handset listening, Web download, Windows photo dialog or physical controller result is available. Linux native export was opened and decoded at 405 × 720 and 1080 × 1920. The ULTRA export retained the KITSUNE, 6.2 s playhead and edit mode. The phone remains the next acceptance pass. |

Verbose shutdown of the isolated native movie process reports the two `night_drift.ogg` stream resources also present in [prior native replay evidence](v0167-task02-replay/runtime.txt). The swap measurements above track live allocations over repeated swaps independently of that process-exit warning.

## Reproduction

1. Import `game/project.godot` with Godot 4.7.2 and use a disposable player profile. Run `REPLAY_TEST_TASK09=1 godot --headless --path game --script res://tests/replay/recording_test.gd` to make the actual open-route and three-lap fixtures.
2. Reuse the recording profile for `res://tests/replay/car_swap_test.gd` and `res://tests/replay/studio_test.tscn`. Set `REPLAY_SWAP_CAPTURE_DIR` to a fresh output directory for seven full-resolution ULTRA stills. The player test uses `REPLAY_CAPTURE_DIR` for native photo evidence.
3. Use `--resolution 1080x1920 --fixed-fps 30` and `--script res://tests/replay/capture_parity.gd` with a fresh profile and an empty `REPLAY_CAPTURE_DIR` to produce `live.png` and `replay.png`.
4. For the FPV source, enable `REPLAY_DIRECTOR_CLIP=1` and invoke `res://tests/replay/capture_montage.gd` on the Oval recording via Godot Movie Writer at 30 fps. Set the capture copy's project viewport to the desired 1080 × 1920 and supply `REPLAY_CAPTURE_DIR`. The capture log records the clean frame range.

**STORY** and **MANIFEST** are in the [Dev Log story](../../content-events/2026-12-07/task-replay-studio-2-1/fc94214a277a7b2c8bf2cf236f6fcf0da6458793/v001/STORY.md) and [media manifest](../../content-events/2026-12-07/task-replay-studio-2-1/fc94214a277a7b2c8bf2cf236f6fcf0da6458793/v001/manifest.json). The historical v001 **CONTENT_STATUS** was `WAITING_FOR_UPLOADER`. **DRIVE** targets the configured `01_STORIES` parent. **BRAKI** comprise the Drive file receipts, code review and phone acceptance. The local session handoff is `/workspace/replay-studio-2-1-dev-log.zip` for the original media and QA traces, plus `/workspace/replay-studio-2-1.bundle` for the branch. The uploader can transfer the complete package via this conversation.

## Coordinator follow-up, 7 December

**CONTENT_PLAN v002** Retain the original v001 captures. Add a real alternating drift, continuous FPV coverage, three cars on that recorded trajectory, and a matched wheel-contact comparison. Exercise the #135 race-only hold, #131 review, and #136 file format using their pinned implementations. Existing feature draft [#140](https://github.com/karllondor/Nitro-Wheelz-/pull/140) targets QA. Shared ownership and format allocation were posted on the draft before follow-up changes.

## Owner corrections · Cinematic Director 3.0

**CONTENT_PLAN** Preserve the earlier Shin Kawa transition and portrait originals. Render each of the nine AUTO perspectives and all six editable starter presets from repeatable replay timestamps. Record a continuous AUTO cut with HUD hidden. Verify native DOF per renderer and retain the Compatibility limitation in the evidence. Source starts at published draft #140 commit `48420c44e0726c89f92c3cb8fd69a63e05cb8975`. Private Drive delivery uses the existing story folder. Owner supplied v003 as the replacement. SHA-256 of the ZIP is `2120cc6ecce58d5de61ee8432a2f9dcfdda259ed97f47d53a9910dc9f43c8`. SHA-256 of `camera_selection.json` is `2a5bdd1fcdf7fbc6d8cf8748d5299d4941f9bd7c90cbe22bb3dad7a6f693aad0`. All thirteen reference images matched that manifest. The JPGs remain in the owner’s reference package.

**WORKFLOW_REF** `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, Media Workflow 2.1. Model in this session is GPT‑6.2‑Sol.

### Camera and Photo Pro

| AUTO order | Camera | Reference |
| --- | --- | --- |
| 01 | Trackside Approach / Follow | Existing first shot on a clear sightline |
| 02 | Aerial Establishing | 05 |
| 03 | Front Attack | 01 |
| 04 | Side Profile | 15 |
| 05 | High Rear 3/4 | 07 |
| 06 | Rear Drone | 06 |
| 07 | Graphic Overhead | 04 |
| 08 | Rear Hero | 16 |
| 09 | Front Drone | 02 |

Trackside establishes the venue. AUTO looks for cut points near changes in signed drift and gives impacts room to finish. It checks all eight corners of the subject's framing box and the sightline at recording cadence, with a safe replacement when the preferred shot is obstructed. Front Attack maintains a shallower car-relative angle and leaves road in the foreground. Front Drone flies ahead of the nose with drift-dependent lateral movement, lead, altitude, hover, damping and banking. Rear Drone uses the REF 06 neutral offset and keeps continuous reverse-travel behavior.

My Camera Presets seeds the six stable owner IDs from REF 03, 06, 08, 09, 12 and 14 into a versioned local collection. The user can apply, overwrite, rename, duplicate and remove entries. A persisted empty collection remains empty. Rear Cinematic — Static keeps a fixed car-relative pose and a tighter lens. The three asymmetric close-ups and the extreme wheel crop retain their authored composition as manual presets.

Photo Pro provides a paused playhead, car swap, Time of Day, exposure and Frame Lock. An exposure adjustment changes the replay camera's environment copy. Focal distance and DOF strength use native `CameraAttributesPractical`. `CameraAttributesPhysical` changes Camera3D’s effective FOV, near/far and aspect behavior and couples aperture to the physical exposure model. The native probe compared both projections and confirmed Practical retains framing. Compatibility shows its DOF limitation and retains exposure. The global renderer still follows the repository settings. Migration is tracked in #89.

Replay uses the recorded season and underlying format. Base QA has no Winter LAB renderer. In an isolated source tree pinned to #136, the real v4 fixture retained its snow state and original bytes after Car Swap, backward seek, forward seek, Frame Lock and Time of Day. The original lab’s v3 and v4 checks also passed. Cross-season look switching is pending the integrated Winter renderer. Recorded lighting and season metadata stay with the take.

### Measurements

| Probe | Observed result |
| --- | --- |
| AUTO in portrait | 1,800 samples on one Oval take. Zero offscreen subjects, blocked views or unscheduled cuts. A blocked first shot was replaced by Aerial Establishing. |
| Flight and replay | 35 car swaps, bounded memory, signed slides, stop/reverse recovery, deterministic seek and unmodified replay bytes in the desktop checks. |
| Presets and Frame Lock | 18 native Compatibility assertions and 16 headless assertions. Includes delete persistence after reopening, all six defaults, car/time/lens changes with Frame Lock and cancel restoration. |
| Native DOF | Desktop llvmpipe changed sampled red-channel intensity by 12.63/255 in Mobile and 14.77/255 in Forward+. Compatibility measured 0 for blur. Exposure changed the image on all three renderers. |
| Foundation | Nine Python tests and protected-art validation passed. |
| Device status | Physical Android / Vulkan, hardware desktop GPU, Web, Windows and Xbox remained NOT RUN during the owner correction. |

The existing replay format, tyre and smoke comparison in this handoff precede the camera correction. The extended 2.1 profile passed 113 logged Godot stages and the separate two-peer LAN cases. Its Wheel Ground Contact baseline measured up to 54.30 mm intersection across seven live/replay pairs. After the fix the largest measured contact gap at the paired Oval sample was 1.48 mm.

### Dev Log delivery

**CONTENT_STATUS** `READY_FOR_EDIT`. The verified v003 manifest covers 62 files. The full-quality source includes 1,216 native Movie Writer PNGs and the original WAV. The 1080 × 1920 viewing copy is 40.033 s at 30 fps with 1,201 clean frames and stereo 48 kHz audio. The movie starts on Trackside and reaches Front Drone at 34.73 s. The actual Oval cut uses three safe replacements where the scheduled angles are obstructed.

The final gallery contains nine native camera frames and six native preset frames. The capture worktree predates the final reverse-motion damping revision. The resulting eye positions for the captured Oval drone intervals were checked against the final code and differed by at most 0.001 mm.

- [Continuous AUTO film](https://drive.google.com/file/d/1yPCTg38aFsU5ST0HsLnIQyUdkpgkjMZm/view?usp=drivesdk) · [Nine camera views](https://drive.google.com/file/d/1UoKhOX-OCMiki40RuYKAtkHy-iaDTtCI/view?usp=drivesdk) · [Six owner presets](https://drive.google.com/file/d/1hPiINRIsjXhuBwL0mAWGmlNtrnv5gFIf/view?usp=drivesdk)
- [Three cars on one line](https://drive.google.com/file/d/1M7474D1FGsxbNYbX0wl99MaQcXUk_sY7/view?usp=drivesdk) · [Smoke comparison](https://drive.google.com/file/d/1AZrYuNdIvZpgzX80c2xauns533VnHeLc/view?usp=drivesdk) · [Wheel contact comparison](https://drive.google.com/file/d/1aWJsj2nEUKG86IalukiDCusZmRAVjGhc/view?usp=drivesdk)
- **STORY** [Dev Log story](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/dev-log-director-v003/docs/content-events/2026-12-08/task-replay-studio-2-1/d0121006ef4c89b2f165318014f630044ad642fa/v003/STORY.md) · **MANIFEST** [Verified source inventory](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/dev-log-director-v003/docs/content-events/2026-12-08/task-replay-studio-2-1/d0121006ef4c89b2f165318014f630044ad642fa/v003/manifest.json) · [Dev Log draft #152](https://github.com/karllondor/Nitro-Wheelz-/pull/152)
- **DRIVE** [Private evidence and editing originals](https://drive.google.com/drive/folders/1co4Uml38qk8Nb-R9p2TJMbGI8HNpNJ_N) · [QA logs](https://drive.google.com/file/d/1BoeBPxYF_hBLlUvmeD4Lqy_RxCBiBBfh/view?usp=drivesdk) · [Apply-checked integration diff against Winter #136](https://drive.google.com/file/d/1hqAw3cqsFCgT7jigrZE63vYTEyHJm02-/view)

**BRAKI** Physical Android and owner device acceptance. The cross-season control depends on the coordinated Winter integration. The gallery used the implementation at `d0121006ef4c89b2f165318014f630044ad642fa`. The final Compatibility lifecycle fix is `ae6c56063fa81cf16d7d469d2867bb8c3d950e4d` in [draft #140](https://github.com/karllondor/Nitro-Wheelz-/pull/140).

### Compatibility lifecycle follow-up

The hosted Godot gate exposed two unused slider nodes created before checking renderer support. Their retained theme resources produced a Dummy rendering texture leak at shutdown. The fix instantiates both sliders in the native DOF path. The integration, recording, player, car-swap, Photo Pro and storage checks were repeated with the runner's headless 60 Hz flags. The renderer cleanup error is absent from those logs. The updated #136 integration diff also passed the real Winter Photo Pro check. [First hosted run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48083586375)
