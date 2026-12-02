# Issue #91 — UI/UX 2.0 Task 01 owner visual polish (2026-12-02, Claude)

Implements every decision in [ui-v2-task-01-owner-polish.md](ui-v2-task-01-owner-polish.md) (owner review commit
`56c6a53761d38456c3ed2a0295a5be14b691d6c1`). Evidence: [evidence/ui-v2/task-01/owner-polish-20261202/](evidence/ui-v2/task-01/owner-polish-20261202/).

```text
ISSUE / CLAIM / OWNER: #91 (UI/UX 2.0 Task 01), draft PR #95, owner polish decisions of 2026-12-01
MODEL / TOOL VERSIONS: Claude Opus 5.5 (claude-opus-5-5) in Claude Code 2.1.334, no subagents; Godot 4.7.2.stable.official.ed1daf0bf
                       (GL Compatibility, Mesa 25.2.8 llvmpipe under Xvfb for captures); Python 3.12.3 + Pillow 10.2.0;
                       gh 2.45.0; git 2.43.0
BASE BRANCH + SHA: qa-channel 49a888eaec43a7689fd55853491ec5d61917da88 (unchanged base of PR #95)
WORK BRANCH + HEAD SHA: feat/v0165-ui-v2-main-experience — implementation ff4d888, CI fixes 2780a23 / 356505c /
                       00fbc05 (all five CI workflows green on 00fbc05); later commits are docs only (see PR #95)
OTHER OPEN PRs REVIEWED: gh pr list at start; no other PR touches game/scripts/ui/v2, race_results.gd or garage.gd
PATHS TOUCHED / PATHS NOT TOUCHED: see "Files" below. NOT touched: project.godot, VERSION, renderer / environment presets,
                       car models and materials, HUD / touch / handbrake, driving, scoring, saves, networking, identity.
WHY THIS FIX / USER EVIDENCE: owner QA screenshots + decisions (owner-review-20261201/, SHA256SUMS verified 9/9)
IMPLEMENTATION + EXACT FILE/FUNCTION: see sections 1-6
TESTS: see "Tests"
ANDROID / WEB / DESKTOP DEVICE PROOF: desktop Linux runtime captures only (Xvfb + llvmpipe). Physical Android: NOT RUN.
                       Web export: NOT RUN. Windows export: NOT RUN.
APP VERSION / ARTIFACT LINK: none — no APK, no build, no version stamp (VERSION / project.godot stay 0.1.64)
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED: see "Risks"
WHAT REMAINS / WHY: (1) owner visual acceptance (incl. the focus ring's dark gap, a small change made for the CI
                       OCR); (2) physical phone QA (Task 04); (3) 800x600 main cards (found
                       during the fix, NOT changed, owner decision): "PERSONAL BEST" caption breaks inside the word and
                       the car subtitle's second line is hidden by max_lines_visible — the clipping audit does not count
                       lines hidden by max_lines_visible. The CI regression (Park title) is fixed — see below
NEXT SAFE ACTION FOR THE NEXT AGENT: owner review; keep PR #95 a draft until accepted; no merge / APK
```

## 0. Owner assets and design branch

- `Nitro-Wheelz-v0165-owner-polish-assets.zip` extracted into the repository root →
  `docs/dev/handoffs/evidence/ui-v2/task-01/owner-review-20261201/` (art/garage-background.png,
  art/garage-hero-direction.png, screenshots/01-06 *.webp, SHA256SUMS.txt). `sha256sum -c`: **9/9 OK**. Committed as the
  original binaries (unchanged).
- The 17 missing original references (9 `references/*`, 8 `sprint-01/*`) were imported **byte-identical** to
  `design/ui-ux-v2` with normal permission approval: commit `62b986d` (3bb0b24..62b986d), SHA-256 checked against
  `TRANSFER_MANIFEST.json` (24/24 entries match; the 7 already-present files identical), remote paths confirmed with
  `gh api`. The branch now holds all 32 PNGs. Nothing regenerated.

## 1. Primary buttons and every button face (owner §1, §3)

Root cause of the clipping the owner saw: v0.1.65 faces were `StyleBoxFlat` with `skew` (plus shadow / expand margins),
which draw OUTSIDE the control rect; a `ScrollContainer` (clip_contents) or the window edge cut the overhang (left edge of
the main rail, track cards, pause). Captions were additionally truncated where `expand_icon` buttons did not count their
icon in the minimum width.

- NEW `game/scripts/ui/v2/nw_slant_box.gd` (`NWSlantBox`, a GDScript `StyleBox`): slanted parallelogram or chamfered panel
  drawn entirely INSIDE its rect: two-stop vertical automotive gradient, top sheen, lower lip, anti-aliased edge and a
  restrained glow in the inset. Hit rectangles unchanged.
