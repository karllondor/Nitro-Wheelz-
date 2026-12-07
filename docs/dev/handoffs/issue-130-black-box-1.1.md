# Black Box 1.1 · coordinator review

HOLD · performance, Replay completion and physical Android acceptance. Codex (GPT-6), branch `agent/astra/issue-130-black-box`, starting head `6f8de20be4e5a06f362704fb36c5505c2380f5c6`. QA69 base `634836da509bf833c24d3d9f1f8c7696a07d659c`. WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, canonical Dev Log workflow v2.1.

CONTENT_PLAN · Capture the same disposable synthetic Replay Studio take before the change and after using REPORT BUG during playback. Preserve clean cinematic frames, the paused action and incident review. Compare measured collector hot paths on the old and candidate source; keep performance failures. Use the verified private #130 Dev Log destination.

## Measurement plan

Retain the original 60-minute stress scenario, matched seed 130, stock camera changes, quality, 1 Hz metrics, session budgets and Android lifecycle. Primary measurements are end-to-end median FPS loss (≤2%) and p95 frame-time increase (≤5%). On Linux software GL use 540 × 960 fixed MEDIUM, uncapped, 30 cycles/600 s per run. Android uses the existing API 35 emulator with the same AVD, AUTO, 12 cycles/120 s per leg. Use two order-balanced pairs per platform, OFF/ON then ON/OFF. Publish each raw leg and the arithmetic mean of the two signed percentage changes as the order-balanced estimate. Keep the prior single-pair gates visible. Bound optimization to two candidates within the recorder, journal, logger and Nitro adapter; do not change graphics fidelity or the scenario to obtain a pass. Evaluate privacy and retention separately.

## Findings and implementation

The instrumented Linux software-renderer runs each used the same synthetic seed, MEDIUM profile, 540 × 960 viewport, 12 race/Builder/garage cycles and 120-second target. The panel stayed closed. The probes timed method bodies and mutex acquisition in disposable copies. The first probe overlapped a synthetic fixture capture. Compare costs per operation here. The separate uninstrumented crossover measures frame times.

| Hot path | 1.0 at 6f8de20 | 1.1 at 00cb528 |
| --- | ---: | ---: |
| Main-thread admission, calls / total / worst | 330 / 31,115 µs / 1,322 µs | 407 / 1,193 µs / 46 µs |
| JSON encoding | 29,615 µs inside admission | 12,433 µs across 63 batches, including barriers |
| Log queue drains / total | 314 / 6,437 µs | 1 / 19 µs |
| Logger mutex acquisition / total / worst | 314 / 437 µs / 121 µs | 1 / 1 µs / 1 µs |
| Normal logger messages / total | 26 / 60 µs | 26 / 66 µs |
| Diagnostic samples / total | 97 / 18,876 µs | 159 / 19,359 µs |
| Nitro context calls / total | 97 / 3,545 µs | 159 / 5,774 µs |
| File append / flush | 4,679 µs writing 44 batches, 12,971 µs inside flush | 6,947 µs writing 63 batches, 894 µs in two synchronous flush calls |

These timings overlap. The main observed saving is the removal of row-by-row JSON encoding from the driving thread. Empty queue polling, per-frame timing bookkeeping, temporary empty arrays and duplicate UTF-8 conversions were also removed. No allocator stack trace was taken. Normal logger callbacks used little time. Timers keep collecting through pauses. Scene edges still sample immediately. The adapter reads the current scene, camera and cached stock identifiers directly. The diagnostic UI enters the tree on demand. Studio's listeners exist only for a live Studio in a recording build.

A bounded FIFO submits a single batch at a time to Godot's worker pool. Error, background, incident-marking and shutdown paths join it and flush newer records in sequence. A short write rolls back to its prior file boundary, then queues the uncommitted suffix ahead of subsequent rows. The bounds, severity handling and explicit attachments remain the 1.0 contract. Two new tests cover ordering across a worker/barrier and retry after an unwritable batch. The operating-system file-size-limit test still exercises real short writes.

## Replay Studio and Recovery

