# Issue #91 — UI/UX 2.0 Task 01 (main UI/UX experience) — Claude Code handoff

```text
ISSUE / CLAIM / OWNER: #91 (UI/UX 2.0), claim comment 7324271469 (2026-12-01). Owner: Karll.
MODEL / TOOL VERSIONS: Claude Opus 5.5 (claude-opus-5-5), effort "high" as set by the owner in the session (/effort high);
  Claude Code 2.1.333; Godot 4.7.2.stable.official.ed1daf0bf (matches .godot-version 4.7.2-stable); Python 3 + Pillow 10.2;
  no subagents, no workflows.
BASE BRANCH + SHA: qa-channel 49a888eaec43a7689fd55853491ec5d61917da88 (QA v0.1.64 "unified rendering and Drift Park").
WORK BRANCH + HEAD SHA: feat/v0165-ui-v2-main-experience — code head 9472ed0 (all CI green); this handoff commit on top.
OTHER OPEN PRs REVIEWED: #84-#88 (v0.1.64 rendering / web QA drafts: renderer, shadows, web menu QA — no overlap with
  the menu scripts changed here except #84 web-menu QA runtime checks, which drive the menu by node names that are kept),
  #36/#38/#35/#32/#30/#15 (older drafts; not touched). Rejected preview 6547e00 NOT used; foundation 4668cf8 not cherry-
  picked (its tokens / goals are re-implemented here in one theme, its test failed in CI).
PATHS TOUCHED: game/scripts/boot.gd, game/scripts/ui/{garage,race_pause,race_results,busy_overlay,settings_panel,
  lighting_selector,mobile_modal,ui_icons}.gd, game/scripts/net/{multiplayer_lobby,net_results}.gd (visual layer only),
  NEW game/scripts/ui/v2/*, NEW game/assets/ui/v2/hero/*, NEW game/tests/{capture_ui_v2,render_ui_v2_art}.gd,
  tests main_menu_test / ui_desktop_layout_test / android_ux_rescue_test / three_circuit_checks (legacy look assertions
  replaced, see below), tools/ui_v2_evidence.py, docs/dev/handoffs/*.
PATHS NOT TOUCHED: physics / driving, scoring + scoring_palette, race HUD + race_touch (steering, pedals, signature
  handbrake), camera, renderer / lighting, track format / editors, player_track_store, saves (nitro_*.cfg / runs JSON
  formats), net_protocol / net_session, audio, Android export / signing, VERSION / project.godot version, approved assets.
```

## Owner instructions applied

- Task file `NITRO-WHEELZ-v0165-TASK-01.md` (four screen families, one design system, real data only).
- Session instruction (2026-12-01) **supersedes the task file's mobile-landscape line: mobile is portrait-only**
  (720x1280, 1080x1920, 1080x2160, 1080x2400, 1440x3200); desktop landscape 1280x720 / 1920x1080 / 2560x1440 / 3440x1440.
  No orientation switching was added; Android stays `window/handheld/orientation=1` (portrait). The portrait originals
  (mobile-main / garage / track-select / results) are therefore used as the direct phone references.
- Draft PR targets `qa-channel` (session instruction), not `integration/ui-ux-v2` (task file). No merge, APK or version
  stamp.

## Design system (one theme, reusable native Controls)

