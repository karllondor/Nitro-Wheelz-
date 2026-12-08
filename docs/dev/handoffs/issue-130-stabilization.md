# P0 stabilization · Black Box and five-engine audition

HOLD for rendered Linux heap, Android emulator timing, and physical Android acceptance. Model GPT-6.2-sol, Godot 4.7.2. Started at Black Box `8126f9bab132e4db8a70d581fb09dfa0c8b2f6c8`, QA69 `634836da509bf833c24d3d9f1f8c7696a07d659c`. The existing Developer Quick Panel branch is the audition integration candidate.

WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1. CONTENT_PLAN preserves the previous synthetic incident and three-voice source links. Capture a synthetic same-input driving comparison for the five voices if the integrated build can generate it, with source SHA and matching controls. Performance investigation uses the existing synthetic phase traces and preserves new raw results. The private Drive route must be verified for any new original sent to the editor.

The Linux qualification holds the existing rendered scenario, MEDIUM profile, seed, cycle count and timing/memory limits. Use matched recorder ON/OFF and OFF/OFF controls to isolate terrain timing from recorder cost. Keep physical Android and owner listening as separate gates.

## Controlled attribution

Both negative controls ran the exact `8126f9b` game with Black Box OFF on the ordinary SceneTree. They used the same disposable profile setup, fixed MEDIUM, 540 × 960, three pinned CPUs, llvmpipe without disk shader cache, seed 130, 30 completed cycles and the same camera and graphics states. Each exited with an empty recorder history and zero script errors.

| OFF control | Median FPS | Whole-run p95 | Driving p95 | Post-warmup Godot heap growth |
| --- | ---: | ---: | ---: | ---: |
| First, 605.811 s | 14.03 | 287.09 ms | 91.51 ms | 3,508,175 B |
| Second, 605.945 s | 14.22 | 266.26 ms | 90.56 ms | 1,409,677 B |

Treating the slower OFF control as the comparison side reproduces a +7.82% p95 increase and +2,098,498 B of differential heap with the recorder absent from both. The driving-only p95s are about 1.05% apart. Of the 253 and 261 slowest frames, 190 and 198 respectively ended during initial or seeded terrain generation. One frame in each tail ended during driving. Teardown node and resource growth was zero in both. The measured effect includes ordinary terrain and scene-transition work and process-to-process variation in Godot heap growth. The control does not assign those heap bytes to a specific engine allocator. It establishes that the full-scenario result includes variation larger than both acceptance budgets even with zero diagnostics. The existing budgets and full scenario remain the qualification.

A direct allocation control populated 256 real recorder event rows, flushed durable writes, then measured only the memory reclaimed by releasing the live-view cache. Three fresh processes each retained 479,656 B with full Dictionaries and 132,520 B with the compact binary Variant representation. The difference is 347,136 B (72.37%). The same nested fields, row order, filters, latest 256 events and on-disk journal data remain available. The three synthetic burst admission times were 1,305–2,729 µs before and 2,507–9,230 µs after. Live Event Log decodes on demand. Cache memory and admission cost were measured separately from graphics qualification.

## Functional validation

At `da670ba4401c58765cf4692ba8b2637d8bcbe3c0` the local Linux contract passed recent-history wrap and typed round-trip, runtime ZIP privacy, payload hash and CRC, forced termination with truncated history, file-size-limited rollback and byte preservation of synthetic player saves. The Replay recording fixture and both hosts passed reports, clock hold, camera, LOW mode, reload, private replay canary and return to playback. A native API 35 run confirmed real Android touch, export byte identity, Files share chooser, restart with a changed process and session, and recovered an unmarked session after SIGKILL. Its 136.94 s endurance completed two real Builder/race/garage cycles with an app background/foreground round trip, and kept 137.51 s in 117,148 bytes. [Native preflight](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48147175523)

The five-voice #135 runtime and the current #140 at `816af05ca19823a502e7f4aab2ea1d99df5c7b0b` passed the Replay recording, diagnostic recovery and combined NWR v1–v4 suites in a disposable tree. The branch overlap in Studio's reserved corner was resolved for this check by keeping the complete #140 release handler, including export priority and CAR SWAP. The three shared status documents also overlap. The stable Linux release template subsequently created zero Black Box sessions. The QA template created one. [Panel handoff](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/developer-quick-panel/docs/dev/handoffs/issue-133-stabilization-audition.md)

## Terrain bottleneck and candidate correction

An instrumented ordinary-game SceneTree with recording disabled isolated the slow terrain `_build_begin` call at 190–226 ms. The existing scheduler checks its 35 ms budget only between complete Callables, so that call fully occupied a frame. A narrower instrumentation run put most of that time inside the far terrain ring. The retained ring mesh contributes about 1.40 MB of Godot memory per generated world in that probe. The mesh uses the existing renderer and terrain data.

Commit `6be9bf6f5671f95fe71744802922f726fd52e011` moves ring generation into four-row bands and replaces the coordinate Dictionary and temporary quad/triangle arrays with one dense height buffer and direct vertex emission. It keeps the previous vertex order, normals, colors, mesh count, terrain seed, render profile and asynchronous loader budget. The terrain world test probe calculated SHA-256 for the complete surface arrays for all eight terrain archetypes at seeds 1 and 130. All 16 before/after hashes and triangle counts match. The checksum of the paired manifest is `62322bb77dd7ff1313b70479a737f2aaa10ac534ab7b23336b0be4ce219cc6dd`. A separate allocation probe measured eight archetypes at both seeds with the recorder disabled. Just before mesh commit, the median Godot heap increase for the ring was 12,237,316 B before and 11,407,720 B after, a reduction of 829,596 B across the build operation. These are transient working allocations. The ring had the same final surface data. The terrain root edit is outside the files changed by the current rendering hotfix PR #144.

