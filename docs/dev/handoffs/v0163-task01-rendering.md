# v0.1.63 Task 01 — Rendering quality & cross-platform performance

```text
MODEL / TOOL VERSIONS:  Claude Opus 5.5 (claude-opus-5-5, session metadata last_served_model), Claude Code cloud session
                        (container CC 2.1.332); effort requested High, session reports effort_level xhigh.
                        Godot 4.7.2.stable.official.ed1daf0bf (pinned, godot-builds release zip).
                        Visual runs: Xvfb + Mesa 25.2.8 llvmpipe (LLVM 20.1.2), OpenGL 4.5 core, Compatibility
                        renderer = SOFTWARE GL. Analysis: Python 3.13, numpy 2.5.3, Pillow 13.0.
BASE BRANCH + SHA:      qa-channel @ ff2926944f0d76a8df63368ef9394c743e6846b8 (v0.1.62)
WORK BRANCH + HEAD SHA: feat/v0163-rendering-quality @ see the delivery message (last commit of the branch)
ISSUE(S):               #48 (shadow quality/stability), owner QA of v0.1.62 (combs, stripes, pop-in, 12 fps Web,
                        16 fps Linux). Audio evidence read at f6d6b68 (v0163-task04-audio.md); audio branch NOT merged.
OTHER v0.1.63 BRANCHES: fix/v0163-audio-performance (no shared file), feat/v0163-environment-polish (drift_track.gd
                        ground plane, run_godot_checks.sh), feat/v0163-desktop-ui (run_godot_checks.sh). Only textual
                        overlap: the run_godot_checks.sh test-list line (each branch appends one test name).
FILES CHANGED:          game/scripts/lighting/render_quality.gd (+.uid, NEW), game/scripts/lighting/race_environment.gd,
                        game/tests/render_quality_test.gd (+.uid, NEW, in CI list), game/tests/capture_rendering_quality.gd
                        (+.uid, NEW developer tool), game/tests/production_lighting_test.gd (3 expectations follow the new
                        design, same properties), tools/render_quality_metrics.py (NEW), tools/run_godot_checks.sh (+1 test
                        name), this handoff + v0163-task01-evidence/.
NOT TOUCHED:            race.gd, boot.gd, HUD, car lamps, audio, terrain generation, drift_track.gd, physics, scoring,
                        project.godot (no project-level change was needed, see 5.4), road_lighting.gdshader (audited, no
                        defect: it already asks for mipmapped anisotropic sampling; the textures had no mipmaps), VERSION,
                        export presets, workflows.
```

## 1. Summary

| Owner symptom | Confirmed root cause | Fix in this branch |
|---|---|---|
| Diagonal striping / "combs" on asphalt, drift zones and along barrier shadows (DAY and GOLDEN HOUR, both cameras) | **2-split cascade layout.** GLES3 gives each of the 2 cascades a `size x size/2` rectangle of the atlas but fits it to a square region, so texels are 2x coarser along the light's local Y axis, and the normal bias is sized for the fine axis (`get_directional_light_shadow_size()` returns `MAX(w,h)`). The light's Y axis projects onto the ground **along the sun's azimuth**, where a low sun stretches it by 1/sin(elevation) (3.4x at GOLDEN HOUR's 17 deg) and where the ground's depth slope is steepest. Result: stair-stepped shadow edges of ~0.5 m on the ground in top-down (cascade r ~167 m), ~0.2 m in chase and acne-prone PCF taps, both running diagonally across the road. | Every sun is **rolled 90 deg about its own direction** (`rotation_degrees.z = 90`): lighting, sky sun and colours are bit-for-bit the same direction, but the coarse axis now lies across the azimuth (no stretch, no depth slope) and the bias matches the slope direction. Zero GPU cost, all platforms. |
| Concrete barriers striped / blotchy; inner face dark with stepped edges | **Wrong normals.** `drift_track.gd::_wall_tri()` and the advertising band write `Vector3.UP` as the normal of every triangle, vertical faces included (built for unshaded rendering). `race_environment` makes them lit, so walls were shaded as floors and the shadow normal offset (applied per vertex in GLES3) slid along the wall instead of off it. | Wall + ad-band normals repaired in place at bind (face normals; road side = front; outer faces of terrain walls face out; winding follows). Positions, colours, UVs and the collision body untouched. 9,404 triangles on the Touge test track. |
| Asphalt/concrete moire while driving | `asphalt.webp`, `concrete_slabs.png`, `barrier_ads.png`, `sand.webp` are imported with `mipmaps/generate=false`, so the `*_MIPMAPS_ANISOTROPIC` filters the materials request cannot work. | Mipmapped copies generated once per session for the converted road/wall/shoulder materials (cached). The asset import fix is offered to the Lead (5.2). |
| Asphalt self-shadow speckle | Road surface, shoulder, edge lines and 3 cm start-line tiles **cast** sun shadows onto themselves; they span the track, so they are also drawn into every cascade. | Flat ground layers stop casting (still receive): 44 meshes on the Touge test track, 46 on Testandori. |
| Shadow pop-in at the shadow-distance line | Chase range 70-80 m with fade over the last 20 %: the shadow edge sits in the middle of the chase view. | Range per profile (LOW 70 / MEDIUM 100 / HIGH 120 / ULTRA 140 m) with a 30 % fade band; near-car cascade unchanged in size. |
| Shadow flicker while driving | Temporal shimmer of stepped edges (static camera nudges change the mask). Breathing on zoom was fixed in v0.1.57 and stays fixed (constant-radius fit now for 2 or 4 cascades). | Roll + PCF13 (HIGH) cut shimmer, see 3. |
| Web ~12 fps, Linux ~16 fps | Not reproducible on software GL; see 4 for what was measured, what could be fixed in rendering, and what remains. | 26-37 % fewer draw calls per frame (flat casters), profiles with a 3D pixel budget per platform (bounds hi-DPI Web canvases; the real canvas size is now logged), AUTO frame-time fallback, cost census. |