`game/scripts/ui/v2/`:
| File | What |
|---|---|
| `nw_tokens.gd` | DESIGN_TOKENS.json colours / type / spacing / states; responsive `layout()` = mode (portrait → phone layout), design unit `u`, safe-area insets (DisplayServer safe area on devices, simulated in tests), targets; WCAG contrast helper |
| `nw_theme.gd` | ONE generated `Theme`: Button / PanelContainer / Label variations (NWPrimary, NWNav, NWNavPrimary, NWSelected, NWGhost, NWDanger, NWTab(On), NWCardButton/Selected, NWCard, NWGlass, NWInset, NWModal, NWTitle…NWSmall); white focus ring separate from orange selection; disabled / pressed (face sinks, hit rect fixed) |
| `nw_ui.gd` | factories: nav tile, button, heading (orange slash), caption, stars (3, current system), stat row with provenance tag, meter (real fractions only), track map, avatar, top bar + profile chip, key hints, card |
| `nw_nav_button.gd` | angled icon-led nav tile (native Button; draws only the divider and >> chevrons) |
| `nw_backdrop.gd` | carbon base + one cached radial glow + flat angled strokes (no shader, no blur) |
| `nw_track_map.gd` | outline from the compiled track geometry (track_dna), open routes never closed (#18) |
| `nw_data.gd` | read-only adapters: profile, three-star total, best records, local leaderboard (points then time, UNKNOWN kept), car facts with provenance (profile JSON / ADR-010), compiled geometry cache, Park progress, hero art |
| `nw_graphics_settings.gd` | SETTINGS > GRAPHICS: the existing 5 render profiles + 5 legacy profiles (one setting), surface polish, tree shadows — same dev_settings keys as DEVELOPER |

`ui_icons.gd` gains 33 original 24-unit vector icons (garage, tracks, people, wrench, gear, drift, cone, trophy, timer,
flag, user, trash, lan, sun, paint, wheel, stats, weight, exit, …) rasterised by the existing on-demand SVG cache.

## Screen families

| Family | Screen | Implementation | Reference |
|---|---|---|---|
| A | Main menu | header (original logo, real avatar / name / 3-star total chip), angled nav DRIFT NOW · GARAGE · TRACKS · MULTIPLAYER · BUILDER · SETTINGS, hero of the selected car, cards PARK (real lesson progress) · YOUR CAR · PERSONAL BEST (real best time / points + compiled outline); DEVELOPER / QUIT; phone: logo bar, hero, DRIFT NOW, tiles + PARK | pc-main.png, mobile-main-portrait.png |
| A | Your Race | track panel (outline, kind, length, best score / time, stars n/3, CHANGE), car panel (hero, paint, note, CHANGE), time of day, sticky DRIVE | pc-track-select / composition |
| B | Track Select | category rail (circuits / my tracks / trash / random), cards with outline + stars + best, inspector following focus / hover, one-tap pick keeps the v0.1.35 return contract | pc-track-select.png, mobile-track-select-portrait.png |
| B | My Tracks / Trash | MY TRACKS cards with EDIT / RENAME / DELETE (existing confirmations, SHA guards), TRACK TRASH → RESTORE | sprint-02 my tracks |
| B | Garage / car selection | one live SubViewport preview (stops when hidden), darker brand studio, livery presets + PAINT / WHEELS / SIGNATURE (autosaved per car), CAR FACTS with PUBLISHED / ESTIMATE / OWNER SPEC / GAME tags + source line, collection cards (thumb of the in-game model), TRACK, BACK / DRIVE | pc-garage.png, mobile-garage-portrait.png |
| C | Pause | PAUSED // + RESUME / RESTART / (EDIT TRACK) / (Park extras) / GARAGE-MENU left; TIME OF DAY / VEHICLE LIGHTS / SOUND & STYLE right; phone single column | sprint-01 pause |
| C | Settings | tabs SOUND & STYLE (existing panel), GRAPHICS (existing choices), CONTROLS (read-only bindings) | sprint-01 settings |
| C | Loading | no permanent bar (spinner; determinate bar only for real progress); landscape = selected car hero + logo; phone keeps the owner's key-art poster | sprint-01 loading |
| C | Race results | same board / data / record rules, v2 panels, orange actions, brand glow | pc-results.png |
| C | Player card / Leaderboards | avatar + name + look, total stars / tracks / runs, tracks driven (tap = drive again) + RECORDS; local top runs per track # / DRIVER / CAR / STARS / TIME / POINTS | sprint-01 profile, sprint-02 leaderboards |
| D | Lobby | menu tiles HOST GAME / HOST PARK / JOIN GAME / HOTSPOT HOW-TO; ready room roster cards (car thumbs, READY), session panel (host track ◀ ▶, time of day, Park-only collisions), READY / START (disabled reason) / LEAVE, connection line | sprint-02 lobby |
| D | Session results | v2 modal, "this session only, not saved" | — |

Unsupported mockup content was NOT built: XP, currency, levels, daily challenges, car ownership counts, unlocks, tuning
/ upgrades, rarity classes, ghosts, five stars, room codes, global ranking, invented performance ratings.

## Legacy assertions replaced (equivalent or stronger)

| Test | Old assertion | Now |
|---|---|---|
| main_menu_test | page buttons == DRIVE, PARK, LOCAL MULTIPLAYER, GARAGE, TRACK BUILDER, SETTINGS | nav rail order DRIFT NOW…SETTINGS (v0.1.64 node names), DRIFT NOW focused primary, PARK / car / PB cards + chip + DEVELOPER present, routes of PARK / TRACKS / MULTIPLAYER / PROFILE pressed and verified |
| ui_desktop_layout_test | real-px caps (≤118 px buttons, ≤34 px fonts), pause ≤46 % wide centred modal, accent-colour focus, BACK = last footer button, label/button overlap on unclipped rects | window-relative caps (row ≤12 %, card ≤26 % of height, font ≤5 %), 10.5 px readability floor kept; pause columns ≤42 % each; white focus ring; BACK by `nw_back`; overlaps judged on scroll-clipped visible rects; portrait windows use the phone layout (lists may scroll) |
| android_ux_rescue_test | BACK caption starts with ◀ | BACK has the `nw_back` marker + vector chevron (all other checks unchanged) |
| three_circuit_checks (device) | `page.get_node("Setup drive")` | `find_child("Setup drive")` (DRIVE is the sticky footer action) |

## Input, navigation, accessibility

- Every interactive element is a native `Button` / `LineEdit` / `HSlider` with `FOCUS_ALL`; keyboard / Xbox use the
  built-in `ui_*` actions (directional focus, `ui_accept`, `ui_cancel`). First focus: DRIFT NOW (main), the first action
  elsewhere, RESUME (pause), CANCEL (confirmations), the selected car (desktop garage). Guide / Share are never used.
- Android BACK / Escape / controller B: unchanged handlers (boot `go_back()` now finds BACK by its `nw_back` marker;
  double-BACK-to-exit on the phone main menu unchanged; garage BACK; lobby own handler).
- Focus is a white 3-unit ring (token FOCUS), independent of selection (orange edge + fill); disabled = subdued + reason
  (tooltip / label, e.g. START "both players ready and the track confirmed").
- Phone targets: nav tiles 88 design units (= ~50 dp on a 411 dp-wide phone), primary 120, footer BACK / DRIVE 96;
  lists scroll in NitroTouchScroll (drag cancels the touched button); BACK and the primary action stay in a sticky footer.
- Safe area: NWTokens reads `DisplayServer.get_display_safe_area()` on devices (simulated in evidence).
- Contrast (WCAG 2.x, computed from the token hex values): text #F8F9FC on carbon 17.74:1; muted on panel 9.89:1;
  disabled text on disabled fill 5.97:1; gold on panel 10.76:1; orange kicker on panel 8.71:1; white on the selected
  fill #63300C 10.18:1; white on the primary face #E46F00 3.03:1 (passes 3:1 for large bold text only — primary captions
  are >= 20-unit ExtraBold); white on the raw action orange #FF8200 would be 2.36:1 and is not used for text.

