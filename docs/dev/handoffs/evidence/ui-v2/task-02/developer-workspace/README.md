# Developer Mode workspace review

Runtime source `76980cccd3b48176fcfdb9bfa8e4eab73362d4f9`. The before frames and Settings reference are the game screens captured at `610dc16cef7ea843d2e5945cf581144b5aca99c7`. The owner asked for the clarity, spacing and hierarchy of Settings on desktop and portrait phones. [Issue #96 scope](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7341835810)

| Screen | Portrait | Desktop |
|---|---|---|
| Settings, previous Developer and new Developer | [Comparison](settings-old-and-new-portrait.jpg) | [Comparison](settings-old-and-new-desktop.jpg) |
| Diagnostics | [Overlays and input tools](portrait-diagnostics.jpg) | [Overlays and input tools](desktop-diagnostics.jpg) |
| Vehicle | [Handling and models](portrait-vehicle.jpg) | [Handling and models](desktop-vehicle.jpg) |
| Graphics | [Graphics and terrain](portrait-graphics.jpg) · [Open picker](portrait-render-choices.jpg) | [Graphics and terrain](desktop-graphics.jpg) · [Open picker](desktop-render-choices.jpg) |
| Tools | [Presets and benchmark](portrait-tools.jpg) | [Presets and benchmark](desktop-tools.jpg) |
| Elevation Physics | [Slope and grounding](portrait-elevation.jpg) | [Slope and grounding](desktop-elevation.jpg) |

Desktop uses a left navigation rail and an aligned value column. Portrait uses a two-by-two category grid, stacked labels and controls, and a centered Back button. The categories and footer stay in view while the active option list scrolls. All four tabs have matched vector icons built from the generated study. [Portrait tabs](portrait-tabs.jpg) · [Icon provenance](../../../../../../../game/assets/ui/v2/developer/PROVENANCE.md)

Every setting row presents an effect explanation and current value. Two-state settings display both ON and OFF with the current state highlighted. Other values can be selected directly, including the existing render profiles and LAB trials. Elevation Physics uses the same layout and returns to the Vehicle tab. The game continues to use the existing developer configuration, shader profiles, handling flags, diagnostics and tools. [Developer Mode guide](../../../../../../DEVELOPER_MODE.md)

## Quality checks

- **PASS** Pinned Godot 4.7.2 import, eight Python tests, approved art against `origin/main` and large-file gate.
- **PASS** Rendered all four categories at 800×600, 1280×720, 720×1280 and 1080×2400 in OpenGL Compatibility with Mesa llvmpipe. The audit measured equal action widths and checked that options, tabs and the footer stayed within their bounds. Portrait used simulated safe-area insets. [Render logs](logs)
- **PASS** Live native popup input at 1280×720 and 720×1280. The simulated Android Back event closed the picker without leaving Developer. Selecting HIGH updated the displayed value and wrote the actual render profile setting. [Desktop input](logs/native-input-1280x720.log) · [Portrait input](logs/native-input-720x1280.log)
- **PASS** 8,065 controls audited across four desktop and three portrait layouts. Six desktop sizes passed navigation and layout with PC and Web profiles. Main Menu, simulated Android scrolling/tapping and Back, plus the Forest Lab picker and designer route passed. [Layout audit](logs/ui_v2_polish_test.log) · [Desktop and Web profiles](logs/ui_desktop_layout_test.log) · [Android simulation](logs/android_ux_rescue_test.log)
- **PASS** Local Web export in Chromium 156 using WebGL 2. Actual clicks opened Developer, Graphics, the render picker and Tools. Escape dismissed the picker in place. [Web capture](chromium-graphics.jpg) · [Browser log](logs/chromium.log)
- Several rendered runs reported the two-resource warning at engine shutdown after the checks completed. Earlier Task 02 runs show the same warning. [This run](logs/native-input-720x1280.log) · [Earlier run](../owner-visual-polish/logs/render-1280x720.log)
- **NOT RUN** Physical Android, Windows runtime and physical controller.
