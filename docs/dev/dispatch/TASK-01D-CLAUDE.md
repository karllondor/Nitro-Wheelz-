# NITRO WHEELZ: TASK 01D — Image clarity, render scale and anti-aliasing

MODEL: Use the selected Claude model; report its exact name/version and effort. Do not silently switch models. EFFORT: High if available, otherwise the normal bounded coding mode.
ROLE: Senior Godot Graphics Engineer.
EXECUTION: ONE agent. No subagents, parallel model workers or automatic maximum-effort escalation. Astra owns shadows; the coordinator owns Web and integration.

## Verified base and branch

REPOSITORY: https://github.com/karllondor/Nitro-Wheelz-
EXACT BASE: `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`
BASE BRANCH: `fix/v0164-shadow-receivers` (draft PR #83, not merged)
WORK BRANCH: `feat/v0164-task01d-image-quality`
INITIAL DRAFT PR TARGET: `fix/v0164-shadow-receivers`
Current QA is v0.1.63 at `a3ff84149e0383101ad64260f8218088cb9bc43a`.

Read AGENTS.md, coordination instructions, open PRs and the wave-2 dispatch. Inspect working-tree state and exact SHA before editing. Read the 01B/01A handoffs and repository evidence, existing `render_quality.gd`, `race_environment.gd`, `render_quality_test.gd`, `capture_rendering_quality.gd`, and `game/project.godot`. The current menu/camera Web failure belongs to the coordinator; do not fix or mask it.

## Owner evidence available in the repository

https://github.com/karllondor/Nitro-Wheelz-/blob/f019c4b946312e0bccbe77f596c00ad1be8fff17/docs/dev/owner-qa/evidence/v0.1.63-2026-12-01/README.md

Inspect the eight unchanged Nitro screenshots and the existing video contact sheet, plus the separately labelled Drift It visual reference. These are v0.1.63 baseline observations. Per-file profile assignments remain uncertain. Fetch the documentation ref/commit into a separate read-only workspace if needed; do not merge it into the code branch. The original recording is linked as an authorized ChatGPT attachment, not included video bytes. Do not claim motion review from the contact sheet or from an inaccessible recording.

## Mission

Improve real image clarity and stable edge quality in the existing Godot 4.7.2 Compatibility renderer: effective 3D resolution, supported anti-aliasing, and restraint in sharpening. The owner expects HIGH/ULTRA to look distinctly better. Do not silently downscale those explicit choices to fit the old coarse platform budget. Keep AUTO/LOW/MEDIUM practical and show any actual hardware limitation honestly.

This is not an art-direction task. Do not change asphalt colours, lighting balance, time of day, car materials, camera design, geometry, shadow atlas/cascades/bias, physics or HUD layout. Avoid confusing sharper geometry with higher-quality shadow maps: hold Astra's shadow settings fixed in your comparisons.

## Parallel implementation boundary

You own a NEW `game/scripts/lighting/image_quality.gd` and task-specific `image_quality_*` shaders if justified, new `task01d_*` tests/capture scripts, and your handoff/evidence folder. Do not edit existing `render_quality.gd`, `race_environment.gd`, shared tests/captures, UI/runtime scripts, project settings, workflows or release summaries.

Implement this integration contract using existing profile IDs AUTO=0, LOW=1, MEDIUM=2, HIGH=3, ULTRA=4 and platform names desktop/mobile/web/web_mobile:

```gdscript
static func settings(profile: int, where: String = "") -> Dictionary
static func apply_profile(viewport: Viewport, profile: int, where: String = "", overrides: Dictionary = {}) -> Dictionary
static func restore(viewport: Viewport) -> void
static func describe(viewport: Viewport) -> Dictionary
```

`apply_profile` must work on a live viewport, return honest image diagnostics, remember original settings once per live viewport and restore them for legacy/menu/garage transitions. It must not change directional-shadow state. Use native framebuffer dimensions, not stretched UI coordinates. AUTO normally receives the caller's already-resolved profile; handle direct AUTO calls deterministically and document them.

Provide `docs/dev/integration/task01d-image-quality-hook.patch` as an exact minimal production connection based on the starting SHA. It delegates only viewport-image application/restoration/diagnostics from existing render-quality code to the new module. The intended call is `apply_profile(viewport, int(s.resolved_id), str(s.platform))`; preserve render-scale/AA diagnostic compatibility. The coordinator applies the patch after Astra's code is reviewed. Do not pretend the module is already wired into the shipped game. Demonstrate it in real race scenes through your own capture runner, not an isolated synthetic-only test.

## Bounded implementation and comparison

1. Audit the actual supported APIs and source/docs for Compatibility. Do not promise TAA, FSR or a scaling/sharpening feature that the pinned backend ignores. Distinguish a requested MSAA count from actual supported behavior.
2. Reproduce current effective image settings at representative desktop and portrait sizes. Capture the actual 3D framebuffer resolution, scale, AA mode and adapter. Keep HUD/text at native output resolution.
3. Compare a small set: current baseline; native scale with supported AA; one higher-quality/supersampling option only if actually supported and useful. Start with 2x/4x MSAA; evaluate 8x only if supported and worth its cost. Do not run a broad brute-force grid.
4. Set coherent image-only presets. Prefer genuine native detail for explicit HIGH; make ULTRA's optional extra quality observable and its cost explicit. Keep performance-oriented AUTO behavior separate from a user-selected fixed profile. Preserve current setting names/IDs.
5. Add sharpening only if a real downscale/upscale or softness problem is demonstrated. Compare it at matched scale and ensure no halos, ringing, amplified shadow stair-steps or shimmering. A clean unsharpened result is acceptable when better.
6. Verify resize/orientation, camera change and restoration after leaving the race. Ensure repeated apply/restore does not leak resources or keep outdated viewport defaults. Tests must exercise actual behavior and unsupported-mode fallback.

Use Touge/Fuji, TOP-DOWN/CHASE and representative DAY/GOLDEN HOUR captures with unchanged scene/shadow parameters. Inspect the car silhouette, wheels, kerbs, distant asphalt and barriers at 1:1 image scale; include a short reproducible motion comparison for shimmer. Do not hide defects with scaled thumbnails.

## Measurement and delivery

Record matched viewport dimensions, effective/observed image settings, adapter/backend, warmup and sample counts, frame median/p90/p95 and available memory/draw-call data. Do not claim software-render frame rates represent Xiaomi or RTX hardware. Mark unrun hardware/browser tests NOT RUN. Keep one baseline/candidate comparison per justified choice; avoid repeated full-suite/build loops.

Store results in `docs/dev/handoffs/v0164-task01d-image-quality.md` and `docs/dev/handoffs/v0164-task01d-evidence/`. Include the integration patch and exact commands. State implemented module behavior separately from pending production integration and hardware acceptance.

Commit/push only your named branch and open one draft PR against the stated base. No merge, version bump, APK/release publication, changes to Astra's files, work on the coordinator's Web blocker, or expansion into 01E optimization/01F visual polish.

Final report: MODEL/EFFORT | BASE/HEAD/BRANCH | IMPLEMENTED | PROFILE TABLE | FILES | TESTS PASS/FAIL/NOT RUN | LIVE-SCENE EVIDENCE | ACTUAL BACKEND/DEVICE | MEASURED COST | INTEGRATION PATCH | BLOCKERS | COORDINATOR NEXT STEP.

## Coordinator Web verification update, 2026-12-01

The coordinator's stacked draft [PR #84](https://github.com/karllondor/Nitro-Wheelz-/pull/84), head `a17ad6931d892d80d357eb0edc75978011e730e7`, passed all five hosted workflows, including the complete Web and Linux runtime scenarios. See [the verified report](../handoffs/v0164-web-menu-qa-verified.md).

Your task code base remains `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`. Do not merge PR #84 or edit its QA paths; the coordinator will integrate it. If the older harness fails on your branch, record the exact failure and link the known fix instead of duplicating this work. Physical-device graphics/performance acceptance remains separate.
