# Task 01R · Independent rendering architecture challenge

**Result in one paragraph.** The largest remaining shadow defect is not the atlas size. In Godot 4.7.2's GLES3 renderer, `directional_shadow_blend_splits` mixes the first sun cascade with the second over the *entire* first cascade (`pssm_blend = smoothstep(0, split_1, view depth)`), not in a band at the split. Behind the chase camera, about 45 % of the car's shadow therefore came from a cascade 4.2× coarser. With the blend off for the chase cameras at HIGH and ULTRA, at the **same 4096 atlas (32 MiB)**, the exact 01C scene measured a car-shadow edge of 2.68 px instead of 7.39 px and a barrier edge of 7.16 px instead of 22.57 px. Shadow-pass primitives fell 20 % and frame time did not change measurably. That is sharper than Astra's 8192 HIGH (3.33 / 13.63 px, 128 MiB) and than 16384 with the blend (2.02 / 7.50 px, 512 MiB). At 8192, the unblended ULTRA reaches the 16384 reference car edge (1.58 px).

The **top-down** view behaves differently. In Club/Pro events its two cascades are similar (1.4–1.7×), and unblending only made the shadow crawl more, so the candidate keeps today's top-down there. In practice races and the Park, the top-down camera keeps Godot's 4000 m far plane. The blended second cascade is then about 2 km wide and the car's top-down shadow was **nearly erased**; the candidate unblends there. For the owner's event top-down view, the real lever is the first cascade's texel size (8192, or a camera-aware fit).

Unblending has a price: the texel density steps at a fixed distance, 32 m ahead of the chase camera. That step is not visible as a line in the stills, and device motion is **NOT RUN**. Everything here is software GL (Mesa llvmpipe); no hardware GPU, phone or browser was available.

[Matched shadow edges](v0164-task01r-evidence/chase-edges.png) · [Seam at the split](v0164-task01r-evidence/seam.png) · [Owner view, portrait top-down](v0164-task01r-evidence/portrait-top.png) · [Park top-down](v0164-task01r-evidence/park-top.png) · [Nine-pose motion](v0164-task01r-evidence/motion.webp) · [Matched overview, 8 views](v0164-task01r-evidence/views.jpg) · [Per-run matrix](v0164-task01r-evidence/matrix.csv) · [Timing repeats](v0164-task01r-evidence/timing.csv) · [Metrics](v0164-task01r-evidence/metrics.json) · [Reproduction](v0164-task01r-evidence/reproduction.md)

