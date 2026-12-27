# v0.1.66 Task 01 · Global controls and vector icons

Task 01 uses the approved v0.1.65 Main Menu and Developer Mode as the visual baseline. The implementation uses Codex in Cloud with Godot 4.7.2 stable `ed1daf0bf`. The session exposes the GPT-6 family. The exact model variant and reasoning effort are unavailable.

| Revision | SHA |
| --- | --- |
| QA base `qa-channel`, version 0.1.65 | `ce52eaf731a85e5511ee482bdd9322af03cee2d7` |
| Read-only owner reference | `249eca36794e77af8a591800c3b6528a5280ba67` |
| Initial implementation | `64e79d85b0d7b3cbdd4197d67c3ed56a7acaeda8` |
| Runtime revision for supplemental Park and touch capture | `00360cd785cd3f06eeca82dc37da910a28f72151` |

The working branch is `feat/v0166-design-system`. The draft PR carries the exact current head, test status and owner acceptance gate for Tasks 02A and 02B. [Draft PR #105](https://github.com/karllondor/Nitro-Wheelz-/pull/105) · [Task specification](https://github.com/karllondor/Nitro-Wheelz-/blob/249eca36794e77af8a591800c3b6528a5280ba67/docs/design/v0166-visual-polish/tasks/01-design-system-icons.md) · [File claim](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7382585415)

## Component API

- `NWTokens.layout(viewport)` supplies the existing scale, safe area and interaction height. Install `NWTheme.build(L.u, L.mobile)` on an existing control root. `NWTheme.build(L.u, L.mobile, true)` uses the compact profile in editor cells.
- `NWUI.button(caption, action, L, variation, icon_name, node_name)` creates a native Button with the layout target, accessible caption, vector and signal. `NWUI.nav(...)` uses that same theme for the illustrated Main Menu and large navigation buttons. Keep illustrations in `NWNavButton.illustration`.
- `NWUI.set_selected(button, selected, family)` updates the visual value from actual app state. The default family is the ordinary button. The other supported families are `NWTab`, `NWSegment` and `NWCardButton`. Preserve native ButtonGroup/toggle semantics where a control already uses them.
- `NWTheme.style_button(button, u, variation, font_size, compact)` applies the shared faces and color states to a standalone button. Its variations are graphite, `NWSelected` and `NWDanger`. The themed factory owns the primary role.
- `NWUI.portrait_face(button, L, height, font_size, source)` retains a larger hit rectangle for the compact illustrated Home and Developer faces. The underlying geometry comes from `NWTheme.compact_face`. Editor buttons already share the compact profile through `workspace.editor_theme`.
- For an icon-only control, use the component’s accessible name and tooltip. `NitroUiIcons.apply(button, key, size, scale)` adds a vector to an existing Button. The component supplies tint for normal, hovered, focused, pressed, selected and disabled states.

| Role or state | Where it applies |
| --- | --- |
| Primary | **DRIFT NOW**, **DRIFT**, **RESUME**. The role is explicit in the caller and checked against these captions. |
| Neutral | Commands, ordinary navigation, Terrain Builder entry, My Tracks and actions that scroll to a section. |
| Selected | Current track/car, actual tabs, categories, presets and settings. Player Card remembers the last edited avatar category in the app session. Its saved look continues to use the existing profile data. |
| Focus | Cool grey inset dash. Native keyboard/controller traversal shows focus, pointer taps hide it, and initial focus can be assigned with `grab_focus(true)`. Boot preserves visible focus across keyboard navigation. |
| Danger | Destructive file operations routed through the shared modal, including Delete, Clear Nodes and Discard. The safe action receives initial focus. |
| Disabled, hover, pressed | Disabled paint takes precedence. Hover and press provide transient feedback. The face shape, text insets and interactive bounds stay fixed. |

## Vector registry

`NitroUiIcons` owns all 93 Godot DPITexture preloads. It returns a canonical native vector through `canonical(filename)`, an exact-pixel raster through `raster(filename, pixels, scale, tint)`, and alias-aware rasters through `texture(key, ...)`. `rect` and `draw` use that same alias-aware lookup. Literal `star` is the outline, while the legacy key `star` resolves to `star-filled` and `star_outline` resolves to the outline. The bounded raster cache keys on canonical name, physical size and tint. Unknown keys return null.

[Manifest with aliases, SHA-256 and approved origins](v0166-task01/icon-provenance.json) · [All source vectors](../../../game/assets/ui/v2/icons) · [Registry](../../../game/scripts/ui/ui_icons.gd)

## Inventory and exceptions

The [control inventory](v0166-task01/controls.csv) records baseline file and line, constructor, style, role and migration. Dynamic constructors account for repeated controls such as track cards, editable avatar parts, garage swatches, developer settings, forest options and editor file rows.

- Paint and accent swatches preview actual colors. Paint swatches use a check for the active paint because gold would change the color being previewed. Sliders and text inputs retain their native geometry and semantics.
- Developer native dropdown popups show one current-item check and use graphite hover. The collapsed field shows the selected caption. The Node Editor help checkbox uses a square and the registry check because it represents a binary preference.
- Park tutorial actions share the normal and selected faces while retaining their existing routing ahead of driving input. The fullscreen lesson prompt and HUD callouts remain drawn content.
- The native desktop HUD actions use the shared compact face. Gameplay HUD placement, Pause/Camera hit rectangles, driving graphics and in-race score painting follow the existing HUD entry points. Task 02B owns HUD painting and placement.
- Existing editor workspace layouts, track logic and save identifiers carry through to Task 02A. The Forest Lab delete action uses the shared confirmation because it removes a saved preset.

## Validation

[Matched native screenshot gallery, viewport matrix and reproduction commands](v0166-task01/gallery.md) · [CI and current head](https://github.com/karllondor/Nitro-Wheelz-/pull/105/checks)

Verify the complete owner acceptance path in the draft PR. Actual Android handset, hardware GPU and physical gamepad testing remain **NOT RUN** in this Cloud session. Simulated touch and controller events exercise the native input routes. The v0.1.65 baseline’s API 35/36 first system BACK discrepancy remains in its original handoff. [Baseline integration and emulator evidence](v0165-task04-unified-integration.md)