- `nw_tokens.gd`: stronger lean (`LEAN` 0.30, `LEAN_NAV` 0.36, `LEAN_CARD` 0.14 run per px of height; was skew 0.16),
  insets, approved primary gradient around #B34D00 (`PRIMARY_TOP/MID/BOTTOM` #B65000 / #A84800 / #7E3500), hover, pressed,
  selected recipes.
- `nw_theme.gd`: `recipe(kind, state)` + `face()` for every button family (plain, nav, primary, selected, ghost, danger,
  chip, tab, segment, card); #FF8200 edge on primary / selected; white `focus_ring()` independent of selection; pressed face
  sinks 2 units; disabled grey. Ice White caption contrast on every gradient stop and state: **4.77–10.65 : 1** (checked by
  `ui_v2_polish_test`). Selected chips / the active tab keep the normal inset so selecting never changes a row's height.
  New `NWSegment` / `NWSegmentOn` for the time-of-day / lights pickers (gentler lean, tighter side padding).
- `nw_ui.gd`: `button()` no longer clips captions; `fit_caption()` sizes icon buttons to icon + caption;
  `pad_to_face()`.
- More breathing room: larger content margins (inset + lean run + 14 units), card padding from the theme, wrapping
  instead of ellipsis for secondary text (`boot.gd` cards, garage title / cosmetics, records tabs), Records' CAR column
  dropped below 760 units of table width, My Tracks actions in a flow container.

## 2. Hero, backdrop and car overexposure (owner §2, §5)

- `game/assets/ui/v2/backdrop/garage_background.png`: byte-identical copy of the approved plate (sha 6ad66f8b…), see its
  PROVENANCE.md. `nw_backdrop.gd` cover-fits it behind every menu (main: plate with side / bottom / header shades; other
  pages: plate under an 80–84 % carbon veil; portrait main: plate above the tiles). The plate's painted lettering is
  scenery; the official SVG logo is always the brand mark.
- The actual in-game car is layered separately: `render_ui_v2_art.gd` re-renders all five heroes from the in-game car nodes
  with their own contact shadow and a mirrored, faded reflection; `hero_boxes.json` lets `NWBackdrop.hero_rect()` stand
  the body on the plate's floor at matching scale on desktop, portrait and the Results banner.
- Overexposure root cause (measured, see evidence `metrics/`): studio omni energies 16 / 12 + lavender ambient with no tone
  mapping clipped the paint. Fix in the render SubViewport's OWN Environment only: balanced key / fill / practicals, AgX,
  per-paint exposure. Blown highlights (all channels ≥ 245, opaque car pixels): white 23.1 % → 7.9 %; red body shading
  restored; the E30 stays golden yellow (median body hue 39° vs 43° in the neutral garage preview; 37° before its
  neutral-key tweak, 60° clipped pure yellow originally).
- Garage live preview (`garage.gd _apply_studio`): ambient 0.80 → 0.42, key 1.15 → 1.55 (directional modelling), AgX tone
  mapping + per-paint exposure on the preview's own WorldEnvironment. Clipped car pixels: E30 16.5 % → 0.0 %, red
  5.3 % → 0.1 %, white 3.4 % → 0.1 %, blue 2.3 % → 0.2 %, flame 2.1 % → 0.0 % (tool:
  `tests/render_ui_v2_garage_exposure.gd`). No model / material / project renderer change.

## 3. Track Select (owner §4)

- `render_ui_v2_tracks.gd` renders each built-in circuit from the actual race scene (golden hour, elevated view of its
  sharpest corner) → `assets/ui/v2/tracks/<id>.jpg` (7 stills, PROVENANCE.md). Cards and the inspector show the still
  cover-cropped with the compiled outline over the corner; stars, kind, best points / time unchanged and real. Player
  tracks keep the outline (no still invented).

## 4. Results — PC and portrait (owner §4)

`race_results.gd`: recomposed toward `references/pc-results.png` / `mobile-results-portrait.png`:
- cinematic banner: approved plate + the run's car (clipping TextureRects), track / laps, angled headline ribbon
  (NEW BEST! / FIRST RUN / FINISHED / event), STARS EARNED with the real tier points;
- score card: DRIFT POINTS dominant, change vs personal best, TIME / RANK / BEST CHAIN;
- angled chamfered panels; icon-led RESTART (primary) and GARAGE / MENU actions; same callbacks and captions.
- Portrait column is scaled to fit between the safe-area insets (status bar and gesture bar).
Real lap times, scores, records and the three-star rules are unchanged; no currency, XP or rewards. The layout keys
(`title`, `hero`, `laps`, `chips`, `top`, `restart`, `menu`) still satisfy `results_screen_test` / `driver_profile_test`.

