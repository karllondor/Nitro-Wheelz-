# NITRO REFERENCE DRIFT PACK — REF LAB 1.5 (versionCode 6, 2026-12-15)

REF LAB 1.5 is 1.4 (versionCode 5) plus fixes for three items from the owner's phone check of 1.4 (#164, 2026-12-15). It uses the same package `com.karllondor.nitrowheelz.lab.ref` and the same signer, so it installs as an update. QA70, STABLE and main are not changed.

Owner's words:
- „Jak tu dojezdzam to tak przycina że idzie klatka po klatce… To samo na Mondello… Wszędzie przycina”
- „Poprawa wygląd tych nabazgranych lini jako map tras”
- „ta żona wystaje z poza tarki… żony na zakręcie to powinny być na całej długości zakrętu a nie na początku”

## 1. Stutter on Warsaw and Mondello (frame-by-frame)

### Cause (measured, not guessed)

`tools/track_intel/perf/perf_probe.gd` drives every hub track headless at 120 Hz with the LAB scripted test driver. It times each frame and the per-tick track queries at the car's real pose.

- **The recorder's per-tick wall-clearance search is the cause.** It runs every tick, even with the recorder off, because the live score needs the contact flag.
  - Since 1.3, on the two shared-asphalt tracks it ran the exact "true depth" search (48 sphere-traced rays up to 6 m) for each of the 10 body probes.
  - That cost 2.2–4.7 ms per tick on this desktop CPU (`clearance_sweep.txt`, 2000 random poses per track), with spikes of 13–167 ms.
  - On the five single-pass tracks the same query costs 0.10–0.12 ms.
  - A phone runs GDScript several times slower than this desktop, so the 8.3 ms physics tick (120 Hz) could not keep up. Godot then runs several physics steps per frame, which shows as "klatka po klatce".
- **The spikes came from long sphere-tracing steps.** The search steps through cells that `union_sdn` reports as "deeper than 3 m". Those steps can also jump over a boundary, so the old value was sometimes too large (up to 0.9 m too large, measured).
- **Rendering is not what makes these two tracks different.** A rendered run (xvfb, opengl3) gives these per-frame figures:

  | track | draw calls (p50) | primitives | objects |
  |---|---|---|---|
  | Mondello | 207 | 122k | ~1000 |
  | Vallelunga | 170 | 188k | ~1000 |
  | Jarama | 169 | 172k | ~1000 |
  | Ahvenisto | 167 | 177k | ~1000 |

  These are comparable. The run was stopped after five tracks: Vallelunga, Jarama, Mondello 1.4, Mondello 1.1 and Ahvenisto.

### Fix

**Union boundary.** When the track is built, the union boundary is stored as straight pieces in a 2 m grid (`nti_reference_track._u_boundary_build`). The pieces come from three sources:
- the same visible-edge intervals that draw the edge lines, kerbs and walls (now cached: `u_edge_intervals`);
- the junction-nose arcs;
- the open-route end lines.

It takes about 20 ms to build and holds about 1100–1450 pieces.

**New clearance query.** `wall_clearance_min(points)` measures, inside the asphalt, the distance to those pieces. Points outside the asphalt, points deeper than 6 m and the single-pass tracks give the same value as before. The race car's own collision (`resolve_body`, `_u_resolve_wall`) is not touched, so the driving is identical to 1.4.

**Accuracy.** `clearance_sweep.gd` checks 20 000 poses: all hub tracks plus the kept 1.1 / 1.3 files.
- The contact flag (≤ 0.03 m) is identical in every pose.
- Where the values differ by more than 1 cm, they were checked against a slow referee: 3600 rays on the exact union with no deep-cell shortcut. The 1.5 value is within 2.5 cm of the referee.
- The remaining ≤ 2 cm comes from the drawn edge polyline versus the capsule edge on curves.
- In most of these cases the 1.4 value was the wrong one (an overshoot).

**Cost per tick (desktop, 10 probes), from `clearance_sweep.txt`.** Mean, with the maximum in brackets:

| track | 1.4 | 1.5 |
|---|---|---|
| Warsaw 1.4 | 4.66 ms (167 ms) | 0.123 ms (1.3 ms) |
| Warsaw 1.3 / 1.1 files | 2.90 / 3.00 ms (18 / 28 ms) | 0.098 / 0.094 ms (1.7 / 0.7 ms) |
| Mondello 1.4 | 2.44 ms (23 ms) | 0.082 ms (1.3 ms) |
| Mondello 1.1 file | 2.26 ms (13 ms) | 0.077 ms (0.5 ms) |
| single-pass tracks | 0.10–0.12 ms | unchanged code path |

**Frame time while driving.** Desktop, headless, 120 Hz, LAB scripted driver on the centre line. The 1.4 figures are from a 20 s run (`perf_before_1_4.json`), the 1.5 figures from a 40 s run (`perf_after_1_5.json`). The recorder is on in both. Frame times are p50 / p99 in ms; the recorder clearance is the mean per tick.

