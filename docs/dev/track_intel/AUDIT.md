# NTI Phase A — audit of the existing geometry, event and Park systems

Base: `9cc9dd83f65990c1d1f831d803e5e27a95ba9576` (planning commit of #158). Read-only audit; no
existing file is modified by Phase A (`tools/track_intel/scope_check.sh`).

## Inventory and reuse decisions

| Existing module | What it owns | Phase A decision |
|---|---|---|
| `game/scripts/world/track_dna.gd` | Catmull-Rom compile (12 subdivisions), per-knot `widths_m` (12–34 m), left/right edges, arc lengths, knot heights | **Source of truth** for every DNA road. `NitroTrackAdapters.CompiledView` calls `compile()` and replicates `_apply_compiled()` / `_layout_ends()` / the `build()` road-style rule without meshes or terrain bake. |
| `game/scripts/world/drift_track.gd` | Race/builder node: edges, barriers (`_build_barriers`: face = edge + 0.10 m across), wall colliders, `sample_info` (global nearest segment), open-route start 18 m / finish 30 m, end caps | Reused as is (`from_track(node)`). Hard bounds reproduce the barrier face exactly. `sample_info` is a *global* nearest search and can jump strands; NTI adds the windowed cursor instead of changing it. |
| `game/scripts/labs/pro_driver/pro_route.gd` (#157) | `NitroProRoute`: 1 m resampling, tangents, smoothed curvature, approximate wall distances, `from_cargo` | **Reused** for sampling, tangents and curvature (identical samples, tested). Bounds are re-measured exactly (see findings). Not modified. |
| `game/scripts/world/terrain/terrain_track.gd`, `road_profile.gd`, `terrain_catalog.gd`, `terrain_field.gd` | Terrain Builder AUTO routes, knot heights, world descriptors | Reused through Track DNA data (`TT.generate_route`, Touge seed 7). Elevation = DNA heights (tested < 1 cm). |
| `game/scripts/world/track_grid.gd` | Tile Builder grid, generator, `to_track_data` | Reused (`NitroTrackGrid.generate(seed).to_track_data`). The 56 m cell is authoring scale only; widths come from the compiled data. |
| `game/scripts/world/track_edit_tools.gd` | Node Editor `reverse_direction`, `rotate_start` | Used as the reference for reverse and seam tests; not modified. |
| `game/scripts/events/event_layout.gd`, `event_judge.gd`, `event_paint.gd`, `event_probe.gd` (#29) | Judged zones INIT/OUTSIDE/CLIP/FLICK, arc metres, lateral `d` (right +), band width, scoring | **Only source of event rules.** `NitroEventZoneBridge` maps existing layouts onto Z1..Z5 read-only; no zone generation, no scoring. Layout hashes pinned in the golden file. |
| `game/scripts/park/park_layout.gd` | Park exercises: route (7 m corridor), eight_large R19, eight_small R9, donuts R10; plaza 340 × 260 | Reused (`from_park_exercise`); dimensions asserted unchanged. `lobe_turn(0) = +1` → the west lobe of the eight is a left-hand lobe in travel direction. |
| `game/scripts/park/park_track.gd`, `park_site.gd`, `park_environment.gd` | Park node, Cargo Crossover V6 (upper strand z = 98.2 westbound over ramps/roof, lower strand x = 264.49 southbound under it) | Reused (`from_cargo`) without changes. |
| `game/scripts/world/multilevel/layered_route.gd`, `track_adapter.gd`, `crossover_world.gd`, `crossover.json` | Layered route v1 (half width 5.5 m, bridge y 11 over the road at y 2), barriers on bridge/abutment/descent/rise spans | Reused (`from_layered`). |

No new geometry system, event system, physics, scoring, save field or production menu entry was added.

## Findings (not fixed in Phase A — outside its scope)

1. **`NitroProRoute` wall distances are a chord approximation.** It dot-projects linearly interpolated
   edge points onto the station normal. Against the real wall collider this is off by up to
   **0.058 m (Shin-Kawa v2)**, **0.112 m (Shin-Kawa full)** and **0.234 m (Driftwood)** on tight
   variable-width corners. NTI measures exactly (normal ∩ compiled edge / face polylines): the hard
   face matches the real `ConcavePolygonShape3D` within **0.0000 m** on 240 rays over Sweepers,
   Workshop and Shin-Kawa. `pro_route.gd` itself is untouched; the Pro Driver LAB still uses its
   estimate.
2. **`NitroProRoute.from_cargo` lifts the lower strand.** Its planar deck-height lookup also applies the
   deck height to the southbound lower strand under the roof (measured 3.0 m at the crossing). NTI
   applies the deck height only where the travel direction runs along the ramp axis (|dot| ≥ 0.9), so
   the lower strand stays on the ground layer and projection separates the two by height.
3. **`NitroDriftTrack.sample_info` is a global nearest-segment search.** On figure-eights and
   parallel strands a naive projection jumps 19–27 times per lap (negative control in the test); the
   NTI cursor never does. Phase B consumers should use `NitroTrackCursor`.
4. **Width tier MEDIUM (#51) is not implemented in the base.** Only TRACK 24 m and ROAD 12 m presets
   exist; real legal widths vary (Shin-Kawa v2 23.88–26.00 m from its per-knot widths, Driftwood
   23.77–24.00 m from the chord sag of the drawn edge on tight corners) and are read from the
   compiled geometry.
5. **`event_layout.gd` works in the authored direction only.** A reversed route has no event layout;
   the bridge returns an empty mapping for it.
6. Open PR **#155** (Cargo Crossover V6 QA70 handoff, draft) changes Cargo geometry on its own branch.
   NTI reads the base Cargo; if #155 merges, the Cargo geometry/zones hashes in the golden file will
   change by design (they are invalidation keys) and the golden needs an owner-approved refresh.