## 5. Pause and Settings

Theme-wide faces, spacing and angled buttons apply; the time-of-day / lights pickers use the segment faces; the pause
side column fits 800x600 (≤ 42 % of the window). Settings swatches lost their shadow (it was cut by the scroll area).

## 6. Tests and evidence tools

- NEW `game/tests/ui_v2_polish_test.gd` (in `tools/run_godot_checks.sh`): token / contrast / state checks, faces inside
  their rect, and a runtime audit of 11 menu pages + garage, lobby, pause at 800x600, 1280x720, 1920x1080, 3440x1440 and
  portrait 720x1280, 1080x1920 (safe 0,56,0,42), 1080x2400 (safe 0,64,0,42): no face cut by a scroll area or the window,
  no content outside a visible face, no truncated caption, no overflowing label.
- Negative control: the same audit (`UI_POLISH_SCREENS_ONLY=1`) on the owner-review tree 56c6a53 reports **173 problems**
  (144 faces cut by scroll areas, 17 truncated captions, 11 overflowing labels, 1 face past the window) across all 7
  sizes; on this branch **0** over ~5,600 controls.
- `ui_desktop_layout_test.gd`: the focus-ring check accepts the NWSlantBox ring (same contract: white edge ≥ 2 px, no
  fill, distinct from normal); no other assertion changed. Desktop track cards were made 184 units tall to keep the
  existing 26 % card cap.
- `tools/ui_v2_evidence.py`: optional BEFORE / AFTER sheets and the owner direction sheet.

## Tests

All with an isolated `XDG_DATA_HOME` (never the owner's saves), Godot 4.7.2 headless, this machine. Logs:
`evidence/ui-v2/task-01/owner-polish-20261202/logs/`.

| Check | Result |
|---|---|
| `ui_v2_polish_test` (new) | PASS — 0 problems / 5,540 controls, 7 window sizes incl. simulated safe areas |
| negative control: same audit on 56c6a53 | 173 problems (detects the owner-reported clipping) |
| `ui_desktop_layout_test`, `main_menu_test`, `results_screen_test`, `driver_profile_test`, `android_ux_rescue_test`, `e30_factory_car_test`, `white_lada_test`, `garage_audio_test`, `car_factory_default_test` | PASS (final code) |
| `tools/run_godot_checks.sh` full | 80 checks PASS in order, then **stopped at `ui_desktop_layout_test` (150 s limit)**: pre-existing, data-dependent slowness — with the suite's saved data the test takes 188 s on this branch and 186 s on 56c6a53, 21 s with a fresh profile (see `logs/ui_desktop_layout_test_suite_timing.md`); runner limit not changed |
| remaining runner checks after it (`ui_v2_polish_test`, `ui_icons_test`, `audio_lifecycle_test`, `audio_synth_golden_test`, `task05_camera_skid_test`, `task05_camera_loading_test`, `test_net_rounds.py`) | PASS, except `test_net_rounds.py --park`: **pre-existing** timing flakiness — alternating A/B, 3 runs each: 56c6a53 2/3, this branch 2/3, same failure signatures; `--damage` PASS x2; networking untouched |
| **GitHub CI on 00fbc05** (final code) | **all green**: Foundation PASS · Godot import and smoke PASS · Android Debug APK PASS (CI build only, nothing published) · **Native desktop builds PASS** (exported Linux runtime QA: official run + Park presets / lights, `evidence/…/ci/00fbc05_linux_runtime_qa_pass/`) · Web preview SKIPPED (owner decision) |
| GitHub CI on 356505c | Native desktop: past DRIFT NOW / race / throttle, then RESUME not readable (fixed in 00fbc05); Godot suite: `audio_lifecycle_test` failed once — timing-dependent, code identical to 9472ed0, local A/B: this branch 1/15 FAIL, 9472ed0 0/18 (`logs/audio_lifecycle_test_flaky_ab.log`); passes in CI on 00fbc05 |
| GitHub CI on 2780a23 | Native desktop: Park title read; DRIFT NOW not readable when focused (fixed in 356505c) |
| **GitHub CI on 47de722** (`Validate Task 01 owner visual polish`) | Foundation checks PASS · Godot pinned import and smoke PASS (`ui_desktop_layout_test` 103 s, `ui_v2_polish_test` 5,679 controls, all Park LAN rounds) · Android Debug APK PASS (CI build only, nothing published) · Playable Web preview SKIPPED (owner decision: no Web on pull requests) · **Native desktop builds FAIL** — see below |
| Physical Android / iOS, Web export, Windows export, physical controller | **NOT RUN** |

### CI regression: exported Linux runtime QA (Native desktop builds, run 46802335795)

`tools/qa_linux_runtime.py` drives the exported Linux binary under Xvfb and OCRs the screen; `official()` expects the
text `NITRO WHEELZ PARK` with its words on one line (its own unit test "words must share one line in order" passes).
The polished main-menu Park card lets the title wrap, and at 1280x720 it breaks after "WHEELZ"
(`evidence/…/owner-polish-20261202/ci/47de722_linux_export_runtime_failure.png`). This is caused by this branch (the same job
passed on 9472ed0). The QA tool is correct and is not changed.

**Fix (owner-approved 2026-12-02):** `boot.gd` `_fit_one_line()` shrinks the Park card title's font to the label width (down
to 75 % of its size) so it stays on one line; below that it wraps, and the title may now use 3 lines (800x600 shows
"NITRO / WHEELZ / PARK" instead of hiding "PARK"). Guard: `ui_v2_polish_test` now fails when the title wraps at
desktop sizes >= 1280 wide; negative control without the fit: FAIL at 1280x720 and 1920x1080. Local OCR (tesseract)
is not installed here, so the exported-runtime OCR itself is verified only by CI. Evidence: `park-title-fix/`
(captures at 800x600 / 1280x720 / 1920x1080, polish test + negative control, main_menu, ui_desktop_layout,
android_ux_rescue, qa_hotfix, track_management, ui_icons: all PASS).

