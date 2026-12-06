# Issue 113 — combined merge preparation, 6 December 2026

## Scope and ownership

Karll requested preparation of all completed work for merging while the engine sound generator remains pending. This is an isolated integration candidate, not a QA/main merge, release, or approval of the final audio. Model: GPT-6 Astra Pro. Engine: Godot 4.7.2.stable.official.ed1daf0bf; Compatibility renderer preserved.

Work branch: `agent/nitro-v0168-merge-prep`. Base: current `qa-channel` at `1c4dfbdb1cdf712b0a903c0e1f34e5a292f3ca9f`, including merged A86 PR #122 and the garage material-cache fix. The existing planning branch and all feature branches remain unchanged. Open issues, PRs and claims were reviewed before integration; no edits were made on Claude's audio branch.

## Exact source inputs

- #116 atmosphere: `62801cefe0470e372406e7dbbbd3893d44c0f6ec`.
- #117 vehicle lighting: `3fcfebdee91d026b4f6aa282ccd691700e72df4a`.
- #118 replay: `53baab7f075316357702c1e2e966c55eea08dd01`.
- #119 multilevel laboratory: `592fc7cc0d05607cc8c95fffd6b733a97fab07bb`.
- #120 Touge markings/barriers: `87ccc986d50917671805aad58e70bbff62e7b9d8`.
- #121 owner UI: `bdbf42af453fdc0aeaaf57d1401c7ce01c8b08dd`.
- #115 Terrain3D external laboratory: `e4c3995deb7b95f3d7843f199092fcb4e24099e9`.

Each input had successful Foundation, Godot, Android and desktop Actions on its own head. Those results are source evidence, not combined-candidate proof. The independent Web workflow was skipped under its existing policy.

Audio #123 at `45349fea5801712fe9c2545e0ee5341e63df2bab` is intentionally excluded. Its implementation and CI already exist; its draft describes owner listening as pending. Do not report it as absent or silently approve its sound.

## Integration work

- Semantically combined the light controller with A86 profile mounts, tagged body materials, KAIJU yellow lights and KITSUNE pop-up beam gating. Retained the published lighting calibration and STOP halo.
- Preserved remote reverse across successive LAN snapshots using the existing signed-motion data. No protocol bits changed. The remote approximation still cannot distinguish passive rollback from selected reverse, because the protocol does not transmit gear intent.
- Applied the supplied narrow Livery/Tuning UI patch to the current garage without replacing A86 model loading or its cache fix.
- Wired the independent WATCH REPLAY results callback, Leaderboards replay library and Developer auto-save control. RETRY/RESTART retains its original role.
- Local reverse lights now use resolved reverse-drive engagement after vehicle animation updates. Replay captures that actual state instead of interpreting every backward movement as reverse.
- Added a bounded optional visual stream for cloud phase/preset/visibility and pop-up position. NWR version 2 retains the old pose layout and can read version 1. Pause and seek control the atmosphere clock; leaving a borrowed finished race restores its environment. Waiting before the first GAS updates the initial visual sample.
- Registered combined integration tests in the regular Godot suite, with separate fresh profiles and a shared recording/studio fixture only where required.

## Experimental content remains qualified separately

Developer → Tools exposes Crossover Pass and Touge markings labs. Both have return navigation and mobile driving controls. Crossover masks both front and rear lights to the active road layer. These are separate test routes, not a replacement for normal saved tracks or the production generator.

Production multilevel generation, layered scoring/respawn/LAN and open/breakable barrier integration remain future work. Their published adapters are present, but are not silently enabled on existing tracks. Japanese road paint is also limited to the published test fixture in this candidate.

Terrain3D remains under `labs/tatra_terrain3d`, outside the Godot game project, with its original production NO-GO decision. It adds no native Terrain3D dependency or normal-game menu entry.

## Version and upgrade preparation