## Tests

| Check | Result |
|---|---|
| `python3 tools/check_project.py --base-ref origin/main` (art lock, SemVer, asset hashes) | PASS |
| `python3 tools/check_large_files.py` | PASS |
| `python3 -m unittest discover -s tests -p 'test_*.py'` (8) | PASS |
| Pinned Godot import (`--editor --import`) | PASS (no errors) |
| Focused UI tests: main_menu, player_profile, brand_pause_surface, pause_single_press, multiplayer_lobby, loading_screen, results_screen, ui_icons, ui_desktop_layout (6 window sizes × PC/Web, incl. saved-track fixture), android_ux_rescue, track_management, net_race | PASS |
| Remaining 70 tests of `run_godot_checks.sh`, run individually with isolated user dirs | PASS |
| `tools/run_godot_checks.sh` full sequential run #1 | FAIL at ui_desktop_layout_test (800x600 track select overflow with saved tracks) → fixed (adaptive grid columns), re-verified |
| `tools/run_godot_checks.sh` local run #2 | NOT VALID (ui_desktop_layout_test hit its 150 s limit while three other Godot processes ran in parallel); superseded by CI |
| CI "Godot pinned import and smoke" (full sequential run_godot_checks.sh + net rounds) | first FAIL (800x600 garage header with the RYU-32 left selected by an earlier test → stat-row fix, negative control reproduced locally), then audio_lifecycle_test time budget on the runner (not reproduced locally); **PASS** on 9472ed0 |
| CI Android debug APK build, Foundation checks | PASS |
| CI native desktop export + exported Linux runtime OCR QA | **PASS** on 9472ed0 (re-run; first attempt failed once on an intermittent engine log line, see below) |
| Physical Android (portrait phone), Xbox controller hardware, Web browser build | **NOT RUN** |

