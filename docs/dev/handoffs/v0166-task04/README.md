# Unified Task 04 runtime evidence

These captures used the Godot 4.7.2 stable Linux X11 build, GL Compatibility and Mesa llvmpipe. The game used a fresh test profile. The portrait viewport and safe-area insets are simulated.

| Capture | Runtime coverage |
| --- | --- |
| [Home](combined_home.jpg) · [Freestyle](combined_freestyle.jpg) | Shared control face, active styles, selection icons and reordered race setup at 720 × 1280. |
| [Track Select](combined_cached_custom.jpg) | On one frame: generated terrain and tile stills, an older uncached route and its outline, selected card and file actions. |
| [Node Editor](combined_node_editor.jpg) · [Tile Builder](combined_tile_builder.jpg) | Shared header, tools and file dock in running editors. |
| [Long title and three-digit speed](691-123.png) · [Reverse](390--18.png) | Safe area, high score, lap fraction, native RPM strip and long title at 691 × 1536 and 390 × 844. |
| [Touge bridge in daylight](touge-top-down-day.png) | Integrated top-down view of the seed-1 bridge fixture using the submitted 4096 atlas. |
| [Home BACK regression output](home-back-regression.txt) | The new input test loses the live Boot scene without the narrow Garage preview guard. The same test passes with the guard. |

For the menu and editor stills, run the [Task 02A capture commands](../v0166-task02a-menus-editors.md) on the stamped integrated source `8803c69b6527f722843b5372fbc72826aabee916` with `TAG=combined PAGES=tiles,menus,nodes,terrain`. Run the [Task 02B bridge and HUD commands](../v0166-task02b-rendering-hud.md) to reproduce those frames. The HUD script writes each viewport image at native resolution. The bridge capture includes the subsequent Home BACK fix from `748aa079e2c050668c2a11c96a409b98eb0e21bb`.

The focused BACK regression uses the production `AndroidBack` autoload to emit `ui_cancel` into a real Boot scene. Run it with an isolated user-data directory.

```bash
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path game --script res://tests/android_ux_rescue_test.gd
```

Refer to the [integration PR checks](https://github.com/karllondor/Nitro-Wheelz-/pull/108/checks) for the exact-head Foundation, Godot, desktop and runner-local signed Android upgrade results.