## 2. Rejected / downgraded hypotheses (with evidence)

* Evidence for the root cause and the next two rejections: `evidence/touge-one-factor-roll-vs-atlas-vs-cascades.jpg` (unmodified v0.1.62 code, one setting changed per panel): only the roll removes the comb.
* **Atlas 8192 alone fixes the combs** — rejected. One-factor capture `a8k` (8192, no roll): combs still visible (halved, not removed). The axis/stretch alignment, not raw resolution, is the cause.
* **4 cascades fix near-car quality** — rejected for the chase car. The near cascade must reach ~28 m (car at 15-21 m) and its sphere radius is dominated by the wide lens (r ~62 m at 20:9), so 4 splits give it 2048² instead of 4096x2048: no gain near the car, **2x shadow primitives** (Touge 149,480 vs 74,740). 4 splits for the top-down camera are useless (every orthogonal slice spans the whole screen; captured: shadows missing at the far barrier with 4 splits). With tree shadows ON (100 m): 231,794 vs 114,708 shadow primitives and hidden far shadow 0.06 vs 0.07 per mille. **No profile uses 4 cascades** (ULTRA was switched to 2 after this measurement); the constant-radius 4-cascade fit stays in the code and in render_quality_test for future hardware evaluation (harness `SPLITS=4`).
* **16-bit shadow depth precision** — rejected. Cascade depth range = 2r + pancake (renderer_scene_cull.cpp) = 126 m for the near chase cascade, 354 m top-down: 2-5 mm per step vs a 13-35 cm constant bias. The legacy "HIGH PRECISION" option remains for A/B.
* **Shadow coordinates interpolated per vertex** (GLES3 computes them in the vertex shader) — not a cause: the light projection is affine, so interpolation is exact on planar triangles. It matters only through the normal offset, i.e. the wrong wall normals above.
* **Extra pass per shadowed sun** — rejected: in GLES3 the first shadowed directional light is folded into the base pass (`pass 0 = BASE_PASS | USE_ADDITIVE_LIGHTING`), no draw doubling. The cost is the cascade depth passes plus 2 (PSSM2) or 4 (PSSM4) PCF lookups per pixel: the shader samples **every** cascade for every lit pixel.
* **FXAA / TAA** — not available in the Compatibility renderer (screen_space_aa is commented out in render_scene_buffers_gles3.cpp; no TAA). MSAA is the only geometry AA; GLES3 clamps samples to the device maximum and disables MSAA with a warning where unsupported.

## 3. Rendering quality profiles (DEVELOPER > SUN SHADOW QUALITY)

The existing developer button cycles `race_environment.SHADOW_QUALITY_NAMES`, so **no boot.gd change was needed**. Stored in `user://nitro_dev.cfg`, `[developer] shadow_quality` (int index), applied when a race binds.

