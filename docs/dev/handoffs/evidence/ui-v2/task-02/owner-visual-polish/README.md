# Owner visual review — Garage, Livery and menu buttons

Runtime code `9c7bae11818c7b138359b88b913e795b914f086f` on the approved Task 01 base `650760cd585efb0309b6bcb65b61f2440a2524ef`. The review uses the owner's IMG 3 for car perspective and wet-floor grounding, IMG 4 and the approved Livery concept for the paint tiles, and the owner's updated dark selection treatment for IMG 5. The [coordination note](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7340106602) identifies the shared theme change.

| Review point | Live Godot captures |
|---|---|
| Low front three-quarter Garage view | [Lada](desktop-garage-lada.jpg) · [E30](desktop-garage-e30.jpg) · [E30 in Tuning](desktop-tuning-e30.jpg) |
| Full-face paint, preset captions and diagonal livery stripes | [Approved Livery concept beside runtime](livery-design-runtime.jpg) · [800×600](compact-desktop-stripes.jpg) · [1080×2400](portrait-livery-stripes.jpg) |
| 18 paint colors and visible selection marker | [Tall portrait before and after](portrait-palette-before-after.jpg) · [Desktop palette](desktop-livery-palette.jpg) |
| Manual rotation with the model reflected at the new angle | [Held drag in portrait](portrait-held-drag.jpg) |
| 80% button faces, dark primary/selection outlines and amber focus marks | [Desktop DRIFT NOW](desktop-main-start.jpg) · [Portrait DRIFT NOW](portrait-main-start.jpg) · [Selected car card](desktop-garage-e30.jpg) |
| Web export | [Chromium palette](chromium-livery-palette.jpg) · [Held drag and returned pose](chromium-drag-and-return.jpg) |

The reflection camera sees the same model, wheels and paint as the primary camera. The buffer uses half the width and height and refreshes on pose, preview size or cosmetic changes. Rendered tests compare the pixels of the reflection buffer to confirm it stays cached at rest and refreshes during a drag. The existing wet garage plate, car assets and renderer settings are used throughout.

## Quality checks

- **PASS** Godot 4.7.2 import, Python unit tests, protected art against `origin/main` and the repository large-file gate.
- **PASS** Real OpenGL Compatibility captures on Debian 13 with virtual Xorg and Mesa llvmpipe at 800×600, 1280×720, 1920×1080, 720×1280 and 1080×2400. The checks verify paint captions and pinned footer bounds, real reflected pixels, stable camera zoom, fixed resting position, and recalculation while dragging. [Rendered logs](logs)
- **PASS** Nine-size Garage layout matrix with simulated safe-area insets in portrait. Shared-theme tests checked opacity, the darker outlines, text contrast and focus geometry across 5,572 controls. The desktop/Web layout and navigation suite covered six window sizes with simulated platform profiles. [Layout matrix](logs/layout-matrix.log) · [Shared theme](logs/theme.log) · [Desktop layouts](logs/desktop.log)
- **PASS** Android portrait simulation, E30 framing, Garage audio, Node Editor results and normal menu navigation through the creative routes. A separate process restored RYU-32 Teal with stripes and left the E30 Signature appearance intact. [Android simulation](logs/android_ux_rescue_test.log) · [Navigation](logs/creative_tools_navigation_test.log) · [Restart](logs/persistence.log)
- **PASS** Local Web export in Chromium 156 with WebGL 2 at 1280×720. The normal menu path opened Garage and Livery, then saved the stripes preset and a palette color. The held-drag view differed from the resting frame and the preview pixels matched exactly after release. [Browser log](logs/chromium.log)
- Several native capture processes logged the existing audio resource shutdown warning after completing their scenarios. [Example render log](logs/render-1280x720.log) · [Earlier Task 02 occurrence](../garage-review/logs/render-800x600.log)
- **NOT RUN** Physical Android, Windows and controller hardware.

## Idle preview timing

A paired run at 1280×720 used the RYU-32 Signature Livery screen, the same menu theme and the same Mesa llvmpipe configuration. Each run measured 72 frames after 24 warm-up frames. The before sample loaded the Garage script from `e2bdba4`; the after sample used `9c7bae1`. The draw counter includes the UI and the composited reflection.

| Sample | Frame time p50 | Frame time p95 | Median draw calls |
|---|---:|---:|---:|
| Before | 72.37 ms | 121.10 ms | 103 |
| After | 69.36 ms | 105.97 ms | 105 |

These are local software-renderer measurements. [Raw samples](logs/idle-preview.log)
