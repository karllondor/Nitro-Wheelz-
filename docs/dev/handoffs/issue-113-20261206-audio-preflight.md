# Issue 113 — audio join and complete work audit, 6 December 2026

## Scope, ownership and exact inputs

Karll requested a report of all Nitro Wheelz work and preparation for merging. This is an isolated, reviewable audio join into the existing preparation candidate. It does not merge or release QA/main and does not approve the new sound. Model: GPT-6 Astra Pro. Runtime: Godot 4.7.2.stable.official.ed1daf0bf, Linux headless; Compatibility remains the renderer.

- Current delivered QA: `1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f`, v0.1.67 / code 67, including A86 PR #122.
- Preparation PR #124: `09138438504f3b28c67250c7258aa7040e1f33ba`, branch `agent/nitro-v0168-merge-prep`.
- Audio PR #123: `583dfbc547b54255506f1a74fe26a5f573df25c6`, low voice v3, start-up v2 and sound builds.
- Review branch: `agent/nitro-v0168-audio-preflight-20261206`, targeting the preparation branch, not QA.
- The exact inputs merge without textual conflict; the uncorrected merged tree is `18f5194406aad91b029c2622f9c5d3cad1516b75`.
- All 25 open PRs and 46 open issues were inspected before changes. The source feature/audio branches are unchanged. Integration edits are limited to race/start-up wiring, torque gating, their regressions, the replay witness schedule, the named Android preflight and this audit documentation.

## Current work inventory

| Work | Actual state |
| --- | --- |
| Rendering v0.1.64, PR #90 | Already in QA; includes the accepted parts of #84, #85, #86 and #88. |
| UI/UX v0.1.65, PR #103 | Already in QA; includes #98, #99 and #101. |
| Shared controls and v0.1.66, PR #108 | Already in QA. Task 02A #107 and Task 02B #106 are included, despite their old PRs still being open. |
| Wheel Factory 2.0 and KITSUNE/KAIJU, #122 | Merged and delivered as QA v0.1.67; HQ garage/material-cache, glass and remote reverse fixes included. Physical phone acceptance is separate. |
| Sky #116 and lighting #117 | Included in #124 at their latest exact heads. A86 mounts, tagged lamps, yellow KAIJU lights and KITSUNE pop-ups are retained. |
| Replay #118 and UI #121 | Included in #124, including the distinct Results callback, library/autosave entry points and reconciled Garage patch. |
| Multilevel #119 and markings/barriers #120 | Playable, opt-in Developer fixtures in #124. Production Builder/scoring/respawn/LAN integration is not complete. |
| Terrain3D #115 | External laboratory only. Production NO-GO is preserved; no native Terrain3D dependency enters the standard game. |
| Engine Synth #123 | Implemented, exact-head source CI is green. This draft prepares its join and fixes two reproduced start-up defects. Owner listening and physical phone cost remain pending. |

Older #30 and #32 are also ancestors of QA. Old #15, #35, #36 and #38 contain divergent historical work with selected portions already ported; do not merge those old branches wholesale. #87 is an alternative research branch, not an omitted runtime dependency. The old WORK_STATE and integration manifest are historical snapshots, not current shipment proof.