Two before/after pairs of the targeted headless probe measured 194.96 ms median for the original single operation versus 151.34 ms combined median work after the change. The longest observed uninterrupted work declined from 245.50 to 26.04 ms. Each order used the same synthetic scenario and one pinned CPU. These figures measure the ring itself, independently of the full rendered application. Both this method probe and the earlier OFF/OFF controls are separate from qualification. The original 30-cycle desktop workload and the 60-minute Android recording both ran on the revised runtime. The measured qualification follows. [Android qualification of the combined fix](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48155961683)

The complete cache-only Linux crossover remained over budget. OFF/ON measured +2.99% median-FPS loss, +20.09% p95 and −577,398 B differential heap. ON/OFF measured +6.79%, +34.84% and +2,173,792 B. The balanced changes were +4.89% and +27.46%. Both orders had the same effective graphics and no node/resource growth. This run predates the terrain correction.

In a separate old-build rendered phase pair, all 24 initial/seeded Builder generations in each leg contained one oversized `_build_begin` callback. Its maximum was 247.46 ms OFF and 206.01 ms ON. A two-draw garage checkpoint reduced the sampled heap by a median 2,016 B in each leg, which is far below the unexplained process-to-process spread. The revised ON/OFF checks retained the original garage checkpoint.

The first revised rendered pair finished at 194.46 ms p95 OFF and 193.98 ms ON. Its timing changes were −1.10% median-FPS loss and −0.25% p95, within both limits. Its differential heap gate still failed at +1,393,144 B. At the prescribed post-warmup checkpoint, ON started 942,572 B below OFF. By the final checkpoint ON stood 450,572 B above OFF. Their combination produces this gate failure. The largest late step also exists in the OFF trace, which grew by 657,740 B between cycles 10 and 11. These observations account for the measured threshold crossing. The source of each native allocator step remains open.

The second revised rendered pair passed both timing limits and the heap guard (+731,836 B differential). Both revised ON legs independently measured p95 near 194 ms. In a separate 30-cycle headless control on the same revised game, ON recorded for 131.49 s and retained 131.50 s of history. Excess growth was +79,200 B with zero excess nodes or resources. The shorter no-render control helps distinguish the recorder and scene churn from the rendered Linux measurements. The 600-second rendered pairs remain the qualification.

## Final qualification

| Frozen source and scenario | Median FPS loss | p95 frame time | Verdict |
| --- | ---: | ---: | --- |
| Linux llvmpipe, compact cache before terrain correction | +4.89% | +27.46% | FAIL |
| Linux llvmpipe, full scenario with terrain correction | −2.53% | −5.96% | Both timing pairs passed. Differential heap growth failed |
| Android API 35, post-hour before terrain correction | +1.19% | +39.63% | FAIL |
| Android API 35, post-hour with terrain correction | +2.19% | −12.05% | FAIL |

The table averages the two signed changes in OFF/ON and ON/OFF order. Whole-scenario limits are 2% FPS loss, 5% p95 increase and 1 MiB differential heap. Regression guards also cover nodes, resources, render state and completed scene transitions. An incomplete leg has no frame-time verdict.

- Linux llvmpipe, compact cache before terrain correction. OFF/ON +2.99% FPS loss, +20.09% p95 and -577,398 B differential heap. ON/OFF +6.79% FPS loss, +34.84% p95 and +2,173,792 B differential heap.
- Linux llvmpipe, full scenario with terrain correction. OFF/ON −1.10% FPS loss, −0.25% p95 and +1,393,144 B differential heap. ON/OFF −3.96% FPS loss, −11.67% p95 and +731,836 B differential heap.
- Android API 35, post-hour before terrain correction. OFF/ON +1.68% FPS loss, +81.67% p95 and +56,880 B differential heap. ON/OFF +0.70% FPS loss, −2.42% p95 and +52,080 B differential heap.
- The one-hour ON recording in Android API 35, post-hour before terrain correction ran 3,639.15 s and retained 3,639.48 s in 3,376,495 B. Device phases and complete route counts are in the attachment. [Verified synthetic artifact](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48147159211)
- Android API 35, post-hour with terrain correction. OFF/ON +0.11% FPS loss, +6.54% p95 and +53,776 B differential heap. ON/OFF +4.28% FPS loss, −30.63% p95 and +54,920 B differential heap.
- The one-hour ON recording in Android API 35, post-hour with terrain correction ran 3,632.60 s and retained 3,632.89 s in 3,427,673 B. Device phases and complete route counts are in the attachment. [Verified synthetic artifact](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48155961683)

The physical handset checks and Owner PASS remain open. The revised five-engine candidate is the signed LAB in [the audition handoff](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/developer-quick-panel/docs/dev/handoffs/issue-133-stabilization-audition.md) on #135. [Raw synthetic results and SHA-256 digests](issue-130-stabilization-measurements.json) · [Five-voice draft](https://github.com/karllondor/Nitro-Wheelz-/pull/135)
