# Issue #48 — shadow stability (v0.1.56)

ISSUE / CLAIM / OWNER: #48, coordinator dispatch comment 7242957016; Claude Code cloud session (Sonnet tier, Medium effort per dispatch), branch `ccr-62874e3b-sbtigb`.
MODEL / TOOL VERSIONS: Claude Code cloud session (per dispatch); Godot 4.7.2-stable (pinned, `GODOT_BIN` downloaded from godot-builds); desktop OpenGL 4.5 compatibility on Mesa llvmpipe (software), 1280x720.
BASE BRANCH + SHA: `qa-channel` @ 8c5b0471abe651e2b0d69800f4ce7e14ea6161cd (identical tree to `main` @ 59d2cb4033ec36031b5912702313c99ac5132585, v0.1.55).
WORK BRANCH + HEAD SHA: `ccr-62874e3b-sbtigb` (see PR head).
OTHER OPEN PRs REVIEWED: #15, #30, #32, #35, #36, #38 (all older, none touch `race_environment.gd`).
PATHS TOUCHED: `game/scripts/lighting/race_environment.gd` (fix); `game/tests/capture_shadow_stability.gd` (+ `.uid`, developer tool); VERSION, project.json, game/project.godot, game/export_presets.cfg (v0.1.56, versionCode 56); tools/channels.env (QA_LAST_VERSION_CODE=55, QA_PREV_* = v0.1.55 per #68); CHANGELOG.md; this handoff + `issue-48-evidence/`.
PATHS NOT TOUCHED: gameplay, physics, cameras, scoring, sky, `soft_shadow.gdshader`, vehicles, terrain/scenery, workflows, NIGHT and DAY light setups.

## Diagnosis (measured, not assumed)
Layer: the **sun directional shadow map** (not the fake `Soft contact shadow`, not procedural tree blobs).
`race_environment.bind()` set `SHADOW_PARALLEL_2_SPLITS`, max distance 110 m and left Godot's default `split_1 = 0.1` and `blend_splits = false`, so the first cascade ends 11 m from the camera. The chase camera sits 13.5–19 m behind the car and 7–9.5 m up (~15–22 m away), so the car and the nearby barriers are drawn from the coarse 110 m cascade. Android uses the 2048 px atlas (`directional_shadow/size.mobile`), roughly 5 cm per texel there. Result in a fixed capture: the car's shadow is faint, smeared and detached from the wheels (a bright gap under the chassis), and its mass changes as the car moves.

## Fix
`race_environment.gd` `bind()`: `directional_shadow_max_distance` 110 → 70, `directional_shadow_split_1` 0.1 → 0.4 (first cascade 28 m), `directional_shadow_blend_splits = true`. Applies only where the sun casts shadows (DAWN, GOLDEN HOUR). Shadow range is shorter (70 m, fade from 56 m): barrier shadows beyond that distance are no longer drawn.

## Measured results (Testandori, GOLDEN HOUR, chase camera, 2048 px atlas, llvmpipe)
Rigid motion test (car + chase camera slide 4 cm x 24; car-shadow mask mass in a fixed window; flat road, so it should be constant):

| | before | after |
|---|---|---|
| max step-to-step change | 6.28 % | 4.32 % |
| CV (stddev/mean) | 0.0209 | 0.0194 |
| shadow mass (denser = attached) | 180 | 285 |

Static shimmer (sub-pixel camera nudge): 0.004 % → 0.003 % GOLDEN HOUR, 0.012 % → 0.008 % DAWN (both were already tiny on this setup). Candidates also tried: blend only (worse: step 8.05 %), split 0.4 / max 70 / blend with normal bias 1.0 (darker, but CV 0.0299).
Captures: `issue-48-evidence/golden-hour-car-before-after.jpg`, `before-chase-golden-hour.jpg`, `after-chase-golden-hour.jpg`, `after-four-presets-both-cameras.jpg` (DAWN, DAY, GOLDEN HOUR, NIGHT x CHASE and TOP-DOWN).

## TESTS
- `tools/run_godot_checks.sh` (pinned Godot 4.7.2): PASS, 95 PASS lines, exit 0, no FAIL (ObjectDB leak warnings at exit are pre-existing).
- `tools/test_release_channel.py`: 14 OK. `tools/check_project.py`, `check_large_files.py`: PASS.
- Harness: `OUT_DIR=… LABEL=… ATLAS=2048 xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_shadow_stability.gd`.

## NOT RUN / LIMITS
- **Android device and Android GL frame time/FPS: NOT RUN.** No hardware in this session. llvmpipe is software GL, so no frame-time claim is made. Performance argument is structural only: same 2-split cascade count, same 2048 atlas, a 70 m range instead of 110 m (smaller shadow-caster set), plus split blending (one extra cascade sample in the blend band).
- The crawl metric is a desktop-software proxy for the owner's phone observation; it did not reproduce a dramatic pulsation, so the fix is a verified improvement of attachment and ~32 % less step jitter, not proof that every Android flicker is gone. Frame-by-frame phone capture with and without cast shadows (issue #48 request) is still needed.
- Reverse changes, Driftwood and per-sky tuning were not captured; NIGHT remains unchanged.

## OWNER CHECKS (max 3)
1. Golden Hour, Testandori, chase camera, stopped then slow drift: shadow attached under the wheels, no crawling.
2. Same with the top-down camera.
3. DAWN, DAY and NIGHT look unchanged; barrier shadows at distance.

NEXT SAFE ACTION: let the `qa-channel` CI produce the v0.1.56 QA APK (versionCode 56) and have the owner run the three checks. No merge to `main`, no STABLE tag.