| Provenance | Value |
| --- | --- |
| Model | Claude Opus 5.5, `claude-opus-5-5` (session record: configured and current model `claude-opus-5-5`). The session record lists effort `xhigh`; the brief asked for High. I did not change it and cannot see which level was applied. One agent, no subagents. Claude Code 2.1.333, cloud container. |
| Common base | `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a` (01B, draft PR #83), unmodified; the 01B receiver corrections are preserved |
| Branch | `experiment/v0164-opus-rendering-challenge` |
| Commits | `f570a9a` blend policy, unblended fit, capture harness · `f7e6caa` top-down keeps the blend · `8e33cac` top-down unblends when the second cascade is far coarser (final candidate) · then evidence |
| Runtime | Godot `4.7.2.stable.official.ed1daf0bf` (official build), Ubuntu 24.04.5 x86-64, Xvfb, `gl_compatibility` / `opengl3`, OpenGL 4.5 Core, Mesa 25.2.8 llvmpipe (LLVM 20.1.2, 256 bits), 4 CPU cores, no DRI device |
| Owner evidence | Bundle at `f019c4b`: 8 Nitro stills, the Drift It reference and the contact sheet, inspected, `sha256sum -c` OK. The original HEVC recording is behind an authorized ChatGPT link and was **not accessible**: device-motion review **NOT RUN**. |
| Other branches | Read only: #83 (01B), #84 (Web QA), #85 (01D, Sonnet), #86 (01C, Astra). None modified. |

## 1. Architecture assessment (Phase 1)

### What the renderer actually does

* **One renderer everywhere.** `gl_compatibility` on all platforms (`game/project.godot`), i.e. GLES3 / WebGL2. In the pinned engine the Web export offers only `opengl3` (`platform/web/display_server_web.cpp:1004`); Android offers `opengl3` and `vulkan` with an OpenGL fallback (`platform/android/display_server_android.cpp:662`).
* **Sun shadows.** One global square depth atlas, set with `RenderingServer.directional_shadow_atlas_set_size` (D16 by default). `LightStorage::update_directional_shadow_atlas()` allocates it lazily with `glTexImage2D`, with **no error check**, and clears it every frame (`drivers/gles3/storage/light_storage.cpp:1697`). PSSM2 gives each cascade a `size × size/2` rectangle; Task 01 rolled the sun 90° so the short axis runs across the sun azimuth. Each cascade is fitted to the bounding sphere of its camera-frustum slice and snapped to a 2-texel grid (`servers/rendering/renderer_scene_cull.cpp:2146`). For orthographic cameras the shadow max distance is ignored and the camera's far plane is the range. `race_environment.gd` keeps the radii constant while the lens zooms with speed (issue #48). Filters: 1 tap (HARD), PCF5 (SOFT LOW/MEDIUM), PCF13 (HIGH/ULTRA).
* **Image.** MSAA uses multisample renderbuffers on desktop and Web. On Android it uses `GL_EXT_multisampled_render_to_texture` when the driver has it (`drivers/gles3/storage/config.cpp:158`, `render_scene_buffers_gles3.cpp`), which keeps the samples in tile memory. 3D scaling is bilinear only. FSR, FXAA and TAA are Forward+/Mobile features and are ignored here (01D verified this).
* **Capability detection.** At the base: a platform label only. 01C added the GL viewport limit and a device-local JSON qualification. Compatibility reports no free VRAM and no allocation result, and has no directional-atlas getter.

### New root cause: the blend spans the whole first cascade

`drivers/gles3/shaders/scene.glsl:2846-2880` (PSSM2) samples both cascades at every pixel. With `LIGHT_USE_PSSM_BLEND` it returns `mix(shadow1, shadow2, smoothstep(0.0, split_1, depth))`. The weight is zero only at the camera and reaches one at the split. Every profile and legacy option at the base blends.

| View (HIGH, 4096 atlas) | First cascade | Second cascade (blended) | Coarse share at the car |
| --- | --- | --- | --- |
| Chase, landscape | r 53.5 m, texels 2.6 × 5.2 cm | r 226 m, 11.1 × 22.1 cm (4.2×) | 0.45 (car ≈ 15 m, split 32.3 m) |
| Chase, portrait | r 31.0 m, 1.5 × 3.0 cm | r 132 m, 6.4 × 12.9 cm (4.2×) | ≈ 0.45 |
| Top-down, portrait, Club/Pro event (far 320 m) | r 98.6 m, 4.8 × 9.6 cm | r 164 m, 8.0 × 16.0 cm (1.7×) | 0.42 (car at 82 m, split 185 m) |
| Top-down, landscape, event | r 147 m, 7.2 × 14.4 cm | r 177 m (1.2×) | 0.25 |
| Top-down, practice race or Park (Camera3D default far 4000 m) | r 98.6 m | r ≈ 2000 m, ≈ 1 × 2 m texels (≈ 20×) | 0.42 |

So the owner's smeared, stepped car shadow behind the chase camera is mostly a 45 % mixture of a map 4.2× coarser. That map's normal-offset bias also scales with its texel size, which erodes thin casters such as the barrier. Bigger atlases scale both maps, which is why 8192 and 16384 helped only by brute force. Nobody had measured the blend before: 01A, 01B and 01C all kept it on.

### Second structural limit: the top-down cascade sphere

The drone camera is orthographic, 31 m behind and 76 m above the car (82 m along its axis). Godot's sphere must enclose the slice that starts at the camera's near plane, so the first cascade (r 98.6 m portrait, 147 m landscape) is mostly air. The visible ground at rest is only 62.6 × 28.2 m in portrait. The radius is also sized for the widest speed zoom, 1.6× the resting view. In events this, not the blend, sets the top-down shadow quality.

### Owner screenshots (v0.1.63, profiles per file unknown)

All eight stills are 691 × 1536 portrait WebP, from a 1080 × 2400-class phone.

* **1000078523** (Fuji top-down) shows a comb of ~15 px steps along the car shadow (≈ 23 px native, ≈ 0.6 m on the ground). That is far coarser than any rolled HIGH/ULTRA cascade. It matches an un-rolled 2048 legacy atlas stretched 3.4× by the Golden Hour sun, so it may be the SOFT legacy option. This is a hypothesis only.
* **1000078526** shows the soft, smeared outline that matches the blended HIGH captures.
* **1000078530** shows "FPS 28, frame 29.6 ms, 413 draw calls" with the diagnostics overlay on. I do not treat it as a benchmark.
* **The Drift It still** is a visual reference only. Its car shadow is a short, soft contact shadow without stepping, which an unblended near cascade approaches.

## 2. Weaknesses of the existing implementations

### Q1. What I would have done differently from Astra (01C, PR #86)

* **Root cause.** 01C correctly found the base clamp but treated atlas size as the lever. Its own data hint at the blend: shrinking the first split *worsened* the 4096 near-car edge, which a depth-0 blend predicts. The 36 m HIGH/8192 split is a workaround for the blend; with the blend off, it should be re-measured and probably dropped.
* **A qualification nobody can reach.** A fresh install never has `user://nitro_shadow_qualification.json`, so HIGH and ULTRA silently run the 4096 atlas on every device. Writing the record needs a GL interposer loaded through `LD_LIBRARY_PATH`, a desktop Python importer and a manually supplied byte budget. None of that can run on a phone or in a browser. The context key also includes the driver/API version string, so every driver update silently revokes a promotion.
* **The 33.3 ms p95 gate is the wrong test for every profile.**
  * With V-Sync (the project default), frame times quantise to the refresh interval. On a 60 Hz panel, a tier that halves the frame rate to 30 fps still passes (p95 = 33.3 ms); on a 120 Hz panel, a 4× drop passes.
  * It compares absolute time instead of the change against the 4096 tier on the same device.
  * With 48 samples, the p95 is just the third-worst frame.
  * HIGH and ULTRA share one threshold although they are meant for different things.
* **16384 is not a reasonable tier.** It costs 512 MiB of D16 (1 GiB if a driver pads D24 to 32 bits) and +65 % software frame time here. The full atlas is cleared every frame, and on tile-based phones a 16384² depth target is written out to shared memory. The unblended 8192 reaches the same chase car edge at a quarter of the memory.
* **Worth keeping from 01C:** legacy-option diagnostics, releasing a large atlas when the race exits, re-resolving on resize, and the honest `atlas_requested/submitted/observed` fields.

### Q2. What I would have done differently from Sonnet (01D, PR #85)

* **Desktop ULTRA 2.0× supersampling + 2× MSAA** renders 4× the pixels. Here it nearly doubled the frame time and added ~30 MB at a 960 × 540 window (§4 F). 01D measured about 30 % lower geometric edge error for it, and it does nothing for shadows. As a default it is poor value: native 4× MSAA gets most of the geometric anti-aliasing for far less. I would offer supersampling only as an explicit developer or screenshot toggle.
* **HIGH native on every phone** removes the pixel budget even on 1440 × 3200 panels. There the extra 1.8 MP are barely visible at phone DPI and the cost is unmeasured. I would keep a phone budget around 3.7 MP and spend the saving on MSAA, which `EXT_multisampled_render_to_texture` keeps on-chip.
* **2× and 4× MSAA could not be separated.** llvmpipe allocates 4 samples for a 2× request, as 01C also observed, so "HIGH = ULTRA = 8×" is a software artefact, not a hardware finding.
* **Not considered: texture filtering.** The project uses anisotropic 4× (`rendering/textures/default_filters/anisotropic_filtering_level`, read once at startup). Distant chase asphalt is limited by it, and desktop 16× is normally cheap. Not measured here.
* **Worth keeping from 01D:** the module contract, viewport-meta restore, honest fallbacks for FSR/FXAA/TAA, resize re-evaluation and the native-resolution HUD. Its hook patch applies cleanly on top of this branch (`git apply --check` PASS).

## 3. The alternative implemented here (Phase 3)

**Changes** (final candidate `8e33cac`):

* **Profile flag.** `render_quality.gd` `PROFILES` gains `blend`. LOW and MEDIUM keep `true`, so the owner-approved Android default look is unchanged until a phone A/B. HIGH and ULTRA use `false`.
* **Per-camera rule.** `RQ.split_blend(s, ortho, coarse_ratio)` decides for each camera. Chase follows the profile. Top-down blends while the second cascade is at most 2× the first (`TOP_BLEND_MAX_RATIO`; Club/Pro events 1.4–1.7×), and unblends beyond that (practice and Park, ≈ 20×). The ratio uses the widest-zoom radii, so it is constant for a race and cannot flap. `race_environment.fit_shadows()` applies it to the active sun, only for profiles and only when it changes.
* **Unblended fit.** `RQ.fit_perspective()` now fits unblended cascades correctly: cascade *i* spans `[d_i, d_i+1]` instead of `[d_i-1, d_i+1]`, so each radius and split end is solved from the previous split end. Without this, the second cascade's sphere would change size while the lens zooms, i.e. the issue #48 shimmer would return. The radius cache is keyed by the blend state, so AUTO's fallback from HIGH to MEDIUM refits.
* **Diagnostics.** `describe()` adds `blend_splits` to the `NITRO_RENDER` sun record.
* **Unchanged:** atlas sizes, filters, ranges, bias, sun roll, MSAA, render budgets, the top-down fit, legacy options 0–4, receivers and assets. LOW and MEDIUM frames are byte-identical to the base (§9).

**Trade-offs.**

* **Split step behind the chase camera.** The texel density now steps 4.2× at the first split (32.3 m, a fixed distance from the camera) instead of blending. A long shadow crossing it changes from crisp to soft at one depth. In the matched stills ([seam.png](v0164-task01r-evidence/seam.png)) this is not visible as a line. In motion the step travels with the camera; device motion is **NOT RUN**.
* **Visible texel staircase.** A crisp edge shows the staircase the blend used to blur. On the 01C kerb transects, the local contour moves 0.232 px per 4 cm pose, against 0.171 px blended (worse). Over the whole car contour, the crawl improves from 0.147 to 0.106 px. At 8192 the local value is 0.188 px, the same as 01C's tuned 8192.
* **Possible first-switch hitch.** `LIGHT_USE_PSSM_BLEND` is a scene-shader specialization constant (`rasterizer_scene_gles3.cpp:3671`). Switching between a blended and an unblended camera compiles the other variant of each visible material once per process. On a phone that may hitch the first camera switch; GLES3's program cache then keeps the variant. A one-frame pre-warm during the race load would remove it. Neither the pre-warm nor the hitch was implemented or measured on a device.
* **Fewer shadow-pass primitives** wherever a camera is unblended: the second cascade no longer covers the casters in front of the split.

## 4. Visual quality and performance evidence

**Method.** I used the 01C matched scene and metric:

* Seed-1 Touge Circuit, with the white Lada parked 2.25 m inside the right edge at arc 942.657 m (Fuji: 822.020 m).
* The real chase and top-down rigs, trees casting, wind and clouds frozen.
* 960 × 540 and HIGH image settings unless noted.

My harness `game/tests/task01r_shadow_capture.gd` extends the 01B harness and repeats 01C's pose and motion procedure; `analyze.py` contains 01C's metric verbatim. I first reproduced 01C's published 4096 baseline exactly (car 7.391 px, barrier 22.567 px, step 0.171 px) and its 8192 atlas-only row (3.636 / 16.393 / 0.237). **Every unshadowed control frame (sun shadows off) matched its base frame byte for byte: 44 of 45 pairs**, so only the shadows differ. The 45th is experiment E, which moves the camera on purpose (§4 E).

### A. Chase, Touge, Golden Hour: the 01C pose (01C metric in px; lower is sharper)

| Configuration | Atlas (D16) | Car edge | Barrier edge | Car edge step / pose | Car mass CV | Whole-car crawl |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| HIGH today: 4096 blended | 32 MiB | 7.39 | 22.57 | 0.171 | 1.48 % | 0.147 |
| ULTRA today (desktop): 8192 blended, 140 m | 128 MiB | 3.89 | 18.42 | 0.236 | 1.05 % | 0.149 |
| 8192 blended, atlas only | 128 MiB | 3.64 | 16.39 | 0.237 | 1.07 % | 0.140 |
| 01C HIGH candidate: 8192 blended, 36 m split (01C head `36cf39d`, its own script, rerun here) | 128 MiB | 3.33 | 13.63 | 0.184 | 0.90 % | 0.118 |
| 01C 16384 blended, atlas only (published, same scene) | 512 MiB | 2.02 | 7.50 | 0.113 | 0.73 % | – |
| **01R HIGH: 4096 unblended** | **32 MiB** | **2.68** | **7.16** | 0.232 | **0.63 %** | **0.106** |
| **01R ULTRA: 8192 unblended, 140 m** | **128 MiB** | **1.58** | **3.67** | 0.188 | **0.48 %** | **0.105** |
| Reference: 16384 unblended | 512 MiB | 1.58 | 2.16 | 0.042 | 0.49 % | 0.058 |

[chase-edges.png](v0164-task01r-evidence/chase-edges.png) shows the car and barrier crops at 1:1, enlarged 2× with nearest-neighbour. The barrier shadow on the slope, washed out under the blend, becomes a continuous band ([seam.png](v0164-task01r-evidence/seam.png)). The issue #48 zoom-breathing diagnostic is unchanged (§9).

### B. Owner view: portrait 1080 × 2400

This uses a region-free car metric. The *edge index* counts the 10–90 % transition area per contour pixel. It also includes the albedo changes of the receivers under the shadow, so it compares configurations within one view, not across views. *Crawl* is the mean contour displacement between 4 cm poses in which car and camera move together. Touge, Golden Hour, car at the 01C station.

| Portrait 1080 × 2400 | Atlas | Edge index | Crawl per pose | Car mass CV | Shadow-pass primitives |
| --- | ---: | ---: | ---: | ---: | ---: |
| Top-down, HIGH today = **01R HIGH** (event: blended) | 32 MiB | 11.78 | 0.511 px | 2.20 % | 86,148 |
| Top-down, 4096 unblended (rejected for events) | 32 MiB | 11.36 | 0.613 px | 2.28 % | 76,034 |
| Top-down, **01R ULTRA: 8192 blended** (event) | 128 MiB | **10.09** | **0.397 px** | 2.16 % | 86,148 |
| Top-down, 8192 unblended (control) | 128 MiB | 9.64 | 0.369 px | 2.10 % | 76,034 |
| Top-down, 16384 unblended | 512 MiB | 8.61 | 0.333 px | 2.22 % | 76,034 |
| Chase, HIGH today: 4096 blended | 32 MiB | 11.52 | 0.553 px | 1.48 % | 158,656 |
| Chase, **01R HIGH: 4096 unblended** | 32 MiB | **10.31** | **0.407 px** | **0.79 %** | **115,152** |

**For the owner's event top-down view the blend is not the fix.** Unblended at 4096, the edge improved 4 % but the crawl got 20 % worse, because the blended coarse map had partly averaged the first cascade's texel-grid aliasing. The final candidate therefore leaves the event top-down view exactly as it is today (§9, byte-identical). Top-down quality follows the first cascade's texel size: 8192 with the event blend improves the edge index by 14 % and the crawl by 22 % against today (10.09 / 0.397 px). At 8192 the unblended control is marginally better still (9.64 / 0.369 px), so a later refinement could blend top-down only below 8192; I left the rule simple. Portrait chase improves on every metric. [portrait-top.png](v0164-task01r-evidence/portrait-top.png) shows the 1:1 crops.

### C. Landscape top-down, Fuji and the Park

* **Touge top-down at 960 × 540, Golden Hour, 4096 unblended vs blended** (region-free metric): edge index 2.55 → 2.53, crawl 0.109 → 0.121 px, mass CV 2.62 → 2.79 %. No gain and slightly more crawl.
* **Fuji Speedway Short, portrait top-down**: the same pattern, edge index 13.62 → 13.23 and crawl 0.421 → 0.490 px.
* **Fuji chase and top-down**, DAY and Golden Hour: compared in [views.jpg](v0164-task01r-evidence/views.jpg).

**Nitro Wheelz Park** (practice/free mode, top-down far plane 4000 m, portrait, Golden Hour, HIGH): under the blend, the car's top-down shadow is barely visible. 42 % of it comes from a ≈ 2 km-radius cascade in which the car is smaller than one texel. Unblended, by the final rule, it is a proper car shadow ([park-top.png](v0164-task01r-evidence/park-top.png)); the unshadowed frames are identical. Shadow-pass primitives fall from 54,132 to 30,540 top-down and from 156,856 to 115,202 in the Park chase view. The same defect affects every profile, MEDIUM included, in practice races and the Park (§10, item 2).

### D. Cost (software GL, never a phone or GPU claim)

Three alternating repeats per build (base, candidate, base, …) in one session, with no other process running. Each value is a run median over 24 timed frames after 6 settle frames, Touge, Golden Hour, 960 × 540. Candidate = `f570a9a`; its chase path is identical to the final candidate.

| View, 960 × 540 | Build | Run medians (ms) | Median of medians | Worst p95 | Shadow-pass primitives | Visible draws |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Chase, Golden Hour | base | 238.4 · 228.4 · 248.2 | 238.4 ms | 269.7 ms | 129,626 | 208 |
| Chase, Golden Hour | candidate | 295.4 · 226.4 · 233.0 | 233.0 ms | 343.9 ms | 103,994 | 200 |
| Top-down, Golden Hour | base | 135.0 · 132.6 · 150.2 | 135.0 ms | 165.7 ms | 91,408 | 103 |
| Top-down, Golden Hour (unblended; *not* the final event rule) | `f570a9a` | 154.1 · 124.7 · 123.8 | 124.7 ms | 186.4 ms | 54,032 | 79 |

The event top-down view of the final candidate renders the base's frames byte for byte, so its cost is the base row.

The candidate chase is equal within run-to-run noise (one candidate run had a 295 ms median, the other two 226 and 233 ms). The atlas allocation is unchanged (32 MiB at HIGH), and so is Godot's video-memory counter (76.1 MB). The certain saving is in shadow-pass work: chase −20 % primitives landscape, −27 % portrait. Hardware GPU time is **NOT RUN**.

### E. Experiment, not implemented: top-down camera distance

An orthographic image should not depend on the camera's distance along its axis, but Godot's cascade sphere does. In the harness only (`TOP_DIST=50`), I moved the drone camera from 82 m to 50 m. That shrinks the first top-down cascade from r 98.6 m to 74.2 m (1.33× finer texels) at no memory cost.

The result: crawl 0.613 → 0.463 px and mass CV 2.28 → 1.39 %, but edge index 11.36 → 13.74 (worse). More importantly, **the unshadowed frame was not identical**: 229,360 pixels changed, up to 60 of 255 levels, on the car body, barrier band and bushes. View-dependent specular and reflections move with the camera even for an orthographic projection. Moving the camera is therefore not image-neutral and is **not recommended** as-is.

A camera-aware top-down fit should instead raise the near plane, whose depth does not enter the shading. It would need a terrain-height guard against clipping hillsides. Not implemented; this needs its own measurement.

### F. Combined image and shadow workload

Desktop ULTRA with 01D's hook applied to the base (`b9244d0` module and patch): 2.0× supersampling with 2× MSAA, so the 3D view renders at 1920 × 1080 for a 960 × 540 window. Shadows are the base ULTRA ones (8192, blended). Same pose and harness:

| ULTRA variant, Touge chase, Golden Hour | Frame median / p95 (software) | Video memory (Godot counter) | Car / barrier edge (01C metric) |
| --- | ---: | ---: | ---: |
| Base ULTRA: 8192 blended, native, 4× MSAA requested | 255 / 288 ms | 84.0 MB | 3.89 / 18.42 px |
| 01D ULTRA: + 2.0× supersampling, 2× MSAA | 470 / 509 ms (1.84×) | 113.7 MB | 3.89 / 18.46 px |
| 01R ULTRA: 8192 unblended, native, 4× MSAA requested | 248 / 278 ms | 84.0 MB | 1.58 / 3.67 px |

Supersampling does nothing for the shadow defect: the edges are measured in output pixels, and the shadow-map texels are unchanged. These are single software runs; the ordering, not the ratios, is the finding.

## 5. Proposed LOW / MEDIUM / HIGH / ULTRA per platform

"Split rule" = chase unblended; top-down blended in events and unblended in practice/Park. The shadow columns are the measured part of this task. The image settings follow the source audit and 01D's software measurements, and need device timing.

| Profile | Android app | Web, desktop browser | Web, phone browser | Linux / Windows |
| --- | --- | --- | --- | --- |
| **LOW** | 2048 blended, PCF5, 70 m; no MSAA; ≤ 1.6 MP | 2048 blended, PCF5, 70 m; no MSAA; ≤ 1.2 MP | same, ≤ 1.2 MP (AUTO default) | 2048 blended, PCF5, 70 m; no MSAA; ≤ 2.1 MP |
| **MEDIUM** | 4096 blended, PCF5, 100 m; no MSAA; ≤ 3.7 MP (AUTO default, unchanged). After an owner phone A/B: the split rule (it is free) | 4096 blended, PCF5, 100 m; ≤ 2.1 MP (AUTO default) | 4096 blended; ≤ 1.2 MP | 4096 blended, PCF5, 100 m; native |
| **HIGH** | **4096, split rule**, PCF13, 120 m; MSAA 2× (measure 4×: on-chip resolve); ≤ 3.7 MP | same shadows; MSAA 2×; ≤ 3.7 MP | same shadows; MSAA 2×; ≤ 2.1 MP | same shadows; MSAA 2×; native (AUTO default) |
| **ULTRA** | 4096, split rule, 140 m, MSAA 4×, ≤ 3.7 MP. **8192 only after automatic qualification** (Q4) and ≥ 6 GiB RAM: this is what improves the event top-down view | 4096, split rule, MSAA 4×; 8192 only after automatic qualification (context-loss risk) | 4096, split rule, MSAA 4× | **8192, split rule**, PCF13, 140 m; MSAA 4×; native; no supersampling by default |
| Developer only | 16384 atlas, 2× supersampling | – | – | 16384 atlas, 2× supersampling |

How the tiers differ visibly:

* **LOW → MEDIUM** doubles the atlas and the range.
* **MEDIUM → HIGH** removes the coarse-cascade mixture behind the chase camera (car edge 7.4 → 2.7 px), restores the top-down car shadow in practice races and the Park, and adds PCF13 and MSAA.
* **HIGH → ULTRA** halves the near texels: chase car edge 2.7 → 1.6 px, event top-down edge index 11.8 → 10.1 and crawl −22 %.

ULTRA on desktop already requests 8192 at the base, so that row adds no new allocation.

## 6. Estimated memory

| Item | Formula | Examples |
| --- | --- | --- |
| Sun shadow atlas | size² × 2 B (D16; D24 may be padded to 4 B) | 2048: 8 MiB · 4096: 32 MiB · 8192: 128 MiB (256 MiB D24) · 16384: 512 MiB (1 GiB D24) |
| 3D colour and depth, single sample | pixels × (4 B RGBA8 + 4 B D24S8) | 1080×2400: 21 MB · 1920×1080: 17 MB · 2560×1440: 29 MB · 3840×2160: 66 MB |
| Desktop/Web MSAA renderbuffers | pixels × 8 B × samples | 1080p 2×: 33 MB · 1080p 4×: 66 MB |
| Android MSAA (`EXT_multisampled_render_to_texture`) | samples live in tile memory | the extension needs no full-size multisample allocation; driver dependent |
| 01D desktop ULTRA 2.0× at 1080p, 2× MSAA | 8.3 MP × (8 + 16) B | ≈ 200 MB (01D measured +65 MB at 720p) |

Totals for the shadow atlas and 3D buffers, excluding scene textures:

| Configuration | Approximate total |
| --- | ---: |
| Proposed HIGH, 1080p desktop | 82 MB |
| Proposed ULTRA, 1080p desktop | 211 MB |
| 01C ULTRA 16384 + 01D ULTRA supersampling, 1080p desktop | 712 MB |
| HIGH, 1080 × 2400 phone | 53 MB |
| ULTRA with an 8192 atlas, 1080 × 2400 phone | 149 MB of the phone's shared RAM |

These are formula budgets, not VRAM readback. Compatibility has no reliable per-allocation counter; the directional atlas bypasses `RENDERING_INFO_VIDEO_MEM_USED`, as 01C showed.

## 7. Answers to the remaining questions

**Q3. Making HIGH and ULTRA genuinely usable.** Let the quality come from changes that cost little: correct cascade blending (free), PCF13 (one extra fetch pattern), and MSAA (cheap on tile-based GPUs and on desktop). Keep the atlas at 4096 for HIGH everywhere, and make 8192 the ULTRA default only on desktop, where the base already requests it. On phones and Web, promote ULTRA to 8192 only through the automatic, crash-safe qualification below; that is what improves the owner's event top-down view. The tiers then differ visibly without depending on a hand-made file.

**Q4. Testing higher shadow tiers without device JSON files.** Yes, automatically, inside the game:

1. *Static gate.* The GL texture and viewport limits must be at least the tier (01C's off-tree `Window.max_size` probe gives `GL_MAX_VIEWPORT_DIMS`). On unified-memory devices, add a RAM gate from `OS.get_memory_info()["physical"]`, for example 8192 only with ≥ 6 GiB. Where no memory figure exists (Web), only an explicit opt-in may try 8192.
2. *Crash sentinel.* Before a tier's first submission on this device context (adapter, renderer, model, engine minor version), write `pending: ULTRA/8192` to `user://nitro_render_caps.cfg` and flush; clear it after the trial ends. A sentinel still present at the next launch means the process died during the trial (Android low-memory kill, driver reset, WebGL context loss). That tier is then marked failed and never retried automatically.
3. *A/B trial during the 3-2-1 countdown,* when the scene and camera are static.
   * Alternate about 1.5 s at the baseline 4096 and 1.5 s at the candidate, twice (ABAB cancels thermal drift), skipping the reallocation frame after each switch.
   * Promote if the candidate's median frame time is within 10 % of the baseline's *and* its missed-refresh rate rises by at most 2 percentage points. A missed refresh is a frame longer than 1.5 × the `DisplayServer.screen_get_refresh_rate()` interval.
   * This replaces the absolute 33.3 ms p95.
4. *Watchdog.* Extend AUTO's governor to the atlas of explicit profiles. If a promoted tier later runs more than 25 % slower than its recorded baseline for a whole window (thermal throttling), drop one tier once and record why.
5. *Report* the decision, its reason and the trial numbers in `NITRO_RENDER`, so owner QA logs explain every fallback.

**Q5. Allocation failures, unsupported settings, excess memory, startup recovery.**

* **Allocation.** Treat the atlas as unverifiable at allocation time, because GLES3 does not check `glTexImage2D`. Prevent rather than detect: static limits, a RAM gate, and never 16384 for players.
* **Startup recovery.** The crash sentinel recovers on the next start without a reinstall.
* **Unsupported image features** stay as 01D handles them: a recorded fallback, never set.
* **Memory release.** Always release a large atlas when leaving the race (from 01C).
* **Web.** `user://` lives in IndexedDB, and a write just before a context loss might not persist. The sentinel must therefore be written and synced a frame *before* the first large submission. That ordering is a requirement for the implementation, not something verified here.

**Q6. Are atlas size and supersampling the best use of the GPU budget?** No.

* Behind the chase camera, the blend policy is worth more than two atlas doublings for the car and the barrier, and costs nothing.
* 16384 costs 16× the memory of 4096 for less than the blend change delivers.
* Supersampling multiplies shading and bandwidth by four to fix geometric edges that MSAA already fixes cheaply, and it does not touch shadow edges.
* The atlas does matter for the event top-down view (8192: edge index −14 %, crawl −22 %), so 8192 is where ULTRA's memory should go.

**Q7. Better quality at lower cost?** Yes, measured. 01R HIGH at 4096 is sharper on both chase shadow edges than 8192 blended, with 20 % (landscape chase) to 27 % (portrait chase) fewer shadow-pass primitives. In practice races and the Park it also restores the top-down car shadow. For the event top-down view, the next candidate is a camera-aware top-down fit; experiment E shows that simply moving the camera is not image-neutral.

**Q8. Compatibility everywhere, or per-platform backends?** Keep Compatibility as the single shipping renderer now:

* the Web export can only use it;
* the art and custom shaders (`road_lighting`, `pavement_paint`, `park_verge`, vegetation) are tuned for it;
* one renderer keeps one look and one QA matrix.

Later, and separately, a **desktop Forward+ build** is the most promising alternative: PCSS soft shadows, banded cascade blending, TAA/FSR2, SSAO and better glow. It is followed by the **Vulkan Mobile renderer on Android** for capable phones, keeping the OpenGL fallback. Both need matched art re-validation and their own QA matrix, and neither is justified until the Compatibility wins here are integrated and measured on devices. No migration was attempted.

## 8. Hardware limitations

* Only Mesa llvmpipe was available. Frame times are CPU-raster costs, useful only for relative comparisons within these tables. There is no GPU time, VRAM residency, bandwidth, thermal or power data.
* llvmpipe uses 4 samples for a 2× MSAA request, so HIGH and ULTRA anti-aliasing cannot be told apart here.
* Physical Android (the owner's phone), hardware WebGL2, a Windows GPU and a Linux GPU: **NOT RUN**.
* The owner's original recording was inaccessible. Motion conclusions come only from my deterministic 4 cm pose sequences and zoom sweeps.

## 9. Tests

| Check | Result |
| --- | --- |
| `render_quality_test` (headless, pinned 4.7.2) with the new blend and split-rule assertions | **PASS** |
| Negative control 1: chase unblended with the old blended-slice fit | **FAIL as intended**: cascade radii drift while the lens zooms (184.07..185.37 m) |
| Negative control 2: HIGH/ULTRA blend restored to `true` | **FAIL as intended**: policy and per-camera checks fail |
| Negative control 3: top-down blends regardless of the cascade ratio | **FAIL as intended**: "unblended at 4000 m" fails for Golden Hour and DAY |
| Issue #48 zoom-breathing diagnostic (`diagnose_shadow_breathing.gd`, Touge, HIGH, fit on), changed shadow pixels per zoom step | **PASS, no regression**: chase FOV sweep 14.92 % (base) vs 14.47 % (candidate) of shadowed pixels; control sweep 25.38 % vs 25.36 %. The candidate shows 30 % more shadowed pixels (5,871 → 7,649) because shadows the blend erased now render. |
| 01B fixed-caster receiver probe (`capture_shadow_receivers.gd`), HIGH and ULTRA, trees on | **PASS**, 11/11 probes on the base, on `f570a9a` and on the final `8e33cac` |
| LOW and MEDIUM unchanged: lit and unshadowed frames, chase and top-down, base vs candidate | **PASS**, byte-identical |
| Event top-down unchanged in the final candidate: lit frames base vs `8e33cac` | **PASS**, byte-identical: Touge landscape and portrait, Fuji, Golden Hour and DAY, all nine motion poses. Final chase frames are byte-identical to `f570a9a`'s. |
| Matched unshadowed controls (sun shadows off, base vs candidate) | **PASS**, 44 of 45 pairs byte-identical; the exception is experiment E (camera moved), as designed |
| Reproduction of 01C's published 4096 and 8192 rows and of its 36 m HIGH candidate | **PASS** (exact) |
| Focused Godot specs on the final candidate: import, `smoke_test`, `render_quality_test`, `scoring_palette_test`, `environment_polish_test`, `qa_hotfix_test`, `task05_camera_skid_test`, `three_circuits_test`, `park_site_test`, `ui_desktop_layout_test` | **PASS** |
| `production_lighting_test` | **FAIL at first, then PASS.** Its chase check hard-coded `blend_splits == true` and measured the second cascade from the lens. It now expects the split rule and measures an unblended cascade from the split. Negative control (old blended-slice fit with the chase unblended): **FAIL as intended**, the second cascade drifts 157.0 → 158.3 m while zooming. The unmodified test still passes on the base. |
| `tools/check_project.py` against the 01B base and against `origin/main` | **PASS** (Godot/Android items NOT RUN there) |
| Python: 8 foundation and 14 release-channel unit tests | **PASS** |
| Full `tools/run_godot_checks.sh` suite, local, pinned 4.7.2, code of `3ae8215` (a later commit only rewords a comment) | **PASS**: 82 specs plus the two-process network rounds, exit 0, no failure, no process killed after its PASS line |
| Hosted CI on draft PR #88 at `3ae8215` | **PASS**, all five workflows: [Foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46669627010), [Godot pinned import and smoke](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46669627067), [Android debug build](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46669627023), [Linux/Windows desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46669627001), [Web export and browser runtime](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46669627466). Software renderers only; not device acceptance. |
| Android device, hardware WebGL2, Windows GPU, Linux GPU, device motion, first-camera-switch hitch on a phone | **NOT RUN** |

## 10. Recommendation to the Technical Lead

1. **Integrate the split-blend rule first**, before any atlas-tier work. It is one `PROFILES` key, `split_blend()`, one block in `fit_shadows()` and the unblended fit. Against 01C, only the `PROFILES` table conflicts textually: keep 01C's atlas values and add the `blend` keys; the fit code merges automatically. Against 01D, the hook patch applies cleanly.
2. **Practice and Park top-down shadows are broken today for every profile** (a blended cascade ≈ 20× coarser). Fix them for MEDIUM too, either by applying the split rule to all profiles or by giving the top-down camera the 320 m far plane that events already use. It is a correctness fix, but it changes the owner's default Android look, so it needs owner approval.
3. **From 01C, keep** the diagnostics, the atlas release on race exit and the resize path. **Drop** the 16384 ULTRA tier, the 8192 HIGH request and (after re-measuring with the blend off) the 36 m HIGH split. Do not use the manual JSON as a player-facing gate; it may stay as a lab tool.
4. **From 01D, keep** the module, contract and honest diagnostics. **Make desktop supersampling opt-in** and keep a phone pixel budget for HIGH.
5. **Owner phone A/B on one build:**
   * HIGH today vs 01R HIGH in chase on Touge and Fuji, Golden Hour, driving past the barrier. Ask specifically whether the split step ~30 m ahead is visible, and whether the first CAMERA switch hitches.
   * Then the Park top-down at MEDIUM, with and without the split rule.
6. **Next engineering tasks:**
   * automatic, crash-safe tier qualification (Q4/Q5), so 8192 can reach capable phones for the top-down view;
   * then a camera-aware top-down fit using the near plane;
   * then a desktop anisotropic 16× measurement.
7. The Technical Lead retains final architectural and integration authority. Nothing here is merged or shipped.

## Files

* **Production:** `game/scripts/lighting/render_quality.gd` (blend policy, `split_blend`, unblended fit, diagnostics) and `game/scripts/lighting/race_environment.gd` (per-camera application in `fit_shadows`).
* **Tests:** `game/tests/render_quality_test.gd` (blend and split-rule assertions, blend-aware fit check), `game/tests/production_lighting_test.gd` (blend-aware chase cascade check) and the new `game/tests/task01r_shadow_capture.gd` (+ `.uid`).
* **Evidence:** this handoff and `docs/dev/handoffs/v0164-task01r-evidence/`.
* **Not touched:** receivers, assets, UI, workflows, project settings, version, CHANGELOG / HANDOFF / QA matrix, WORK_STATE, other agents' branches.

## Handoff template (docs/dev/HANDOFF_TEMPLATE.md)

```text
ISSUE / CLAIM / OWNER: Task 01R (owner-dispatched rendering challenge), refs #48. No issue comment or claim was
  posted; the brief assigned the branch. Owner Karll; Technical Lead integrates.
MODEL / TOOL VERSIONS: Claude Opus 5.5 (claude-opus-5-5), session effort record xhigh (High requested); Claude Code
  2.1.333; Godot 4.7.2.stable.official.ed1daf0bf; Mesa 25.2.8 llvmpipe; Python 3 with NumPy 2.5.3, Pillow 13.0.0.
BASE BRANCH + SHA: fix/v0164-shadow-receivers @ c7e1ebcb96659e44da8bee48c31e1bb0d998f06a (01B, PR #83)
WORK BRANCH + HEAD SHA: experiment/v0164-opus-rendering-challenge; final candidate code 8e33cac; see PR #88 for the head.
OTHER OPEN PRs REVIEWED: #83, #84, #85, #86 (read only; #86 PROFILES conflicts textually, #85 hook applies cleanly);
  #15, #30, #32, #35, #36, #38 touch no file changed here.
PATHS TOUCHED: game/scripts/lighting/{render_quality,race_environment}.gd, game/tests/{render_quality_test,
  production_lighting_test,task01r_shadow_capture}.gd (+ .uid), this handoff and its evidence folder.
PATHS NOT TOUCHED: receivers, assets, UI, workflows, project.godot, VERSION, CHANGELOG, HANDOFF.md, QA matrix, WORK_STATE.
WHY THIS FIX / USER EVIDENCE: owner v0.1.63 stills (stepped/smeared car shadows) and the brief's HIGH/ULTRA goal;
  root cause in scene.glsl PSSM2 blend from depth 0 (section 1).
IMPLEMENTATION + EXACT FILE/FUNCTION: render_quality.gd PROFILES.blend, split_blend(), fit_perspective(), describe();
  race_environment.gd fit_shadows() + _set_blend().
TESTS: PASS / FAIL / NOT RUN: section 9.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN (software GL only).
APP VERSION / ARTIFACT LINK: none; v0.1.63 stamp unchanged, no APK.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED: LOW/MEDIUM and event top-down byte-identical to the base;
  risks: split step ~32 m ahead in chase, first-camera-switch shader compile, crisper texel staircase.
WHAT REMAINS / WHY: device A/B and motion, automatic tier qualification, camera-aware top-down fit, MEDIUM decision
  for practice/Park top-down (owner approval).
NEXT SAFE ACTION FOR THE NEXT AGENT: section 10, items 1, 2 and 5.
```
