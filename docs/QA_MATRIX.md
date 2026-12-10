## Five-voice Developer Quick Panel (#133)

| Check | Evidence |
| --- | --- |
| Live drive and audio | PASS. Natural KAIJU race drove through all five live selections, retaining one car, race and mixer. New races started in STOCK. Focused comparison and 120-switch panel tests passed on Linux. |
| Android artifact | Signed side-by-side normal-launcher APK built and verified. Physical listening and Owner PASS outstanding. |
| Black Box | Uses #131 and its independent performance gate. |

[Exact inputs and handoff](dev/handoffs/issue-133-stabilization-audition.md)

## Developer Quick Panel · #133

Owner review #133 passed three-contact driving on a circuit and in Drift Park, physical-control priority, recorded/live audio, privacy, pause/resume and memory. A separate Replay 2.1 rehearsal passed single CAR SWAP ownership. [Handoff](dev/handoffs/issue-133-2026-12-07-codex.md)

Godot 4.7.2 desktop checks passed for live switching, sample-clock ramps, repeatable trace and startup PCM, pause/resume, memory, multi-touch ownership, gameplay state, graphics routing and Black Box integration. Portrait evidence was captured at 1080 × 1920 under X11. Physical Android audio, input and background lifecycle await a handset run. [Evidence and reproduction](dev/handoffs/issue-133-2026-12-07-codex.md)
## Unreleased LAB · Nitro Black Box 1.1 (#130)

The previous 1.0 baselines follow this table. The 1.1 qualification keeps the production graphics settings and active recorder. Timing and functional verdicts are recorded separately. [Detailed handoff](dev/handoffs/issue-130-black-box-1.1.md)

| Check | 1.1 evidence |
| --- | --- |
| Storage, privacy and recovery | Dedicated Linux suite passed FIFO barrier/retry, file-size limit, real process kill, truncated last row, partial ZIP handling, CRC/digests, privacy markers and byte-identical player saves. Release template checks produced one QA session and zero stable sessions. |
| Replay Studio | Routed paused action and lower-left hold/F8 during playback produced local ZIPs. Clock/resume, recorded and displayed cars, resolved camera, time, effects, actual viewport, reversible LOW, manual camera reset and fresh Studio instances passed. Both library and results hosts retained their return path. Wire versions 1 and 2 were read from their actual files. |
| Dependent features | The #135 Quick Panel test passed against its actual code. The #140 Studio compatibility test included a real Car Swap and the existing paused action. Sources and SHAs are in the handoff. |
| Native Android export and restart | PASS on API 35 with a real Android tap on the visible EXPORT ZIP game button. DocumentsUI saved the 3,510-byte public copy and Files opened its share chooser. Confirmed Recovery relaunched a different PID/session with its pre-restart ZIP intact. One earlier CI attempt timed out before detecting Files. [Real-touch results](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47974546138) · [Earlier timeout](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47972602792) |
| Corrected Android four-leg comparison, short preflight | **PASS**. Each of the four legs completed 12 fully generated Builder/race/garage cycles and 48 camera changes. OFF/ON measured −1.31% FPS loss and +0.02% p95. ON/OFF measured −0.01% and +0.27%. Balanced −0.66% and +0.14%. All observed graphics states matched, growth was within bounds, and every retained game log was clear of script errors. [Verified API 35 run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47958444699) |
| Android API 35, corrected post-hour comparison | The corrected Android run lasted 3,639.35 seconds and retained 3,639.65 seconds in 3,381,144 bytes. It completed 30 race/Builder/garage sequences, 120 camera switches, HOME and foreground. OFF/ON measured +0.59% / +4.60%. ON/OFF measured +1.58% / −3.57%. The balanced result was **+1.08% / +0.52%**. Both orders met the limits. [Corrected post-hour API 35 run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47958500632) |
| Earlier Android four-leg timing observation | Both pairs met the timing limits after a short preflight. Later testing found the driver could skip Builder readiness, so full scenario acceptance uses the corrected driver. Median-FPS loss / p95 change measured −0.91% / −0.22% and −1.49% / −21.28%. At all 48 race exits AUTO resolved to the same profile, viewport, scale, MSAA and atlas. The synthetic AVD rendered 278–288 frames per leg. [API 35 replication](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47946559194) |
| Linux script-runner performance | PASS in both orders, production recorder, Mesa llvmpipe and fixed MEDIUM. OFF/ON measured −0.36% median-FPS loss and −0.24% p95 change. ON/OFF measured −0.52% and +0.85%. Order-balanced changes were −0.44% and +0.30%. Differential nodes and resources were zero, heap +932,068 and +942,520 bytes (limit 1 MiB). |
| Real-time headless hour | PASS on the production revision. 3,601.28 s, 212,751 frames, 30 race/Builder/garage cycles and 120 camera changes. The 3,529,942-byte session retained 3,601.29 s of history. |
| Linux ordinary game SceneTree, corrected Builder | **FAIL/HOLD**. Same actual MEDIUM settings at every race exit. OFF/ON measured −1.85% FPS loss and +0.47% p95. ON/OFF measured +10.08% and +60.91%. The signed means are +4.12% and +30.69%. Pair 2 exceeded the 1 MiB differential heap budget. |
| Linux ordinary game SceneTree, independent repeat | **FAIL/HOLD**. OFF/ON +2.30% / +34.53%. ON/OFF −0.11% / −2.03%. Balanced +1.10% / +16.25% (median-FPS loss / p95 change). Pair 1 also measured +1,594,776 bytes of differential heap growth. |
| Linux slow-frame investigation | A separate instrumented pair reproduced +35.97% whole-scenario p95. Among the 266 slowest ON frames, 203 ended in terrain generation and one during driving. Driving p95 went from 83.82 ms OFF to 86.14 ms ON. The largest measured recorder contribution among the 266 frames was 1.42 ms. |
| Full local regression | PASS on the production revision. Godot 4.7.2 completed all 113 named checks plus the two-peer LAN scenarios. The earlier image-quality failure and exit warnings are recorded in the handoff. |
| Unmarked session after Android process kill | PASS on API 35. A separate app process recovered the last session after a package-scoped SIGKILL, then verified its interrupted-session ZIP. The same run also verified the manual public copy and native process restart. [Android regression](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47941409637) |
| Physical Android | NOT RUN. Side-by-side LAB and handset acceptance steps are in the handoff. |

