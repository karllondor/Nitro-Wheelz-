# v0.1.66 Task 02A · Menus, Track Select and editors

Implemented in Codex Cloud on Linux with Godot 4.7.2 stable `ed1daf0bf`. The exact Codex model variant and reasoning effort were unavailable to the session.

| Revision | SHA |
| --- | --- |
| `qa-channel`, v0.1.65 | `ce52eaf731a85e5511ee482bdd9322af03cee2d7` |
| Owner-accepted Task 01 | `047dead82049be010bf8eea6c65cccc12dccdc68` |
| Read-only reference | `249eca36794e77af8a591800c3b6528a5280ba67` |
| Task 02A source with runtime test and capture tools | `68202ea56343d38523ccaa39bc50ebf533f0821c` |

Branch `feat/v0166-menus-editors`. The draft PR reports its evidence commit and exact-head CI status. Task 02B owns terrain rendering and race HUD paths. [Owner acceptance and dispatch](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7386042738) · [Task 02A file claim](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7386119945) · [Task 02B file claim](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7386145335)

## Menu and editor behavior

- Boot lifts the portrait Home navigation and enlarges the illustrated faces and icons with Task 01 components. Freestyle places TRACK, TIME OF DAY and CAR in that order. Selection buttons use the exact captions. The footer keeps DRIFT visible. The selected track's validated file supplies its name and records key, including valid temporary or unlisted layouts.
- Track Select preserves the list position on rebuild. A single container owns each drag. Fractional motion survives the integer scrollbar, and the gesture can cancel a press over a card or action. The inspector follows desktop focus or hover, and the portrait inspector identifies the current selection. The shared card face has a rounded, sloped left edge and a vertical right edge. The rectangular inspector uses a matching rounded image mask.
- Terrain Builder setup, Track Builder 3D, Node Editor and Tile Builder share the left-arrow BACK, centered title and track name, right-side HELP, and the OPEN, SAVE, SAVE AS, RENAME and DRIVE sequence. The workspace keeps a ten-design-unit bottom margin inside the safe area. Node Editor NEW opens BLANK or CIRCLE, asks before replacing dirty data and retains undo history.
- Tile Builder reopens saved layouts whose underlying tiles reproduce the authored road on the existing 8 × 12 workspace. Node-shaped files continue to use Node Editor. Tile Builder tracks the loaded file and its SHA, validates replacement with the Track Store, and uses separate identities for SAVE AS. A legacy draft can still load without save metadata. Undo and redo retain links and world seed. Unsaved drives use the existing reserved drive slot. A clean saved project drives its owned file and keeps the saved layout's record identity.

Production changes are in Boot, the editor scripts, their shared workspace and file-dialog components, the shared scrolling and card styles, and track data/store adapters. The capture script and runner tests exercise the owning scenes and file paths. No version or release file was edited.

## Preview lifecycle

Successful Track Store writes and explicit selection of an existing saved track can enqueue a still. The worker renders one 512 × 288 viewport at a time using the actual saved road and biome. Terrain build work is sliced across frames. Queue starts are deferred on Track Select, Track Trash and during a race. The preview camera fits the compiled road without editor overlays, cars or HUD. The worker verifies that the source still matches before publishing the JPEG.

The cache key uses the owned file path, visual geometry/world data and a preview revision. A rename retains the key. A geometry or world edit gets a new key, and a successful capture removes the prior JPEG for that file. Trash and restore retain the matching still. Failed saves cannot schedule a new image. Offscreen list rows release decoded images. At most 12 JPEG textures are retained by the shared cache. Visible custom rows resolve their still after scrolling settles.

Every cache miss displays the saved route over a ground texture tinted from the biome palette. Examples include an older file before selection or resave, a failed capture, and terrain worlds on phones reporting under 6 GiB physical RAM. That limit is a Cloud implementation choice pending handset profiling.

| Saved fixture | 512 × 288 capture wall time | Godot static memory delta at readback | JPEG |
| --- | ---: | ---: | ---: |
| Garden Circuit, procedural tile layout | 1,054 ms | 7,434,724 B | 42,112 B |
| Workshop S-Bends, generated terrain | 6,166 ms | 12,276,105 B | 45,790 B |

These readings are from Linux X11 with Mesa llvmpipe, with static memory sampled before capture and at readback. Peak memory, GPU allocation and Android frame cost remain unmeasured. [Capture trace](v0166-task02a/preview-trace.txt) · [Tile still](v0166-task02a/portrait_still_nitro_track_built_garden_circuit.jpg) · [Terrain still](v0166-task02a/portrait_still_nitro_track_terrain_workshop_s_bends.jpg)

## Verification