| index | name | what it is |
|---|---|---|
| 0-4 | STANDARD, SOFT, SOFT + 4096, SOFT + 4096 HIGH PRECISION, HARD + 4096 | **Unchanged v0.1.62 renderer** (no roll, no wall/mipmap/flat-caster fix, 70 m, project MSAA/scale). Kept for phone A/B. |
| 5 | **AUTO (default)** | desktop build -> HIGH; Android -> MEDIUM; desktop browser -> MEDIUM; phone browser (web_android/web_ios) -> LOW. One-way frame-time fallback (below). |
| 6 | LOW | atlas 2048, 5-tap PCF, 2 cascades, 70 m, fade 0.8, MSAA off, 3D budget 1.6 MP mobile / 1.2 MP web / 2.1 MP desktop |
| 7 | MEDIUM | atlas 4096, 5-tap PCF (= owner's SOFT + 4096), 2 cascades, 100 m, fade 0.7, MSAA off, budget 3.7 MP mobile / 2.1 MP web / native desktop |
| 8 | HIGH | atlas 4096, 13-tap PCF, 2 cascades, 120 m, fade 0.7, normal bias 2.5, MSAA 2x, budget 3.7 MP mobile+web / native desktop |
| 9 | ULTRA | desktop: atlas 8192, 13-tap PCF, 2 cascades, 140 m, MSAA 4x, native. Android/Web: atlas clamped to 4096 |

All profiles: sun roll 90 deg, wall normals, mipmaps, flat layers not casting, constant-radius cascade fit (2 cascades in every profile; the fit also supports 4), bias 0.1.
"Budget" = max 3D render pixels; above it the 3D view renders smaller (bilinear, scale >= 0.5, `Viewport.scaling_3d_*`), the 2D interface stays native. A 2400x1080 phone (2.6 MP) renders natively in MEDIUM/HIGH. The viewport is restored when the race leaves the tree.

**AUTO fallback** (render_quality.gd `AUTO_STEP_MS`): after a 3 s warm-up, the median frame time of each 4 s window; above the limit it steps one profile down, at most twice per race, never up (no oscillation; shader-compile stutter after a step is skipped). Desktop HIGH -> MEDIUM above 20 ms, MEDIUM -> LOW above 34 ms; Web 34 / 40 ms; Android 34 / 45 ms; phone browsers stay LOW. A fixed profile is never changed. Logged as `NITRO_RENDER AUTO fallback to MEDIUM (median frame 30.0 ms)`.

**Runtime report**: every race prints one `NITRO_RENDER {json}` line (logcat / browser console / terminal): option, resolved profile, platform, rendering method + driver, adapter, window px, 3D render px, render scale, MSAA, atlas px + bits, filter, anisotropic level, sun mode/range/splits/fade/bias/roll, repaired triangles, mipmapped textures, flat casters off, AUTO steps. API: `race.race_environment.describe() -> Dictionary`.

## 4. Measurements

Capture tool: `game/tests/capture_rendering_quality.gd` (frozen physics, vegetation sway, cloud drift; car at its start; both cameras placed by `race._snap_cameras()`; 1200x540 = 20:9). Metrics: `tools/render_quality_metrics.py` on the **shadow mask** (sun shadows OFF minus ON, so geometry/texture/camera cancel). `*_pm` = per mille of the frame (absolute), lower is better. Touge = TOUGE MOUNTAIN seed 1, Club event, ROAD, loop (issue #48 reproduction).

### 4.1 Quality, Touge (trees OFF; v0.1.62 = legacy SOFT + 4096)

| option | track | shot | shadow_px | steps_pm | shimmer_pm | crawl_pm | zoom_pm | hidden_pm | frame_ms | shadow_prims | vis_prims |
|---|---|---|---|---|---|---|---|---|---|---|---|
| v0.1.62 SOFT+4096 | touge | chase-day | 0.0285 | 3.06 | 1.69 | - | - | 0.00 | 131.2 | 74740 | 142599 |
| MEDIUM | touge | chase-day | 0.0078 | 3.00 | 1.18 | - | - | 0.00 | 116.0 | 74740 | 142599 |
| HIGH | touge | chase-day | 0.0072 | 1.19 | 0.24 | - | - | 0.00 | 258.8 | 74740 | 142599 |
| ULTRA | touge | chase-day | 0.0083 | 3.99 | 0.80 | - | - | 0.00 | 399.0 | 149480 | 142599 |
| v0.1.62 SOFT+4096 | touge | chase-golden-hour | 0.0327 | 1.55 | 0.18 | 0.07 | 2.79 | 0.00 | 111.9 | 74740 | 142599 |
| MEDIUM | touge | chase-golden-hour | 0.0126 | 1.45 | 0.19 | 0.06 | 2.22 | 0.00 | 102.9 | 74740 | 142599 |
| HIGH | touge | chase-golden-hour | 0.0115 | 0.71 | 0.07 | 0.05 | 2.00 | 0.00 | 238.6 | 74740 | 142599 |
| ULTRA | touge | chase-golden-hour | 0.0132 | 1.14 | 0.10 | 0.06 | 2.72 | 0.00 | 331.7 | 149480 | 142599 |
| v0.1.62 SOFT+4096 | touge | top-day | 0.0070 | 4.54 | 0.22 | - | - | 0.01 | 96.4 | 42404 | 81161 |
| MEDIUM | touge | top-day | 0.0070 | 5.36 | 0.20 | - | - | 0.00 | 78.1 | 42404 | 81161 |
| HIGH | touge | top-day | 0.0061 | 2.84 | 0.10 | - | - | 0.00 | 129.3 | 42404 | 81161 |
| ULTRA | touge | top-day | 0.0086 | 6.32 | 0.10 | - | - | 0.00 | 150.5 | 42404 | 81161 |
| v0.1.62 SOFT+4096 | touge | top-golden-hour | 0.0450 | 2.13 | 0.05 | 0.06 | 33.56 | 0.02 | 74.4 | 42404 | 81161 |
| MEDIUM | touge | top-golden-hour | 0.0466 | 2.20 | 0.05 | 0.05 | 35.03 | 0.00 | 66.5 | 42404 | 81161 |
| HIGH | touge | top-golden-hour | 0.0426 | 1.00 | 0.02 | 0.06 | 33.31 | 0.00 | 115.0 | 42404 | 81161 |
| ULTRA | touge | top-golden-hour | 0.0506 | 1.37 | 0.04 | 0.07 | 36.28 | 0.00 | 122.9 | 42404 | 81161 |

Columns: `shadow_px` share of frame darkened by the sun shadow (v0.1.62's barrier faces "lit as floor then self-shadowed" count here; with repaired normals they are simply unlit), `steps_pm` stair-step transitions, `shimmer_pm` mask pixels changing per sub-pixel camera nudge (static scene), `crawl_pm` std of the car-window shadow mass while car + camera slide 4 cm/step, `zoom_pm` mask change per lens step, `hidden_pm` shadow mass beyond the fade start missing vs a 400 m reference, `frame_ms` llvmpipe median (software GL, comparison only), `shadow_prims`/`vis_prims` RenderingServer primitives in the shadow / visible passes. Touge MEDIUM/HIGH/ULTRA rows were captured before the flat-caster commit (9c52819); Park rows after it. ULTRA rows were captured with 4 chase cascades (ULTRA uses 2 since a8d28cf, i.e. ULTRA = HIGH + 8192 atlas + MSAA 4x + 140 m).

Visual (evidence/): `touge-top-golden-hour-barrier-shadow.jpg` (top row frame x2, bottom row mask x4): the v0.1.62 comb along the barrier shadow and across the drift zone is gone in every new profile. `touge-chase-day-barrier.jpg`: v0.1.62 shades the barrier's road face as a lit floor then shadows it in steps; with real normals the face the sun cannot reach is ambient-only (no self-shadow pattern). `touge-chase-golden-hour-car.jpg`: car shadow unchanged in shape; HIGH is smoother.

Notes: `steps_pm` falls ~50 % with 13-tap PCF (HIGH); with 5-tap (MEDIUM) the comb disappears visually but the count of mask transitions is similar because the roll trades a 0.5 m stretched step for a 16 cm unstretched one (top-down DAY counts slightly more, smaller steps). `zoom_pm` uses large lens steps (content zooms with the lens), so it is only comparable between builds. `hidden_pm` is ~0 with trees OFF (no far casters at the start); see 4.3.

### 4.2 Park (trees n/a)

Start pose in the open plaza: only the car shadow is in view, so this mainly measures the car shadow and cost.

| option | track | shot | shadow_px | steps_pm | shimmer_pm | crawl_pm | zoom_pm | hidden_pm | frame_ms | shadow_prims | vis_prims |
|---|---|---|---|---|---|---|---|---|---|---|---|
| v0.1.62 SOFT+4096 | park | chase-day | 0.0015 | 0.16 | 0.01 | - | - | 0.00 | 100.1 | 111108 | 95766 |
| MEDIUM | park | chase-day | 0.0015 | 0.11 | 0.01 | - | - | 0.00 | 92.7 | 119984 | 95766 |
| HIGH | park | chase-day | 0.0013 | 0.03 | 0.00 | - | - | 0.00 | 140.3 | 119984 | 95766 |
| ULTRA | park | chase-day | 0.0015 | 0.13 | 0.00 | - | - | 0.00 | 195.2 | 254857 | 95766 |
| v0.1.62 SOFT+4096 | park | chase-golden-hour | 0.0050 | 0.00 | 0.01 | 0.00 | 0.30 | 0.00 | 79.1 | 119988 | 95766 |
| MEDIUM | park | chase-golden-hour | 0.0048 | 0.00 | 0.01 | 0.01 | 0.21 | 0.00 | 90.7 | 119984 | 95766 |
| HIGH | park | chase-golden-hour | 0.0043 | 0.00 | 0.00 | 0.01 | 0.09 | 0.00 | 119.4 | 119984 | 95766 |
| ULTRA | park | chase-golden-hour | 0.0050 | 0.00 | 0.00 | 0.00 | 0.26 | 0.00 | 186.7 | 263737 | 95766 |
| v0.1.62 SOFT+4096 | park | top-day | 0.0001 | 0.00 | 0.00 | - | - | 0.00 | 63.2 | 92794 | 75102 |
| MEDIUM | park | top-day | 0.0001 | 0.00 | 0.00 | - | - | 0.00 | 54.8 | 92790 | 75102 |
| HIGH | park | top-day | 0.0001 | 0.00 | 0.00 | - | - | 0.00 | 87.6 | 92790 | 75102 |
| ULTRA | park | top-day | 0.0001 | 0.00 | 0.00 | - | - | 0.00 | 106.4 | 92790 | 75102 |
| v0.1.62 SOFT+4096 | park | top-golden-hour | 0.0008 | 0.00 | 0.00 | 0.03 | 0.04 | 0.00 | 68.4 | 92794 | 75102 |
| MEDIUM | park | top-golden-hour | 0.0008 | 0.00 | 0.00 | 0.02 | 0.02 | 0.00 | 47.5 | 92790 | 75102 |
| HIGH | park | top-golden-hour | 0.0007 | 0.00 | 0.00 | 0.02 | 0.00 | 0.00 | 71.2 | 92790 | 75102 |
| ULTRA | park | top-golden-hour | 0.0009 | 0.00 | 0.00 | 0.01 | 0.03 | 0.00 | 86.6 | 92790 | 75102 |

Park cost: MEDIUM's 100 m range adds ~8 % shadow primitives in chase (111,108 -> 119,984 DAY), 4 cascades (ULTRA as captured) 2.2x (254,857-263,737); top-down unchanged (2 cascades in every option).

### 4.3 One-factor comparisons (Touge GOLDEN HOUR, TREE SUN SHADOWS ON, MEDIUM unless stated)

| variant | camera | hidden_pm (pop-in) | steps_pm | shadow prims | draw calls | frame ms median / p90 (llvmpipe) | video mem MB |
|---|---|---|---|---|---|---|---|
| v0.1.62 SOFT + 4096 (70-80 m) | chase | 0.12 | 3.28 | 119850 | 293 | 104.5 / 112.6 | 65 |
| v0.1.62 SOFT + 4096 (70-80 m) | top | 0.07 | 4.07 | 86988 | 235 | 81.0 / 88.1 | 65 |
| MEDIUM, range 70 m | chase | 0.14 | 2.69 | 106218 | 205 | 117.6 / 130.9 | 65 |
| MEDIUM, range 70 m | top | 0.09 | 3.46 | 73356 | 147 | 85.0 / 92.2 | 65 |
| MEDIUM (100 m) | chase | 0.07 | 4.03 | 114708 | 218 | 100.4 / 115.8 | 65 |
| MEDIUM (100 m) | top | 0.09 | 3.46 | 73356 | 147 | 71.8 / 84.8 | 65 |
| MEDIUM, range 140 m | chase | 0.02 | 3.91 | 120404 | 226 | 103.9 / 114.0 | 65 |
| MEDIUM, range 140 m | top | 0.09 | 3.46 | 73356 | 147 | 69.6 / 83.4 | 65 |
| MEDIUM + 4 cascades | chase | 0.06 | 4.23 | 231794 | 298 | 126.5 / 135.7 | 65 |
| MEDIUM + 4 cascades | top | 0.09 | 3.46 | 73356 | 147 | 65.6 / 91.2 | 65 |
| MEDIUM + 13-tap PCF | chase | 0.05 | 3.62 | 114708 | 218 | 102.6 / 112.2 | 65 |
| MEDIUM + 13-tap PCF | top | 0.11 | 2.97 | 73356 | 147 | 76.5 / 85.7 | 65 |
| MEDIUM + 8192 atlas | chase | 0.07 | 4.74 | 114708 | 218 | 134.0 / 143.1 | 65 |
| MEDIUM + 8192 atlas | top | 0.05 | 4.42 | 73356 | 147 | 96.9 / 105.2 | 65 |
| MEDIUM + MSAA 2x | chase | 0.06 | 3.15 | 114708 | 218 | 229.8 / 262.3 | 75 |
| MEDIUM + MSAA 2x | top | 0.09 | 1.88 | 73356 | 147 | 108.1 / 134.4 | 75 |
| MEDIUM + MSAA 4x | chase | 0.06 | 3.15 | 114708 | 218 | 216.9 / 246.7 | 85 |
| MEDIUM + MSAA 4x | top | 0.09 | 1.88 | 73356 | 147 | 96.4 / 108.9 | 85 |
| MEDIUM + developer overlays ON | chase | 0.07 | 2.48 | 114708 | 218 | 110.7 / 130.3 | 69 |
| MEDIUM + developer overlays ON | top | 0.19 | 2.73 | 73356 | 147 | 72.1 / 92.2 | 69 |
| MEDIUM, tree shadows OFF | chase | 0.00 | 1.43 | 61108 | 160 | 111.9 / 117.2 | 65 |
| MEDIUM, tree shadows OFF | top | 0.00 | 2.20 | 28772 | 87 | 73.5 / 74.9 | 65 |

Reading it:
* **Pop-in**: missing far shadow beyond the fade start falls 0.12 (v0.1.62) -> 0.07 (MEDIUM 100 m) -> 0.02 (140 m) per mille; shadow primitives +8 % (100 m) / +13 % (140 m) over 70 m. Chosen: MEDIUM 100, HIGH 120, ULTRA 140 m.
* **Draw calls** (Godot counter, includes the cascade passes): v0.1.62 293 chase / 235 top-down -> MEDIUM 218 / 147 (-26 % / -37 %), almost all from flat layers no longer drawn into each cascade. Shadow primitives also fall (119,850 -> 114,708 chase, 86,988 -> 73,356 top) despite the longer range. This is the change most likely to help the draw-call-bound single-threaded Web build.
* The MSAA 4x row was re-captured: the first run read a `shadow_quality` value that a concurrently running `render_quality_test` had stored in the shared `user://nitro_dev.cfg` (both use the same user dir); every other manifest was checked for its recorded option. Do not run captures and that test at the same time.
* **Tree sun shadows** (owner-approved look, default unchanged): +88 % shadow primitives chase (61,108 -> 114,708), +155 % top-down, +58 draw calls chase / +60 top.
* **4 cascades**: 2x shadow primitives, +80 draw calls, no pop-in or near-car gain -> unused.
* **MSAA**: on llvmpipe the 2x and 4x frames are **byte-identical** (md5 600bdc6e..., different from no-MSAA): Mesa's software rasteriser implements one sample count, so 2x vs 4x quality and cost could NOT be told apart here; only the reported video memory differs (+10 MB / +20 MB at 1200x540, scales with pixels). MSAA removes geometry stair-steps (car and barrier silhouettes, `evidence/park-chase-car-shadow.jpg`, HIGH column) and is the most expensive option on software GL (2.2-2.3x chase frame time) - not representative of tile-based mobile GPUs, which is why AUTO keeps it off on Android/Web.
* **8192 atlas**: +33 % frame time on llvmpipe; 128 MB of depth memory that Godot's memory counter does not report. Desktop ULTRA only.
* **13-tap PCF**: ~2 % frame time on llvmpipe here, halves stair steps and shimmer in 4.1.
* **Developer overlays** (touch diagnostics + audio debug): +10 % median and +15 ms p90 chase frame on llvmpipe (tree walk every 0.5 s + per-frame redraw); keep them off when measuring fps on devices, see 5.3.

### 4.4 Bias tuning (Park chase, car body)
Self-shadow on the car body (mean shadow mask inside the car box, MEDIUM): normal bias 2.0 / 2.5 / 3.0 = 0.0099 / 0.0094 / 0.0088 (DAY), 0.0048 / 0.0047 / 0.0045 (GOLDEN HOUR); 13-tap PCF at 2.5: 0.0082 / 0.0046. Effect <=11 %, invisible at 1200x540, so LOW/MEDIUM keep Godot's 2.0 (owner-approved look, least peter-panning) and HIGH/ULTRA use 2.5 for the wider 13-tap kernel. The constant bias stays 0.1 (Godot scales it by the cascade depth range: 13 cm near the car). The acne itself was the axis mismatch (root cause 1): with the roll, the v0.1.62 diagonal bands on the car roof are gone already at 2.0 (`evidence/park-chase-car-shadow.jpg`).

### 4.5 Cost census (hardware-independent)

* Shadow-caster census (Touge, start): **the player car is ~75 % of all caster triangles**: `Lada_2106_Body` 37,456 + 4 wheels x 2,710; walls 9,504; flat layers 6,336 + 40 start tiles (now off). Shadow pass primitives (both cascades): 74,740 (v0.1.62 and MEDIUM), 149,480 with 4 cascades. Park: 92,794-119,988.
* Visible pass: 142,599 primitives / 248 objects (chase), 81,161 / 175 (top-down); Park 2x more casters.
* PSSM2 samples both cascades for every lit pixel: 10 shadow taps (5-tap PCF) or 26 (13-tap) per pixel; PSSM4 doubles that. Per-pixel cost therefore scales with 3D pixels, which is why the Web budget matters (a hi-DPI browser canvas can hold several times the pixels of its CSS size; `NITRO_RENDER` reports the real `window_px`).
* Developer overlays: `touch_diagnostics.gd` walks the **entire scene tree every 0.5 s** and redraws every frame; `race.physics_mode_text()` -> `car_catalog.baseline_physics_forced()` re-reads `user://nitro_dev.cfg` from disk per call (overlay text). Measured cost: see 4.3 (+10 % median, +15 ms p90 on llvmpipe). Not my files: patch suggested in 5.3.
* llvmpipe frame times are in the tables only to compare configurations on one machine. **They are software rendering and say nothing about phone, Web or GPU fps.** `render_gpu_ms` equals CPU time on llvmpipe (no GPU timer); GPU timings were not available.

### 4.6 Not measured / unavailable
* Android, Web (real browser + GPU), Windows, native Linux GPU frame times: **NOT RUN** (no device/GPU in this session). No APK or Web export was built.
* GPU shadow-pass time: not exposed by the Compatibility renderer here.
* Owner's 12 fps Web / 16 fps Linux: not reproduced; the levers above are the rendering share. The audio report measured the synth at 2-4 % of a core; Web audio starvation follows long frames.

## 5. Integration instructions for the Lead Developer

### 5.1 Merge
Branch only touches the files listed above; merge into the v0.1.63 QA integration branch. If `feat/v0163-environment-polish` or `feat/v0163-desktop-ui` land first, resolve `tools/run_godot_checks.sh` by keeping every appended test name. Version metadata unchanged (bump per release process).

### 5.2 Optional source fixes (outside my ownership; the runtime fixes already cover them)
1. **Texture imports** (zero runtime cost, also covers legacy options): set `mipmaps/generate=true` in `game/assets/surfaces/asphalt.webp.import`, `concrete_slabs.png.import`, `barrier_ads.png.import`, `sand.webp.import`, then reimport. +33 % VRAM for these four small textures (<1.2 MB total).
2. **Wall normals at the source** (`drift_track.gd`): give `_wall_tri()` a normal parameter: inner face `Vector3(-side*n.x,0,-side*n.y)` (towards the road), top caps `Vector3.UP`, outer faces `Vector3(side*n.x,0,side*n.y)`, end caps along the route tangent; ad band = inner-face normal. The runtime repair is idempotent and can stay or be removed afterwards.
3. **Menu label** (`boot.gd` line ~509): rename "SUN SHADOW QUALITY" to "RENDER QUALITY" (the option list now includes MSAA and 3D resolution). No API change.

### 5.3 Performance patches suggested (not applied)
* Car shadow proxy: give the 37k-triangle body a <=2k-triangle `SHADOWS_ONLY` proxy and set the visual body to `cast_shadow = OFF` (car pipeline owner). Saves ~70k shadow primitives per frame (both cascades).
* `car_catalog.baseline_physics_forced()`: cache the value (read once per race) instead of reading the config file on every overlay update.
* `touch_diagnostics.gd`: collect hitboxes from CanvasLayer/Control branches only, not the whole 3D scene tree.
* Show `race_environment.describe()` (resolved profile, 3D px, MSAA, AUTO steps) in TOUCH DIAGNOSTICS.

### 5.4 project.godot
No change. All settings are applied at runtime per profile so the legacy options, menus and garage keep the project defaults (atlas 4096 / .mobile 2048, filter SOFT_LOW / .mobile HARD, MSAA off, scale 1.0, anisotropic 4x). Every setting used exists in the Compatibility renderer: `directional_shadow_atlas_set_size`, `directional_soft_shadow_filter_set_quality` (GLES3: 1 / 5 / 13 taps), `DirectionalLight3D` 2/4 splits + blend + fade + bias, `Viewport.msaa_3d` (GLES3, clamped/disabled if unsupported), `Viewport.scaling_3d_mode = BILINEAR` (other modes are forced to bilinear in Compatibility), `ImageTexture` mipmaps. The 8192 atlas is requested only by desktop builds (4 cascades, if ever enabled, likewise).

## 6. Tests

All on this branch with pinned Godot 4.7.2 (headless unless stated).

| check | result |
|---|---|
| `tools/run_godot_checks.sh` (pinned-version check, `check_project.py`, import, **75 Godot specs** incl. `render_quality_test` and `production_lighting_test`, `test_net_rounds.py` x3) | **PASS** (exit 0; no FAIL/ERROR line, no shutdown-hang warning) |
| `render_quality_test` (new): profiles per platform + clamps, AUTO thresholds and simulated fallback HIGH->MEDIUM->LOW then settle, fixed profile never changed, render-scale budgets + viewport restore, mipmap generation/cache (incl. asphalt), wall normals follow geometry and face the road (Testandori), vertex positions unchanged, collision untouched, flat layers not casting while walls still cast, sun roll with unchanged direction for DAWN/GOLDEN HOUR/DAY, constant cascade radii while the lens zooms for 2 and 4 cascades at 100/140 m, top-down 2 cascades | **PASS** |
| Negative controls in that test: legacy `SOFT + 4096` still has >100 UP-normal vertical wall triangles, no roll, 70 m, road still casting | **PASS** (the checks detect the defects) |
| Caught by the new test during development: a GDScript value-semantics bug (PackedInt32Array copy) made half the wall faces point away from the road; fixed before any capture used for evidence | fixed |
| `production_lighting_test`: 3 expectations updated to the new design, same properties checked (DAY sun angles + direction instead of Euler z; option range instead of the 70 m literal; AUTO default and Android SOFT + 4096 instead of index 2) | **PASS** |
| `tools/check_project.py` | **PASS** |
| Capture runs (Xvfb + llvmpipe): 8 full (Touge/Park x v0.1.62/MEDIUM/HIGH/ULTRA), 12 one-factor, 7 bias, 6+2 early A/B | done, numbers above; every manifest's recorded option verified |
| Android device, Web browser on a GPU, Windows, native Linux GPU fps | **NOT RUN** (no hardware in this session) |
| APK / Web export, release workflows | **NOT RUN** (not requested / prohibited) |

Release summaries (`CHANGELOG.md`, `HANDOFF.md`, `QA_MATRIX.md`, `WORK_STATE.json`) are left to the Lead at integration, like the other v0.1.63 task branches; this file is the task ledger.

## 7. Benchmark procedure (hardware, reproducible)

Same scene everywhere: **Touge** = Terrain Builder JAPAN > TOUGE MOUNTAIN, seed 1, CLUB event, ROAD surface, generated loop (or `TRACK=touge` in the capture tool, which builds exactly that), and **Nitro Wheelz Park** (free mode). Car: white Lada. Presets DAY and GOLDEN HOUR. TREE SUN SHADOWS ON and OFF.

1. DEVELOPER > TOUCH DIAGNOSTICS ON (FPS). DEVELOPER > SUN SHADOW QUALITY: test in this order: `SOFT + 4096` (v0.1.62 baseline), `AUTO`, `MEDIUM`, `HIGH` (and `LOW` on weak devices, `ULTRA` on desktop).
2. Start the race; wait 10 s at the start line (AUTO may step down once; it logs `NITRO_RENDER AUTO fallback ...`).
3. Chase camera: note FPS for 20 s standing, then drive the first corner and note the lowest FPS. Repeat in top-down.
4. Read the one-line `NITRO_RENDER {...}` report: Android `adb logcat | grep NITRO_RENDER`, Web browser console, Linux/Windows terminal. Record `render_3d_px`, `render_scale`, `msaa_3d`, `atlas_px`, `resolved`, `auto_fallback`.
5. Web: record the browser, `window.devicePixelRatio` and canvas size (devtools), and whether the tab is focused.
6. Desktop with a real GPU (Linux/Windows, no xvfb): `OUT_DIR=/abs/out LABEL=gpu TRACK=touge PROFILE=HIGH godot --path game --rendering-driver opengl3 --resolution 1920x1080 --script res://tests/capture_rendering_quality.gd`, then `python3 tools/render_quality_metrics.py /abs/out`: frame times, GPU/CPU render time where the driver exposes timers, draw calls, primitives, and identical-frame captures.
7. Report per device: model, GPU, OS/browser, resolution, option, FPS standing/lowest for each camera/preset, trees ON/OFF.

## 8. Platform limitations
* Android/Web: atlas capped at 4096 in every profile (memory: 8192² x 16-bit = 128 MB; WebGL max texture size varies). Phone browsers run LOW.
* MSAA on Web is WebGL2 multisample renderbuffers (resolve cost); on Android tile-based GPUs it is usually cheap via `EXT_multisampled_render_to_texture`, unmeasured here. AUTO keeps MSAA off on Android/Web.
* The top-down camera's cascade is fitted to the whole orthographic view (r ~167 m at the widest zoom): its shadows stay softer than the chase camera's; 13-tap PCF (HIGH) is the remedy on capable devices.
* A low GOLDEN HOUR sun still stretches the fine axis 3.4x along its azimuth: edges are smooth (no comb) but soft.
* DAY barrier faces turned away from the sun are now ambient-only (physically correct, darker than v0.1.62's floor-shaded faces) — owner check 2.

## 9. Owner checks (max 3)
1. Touge GOLDEN HOUR, top-down then chase: drift zone and asphalt along the barriers — the diagonal comb/stripes must be gone in AUTO and still visible in `SOFT + 4096` (v0.1.62) for comparison. Note FPS of both.
2. DAY, chase, along the barriers: barrier faces read as solid concrete (sunlit vs shade side), no stripes; accept or reject the darker shade side.
3. Drive with TREE SUN SHADOWS ON in AUTO: tree shadows still sway, headlights/brake lamps unchanged, shadow edge further away (less pop-in); FPS vs `SOFT + 4096`.

NEXT ACTION: Lead review + integration into the v0.1.63 QA build; owner checks above on the phone (Android) and Web; then decide whether HIGH can be the Android default after measured FPS.
