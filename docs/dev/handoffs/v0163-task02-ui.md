# v0.1.63 Task 02 — Responsive desktop & Web UI

```text
ISSUE / CLAIM / OWNER:      Task 02 (owner QA: oversized menus, overlapping garage, glyph boxes on Web, wrong HUD positions,
                            desktop speedometer must be analogue). Reassigned from GPT-6.2 Sol. No GitHub issue claim made.
MODEL / TOOL VERSIONS:      Claude Sonnet 5.5 (claude-sonnet-5-5), effort high. Godot 4.7.2.stable.official.ed1daf0bf (Linux headless +
                            xvfb/GL Compatibility for screenshots), Python 3 + Pillow 13.
BASE BRANCH + SHA:          qa-channel @ ff2926944f0d76a8df63368ef9394c743e6846b8 (v0.1.62)
WORK BRANCH + HEAD SHA:     feat/v0163-desktop-ui — head SHA is the last commit on the branch (see the delivery message)
OTHER OPEN PRs REVIEWED:    #36 (PC/Web HUD, already in the base; this task replaces its digital telemetry with the dial layout),
                            #15, #30, #32, #35, #38 (no overlapping files touched). Nothing merged, no PR opened.
PATHS TOUCHED:              game/scripts/boot.gd, scripts/ui/{hud_style,race_hud,race_pause,garage,settings_panel,race_desktop_actions}.gd,
                            NEW scripts/ui/ui_icons.gd, tests (below), tools/run_godot_checks.sh (2 test names added)
PATHS NOT TOUCHED:          race.gd, project.godot, audio, terrain, physics, scoring, race_results.gd, race_touch.gd, VERSION, workflows,
                            qa-channel, main.
```

## Root cause (why the desktop UI was too big / broken)
The project stretches `canvas_items` / `expand` from 1280x720. A node never sees real pixels: a 1920x1080 window reports a
1280x720 viewport, 2560x1440 also 1280x720, 800x600 reports 1280x960. All menu sizes were hard-coded phone numbers (74 px
buttons, 26 px fonts) so a 1080p desktop got 111 px buttons and 39 px type; 800x600 got tiny HUD. The old desktop HUD metrics
were fed that virtual size too. Garage controls were fractions of the screen with fixed fonts (overlap). The Exo 2 subset
has none of ◀ ▶ ▸ ▾ ✎ ↻ ★ ▲ ● (checked with `Font.has_char`), and a Web export has no system fallback, so they were boxes.

## Implementation
* `hud_style.gd`: `stretch_scale(vp)` (real pixels per UI unit; 1.0 for a degenerate/headless window), `desktop_unit`
  (0.88–1.6 from window height), `fitted_metrics`/`live_metrics` (desktop HUD in design px scaled to the viewport),
  `menu_metrics` (compact menu sizes), `desktop_theme`, `profile_override` (tests/tools only). Mobile `metrics()` is unchanged.
* HUD (`race_hud.gd`, `desktop_metrics`): TOP LEFT track name, LAP x/3, lap time, chase/last lap, three-segment lap progress;
  TOP RIGHT banked score card + CAMERA + PAUSE; BOTTOM LEFT minimap card; BOTTOM RIGHT analogue 270° dial, smoothed moving needle,
  digital km/h, drift chip, reserved strip below for NITRO. Panels ~61 % opaque dark glass, Exo 2, accent edge. ★ in the chase
  line is drawn as a vector star (`_rich_text`). Mobile drawing path is untouched (`_draw_gauge(..., desktop=false)` identical).
* `ui_icons.gd`: 14 tiny SVG icons embedded as strings, rasterised with `Image.load_svg_from_string` at real-pixel size, cached
  (same mechanism the time-of-day selector already uses on Android). Used on BACK, RESUME, RESTART, EDIT, fold chevron, CAMERA,
  PAUSE, profile star, DRIVE.
* `boot.gd`: `compact` mode on pc/web — one-column compact main menu (no scrolling at 800x600+), two-column track list, setup,
  developer grid, keyboard hint text for desktop, BACK footer with chevron, relayout on window resize. Phone path keeps all numbers.
* `race_pause.gd`: compact panel (≈ 430–670 real px), icons, rebuilds on resize. `settings_panel.gd`: `row_scale` param.
* `garage.gd`: container layout (preview left, controls right; stacked in narrow windows) — no overlaps; phone layout unchanged.
* `race_desktop_actions.gd`: CAMERA/PAUSE rectangles from `live_metrics`, icons; focus mode stays NONE on purpose (keys C / Esc).

