# Nitro Wheelz v0.1.63 unified QA

- **Branch** `integration/v0163-unified-qa`
- **Base** `qa-channel` at `ff2926944f0d76a8df63368ef9394c743e6846b8` (v0.1.62)
- **Validated code commit** `a2a46c7511e3addbf738a8d80fe1a8e5f011458b`. The candidate commit adds version and handoff metadata.
- **Tools** Godot `4.7.2.stable.official.ed1daf0bf` on Debian 13 x86-64. Render captures use Xorg dummy and Mesa llvmpipe. Browser checks use headless Chromium 156 with SwiftShader.
- **Agent** One Codex agent. The session identifies the GPT-6 family. The requested variant and effort were GPT-6.2 Sol and High. The served variant, actual effort and token usage were unavailable.

## Source history

| Order | Source | Verified tip |
| --- | --- | --- |
| 1 | Environment | `044e2c138a72fa53eb8ed085d608832da17e0e2e` |
| 2 | Rendering | `8d40d338d82c853c8f7b65b64d9260af4533525e` |
| 3 | Audio | `f6d6b6808813268fc13920f603b28cd8f6c58cbf` |
| 4 | Camera and tyre marks, including Task 05B | `6f8583b36ecf9b41db126cf37981fa9e622eef7b` |
| 5 | Desktop UI | `bd0762e58ea6c70bc4a46c184106f8746b20b985` |

The two merge conflicts were in the shared runner list. Both resolutions kept every incoming registration. Race audio now calls the integrated activation and tyre-slip APIs directly. The render menu still stores legacy indices 0–4 in `developer/shadow_quality`. The new profiles occupy indices 5–9. The retaining wall preference uses `developer/retaining_walls` and applies at the next terrain build.

## Terrain geometry

| Generated loop | Retaining wall triangles ALL / ESSENTIAL / OFF | Road clearance in OFF, sampled to 90% of road half-width | Bridge decks and piers, all modes |
| --- | ---: | ---: | ---: |
| Touge seed 2 | 1,168 / 412 / 0 | ≥0.24 m | 343 m / 14 |
| Forest seed 1 | 652 / 344 / 0 | ≥0.25 m | 404 m / 16 |
| Sakura seed 3 | 224 / 108 / 0 | ≥0.27 m | 140 m / 6 |

The separate vegetation pass removed 27,512 crown and blob-shadow triangles across four matched seed comparisons. Tree instances in ALL / ESSENTIAL / OFF were 2,748 / 2,748 / 2,749 on Touge, 3,699 / 3,699 / 3,699 in Forest and 2,738 / 2,738 / 2,738 in Sakura. The Irish coastal fixture retained 313 m of cliff wall in OFF. The generated open-route test checked road arrival, finish and end-cap collisions with OFF loaded through the saved Developer option. The separate whole-body barrier test passed 336 nose-first and tail-first impacts.

## Web audio

The two no-threads Web exports used the same game and the Task 04 output tap. The setting under test changed from 50 ms to 150 ms. The AudioWorklet measured silent output quanta during five seconds per load level.

| Added main-thread work per frame | Effective avg frame time, 50 / 150 ms | Silent output, 50 / 150 ms |
| ---: | ---: | ---: |
| 0 ms | 16.7 / 16.7 ms | 0.0% / 0.0% |
| 30 ms | 33.7 / 36.2 ms | 29.5% / 0.0% |
| 60 ms | 64.5 / 73.7 ms | 62.9% / 0.6% |
| 100 ms | 103.7 / 111.6 ms | 77.3% / 14.2% |

The candidate keeps 150 ms on Web. Godot reported an effective Web driver buffer of 186 ms versus 46 ms in this Chromium run. The larger buffer improves continuity and can delay audible responses, including music and UI audio. Input-to-speaker response and listening acceptance are pending. The async Fuji scene test verified that pause and resume during loading leave the engine inactive until the track is ready. Seven synth digests matched v0.1.62.

## Upgrade preservation

A separate v0.1.62 checkout wrote a custom Fuji track, two runs, a profile, a white Lada selection, audio levels and a cyan accent, and legacy SOFT + 4096. The candidate reopened the same track ID and showed the saved 24,000-point best. The Player Card read a 65.00 s best time and three stars. SHA-256 checks matched for all six fixture files after the candidate loaded them.

## Validation

