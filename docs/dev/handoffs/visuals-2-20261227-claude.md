# VISUALS 2.0 · race and garage graphics

```text
ISSUE / CLAIM / OWNER: owner request in chat (no issue number); Claude Code session
MODEL / TOOL VERSIONS: Claude Code (cloud); Godot 4.7.2-stable, gl_compatibility
BASE BRANCH + SHA: QA v0.1.70 line, fbde76f4 (merged into this branch as 790d5eed)
WORK BRANCH + CODE SHA: claude/youthful-franklin-p49v3g, 2cf85de46934deadf1509f91b4dad6d0057ffde8
OTHER OPEN WORK REVIEWED: origin/agent/claude/issue-157-half-height-barriers (barrier height untouched here);
  Issue #113 QA70 feature freeze: nothing was merged, no PR was opened
PATHS TOUCHED: game/assets/shaders, game/assets/surfaces (new maps), game/scripts/lighting, game/scripts/world,
  game/scripts/race/tyre_smoke.gd, game/project.godot ([shader_globals] only), tools/generate_detail_textures.py
PATHS NOT TOUCHED: physics, collision, scoring, saves, network, audio, HUD, approved references, VERSION, versionCode
WHY: the owner asked for a jaw-dropping, detailed look of cars, environment, textures and materials
```

## What changed

| Area | Change | Main files |
|---|---|---|
| Cars | Lacquer with clear coat and flakes, tinted glass, chrome and wheels that reflect the race scene or the garage lights, neutral black rubber and trim | `nitro_scene.gdshaderinc`, `nitro_paint.gdshaderinc`, `nitro_car_*.gdshader`, `nitro_wheel.gdshader` |
| Road | Stone grain, cracks, stains, rubber on the racing line, dust off line, glint towards the sun | `road_lighting.gdshader`, `trackside.gdshader` |
| Ground | Turf, gravel, rock, concrete and water detail; the owner's grass picture still sets the field's pattern | `verge_ground`, `park_verge`, `terrain_ground`, `terrain_water`, `built_surface` |
| Scenery | Rebuilt cherries, pines and oaks, park summits, textured facades with lit rooms at night | `tree_art.gd`, `terrain_vegetation`, `distant_mountain`, `city_facade` |
| Light | Per-preset sun, sky, clouds, distant ridges, filmic curve; glow on HIGH and ULTRA only | `scene_grade.gd`, `race_atmosphere`, `race_cloud_field` |
| Smoke | Lobed puffs that take the light of the hour | `tyre_smoke.gd` |

DEVELOPER > SURFACE POLISH off switches the race back to the look the game already had with that switch off. The new car
materials stay on in both states. Winter keeps its approved palette, exposure and snow; it gains the car
materials and tree shapes.

## Tests

| Check | Result |
|---|---|
| Every spec of `tools/run_godot_checks.sh`, network and Black Box scripts included, run in four parallel lanes with separate profiles | PASS, 131 of 131 |
| `python3 -m unittest discover -s tests`, `check_project.py --base-ref HEAD^`, `check_large_files.py` | PASS |
| GitHub CI | See the branch; not awaited here |

The specs ran through a parallel wrapper, not through the script itself. The wrapper uses the same error patterns and the
same "killed 20 s after PASS" rule. It allows 300 s for every spec where the script allows 45 to 180 s.

One test was edited: `brand_pause_surface_test` read the grass picture from a `StandardMaterial3D`. The ground now uses
a `ShaderMaterial`, so the test reads the same picture from its `base` sampler and also checks that it is the grass file.
The test failed first because the new ground did not show that picture at all; the shader was fixed, not only the test.

## Frame cost

SHIN KAWA, chase camera, 1280 x 720, software OpenGL (llvmpipe). Only the ratio is meaningful; this is **not** phone FPS.

| Profile | Day before → after | Night before → after |
|---|---|---|
| LOW | 75.7 → 87.3 ms (+15 %) | 47.2 → 60.7 ms (+29 %) |
| MEDIUM | 80.3 → 112.3 ms (+40 %) | 49.1 → 69.4 ms (+41 %) |
| HIGH | 179.3 → 280.9 ms (+57 %) | 99.6 → 168.9 ms (+70 %) |

HIGH and ULTRA pay most in the detail samples on road, ground and trees. MEDIUM (the Android AUTO profile) is
the number to watch on the owner's phone.

## Device proof

| Check | Status |
|---|---|
| Look, frame rate and heat on a physical Android phone | NOT RUN |
| Web and Windows builds | NOT RUN |
| Desktop with a real GPU | NOT RUN |
| Xvfb + llvmpipe renders of circuits, regions, park, winter and garage | RENDERED, NOT DEVICE |

APK_DELIVERY: NOT_REQUIRED (not requested). VERSION unchanged.

## Open points

- The heavier MEDIUM profile needs a phone run before any merge. If it is too slow, the first candidates are the new trees
  (`level()` in `tree_art.gd`) and the asphalt relief (`nitro_detail` thresholds in `road_lighting.gdshader`).
- Regions `jp_forest`, `pl_ojcow` and `ie_hills` share the reviewed shaders but were not looked at one by one.
- Next safe action: owner looks at the comparison sheets, then decides whether this goes to a LAB APK.

## Dev Log

```text
WORKFLOW_REF: main@7a96eea7453bc14135943d0c47546584bcced777 docs/content-lab/MEDIA_WORKFLOW.md (2.2)
CONTENT_PLAN: same circuit, car, camera and hour before and after; baseline rendered from 790d5eed in a separate worktree
CONTENT_STATUS: WAITING_FOR_UPLOADER
STORY: docs/content-events/2026-12-27/visuals-2/source-2cf85de4/v001/STORY.md
MANIFEST: docs/content-events/2026-12-27/visuals-2/source-2cf85de4/v001/manifest.json
DRIVE: nothing uploaded. Comparison sheets were handed to the owner in the session chat; the container copies expire with it
BRAKI: original PNGs on Drive; a real driving clip; phone footage. Stills can be rendered again with
  game/tests/capture_showcase.gd from the commits named in the manifest
SOURCE_QUALITY: REVIEW_REQUIRED
QUALITY_REVIEW: stills viewed by the producer only; no independent reviewer, no video, source gate not run
QUALITY_BLOCKERS: no approved source review, so nothing here may be used for editing or publishing yet
```