The combined candidate reserves v0.1.68 / Android versionCode 68. Audio must join that same candidate without allocating a second code 68 build independently.

`tools/channels.env` now points to the actual delivered v0.1.67 QA artifact from run `47580551647`, commit `1c4dfbdb`, with APK SHA-256 `7d8d69aba55dbdf74e310b682b02ae7897a939bf7ece84f9a7c669ed26d7d08b`. The APK checksum and persistent signing certificate were read from build job `145865995955`; the artifact ZIP digest is not used as an APK checksum. Package identity and certificate are unchanged.

The Android preflight now recognizes this exact preparation branch as well as the historical integration branch. It retains the same-repository and QA-base guards, QA package/signing verification, and `upload=false` behavior for PRs. This enables the existing API 35 and API 36 update/save/swipe/BACK checks against QA 67 before delivery; it does not publish an installable APK.

## Validation

- PASS: nine Python foundation/provenance tests and protected assets against `origin/main`.
- PASS: pinned Godot import after source integration.
- PASS: A86 lamps/cars, vehicle lighting, remote view and network race focused checks.
- PASS: replay integration, real recording/results/menu routes, 96 studio assertions and five-minute storage. The storage sample has 9,001 frames and 992,324 bytes.
- PASS: the complete local Godot suite on a fresh profile: 109 test entries and all three independent multiplayer round variants, ending `PASS: Godot import, real scenes, input and driving regressions`. No FAIL/ERROR/parser errors were present; 46 nonfatal warning lines remain, mainly object/resource cleanup at test-process shutdown. The runtime tree tested here is `e7092de4bd6cdc26a151e1660edd96553f3e7ef9`; the subsequent Android workflow/handoff update changes no game or test-runner code. Authoritative combined-head CI is recorded in draft PR #124; source-branch green checks do not replace it.
- NOT RUN: physical Xiaomi/Android performance and listening, two-device LAN, controller hardware, independent Web runtime and rendered visual approval of this combined tree.

Original approved assets, car geometry/profiles, engine audio source and production track saves are preserved. The last proposed artistic reduction of the red pavement pools has not been applied; the candidate keeps PR #117's published appearance for owner review.

The first local full-suite attempt stopped because the sparse review checkout had omitted `archive/recorded_sfx`, which the existing audio regression checks deliberately require. The archived sources were restored to the checkout and the complete suite was restarted on a new profile. No test was disabled or relaxed for this environment issue. The new lab test also received a test-only `Node.` qualification for its Android notification constant before passing.

## Final merge sequence and rollback

The read-only `git merge-tree --write-tree --name-only` preflight between preparation commit `9ff149c16cacd33ad9f9c1633bb983421349e0bc` and audio `45349fea` completed without textual conflicts. This creates no branch merge and is not runtime audio evidence.

Source review also confirms that replay audio starts in the synth's RUNNING state and reset does not re-enter CRANKING. The audio branch starts the solo race clock after RUNNING, so its short start-up sequence precedes the recorded driving timeline. Preserve that behavior during the join; do not add repeated ignition on playback or seek. Generate final KAIJU replay evidence after the audio join because its updated voice profile changes the existing full-profile fingerprint; older preview files remain preserved with a safe incompatibility message.

1. Confirm the final audio head and owner listening outcome. Recheck if QA or any source branch advanced.
2. Merge audio into this candidate, preserving resolved reverse, replay hooks, A86 lamps and version/channel metadata. Exercise start-up → driving → pause/restart → recording/replay and LAN start ordering on the combined code.
3. Require successful combined-head CI, verify the single version 68 QA artifact identity, and obtain the owner's final merge/delivery instruction. No auto-merge is enabled by this preparation.
4. Keep the previous v0.1.67 source/artifact available. A code rollback after installing version 68 must use a higher versionCode while restoring the previous content; do not issue an Android downgrade or erase saves.

This branch is reviewable preparation. It does not mark owner device acceptance or the production environmental feature rollout as complete.