Separate backlog remains: motion blur (#52), the broader native-UI/independent-3D-resolution request (#102), renderer comparison (#89), and Web lane follow-up (#94). Existing graphics controls and shadow fixes have shipped; the owner's remaining bridge/asphalt/top-down observations still need physical visual QA.

## Reproduced defects and corrections

### Powered reverse with ignition OFF

In the real KITSUNE race scene, holding BRAKE for 240 physics ticks with start-up enabled left the engine OFF, but moved the car **9.442760 m** at **-8.499999 m/s**. The run clock remained zero, the recorder retained one frame, and reverse lamps were on. BRAKE is also the reverse motor input; the earlier start-up gate only suppressed GAS.

`NitroDriveModel.step()` now accepts an optional `drive_torque_enabled` flag, true by default. When false, it blocks positive and negative motor torque while preserving service braking in both rolling directions. The race supplies `engine_start.running()` for both physics substeps. The first-GAS ignition contract is unchanged: BRAKE alone does not start the engine. Once RUNNING, BRAKE continues to engage reverse normally.

After correction, the same probe gives **0 m**, **0 m/s**, engine OFF and reverse lamps off. The default running-engine physics fingerprint remains bit-identical. The extended regression also checks BRAKE during CRANKING/CATCH and service braking of passive forward/backward rolling.

### Held throttle lost from start-up audio

The original race multiplied GAS by the torque gate before sending it to both physics and audio. During CATCH, pedal=1 therefore reached the synth as 0. At the end of CATCH the real race produced **999.989 rpm** for a 1000 rpm idle, while the same synth receiving the raw pedal produced **3199.960 rpm**.

The race now keeps raw GAS for audio and a separate gated `drive_gas` for wheel torque and the run-start condition. The real scene reaches **3199.960 rpm** in the reproduced held-pedal case. A released pedal still settles without a flare. No synth voicing, high-RPM goldens, profile tuning or start duration was changed by this integration fix.

### Replay test timing after the 0.95-second start

The original combined recording test failed at run time 0.05 s. Its witness was captured every second of outer test time, so the ignition delay moved the first witness halfway between 30 Hz replay frames. Live RPM was 1823.2102, whereas linear interpolation between stored 1720.1906 and 1802.0535 rpm gave 1761.1466. The serialized frames themselves matched independent live observations at 0.033333, 0.066667 and 0.100000 s within **0.000059 rpm**.

Witnesses now follow integer seconds of the run clock. Recording, playback interpolation, comparisons and all tolerances are unchanged. Both production finish/persistence paths and their WATCH REPLAY/return/retry adapters are exercised with `REPLAY_TEST_TASK09=1`, which enters through boot and enables real start-up.

### Audio refill test and the mixer thread

The first combined push CI [47625764058](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47625764058) failed the existing refill-budget assertion with actual fill 848. The test paused the player and immediately measured the ring, but an in-flight mixer quantum could still consume 256 frames: the synth had correctly queued 3 blocks of 368 frames (1104), while the measurement saw 1104 - 256 = 848, below the unchanged urgent threshold of 1102.

A diagnostic copy with a controlled 30 ms delay in its second render block reproduced that exact failure: paused=true, actual fill=848, producer snapshot=1104. The test now takes the AudioServer lock around pause/activation/measurement, and separately around refill/measurement, releasing it before every assertion or return. Under the same controlled delay the actual ring contains 1104 and the test passes. The measured value still comes from the real playback ring; neither thresholds nor production synthesis/refill code changed. A negative control that removes only the budget break still fails as expected (exit 1, fill=4048, over-budget count=0). The corrected production test also passes normally without the injected delay.

## Validation and evidence limits

- PASS: pinned Godot import of the combined sources.
- PASS: 9 foundation/provenance unit tests, protected assets against `origin/main`, 15 release-channel unit tests, package-identity configuration audit and `git diff --check`.
- PASS: corrected real-scene start-up test for KITSUNE, KAIJU and the 13B Lada, plus the before/after independent diagnostic probe.
- PASS: baseline physics fingerprint after the new optional torque flag.
- Negative control: temporarily restoring the two faulty call-site behaviors makes the extended start-up test fail on raw CATCH throttle, powered reverse before RUNNING and service braking; it exits 1 without a parse error. The corrected source was restored before the final checks.
- The final focused set covers engine start/build/audio goldens/lifecycle, car profiles, A86 driving and lamps, menu, replay integration/recording/studio/storage and network race behavior. Exact results and the subsequent full combined-head CI are recorded in this draft PR. A source-branch PASS is not substituted for the combined code.
- The source audio's latest CI [47614982167](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47614982167) passed the entire suite, including Park and damage rounds. Its older local intermittent Park failure remains historical evidence, not a current failing CI result.
- The preparation baseline's [full Godot](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47605849217), [signed Android upgrade](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47605849269) and [desktop exports/runtime](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47605849207) are verified PASS at `0913843`.
- NOT RUN: owner listening acceptance, Xiaomi speaker/CPU/underruns/FPS/thermals, physical gesture BACK, physical Windows/controller or two-phone LAN. Headless/two-process networking and emulator upgrades cannot replace these.

## Android and version preparation

The candidate retains **v0.1.68 / code 68**, the persistent QA package and signer, and the actual delivered QA67 baseline already prepared in #124. There is no extra independent code-68 rollout.

The existing API35/API36 signed upgrade/save preflight is enabled for exactly this same-repository head/base PR pair, in addition to its existing accepted pairs. Upload rules are unchanged: pull requests do not publish an installable QA APK. Both versions and source branches remain reviewable; no QA/main branch is advanced by this preparation.

The first nested preflight on `e7ee41f` failed before launching the upgraded app on both APIs: the generic channel resolver selected `check` for the non-QA base and consequently built the STABLE package. Installing it succeeded alongside QA67, so the expected QA version remained 67. This was a preparation-workflow error, not a successful QA update. The resolver now honors the workflow's explicit `QA_PREFLIGHT=true` only within pull-request dry runs, choosing QA identity with `upload=false`. An end-to-end resolver/configuration regression verifies that package choice, and the APK verification step requires channel QA before a signed upgrade preflight. Game files and focused-test evidence are unchanged by this correction. The final rerun must pass; the original failure is retained in Actions [47625808775](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47625808775).

## Replay compatibility clarification

The blanket statement that all six engine changes necessarily reject older recordings is inaccurate. In the default GLB mode, Lada RED/WHITE and RYU-32 BLUE/FLAME fingerprint their factory model JSON, which is unchanged, so their old recordings can play with the new voice. E30, KITSUNE and KAIJU fingerprint the changed profile and are rejected by the existing compatibility check. Procedural variants may differ. No replay files are deleted, and this join does not silently broaden the compatibility schema.

Replay synthesis defaults to RUNNING; seek deactivates/flushes and resets its audio without re-triggering ignition. The studio uses recorded RPM. Final audible fidelity still needs owner listening.

## Merge sequence

1. Review this audio join and the owner's v3 sound decision. Keep the draft hold while listening is pending.
2. Require the full CI and signed upgrade evidence on this corrected combined head. If any source or QA head advances, re-evaluate its changes and rerun affected checks.
3. Merge this review branch into #124 only after the audio decision, then verify #124's resulting head and its checks before the owner's QA delivery instruction.
4. Deliver one QA v0.1.68 update and run the phone checklist: startup/idle/low revs; gas/brake/reverse; night STOP/pop-ups; four skies and three cameras; replay seek/manual/photo; editors/Back/save preservation; combined frame time and audio underruns.
5. Main/STABLE promotion remains a later explicit decision. Keep QA67 available; any post-install rollback uses a higher Android versionCode and preserves saves.

No art approvals, device PASS, issue closure or production rollout of the experimental terrain/road systems is implied.
