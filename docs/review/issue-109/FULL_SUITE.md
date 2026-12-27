# Issue #109 checkpoint · `tools/run_godot_checks.sh` (fresh `XDG_DATA_HOME`, Linux, Godot 4.7.2)

## Run 1: checkpoint tree `76470b4`
- The import step and tests 1–83 (from `smoke_test` up to and including `ui_desktop_layout_test`)
  **PASS**. That includes the new `a86_cars_test`, `physics_modes_test`, `garage_audio_test`,
  `car_profiles_test` and `wheel_factory_v2_test`.
- `ui_v2_polish_test`: **FAIL**, with 22 clipped labels on the garage car cards, for example
  "A86 • KITSUNE" needs 110 px but has 103 px at 1920×1080. The suite stops at its first failure.
- **Cause:** the landscape garage draws the car collection as a single row
  (`columns = CARS.ORDER.size()`). Adding the two A86 cars (7 cards instead of 5) made every card
  narrower, so the names of the existing cars clipped as well.

## Fix
`game/scripts/ui/garage.gd` `_car_card` / `_fit_caption`: the car name and paint name keep their
theme font size when they fit. When a card is too narrow, they shrink only as far as needed
(floor 55%), and they are never clipped. Nothing changes when the names already fit.

## Run 2: the fixed tree (rest of the suite)
The suite's own script with the list started at the failure point, plus the garage-related tests
again: `import garage_audio_test a86_cars_test ui_desktop_layout_test ui_v2_polish_test
ui_icons_test ui_design_system_test audio_lifecycle_test audio_synth_golden_test
task05_camera_skid_test task05_camera_loading_test ui_v2_hud_contract ui_v2_touch_contract
ui_v2_map_projection_test task02a_menus_editors_test task_c_arch_rays creative_tools_test
creative_tools_navigation_test (+ cold process) test_net_rounds.py ×3`.

All **PASS**. `ui_v2_polish_test`: "no clipped face, truncated caption or overflowing label over
8233 controls (4 desktop + 3 portrait windows)". Exit 0, with the final line
`PASS: Godot import, real scenes, input and driving regressions`.

**Not re-run on the fixed tree:** tests 1–82 that do not touch the garage. The fix changes only
garage card captions.

**NOT RUN:** Android / Web device, Xbox controller, Windows export, physical device performance.
