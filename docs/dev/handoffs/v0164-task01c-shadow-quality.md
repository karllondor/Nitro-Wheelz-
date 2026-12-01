# Task 01C · Directional shadow quality

The 8192 HIGH candidate reduced the measured Touge car-shadow edge from **7.39 to 3.33 screen pixels** and the barrier edge from **22.57 to 13.63 pixels**. Godot drew complete 4096, 8192 and 16384 D16 framebuffers on Linux llvmpipe. Its measured 8192 frame cost exceeded the promotion budget, so the ordinary race selected 4096 and logged the reason. Physical device acceptance remains **NOT RUN**. [Matched shadow edges](v0164-task01c-evidence/shadow-edges.png) · [Nine-pose motion comparison](v0164-task01c-evidence/motion.webp) · [GL observations](v0164-task01c-evidence/native-gl.txt)

| Provenance | Value |
| --- | --- |
| Model | Codex, GPT-6. Requested Astra Pro, High. The exact serving variant was unavailable. One agent. |
| Branch and target | `feat/v0164-task01c-shadow-quality` → `fix/v0164-shadow-receivers` |
| Exact 01B base | `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a` |
| Tested implementation HEAD | `56608bb15efe0bda4354a9751f2fd487c5e9970e`. The subsequent commit adds the evidence and handoff. The draft PR records the complete review HEAD. |
| Runtime | Godot `4.7.2.stable.official.ed1daf0bf`, Debian 13 x86-64, X11, `gl_compatibility` / `opengl3`, OpenGL 4.5 Core, Mesa 25.0.7-2+deb13u1 llvmpipe, LLVM 19.1.7, 256 bits |
| Prior evidence | The 01B fixed-caster and race images are repository reproductions. The owner’s later private phone attachments were unavailable to this session. [01B handoff](v0164-task01b-shadow-receivers.md) · [01 rendering handoff](v0163-task01-rendering.md) · [Issue 48](https://github.com/karllondor/Nitro-Wheelz-/issues/48) |

## Why larger maps sometimes made no difference

At the base, both MEDIUM and HIGH asked for 4096. ULTRA asked for 8192, then `settings()` clamped every non-desktop result to 4096 before the sole global atlas setter. The diagnostic echoed the selected integer. Comparing whole presets also changed MSAA, filter or range. The earlier 01B receiver geometry and paint UV corrections addressed separate faults. [Base profile and clamp](https://github.com/karllondor/Nitro-Wheelz-/blob/c7e1ebcb96659e44da8bee48c31e1bb0d998f06a/game/scripts/lighting/render_quality.gd#L64)

Godot's 4.7.2 project setting advertises 256–16384. The GLES3 setter rounds to a power of two, stores the request and releases the old texture/FBO when the settings change. A directional-shadow draw later creates one square 2D D16 or D24 texture and attaches it as depth. This path provides neither an allocation result nor an automatic smaller-FBO retry. The texture limit constrains storage and the viewport dimensions constrain rasterization. The observed renderbuffer limit is recorded separately because this atlas uses a texture attachment. Two blended cascades share the atlas, each using its full width and half its height for one sun. [Project setting](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/rendering_server.cpp#L3673) · [Allocation, setter and cascade rectangles](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/storage/light_storage.cpp#L1697)

Compatibility returns null for the public RenderingDevice. Its directional atlas setter returns void and GDScript has no directional depth RID, allocation getter or free-VRAM counter. GLES3 reads `GL_MAX_TEXTURE_SIZE` and `GL_MAX_VIEWPORT_DIMS` internally. A fresh off-tree Window exposes the latter through its initial `max_size`. It returned 16384 × 16384 here, matching GL, and 0 × 0 in the headless dummy run. Texture, renderbuffer and both viewport limits were 16384 in the instrumented GL context. [RenderingServer API](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/doc/classes/RenderingServer.xml#L1248) · [RenderingDevice availability](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/doc/classes/RenderingServer.xml#L1663) · [GL limits](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/storage/config.cpp#L120) · [Viewport limit getter](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/storage/utilities.cpp#L470) · [Window constructor](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/scene/main/window.cpp#L3706)

HARD/VERY LOW share one filtered comparison, LOW/MEDIUM select PCF5 and HIGH/ULTRA select PCF13, with an early exit for uniformly lit or shaded samples. The atlas-only comparison holds PCF13 fixed. The two-split shader blends toward the coarse cascade using `smoothstep(0, first_split, view_depth)`. This explains why shrinking the first cascade can worsen a near-car edge despite its finer texels. [GLES3 filter selection](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/rasterizer_scene_gles3.cpp#L3674) · [Filter kernel](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/scene.glsl#L1389) · [PSSM2 blend](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/scene.glsl#L2846)

## Runtime policy

| Option | Directional atlas policy |
| --- | --- |
| Legacy 0–4 | Original project-default / SOFT / 4096 / high-precision / HARD A/B settings. Diagnostics derive their requests from the same settings as the setter. |
| AUTO | Existing platform profile, image budget and one-way frame-time governor. Its shadow ceiling is 4096, with lower limits honored. |
| LOW / MEDIUM | Request 2048 / 4096 and honor smaller known dimensions and allocation budgets. |
| HIGH | Request 8192. An eligible 8192 race uses PCF13, two blended cascades and a 36 m first split at the widest chase lens. At 4096 it uses the previous 28.36 m fit. |
| ULTRA | Request 16384, then consider 8192, then the baseline. Each promoted size needs an ULTRA trial at its own image workload. Its existing 140 m chase range and fit are retained. |

A fresh installation has no prequalified large tier. The live viewport limit can lower the baseline. Larger maps also need a device-local `user://nitro_shadow_qualification.json` with matching engine revision, OS, model, renderer, driver, vendor, adapter and API version. The selector checks the GL texture and viewport limits, observed complete FBO dimensions and depth, explicit byte allowance, viewport coverage, AA and measured p95. I chose **33.3 ms p95** as the promotion budget for this candidate. A typical fresh HIGH selection therefore keeps its HIGH filter, range and image profile while explaining the 4096 atlas fallback. The importer produces the local record from native observations and timed race captures. No device name serves as a memory estimate. [Measured local record](v0164-task01c-evidence/llvmpipe-qualification.json) · [Device qualification procedure](v0164-task01c-evidence/reproduction.md)

`NITRO_RENDER` reports the profile goal in `atlas_requested_px`, the selection in the existing `atlas_px`, and the value actually sent in `atlas_submitted_px`. The void setter's acceptance is unobservable. `atlas_observed_px` stays null in ordinary gameplay. Earlier trial evidence, live viewport ceiling, storage budget and fallback reason have separate fields. During a resize the race reevaluates the atlas and resets its fit cache when the tier changes. Leaving the owning race releases a large global atlas. The ordinary 8K binding produced the same lit and unshadowed RGB bytes as the matched capture trial. [Native binding, resize and exit evidence](v0164-task01c-evidence/native-gl.txt)

## Matched scene and motion

The white Lada sits beside the right barrier, paved surface, blue/white kerb and painted zone on seed-1 Touge Circuit, with real tree casters enabled. The principal comparison uses CHASE / GOLDEN HOUR at arc 942.657098650887 m. The camera is at (39.9884, 102.4667, −59.5679), FOV 75.5°. All size-only runs use a 960 × 540 target, scale 1, HIGH's 2× MSAA request, PCF13, two blended splits, the same sun angles (−17°, −64°, roll 90°), bias 0.1 and normal bias 2.5. Mesa allocated four samples for the 2× request in the follow-up GL check. The parked chase fit reaches 136.77 m. Both circuits, both driving cameras and both lighting presets were also checked at 4096, 8192 and the 8192 candidate. All eight unshadowed controls matched their respective baseline byte for byte. [Eight race views](v0164-task01c-evidence/circuits.jpg) · [Per-view timing and counts](v0164-task01c-evidence/matrix.csv) · [Settings, hashes and raw timing samples](v0164-task01c-evidence/runs.json)

| Touge chase, Golden Hour | Car edge width, px | Barrier edge width, px | Car shadow mass variation over nine poses | Mean car-edge displacement per step, px |
| --- | ---: | ---: | ---: | ---: |
| 4096, 01B | 7.39 | 22.57 | 1.47% | 0.171 |
| 8192, atlas only | 3.64 | 16.39 | 1.10% | 0.237 |
| **8192, HIGH candidate** | **3.33** | **13.63** | **0.92%** | **0.184** |
| 16384, atlas only | 2.02 | 7.50 | 0.73% | 0.113 |

Only the car or only the barrier stopped casting for the paired masks. Edge width is the 90%–10% shadow transition on fixed transects. Car and camera advance together by 4 cm for each of eight steps. Mass variation is the coefficient of variation of the car-only shadow signal, including self-shadow. The local 50% car contour still moves slightly more at 8192 HIGH than at 4096. The bulk shadow varies less and the edge resolves more detail. These controlled poses characterize the projection, while the owner's original phone driving complaint remains open. [Measurement code and fixed regions](v0164-task01c-evidence/measure.py) · [All variant measurements](v0164-task01c-evidence/edges.json)

I tried two chase fits. At 4096 the 26 m split widened the car edge to 7.74 px and increased its motion to 0.256 px. The 36 m split sharpened it to 6.73 px but increased motion to 0.377 px. Both were rejected at 4096. At 8192, 36 m improved width, shadow mass stability and contour motion relative to the atlas-only control. That fit ships for HIGH at 8192 only. The far range, fade, bias, light direction, tree shadows and contact geometry were held fixed.

## Cost and allocation

| Observed D16 size | Nominal depth storage | Frame median / p90 / p95, ms |
| --- | ---: | ---: |
| 4096 | 32 MiB | 288.5 / 525.0 / 612.5 |
| 8192, atlas only | 128 MiB | 375.0 / 538.1 / 563.3 |
| 8192, 36 m HIGH fit | 128 MiB | 401.9 / 495.6 / 503.4 |
| 16384, atlas only | 512 MiB | 466.7 / 518.3 / 562.1 |

These timings pool two 24-frame batches per configuration for the primary view. The atlas-only ladder was repeated in reverse order. Individual runs vary substantially. The median of the eight per-view medians was 279.0 ms for the baseline and 297.3 ms for the 8192 HIGH candidate. The primary view reported 208 visible draws, 164,838 visible primitives, zero separately counted shadow draws and 129,626 shadow primitives. GLES3 reported the same 80,332,703 video bytes and 64,951,931 texture bytes across the primary atlas-only runs. Its directional allocation bypasses those counters. The GL level/FBO queries establish D16 storage and dimensions. Physical residency and GPU time are unknown. D24 qualification budgets assume a four-byte word per texel. [Matrix](v0164-task01c-evidence/matrix.csv) · [Native attachment observations](v0164-task01c-evidence/native-gl.txt)

## Verification and integration

| Check | Result |
| --- | --- |
| Pinned import, focused shadow policy and fit tests | **PASS**. Synthetic records exercise all four platform classes, same-profile fallback, limits, depth, budget, timing, AA and window coverage. Reinstating the old clamp failed mobile, Web and mobile-Web progression. |
| Normal renderer binding, resize and race exit | **PASS on llvmpipe**. A disposable positive policy fixture exercised 8192 → 4096 → 8192 while resizing and 4096 on the following unbound scene. Its 10 ms input was synthetic. The actual measured record correctly denied 8192 at 503.4 ms p95. |
| 01B fixed-caster pixels | **PASS on llvmpipe** at all three atlas sizes, 11/11 each. Both kerbs, drift paint, centre dash, asphalt and barrier still respond. |
| Protected assets and Python | **PASS** against both the exact 01B base and trusted main. Eight foundation and fourteen release-channel unit checks passed. |
| Full local Godot suite | **FAIL twice** at the loopback remote-car assertion, 1.13 m in 0.011 s and 0.48 m in 0.003 s. Standalone **PASS** on the candidate (0.44 m) and exact 01B (0.11 m). All 80 other specs and the three two-process network round commands passed across the full run and its continuation. The local suite failure remains unresolved. [Check output](v0164-task01c-evidence/checks.txt) |
| Physical Android/Xiaomi, hardware WebGL/Windows/Linux GPU, physical-device 8192/16384 performance | **NOT RUN**. This machine exposed llvmpipe. The 16384 comparison is a bounded allocation and image-quality measurement. |
| Web pause-to-menu failure | **NOT RUN locally in 01C**. The base PR's Web runtime check failed twice. The coordinator owns the investigation and integration. [01B checks](https://github.com/karllondor/Nitro-Wheelz-/pull/83/checks) |

Production files are `game/scripts/lighting/{render_quality,race_environment,shadow_capabilities}.gd`. The test changes are `game/tests/render_quality_test.gd`, `task01c_shadow_capture.gd` and `task01c_shadow_lifecycle.gd`, with Godot UIDs for the new scripts. This handoff and its sibling evidence directory contain the remaining files. [Exact commands](v0164-task01c-evidence/reproduction.md)

The coordinator can review 01C stacked on 01B and apply 01D's image-policy hook to the viewport section of `apply_global`. Preserve the shadow submission and diagnostics when connecting that module. Requalify larger tiers under the combined image workload. For target-device acceptance, capture the owner's phone and a hardware desktop at their normal resolutions, starting at 4096. Compare the same kerb and barrier in motion, observe the depth attachment, and promote only the profile/size pairs that stay within the device budget. [Wave 2 ownership and integration order](https://github.com/karllondor/Nitro-Wheelz-/blob/2fbab9489483c94c2b29f17cdd23edeea2aad6b3/docs/dev/dispatch/2026-12-01-rendering-wave-2.md)
