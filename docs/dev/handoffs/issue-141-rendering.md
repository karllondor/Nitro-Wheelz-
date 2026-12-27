# Rendering emergency investigation · #141

Owner brief on 7 December 2026. ASTRA / Codex. Base qa-channel v0.1.69 at 634836da509bf833c24d3d9f1f8c7696a07d659c. WORKFLOW_REF main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835, Dev Log 2.1.

CONTENT_PLAN — Capture the native framebuffer of the same road and car in race and Replay Studio under DAY, DAWN, GOLDEN HOUR and NIGHT. Hold the pose, weather phase and visible clouds constant while changing the depth projection. Retain the original Builder camera sweep and any matched candidate. Record the actual adapter, transitions, resource measurements, fault controls and outstanding owner evidence.

## Decision and scope

Android race and Replay Studio — **ROOT CAUSE UNCONFIRMED**. The owner reports simultaneous loss of asphalt, ground and paint while glass, HUD and parts of the shadows remain visible. A matched incident capture from the affected phone is missing. The editor has a separately reproduced depth error. This draft addresses that measured case. [Issue #141](https://github.com/karllondor/Nitro-Wheelz-/issues/141) · [Game draft #144](https://github.com/karllondor/Nitro-Wheelz-/pull/144)

The original checkout and earlier local validations contained older QA versions. Branches, stashes, worktrees and local rendering scripts were inspected. The existing capture fixture generates the track and holds the race pose, and Black Box supplies the endurance driver. Game changes use `agent/rendering-emergency-fix`. The APK and final branch have identical production game scripts and assets. Model assignment ASTRA, Codex/GPT-6, exact serving variant unknown.

## Track Builder

A generated terrain loop (seed 1, loop 7), the production perspective camera and a real orbit gesture gave seven repeatable poses. At 1080 × 1920, the 1,880 m and 1,900 m poses showed the wider, opaque compacted shoulder inside the asphalt silhouette. The asphalt rises 50 mm above the reference surface and the shoulder 18 mm. The editor capped the near plane at 4 m while the far plane was 9,000 m. With this projection the surfaces can resolve to the same depth value at overview distances.

| Native framebuffer, same geometry and camera orientation | 1,880 m | 1,900 m |
| --- | ---: | ---: |
| QA, 4 m near, shoulder pixels inside asphalt | 28 | 47 |
| QA, varying only near to 12 m | 0 | 0 |
| Candidate automatic near plane | 0 | 0 |
| Removing terrain or structures at either affected pose | 0 | 0 |

The mask requires the road colour at the centre and all four neighbouring pixels before testing occlusion. QA exited 1 and the candidate exited 0. The same road mesh RID survived all seven orbits with zero extra rebuilds. At the close 125 m orbit scenery occluded 7,580 pixels on QA. At the grazing angle some hillside occlusion remained. The broader grey surfaces described by the owner still need a matching pose or short recording.

The only production edit is `terrain_builder.gd::_apply_camera`. It scales the perspective near plane with distance squared to target a 16 mm depth increment at the focus distance under a 24-bit fixed-depth assumption, bounded at 12 m. This is an engineering target. The measured result is the pixel count. The normal close-zoom rule, far plane and scene geometry are preserved. [Seven poses, controls and return codes](issue-141-evidence/builder.json)

## Race and Replay Studio

Linux, Godot 4.7.2, Compatibility, Mesa llvmpipe 4.5, portrait framebuffer 450 × 800. The test instantiates a Fuji race, parks the blue RYU-32 at station 822.019679, records a take and opens it in the standalone production Studio stage. The test freezes clocks and camera, retains the sky and switches the projection shader under the same seed, phase and preset. For each case a remove/restore of actual asphalt, terrain chunks and paint surfaces measures which pixels each contributes. Transparent glass and other car materials stay on the car. A repeated unchanged frame measures background noise.

| Matched LOW images, pixels changed by projection at RGB difference >4/255 | DAWN | DAY | GOLDEN HOUR | NIGHT |
| --- | ---: | ---: | ---: | ---: |
| Race | 20,036 | 62,383 | 227,111 | 0 |
| Studio | 91,088 | 53,164 | 222,627 | 0 |

All 60 framebuffer cases passed. The 2 × 2 sampling grid returned 16,900–34,039 asphalt samples, 13,062–19,430 terrain samples and 1,436–2,105 paint samples out of 90,000 per case. Every repeat had zero changed samples. Both NIGHT pairs were byte-identical. A second run of all 60 cases under desktop Mesa OpenGL ES 3.2 also passed. With asphalt removed the test counted zero road samples, and with roughly 90% of paint fragments discarded it counted only 131–393 paint samples. Both controls failed as expected with zero repeat noise. [Fault controls and GLES readback](issue-141-evidence/controls.json) [All cases and teardown counters](issue-141-evidence/opaque.json)

The daylight cloud material is transparent, uses the lowest render priority, reads copied opaque depth and draws a fullscreen primitive at the near plane with `depth_draw_never`. NIGHT uses the far sky-only shader. The A/B selects these existing paths. The probe includes LOW → HIGH → LOW scene transitions, and isolates 2× MSAA, scale 0.75 and their combination at fixed LOW atlas and daylight. Race and Studio retain their production clip settings. After every scene pair the original viewport MSAA and scale were restored, with four nodes and 286 resources. Tracked video bytes were 59,937,475, 59,937,475 and 64,257,475. Godot excludes the directional shadow atlas from this counter. The test records submitted atlas sizes and configured framebuffer state. The submitted atlases measured 2,048 and 4,096 px in the two profiles. The race used near/far 0.6/4,000 m and Studio 0.12/1,100 m. Driver allocations, framebuffer attachment identity and completeness on the affected device remain unknown.

`race_environment.gd` owns its atlas resize subscription and guards viewport restoration with the active lighting owner. `render_quality.gd` applies the profile and restores the viewport. `replay_stage.gd` binds its independent stage or saves and restores the borrowed live environment on release. No production change was made to these paths or to the cloud include. The desktop results do not identify an Android renderer, GPU resource leak or cloud shader as the cause.

## Android attempts

On Android 15 API 35 x86_64 with TCG and SwiftShader ES 3.0, the initial QA diagnostic installed and launched. Godot logged four SceneShaderGLES3 link errors before APP START and two CanvasShaderGLES3 link errors afterward. The linker reported `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)`. The first run produced no usable scene readback. The system UI and launcher also stopped responding, and the host emulator reported invalid color buffers. These messages identify startup faults on this stack. They do not identify the owner’s failing material, GL object or delayed transition.

A second boot with the repository's lavapipe backend reached `sys.boot_completed=1`. ADB transferred the full APK and the candidate probe. Android's package service restarted during install for both, and an independent engine-only control package hit the same install error. No local Android visibility result or playable-menu pass is claimed. The CPU had no KVM acceleration. The Android CI step uses an accelerated API 35 emulator with the same 60-case test registered as its main loop, a dedicated package and a fresh app-private JSON report on each invocation. Inspect the Android Debug APK check on #144 for that run's result. [Local Android observations](issue-141-evidence/android.json) · [Game checks](https://github.com/karllondor/Nitro-Wheelz-/pull/144/checks)

## Black Box #131

Ran the existing unmodified driver from `6f8de20be4e5a06f362704fb36c5505c2380f5c6` with a real X11 Compatibility framebuffer at 540 × 960, LOW, seed 130. Three matched pairs ran 120 race, 120 Builder and 120 Garage visits in total, with 480 camera switches. The driver's teardown comparison gave zero excess nodes and resources after warm-up in all three pairs.

| Cycles per recorder mode | Seconds OFF / ON | Median FPS loss | p95 frame-time change | Differential heap growth | Failed gate |
| --- | --- | ---: | ---: | ---: | --- |
| 12 | 121.812 / 121.838 | 1.44% | −28.78% | +1,617,040 B | 1 MiB heap allowance |
| 18 | 182.021 / 185.712 | 40.35% | +458.82% | −375,428 B | Frame time and FPS |
| 30 | 603.605 / 606.717 | −0.69% | +0.40% | +300,780 B | None |

The 30-cycle arms ran concurrently on separate pinned logical CPUs, with one llvmpipe worker each. The recorder kept 607.086 s of history and the tool returned 0. The second pair shared the machine with other rendering and emulator work. The separate #131 Android run at `a18dab1` completed the 3,611.449 s functional endurance leg on API 35. Its matched p95 gate failed and the overall run is red. That run did not use the #141 framebuffer assertions. [Historical run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47824912573). These measurements do not establish phone performance or persistent resource growth. The endurance driver counts scene transitions and resources. The separate framebuffer tests check what remains visible. [Six runs and teardown series](issue-141-evidence/endurance.json)

## Reproduce

From the candidate root, import with the pinned Godot 4.7.2. Use an active GL display, or Xvfb with a 1200 × 2000 × 24 screen. Use a new profile for each invocation to protect existing settings and track drafts.

```bash
godot --headless --editor --path game --import
run_frame_test() {
    local probe="$1" size="$2" profile
    shift 2
    profile=$(mktemp -d)
    XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" OUT_DIR="$profile/frames" \
        godot --path game --audio-driver Dummy --resolution "$size" \
        --script "res://tests/rendering/$probe.gd" "$@"
}
run_frame_test builder_road_visibility 1080x1920
run_frame_test opaque_visibility 450x800
run_frame_test opaque_visibility 450x800 -- --inject-missing-asphalt
run_frame_test opaque_visibility 450x800 -- --inject-partial-paint
```

For the Android API 35 fixture, run the following with the SDK and debug-signing environment configured. The builder copies the game into a temporary directory, installs the same SceneTree probe as its main loop and uses a separate test package. On an attached disposable AVD, the runner reads its app-private JSON.

```bash
python3 tools/android_rendering_probe.py build --out /tmp/nw141-android
python3 tools/android_rendering_probe.py run --out /tmp/nw141-android --serial emulator-5554
```

In the desktop commands above, the first two should return 0. The intentionally faulty last two should return 1. To repeat the before/after Builder test, use the same probe on a disposable QA checkout at `634836d`. For the endurance pair, run these commands in the Black Box checkout at the commit above.

```bash
godot --headless --editor --path game --import
python3 tools/black_box_endurance.py --display --quality LOW --mode both --seconds 120 --cycles 12 --out /tmp/nw141-12
python3 tools/black_box_endurance.py --display --quality LOW --mode both --seconds 180 --cycles 18 --out /tmp/nw141-18
```

## Delivery and coordination

Playable side-by-side Android LAB from `6608874f29ff93ac92dd5d76078a4c1d28215180`, v0.1.69 code 69, `com.karllondor.nitrowheelz.lab.rendering141`. The QA and stable installations have separate identities. File `Nitro-Wheelz-Rendering-LAB-v0.1.69-6608874.apk` is delivered in the originating task. Size 152,627,645 bytes. SHA-256 `1b412a5b84435bd4a8d86e93f72a8f8a26a39b21254b77e7397a345cdab4c4da`. Archive integrity and Android v2/v3 signing verified. LAB signer SHA-256 `cff84c90b659624581c2047b9b4b87679f5befcd247e68ebe0502cf1f3dd8b3b`. Approved art and protected hashes passed. Nine Python tests, the protected-base project check, large-file check and the pinned full Godot suite passed locally, including the three real two-process LAN suites. The suite emitted ObjectDB shutdown warnings in some tests. Physical Android acceptance is open.

Scope was posted on Winter #136, Replay #140 and Black Box #131. Black Box owns the endurance driver. The sole shared game file edit is confined to the editor camera function. A git merge-tree check found three shared release note conflicts with the initial document placement. After relocation, the game draft combined cleanly in memory with Black Box 390eace, Winter 3d401fe and Replay 48420c4. No agent approval is recorded. Physical acceptance can use a short recording of the first bad frame, with the track, lighting preset and previous scene or camera action if known. Performing the same action in this LAB and in Studio supplies the next discriminating observation. [Winter](https://github.com/karllondor/Nitro-Wheelz-/pull/136) · [Replay](https://github.com/karllondor/Nitro-Wheelz-/pull/140) · [Black Box](https://github.com/karllondor/Nitro-Wheelz-/pull/131)

CONTENT_STATUS **READY_FOR_EDIT**. Thirty manifest entries refer to 26 byte-distinct originals. The 16 race/studio cases are 450 × 800 and the 14 Builder captures are 1080 × 1920. The private Drive objects were verified against local source hashes and sizes. BRAKI — no identified owner incident frame or physical-device acceptance. [STORY](https://github.com/karllondor/Nitro-Wheelz-/blob/c5dad5f2e5507536c8c61db7ff066cef22893206/docs/content-events/2026-12-07/task-141/6608874f29ff93ac92dd5d76078a4c1d28215180/v001/STORY.md) · [MANIFEST](https://github.com/karllondor/Nitro-Wheelz-/blob/c5dad5f2e5507536c8c61db7ff066cef22893206/docs/content-events/2026-12-07/task-141/6608874f29ff93ac92dd5d76078a4c1d28215180/v001/manifest.json) · [DRIVE](https://drive.google.com/drive/folders/18l2PlDMw9BGtO3FEMoPBZZXY4yMlu4PY) · [Dev Log draft #146](https://github.com/karllondor/Nitro-Wheelz-/pull/146)

## Final sprint · 9 December 2026

WORKFLOW_REF `main@92e369e318fede5aaf5156c71b98988e1121fed6`, Dev Log 2.2. CONTENT_PLAN — preserve the owner's device/profile matrix and the previous Builder and framebuffer evidence. This sprint produces diagnostic measurements and an isolated compatibility candidate. New editorial media is pending a matched capture on the affected phone.

**Owner QA.** POCO M7 Pro 5G, Dimensity 7025-Ultra, IMG BXM-8-256, 12 GB, Android 16. OpenGL AUTO and MEDIUM worked. HIGH and ULTRA lost opaque geometry, with sky, glass and shadows remaining. Returning from ULTRA to AUTO and re-entering Park recovered geometry after about 5–10 seconds. Winter A120 GL reproduced on ULTRA. On POCO X6 Pro, Dimensity 8300-Ultra, Mali-G615 MC6, 12 GB, HIGH and ULTRA worked. Winter A120 GL was usually 40–50 FPS with a reported minimum of 38 FPS. These are owner observations. This branch targets OpenGL Compatibility.

### Effective differences

These are Android profile inputs for the normal race/Replay scene path. Sizes and sample counts reflect submission/configuration. Godot Compatibility gives no public measurement of allocated samples, attachment completeness or actual atlas bytes.

| Profile | MSAA configured | 3D scale at 1080 × 2400 | D16 atlas requested → submitted without report | Directional PCF | Chase cascades¹ | Chase max range² | Normal bias |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AUTO initially | 0× | 1.0 | 4096 → 4096 | 5 taps | 2, blended | 100 m | 2.0 |
| MEDIUM | 0× | 1.0 | 4096 → 4096 | 5 taps | 2, blended | 100 m | 2.0 |
| HIGH | 2× | 1.0 | 4096 → 4096 | 13 taps | 2, unblended | 120 m | 2.5 |
| ULTRA | 4× | 1.0 | 8192 → 4096 | 13 taps | 2, unblended | 140 m | 2.5 |

¹ Camera-dependent cascade fit can change the blend rule in top-down mode. ² Before camera fitting. All share 0.7 fade, 0.1 constant bias and 90° sun roll. MEDIUM/AUTO can downscale above their 3.7 million pixel budget. Explicit HIGH and ULTRA use native scale. A matching native report can separately promote HIGH to 8192 or ULTRA to 16384. A typical 4096 D16 atlas has a theoretical storage size of 32 MiB. With RGBA8 + 32-bit packed depth/stencil at 1080 × 2400, dedicated 2×/4× MSAA color and depth renderbuffers alone would need approximately 39.6/79.1 MiB, before resolved buffers, atlas or other allocations. An extension-backed tile path need not allocate those dedicated renderbuffers.

### Mechanisms and prioritization

1. **MSAA color/depth path.** Both failing presets enter it. Godot selects either multisample attachments for the regular color and depth/stencil targets, or separate renderbuffers and an explicit resolve. The GLES implementation has Android-only render-to-texture branches. The opaque list draws before sky and transparency. If a copied depth texture is needed, the engine blits it before transparency. That makes both attachment/resolve state and the interaction with the depth-reading cloud pass testable. It remains unknown which GL extensions, effective sample count and attachment state the affected handset uses. A same-scene 0×/2×/4× test and HIGH/ULTRA with only MSAA off distinguish this first.
2. **Directional filtering and shader specialization.** HIGH and ULTRA also select the same soft-HIGH filter and unblended cascades. The Godot shader keys change via PCF-13 and PSSM blend specializations. The profiles do not write light count limits, global shader uniforms, or material shader source. A change of variant or visible light set can still trigger a driver link error. The previous local SwiftShader warning about fragment uniforms was emitted during engine startup. It does not identify PowerVR or the opaque material that failed. Separate high-PCF, no-blend, local-light and unshaded asphalt controls in the matrix distinguish shader and attachment paths.
3. **Atlas and render size.** Atlas dimension is a weak common discriminator on an unqualified install because all three profiles submit 4096. Check the actual install's qualification before excluding it. Default render scale is equal on a 1080 × 2400 display. Test the scale at fixed MSAA and the atlas independently.
4. **Delayed recovery.** A new Park entry binds the selected profile, and teardown restores the viewport before it is configured again. The engine recreates render buffers when their configuration changes. Shader variant setup and resource loading can also occur around the transition. Desktop probes measure real readbacks on initial AUTO entry and around 5/10 seconds. Android AUTO initially selects MEDIUM and may step down after 3 s warm-up plus 4 s of samples, at a median above 45 ms. That overlaps the reported time window. Our frozen race probe intentionally does not drive the race governor, so the phone needs a trace with the first good frame and the resolved profile around +0/+5/+10 s. If only a change of samples recovers the image inside the same scene, prioritize attachment state. If recovery coincides with AUTO lowering quality or Park resource readiness, preserve that timing and the Black Box profile/engine records. No delayed PowerVR mechanism is confirmed.

### Candidate and validation scope

HIGH, ULTRA and graphics LAB requests use the known-working MEDIUM configuration only for Android GL Compatibility where the adapter identifies as BXM-8-256. The selected preset stays saved, the Graphics page displays effective MEDIUM, and `NITRO_RENDER` includes a reason. This application-level guard is reversible by removing the narrow predicate after matching cold/transition tests on the affected stack. It intentionally uses the complete known-good configuration while the single failing factor is unconfirmed. AUTO, LOW, MEDIUM, legacy entries, unrelated PowerVR, Mali and desktop keep their existing policy. Winter and Replay assets, shaders, snow/tyre effects and engine settings retain their existing implementation.

The phone matrix APK explicitly bypasses the guard in its disposable copy, uses the same visible-pixel probe and collects asphalt, terrain and paint measurements. Its 48 rows include real MEDIUM → HIGH → ULTRA → AUTO scene re-entry, 0×/2×/4× samples, scale 0.75, smaller atlas, high PCF, unblended cascades, unshaded asphalt, directional shadows off, local lights off, and sky-only clouds with the same DAY preset. It records timestamps, requested settings, tracked video bytes and independent asphalt/terrain/paint contributions. It can cold-start HIGH or ULTRA in a separate process. The matrix captures Fuji in Race and Replay Studio. Normal Park and Winter A120 are the owner acceptance path.

**Model.** GPT-6.2 Sol. **Status.** ROOT CAUSE UNCONFIRMED for the PowerVR opaque-geometry failure. The hardware workaround remains an unverified LAB candidate until the affected handset confirms it.

### Owner test on POCO M7 Pro 5G

- Install **Nitro GL LAB P1** beside QA and the previous #141 LAB. In **Settings → Graphics**, choose **HIGH**, fully close the candidate, reopen and enter Park. Check asphalt, ground and car paint in both cameras. Repeat from a cold launch with **ULTRA**. The Graphics screen should report effective MEDIUM for this GPU. Repeat the same actions in the previous LAB or Owner Winter A120 GL to confirm the comparison still fails.
- In one candidate session choose **MEDIUM → HIGH → ULTRA → AUTO**. Leave and re-enter Park for each preset. Observe the first frame and the views about 5 and 10 seconds after the HUD appears. Check Replay Studio with a new take. On X6 Pro, HIGH and ULTRA should still have their normal effect. A short recording of the first bad and first good frame is sufficient for visual acceptance.
- In the existing Black Box LAB, use **Pause → REPORT BUG** while geometry is absent. Save the app's ZIP from the picker and note the first visible recovery time after selecting AUTO and reopening Park. Preserve the incident context's profile option, resolved profile, configured MSAA/scale, atlas and the engine fault classes. The separate #141 playable APK has no Black Box integration. [Black Box procedure](https://github.com/karllondor/Nitro-Wheelz-/blob/33d361ae7372530d0f40a1c204daac489930b63f/docs/dev/BLACK_BOX.md)

For single-factor evidence, the isolated matrix APK automatically runs after launch. With a USB-connected phone and ADB, place the supplied `frameprobe.apk` in its own folder and use the repo runner. Use a different result folder for each pass, or preserve the previous JSON/log before repeating.

```bash
python3 tools/android_rendering_probe.py run --profile-matrix --serial SERIAL --out /path/to/probe
python3 tools/android_rendering_probe.py run --profile-matrix --cold-profile HIGH --serial SERIAL --out /path/to/probe
python3 tools/android_rendering_probe.py run --profile-matrix --cold-profile ULTRA --serial SERIAL --out /path/to/probe
```

Send `android-opaque.json` and, when present, `android-render.log` from each run. The driver extracts rendering markers from the test process. Suspected GPU failures in an individual row remain in the JSON so later cases are still available. First compare MEDIUM native against its 2× and 4× cases, then compare each failing HIGH/ULTRA native row to MSAA off. If both point to samples, keep the full MEDIUM guard until an MSAA-only candidate is verified on M7 in both Park and the matching Winter A120 build. If native Fuji fails to reproduce, continue with Park/Winter and app-specific Black Box evidence.

The earlier draft and both API35 passes remain at `c53f11b`. The original APK, host JSONs and untracked lab outputs were recovered from the prior workspace. The Android artifact directory contained no downloaded ZIP. The original CI log and GitHub artifact are linked in the issue. [Prior Android evidence](https://github.com/karllondor/Nitro-Wheelz-/issues/141#issuecomment-7499632647)

CONTENT_STATUS **NO_MEDIA_NEEDED** for this sprint. The deliverables are the APKs, sample counts and owner procedure. Emulator screenshots of a working scene would add no evidence of the reported PowerVR failure. BRAKI — matched first bad and first recovered frame from the owner handset. The existing Builder and framebuffer package retains the originals, STORY and MANIFEST linked above. SOURCE_QUALITY for any new phone recording is REVIEW_REQUIRED until inspected as bug evidence.

### Integration notes

Production source `00ac75554e4916d9ef091652bbfff02e33deb7d4`. Only `render_quality.gd` and the Graphics settings text change in production during this sprint. The tests extend the #144 framebuffer harness. The APKs are v0.1.69 code 69; both contain arm64-v8a and x86_64, have a valid LAB signature and passed archive integrity.

| Artifact delivered in the originating task | Package | SHA-256 |
| --- | --- | --- |
| Nitro-GL-LAB-v0.1.69-00ac755.apk | `com.karllondor.nitrowheelz.lab.rendering141p1` | `1d3bd161c273d63da87af6f4a9efda753e618aa161e0cfdea9c2289cc83978bc` |
| frameprobe.apk | `com.karllondor.nitrowheelz.lab.frameprobe` | `38d18cc4963209fa59e632df9842a1f57767357070c153f1dfe337fa3a8de2f3` |

The playable package uses the regular launcher. The separate diagnostic uses `NitroLabOpaqueProbe` as main loop and bypasses the new policy in its temporary debug export. The later Python runner edit affects host-side collection only. Installer and readback on physical M7/X6 are open. For Winter integration, its `snow_quality()` consumes the resolved quality ID, so the affected GPU will use MEDIUM snow rendering with the candidate. Verify the A120 appearance and recovery on M7 during acceptance. The Mali X6 continues to resolve to the requested tier.

Keep the issue open. Remove or narrow the device guard after an unguarded single-factor reproduction and the matching guarded cold and transition runs. [GLES3 buffer selection and checks](https://github.com/godotengine/godot/blob/ed1daf0bf/drivers/gles3/storage/render_scene_buffers_gles3.cpp#L270) · [Opaque draw, depth copy and transparency](https://github.com/godotengine/godot/blob/ed1daf0bf/drivers/gles3/rasterizer_scene_gles3.cpp#L2859) · [Directional shader specialization](https://github.com/godotengine/godot/blob/ed1daf0bf/drivers/gles3/rasterizer_scene_gles3.cpp#L3670)

Targeted final-sprint validation on Godot 4.7.2 / Linux Mesa GLES 3.2 llvmpipe. The real framebuffer passed 48/48 profile and factor rows, plus two cold-process rows each for HIGH and ULTRA. Every sampled baseline frame retained the three tested surfaces. Desktop AUTO binds HIGH, so this result cannot establish mobile AUTO recovery timing. The 5 s and 10 s waits can overshoot on software rendering. The measurement records actual elapsed time. Each profile teardown returned to viewport MSAA off and scale 1.0, with 4 nodes and 287 resources. Tracked memory sampling during draws ranged from 80,111,858 to 97,378,018 bytes, excluding the shadow atlas. The controlled daylight frame had one active directional light and no local light to remove. Raw GL uniform limits remain a handset/engine observation.

A short Black Box run used the #131 driver at `33d361ae7372530d0f40a1c204daac489930b63f` with the candidate render policy in a disposable checkout. Normal game entry at ULTRA completed 3 race, 3 Builder, 3 Garage visits and 12 camera changes in 39.671 s. The 3 logged race states report ULTRA, 4× MSAA, scale 1.0 and 4096 atlas. It was a lifecycle check with the recorder ON. The existing longer paired runs remain available above. The existing opaque regression passed 60/60 under GLES. The missing-asphalt fault control returned 1, with zero road samples in all 60 cases. Focused render-quality and Python/foundation checks passed. [Final sprint raw measurements](issue-141-evidence/powervr-sprint.json)

## Single-parameter Owner QA · 10 December 2026

WORKFLOW_REF `main@7a96eea7453bc14135943d0c47546584bcced777`, Dev Log 2.2. CONTENT_PLAN — preserve the existing signed APKs and use their 48-case report to select five matched rows per scene. Preserve the owner's future Park/Winter incident frames as bug evidence if supplied. This sprint adds no showcase media.

### Five observations on the existing Android probe

`frameprobe.apk` at runtime `00ac755` already runs these five cases. Connect the POCO M7 Pro over USB, allow USB debugging, and put the APK and [the standalone runner](https://raw.githubusercontent.com/karllondor/Nitro-Wheelz-/17fa2d4b7e73c2dd49e228698b7281bdf46ff6c3/tools/android_rendering_probe.py) in the same directory. Run from the directory with both files.

```sh
adb devices
python3 android_rendering_probe.py run --profile-matrix --serial SERIAL --out .
```

Replace `SERIAL` with the phone's device ID. Keep the screen awake until the probe exits. Share `android-opaque.json` and `android-render.log`. The full collection generates 48 rows. Review these five rows separately for Race and Studio.

| Profile | Case | Effective profile | Configured MSAA |
| --- | --- | --- | --- |
| MEDIUM | native | MEDIUM | 0 |
| HIGH | native | HIGH | 2× |
| HIGH | msaa_off | HIGH | 0 |
| ULTRA | native | ULTRA | 4× |
| ULTRA | msaa_off | ULTRA | 0 |

Confirm that `adapter` is BXM-8-256 and the profile matches `resolved`. In the probe, the `msaa` enum 0/1/2 means 0×/2×/4×. Verify that `scale`, `native_px`, `atlas_submitted_px`, `pcf` and `cascade_blend` agree within each HIGH or ULTRA pair. The matched cases use the same DAY scene, camera, geometry, production materials, lighting, cloud variant and view. Compare `visible`, `road_px`, `ground_px` and `body_paint_px`. These observations verify the viewport configuration. Actual driver sample allocation is not exposed by the Godot Compatibility API.

`--cold-profile HIGH` and `--cold-profile ULTRA` in the runner test native START only. Save the earlier report before running again in the same folder. The probe's fixed scene is Fuji in Race and Stage. It cannot exercise Park entry or Winter A120. A successful probe at native HIGH/ULTRA gives no physical reproduction in this scene.

### Park and Winter escalation

The existing playable `00ac755` LAB measures the full MEDIUM fallback in Park. Its HIGH/ULTRA selection on BXM-8-256 resolves to MEDIUM. Use its cold start and Park re-entry to verify the temporary protection. Its output cannot satisfy the single-parameter comparison.

The integrator has a narrowly scoped source change for use when fixed Fuji coverage is insufficient. To make it available, add `lab_powervr_msaa` to the Android LAB export's custom features and use an isolated LAB package. The feature is gated on Android, OpenGL Compatibility and the BXM-8-256 adapter. Ordinary QA/STABLE presets omit the feature. Open **Developer → Graphics → PowerVR MSAA test** and select **PROFILE MSAA** or **MSAA OFF** after choosing HIGH or ULTRA. The setting persists for cold starts. **SAFE MEDIUM** restores the guard. The HUD line in the existing Touch Diagnostics overlay and the `NITRO_RENDER` record both report the resolved profile and configured samples. MSAA OFF retains the selected profile's atlas qualification inputs, even across viewport resize.

In Park, capture MEDIUM, then HIGH with the profile's 2× MSAA and with MSAA off, then ULTRA with 4× and off. Use the same track, spawn, camera and time preset. For each condition, fully close and restart the app, enter Park at the same spawn, then return to the menu and re-enter. Observe asphalt, terrain and paint before moving the camera, and again after 5–10 seconds. Repeat an observed failing native condition after the OFF run to distinguish recovery due to MSAA from a delayed warm-up or scene reload. If Fuji does not reproduce the loss, perform the same controls in Park and, where necessary, the same Winter A120 GL variant with the gated Developer control ported into an isolated export. Existing Winter A120 GL can independently confirm the failure with its original MSAA. Its binary has no A/B switch.

**Decision gate.** Physical M7 Pro evidence must show a reproducible loss at native HIGH and ULTRA and recovery with only sample count changed before narrowing the production guard. A clean run in all cases is inconclusive. If loss persists at 0×, use the existing single-factor shadow, atlas, cloud-depth and material controls to select the next comparison. MEDIUM remains a temporary protection while these results are open. Physical reports and a connected owner handset were absent at handoff.

**Delivery.** LAB Release draft `476553544`, target `00ac75554e4916d9ef091652bbfff02e33deb7d4`. Cloud can reach `uploads.github.com`. The current GitHub CLI session receives 401 when uploading to that host, and the browser is waiting for authenticated access. Both original APKs remain staged with the verified sizes, signatures and hashes above. APK_DELIVERY **DELIVERY_BLOCKED**. OWNER_PHONE_PASS **NOT RUN** for these comparisons. CONTENT_STATUS **NO_MEDIA_NEEDED** for the technical handoff. BRAKI — matched first bad and recovered frame plus the five-row report on M7 Pro.

Focused render-quality tests passed on Godot 4.7.2. The test applies simulated PowerVR LAB choices to a 1080 × 2400 viewport, confirms HIGH 2× → 0× and ULTRA 4× → 0× with the same scale, PCF and submitted atlas, and confirms that native MSAA remains the input to later atlas qualification. Nine foundation unit tests and protected asset checks also passed. This supplies no evidence of physical GPU allocation or recovery.

## Final production MSAA restriction · 10 December 2026

WORKFLOW_REF `main@7a96eea7453bc14135943d0c47546584bcced777`, Dev Log 2.2. CONTENT_PLAN — preserve the physical Park A/B table, the tested APK identity and the existing Dev Log materials. Use source checks and the established viewport test for the production restriction. No separate APK or new media is required for this integration handoff.

The Owner tested the signed LAB from `bd38f9343694246880d2073e66ef3d238e9ab108`, Actions artifact `16408481250`, on a POCO M7 Pro 5G with Android 16 and PowerVR IMG BXM-8-256. The Drift Park visual comparison passed for the single-factor workaround. [Owner QA report](https://github.com/karllondor/Nitro-Wheelz-/pull/144#issuecomment-7587552276)

| Requested profile | SAFE MEDIUM | PROFILE MSAA | MSAA OFF |
| --- | --- | --- | --- |
| MEDIUM | Visible | Visible | Visible |
| HIGH | Visible | Opaque map disappeared | Visible |
| ULTRA | Visible | Opaque map disappeared | Visible |

The result identifies profile MSAA as the trigger in the reported Park session. The driver attachment, resolve, or shader mechanism remains unconfirmed. The owner's loading observations did not establish a performance gain.

### Production policy

Android OpenGL Compatibility on BXM-8-256 keeps effective HIGH and ULTRA, forcing only the 3D viewport MSAA request to 0×. Directional filtering, cascade blend and range, render scale, material inputs and the atlas selection and safety checks come from the selected profile. Atlas qualification continues to use the profile's native 2×/4× MSAA inputs on resize. The actual configured viewport MSAA and `msaa_override_reason` are in `NITRO_RENDER` and the existing Touch Diagnostics overlay. AUTO, LOW and MEDIUM follow their existing settings. Mali and other GPUs retain their prior behavior.

**SAFE MEDIUM** and **PROFILE MSAA** remain options inside the explicitly flagged, device-scoped diagnostic LAB. Standard QA and STABLE skip that preference and use the device policy. On QA70 the supported recovery for any recurrence is selecting MEDIUM or AUTO and re-entering Park. Preserve a brief frame or incident report if the failure persists at effective HIGH/ULTRA with 0×.

### QA70 acceptance

1. On the M7 Pro, select HIGH, fully close and restart, then enter and re-enter Drift Park. Verify asphalt, terrain and car paint on the first visible frame and after 5–10 seconds. Repeat with ULTRA. Touch Diagnostics should show effective HIGH/ULTRA and configured 0×.
2. On the same device, check the unified Winter Park and open a matching take in Replay Studio. Check normal MEDIUM and AUTO at least once.
3. On the Mali X6 Pro, verify HIGH and ULTRA still configure 2× and 4× and render correctly. Keep the renderer, scene, camera and time preset matched where possible.

**OWNER_PHONE_PASS** — PASS for the original physical Park A/B and the MSAA-only workaround. Integrated QA70 cold-start, Park re-entry, Winter, Replay and Mali checks are pending. **APK_DELIVERY NOT_REQUIRED** for this correction. Integration stays on hold. **MODEL** GPT-6.2 Sol. **CONTENT_STATUS NO_MEDIA_NEEDED** for the source-only correction. STORY, MANIFEST and Drive originals remain in the existing Dev Log package. BRAKI — integrated QA70 capture and device acceptance. [Dev Log #146](https://github.com/karllondor/Nitro-Wheelz-/pull/146)

**Focused checks.** Godot 4.7.2 render-quality contract passed. The test exercised device matching, original LAB choices, effective HIGH/ULTRA with configured 0×, diagnostic reason, 1080 × 2400 → 1220 × 2712 resize, native atlas qualification inputs and viewport teardown. Two fresh Mesa GLES 3.2 llvmpipe processes passed their Race and Studio framebuffer checks (2/2 per profile), retaining desktop HIGH 2× and ULTRA 4×. Nine Python foundation tests, protected-asset and large-file checks passed. The GLES checks do not model the M7 graphics driver.