## Tests (all run here, Godot 4.7.2 headless)
| Test | Result |
|---|---|
| `desktop_hud_layout_test` (rewritten: 11 real window sizes × PC/Web incl. 640x360, 800x600, 1366x768, 2560x1440, 21:9, 3440x1440, 4K, portrait; corner placement, overlaps, real-px sizes, needle, live race + real mouse clicks CAMERA/PAUSE; mobile metrics hash == v0.1.62) | PASS |
| `ui_desktop_layout_test` (new: 8 menu pages + pause + garage × 6 sizes × PC/Web: off-screen, overlap, button/font real-px bounds, no scroll on short pages, BACK visible, **every character exists in Exo 2**, real clicks, keyboard focus/ui_down/ui_accept/ui_cancel) | PASS |
| `ui_icons_test` (new) | PASS |
| `main_menu_test`, `android_ux_rescue_test` (now pins profile `mobile`), `player_profile_test`, `track_management_test`, `e30_factory_car_test`, `factory_models_test` (adapted to nested garage / icon star / bullet caption) | PASS |
| Full `tools/run_godot_checks.sh` | see delivery message for the final run |
Negative controls: oversized button, a "▶" caption and a map card under the dial each make the new tests FAIL (verified, then reverted).
Mobile regression guard: `STYLE.metrics(size,"mobile")` hashes for 6 sizes identical to v0.1.62; Android menu test passes under the mobile profile; mobile screenshots of main/settings/setup/dev/build are pixel-identical before/after (drive/profile differ only by saved data, race/garage by live 3D motion).

## Evidence (real renders: xvfb + GL Compatibility, Mesa software GL)
`docs/dev/handoffs/evidence/v0163-task02-ui/*.jpg` — before (v0.1.62) | after, at 1920x1080, 1280x720, 800x600 for main, drive,
setup, settings, developer, garage, race HUD, pause; plus 2560x1440, 3440x1440 ultrawide, Web profile and an unchanged-mobile HUD.
Capture tool: `game/tests/capture_desktop_ui.gd` (see its header for the command).

## race.gd integration hooks (race.gd NOT changed)
* **Nitro**: `hud.nitro = 0.0..1.0` (fraction of the tank) once a nitro system exists; default `-1` draws nothing and keeps the strip empty.
* No other hook needed: `hud.speed`, `hud.drift_degrees`, `hud.lap`, `hud.track_progress`, `hud.current_lap_time`, `hud.last_lap_time`, `hud.score`,
  `hud.race_time` are already set every frame. `desktop_actions` visibility logic in race.gd works as is.

## Investigation: where personal bests / race history are shown (no schema change)
Storage: `user://nitro_local_runs.json` (`NitroRaceResults.STORAGE`), array of `{track_id, seconds, score, stars, laps, date, driver, car}`,
capped at 250 runs, written in `show_race()` only when `record_allowed()` (not REAL_POWER_TEST; multiplayer / Park / events keep no records).
Displayed in: (1) racing HUD chase line — `race.gd::_local_best_score` → `hud.best_score` ("CHASING n / NEXT ★n / NEW BEST / ALL STARS");
(2) results screen — hero "NEW PERSONAL BEST / x PTS TO YOUR BEST", time delta, and **TOP RUNS** table (top 5 by points: #, driver, car, stars, time, points);
(3) DRIVE track list and race-setup TRACK button — `boot._best()` "BEST n PTS / NO RUN YET"; (4) Player Card — per-track best time/points/stars + total stars
(`PlayerProgress.rows`), main-menu profile chip star total. NOT shown anywhere: the full chronological run history (only the top 5 per track is visible),
per-lap bests outside the results screen, anything in the pause menu or garage. Records are keyed by track id; editor tracks use a geometry fingerprint id.

## Remaining limitations / NOT RUN
* NOT RUN: real browser/Web export (icons rely on `Image.load_svg_from_string` — already used by the lighting selector on Android), physical
  mouse/keyboard, Windows/macOS, Android device. Screenshots are software-GL Linux only.
* Not converted (outside owner scope; still use missing glyphs, fine on Android, boxes on Web): `terrain_builder.gd` (◀ ▶ ↻ ↶ ↷ ✋), `track_builder.gd`/`track_editor.gd` (↶),
  `park_tutorial.gd`/`park_environment.gd` arrows/●, `touch_diagnostics.gd` ✕, `net_race.gd` ▼, `player_progress.star_text` (★☆, used on phone only now),
  `race_results.gd` ▲ (large results panel intentionally untouched), multiplayer lobby layout, `park_guide.gd` card still uses mobile metrics.
* The DEVELOPER page still scrolls at ≤ 1080p (it is long; BACK stays pinned). The DRIVE list scrolls once the player has several saved tracks.
* Desktop HUD CAMERA/PAUSE buttons are mouse-only by design (C / Esc are the keyboard path).
* Garage 3D preview is large on wide windows by design (fits the car to the card).
* CHANGELOG.md / HANDOFF.md / QA_MATRIX.md not edited (avoid conflicts with parallel branches); VERSION untouched.

## Next safe action
Owner/QA: run the Linux and Web exports of this branch and compare against the evidence sheets; if approved, integrate by PR into the QA channel.