## Black Box 1.1 stabilization · Issue #130

| Check | Evidence |
| --- | --- |
| Horizon generation | Eight terrain archetypes × two seeds preserved the full mesh surface bytes. Longest uninterrupted horizon operation 245.50 → 26.04 ms, working heap before mesh commit −829,596 B. |
| Recorder | Latest 256 events retained in full. Resident live log reduced by 347,136 B. Privacy canaries, ZIP CRC and digests, actual process kill and rollback passed. |
| Replay and Recovery | Revised Linux runtime passed playback hold, report privacy, camera reset, reversible LOW, scene reload and host return. API 35 passed native touch-to-export, Files chooser, process restart and recovery after SIGKILL. |
| Linux llvmpipe, full scenario with terrain correction | Both timing pairs passed. One pair exceeded the 1 MiB heap budget. −2.53% median-FPS loss and −5.96% p95 time. |
| Android API 35, post-hour with terrain correction | FAIL. +2.19% median-FPS loss and −12.05% p95 time. The first pair also exceeded p95 at +6.54%. Every heap guard passed. |
| Physical Android | NOT RUN. Side-by-side five-voice APK and phone checklist in #135. |

[Stabilization handoff and raw evidence](dev/handoffs/issue-130-stabilization.md)

## Final qualification · Nitro Black Box 1.1 (#130)

