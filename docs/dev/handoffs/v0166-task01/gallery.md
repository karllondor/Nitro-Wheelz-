# Task 01 · Visual comparisons and regression evidence

The left frame in each pair is QA v0.1.65 at `ce52eaf731a85e5511ee482bdd9322af03cee2d7`. The right frame shows Task 01. Core menu captures used the initial implementation with the same button files as the follow-up, except for Boot’s Back helper. The Park guide and digital touch trace used `00360cd785cd3f06eeca82dc37da910a28f72151`. The follow-up modal focus cycle affects traversal only.

Godot 4.7.2 stable used native Linux X11 windows and Mesa llvmpipe. Portrait profiles use simulated mobile layout. The gallery groups 131 matched native frame pairs. Full-resolution PNGs are included for the Graphics row, Developer, and keyboard focus. Some captures logged a resource teardown warning on exit on both revisions after saving the frames.

| Screens | Portrait | Desktop |
| --- | --- | --- |
| Home states, Freestyle, Track Select, Player Card, Leaderboards, Settings, Developer, Elevation, Builder and welcome | [Portrait menus](visuals/portrait-menus.jpg) | [Desktop menus](visuals/desktop-menus.jpg) |
| Garage collection/Livery/Tuning, three editors, Help, New, Open, Save, Rename, Delete, Discard, Forest Lab and diagnostics | [Portrait workspaces and dialogs](visuals/portrait-workshops.jpg) | [Desktop workspaces and dialogs](visuals/desktop-workshops.jpg) |
| Race HUD, Pause, Results, LAN Lobby and session results | [Portrait race and LAN](visuals/portrait-race-lan.jpg) | [Desktop race and LAN](visuals/desktop-race-lan.jpg) |
| Park tutorial overlays and action row | [Portrait Park](visuals/park-tutorial.jpg) | |
| Neutral, hover, pressed, focus, gold selection, danger and disabled | [Matched button states](visuals/button-states.jpg) | [Desktop keyboard focus at native size](visuals/candidate_1280x720_home_keyboard_focus.png) |
| AUTO, LOW, MEDIUM, HIGH and ULTRA in one row | [Nine native sizes](visuals/graphics-viewports.jpg) | [Source frame dimensions and hashes](visuals/frame-index.csv) |

[Before and after at 720 × 1280](visuals/base_720x1280_menu_settings_graphics.png) · [720 × 1280 Task 01](visuals/candidate_720x1280_menu_settings_graphics.png) · [1080 × 2400 Task 01](visuals/candidate_1080x2400_menu_settings_graphics.png) · [Developer Task 01](visuals/candidate_720x1280_developer_graphics.png) · [All 372 icon rasters at 18, 24, 32 and 48 px](visuals/icon-raster-sizes.png)

## Checks

| Check | Result |
| --- | --- |
| Foundation and approved asset hashes | **PASS** locally against QA. The 12 preserved originals and all 93 reference vector hashes match. The provenance test rejects a modified terminal SVG. |
| Graphics row | **PASS** for nine headless native viewport sizes and nine rendered X11 sizes. Equal integer widths, fixed height, all captions fit, zero profile icons and one active profile. |
| Keyboard and controller navigation | **PASS** for synthetic key and D-pad events in Godot. The focused control changes, and the destructive modal cycles between Cancel and Confirm. |
| Portrait input | **PASS** for synthetic touch and drag in Godot. Player Card retains the edited category after tapping, and a drag beginning on a Developer action scrolls without opening it. |
| Driving input | **PASS** for 55 native simulated touch transitions and exact touch/viewport geometry from five portrait captures. [Recorded transition data](portrait-touch-parity.json) |
| Physical validation | **NOT RUN** for handset, physical gamepad, hardware GPU and signed upgrade. The draft CI covers Android export without publishing an APK and skips the QA-device release job. |
| Foundation, Godot and platform CI | [Checks on the draft PR head](https://github.com/karllondor/Nitro-Wheelz-/pull/105/checks) |

## Reproducing the gallery

Import the pinned project in two isolated worktrees, one at the QA base and one at the candidate. Use pinned Godot, a native display that supports 3840 × 3200, and isolated XDG directories. The capture scripts deliberately write disposable profiles, tracks and records. Copy the current capture scripts outside both worktrees so both revisions run identical shot selections.

```bash
capture_root="$(mktemp -d)"
cp game/tests/capture_ui_v2.gd game/tests/capture_design_system.gd "$capture_root/"
export LIBGL_ALWAYS_SOFTWARE=1

# Run in each worktree. Use base for the QA worktree and candidate for the feature worktree.
revision=candidate
run_data="$(mktemp -d)"
export OUT_DIR="$capture_root/$revision" TAG="$revision" FIXTURE=1
export XDG_DATA_HOME="$run_data/data" XDG_CONFIG_HOME="$run_data/config" XDG_CACHE_HOME="$run_data/cache"
mkdir -p "$OUT_DIR" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot --headless --path game --editor --import

for size in 720x1280 1280x720; do
    PAGES=states,menus,creative,diagnostics godot --path game --rendering-driver opengl3 \
        --audio-driver Dummy --resolution "$size" --script "$capture_root/capture_design_system.gd"
    PAGES=main,setup,drive,profile,records,settings,settings_graphics,park,build,dev,track_trash,welcome,garage,lobby,lobby_host,race,pause,results,loading \
        godot --path game --rendering-driver opengl3 --audio-driver Dummy --resolution "$size" --script "$capture_root/capture_ui_v2.gd"
done

for size in 1080x1920 1080x2400 1440x3200 1920x1080 2560x1440 3440x1440 3840x2160; do
    PAGES=main,settings_graphics,dev godot --path game --rendering-driver opengl3 \
        --audio-driver Dummy --resolution "$size" --script "$capture_root/capture_ui_v2.gd"
done

TAG="${revision}_720x1280_park" godot --path game --rendering-driver opengl3 \
    --audio-driver Dummy --resolution 720x1280 --script res://tests/capture_park_tutorial_ux.gd
```

Return to the candidate worktree for the icon rasters and gallery.

```bash
evidence="$PWD/docs/dev/handoffs/v0166-task01"
OUT_DIR="$capture_root/rasters" godot --headless --path game --script "$evidence/capture-icon-rasters.gd"
python3 "$evidence/make-gallery.py" "$capture_root" "$capture_root/rasters" "$capture_root/gallery"

mkdir -p "$capture_root/touch"
OUT_DIR="$capture_root/touch" TESTED_SHA="$(git rev-parse HEAD)" godot --path game \
    --rendering-driver opengl3 --audio-driver Dummy --script res://tests/ui_v2_hud_capture.gd -- --digital-meter
```

Compare the resulting mobile entries in `geometry-and-input.json` with the pinned v0.1.65 trace. Match `input_trace`, `touch_viewport_units`, `hud_viewport_units` and `simulated_safe_area_viewport` by `window_px`. [Original v0.1.65 trace](../evidence/task04-unified/portrait-touch-traces.json)