## Exported runtime QA (tools/qa_linux_runtime.py, CI)

The OCR-driven check of the shipped Linux build encoded v0.1.64 captions and layout; three harness updates were needed
(all in `tools/qa_platform_runtime.py`, documented in the commits): click DRIFT NOW (not DRIVE) on the main menu;
re-press the last found point when a pressed control's caption becomes unreadable (a release-build quirk drops the
first click's release after the welcome page — reproduced with XTest locally on BOTH the v0.1.64 base export and this
branch); look for pause options under their own card title (right column) instead of under the centred PAUSED heading.
The UI side removed a second OCR match ("ESC RESUME" hint → "ESC BACK TO RACE") and the Park card's "FREE DRIVE" line.
With these, every scripted flow passes (welcome, DRIFT NOW → YOUR RACE → race, throttle, HUD pause / resume, restart,
GARAGE / MENU, Park, camera cycle, four time-of-day presets, headlights AUTO / ON / OFF, brake lamps).
The run on 9472ed0 then failed its final log scan on one engine error line: "Attempt to disconnect a nonexistent
connection from root Window, signal focus_entered / tree_exited, callable ''" (the pattern of a Popup — e.g. a
tooltip — torn down during a scene change). It never appears in the 11 base runs; it was NOT reproduced locally with
the exported release build replaying the same clicks at full speed or at --max-fps 8. A re-run of the same job on the
same commit **passed** with no such line, so it is intermittent; recorded as a follow-up (watch for it in Task 03/04 runs).

## Known limitations / deviations

- Hero art is a studio render of the in-game models, not the reference's cinematic scene (no event venue, smoke or
  livery decals: those would be invented art or need an approved render). Replaceable asset, see PROVENANCE.md.
- No physical-device QA: phone layouts and safe areas are simulated viewports; 48 dp is derived from width (411 dp).
- 800x600 (task-file minimum): main-menu bottom cards clip their secondary text; all controls stay on screen.
- White on the orange primary face is 3.03:1: large-text AA only. Normal-text AA (4.5:1) needs a face around #B34D00
  (#C25500 is only 4.34:1) — owner decision on the brand look.
- Results board keeps its v0.1.16 custom-drawn layout (restyled, safe-top aware); not re-composed like pc-results.png
  (left hero car) because its layout is covered by existing results tests.
- The Track Builder / Node Editor / Terrain Builder screens are Task 02 and keep their current UI.
- The race HUD, touch controls and signature handbrake are Task 03 and are untouched.
- Design-branch import of the 17 missing originals (task file §2) was prepared and verified (24/24 manifest matches,
  7 on-branch files byte-identical) but the push to `design/ui-ux-v2` was blocked by the session's permission policy;
  owner action needed.

## Next safe action

1. Owner reviews the comparisons in `docs/dev/handoffs/evidence/ui-v2/task-01/comparisons/` and a real phone build.
2. Decide: orange primary contrast, hero art direction (studio vs approved venue render), design-branch import push.
3. Then Task 02 (Creative tools) or Task 03 (HUD) on top of this branch's `scripts/ui/v2` system.