| Check | Evidence |
| --- | --- |
| Runtime startup policy | PASS. Developer Mode persists both choices. OFF relaunch had no logger, worker, stores, timers, scene listeners or file changes. The release-template matrix verified default QA OFF, opted-in QA ON, and stable OFF with either preference. |
| Linux llvmpipe, ordinary scene entry | **FAIL** on p95. Short OFF/ON preflight measured +1.62% FPS loss, +7.87% p95 and +39,480 B differential heap. Both legs completed 12 cycles and 48 camera changes with matching race render states. |
| Linux llvmpipe, OFF/OFF control | −3.41% FPS loss, −0.39% p95 and −2,928 B differential heap. The two control p95 values were +5.54% and +5.12% against the earlier OFF baseline despite zero recorder activity. |
| Runtime regressions | PASS for local ZIP integrity, privacy, torn-record recovery after SIGKILL, rollback and Replay Studio. Isolated source combinations passed Quick Panel with recording OFF and ON (#135) and the Builder report route in both modes (#144). |
| Android | Earlier API 35 performance failures remain open. Final-revision native smoke runs in PR CI. Physical Android acceptance is pending. |

[Exact runtime, OFF/OFF control, preservation of existing evidence and handoff](dev/handoffs/issue-130-final-qualification.md)

## Unreleased LAB · Nitro Black Box 1.0 (#130)

Acceptance covers the pause and Builder entries, verified private and exported ZIPs, previous sessions after interruption, quotas and interrupted writes, privacy controls, reversible recovery, real-time endurance and recorder ON/OFF comparisons. Results are listed separately for headless Godot, Mesa software rendering, Android emulation and the physical owner handset. [Measured results, failures, build identity and owner checklist](dev/handoffs/issue-130-2026-12-07-codex.md)

| Black Box gate | Observed result |
| --- | --- |
| Persistent recording, report ZIPs, privacy, Recovery and save preservation | PASS in Godot 4.7.2 using synthetic player data. Includes OS process kill, corrupt/truncated storage, short write and release-channel negative controls. |
| Full project regression | PASS on the clean Linux rerun, 112 entries plus two-peer LAN probes. One earlier audio refill failure and its three isolated passes are recorded in the handoff. |
| Native Android document export | PASS in API 35 DocumentsUI. Public Downloads bytes matched the verified private report. Android Files selected the saved ZIP and opened the system Sharesheet. The normal owner APK also recorded a fresh session through background and foreground. |
| Android API 35 endurance | PASS. 60 min 11 s, 30 races/Builder visits/garage returns each, 120 camera changes, a background/foreground cycle and 3,160,087 journal bytes retaining the full hour. [Extended run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47824912573) |
| Android paired performance | Median FPS loss 1.73% (within 2%). FAIL for p95 frame time, +8.43% (limit 5%). Post-warmup excess was zero nodes/resources and +211,304 heap bytes. |
| Headless paired hour | PASS for scene changes, retention (3,441,397 bytes), and the teardown guards. FAIL for the p95 budget (+6.42%), with median FPS essentially unchanged. |
| Rendered desktop performance | FAIL for the suggested 2% median FPS and 5% p95 limits on Mesa llvmpipe. The paired 10-minute MEDIUM sessions measured 7.17% FPS loss and 18.13% longer p95. Teardown guards passed for this pair. |
| Physical Android and owner-reported graphics symptoms | NOT RUN. The handoff contains the installable LAB identity and a four-step phone check. |

## v0.1.69 · event result persistence (issue #128)

Acceptance covers standard / Practice / Club / Pro, open and closed tracks, exact saved metadata, distinct mode comparisons, generated-layout visibility, cold-process readback, failed writes and unchanged results after replay/navigation actions. [Actual results and release evidence](dev/handoffs/event-results-persistence-20261206-astra.md). Physical Android acceptance remains NOT RUN until owner evidence. The pre-existing QA68 API36 Developer swipe failure is retained in the task handoff; it is not an event-save result.

Head 42ec4cb: full Godot/foundation/desktop CI PASS; Android API35 PASS, API36 FAIL with SystemUI full-screen education covering the app. Setup-only correction: 11 local positive/negative detector tests PASS; unchanged measured input/assertions. New-head emulator evidence pending.

## v0.1.68 · combined merge preparation (issue #113)

PASS: Python foundation/provenance, protected assets, pinned Godot import, focused A86/light/network integration, replay recording/studio/storage, and laboratory navigation/touch/deck masks. The regular Godot suite now includes the combined feature contracts and uses isolated profiles for persistence-sensitive tests. Final full-suite and combined-head CI status is recorded in the [integration handoff](dev/handoffs/issue-113-20261206-merge-preparation.md). Physical phone listening/performance, two-device LAN, hardware controller and the independent Web runtime remain NOT RUN. Audio #123 is not part of this candidate yet.

## v0.1.67 · A86 KITSUNE & KAIJU QA candidate (issue #109)

The headless Godot tests on Linux pass: `a86_cars_test` (fresh and MEDIUM profiles), the new `a86_drive_test` (real race scene and garage return) and `net_remote_view_test` (signed remote speed). The full `run_godot_checks.sh` runs in CI on the PR head. Garage memory and the loaded body were measured with desktop software GL only. The physical Android phone, phone memory and frame time, and Web device remain NOT RUN. [Handoff](dev/handoffs/issue-109-20261205-claude-v0167-apk.md)

## v0.1.66 · Unified QA candidate

The integrated test matrix covers the shared controls, menu/editor file workflows, portrait HUD, three cameras, bridge rendering, Park, LAN and save failures. The signed Android upgrade and system BACK checks use API 35 and 36. Physical Android, hardware GPU, Windows runtime, physical controller and two-device LAN require separate verification. [Task 04 results](dev/handoffs/v0166-task04-integration.md).

## v0.1.66 Task 02A · Menus and editors

Task 02A covers the menu and editor changes with headless Godot inputs and a Linux software-rendered screenshot pass. Physical Android, hardware GPU, physical gamepad and signed upgrade remain NOT RUN. [Task 02A evidence](dev/handoffs/v0166-task02a-menus-editors.md)

## v0.1.66 · Task 01 design system draft

[Native comparisons, test matrix and reproduction commands](dev/handoffs/v0166-task01/gallery.md)

## v0.1.65 · Unified QA integration

[Task 04 exact-head checks, upgrade and owner acceptance](dev/handoffs/v0165-task04-unified-integration.md)

Source PR evidence covers the editor layouts, menu car rotation and two-peer Ready Room on simulated portrait and desktop viewports, the LAB session and recovery policy, and shadow continuity and four lighting directions on Linux software GL. The source rendering trials exceeded the 33.3 ms llvmpipe budget. The physical Android handset, physical GPU and the owner's two original off-track reports are pending.

| Unified local check | Result |
| --- | --- |
| Godot LAB and failed writes, lighting, portrait geometry and restart | **PASS** on Linux 4.7.2 |
| Desktop 1920 × 1080, 2560 × 1440, 3440 × 1440, 3840 × 2160 | **PASS** on native Linux with software GL |
| Portrait 720 × 1280, 1080 × 1920, 1080 × 2400, 1440 × 3200 | **PASS** in simulated portrait with software GL |
| HUD clipping and scoring-colour negative controls | **PASS**, injected failures rejected |

[Capture matrix and touch geometry](dev/handoffs/evidence/task04-unified/README.md)

[Workshop runtime gallery](dev/handoffs/evidence/ui-v2/task-02/workshop-review/README.md) · [LAB measurements](dev/handoffs/v0165-task-b-hardware-quality-lab.md) · [Shadow captures](dev/handoffs/v0165-task-c.md)

## v0.1.64 — Combined rendering and Park candidate

| Scope | Status before latest combined CI |
| --- | --- |
| Rendering LAB, receiver, image and pause regressions | PASS at 86dc2808; recheck combined head |
| 01E / 01F | Independent software results documented; new shared A/B and proxy integration pending final verification |
| CARGO RUN, ramp landings, paint, LAN layout rev 3 | Sonnet's independent headless PASS; integrated geometry/normal/roof/codec regressions added, combined results pending |
| Android signed update over v0.1.63 / real GPU / phone and PC owner tests | NOT RUN on combined candidate |

[Integrated handoff](dev/handoffs/v0164-rendering-integration.md) · [Park source handoff](dev/handoffs/park-owner-qa-20261201-claude.md)

## Task 01B · Track shadow receivers

Software GL passed 11 receiver probes and rendered 16 matched Touge/Fuji configurations with tree shadows enabled. Physical Android and hardware GPU timing are pending. [Results and comparison images](dev/handoffs/v0164-task01b-shadow-receivers.md).

## v0.1.63 unified QA candidate

| Coverage | Status |
| --- | --- |
| Godot 4.7.2 import and all 81 registered specs, 22 Python checks, trusted-base project and art checks | PASS on Linux, suite completed in resumed groups |
| ENet scored rounds, shared Park, ghost and damage service | PASS on localhost with two game processes and both host roles |
| Three camera views, tyre ribbons, legacy/MEDIUM shadows, compact desktop menus and HUD | PASS in Mesa software captures and focused checks |
| Web export | Chromium welcome, setup and mouse camera cycle PASS. Browser keyboard and pause capture timed out. The Godot Web-profile input checks passed. |
| v0.1.62 saves | PASS with six byte-identical fixture files after candidate load |
| Physical Android install and upgrade, Wi-Fi/hotspot, physical controller, hardware GPU performance and listening | NOT RUN |

[Evidence and limitations](dev/handoffs/v0163-task06-integration.md) · [Owner QA checklist](dev/owner-qa/v0.1.63.md).

## v0.1.50 QA hotfix

`qa_hotfix_test` covers results in four modes, saved custom and built-in circuits, ROAD/CIRCUIT A/B, paint under all presets, and five Drive Again attempts. `gas_pedal_shape_test` covers visual and actual touch geometry. Android review evidence and physical-device acceptance are tracked in the hotfix PR.

## v0.1.49 three-circuit review

| Coverage | Evidence |
| --- | --- |
| Track lengths, geometry, Solo and Node Editor integration, record isolation, reverse seam and PRO sector scoring | `three_circuits_test` in the pinned Godot suite |
| Linux portrait editor and race scenes | [Godot 4.7.2 viewport captures](dev/handoffs/evidence/three-circuits/linux-godot-runtime.jpg), Mesa software renderer |
| Android review build and exported-APK smoke | Draft PR Actions, `Android Debug APK` |
| Physical-device driving, touch and paired LAN | Owner playtest pending |

# Nitro Wheelz QA evidence — 2026-11-17

## Platform integration v0.1.48

The [platform handoff](dev/handoffs/platform-integration-20261125.md) records runtime coverage, limitations and owner checks. See PR #44 for the final workflow evidence and versioned artifacts.

## Production lighting, v0.1.47

See [calibration, visual capture and handset checklist](dev/handoffs/production-lighting-20261125.md). Godot scene tests cover Park state preservation, four presets and all brake/mode combinations. Real two-process LAN tests cover host authority, brake flags, reconnect and competitive transitions. Physical Android visual acceptance is pending.

## Park vehicle contacts and bumpers

The [damage handoff](dev/handoffs/park-vehicle-damage.md) records the two-process ENet matrix, scene regressions, renderer samples and physical-phone procedure.

## Interactive Park stunt preview

| Coverage | Evidence |
| --- | --- |
| All three ramps, low and high approach speeds, both cameras, box and barrier contact, pool, reset and recovery | Godot `park_stunt_test` |
| Two simultaneous jumps and impacts, host authority, reconnect and shared reset | `python3 tools/test_net_rounds.py --park` |
| Physical Android frame timing and two-handset Wi-Fi / hotspot | Owner QA pending |

## Multiplayer reliability v2

Two isolated games exchanged ENet traffic through three rounds per host role. Countdown, restarts, results, livery and disconnect assertions passed. Physical Android Wi-Fi and hotspot QA are pending. [Measurements and checklist](dev/handoffs/issue-31-multiplayer-reliability-v2.md).

PASS only when actually executed. BUILT does not mean played or installed.

| Check | Platform | Status | Evidence |
|---|---|---|---|
| Python structural/approved-art tests | GitHub Actions | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482975 |
| Godot 4.7.2 import and startup | Linux CI headless | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482693 |
| Boot, legacy prototype, input monitor and race scenes | Linux CI headless | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482693 |
| InputMap Xbox mappings and synthetic logical input | Linux CI headless | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482693 |
| Deterministic two-axle drive, acceleration, handbrake and track | Linux CI headless | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482693 |
| Godot Web browser package export | Linux CI | BUILT, NOT PLAYTESTED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44152482658 |
| Xbox controller USB | Windows | NOT RUN | Physical controller required |
| Xbox controller Bluetooth | Windows / Ubuntu | NOT RUN | Physical controller required |
| Android portrait/multitouch | Physical Android phone | NOT RUN | Installation/browser playtest needed |
| Camera chase/top-down visual comparison | PC / Android | NOT RUN | Real screen recordings needed |
| Drift handling feel compared with DRIFTIT | Same tester/device | NOT RUN | Repeatable drive and video feedback needed |
| Windows/Linux native export | Desktop | NOT RUN | Additional presets required |
| Android APK/AAB export and installation | Android | NOT RUN | Android SDK and signing not configured |
| FPS and thermals | Physical devices | NOT RUN | Profile after first playtest |

The above CI actions validate parse, scene tree startup, synthetic bindings and model numerics. They do not validate rendering quality, handling feel, controller hardware or phone performance.

## v0.1.33 — AI-body test car FLAME (Claude Code cloud container, 2026-11-21)
| Area | Result |
|---|---|
| factory_models_test incl. FLAME (always factory GLB, RYU-32 handling + V8 profile, 41 371 tris, 6 draw calls, footprint, wheelbase) | PASS (local) |
| Full suite (import + 34 tests) | PASS (local, exit 0; terrain_physics_test needed the post-PASS shutdown watchdog once) |
| Renders (garage views, close-ups, race top-down / chase) | scratchpad only (the sheet contains the generated asset) |
| CI at b7fca16 | all green: [android APK](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44923456545/job/136904273351), [godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44923456504/job/136904273456), [web](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44923456417/job/136904273155), [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44923456468/job/136904273006), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44923456516/job/136904273244). APK 46.8 MB, SHA-256 def1b205…a66b. A CI-built APK is not a phone test. |
| Phone review | NOT RUN |