The Studio registers its live instance after building its controls, including when hosted by the hidden Library or the held results scene. The paused toolbar has a REPORT BUG action. During playback, hold the lower-left corner for 650 ms, press F8 or use the left shoulder button. The clock and audio pause during review. Closing the review restores playback. Upper-corner Studio gestures retain their functions.

The ZIP adds an allowlisted `replay` object with actual wire version, clock seconds, playback speed, resolved camera and requested mode, original and displayed catalog vehicle IDs, season, time-of-day preset, effect visibility, smoke/skid frame flags, cloud state, lamp bits and reversing. QA69 has no season selection and returns null. The reader records the wire version after validating the take. Live base takes use the QA69 writer's v2. The adapter also accepts the effective car and season through `BlackBox.set_replay_presentation(studio, id, season)`. Studio 2.1 supplies the effective car through its stage and the recorded season through conditions metadata. Reports omit the recording, title, filename, frames and cosmetic settings.

Reset Camera returns the player to AUTO or resets its manual orbit around the vehicle. Safe Graphics rebinds the Studio's lighting at LOW, including a borrowed race venue, with the requested quality saved separately. Reload constructs another Studio scene over the same in-memory take, preserves the results/library return path and restores the previous host on exit. Recovery saves a verified incident before each confirmed action.

The stock Godot Android activity implements `onGodotRestartRequested` on the UI thread via ProcessPhoenix. In the same engine tag, `OS.set_restart_on_exit` requests a new instance through the host's optional creation callback. The stock host returns −1 for that new-instance request. The Android test exercises the Recovery confirmation and checks that the relaunched app sees a different OS PID, a different session and the verified pre-restart ZIP. Only the boolean results enter its evidence. Close Game to Relaunch provides launcher instructions on every supported platform. [Pinned GodotActivity](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/GodotActivity.kt) · [Godot host](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/java/lib/src/main/java/org/godotengine/godot/GodotHost.java)

## Shared interfaces and checks

- PR #135 at `ddb7e00bc4aa` passed its actual Quick Panel test on a disposable combined tree. Its gesture, graphics, Black Box routing, audition, pause and teardown assertions ran. The two trees combined without conflicts at that check. [Quick Panel](https://github.com/karllondor/Nitro-Wheelz-/pull/135)
- PR #140 appeared during this review. The adapter adopts its existing paused report control, reads its actual swapped vehicle and checks the recorded seasonal enum. Both entry points, real Car Swap, clock hold, profile, camera, reload and private recording checks passed on a disposable combined tree with `95113243b231`. The dry merge reported overlap only in the three shared status documents. The Studio owner was asked to stamp the selected v3/v4 version on newly written live Winter takes during integration. [Scope request](https://github.com/karllondor/Nitro-Wheelz-/pull/140#issuecomment-7498358065) · [Compatibility result](https://github.com/karllondor/Nitro-Wheelz-/pull/140#issuecomment-7498438768)
- The dedicated Linux storage/privacy suite passed real SIGKILL with a truncated final line, reopening a previous ZIP, CRC and payload-digest verification, write failure/rollback, reserved private values and player-save byte preservation. The replay test independently checked every archive member for private replay data.
- The first Studio toolbar capture exposed a small system font and failed the existing compact-button face check. The paused action now uses Studio's own face states and touch dimensions. The existing transport suite subsequently passed its button, seeking, editing, save and 60-second director assertions. Its local headless process reported one ObjectDB instance at exit.
- No official branch integration took place. Game version remains 0.1.69/code 69. The renderer incident on the owner's handset requires a physical reproduction and manual sharing of a local report.

The dependent branches advanced during testing. Their latest observed runtime checks passed again against the game tree in `b9a74e6561dd`: Quick Panel `c11b0a6a166e` ran its own in-race test. Replay Studio `48420c44e072` exercised the Black Box test with its actual swapped car. Both were isolated QA trees. Only the feature branches' authors or the coordinator can integrate them.

## Physical acceptance package

Normal launcher, separate package `com.karllondor.nitrowheelz.lab.blackbox`, arm64-v8a and x86_64, v0.1.69 / code 69. The build stamp inside the APK is `4530b0fa93482aa69853a3954d27a523f9b4359a`. The 152,711,547-byte APK has SHA-256 `a713d8dc5f330bcb144256bdd472510cbecec84eb56bd477aea3dcae979a9930`. The signing certificate matches the prior LAB. Its installable file is linked in the originating task.

