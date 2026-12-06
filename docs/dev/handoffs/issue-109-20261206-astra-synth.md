# Issue 109 · independent engine synthesis experiment

The owner assigned experiment/astra-engine-synth for an A/B against f6e2c46458d776f8ccf4948e7adb5857ec16a31c. This checkout started at that commit. PR 123 pointed to the same commit at the start. The other open audio proposals include PRs 125 and 127. All changes here belong to the isolated experiment.

## CONTENT_PLAN

A driver should hear individual combustions and the transition from cranking to a self-sustaining engine. Render the frozen source, pulse-only experiment and complete voice with identical controls for KITSUNE and KAIJU. Preserve the raw WAVs and create short, level-matched blind clips. Record the limits of offline rendering and the device used for each performance result.

The canonical media workflow is version 2.1 at main commit 3582a3e3307eaa48db19a7dd3d1ab9b8fb166835. The connected Karllondor Drive account created the experiment folder under 01_STORIES. [Private media folder](https://drive.google.com/drive/folders/1bQZs-G9Qu4oKrxj57LIs7y5l7TsOad5Z)

## Candidate and evidence

Codex (GPT-6, exact serving variant unknown), Godot 4.7.2.stable.official.ed1daf0bf, Linux x86_64. The candidate DSP commit is `f757ddd083dda0d8c23782f1282df589c67dd7f7`. The source-only checkpoint is `84819d1535e003b44db5b5df02d8ab47de26a0ab`. Later documentation and evidence commits identify this code directly. PR 123 and the frozen baseline resolve to the same SHA at handoff.

The branch defaults to the candidate in the garage and race. Run `godot --path game` or pass `-- --baseline-engine` to select the legacy voice on the same branch. Select KITSUNE or KAIJU. Developer → Audio Benchmark exercises the selected voice. The original generator, profile JSON, driving scripts and existing regression fingerprints retain their base bytes.

Pressure events have finite independently parameterized shapes, fractional timing, and a separate valve or port opening marker. The starter integrates compression, shaft inertia, motor torque, friction and expansion work. Brush and tooth contact forces excite broad mechanical modes. The map from throttle to the car and the multiplayer state machine come from the game.

144 stereo PCM16 WAVs cover three variants, three seeds, two cars and eight control traces. Re-rendering reproduced every WAV hash. The test matrix includes pulse overlap and bank order, control gating in the race, raw throttle response through the direct synth API, startup transitions, clipping, restart, ENet loopback and frozen golden tests. The protected asset registry passed the check against origin/main. Android device audio, physical two-device LAN, subjective listening and a complete higher-sample-rate synth are NOT RUN. The existing half-rate muffler has measurable images at idle. The owner selects a voice after phone listening, then measures handset cost and underruns before deployment.

[Run and reproduce](../../review/issue-109/03_engine_synth/astra/README.md) · [Checks](../../review/issue-109/03_engine_synth/astra/checks.json) · [Listening](../../review/issue-109/03_engine_synth/astra/LISTEN.md) · [Dev Log](../../review/issue-109/03_engine_synth/astra/STORY.md)

## CONTENT_STATUS

READY_FOR_EDIT. The private story folder contains 16 directly playable blind comparisons, the original WAV archives for all three stages, and the retained tuning trials. All 23 media deliveries passed size, name, parent and Drive SHA-256 verification. Git stores the source, run metadata and handoff. The owner has not supplied a listening verdict on this version. [Verified Drive file IDs](../../review/issue-109/03_engine_synth/astra/media-manifest.json)

The full pinned Godot driver passed 102 named steps and the two-process network runs on Linux. All 30 steps begun before the final acoustic adjustment were repeated on the final DSP. Nine Python tests, the protected-base asset check and the large-file preflight passed. Godot emitted ObjectDB warnings during shutdown in several headless tests. The complete suite exited successfully. [Repository checks](../../review/issue-109/03_engine_synth/astra/checks.json)