## v0.1.32 — Mobile QA fixes (Claude Code cloud container, 2026-11-21)
| Area | Result |
|---|---|
| Source of the tested APK | v0.1.28 = add0883 on ccr-91dad981-53kkbi |
| Full suite (import + 33 tests incl. builder_touch_test, wheel_visual_test, track_records_test) | PASS (local, exit 0; terrain_physics_test needed the post-PASS shutdown watchdog once); tests touched by the last changes re-run: PASS |
| Track Builder: dead strip, MOVE drag under the finger (Tatry), no fling, pinch in the strip, no terrain fit while navigating, navigation during UPDATING | PASS (builder_touch_test) |
| Rear wheels never steer, front = physics steering, first drift == after RESTART (7 car models) | PASS (wheel_visual_test); phone symptom NOT reproduced |
| Records per layout, next-star pill, two-tap RESTART / GARAGE | PASS (track_records_test) |
| Evidence | docs/mobile_qa_v0132/ |
| CI at 80b12f4 | all green: [android APK](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44876886564/job/136763437312), [godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44876886577/job/136763437276), [web](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44876886633/job/136763437290), [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44876886571/job/136763437403), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44876886627/job/136763437289). A CI-built APK is not a phone test. |
| Phone verification | NOT RUN (owner checklist in docs/MOBILE_QA_v0.1.32.md) |

## Car Factory stage 4 — integration QA + standards (docs only, on v0.1.31; 2026-11-21)
| Area | Result |
|---|---|
| Full suite (import + 30 tests incl. factory_models_test, e30_factory_car_test, car_profiles_test) | PASS (local, exit 0, no shutdown watchdog needed this run) |
| CI a9a2947 (Lada, v0.1.30) | all green: [godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44874475267/job/136756024583), [android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44874475264/job/136756024575), [web](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44874475284/job/136756024501), [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44874475290/job/136756024602), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44874475344/job/136756024693) |
| CI 9419cd7 (RYU-32, v0.1.31) | all green: [godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44875240147/job/136758379960), [android](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44875240166/job/136758380032), [web](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44875240201/job/136758380229), [desktop](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44875240204/job/136758380243), [foundation](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44875240238/job/136758380402) |
| Lineup of all looks (E30, Lada RED / WHITE, RYU-32 CLEAN / LIVERY) | docs/car_factory/car_factory_lineup_v0131.jpg |
| Five standard documents | docs/car_factory/CAR_*.md |
| Phone review / owner acceptance of the test models | NOT RUN |