| Check | Result |
| --- | --- |
| Foundation, protected arts against `origin/main`, provenance and release-unit checks | PASS locally |
| Named unlisted file, card shape, slow/fast/reverse scroll, drag-origin edit/delete safety, rebuild scroll retention, and 30 saved tracks | PASS in Godot synthetic input |
| Tile save / rename / overwrite / copy / open / undo / redo / trash and restore identity | PASS in Godot |
| Node Editor, Terrain Builder, Creative Tools navigation and file regressions | PASS in targeted Godot suites |
| Desktop menu geometry and portrait text/controls | PASS in existing 8,042-control test and desktop layout suite |
| Simulated asymmetrical phone insets | PASS for shared header and file cells at 720 × 1280, 1080 × 1920, 1080 × 2400 and 1440 × 3200 |
| Software-rendered screenshot inspection | PASS for captured views. Some native capture processes report resources still in use during shutdown after writing the frames. |
| Exported Linux Freestyle OCR | The first run failed at the old time-selector coordinates. The test now anchors on the TIME OF DAY heading and reads GOLDEN HOUR in that panel. The old crop misses the label and the new crop finds it on the captured desktop frame. |
| Physical Android, hardware GPU, physical gamepad, Windows playback and signed upgrade | NOT RUN |
| Foundation, pinned Godot, Android export, Linux/Windows build and exported Linux runtime on the PR | See exact-head checks on the draft PR |

The preflight reproduced a 25 px slow drag that moved a portrait list 1 px during the gesture. On this branch the same distance registered 25 px. Fast forward and reverse traveled 130 px and 36 px. The engine processed the synthetic samples with p95 frame intervals of 7.18, 7.34 and 7.22 ms in a headless run. These are not software-rendered or physical handset FPS measurements. [Gesture trace](v0166-task02a/scroll-trace.txt)

## Images and reproduction

| Screen | 720 × 1280 portrait | 1280 × 720 desktop |
| --- | --- | --- |
| Home | [Portrait](v0166-task02a/portrait_home.jpg) | [Desktop](v0166-task02a/desktop_home.jpg) |
| Freestyle | [Portrait](v0166-task02a/portrait_freestyle.jpg) | [Desktop](v0166-task02a/desktop_freestyle.jpg) |
| Track Select | [Portrait](v0166-task02a/portrait_track_select.jpg) | [Desktop](v0166-task02a/desktop_track_select.jpg) |
| Cached and fallback previews in the list | [Portrait](v0166-task02a/portrait_cached_custom.jpg) | [Desktop](v0166-task02a/desktop_cached_custom.jpg) |
| Car Select | [Portrait](v0166-task02a/portrait_car_select.jpg) | [Desktop](v0166-task02a/desktop_car_select.jpg) |
| Builder menu | [Portrait](v0166-task02a/portrait_builder_menu.jpg) | [Desktop](v0166-task02a/desktop_builder_menu.jpg) |
| Terrain Builder | [Portrait](v0166-task02a/portrait_terrain_builder.jpg) | [Desktop](v0166-task02a/desktop_terrain_builder.jpg) |
| Track Builder 3D | [Portrait](v0166-task02a/portrait_track_builder_3d.jpg) | [Desktop](v0166-task02a/desktop_track_builder_3d.jpg) |
| Node Editor | [Portrait](v0166-task02a/portrait_node_editor.jpg) | [Desktop](v0166-task02a/desktop_node_editor.jpg) |
| Tile Builder | [Portrait](v0166-task02a/portrait_tile_builder.jpg) | [Desktop](v0166-task02a/desktop_tile_builder.jpg) |

[Node NEW choices](v0166-task02a/portrait_node_new.jpg) · [Node with simulated insets at 1080 × 1920](v0166-task02a/portrait_safe_node_editor.jpg) · [Tile OPEN](v0166-task02a/portrait_tile_open.jpg) · [Terrain HELP](v0166-task02a/portrait_terrain_help.jpg) · [Track Builder 3D HELP](v0166-task02a/portrait_track_3d_help.jpg) · [Node HELP](v0166-task02a/portrait_node_help.jpg) · [Tile HELP](v0166-task02a/portrait_tile_help.jpg)

Use a private native display that fits the requested window, the pinned engine, and a disposable user profile. Run the tile group first to seed and generate both real stills. Reuse the profile for the other capture groups.

```bash
export XDG_DATA_HOME="$(mktemp -d)" OUT_DIR="$(mktemp -d)"
export LIBGL_ALWAYS_SOFTWARE=1
godot --headless --path game --editor --import
TAG=portrait PAGES=tiles godot --path game --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 720x1280 --script res://tests/capture_task02a.gd
TAG=portrait PAGES=menus,terrain,nodes godot --path game --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 720x1280 --script res://tests/capture_task02a.gd
TAG=desktop PAGES=menus,terrain,nodes godot --path game --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 1280x720 --script res://tests/capture_task02a.gd
TAG=desktop PAGES=tile_desktop godot --path game --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 1280x720 --script res://tests/capture_task02a.gd
TAG=portrait_safe PAGES=nodes SAFE=28,52,37,28 godot --path game --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 1080x1920 --script res://tests/capture_task02a.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path game --script res://tests/task02a_menus_editors_test.gd
```
