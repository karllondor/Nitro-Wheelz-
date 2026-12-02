# Owner comparison — Main Menu, Settings, Developer and Garage

The runtime images were captured from `072312b2c33790d461b5421861425c13854f51de`. Before images use `2536772b3a34dab000b42cacae1a8fe68a680446`. Main and Settings design images come from `design/ui-ux-v2` at `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`. The portrait Main design corresponds to the owner's IMG 1.

## Actual settings and developer screens

| Screen | Portrait | Desktop |
|---|---|---|
| Settings — Sound & Style | [Current](portrait-settings.jpg) · [Before](before-portrait-settings.jpg) | [Current](desktop-settings.jpg) |
| Settings — Graphics | [Current](portrait-settings-graphics.jpg) · [Before](before-portrait-settings-graphics.jpg) | [Current](desktop-settings-graphics.jpg) · [Design, before, after](settings-graphics-design-before-after.jpg) |
| Developer | [Diagnostics and vehicles](portrait-developer.jpg) · [Presets and benchmarks](portrait-developer-lower.jpg) · [Before](before-portrait-developer.jpg) | [Diagnostics and vehicles](desktop-developer.jpg) · [Presets and benchmarks](desktop-developer-lower.jpg) |

## Design audit and changes

| Difference observed in the before capture | Result in the game |
|---|---|
| The Main Menu had the Garage as its backdrop, a small logo in the portrait header and plain tiles. The design uses a central car on wet asphalt at a dusk event. | A new standalone paddock illustration supports the selected real car. The official logo is centered over the portrait car with the real profile above. [Portrait design, before, after](main-portrait-design-before-after.jpg) · [Desktop design, before, after](main-desktop-design-before-after.jpg) |
| DRIFT NOW lacked the visible warm glow and the illustrated detail from IMG 1. The other five main buttons used the same background. | DRIFT NOW has a rounded amber-lit border, a wet tire-mark illustration, larger icon and caption, and a visible keyboard focus mark. Garage, Tracks, Multiplayer, Builder and Settings each use their own vignette in the native button's face. [Illustration provenance](../../../../../../../game/assets/ui/v2/menu_art/PROVENANCE.md) |
| Settings used a small caption above an undifferentiated panel. The selected Graphics tab could show keyboard focus on Sound. | Sound & Style, Graphics and Controls have purple section headers and consistent active-tab focus. Available controls use the existing settings and actual default inputs. |
| Developer diagnostics, switches and tools shared one long grid or column. | Developer groups the existing actions under Diagnostics, Vehicle & Physics, Graphics & Terrain, and Presets & Benchmark. The footer remains usable while scrolling. |
| Garage paint had predominantly neutral studio lighting, even next to the violet ceiling and amber doorway on the plate. | A violet light from the upper left, a warm doorway light from the front right and a tighter paint highlight tint the real preview. The same model is reflected on the existing wet floor. [Lada red and white before and after](garage-lighting-before-after.jpg) · [E30](garage-e30.jpg) · [RYU-32](livery-ryu.jpg) |

The reference contains concept vehicle artwork and example progression data. The implementation displays the selected playable car and the current driver profile with the original Nitro Wheelz logo.

## Quality checks

- **PASS** Pinned Godot 4.7.2 import, eight Python tests, protected art check against `origin/main` and the repository large-file gate.
- **PASS** Actual OpenGL Compatibility rendering on Debian 13 and Mesa llvmpipe at 800×600, 1280×720, 720×1280 and 1080×1920. The portrait runs simulated a cutout and gesture area. After assertions, some capture processes logged the previously observed audio resource warning during engine shutdown. [Render logs](logs)
- **PASS** Layout audit over 5,669 controls across four desktop and three portrait sizes. Six desktop sizes also passed native navigation and desktop/Web view checks. The tests check illustrated faces, the primary glow, caption bounds, focus and the existing real routes. [Theme](logs/theme.log) · [Desktop navigation](logs/ui_desktop_layout_test.log) · [Main routes](logs/main_menu_test.log)
- **PASS** Simulated Android touch, back and scrolling checks, E30 factory car regression and Garage palette, fixed zoom and drag return tests. [Android simulation](logs/android_ux_rescue_test.log) · [Car regression](logs/e30_factory_car_test.log) · [Garage layouts](logs/garage-layouts.log)
- **PASS** The Linux desktop export check's OCR recognized DRIFT NOW, Nitro Wheelz Park, Settings and Developer in the new actual 1280×720 frame. [OCR log](logs/main-ocr.log)
- **PASS** A local Web export opened in Chromium 156 with WebGL 2. Native menu clicks opened race setup from DRIFT NOW, Settings, the Graphics tab and Developer. [Browser log](logs/chromium.log) · [Browser Settings and Developer](chromium-settings-developer.jpg)
- **NOT RUN** Physical Android, Windows runtime and physical controller.