## v0.1.31 — Car Factory stage 3: RYU-32 CLEAN / LIVERY (Claude Code cloud container, 2026-11-21)
| Area | Result |
|---|---|
| factory_models_test (Lada + RYU-32), e30_factory_car_test, car_profiles_test, garage_audio_test, visual_identity_test, main_menu_test | PASS (local); full suite at stage 4 |
| BEFORE / CLEAN / LIVERY renders, orthographic views, close-ups | DONE -> docs/car_factory/ryu32/ |
| Orthographic overlay vs the CLEAN sheet (not committed) | reviewed in the session |
| LIVERY reference | NOT RECEIVED - provisional texture |
| Phone review / owner acceptance | NOT RUN |

## v0.1.30 — Car Factory stage 2: Lada 2106 RED / WHITE (Claude Code cloud container, 2026-11-21)
| Area | Result |
|---|---|
| Godot suite (import + 30 tests) incl. factory_models_test (RED 37 510 / WHITE 31 444 visible tris, 8 draw calls, footprint, handling identical on / off) | PASS (local); terrain_physics_test needed the new post-PASS watchdog once (shutdown hang after PASS, WARNING printed) |
| BEFORE / AFTER renders (7 views, garage, race top-down / chase, 6 close-ups per variant) | DONE -> docs/car_factory/lada_2106/ |
| Sheet comparison (approved concept sheets, not committed) | reviewed in the session |
| CI | see the follow-up docs commit |
| Phone review / owner acceptance | NOT RUN |

## v0.1.29 — E30 Blessed Final Visual Polish v0.3 (Claude Code cloud container, 2026-11-20)
| Area | Result |
|---|---|
| Godot suite (import + 29 tests) incl. e30_factory_car_test (41 502 tris, 8 draw calls, garage framing 5.0 % margin over a full turn) | PASS (local) |
| BEFORE / AFTER renders (7 views, 6 close-ups, garage, race top-down / chase, photo cameras) | DONE -> docs/car_factory/e30_v03/ |
| CI at 11a9522 | android [success](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44832982410/job/136622288872), web [success](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44832982393/job/136622288767), desktop [success](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44832982306/job/136622288513), foundation [success](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44832982362/job/136622288785), godot [**FAILURE**](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44832982389/job/136622288798): every test printed PASS, then terrain_physics_test never exited (exit 124 = runner timeout). Cause: headless engine shutdown hang (gdb: main thread in pthread_join, the Dummy audio-driver thread at 100 % CPU; reproduced locally 2 of 3 runs). Fix in the next commit: tools/run_godot_checks.sh kills a test still alive 20 s after its PASS line and prints a WARNING (an error, a hang before PASS or a non-zero exit still fail) |
| Phone review | NOT RUN |

## v0.1.28 — Japan City street circuit (Claude Code cloud container, 2026-11-20)
| Area | Result |
|---|---|
| terrain_scenery_test (frontage >= 20 buildings, nearest facade 5.4 m), terrain_builder_test, terrain_world_test, dynamic_camera_test (local) | PASS |
| CI on add0883 | Godot suite PASS ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44822723583)), Android debug APK v0.1.28 BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44822723468)), Web BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44822723374)), desktop BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44822723418)), foundation PASS — built, not installed or played |
| Phone review | NOT RUN |

## v0.1.27 local evidence — Terrain Builder visual & track builder refinement (Claude Code cloud container, 2026-11-20)
Report: docs/terrain_builder/REFINEMENT_v0.1.27.md. Godot 4.7.2 headless + Xvfb/llvmpipe.

| Area | Result |
|---|---|
| Godot suite (29 tests) | PASS here (all PASS lines; runner exit = timeout because terrain_physics_test hangs at engine exit in this container after PASS); CI: see below |
| check_project.py | PASS |
| Captures BEFORE / AFTER (8 regions, seeds, bridges, route ends, UI) | DONE -> docs/terrain_builder/v0127/ |
| Frame stats + CPU times BEFORE / AFTER (llvmpipe) | MEASURED (report table) |
| Phone / browser performance, owner review | NOT RUN |
| CI on the v0.1.27 commit aafb14c | Godot suite PASS ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44821411989)), Android debug APK v0.1.27 BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44821411729)), Web BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44821412227)), desktop BUILT ([run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44821411867)), foundation PASS — built, not installed or played |

## v0.1.26 local evidence — E30 visual refinement pass v0.2 (Claude Code cloud container, 2026-11-20)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 29 Godot tests) | Linux container, Godot 4.7.2 headless | PASS | local run; CI on push |
| E30: 41 288 triangles (budget 42 000), 8 draw calls, paint / atlas / glass, dimensions unchanged, garage fit over a full turn (min margin 1.6 %) | Linux container | PASS | e30_factory_car_test |
| Lada / RYU-32 physics bit-identical, other cars' shaders untouched | Linux container | PASS | car_profiles_test, visual_identity_test |
| BEFORE / AFTER garage views, close-ups, race top-down + chase, v0.1 vs v0.2 from the 3 solved photo cameras | Xvfb + llvmpipe | DONE | docs/car_factory/e30_v02/ |
| CI on 6e0bb46: Godot import + suite | GitHub Actions Linux | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44758548860 |
| CI: Android debug APK v0.1.26 (versionCode 26), artifact id 14640406215 | GitHub Actions | BUILT, NOT INSTALLED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44758549156 |
| CI: Web preview v0.1.26, artifact id 14641265916 | GitHub Actions | BUILT, NOT PLAYTESTED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44758548916 |
| CI: desktop Linux + Windows, Foundation checks | GitHub Actions | BUILT / PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44758548983 , https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44758549136 |
| **Phone review of the refined E30** | owner | **NOT RUN** | owner |