1. Drive on the physical Android handset, trigger the observed graphics problem, pause and tap **REPORT BUG**. Choose screenshot inclusion in the review and export to local Downloads. Open the exported ZIP in Files and share it manually if desired.
2. Open a replay in portrait. Try the paused report button, then the lower-left hold while playing. Check timestamp, speed, camera, original vehicle and effects in the ZIP. Return to playback and use Recovery for camera, profile and reload.
3. Background and reopen the app. After an abrupt termination, inspect the previous session and its retained reports. On supported Android 15 hosts check the confirmed process restart and the saved ZIP on return.
4. Record the APK digest, physical renderer, observed frame-time comparison and privacy/export result in #130. The desktop and emulator results have separate evidence below.

## Dev Log

Five new full-size portrait stills and an original 1080 × 1920, 100-frame, 15 fps Movie Maker source document the synthetic Replay Studio flow. The first typography attempt is retained. The movie used a temporary logical-viewport override and muted PCM master. Every new Drive object matched the local SHA-256, size and expected folder. The movie's final open scene emitted the engine's shutdown warning (five ObjectDB instances, two resources). The source AVI decoded successfully and nine spaced frames were inspected. The Dev Log contains only synthetic game material. [Collector PR #132](https://github.com/karllondor/Nitro-Wheelz-/pull/132) · [Versioned manifest](https://github.com/karllondor/Nitro-Wheelz-/blob/agent/astra/issue-130-dev-log/docs/content-events/2026-12-07/task-130/b9a74e6561dd7aa1e792834459446a7ab9d61d27/v003/manifest.json)

## Validation history

The initial extended launcher and three short checks used a fresh AVD with the endurance app started first and cleared after installation. The three short jobs reached their runner timeouts without a result. Each independently verified native Files export, Sharesheet, process restart and preservation of the ZIP. The first downloaded native artifact matched SHA-256 `1b627e6b75a7e141cc6517a54eb3aa18a655914081bcb91c36f4ab4deedce3cb`. Its job conclusion is failure. After moving the native picker first, preparing wake/keyguard/immersive setup before measurement and restoring the established short-fixture launch path, the short endurance passed. Those changes were bundled, so they do not isolate a single Android cause. A bounded startup/result wait and package-scoped failure evidence distinguish future fixture stalls. [Initial short run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47935136107) · [Passing short run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47937799960)

The Linux full suite at the first implementation found `task01d_image_quality_test` observing a difference of one live object across 200 viewport apply/restore operations (1827 → 1828). The first writer allocated a RefCounted batch for each flush and retained it until the next join. Candidate 2, `4530b0fa93482aa69853a3954d27a523f9b4359a`, allocates one batch at session start and swaps two producer/writer buffers at a completed barrier. The unchanged render-quality regression passed three consecutive focused runs. The short-write, ordering, retry, privacy and real-kill tests passed again. Matched Android legs use a fresh install of the dedicated test package, preserving the known first-launch path for each control. Final experiments use the same seed, timing, graphics settings and recorder instruments. [Final extended run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47941399570)

On the first writer implementation the two Linux pairs gave −3.60% and −0.12% median-FPS loss, and −6.64% and −1.67% p95 change, respectively. The balanced estimates were −1.86% and −4.16%, with both growth checks within budget. Negative values are observed run-to-run differences. The full-suite object-count failure still required the second candidate. This first crossover used the same driving collector throughout. Replay-only edits, headless work and the APK build overlapped parts of the run on separate CPU affinities. For the final crossover, the entire game is pinned to a Git archive of the production revision.

The final handset APK and the 1.0 LAB have identical manifest permission lists (`INTERNET` for existing game networking and `VIBRATE`). No storage, device-identity or system-log permission was added. The API 35 document export test verified a 3,391-byte public ZIP identical to its private counterpart (SHA-256 `94368edb41b28a2f8998f4fd60a8da4c321a878be3e7490429be38656997e4fa`).