| Check | Result |
| --- | --- |
| Registered Godot suite | PASS for the editor import and all 81 specs, across the initial run and resumed groups. Every group used isolated XDG directories. |
| ENet loopback | PASS for scored rounds and rematches, shared Park resets, and damage and service. |
| Python and protected assets | PASS for eight repository tests, 14 release-channel tests, and the project gate against both the QA base and `origin/main`. |
| Rendering | PASS for legacy and new profiles, AUTO fallback, viewport restoration, vehicle lamps, tree shadow casters and the wind material. Native software captures show legacy SOFT + 4096 and MEDIUM in all three cameras. A dedicated CHASE CLOSE rerun completed both daylight presets. |
| Camera, rubber and UI | PASS for three-view cycling, saved preference, pause and retry, painted slopes, Park paving, 0.30 m width, 0.45 strength, 15% feather per edge and geometry cleanup. The stress test capped marks at 15 chunks and 1,440 triangles. Desktop/Web layouts passed at 11 HUD sizes and six menu sizes. |
| Chromium Web export | Welcome, race setup, live race and the three-view mouse cycle verified at 800 × 600. The extended check reached the software-rendering timeout before browser keyboard and pause could be verified. Those actions passed in the Godot scene tests. |

The first watchdog stopped the barrier-body, procedural-world and desktop layout cases before their verdicts. Each passed on retry with a 150-second watchdog. The track-details test also referenced the retired skid mesh. It passed after switching to generated ribbons and checking their submitted attributes. The first MEDIUM capture reached its deadline after 17 of 18 files. The focused CHASE CLOSE repeat completed. Some headless exits printed ObjectDB cleanup warnings. Task 05B previously identified an audio generator playback reference in one such run.

[Validation log](evidence/v0163-task06/validation.txt) · [Camera and rubber captures](evidence/v0163-task06/tyre-ribbons.jpg) · [Touge render A/B](evidence/v0163-task06/touge-render-quality.jpg) · [Close-camera renderer data](evidence/v0163-task06/render-close.json) · [Desktop and Chromium UI](evidence/v0163-task06/desktop-web-ui.jpg).

## Task 06B exported-runtime validation (recovery)

Task 06B finished the validation hotfix that a previous agent started and could not push. That session's local edits were not in GitHub and were not assumed. Everything below was re-verified from the CI artifacts and the real exported builds.

- **Candidate validated** Validator commit `aae11baaa5d6e6db1761bb16b15333de7f8dd057` on top of `61d36687ed0572a57387466704bf9db5b22bb1e1`. Hosted CI passed on the following handoff commit `c24900c476f3345ae77487712800a955d688d469`; this note is committed after that. Only Python validators, one workflow line, the new validator test and this evidence changed. No game code, assets, version metadata, channels or signing changed.
- **Agent** One Claude agent, no subagents. The model and effort are in the session report. Token usage was not available.
- **Tools** Godot `4.7.2.stable.official.ed1daf0bf` exported builds. Tesseract 5.3.4 (the Ubuntu 24.04 package used by CI), Pillow 13.0.0, Playwright 1.65.2 with Google Chrome for Testing 158.0.8127.36 (software WebGL2), Xvfb 1280x720.
- **Binaries under test** The Linux and Web artifacts that CI exported from `61d3668` (run 46529613651 artifact 15431925562, run 46529613589 artifact 15433402200). Their `SHA256SUMS.txt` verified before use. The application is unchanged, so they are identical to what the workflows rebuild. They were reused rather than re-exported.

### Confirmed root causes

1. **OCR polarity.** The failure screenshots of both retries show the game already on YOUR RACE. The legacy matcher binarised white text on black and scaled it, which tesseract read as `YGUR RACE`. The unchanged validator reproduced `YOUR RACE -> []` on the CI screenshots locally. Dark-on-white input reads `YOUR RACE` in every scale and threshold tried.
2. **Stale PR #36 interaction assumptions.** The old CAMERA and PAUSE arithmetic still lands inside the buttons at 1280x720, but only by coincidence of the retired layout. At 800x600 the old CAMERA click (x 711) lands on PAUSE (x 694-786), so the Web narrow-canvas step would have opened the pause menu instead of changing the camera. The harness also cycled two cameras where the game has three. The lighting rows were clicked at fixed coordinates computed for a 792 px wide menu (DAWN at 356, 616). The current menu is 435 px wide, spans y 128-592 and is centred, so those clicks miss it entirely.
3. **Dropped first clicks.** A press without a prior hover, or sent while a software frame is still drawing, is sometimes ignored. The harness had no retry after a navigation click.
4. **Tesseract oversubscription.** Its OpenMP threads competed with the software-rendered browser. In one Web run a 30 s OCR call timed out.

No application defect was found or changed.

### Harness changes