| track | frame 1.4 | frame 1.5 | recorder clearance 1.4 method | recorder clearance 1.5 | contact flag flips |
|---|---|---|---|---|---|
| Warsaw 1.4 | 1.97 / 6.38 | 1.37 / 4.70 | 0.70 | 0.018 | 0 |
| Warsaw 1.1 file | 2.05 / 6.83 | 1.36 / 5.88 | 0.75 | 0.021 | 0 |
| Warsaw 1.3 file | 1.86 / 5.99 | 1.37 / 5.03 | 0.71 | 0.019 | 0 |
| Mondello 1.4 | 2.01 / 6.34 | 1.35 / 4.72 | 0.71 | 0.018 | 0 |
| Mondello 1.1 file | 2.03 / 6.76 | 1.29 / 4.60 | 0.67 | 0.017 | 0 |
| Vallelunga (single-pass, unchanged path) | 1.80 / 5.02 | 1.86 / 6.08 | – | – | 0 |

- Warsaw and Mondello are now lighter per frame than the single-pass tracks: 1.3–1.4 ms against 1.6–1.9 ms.
- In 1.4 they were the heaviest.
- The centre-line driver keeps most probes deep in the road. When drifting along the walls on shared asphalt, the 1.4 search was far more expensive: up to 165 ms in the pose sweep. The 1.5 query stays under 3 ms there.

## 2. Track cards in the hub

The DRIVE cards now draw the **road centre line** of each track file. It uses the same Catmull-Rom curve the race compiles (`track_dna.sample_curve[_open]`).
- 1.4 drew the racing guide line on Warsaw and Mondello. On shared asphalt its passes ran side by side, which gave the double "scribbled" strands.
- The line is now one smooth stroke: an opaque brand casing under a light core, with round joins and caps.
- Points closer than 1.5 px on screen are merged, and nothing semi-transparent overlaps.
- The start is an orange dot; open routes also get a finish dot.
- All seven cards use the same drawing.

Evidence: `evidence/hub_cards_1_4_vs_1_5.jpg`, a 1080×2340 render of the real hub (`tools/track_intel/hub/hub_cards_capture.gd`).

## 3. Zones: inside the asphalt, through the whole corner

### Not past the kerb
- An OUTER ZONE band is now drawn only where its road edge is a real boundary, meaning a kerb and a wall are there.
- On shared asphalt the other pass's road continues past that edge. In 1.4 the band ran into that open asphalt, past the end of the kerb. This was the owner's Warsaw corner (OZ5).
- INNER ZONE and gate discs are cut to the asphalt. An apex point on the road edge used to paint half of its disc on the kerb and verge.
- Evidence: `evidence/zones_warsaw_oz5_1_4_vs_1_5.jpg`.

### Whole corner
- The official maps give each OUTER ZONE a point. Its 12 m length was a digitiser estimate (`length_estimated`).
- In the LAB race an estimated OUTER ZONE now runs through its corner to the corner exit (`nti_reference_layout.apply_corner_spans`). The rules:
  - The corner is where the road turns away from the zone's side: it starts below a 120 m radius and ends above a 160 m radius.
  - It is found from the zone point, up to 25 m ahead or 10 m behind.
  - The zone starts at most 10 m before the file's start and ends at the exit, at most 60 m after the file's end.
  - A zone is never shorter than in the file.
  - It keeps its zone point and stays 2 m clear of the neighbouring zones, inside scoring start .. finish.
- Zones with no corner keep their span, for example Vallelunga OZ3 and OZ7.
- All spans: `ref_lab_1_5/zone_spans.json`. Example: Warsaw OZ1 157–169 m → 147–229 m (`evidence/zones_warsaw_oz1_1_4_vs_1_5.jpg`).
- The judge scores the whole span: quality is integrated over the length, so filling the corner is what scores.
- **The layout files are unchanged.** Tests and tools that bind a file get the file's spans. The race applies the rule before judging.
- Every new run manifest records `zones_bound` (the rule and each zone's s0 / s1 / length / source). Older runs keep their own copy of the layout and stay readable.
- This changes how the reference score is computed versus 1.4 runs, so scores of 1.4 and 1.5 runs are not directly comparable.

## 4. Tests (local, on this tree)

| test | result |
|---|---|
| reference --drives all | 677/0 |
| union --drives all | 156/0 (12 new: 1.5 clearance vs 1.4, ≥ 5× faster, boundary built, corner rule) |
| setup | 64/0 |
| academy | 57/0 (hub heading now REF LAB 1.5) |
| contract | 399/0 |
| Phase B | 519/0 |
| lab_app | 70/0 |
| scope | PASS |

Perf probe: section 1 table. Clearance sweep, 20 000 poses: 0 contact flips, PASS (`ref_lab_1_5/clearance_sweep.txt`).

CI run 49580156955 on a20fe5d9 (APK source a4461a5f): SUCCESS. Source commit check, scope, reference, setup, union (with the 1.5 checks), academy, APK build, signer and APK identity all passed.

APK: `NITRO-REF-LAB_v0.1.70-lab-ref.6_code6_a4461a5.apk`, package `com.karllondor.nitrowheelz.lab.ref`, versionCode 6, signer SHA-256 `cd1ae2a4…7be2` (installs as an update over versionCode 5), APK SHA-256 `967ce483bff027d48eaafa2bac3c69a9345c9b2a4748dc53bd7ddc749af14282`. Artifact 16899608700, expires 2027-01-14: https://github.com/karllondor/Nitro-Wheelz-/actions/runs/49580156955

Owner phone check of 1.5: NOT RUN.