## v0.1.25 local evidence — Terrain-first Track Builder (Claude Code cloud container, 2026-11-20)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 29 Godot tests: 25 existing + terrain_world / terrain_scenery / terrain_builder / terrain_physics) | Linux container, Godot 4.7.2 headless | PASS | local run 2026-11-20; CI on push |
| 8 archetypes x 10 seeds deterministic and distinct; buildable tiles on the worst seed 127-192 of 192 | Linux container | PASS | terrain_world_test |
| generated loop on all 8 archetypes, max grade within +10 % of target, no height step incl. loop closure; open routes JP / PL / IE | Linux container | PASS | terrain_world_test |
| Irish cliff edge: road centre 24 m from the drop, full width + verge on land (verge edge 8.4 m from the drop), cliff wall 307 m; tiles < 21 m refused | Linux container | PASS | terrain_world_test |
| local adaptation (none beyond 98 m), 4 / 30 chunks rebuilt, road removal restores terrain, safety strip 14 m on 8 archetypes, one venue practice < club <= pro | Linux container | PASS | terrain_scenery_test |
| Track DNA broad phase == former O(n^2) scan on 32 tracks (16 invalid); 756 -> 56 ms on 900 samples | Linux container | PASS | terrain_scenery_test |
| legacy flat tracks unchanged; terrain track without knot heights re-solved | Linux container | PASS | terrain_scenery_test |
| builder: countries / landscapes / events, GENERATE + new seed, red tile refused with reason, UNDO / REDO / ERASE / CLEAR restore road + terrain, pinch + twist without painting, AUTO, CLOSE LOOP, SAVE -> race world identical, EDIT, ROUTE + DRIVE | Linux container | PASS | terrain_builder_test |
| grade force 0/25/50/75/100 % monotonic (parked 2 s on 6.3 %: 0 / 0 / 0 / 0.04 / 0.30 m/s), uphill 15.8 -> 15.0 m/s at 100 %, flat track bit-identical at 100 %, Lada golden trace bit-identical, grounding, pitch, chase camera above terrain, telemetry, open-route finish + end caps | Linux container | PASS | terrain_physics_test, car_profiles_test |
| captures: 8 x 10 seed sheets; per archetype builder before / with road, paddock, race top-down + chase on the same saved track | Xvfb + llvmpipe | DONE | docs/terrain_builder/captures/ |
| generate 446-900 ms, road adaptation 338-492 ms, race load 623-848 ms; whole world 118 k-379 k triangles, 147-209 draw calls before culling | Linux container CPU / llvmpipe | MEASURED | docs/terrain_builder/TERRAIN_BUILDER_REPORT.md |
| owner reference packs: 12 / 12 SHA-256 verified, 10 images inspected individually + index sheets | Drive (public) | DONE | report section 5 |
| CI on 6f2b8cf: Godot import + suite (29 tests) | GitHub Actions Linux | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44753078651 |
| CI: Android debug APK v0.1.25 (versionCode 25), artifact Nitro-Wheelz_v0.1.25_Android-debug (id 14636202383) | GitHub Actions | BUILT, NOT INSTALLED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44753078638 |
| CI: Web preview | GitHub Actions | BUILT, NOT PLAYTESTED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44753078696 |
| CI: desktop Linux + Windows | GitHub Actions | BUILT, NOT PLAYTESTED | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44753078957 |
| CI: Foundation checks | GitHub Actions | PASS | https://github.com/karllondor/Nitro-Wheelz-/actions/runs/44753078671 |
| **Android / Web FPS, memory, adaptation time on a phone; owner playtest and visual approval** | devices / owner | **NOT RUN** | owner |

## v0.1.24 local evidence — Car Factory prototype E30 Blessed (Claude Code cloud container, 2026-11-20)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 24 Godot tests incl. new e30_factory_car_test) | Linux container, Godot 4.7.2 headless | PASS | local run 2026-11-20; CI on push |
| E30 in catalog, Lada / RYU-32 profiles untouched, E30 handling = Lada baseline + wheelbase 2.570 | Linux container | PASS | e30_factory_car_test |
| E30 model: 8 draw calls, 38.3 k triangles with wheels, length 4.331 / width 1.645 (+strips) / roof 1.315 m, wheelbase 2.570 | Linux container | PASS | e30_factory_car_test |
| Cosmetics: SIGNATURE default, PAINT / WHEELS persist, handling unchanged, garage = race car, SIGNATURE resets | Linux container | PASS | e30_factory_car_test |
| I6 synth: 150 Hz firing at 3000 rpm, finite non-silent output | Linux container | PASS | e30_factory_car_test |
| Photo comparison (camera solved from keypoints) | bpy 5.3 + OpenCV + Godot, Xvfb llvmpipe | RMS 21.3 / 21.2 / 23.0 px = 2.4 / 2.6 / 2.5% of keypoint span | tools/car_factory/compare/, docs/car_factory/E30_BLESSED_PROTOTYPE.md |
| Relative render cost (Lada / RYU-32 / E30), race scene | Xvfb + llvmpipe (software) | draw calls 212 / 213 / 188, primitives 108.6 k / 114.2 k / 94.3 k, frame 160.9 / 168.2 / 149.8 ms | tests/car_perf_probe.gd |
| Garage / race top-down / chase screenshots | Xvfb + llvmpipe | DONE | docs/car_factory/e30/ |
| **Android / Web FPS, memory, load time with the E30; steering-lock clearance in motion; owner visual approval** | devices / owner | **NOT RUN** | owner |

