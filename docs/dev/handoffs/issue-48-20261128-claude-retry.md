# Issue #48 — shadow stability retry + lit drift zones (v0.1.57, versionCode 57)

```text
ISSUE / CLAIM / OWNER: #48, coordinator retry scope in comment 7244384616 (owner QA FAIL of v0.1.56 code 56). Claude Code cloud session.
MODEL / TOOL VERSIONS: Claude Code cloud session (model per dispatch, not recorded here); Godot 4.7.2.stable.official.ed1daf0bf (pinned, downloaded from godot-builds); OpenGL Compatibility on Mesa llvmpipe under xvfb (software GL).
BASE BRANCH + SHA: qa-channel @ 9660ca8f174b02cd566d7b3b39fbdec8c49a920a (installed failed QA build, PR #76). Accepted main remains 59d2cb4 (v0.1.55).
WORK BRANCH + HEAD SHA: claude/shadow-stability-android-fix-eemyef (see PR head).
OTHER OPEN PRs REVIEWED: #15, #30, #32, #35, #36, #38 — none touch race_environment.gd, event paint or the race camera.
PATHS TOUCHED: game/scripts/lighting/race_environment.gd (fit_shadows, paint receiver); game/scripts/race/race.gd (calls fit_shadows; rig literals 31/76/5/83.5 named as constants, values unchanged); game/tests/production_lighting_test.gd (+cascade-size check); game/tests/qa_hotfix_checks.gd (paint contract updated to the owner's request); game/tests/diagnose_shadow_breathing.gd, game/tests/capture_zone_lighting.gd (developer tools, not in CI); game/export_presets.cfg (versionCode 57, name stays 0.1.56); tools/channels.env (QA_LAST_VERSION_CODE=56, QA_PREV_* = code 56); CHANGELOG.md; this handoff + issue-48-retry-evidence/.
PATHS NOT TOUCHED: event_paint.gd (geometry, colours, elevation, cast_shadow=OFF), judge/scoring, physics, camera motion, skies, DAY/NIGHT light setups, shaders, workflows, VERSION.
```

## Diagnosis (engine source + measurement)
Layer: the **sun directional shadow map**. The car's fake `Soft contact shadow` and the cloud-shadow plane are not involved. Terrain tracks (Touge) set `with_environment=false`, so there is no cloud plane there.

Godot 4.7.2 `RendererSceneCull::_light_instance_setup_directional_shadow` fits each cascade to the bounding sphere of a camera-frustum slice. The inputs are the camera FOV for perspective cameras, and the ortho size plus the camera near..far range for orthographic ones; `shadow_max_distance` is ignored for orthographic cameras. It then snaps to a grid of `radius*4/texture_size` anchored at the world origin. The GLES3 driver scales depth bias by `2*radius + pancake` and normal bias by the texel size.

`race.gd` animates `chase.fov` between 75.5 and 83.5 deg and `overhead.size` (zoom) with speed every frame. So any speed change (accelerating, braking, drifting) rescales the whole shadow map. The texel rows sweep across every shadow edge and the bias changes. That produces the scene-wide pulsing/crawling of car and barrier shadows. The desktop rigid-motion proxy of code 56 held the FOV fixed, so it could not see this.

Code 56 also made top-down worse. A 0.4 split of the top-down near..far range (4000 m on ordinary tracks) gives a first cascade of radius ~800 m: 0.78 m texels and ~1.6 m depth bias. That erases cast shadows of anything lower than ~1.6 m.

Measured with `tests/diagnose_shadow_breathing.gd`: Android shadow settings (2048 px atlas, HARD filter), GOLDEN HOUR, 1200x540 (20:9), car stopped, animating only what race.gd animates. Metric: share of shadowed pixels whose shadow mask changes per step. The fit residual is the real image zoom.

| scene / step | code 56 (shipped) | this fix |
|---|---|---|
| Touge Club event, chase, FOV +0.04 deg | 14.26 % | 3.26 % |
| Touge, top-down, size +0.1 m | 6.81 % | 3.76 % |
| Testandori, chase, FOV +0.04 deg | 8.70 % | 1.92 % |
| Control: chase moved 4 cm, fixed FOV (Touge) | 8.49 % | 7.59 % (parallax; snapping already handles translation) |

Headless (16:9), `production_lighting_test` with the fit disabled: chase cascade radii 33.7→38.0 m and 84→95 m over the FOV range; top-down cascade ~801 m. With the fit: constant within 0.2 %. The test fails without the fit.

## Fix
- `race_environment.fit_shadows(camera, aspect, widest, focus_depth)`, called at the end of `race._update_camera_view()`. For the chase camera it solves split_1 and max distance each frame so both cascade spheres keep the radii of the code 56 settings (0.4 x 70 m, blended) at the widest 83.5 deg lens. At narrower lenses the shadow range grows to ~76–80 m. For top-down it solves split_1 so the first cascade keeps the radius of a cascade reaching twice the car's view depth (~82 m) at the widest zoom. On ordinary tracks that is ~4.8x finer than code 56.
- Trade-off: on Club/Pro event tracks (top-down far = 320 m) the old first cascade was finer at low speed (radius ~111 m, growing to ~159 m at speed). A constant cascade cannot be smaller than the widest view's half-diagonal (~146 m on 20:9), so it is now ~167 m throughout: stable but slightly coarser when slow.
- Drift zones and road paint: `_remember_mesh` no longer skips `fixed_paint_palette`. The paint (vertex colours, explicit UP normals like the asphalt) gets the asphalt's `road_lighting` shader with no pavement texture (white sampler), and switches together with the asphalt. That covers sun, cast shadows, ambient and the headlight response; DAY without lamps keeps the original unshaded paint. The v0.1.50 streak fix (explicit normals, diagonal clipping, 0.6 m chase near and 320 m top-down far) is unchanged.

