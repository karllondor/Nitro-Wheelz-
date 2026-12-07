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
