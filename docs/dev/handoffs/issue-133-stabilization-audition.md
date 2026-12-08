# Five-engine audition · stabilization

Codex GPT-6.2-sol · Godot 4.7.2. Candidate runtime `c770549a315138e32054ac06124581fbeec10e87` on the existing `agent/developer-quick-panel` branch. Its Black Box parent is `da670ba4401c58765cf4692ba8b2637d8bcbe3c0`. Performance acceptance remains tracked in #130.

| Choice in the panel | Pinned voice |
| --- | --- |
| STOCK, initial voice in a normal race | QA69 `634836da509bf833c24d3d9f1f8c7696a07d659c` |
| OPUS 2.0 | #135 port of `9bd0239a84ae660ff0610a4c9e389fc11332976d` |
| ASTRA 2.0 | #135 port of `380ad1188ee9503a45883a572508f2ed7622c9bc` |
| OPUS 2.1 | #151 `a51b82d549f30134444a9863d5de83ea38e5d62d` |
| ASTRA 2.1 | #147 `cd51026695c54be4522fac67c42fcf056f7b1109` |

Only the independent engine sources and required integration checks came from the two 2.1 contributions. The established race scene, mixer, gesture and Quick Panel own the unified entry. Select **AUDIO** after holding the upper-right corner for 800 ms, pressing F9 or holding the right stick. The five buttons select the voice during driving. ACOUSTIC shares the STOCK operating point on LIVE and PLAY TRACE. DYNAMICS feeds the variants the same raw inputs and allows their own drivetrain state. Both 2.1 variants receive road speed, pedal, brake and traction data. ASTRA also receives the real gear and torque interruption when available. New traces append the telemetry after the existing columns. Legacy traces fall back to their available data. Audio never controls the vehicle. The original single generator, production fill policy and switch ramps are used. STOCK remains the default for every new race until Owner PASS.

Linux tests passed the original panel/three-contact test, the five-voice live/trace/startup check, both OPUS 2.1 component suites and the existing audio and Black Box routing tests exercised by the panel. The test-derived masters are distinct across voices and repeat byte-for-byte with a different mixer pull size. The 120-switch panel trial measured zero live object growth and +258,576 allocator bytes in one run. The focused five-voice check reported one ObjectDB instance at process exit. A separate disposable autoload drove the ordinary game SceneTree through F9 and switched all five live voices in one uninterrupted KAIJU run. Natural physics advanced through 40.1, 54.7, 68.4, 80.9 and 92.3 km/h. The race, vehicle and mixer retained their identity. Physical Android audio, audio latency on a handset, A/B preference and Owner PASS are outstanding.

The signed side-by-side LAB exports the normal launcher with `com.karllondor.nitrowheelz.lab.blackbox` and version `0.1.69` / code 69. SHA-256 `bc67fb7971a8e81b05bf73943338fad9541002ef697b49b8bc22d6aebbe3199f`. The installable artifact is attached in the originating task. To compare while driving, choose the same car, track and sound level before each take. Both comparison modes and all five voices can be tried without leaving the run.

WORKFLOW_REF `main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835`, workflow 2.1. CONTENT_PLAN uses the earlier three-voice evidence and a new common synthetic five-second trace from the exact runtime. CONTENT_STATUS **READY_FOR_EDIT**. Five WAV files were checked against the actual private Drive hashes, byte sizes and parent. BRAKI includes physical Android listening and Owner PASS. [STORY and MANIFEST](https://github.com/karllondor/Nitro-Wheelz-/tree/agent/astra/issue-130-dev-log/docs/content-events/2026-12-08/task-133/c770549a315138e32054ac06124581fbeec10e87/v001) · [DRIVE](https://drive.google.com/drive/folders/1eJ8MC4w7CPaOhNjtJM-ACjirPBvGX-8k)
