# Winter 3.0 final polish · Integration RC
MODEL GPT-6.2 Sol, Codex.
WORKFLOW_REF main@92e369e318fede5aaf5156c71b98988e1121fed6, Dev Log 2.2.
CONTENT_PLAN. Show the cleaner white snow, banks and winter trim in a few pairs of native Park and circuit frames. Re-render ee31b49 with A120 in a separate worktree and use the same seed, pose, light and camera on the final A120. Authoritative approval is the owner's two-device test in the brief. New captures are staged for the configured private 01_STORIES directory.

## Owner decision and source

OpenGL Compatibility, method A. A120 applies to fixed graphics presets and to AUTO above LOW. When the existing measured frame-time governor resolves AUTO to LOW, the material and clump scale follow A95. Both depths use the same atlas resolution and particle budgets. This uses the existing timing-based classification. A95 is an appearance choice and this comparison does not measure a speed advantage from reducing depth.

Owner QA prior to this polish reports Mali-G615 on POCO X6 Pro at 40–50 FPS, minimum 38, on OpenGL ULTRA A120, and about 25–35 FPS on Vulkan. PowerVR on POCO M7 Pro rendered deformation in OpenGL AUTO. HIGH/ULTRA opaque geometry stays with #141/#144. Vulkan did not show ruts after reinstall in the owner's tests and crashed once. The official renderer, engine, version and Android export presets are unchanged. The final polish has desktop and headless evidence. Android retest of this revision remains open.

