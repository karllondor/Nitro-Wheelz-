# Garage and Livery Editor review

The owner review asked for readable paint presets, more colors, and a natural resting shot with manual rotation and a consistent zoom. Runtime captures use `7608ccb82656e455fba7d7b2b9bf004d357db65e`. The before image comes from the first Task 02 evidence pack at `9b8e0aea165fbeecf39dbf4e2d8a659dbb1ffb6e`.

| Capture | What to inspect |
|---|---|
| [Portrait before and after](portrait-before-after.jpg) | Readable labels and the lower front three-quarter camera on the RYU-32 Coupe |
| [Tall portrait presets](portrait-1080x2400-presets.jpg) and [palette](portrait-1080x2400-palette.jpg) | All six RYU-32 presets and the separate 18-color palette. The palette capture shows Teal with the existing stripes, metallic finish and deep 5-spoke wheels |
| [Compact desktop presets](desktop-800x600-presets.jpg) | Paint names and swatches at the smallest desktop test size |
| [Desktop resting shot](desktop-1280x720-home.jpg) and [held drag](desktop-1280x720-held-drag.jpg) | The same model and fixed camera during manual rotation. The test verifies return to the original yaw after release |

The production garage scene ran in Godot 4.7.2 on Debian 13. A virtual Xorg display used OpenGL Compatibility and Mesa llvmpipe. Test data was isolated, and portrait tests simulated safe-area insets. The preview uses the approved Garage backdrop, lighting, and car geometry. The lens fits each model across its full orbit when the model, wheels, or viewport changes.

- **PASS** Garage-specific layout, palette persistence, idle pose, constant FOV during rotation, return on release, and read-only tuning at 800×600, 1280×720, 720×1280 and 1080×2400. [Headless and render logs](logs)
- **PASS** Native menu navigation and independent process restart with the RYU-32 in Teal with stripes. The E30 kept its Signature appearance. [Navigation](logs/navigation.log) · [Restart](logs/restart.log)
- **PASS** E30 factory framing and cosmetics, desktop/Web layout test, simulated Android UX, and the existing Node Editor/results test. Pinned import, Python unit tests, project/art-lock and large-file checks passed locally. [Regression logs](logs)
- Two rendering runs reported an Ogg resource still in use during engine shutdown after all assertions passed. Earlier Task 02 capture logs record the same resource shutdown behavior. [Current render log](logs/render-800x600.log) · [Earlier captures](../logs)
- **NOT RUN** Physical Android, Windows runtime, controller hardware, and a fresh browser export for this review. The original platform matrix and timing measurements remain in the [Task 02 evidence](../README.md).

## Idle preview measurement

Two local runs at 1280×720 opened the RYU-32 Livery Editor with Signature paint and kept it idle. Each run used the same Godot project and renderer with VSync disabled, four llvmpipe workers, 24 warm-up frames and 72 sampled frames. The before run loaded the Garage script from `5dbdb4b`; the after run loaded the current script. The draw-call counter covers the whole frame, including the paint controls.

| Sample | Frame time p50 | Frame time p95 | Median draw calls |
|---|---:|---:|---:|
| Before | 86.56 ms | 143.14 ms | 124 |
| After | 59.12 ms | 106.65 ms | 108 |

These are software-rendered samples on the local Cloud host. [Raw measurements](logs/idle-preview-ab.log)
