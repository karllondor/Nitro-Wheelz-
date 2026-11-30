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

## Owner QA

[Combined owner checklist](../owner-qa/v0.1.63.md). The local results cover software rendering, synthetic inputs, loopback and source-level save migration. Physical Android upgrade, handset controls, paired Wi-Fi/hotspot, GPU performance, listening, Windows and other browsers are pending.
