# v0.1.67 Task 03 · Owner UI polish

[Task 03B final Home and editor corrections, updated screenshots and checks](v0167-task03b-owner-corrections.md)

Configured request GPT-6.2 Sol / High. The exact deployed variant and effort were unavailable for independent verification. Runtime validation used pinned Godot 4.7.2 stable `ed1daf0bf` and GL Compatibility on Cloud Linux, with X11 and Mesa llvmpipe for rendered evidence.

| Revision | SHA or ref |
| --- | --- |
| Planning base | `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0` |
| QA v0.1.66 ancestor | `84637c852740b5c3f50bee6a7d788e3371ace203` |
| Initial implementation | `3bab3315d52a0fe8c45470568efb80844ee9d9e5` |
| Owner Results correction | `c150912e3c43a9e22d55ba452f84623b057e5493` |
| Task branch | `fix/v0167-owner-ui-polish` |
| Draft target | `integration/v0167-cinematic-environment-qa` |

The #106 and #107 heads were already ancestors of the planning base. [Task 03 claim](https://github.com/karllondor/Nitro-Wheelz-/issues/111#issuecomment-7439072179)

## UI and ownership

- Home uses matched circular Profile and Developer shortcuts. The Profile face presents the existing custom avatar and makes the driver name and star count available through its tooltip. The illustrated slanted navigation and lateral padding use their prior Home layout. The Boot diff is limited to presentation in `_build_top`. [Home comparisons](v0167-task03/gallery.md)
- Terrain Builder setup, Track Builder 3D, Node Editor and Tile Builder share straight tool faces, matched circular Back and Help targets, and centered header text. The header and file row have 12 scaled design units of top and bottom clearance inside the window's measured safe area. Terrain's desktop setup places the landscape and event selectors side by side. Its canvas measures 403 of 720 logical units at 1280 × 720 and 365 of 720 at 960 × 540. [Geometry and swipe trace](v0167-task03/editor-layout-and-scroll.txt)
- Results restores the original car banner, track and star placement, score and lap cards, records table, and RESTART action. A separate announcement sits centered above the entire board. It uses RUN END, YOUR BEST SCORE on an improved stored best, or the event title. The board fits beneath it inside the safe area. [Updated Results comparisons](v0167-task03/gallery.md)
- Livery Editor and Tuning & Upgrades are real Garage workspaces. The active #109 claim overlaps `game/scripts/ui/garage.gd`. The provided single-file patch was applied and tested in a disposable worktree. Task 09 can apply it after claim clearance. The patch brings the shared editor header and straight controls into the creative workspaces, moves the existing Garage Back action into the header, adds Help and keeps test-drive and cosmetic routes. [Active file claim](https://github.com/karllondor/Nitro-Wheelz-/issues/109#issuecomment-7429473316) · [Garage patch](v0167-task03/garage-creative-workspaces.patch) · [Proposal checks](v0167-task03/check-garage-proposal.gd)

Production paths are `game/scripts/boot.gd`, `game/scripts/ui/{race_results,terrain_builder,track_builder,track_editor}.gd`, `game/scripts/ui/v2/nw_ui.gd`, `game/scripts/ui/v2/avatar_circle.gdshader` and `game/scripts/ui/v2/creative/workspace.gd`. Tests and the capture utility live under `game/tests`. Protected art and release identity match the starting commit.

## Task 02 and Task 09 replay connection

`NitroRaceResults.show_race(..., stats = {}, on_watch_replay = Callable())` and `show_event(..., stats, event, on_watch_replay = Callable())` accept an optional trailing callback. Existing call sites retain the same positional arguments. Task 09 supplies a valid callback for the just-finished run when Task 02 reports playback data. Omit the argument on paths where playback is unavailable. WATCH REPLAY appears with a valid callback. RESTART and the event's DRIVE AGAIN continue to call the existing restart action. Tests pressed both independently and compared the record file hash before and after. [Task 02 coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/114#issuecomment-7439075545) · [Task 09 coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/113#issuecomment-7439076470)

## Verification

