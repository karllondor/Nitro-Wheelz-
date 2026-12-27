# Task 01B · Shadow receiving across track surfaces

Branch `fix/v0164-shadow-receivers` targets `qa-channel` at `a3ff84149e0383101ad64260f8218088cb9bc43a` (v0.1.63). Runtime and regression code at `e5ff06b9a9c0b1a47acd9f5fd29f07004b36ad5f`. Single Codex agent (GPT-6, exact variant unavailable). Related issue [#48](https://github.com/karllondor/Nitro-Wheelz-/issues/48). [Base CI](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46583262305) · [Integration checks](https://github.com/karllondor/Nitro-Wheelz-/pull/82/checks)

## Two reproducible faults

- **Kerbs.** Mirroring the right strip in `drift_track.gd` left its triangles facing down. The double-sided material flips the lighting normal when seen from above. The right strip was already ambient-only in sunlight. Reversing just the winding restored a 62% brightness drop under the test shadow. Changing the material, stored normals alone, kerb casting, either bias or a 2 cm lift failed to restore the response. Both strips now wind clockwise from above. Their tops follow the road’s interpolated slope normals, and each bevel has its own face normal.
- **Drift zones and centre dashes.** The shared road shader samples an anisotropic pavement texture. `event_paint.gd` supplied vertex colours but no UVs. On the tested Compatibility driver, the white fallback sampled nearly black. Binding a white texture alone reproduced the fault. Adding only the asphalt’s world-space UV mapping restored colour and shadow response with the existing shader.

The suspended bar, camera and sun are fixed. Toggling only the bar gives the following 3 × 3 pixel means in screenshot luminance on a 0–1 scale. All **11** receiver probes passed after the fix. The other seven cover the left kerb colours, asphalt, edge line, barrier top, shoulder and grass.

| Receiver | Base, clear → shadow | Fixed, clear → shadow |
| --- | --- | --- |
| Right blue kerb | 0.128 → 0.128 | 0.391 → 0.132 |
| Right white kerb | 0.399 → 0.399 | 1.000 → 0.399 |
| Drift zone | 0.032 → 0.032 | 0.862 → 0.330 |
| Centre dash | 0.032 → 0.032 | 1.000 → 0.468 |

![Fixed caster crossing asphalt, markings, kerbs, barriers and terrain before and after the fix](v0164-task01b-evidence/fixed-caster.png)

## Race and regression checks

Godot 4.7.2, Debian 13 x86-64, Xorg, OpenGL Compatibility, Mesa 25.0.7 llvmpipe. Both revisions ran all 16 combinations at 960 × 540 with tree shadows enabled and a 4096 atlas. Touge uses the existing seed-1 Club loop with CIRCUIT selected to generate kerbs. Fuji uses the bundled Pro circuit. Both cameras and both daylight presets produced measurable sun shadows. The images use matched crops from the HIGH runs.

![Tree shadow crossing the Touge drift zone at Golden Hour and vehicle shadow on a Fuji kerb in Day](v0164-task01b-evidence/race-comparison.jpg)

- **Geometry and collision.** Fuji had 7,458 downward kerb triangles and Touge had 7,314. Both now have zero. All 29,544 kerb triangles retained their three positions and vertex colours. Road vertices, widths, heights, paint positions/colours/normals and wall collision triangles matched the base byte for byte.
- **Tests.** Pinned import, `render_quality_test`, `production_lighting_test`, `track_dna_test`, `three_circuits_test`, `qa_hotfix_test`, `event_workshop_test`, 22 Python tests and the trusted-base asset check passed. The new geometry assertions and GL receiver probe both fail on the base.
- **Performance.** Draw calls and visible/shadow primitives matched in every view. Across eight per-view medians, HIGH went from 492 to 494 ms and MEDIUM from 207 to 172 ms on software GL (16 frames per view). The largest single-run increase was Fuji TOP-DOWN / GOLDEN HOUR / HIGH, 287 to 440 ms. Repeating that view in one loaded race, alternating original and fixed receiver meshes, gave 331 and 316 ms respectively (four 20-frame batches per variant). The slowdown did not repeat. The GLES3 counter reported zero separate shadow draw calls while reporting shadow primitives. [Per-view timings, counters and shadow-mask pixel counts](v0164-task01b-evidence/matrix.csv)

## Reproduction and remaining QA

Run the fixed-caster test with `godot --path game --rendering-driver opengl3 --resolution 960x540 --script res://tests/capture_shadow_receivers.gd`. For a race capture use an isolated game data directory and a fixed station, for example

```sh
TRACK=res://tracks/fuji_speedway_short.json KERB_ARC_M=822.019679314659 \
PROFILE=HIGH TREES=1 QUICK=1 BENCH_FRAMES=16 OUT_DIR=/tmp/fuji-receivers \
godot --path game --rendering-driver opengl3 --resolution 960x540 --script res://tests/capture_rendering_quality.gd
```

For Touge use `TRACK=touge KERB_ARC_M=942.657098650887`. The harness selects CHASE and TOP-DOWN, DAY and GOLDEN HOUR by default.

The task attachment contained only the brief. The images above are local reproductions. Emulator, physical Android and hardware-GPU performance were not tested here. Owner confirmation on the original device is pending. Residual vehicle-shadow edge stepping and stability in motion remain open for Task 01C.
