# REF LAB 1.5 — the stutter on Warsaw and Mondello (#164)

**Date:** 2026-12-15 · **Build:** REF LAB 1.5, versionCode 6 · **Drive:** `01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-5` (https://drive.google.com/drive/folders/1KEcYaOt_YfMixIVRgXn6Nbgb9HiUPi1i)

| beat | what happened | evidence |
|---|---|---|
| Before | On the phone, Warsaw and Mondello ran "frame by frame". The track cards looked "scratched by a chicken". An outer zone stuck out past the kerb, and corner zones covered only the entry. | `hub-cards-1-4`, `zones-warsaw-oz5-1-4`, `zones-warsaw-oz1-1-4` |
| Measure | A headless drive probe timed every tick. The recorder's wall-clearance search (48 rays × 10 body points, every tick) cost 2.3–4.7 ms per tick on the two shared-asphalt tracks, with spikes up to 167 ms. Other tracks: 0.1 ms. Render load (draw calls, primitives) was the same on all tracks. | `ref_lab_1_5/clearance_sweep.txt`, `perf_before_1_4.json` |
| Attempt 1 | Searched the probes in order of a lower bound, without changing the result: only 2.5× faster. Not enough for a phone. | — |
| After | The union boundary is stored once, as the same pieces that draw kerbs and walls. Clearance is now a few segment distances: about 0.1 ms per tick. The contact flag is identical in 20 000 poses. Warsaw and Mondello now cost less per frame than the other tracks. Cards draw one smooth road line. Zones are drawn only along real kerbs and run through the whole corner. | `hub-cards-1-5`, `zones-warsaw-oz5-1-5`, `zones-warsaw-oz1-1-5`, `perf_after_1_5.json` |

Not shown: no phone video. Only the owner's phone can show that the stutter is gone (NOT RUN).