- **Matching stays exact.** Words must be read as the target text, consecutively on one OCR line. Seven preprocessing variants run (1x, 2x and 3x scale, inverted polarity, plain and bright-text thresholds, three page modes). A label is accepted only when at least two variants read it at the same place and they outnumber the variants that read different words in that box; three agreeing and no dissent stops early. A first version accepted the first variant that matched and let a threshold turn a G into an O (`YGUR RACE` passed in a negative control). Consensus fixed that.
- **Layout.** CAMERA and PAUSE are clicked at the centre of rectangles computed from the current `desktop_metrics` (a port, guarded by a test against `hud_style.gd`). When the label is legible it must lie inside that rectangle. The measured rectangles match the live frame.
- **Cameras.** Mouse CAMERA and keyboard C run the full TOP-DOWN, CHASE, CHASE CLOSE cycle, twice. Each step must change the view, the loop must return to the original top-down framing, and CHASE must differ from CHASE CLOSE. On Linux the game's saved camera mode is read from the isolated profile after every step, which proves the index without calling any game method. Both mouse and C persist. The 800x600 Web check now continues the cycle with a second click (previously one click was all that was asserted).
- **Pause menu.** The VEHICLE LIGHTS and TIME OF DAY rows are found from their headings and each option from its own label. The clicked option must then show the accent fill and the previous one must lose it. This replaces fixed coordinates and adds a selection check that did not exist.
- **Pointer.** Hover, settle, press, release on both drivers. PAUSE, RESUME and every menu navigation retry until the destination text is on screen.
- **Added coverage.** A race pause and resume before the restart, and an explicit main-menu capture. Nothing was removed, and no threshold was changed: throttle, camera, preset, headlight-gain (80 px) and brake-lamp (+8.0 red excess in both clusters) assertions are unchanged.
- **Isolation.** The Linux run uses a temporary `XDG_DATA_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME`.
- **Negative controls.** `tools/test_qa_runtime_ocr.py` (10 tests) renders Exo 2 text and rejects `YGUR RACE`, `YOUR RACING`, `YOUR RACER`, `TOUR RACE`, a partial or reordered label, a blank screen and a different screen. It accepts the exact heading and the light text of a selected accent button, and it checks the layout port against the numbers in `hud_style.gd`. The desktop export job runs it before the runtime check. It is not in the Foundation job because that job has no Pillow or tesseract.

### Results

| Check | Result |
| --- | --- |
| Linux shipped binary, X11 pointer and keyboard, `tools/qa_linux_runtime.py` under `xvfb-run -s "-screen 0 1280x720x24"` | PASS in 4 m 57 s. No script errors in the engine log. Throttle delta 23.1, camera deltas 16.9 / 12.2 / 14.9, preset deltas 53.5 / 36.3 / 27.5, night beam gain 15,487 px, rear lamp red excess 49.5/48.9 released against 143-163 braking. |
| Web shipped export, Chrome with software WebGL2, `tools/qa_web_browser.py` | PASS in 9 m 14 s. No page errors or fatal console lines. Throttle delta 18.7, camera deltas 16.9 / 12.9 / 14.8, preset deltas 53.5 / 36.3 / 27.5, beam gain 15,466 px, 800x600 camera deltas 15.2 / 29.7, rear lamp red excess 49.4/50.9 against 142-145. The browser renders at about 3 fps in this software setup. |
| Sequence covered on both | Welcome and driver name, main menu, YOUR RACE, race start, keyboard throttle, race pause and resume, restart, return to the menu, Park free drive, mouse CAMERA, TOP-DOWN, CHASE and CHASE CLOSE, keyboard C, Escape pause, DAWN, DAY, GOLDEN HOUR, NIGHT, headlights AUTO, ON and OFF, daylight brake and handbrake lamps. |
| Validator unit tests | `tools/test_qa_runtime_ocr.py` 10 of 10. The repository tests 8 of 8 and the release-channel tests 14 of 14 pass. |
| Protected art and project gate | PASS against `origin/qa-channel` and `origin/main`. No large files. |
| Godot regression | NOT RUN. No game code, scene, asset or setting changed, so no focused Godot test applies. |

The evidence is in `evidence/v0163-task06b/`: the CI failure screenshot, contact sheets of the Linux and Web sequences, both summaries, the Linux engine log and the Web console.

### Remaining limitations

- Hosted-runner proof: on PR #82 at `c24900c476f3345ae77487712800a955d688d469`, Native desktop builds ([run 46548560578](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46548560578)) passed, including the validator tests and a 6 m 12 s Linux runtime step. Playable Web preview ([run 46548560617](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46548560617)) passed with an 11 m 58 s Web runtime step. Foundation checks, Godot pinned import and smoke, and the Android debug build also passed. The hosted Web step is the slowest part of the job: about 12 minutes of a 25 minute limit.
- Camera identity on Web is inferred from pairwise pixel change (the saved mode lives in browser storage). Linux additionally checks the saved index.
- The Web run is slow (9 minutes at 3 fps). It fits the 25 minute job limit with about 1.5 minutes of setup, but a much slower runner could approach it.
- OCR reads shipped labels, so a label rename needs a harness update. Windows, macOS, a real GPU and a handset are still not covered by these checks.

## Owner QA

[Combined owner checklist](../owner-qa/v0.1.63.md). The local results cover software rendering, synthetic inputs, loopback and source-level save migration. Physical Android upgrade, handset controls, paired Wi-Fi/hotspot, GPU performance, listening, Windows and other browsers are pending.