## v0.1.23 local evidence — procedural world Phase A (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 24 Godot tests incl. new procedural_world_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI on push |
| Garage joins into 2x1 workshop on road growth, splits on removal / UNDO | Linux container | PASS | procedural_world_test |
| Builder world == race world (saved theme + seed), deterministic, different seed differs | Linux container | PASS | procedural_world_test |
| No scenery within setback of the compiled race road (12 circuits, 3698 items), no building overlaps | Linux container | PASS (min margin +0.19 m) | procedural_world_test |
| Incremental edit: 4 of 14 chunks rebuilt, untouched chunk nodes kept | Linux container | PASS | procedural_world_test |
| Builder: 8 buttons two rows, compact bar, FIT, occupied-bounds framing, pinch without painting | Linux container | PASS | track_builder_test |
| World build / edit time | Linux container CPU | ~225 ms full, ~76 ms one-tile edit; 77.7 k verts / 38.9 k tris (24-tile loop) | procedural_world_test |
| Screenshots BEFORE/AFTER, adjacency, builder vs race same camera | Xvfb + llvmpipe | DONE | docs/research/procedural_world/phase_a/ |
| **Android / Web FPS, spikes, load time, memory with the world** | devices | **NOT RUN** | owner |

## v0.1.21 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 23 Godot tests incl. new audio_regression, editor_geometry, hud_layout) | Linux container, Godot 4.7.2 headless | PASS | local run after the owner brief; CI on push |
| No recorded SFX inside the game; originals archived outside the export; one synth player per race | Linux container | PASS | audio_regression_test |
| Both engines: idle, accel + shifts, drift, lift, braking to stop, wall impact; no rev flares braking (+0 vs speed map +4305 / +4023 rpm) | Linux container | PASS | audio_regression_test |
| Restart clears transients, pause keeps race + sound state, no carry-over between cars, car choice survives restart | Linux container | PASS | audio_regression_test |
| Music vs engine in game | Xvfb render | music ~-26 LUFS at default; engine idle ~-25, driving -16..-18 LUFS | ebur128 on Movie Maker recordings |
| Editor: complex shapes, 2 hairpins = 2 reports, close sections, figure-eight refused, stacked knots, SAVE AS exact, race road == preview, touch | Linux container | PASS | editor_geometry_test |
| HUD on 11 screens (16:9-21:9 phones, 360x640, tablets, landscape): no overlaps, minimap size, text >= 2.0-2.2% of short side | Linux container | PASS (was 1.6% for BANKED SCORE) | hud_layout_test |
| Same camera for Lada and RYU-32, car in view in both cameras | Linux container | PASS | dynamic_camera_test |
| Android APK / Web build | GitHub Actions | see CI run for the pushed commit | android-debug.yml / web-preview.yml |
| Camera 0 A/B (owner: 20% further out) | Xvfb + llvmpipe, 720x1600 | overhead size x1.2 at every speed (60 -> 72 base); car ~17% smaller on screen; zoom-vs-speed ratios, lead, framing and chase camera unchanged | capture_visuals race_start / race_blue / race_drift before vs after |
| Owner HUD feedback (LAP by the map, bigger name + clock, frameless chase, lower speedometer, handbrake frame + centred NW, yellow this-run on results) | Linux container + Xvfb | PASS layout (hud_layout_test, 11 screens), screenshots reviewed | hud_layout_test, capture_visuals |
| Physics golden trace bit-identical | Linux container | PASS | car_profiles_test |
| Lada JSON == synth defaults (new fingerprint, re-recorded once) | Linux container | PASS | car_profiles_test |
| Realism checks vs feature-off controls (cycle change, V8 burble, overrun misfires, idle tick, stereo) | Linux container | PASS (0.93/0.24, 2.49/0.76, 38/0, x2.96, 0.977) | engine_audio_test |
| Spectral balance vs the owner's real limiter recording (octave bands re max, limiter segment) | Linux container | 1k/2k/4k: before -10.6/-24.6/-30.9 dB, after -7.8/-13.3/-15.9, recording -5.1/-11.3/-15.7 | offline analysis |
| Synth CPU per second of audio | Linux container | 35-39 ms (was ~25) | benchmark() |
| Engine demos before/after + in-game Movie Maker recordings (music muted), both cars | Xvfb + llvmpipe | RECORDED, in-game -17.9 (Lada) / -16.5 (RYU) LUFS, NOT LISTENED BY A HUMAN | tests/audio_drive_render.gd |
| **Listening test on Android, both cars** | Physical Android | **NOT RUN — required before sound approval** | owner |
| Synth CPU on Android / Web | Physical devices | NOT RUN | DEVELOPER > AUDIO BENCHMARK |

## v0.1.20 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 21 Godot tests incl. new sfx_mixer_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Negative control: v0.1.19 trigger logic | Linux container | PASS (test FAILs: "exhaust_pops played 14") | local run |
| Car profiles bit-identical after audio changes | Linux container | PASS | car_profiles_test |
| 17-clip audit (length, LUFS, clipping, spectrograms, event regions) | Linux container | DONE | docs/audio/SFX_AUDIT.md |
| Real game mix recorded (Movie Maker), Lada + RYU-32 x synth-only / synth+recorded, scripted autopilot drive | Xvfb + llvmpipe | RECORDED, peaks -2.8..-8 dBFS, -19.5..-22 LUFS, NOT LISTENED BY A HUMAN | tests/audio_drive_render.gd |
| Music analysis vs reference profile | Linux container | 120 BPM, A minor, sub/bass/low-mid/mid 22/39/19/19% (ref 32/36/15/14) | tools/compose_music.py |
| **Listening test on Android, both cars** | Physical Android | **NOT RUN — required before audio approval** | owner |

## v0.1.19 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 19 Godot tests incl. new car_profiles_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Lada physics + engine sound bit-identical to pre-profile code | Linux container | PASS | golden trace + audio fingerprint in car_profiles_test |
| Negative controls: Lada grip 6.15 -> 6.16, RYU braking better than Lada | Linux container | PASS (test FAILs) | local run |
| Lada vs RYU-32 scripted measurements | Linux container | MEASURED | docs/CAR_PROFILES.md |
| Synth CPU, container | Linux container | ~24-30 ms per audio second (2.4-3% of one core) | engine_synth.benchmark |
| Synth CPU on Android / Web | Physical devices / browser | NOT RUN | DEVELOPER > AUDIO BENCHMARK |
| Recorded OGG playback on device | Physical Android | NOT RUN | owner |