## Evidence (llvmpipe, not a phone)
- `issue-48-retry-evidence/touge-shadow-breathing-shipped-vs-fit.jpg`: red = shadow-mask pixels changed by one zoom step.
- `issue-48-retry-evidence/touge-drift-zones-before-after.jpg`, `touge-zone-car-crop.jpg`: same Touge OUTSIDE zone, both cameras, GOLDEN HOUR and NIGHT. After the fix the car's sun shadow falls on the zone and the headlight beams light it. Zones dim with the scene at NIGHT, take the warm sun tint in GOLDEN HOUR like the asphalt, and remain distinct.

## TESTS
- `tools/run_godot_checks.sh` (pinned 4.7.2): see PR body for the result of this head.
- `tools/test_release_channel.py`, `tools/check_project.py`: PASS.
- Previous QA APK (run 46173809588, artifact id 15274952429): `.sha256` file and independent `sha256sum` of the extracted APK both give 2f5da5ce196583f59d09d2a629426e4744e1dcf98d943592c5c9a0d2959513d2 (not the ZIP digest).

## NOT RUN / LIMITS
- **Android device and frame time: NOT RUN.** llvmpipe is software GL. Cost of the fix: a few float operations per frame; cascade count, atlas size and filter are unchanged.
- The phone shows a moving car with the lens zooming continuously. The diagnostic isolates the zoom with a stopped car. A moving caster still steps across a stable texel grid at HARD filter quality (Godot's mobile default). That residual is inherent to hard 1-tap shadows and is not changed here, because raising `soft_shadow_filter_quality.mobile` is a performance decision for the owner.
- DAY / NIGHT findings for the separate lighting sprint: DAY restores the track's original sun, whose `shadow_enabled` is false (the drift_track "Moonlight" and terrain "Sun" are created with shadows off), and unshaded art, so DAY has no cast shadows by design. NIGHT explicitly disables directional shadows; the only lights that can be judged at night are the headlights, which now also light the zones.

## OWNER CHECKS (max 3)
1. Touge Circuit, GOLDEN HOUR, chase: accelerate and brake on a straight next to the barriers. Barrier and car shadows should no longer pulse or crawl while speed changes.
2. Same in top-down: cast shadows of the car and barriers are visible and steady while the view zooms.
3. Drift zones: the car's shadow falls on the coloured zones in DAWN and GOLDEN HOUR; at NIGHT the headlights light the zones like the asphalt; zone colours stay readable.

NEXT SAFE ACTION: coordinator review of the draft PR into `qa-channel`; only then integrate to QA (versionCode 57). No main merge, no STABLE tag.

## Update after owner phone QA of PR #77 (28 Nov 2026)
Owner result on the phone:
- **PASS:** drift zones take the car's shadow and the headlights; performance is smooth.
- **FAIL:** sun shadows are still stepped and banded in both cameras, even when standing still (car shape slightly better).
- Trees have no shadows.
- At NIGHT the headlight beam is cut off ahead of the car.

The owner decided that the displayed version follows the versionCode: **v0.1.57 / 57**.

- **Headlights (confirmed, fixed):** the asphalt corridors and event paint had flat UP normals. On a climb the road ahead sits above the lamps, so `road_lighting.gdshader` (`step(0.002, incidence)`) cut the beam. On Touge's steepest climb (7 %) it ended ~2 m ahead of the car; with true slope normals it reaches up the road. `drift_track.surface_normal()` now gives every `_add_tri` and paint triangle its face normal, and `qa_hotfix_checks` asserts that. Evidence: `issue-48-retry-evidence/touge-headlights-climb-before-after.jpg`, `touge-headlights-climb-and-shadow-options.jpg`.
- **Stepped shadows (reproduced, not yet decided):** owner frames show a comb pattern on the car, barrier and zone shadows. That is shadow-map aliasing: the Android defaults are a HARD 1-tap filter and a 2048 px atlas (2 splits = 2048x1024 per cascade), and the low sun (~17 deg) stretches each texel along the ground. It reproduces locally with those settings. SOFT LOW smooths it, 4096 halves the steps, and both together look best (`touge-shadow-filter-variants.jpg`). Each costs GPU time that cannot be measured here.
  - Added DEVELOPER > SUN SHADOW QUALITY (STANDARD / SOFT / SOFT + 4096; STANDARD = untouched platform defaults).
  - Added TREE SUN SHADOWS (classic and Forest Lab trees cast; the blob `Tree shadows` quads are hidden while they do).
  - Both are stored in `user://nitro_dev.cfg` and applied when a race binds. The owner compares the look and the FPS (TOUCH DIAGNOSTICS) on the phone, then one default is chosen.

### OWNER CHECKS (replace the list above)
1. NIGHT, Touge, both cameras, uphill: the beam reaches up the road.
2. GOLDEN HOUR, standing and driving, both cameras: SUN SHADOW QUALITY STANDARD vs SOFT vs SOFT + 4096. Which one removes the combs and bands, and how much FPS does each cost (TOUCH DIAGNOSTICS)?
3. TREE SUN SHADOWS ON vs OFF: look and FPS.
