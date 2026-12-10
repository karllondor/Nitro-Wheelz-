# Black Box 1.1 final qualification

**HOLD for production.** Diagnostic runtime `bc765783617269720e9079503b8752fb541aaa20`, on `agent/astra/issue-130-black-box` (PR #131, QA69 base `634836da509bf833c24d3d9f1f8c7696a07d659c`). Starting runtime `6be9bf6f5671f95fe71744802922f726fd52e011` and evidence `33d361ae7372530d0f40a1c204daac489930b63f`. GPT-6.2-sol, Godot 4.7.2 `ed1daf0bf`.

WORKFLOW_REF `main@92e369e318fede5aaf5156c71b98988e1121fed6` (2.2). CONTENT_PLAN uses the preserved raw results from the starting runtime and one short reproducible Linux preflight. The comparison and activation contract are the before/after evidence. The existing Drive location was read from the canonical configuration. It needs no new upload. CONTENT_STATUS **NO_MEDIA_NEEDED**. This qualification changes recorder startup policy and adds no material for editing. The existing Dev Log retains its synthetic sources.

## What explains the prior failures

| Observation | What the measurement establishes |
| --- | --- |
| Android API 35 hour follow-up. Arithmetic mean FPS loss +2.19%, first p95 +6.54%. | The individual FPS losses were +0.11% and +4.28%. The two OFF legs alone measured 6.764 and 7.387 FPS (9.2% spread) and 364.596 and 492.161 ms p95 (35.0%). All four legs finished in 330–348 seconds with matching race render states. The fixture uses absolute race deadlines and one whole-scenario frame distribution. With a 120-second schedule, terrain generation can exhaust the time assigned to driving. The resulting frame mix influences the percentile. These captures lack per-frame phase and runner load, so they cannot apportion the remaining changes between the recorder, scheduler, renderer and runner. |
| Linux llvmpipe growth +1,393,144 B in one pair. | The ON warm reference was 942,572 B below OFF and its final sample median was 450,572 B above OFF. Their difference is the gate result. It measures global Godot heap growth from the warm reference. It does not resolve allocation ownership. The other rendered pair was +731,836 B. The revised headless 30-cycle control was +79,200 B. On the earlier `8126f9b` runtime the rendered OFF/OFF control already showed 7.82% p95 spread and +2,098,498 B differential growth with both recorders inactive. |
| Prior slow-frame and generator probes. | In the instrumented pre-horizon comparison, 203 of the 266 slowest ON frames ended in terrain generation, and the measured recorder contribution among those frames reached 1.42 ms. The largest uninterrupted horizon operation was reduced from 245.50 to 26.04 ms at `6be9bf6`. The sixteen mesh digests matched. These prior probes support retaining the terrain fix. They give no basis for another change to the active logger, writer or sampler. |

[Archived raw timings, growth samples and provenance](issue-130-stabilization-measurements.json) · [Prior phase instrumentation](issue-130-black-box-1.1.md) · [API 35 run 48155961683](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48155961683)

## Diagnostic activation contract

In QA and LAB, open **Developer Mode → Diagnostics → Black Box recording**, choose **ON** and relaunch. A fresh profile starts OFF. Selecting OFF and relaunching stops recording before the game loads a scene. Existing reports survive both transitions. Stable exports reject opt-in even when the preference is present.

OFF leaves the autoload available for callers that query capability. It performs a startup policy check and disables processing. It constructs no journal or report store and subscribes no logger, timer or scene listener. The test drove scene and camera changes, waited through the normal sampling interval and verified no sequence increments or new bytes. In an existing profile it compared all previous recorder files byte for byte after the OFF relaunch. This verifies zero ongoing recorder callbacks, worker activity and writes. The startup autoload and preference lookup still exist.

ON retains the existing collection, archive and Recovery behavior. The isolated Android fixture now uses the actual adapter in both modes. The crossover aggregator keeps the existing +2% FPS-loss, +5% p95 and 1 MiB growth limits. It also requires both pairs to meet the limits individually. A synthetic +6% p95 pair produced a failed verdict with a +3% mean.

## Short rendered preflight on the diagnostic runtime

Mesa llvmpipe under Xorg, fixed MEDIUM, 540 × 960, uncapped, seed 130 and isolated profiles. Four serial legs exercised 12 race/Builder/garage cycles and 48 camera switches each. All race render states matched.

| Comparison | Median FPS loss | p95 frame-time change | Differential Godot heap growth |
| --- | ---: | ---: | ---: |
| ON relative to its paired OFF | +1.62% | **+7.87%** | +39,480 B |
| Second control OFF relative to first control OFF | −3.41% | −0.39% | −2,928 B |

The paired OFF baseline p95 was 1,038.27 ms. Both later OFF controls were higher at 1,095.78 ms (+5.54%) and 1,091.48 ms (+5.12%) with zero history bytes in all three OFF runs. This shows baseline drift across the sequence even though the adjacent controls agree on p95. The predeclared ON/OFF pair remains a failure. ON retained 131.77 seconds in 166,375 B through the 131.70-second run. [Raw results and file hashes](issue-130-final-qualification-measurements.json)

## Verification and handoff

- The Godot runtime contract passed. It exercised the actual Developer Mode selector across launches, journal retry and rollback, a real SIGKILL with a torn final record, verified ZIP CRC, privacy markers and unchanged player files. Replay Studio independently passed playback hold, allowlisted reports, camera, reversible graphics and fresh instances on reload in both hosts. All four pinned Linux export template cases passed.
- **#135** source `bcb27f54d486980a5b8287143cbb0e47cb98d9b3` composed cleanly with the runtime in an isolated tree `3ec207aa884542d94f570040dc23ba12c0a18f1b`. Its own integration test passed in both modes. OFF kept audio and disabled incident controls. ON tested the full diagnostic route. STOCK starts each race and all five voices remain in the existing audition. On #135 use a fresh profile for OFF and `-- --black-box-on` on desktop for the ON fixture. The existing audition APK `e0d4c98b553231f7579bbbba5585f9dce6676b55` predates this recording policy.
- **#144** source `c53f11b44548eb09e713eeefb78f259746ca8a58` composed cleanly in isolated tree `49f538445c2de866d4ca66b9e2ce55701b36acc0`. A headless probe verified the actual Terrain Builder button was absent with recording OFF and opened an incident review with recording ON. The pixel-based road visibility test takes a render display and is outside this compatibility probe.
- The exact three inputs composed cleanly for the integrator in tree `dcd4f66feeb06ae542fdf523fe1f51f154a4ca49`. The Quick Panel suite and the Terrain Builder probe both passed there in separate OFF and ON profiles. The tree identifies a dry run. The signed LAB contains the #131 runtime alone.
- **Android LAB** `Nitro-Black-Box-LAB-bc7657836172.apk`, app `com.karllondor.nitrowheelz.lab.blackbox`, versionCode 69, `arm64-v8a` and `x86_64`. The signature, package, build stamp and ZIP integrity were verified. SHA-256 `d2b5e796c8f224882cf4cb0c1e93326787dbed69dda63d5ffad46d099376458a`. Rebuild from the runtime SHA with `python3 tools/build_black_box_lab.py --out /tmp/nitro-bb-final`. [Device acceptance checklist](../BLACK_BOX.md#phone-acceptance)

The archived hour remains the endurance evidence for the preceding runtime. This change has no recorder hot-path performance fix, and the short ON result still exceeds p95. Another hour would repeat the same unresolved comparison. Re-open production qualification with matched OFF/OFF controls and a reproducible workload on the physical owner handset. Keep the existing thresholds and separately collect scene-phase timings and comparable allocation checkpoints to resolve the main source of variance.