## v0.1.18 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 18 Godot tests incl. new main_menu_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Negative control: AUTO-SMOOTH with smoothing disabled | Linux container | PASS (editor test FAILs) | local run |
| Stills: editor notch before/after AUTO-SMOOTH, menu main/drive/settings, pause with volumes | Xvfb + llvmpipe 720x1600 | RENDERED, NOT DEVICE | scratch captures |
| Volume balance on phone speakers, menu thumb reach | Physical Android | NOT RUN | owner to confirm |

## v0.1.17 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 17 Godot tests) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| RYU-32 stills: garage 5 angles, race top-down + chase, garage UI with 3 cars | Xvfb + llvmpipe 720x1600 | RENDERED, NOT DEVICE | tests/capture_visuals.gd race_blue / garage_blue |
| COMBO / BANKING / bank flight HUD still | Xvfb + llvmpipe | RENDERED, NOT DEVICE | scratch capture |
| Star thresholds feel on real laps, coupe look on the phone | Physical Android | NOT RUN | owner to confirm |

## v0.1.16 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 17 Godot tests incl. new results_screen_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Negative controls: rank by time, missing lap splits | Linux container | PASS (test FAILs) | local run |
| Finish screen stills portrait 720x1600 + landscape 1280x720, handbrake close-up | Xvfb + llvmpipe | RENDERED, NOT DEVICE | tests/capture_visuals.gd `results` |
| Finish screen readability on the owner's phone | Physical Android | NOT RUN | owner to confirm |

## v0.1.15 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 16 Godot tests incl. new wall_body_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Barrier penetration, 60 s random driving x3 tracks, race scene | Linux container | PASS: 0.000 m (old centre-only code: 1.00-1.20 m) | scratch probe, numbers in CHANGELOG |
| Negative controls: centre-only collision, siren squeal, impact without thud | Linux container | PASS (each test FAILs) | local run |
| Stills: HUD v3, garage side-on red / white, editor + help | Xvfb + llvmpipe 720x1600 | RENDERED, NOT DEVICE | tests/capture_visuals.gd |
| Garage cars visible on Android after MSAA removal (v0.1.14) | Owner's phone | PASS (owner screenshots) | chat 2026-11-19 |
| HUD keep-out vs. the owner's actual camera cut-out, new sounds on speakers | Physical Android | NOT RUN | owner to confirm |

## v0.1.14 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/run_godot_checks.sh (import + 15 Godot tests) | Linux container, Godot 4.7.2 headless | PASS | local run; CI pending on push |
| Negative controls: editor clipping off, even cylinders, accent not applied | Linux container | PASS (each test FAILs) | local run |
| Stills: HUD v2 top-down/chase, cyan accent, pause settings, editor + help popup, garage red/white | Xvfb + llvmpipe 720x1600 | RENDERED, NOT DEVICE | tests/capture_visuals.gd |
| Engine synth offline render (14 s idle/blips/launch/lift-off/limiter) | Linux container | RENDERED, NOT LISTENED ON DEVICE | level/CPU check: ~14 ms per audio second on the container CPU |
| Garage preview on Android (MSAA removed) | Physical Android | NOT RUN | owner to confirm |

## v0.1.13 local evidence (Claude Code cloud container, 2026-11-19)
| Check | Platform | Status | Evidence |
|---|---|---|---|
| tools/check_project.py | Linux container | PASS | local run |
| tools/run_godot_checks.sh (import + 13 Godot tests incl. new visual_identity_test) | Linux container, Godot 4.7.2 headless | PASS | local run; CI run pending on push |
| visual_identity_test negative control (tree clearance gate disabled -> FAIL) | Linux container | PASS | local run |
| Rendered stills race/garage/menu/editor | Xvfb + Mesa llvmpipe, GL Compatibility, 720x1600 | RENDERED, NOT DEVICE | tests/capture_visuals.gd (stills not committed) |
| track_builder_test / drift_scoring_test / engine_audio_test + negative controls | Linux container, Godot 4.7.2 headless | PASS | local run |
| Builder stills (partial chain, generated loop, race on built loop) | Xvfb + llvmpipe 720x1600 | RENDERED, NOT DEVICE | tests/capture_visuals.gd |
| Synth engine offline render (9 s launch/drift/impact/coast) | Linux container | RENDERED, NOT LISTENED ON DEVICE | spectral check only |
| Android look, frame rate, touch, smoke/scenery cost, builder finger feel, audio on speakers | Physical Android | NOT RUN | install CI APK v0.1.13 |

#29 workshop • Local Godot 4.7.2: PASS for mode switching, Builder/race save parity, E30 and RYU-32 real race ticks at opposite edges, points isolation while parked. Physical Android device, sustained touch handling and performance: owner QA pending. See Issue #29 for exact CI and artifact.

Issue 19 footprint regression (Godot 4.7.2, Ojców 621727). Original narrow route and its reversed/shortened edit had 1.20 m minimum clearance. The circuit had -1.02 m. All three now reach at least 2.20 m to rounding at the intersecting triangles. Historical eight-loop water, slope, edit, clear and fresh-world checks also pass. Before/after Builder and race captures run in Android CI on the integration PR.

## Park 2.0 feature preview

| Coverage | Evidence |
| --- | --- |
| Connected zones, two uninterrupted laps, both circuit accesses, clear stunt run-ups and landings | Godot `park_site_test` on Linux |
| Moving cones, approved logo and spawn recovery | Godot `park_layout_test` on Linux |
| Service speed, repeat-trigger gating and visible fence contact | Godot `park_site_test` on Linux |
| Chase and Top-down rendering, including portrait preview | Engine captures in the Park 2.0 evidence package |
| Handset driving FPS and touch | NOT RUN |

## Park multiplayer preview

| Coverage | Evidence |
| --- | --- |
| Both LAN host roles, full Park driving, local recovery, host-owned cones, reconnect and return to ready room | `python3 tools/test_net_rounds.py --park` |
| Competitive rematches and results, solo Park guide and progression | Existing Godot suites and `python3 tools/test_net_rounds.py` |
| Physical Android pair, hotspot and radio latency | Owner QA pending |
