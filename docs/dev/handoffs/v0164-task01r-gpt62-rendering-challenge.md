# Task 01R — independent GPT-6.2 rendering architecture challenge

**Model:** GPT-6.2, one agent; exact serving effort is not exposed in this session. Owner explicitly requested an independent parallel challenge against Claude Opus. Branch: `experiment/v0164-gpt62-rendering-challenge`. Exact common base `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a` (PR #83 / 01B, still v0.1.63). Reviewed PR #84 (Web QA), #85 (Sonnet 5.5 High), #86 (Astra), issue #48, AGENTS.md, project/coordination references and current open PRs/issues. No production change, no version bump, no release, no merge. No Opus 01R result was used.

## Evidence and scope

Inspected all eight actual owner Nitro stills and Drift It comparison still in [the pinned baseline bundle](https://github.com/karllondor/Nitro-Wheelz-/blob/f019c4b946312e0bccbe77f596c00ad1be8fff17/docs/dev/owner-qa/evidence/v0.1.63-2026-12-01/README.md). Fuji 8523 and Touge 8526 show stepped/blurred silhouettes on pink paint. 8524 shows chase kerb/paint discontinuity. Several stills show long tree/barrier shadows; 8530 reports 28 FPS / 29.6 ms / 413 draws, 8533 29 FPS / 28.6 ms / 407 draws, 8531 33 FPS / 25.2 ms / 419 draws. These are isolated old-frame diagnostic observations, not comparable benchmarks. Profile assignment remains unresolved. Drift It reference shows coherent readable projected silhouette and surface contrast, not proof of a specific renderer. Contact sheet image delivery failed; original recording inaccessible here, motion review NOT RUN. 01B's 11/11 receiver probes are prior-agent evidence, not re-executed.

## Independent finding: exploit the camera projection, not just bigger textures

The existing 01A handoff already identified anisotropic two-split allocation and high shadow sampling/caster cost; retain its 90-degree light roll, wall normals, mipmaps and flat-caster fixes. Retain 01B geometry/paint UV fixes. The new hypothesis is a camera-aware **single square directional map for orthographic TOP-DOWN** with the existing two-split fit retained for CHASE/CHASE CLOSE. A second control disables blending but keeps both cascades. Do not deploy either before actual matched captures.

Pinned engine source: [scene cull](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/servers/rendering/renderer_scene_cull.cpp#L2146), [atlas storage](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/storage/light_storage.cpp#L1697), [GLES3 shadow shader](https://github.com/godotengine/godot/blob/ed1daf0bf001b61586d9930840f2f1394092c079/drivers/gles3/shaders/scene.glsl#L2836). One sun + two cascades uses N×N/2 per cascade; one split uses N×N. The shader samples both PSSM2 cascades even with blend off; with blend on, near samples mix into far via smoothstep(0, split end, view depth). One split issues one sample_shadow call (PCF early exit means actual taps vary). Orthographic max shadow distance is ignored, so a single full-range map can waste resolution. This is why simply changing mode is insufficient.

Current top-down rig (race.gd): nominal back 31 m, up 76 m, look-ahead 5 m, focus depth 81.95 m; size 86.4/zoom landscape, 72/zoom portrait; zoom 1.15 to .72. Club/pro camera far = 320 m; other modes can have larger far. Model uses vertical aspect and 0.05 m near as explicit assumptions, no angular padding or texel snapping. Orthographic slice sphere radius r = sqrt(half-view-diagonal² + half-depth-span²); base's constant radius near fit is preserved when a single map is bounded to its first-split end. This is geometric light-space resolution, NOT screen edge width or GPU performance.

### Executed analytic proof, 20 configurations / 8 tests PASS

| Nominal viewport, zoom | 2-split fine/coarse cm | Full single map cm | Fitted single map cm | Far-map blend weight at car focus |
|---|---:|---:|---:|---:|
| 960×540, 1.15 | 7.19 / 14.38 | 8.66 | 7.19 | 24.9% |
| 960×540, .72 | 7.19 / 14.38 | 9.83 | 7.19 | 50.0% |
| 1080×2400, 1.15 | 4.81 / 9.63 | 7.99 | 4.81 | 41.5% |
| 1080×2400, .72 | 4.81 / 9.63 | 8.26 | 4.81 | 50.0% |

A full single map at 320 m improves coarse density but loses fine-axis detail, especially portrait; a long 4000 m far plane is a negative control, worse even on coarse axis. The fitted square retains fine density, doubles coarse density and removes the blend. It is **not** generally safe to shorten camera far: terrain, tall hills, scenery, depth precision, shadow fade, casters and motion can change. The experiment changes far only in a developer capture script; production camera and assets untouched. Reject if flat captures differ, valid shadows disappear, silhouettes/shimmer worsen, or far/zoom causes a discontinuity. A future backend patch decoupling orthographic shadow far from the camera would be an engine-maintenance decision, not part of this task.

[Model data](v0164-task01r-gpt62-evidence/projection.csv). [Executed test log](v0164-task01r-gpt62-evidence/projection-tests.txt). Run `python3 tools/task01r_gpt_projection_model.py --test`. These eight deterministic math tests are not Godot or hardware tests.

## Critical review of other candidates

**Astra #86:** actual software-GL FBO evidence is valuable, including 8K and 16K. Retain observed versus submitted versus requested distinction, size limits, recovery/lifecycle and 01B regression checks. Do not interpret the void setter as allocation verification. The 4096/8192/16384 nominal D16 allocations are 32/128/512 MiB; D24 may consume 64/256/1024 MiB (4-byte storage estimate), excluding everything else. The 8K measured 7.39→3.33 screen px car edge and 22.57→13.63 barrier edge in the controlled chase case; 16K atlas-only 2.02/7.50. The tuned 8K motion contour displacement (0.184 px) is slightly above 4096 (0.171); mass variation improves. Those are different metrics; do not call motion solved. The local 2 full-suite multiplayer failures remain an independent unresolved observation despite isolated and hosted PASS.

**Blocker:** the shipped higher-tier selector requires a manually produced device-local JSON and p95 <=33.3 ms. Fresh explicit HIGH/ULTRA silently stay at baseline unless the UI surfaces the fallback. Report keys validate viewport dimensions and legacy MSAA enum, not final image scale, buffer dimensions, driver-observed AA, camera/caster policy or content. After #85 integration, desktop ULTRA can change from native MSAA 4× to 2× MSAA + 2× linear supersampling. Old report may qualify a different workload or reject a valid one. On resize, the shadow and image callbacks can evaluate stale values in either order. Resolve image policy first, derive a workload signature, evaluate atlas once, then apply both and log. Do not reuse trial records without a schema revision and invalidation.

**Sonnet #85:** keep the viewport-local restore lifecycle and actual backend capability audit. Native explicit HIGH is a real improvement over a downscaled image. The unhooked PR's green CI does not establish production hookup. Desktop 2× linear supersampling means 4× pixels: 1920×1080 becomes 3840×2160, 8.29 MP. At requested MSAA2 there are nominal 16.59M sample slots versus 8.29M at native MSAA4, excluding resolve/depth/implementation differences. Its software median 641 ms vs HIGH 274 ms is costly; 30% reference-edge error reduction is real for that experiment, not hardware approval. Reject blanket 2× supersampling default until target tests; start native 2×/4× AA, then opt-in high-quality supersampling. Keep HUD at native. Preserve AUTO budgets and pass both requested AUTO and resolved tier, rather than losing the AUTO intent in a resolved_id-only hook. MSAA requested is not observed effective sample count. The module's diagnostics should distinguish both. Preserve sharpening rejection; don't add false FXAA/TAA/FSR controls to the pinned Compatibility renderer.

## Alternative qualification architecture

Separate three concepts: explicit quality intent, actual GPU capability/memory safety, and performance preference. AUTO targets an appropriate device budget (e.g. 60/30 FPS, proposed not approved). Explicit HIGH/ULTRA should report requested and active atlas/image scale and fallback reason, and allow a developer-only reversible trial with owner confirmation. 30 FPS p95 is a candidate performance target, not a hardware support test and not a hard veto on all explicit owner trials. No unverified forced 16K on a phone/browser. Keep 16K opt-in and desktop-first until hardware evidence supports otherwise.

In a future developer trial controller: start from last-known-good 4K; preflight texture/viewport limits where observable, explicit maximum byte allowance, current output dimensions and backend; persist a pending-atlas marker BEFORE submission in a separate safe boot profile; on next startup if pending remains, use 4K and present recovery. Run a short fixed and real-driving probe with warmup and p95, verify visible shadow reception; timed-out or failed trial must revert; let the owner accept or reject cost. A watchdog in the same process cannot recover a GPU/OS kill, so next-launch marker is mandatory and not a substitute for direct FBO/driver observations. With Compatibility's public API unavailable, distinguish TEST REQUESTED from OBSERVED ALLOCATION; native instrumentation or graphics debugger is still required for true allocation qualification. Web context loss requires a separate tested recovery path, not an unsupported promise. Don't write a synthetic passing device record. No trial controller is implemented here.

## Proposed profile architecture, not shipped settings

| Intent | Android / Web | Desktop | Shadow strategy |
|---|---|---|---|
| LOW | existing pixel budget, AA off | existing budget, AA off | 2048, conservative PCF5, keep required receiver fixes |
| MEDIUM | existing budget, AA off | native, AA off | 4096, PCF5 |
| HIGH | native if safe, MSAA2 request; explicit fallback if allocation constraint | native MSAA2 or validated 4 | 4096 initially; top-down single-square only if lab passes, 8192 on qualified hardware; chase two cascades |
| ULTRA | native MSAA4 request where supported; 8192 only after real trial | native MSAA4, optional separately controlled supersampling and 8192/16384 trial | same validated camera policy, explicit real atlas selection, never platform-only cap |
| AUTO | device-specific conservative budget with hysteresis | performance-oriented budget | remain at <=4096 until actual device qualification |

Do not bundle supersampling and larger shadows in the same experiment: test one variable first. The existing 01A report identified player car as ~75% of caster triangles in its Touge start census and suggests simplified shadow-only body proxies. This is a promising subsequent 01E experiment, not a new discovery or an implemented change here. Use silhouette-preserving simplified geometry, preserve wheels/contact, no generic blob. Terrain forest tile/shadow LOD culling and measurable draw submissions are next after combined profiling, not blanket tree shadow removal. Separate fixed art direction from GPU cost.

Keep GL Compatibility for current release and Web. Later compare identical game scene on native Mobile (Vulkan) for Android, Forward+ on capable desktop, Compatibility fallback. Godot's [renderer feature table](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) explains platform tradeoffs; current release renderer must remain pinned. No promise of better FPS from migration without hardware data.

## Isolated real-scene experiment

`game/tests/task01r_gpt_shadow_lab.gd` extends the existing 01B capture harness. At identical HIGH/4096 profile, car, tree casters, DAY/GOLDEN, camera and lighting, compare blended PSSM2 4K, unblended PSSM2 4K, full-range single 4K, first-split-fitted single 4K, and optional 8192 PSSM2 reference. First two modes don't alter camera clipping. The latter square-fit is intentionally a risky lab hypothesis. Stationary, 12 cm translated car/camera, and widest zoom are separate matched poses. Run short per-case timing at stationary plus repeated baseline; record atlas submitted (not observed), far, mode, split, scale, MSAA, counters. Two 4K cascades still make two shadow samples even without blending; single map may reduce samples and caster duplication, not automatically halve total frame time. `tools/task01r_gpt_compare.py` rejects mismatched no-shadow controls, records missing shadow mass and car mask error against an 8K reference (not ground truth). Review raw screenshots and receiver captures; a lower metric alone never passes. Capture coverage is bounded and not continuous motion proof.

Reproduction, from repo root using pinned Godot and a fresh isolated data directory:
```bash
export XDG_DATA_HOME="$(mktemp -d)"
export OUT_DIR="$(mktemp -d)"
export TRACK=touge KERB_ARC_M=942.657098650887
export PROFILE=HIGH CAMS=top PRESETS="DAY,GOLDEN HOUR" TREES=1 QUICK=1 LABEL=lab ATLAS=4096 A16=1 BLEND=1 BENCH_FRAMES=12
# Optional 8K reference ONLY in a known suitable test environment:
export TASK01R_INCLUDE_8K=1
godot --headless --path game --editor --import
xvfb-run -a -s "-screen 0 960x540x24" godot --path game --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 --script res://tests/task01r_gpt_shadow_lab.gd
python3 tools/task01r_gpt_compare.py "$OUT_DIR"
```
Fuji uses TRACK=res://tracks/fuji_speedway_short.json KERB_ARC_M=822.019679314659, 540x960. Analyzer expects the optional 8K control, no 16K trial. The isolated workflow runs the lab on software GL, archives original captures and manifest in GitHub Actions; no shipping artifacts or device claims. An actual higher-tier allocation observation needs the separate 01C GL observer.

## Verification / status at delivery

- Analytic standard-library Python model: **PASS 8/8** in this Linux container; 20 computed configurations. These are mathematical approximations, not measured game rendering.
- Godot 4.7.2 local runtime / actual captured A/B / hardware GPU timings: **NOT RUN**; container has no Godot binary and cannot resolve GitHub for a checkout/download. Lab code has been authored and statically reviewed against exact 01B harness, but has not been parsed or executed locally.
- GitHub scoped lab and existing PR CI: status pending at submission; read exact commit's Actions. Do not infer PASS.
- Physical Android, hardware Windows/Linux and WebGL: **NOT RUN**.
- No original owner motion video review. No new rendered game screenshots claimed. No approved assets, production code, UI, physics, shared CI tests or release files modified. No merge. Only isolated lab/test, model, scoped workflow and this handoff/evidence.
- Recommendation: review the lab's real output with Opus independently; keep #83–86 and Web QA ready for integration. Only pursue the single-square mode if the clip/coverage/motion tests justify it; otherwise retain 01C and try no-blend or caster proxies. Require actual combined workload qualification before any shipping 8K/16K choice. No automatic promotion.
