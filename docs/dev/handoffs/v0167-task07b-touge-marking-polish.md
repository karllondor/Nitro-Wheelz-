# v0.1.67 Task 07B · Japanese Touge marking polish

Before revision is `8dfd9fcdef982320206661b784e790f1298cad92`. The comparison uses the existing three-hairpin fixture, with identical road mesh, scenery, car, daylight and camera poses. [Owner reference SVG](../tasks/v0167-cinematic-environment/TOUGE_MARKINGS.svg) · [Task 07 handoff](v0167-task07-touge-markings-barriers.md) · [Draft PR #120](https://github.com/karllondor/Nitro-Wheelz-/pull/120)

## Marking geometry

- Red bands measure **1.08 m** along the local 3D road tangent, with **3.12 m** centre-to-centre pitch along the actual painted lane. The transverse cuts stay perpendicular to the local tangent. The red has slightly more chroma for the top-down view.
- The band rails start **0.40 m** inside the edge line and stop **0.24 m** short of the amber centre line, measured at road cross-sections. Each band clips to both asphalt triangles across connected mesh spans. The renderer keeps the existing depth bias for coplanar paint.
- A band that crosses a reserved arc, runs beyond the treatment, or overlaps a previous band is omitted whole. The remaining bands retain their pitch grid.
- White diagonal hatches use parallel cuts **0.27 m** apart, at a fixed **38°** angle from transverse and a **2.42 m** pitch along the inside shoulder. The warning blocks use the same surface clipping.
- The optional 減速 stencil is **5.4 m** long and uses anisotropic filtering for oblique views. Its Japanese left-lane orientation and sparse appearance remain part of the no-text versus sparse profile. The profile requires the Japanese Touge region and road usage.

## Matched views

All pairs are native GL Compatibility readbacks at 1280 × 720 with the same scripted camera poses.

| View | Before | After |
| --- | --- | --- |
| Top-down hairpin | [Before](evidence/v0167-task07b/before/01_top_down_hairpin.jpg) | [After](evidence/v0167-task07b/after/01_top_down_hairpin.jpg) |
| Chase approach | [Before](evidence/v0167-task07b/before/02_chase_approach.jpg) | [After](evidence/v0167-task07b/after/02_chase_approach.jpg) |
| Consecutive hairpins | [Before](evidence/v0167-task07b/before/03_hairpin_series.jpg) | [After](evidence/v0167-task07b/after/03_hairpin_series.jpg) |
| Sloped road | [Before](evidence/v0167-task07b/before/04_sloped_road.jpg) | [After](evidence/v0167-task07b/after/04_sloped_road.jpg) |
| Japanese warning text | [Before](evidence/v0167-task07b/before/05_japanese_warning.jpg) | [After](evidence/v0167-task07b/after/05_japanese_warning.jpg) |

```sh
godot --path game --rendering-driver opengl3 --resolution 1280x720 \
    --script res://tests/capture_touge_markings_barriers.gd -- /tmp/touge-07b --polish
```

## Verification

| Check | Result |
| --- | --- |
| World width, lane pitch, perpendicularity, line clearances and complete reservations | PASS, rendered mesh assertions |
| Asphalt conformity on a 14% grade with banking, uneven stations and alternating asphalt diagonals | PASS, triangle intersections and band continuity |
| Hatch coverage, sparse/no-text orientation, Japan-only gate and clean straight sections | PASS, focused Godot tests |
| Solid/open/breakable barriers, independent deck collision, offroad recovery, expiry and reset | PASS, existing Task 07 regression |
| Godot 4.7.2 import and scene smoke, Python foundation and protected art | PASS |
| Android device or emulator | NOT RUN |

```sh
godot --headless --path game --script res://tests/touge_marking_geometry_test.gd
godot --headless --path game --script res://tests/touge_markings_barriers_test.gd
```


## Portrait performance

Two runs per revision at **540 × 1200** on Linux with Godot 4.7.2, GL Compatibility and Mesa llvmpipe on an AMD EPYC 9V74. Each used the same red Lada, daylight and chase/top-down sweeps from arc 250 to 312 m. Each view had 48 warm-up and 96 timed frames. The raw runs also record mean FPS, process RSS and primitive counts. [Portrait timing data](evidence/v0167-task07b/portrait-benchmark.json)

| View | Before p50 ms | After p50 ms | Before p95 ms | After p95 ms | Median draw calls |
| --- | ---: | ---: | ---: | ---: | ---: |
| Chase | 115.1–115.5 | 119.1–123.8 | 132.1–135.3 | 138.1–150.2 | 102 → 102 |
| Top-down | 107.8–113.9 | 108.5–113.2 | 125.7–131.0 | 125.4–126.9 | 86 → 86 |

Paint used one surface and went from 7,446 to 7,356 vertices in both views. Chase p95 was higher in the software runs. These timings describe the software-rendered portrait fixture. Android GPU frame time and thermals remain unmeasured.

```sh
godot --path game --rendering-driver opengl3 --resolution 540x1200 \
    --script res://tests/capture_touge_markings_barriers.gd -- /tmp/touge-07b --polish-bench
```

## Entry warning angle follow-up

The three entry warnings and the following hatches now share a mirrored 38° angle from transverse, measured against the local road tangent. The entry placement window ends where the hatch window begins, leaving room for the third angled block on tight turns. The geometry test verifies both turn directions and all three blocks on every fixture hairpin. [Previous top-down view](evidence/v0167-task07b/after/01_top_down_hairpin.jpg) · [Updated top-down view](evidence/v0167-task07b/entry-warning-angle-top-down.jpg)