| Acceptance | Result |
| --- | --- |
| Python foundation, protected-art manifest against `origin/main`, and direct diff against QA v0.1.66 | PASS |
| Full pinned Godot suite including import, 96 logged test starts and three multiplayer regression runs | PASS on the initial Task 03 revision |
| Owner correction, Results / editor-return / event regression scripts and production RESTART | PASS |
| Home pointer navigation, controller D-pad focus, editor touch Help, modal-first system Back and duplicate suppression | PASS with synthetic events in the native Godot UI |
| Dirty track Back confirmation, cancellation, Save As, Open, Drive and Edit Track round trip | PASS |
| Node and tile gestures, file history and save behavior, and slow/fast/reverse scrolling | PASS |
| Centered announcement above the entire board and silhouette, independent Restart, Edit, Menu and Watch Replay callbacks, session-only event scoring | PASS |
| Livery/Tuning proposal routing, Help, system Back, equal tuning actions and existing cosmetic/tuning tests | PASS on the disposable patched checkout |
| Native Linux Compatibility before/after matrix | PASS at 360 × 800, 390 × 844, 960 × 540, 1280 × 720 and 1920 × 1080 |
| Actual Android portrait on API 35/36 and a physical handset | NOT RUN. Portrait evidence uses simulated safe insets. |
| Physical Xbox pad, Windows, and Web | NOT RUN locally |

Portrait captures use 6/24/9/24 px left/top/right/bottom insets. Layout tests separately use a 16 px bottom inset to cover asymmetric vertical safe areas. Some native capture processes log resources still in use at shutdown after saving the frames, including the baseline Garage capture. [Suite summary](v0167-task03/godot-suite.txt) · [Screenshot comparisons](v0167-task03/gallery.md) · [Capture log excerpts](v0167-task03/capture-summary.txt) · [Navigation trace](v0167-task03/navigation.txt)

### Initial Task 03 software-rendered frame samples

One 1280 × 720 run per revision before the owner Results correction on the same X11/llvmpipe display with three llvmpipe threads, 30 warm-up frames and 120 sampled frames on each screen. Fixtures use the blue RYU-32, the same default editor circuit, and matching results data. WATCH REPLAY was omitted in both timing runs. The memory metric is Godot's tracked static memory. The event sample ran slower after the change in this pair, and these measurements describe the software renderer only.

| Screen | Before p50 / p95 ms | After p50 / p95 ms | FPS before / after | Static MiB before / after |
| --- | ---: | ---: | ---: | ---: |
| Home | 19.79 / 28.01 | 19.91 / 26.01 | 47.82 / 48.08 | 65.13 / 65.09 |
| Node Editor | 15.96 / 23.97 | 13.09 / 16.57 | 59.43 / 73.68 | 64.40 / 64.45 |
| Run End | 24.46 / 32.04 | 23.24 / 28.89 | 38.44 / 41.45 | 67.93 / 67.95 |
| Your Best Score | 28.02 / 35.17 | 27.96 / 35.94 | 33.85 / 35.25 | 68.42 / 68.57 |
| Pro Event results | 12.16 / 14.66 | 15.95 / 20.08 | 78.99 / 61.74 | 69.20 / 68.71 |

[Raw timing trace](v0167-task03/timing.txt)

## Reproduction

Run the Godot suite from the repository root with isolated writable `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME`. The Task 03 regressions extend the existing suite entries. Use a native display to capture the requested resolutions. Run the same capture script against both worktrees using an absolute script path, with `WATCH_REPLAY=1` on the Task 03 worktree if demonstrating the action. Omit `SAFE` for desktop captures.

```sh
python3 -m unittest discover -s tests -p 'test_*.py' -v
python3 tools/check_project.py --base-ref origin/main
bash tools/run_godot_checks.sh

SAFE=12,48,18,48 OUT_DIR=/absolute/captures WATCH_REPLAY=1 PAGES=home,node,tile,terrain,results \
  godot --path game --rendering-driver opengl3 --resolution 360x800 \
  --script res://tests/capture_v0167_task03.gd
```

After the Garage claim is cleared, validate the patch on the reviewed integration checkout.

```sh
git apply --check docs/dev/handoffs/v0167-task03/garage-creative-workspaces.patch
git apply docs/dev/handoffs/v0167-task03/garage-creative-workspaces.patch
godot --headless --path game --script "$PWD/docs/dev/handoffs/v0167-task03/check-garage-proposal.gd"
```