B and C remain reproducible on [the archived research revision](https://github.com/karllondor/Nitro-Wheelz-/tree/ee31b497f5f375730e0dfcc6473cfe31cd38bdbd). Voxel and Vulkan remain in their original LABs. The output here uses no experimental geometry resources. The old standalone Winter APK CI job is manual during integration. Use the shared Integration RC for new physical acceptance. Archive APKs and videos describe their original runs. [Voxel #143](https://github.com/karllondor/Nitro-Wheelz-/pull/143) · [Renderer LAB #153](https://github.com/karllondor/Nitro-Wheelz-/pull/153)

## Visual changes

The fresh driving surface uses a continuous neutral albedo with scene lighting and current shadow response. The decorative environment retains its original materials. Kerbs and the top faces of concrete walls receive a snow-colored coat through existing meshes. Faint alternating kerb paint remains legible. Side graphics, mesh geometry and collisions stay as authored. The existing filtered wheel footprint adds a smooth coverage curve and stronger bank shading. The result is material relief on approved method A. Flake opacity rises 16% in the same instanced draw and the tier instance counts remain the same. Visual inspection used matched DAY frames in Park and Shin-Kawa plus DAWN, DAY, GOLDEN HOUR and NIGHT in Park.

## Preparation and short performance comparison

Before the change, a virgin venue retained an empty atlas until the first wheel contact. The first burst also built the local contact pool and cutout mesh on demand. In the polished path, the existing loading overlay covers material binding, starting-sector atlas creation and the draw of the real flake and contact materials. Sprites are cleared before control returns. Priming has zero recorded contacts and allocates zero canonical snow pages. A higher-capacity atlas can be retained through an AUTO downgrade for the race, while active residency obeys the lower tier. Legacy replay scene setup still uses the legacy path.

Cold native Park launch on the pinned Godot 4.7.2 GL Compatibility, Linux x86‑64, Mesa llvmpipe, 360×640. Startup trace measured 7.78 ms binding race materials, 1.85 ms creating weather/emitter nodes, 53.78 ms preparing the atlas and initial sector, 2.59 ms priming contact pools, and 1.88 s waiting for the first covered draw. First covered draw includes shader/driver work and frame submission. The trace cannot isolate GPU compile time. Full race ready took 2.40 s in that launch.

The paired harness used HIGH/A120, red Lada, identical fixed input and resolution. Each run records its first 24 render intervals, 5 physics ticks per frame. Two orders of the same pair help expose software clock variance.

| Metric | Before, two runs | After, two runs |
| --- | ---: | ---: |
| Scene start to control | 0.47–0.60 s | 1.89–2.36 s |
| First filmed tick that emits contact spray | 4.53–5.48 ms | 2.97–3.39 ms |
| First atlas upload and camera update | 31.41–45.07 ms | 0.39–0.43 ms |
| p95 of the first 24 rendered-loop intervals | 678–1,219 ms | 105–106 ms |

All four runs ended with identical canonical snow bytes. A percentile over 24 frames is sensitive to an early missed deadline. This deliberately measures startup spikes on software GL. It does not establish steady-state handset FPS. The HIGH prepared array is approximately 17.8 MiB, the same logical atlas capacity that baseline HIGH allocated on first contact. It stays resident for an idle first entry as well. The two physical phones have not run this final revision.

## Targeted checks

- **SUMMER PASS**. Same Park, 240 actual physics ticks in both revisions, identical pose/velocity digest c8a448dae38e2c75d86e8e1d6f633ad6d6ec5f02d94ded4665261ade4620cf69. No winter object, atlas or particle path entered.
- **WINTER PASS**. Existing season/regression, wheel contact, map, seam and spray tests. Fixed LOW is 120 mm. AUTO MEDIUM is 120 mm and the tested frame-time downgrade to LOW sets 95 mm. Physics and stored snow data are the same.
- **Replay PASS**. v3 legacy presentation, v4 wheel stream, seek and returning from a borrowed venue. Two real v4 files made by the archived build in B and C contain 451 contacts each. They open in final A and reproduce identical canonical state after back/forward seek.
- **LAN PASS**. Two real independent processes in both host roles plus both old/new host combinations. The actual reconnect and shared snow hash checks passed. Full integration regression, device PSS and hardware visuals remain open. A native run reported two resources still in use at shutdown, also noted on the original branch.
- Nine Python cases, protected-asset check, Godot import and a real native Park entry passed.

## Integration coordinator and #140

Await Race.prepare_winter_render() after the venue is bound, the spawn and cameras are placed, and WinterFX is initialized. Keep it under the existing P3 loading overlay before enabling driving, starting the recorder or emitting LAN scene ready. The preparer has no UI. It can be teased out of the current call site when P3 owns the shared lifecycle. Preload requires the render thread to draw one covered frame. Do not call it from headless inspection or during replay seek.

Expert Review for the existing branch overlap. The object-only merge test against #140 at 816af05ca19823a502e7f4aab2ea1d99df5c7b0b reports conflicts in race.gd and replay effects/recorder/stage/store/studio/take as well as shared summaries. They also reproduce at the before revision. Keep the #140 replay v3/v4 layout and seek/borrow behavior, then apply the small loading call-site join and rerun the targeted checks in the combined checkout. This branch is ready as an input to that shared RC, with physical retest and conflict resolution pending. [P3 / Replay Studio #140](https://github.com/karllondor/Nitro-Wheelz-/pull/140)

## Dev Log

CONTENT_STATUS READY_FOR_EDIT. Six original 720×1080 native PNGs were uploaded and verified by SHA‑256, size and destination before this handoff. SOURCE_QUALITY APPROVED via manual_complete for these static comparisons. The package is source stills and has no final episode export. BRAKI Physical retest of the final revision and final episode approval. [Drive originals](https://drive.google.com/drive/folders/1PyDZuny0Wm3kqo4u_HDfCxlXnMoE-8QV)

STORY, MANIFEST and SOURCE_QUALITY are in the [Dev Log package](https://github.com/karllondor/Nitro-Wheelz-/tree/agent/devlog-134-winter3/docs/content-events/2026-12-09/task-134/0258261d68691acaf8d8e197bb744f14d3221582/v001) on editorial PR [#154](https://github.com/karllondor/Nitro-Wheelz-/pull/154). The four time-of-day QA frames are separate from this three-pair editorial package.

The native v4 replay regenerated PNG bytes at 2.75 s after rewinding to 0.25 s, and its scope included v3 and borrowed-venue restoration. The process reported six leaked GL textures on shutdown with the same sizes already seen in the archived native replay. The Replay join should retain this evidence.