**Further OCR findings (fixed, same CI job), measured with the CI's tesseract 5.3.4 on real renders** (`ci/ocr_votes.md`,
`ci/ocr_focus_ring_before_after.jpg`): the polished white focus ring sat flush on the orange primary face and, with the
face's bright edge and glow, formed one closed frame around the caption, which tesseract would not read (focused DRIFT
NOW 1/7 variants, RESUME 0/7; removing only the ring: 3/7 and 4/7). Fixes, no QA change: the ring is drawn at the outer
edge of the inset (still inside the rect) with a dark carbon band between ring and face (`NWSlantBox.band`), and DRIFT
NOW has +0.35 em word space (it read "DRIFTNOW"). At 1280x720 (the QA window) DRIFT NOW and RESUME now read 3/7 (pre-polish
2/7). The local exported-build QA was also run (tesseract unpacked from the Ubuntu packages into scratch, nothing
installed): it reached the race with extended waits; on this loaded 4-core machine each OCR search takes 8-16 s, so the
unmodified run times out locally — CI is the reference and passes.

## Risks

- The plate is a 1672 x 941 bitmap: on 3440x1440 it is upscaled (cover); acceptable for a background under shades, noted
  for the owner.
- AgX on the hero / garage preview desaturates very saturated paints slightly; hue was checked for the E30 (in-game
  golden yellow kept, 39° vs 43°).
- Results now loads the hero PNG and the plate on the results screen (two cached textures, no 3D).
- The race renderer, HUD, controls, driving, scoring, saves and networking are untouched (no diff under those paths).

## Files

Code (game/scripts): `ui/v2/nw_slant_box.gd` (new), `ui/v2/nw_tokens.gd`, `ui/v2/nw_theme.gd`, `ui/v2/nw_ui.gd`,
`ui/v2/nw_backdrop.gd`, `ui/v2/nw_data.gd`, `ui/v2/nw_nav_button.gd`, `boot.gd` (layout, hero placement, track cards /
inspector, records, cards), `ui/garage.gd` (studio light, plate behind the preview, wrapping), `ui/race_results.gd`
(Results), `ui/lighting_selector.gd` (segment faces), `ui/settings_panel.gd` (swatch shadow).

Assets (game/assets/ui/v2): `backdrop/garage_background.png` + PROVENANCE.md (new), `tracks/*.jpg` (7) + PROVENANCE.md
(new), `hero/car_*.png` + thumbs re-rendered, `hero/hero_boxes.json` (new), `hero/PROVENANCE.md`.

Tests / tools: `game/tests/ui_v2_polish_test.gd` (new, in run_godot_checks.sh), `render_ui_v2_tracks.gd` (new),
`render_ui_v2_garage_exposure.gd` (new), `render_ui_v2_art.gd` (lighting / compositing), `ui_desktop_layout_test.gd`
(focus-ring type check only), `tools/run_godot_checks.sh`, `tools/ui_v2_evidence.py`.

Docs: this handoff, `ui-v2-task-01-ledger.md`, `evidence/ui-v2/task-01/owner-review-20261201/` (owner originals),
`evidence/ui-v2/task-01/owner-polish-20261202/` (evidence).
