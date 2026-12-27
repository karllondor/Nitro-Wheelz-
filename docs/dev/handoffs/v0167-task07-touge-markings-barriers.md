# v0.1.67 Task 07 · Touge markings and barriers

Requested execution label is GPT-6.2 Sol / High. The served model variant and effort were unavailable to verify. The feature branch starts at `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0`.

[Task 07 claim and brief](https://github.com/karllondor/Nitro-Wheelz-/issues/55#issuecomment-7439101187) · [Task 06 interface coordination](https://github.com/karllondor/Nitro-Wheelz-/issues/53#issuecomment-7439106100)

## Review the lab

Use Godot 4.7.2 stable with GL Compatibility. The lab has three graded, banked hairpins on a 350 m road with 9.2 m of asphalt. It uses the existing DriveModel and scorer in isolation, with a Godot shape for driving into barriers. Drive with **WASD**, **Space** for handbrake, **C** for camera, **T** for warning text, and **R** for restart.

```sh
godot --path game res://scenes/touge_markings_barriers_lab.tscn
godot --headless --path game --script res://tests/touge_markings_barriers_test.gd
```

The seeded default selects continuous red on the first two hairpins and transverse bars on the last. Both treatments reserve the opposing inside lane for white approaches and shoulder hatching. The warning is the Japanese left-lane stencil 減速 (“slow down”), with a minimum spacing of 150 m. The default module profile leaves it off. The lab starts with text enabled for review. The bitmap is a raster of the Japanese face of Noto Sans CJK Bold from Debian's `fonts-noto-cjk`, using the upstream SIL OFL font. The game uses the small mask with mipmaps as a render asset. [Noto Sans CJK and upstream license](https://github.com/notofonts/noto-cjk/tree/main/Sans)

The first hairpin has outer metal guardrail. The middle hairpin has outer concrete. The back half of the middle hairpin and its exit have breakable panels on the opposite side, with open edges elsewhere. Solids keep their collision. A breakable panel drops out of its side’s visual batch and removes its collider after the first impact at 8 m/s or more of wall-normal speed. Panels on the same side share a mesh rebuilt once per deferred update, while their colliders remain independent. The current hit still receives the caller’s usual collision response. Debris uses one cosmetic MultiMesh with 24 shared slots, eight fragments per impact until full, and a 1.55 s lifetime. Restart restores destroyed panels and clears all slots.

The lab lets the car cross open edges. Six metres beyond the asphalt edge, recovery returns it to its last safe pose and drops the unbanked chain via `NitroDriftScorer.lose_chain()`. Recovery leaves banked points intact. The lab does not run lap/checkpoint progression.

## Task 09 integration

Verified against Task 06 commit `3adf928077cf4a8ec45b82b73292f1e0c0985682`. The adapter probe exercised all 27 authored spans, four consecutive layer groups and 339 modular barrier subspans on its actual crossing fixture. The feature can run independently of the Task 06 code. [Task 06 route at the tested revision](https://github.com/karllondor/Nitro-Wheelz-/blob/3adf928077cf4a8ec45b82b73292f1e0c0985682/game/scripts/world/multilevel/layered_route.gd)

For Task 06 geometry, use `layered_road_adapter.gd::paint_surface(spans)` for consecutive render spans on one layer and `barrier_surface(span)` per authored barrier segment. The source fields are `id`, `layer`, `arc`, `length`, `l0`, `r0`, `l1`, and `r1`. The road renderer and resolver use the right-start/left-end diagonal. The barrier adapter subdivides each authored span at intervals up to 2.5 m along the same edge rails. Use the contact’s `segment_id` and `layer_id`, and map `contact.arc_m` with the barrier snapshot’s `span_at()`. Set the paint mesh’s render layer to `CrossoverWorld.receiver(String(snapshot.layer_id))` for Task 06 lighting. Set the barrier node’s collision layer to `TrackAdapter.SOLID_MASK` when its colliders participate in Task 06 camera obstruction queries.

1. Build a `road_surface_segment.gd` snapshot per continuous deck. Pass stable `StringName` segment/layer IDs, monotonic route-arc stations in metres, actual asphalt left/right vertices in the child node's coordinate space, and the corresponding render normals. Wrap legacy loops with one explicit closing station. For QA's `drift_track.gd::_add_corridor`, use `left_edge` and `right_edge` with `hy(i) + 0.05` and `road_lighting_normal(i, i, 0.0)`. The default diagonal matches `_add_corridor`. If Task 06 triangulates a span from left-start to right-end, pass a nonzero byte for that span. Keep Task 06 station indices mapped to snapshot indices. Avoid cuts through a hairpin when styling a contiguous deck.
2. In `drift_track.gd::_build_visuals`, call `touge_markings.gd::build(snapshot, region, usage, profile, reserved_arcs)` after the asphalt build. Enable only with explicit `jp_touge` and `touge` data. Read the terrain descriptor’s `archetype` and the route’s designated use. For existing mountain-road metadata, map `road_style == "road"` to `touge` only on opted-in Japanese public roads. Include start/finish and active scoring-paint extents in `reserved_arcs`. On selected decks, suppress the existing generic white edge meshes and the practice centre dashes from `event_paint.gd`, retaining event scoring paint and the existing marker/grid. Geometry clips at both the sample station and the actual asphalt triangle diagonal. A reversed-Z vertex depth bias resolves raster overlap while retaining exact asphalt world coordinates.
3. Instantiate one `road_barriers.gd` node per race. For each configured deck, use `add_configured_segment(snapshot, track_data.get("barriers"))` below. Successful installation owns both sides of that resolved segment. Omitted, malformed, ambiguous or unknown-version entries leave the original `_build_barriers()` + analytic wall path in charge. The 3D collision is generated under the new barrier node, so omit the equivalent legacy mesh and body span when installed. If open-route end caps are wanted, author them explicitly and keep their visible geometry and collision paired.
4. In `drift_track.gd::resolve_wall` and `_probe_penetration`, test the existing centre/body probes only when `blocks(segment_id, layer_id, span, side)` is true on an installed span. Use the Task 06 continuity resolver’s layer and segment for each probe. Lookup uses those IDs and resolved span exclusively. Keep the legacy contact impulse, width, skin and yaw calculations. Report the selected contact to `apply_impact(..., incoming_wall_normal_speed)` only after resolving that contact, then retain the usual scoring/audio in `race.gd::_physics_process`. For uninstalled spans keep the legacy branch. For intentional open edges, suppress centre, body and 3D wall tests together. The production QA baseline sets `offroad = false` unconditionally. Wire any optional fall recovery alongside Task 06’s layer-aware safe pose logic before opening edges in production.
5. In `race.gd::_restart`, call `reset_barriers()` before placing the car. Preserve the existing restart and state restore path. The collider layer and visual batch update after the current physics step. Analytic `blocks` changes immediately.

Optional payload for a saved track, with both sides explicit. Keeping the field absent preserves old saves and legacy road behavior.

```json
{
  "barriers": {
    "version": 1,
    "segments": [
      {"id": "upper-hairpin", "layer": "deck", "left": "metal", "right": "none"}
    ]
  }
}
```

Side keys accept `none`, `metal`, `concrete`, or `breakable`. IDs are local to the track and stable across save/load. The existing save writer and schema stay under Task 09 ownership.

## Evidence

The source geometry was drawn for this lab. The repo SVG and owner image register guided the lane and curve treatments. Public references were reviewed for placement, warning wording, and the mountain-road context. [Task 07 concept SVG](../tasks/v0167-cinematic-environment/TOUGE_MARKINGS.svg) · [MLIT curve-entry markings](https://www.cgr.mlit.go.jp/kurayoshi/road/koutuujiko/35page_small.htm) · [Fukushima Police warning examples](https://www.police.pref.fukushima.jp/03.tetuduki/-jyouhoukoukai/reiki_int/reiki_honbun/u244RG00002902.html) · [sabukaru Touge context](https://sabukaru.online/articles/the-real-life-tokyo-drift-touge-racing)

| Acceptance check | Result |
| --- | --- |
| Japanese profile gate, Tatra, Ojców, European and circuit controls | PASS, focused Godot test |
| Seed repeatability, both red treatments, A/B warning orientation, clean straight, reserved scoring arcs | PASS, focused Godot test |
| Exact placement on both asphalt diagonals, banked sections, and vertically stacked decks | PASS, triangle intersection assertions |
| Metal, concrete, NONE, subthreshold/qualified break, independent layer, pool cap and expiry, reset | PASS, Godot drive-through and state tests |
| Open-edge exit, safe-pose recovery, and unbanked chain loss | PASS, isolated driving fixture |
| Task 06 surface and barrier contracts | PASS, exact Task 06 revision and route fixture |
| Python foundation and protected asset hashes | PASS |
| Production integration, real Android API35/36 and handset FPS, hardware GPU, Windows, Web | NOT RUN |

### Captures

- First hairpin and the optional warning from matched positions. [Top-down A](evidence/v0167-task07/01_top_no_text.jpg) · [Top-down B](evidence/v0167-task07/03_top_sparse_warning.jpg) · [Chase A](evidence/v0167-task07/02_chase_no_text.jpg) · [Chase B](evidence/v0167-task07/04_chase_sparse_warning.jpg)
- The remaining hairpins show the continuous treatment, diagonal hatching and the red band sequence. [Middle hairpin](evidence/v0167-task07/05_middle_hairpin.jpg) · [Third hairpin](evidence/v0167-task07/06_last_hairpin.jpg) · [Red bands in chase](evidence/v0167-task07/09_chase_red_bands.jpg)
- The same road in chase before and after a three-panel impact burst. [Intact](evidence/v0167-task07/07_breakable_intact.jpg) · [Impact](evidence/v0167-task07/08_breakable_impact.jpg)
- A/B on the Linux portrait framebuffer. [Portrait A](evidence/v0167-task07/portrait_chase_no_text.jpg) · [Portrait B](evidence/v0167-task07/portrait_chase_sparse_warning.jpg)


### Portrait performance

Measured at a 540 × 1200 framebuffer on Linux with Godot 4.7.2, GL Compatibility and Mesa llvmpipe on an AMD EPYC 9V74. The same fixed daylight, red Lada, 208–286 m chase path and graphics settings were held fixed. Each case used 48 warm-up frames and 96 sampled frames. Baseline has the lab road and scenery with both feature modules disabled. Stress destroys three adjacent panels and fills the pool at the start of the sample. RSS is the whole process at the end of each case, with renderer caches retained between cases. [Raw portrait results](evidence/v0167-task07/frame-cost-portrait.json)

| Case | p50 ms | p95 ms | Mean FPS | Median draw calls | End RSS MiB | Peak fragments |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline | 110.80 | 134.05 | 8.77 | 96 | 301.8 | 0 |
| Paint and barriers, no text | 118.81 | 139.90 | 8.30 | 103 | 320.7 | 0 |
| Paint and barriers, sparse text | 122.92 | 142.06 | 8.04 | 103 | 324.0 | 0 |
| Sparse text, impact stress | 137.72 | 167.24 | 7.21 | 103 | 318.5 | 24 |


Breakable-panel batching reduced the no-text case from 121 median draw calls in the initial fixture to 103 in the final fixture. The paint is one draw batch per continuous deck. The software benchmark records frame cost at portrait resolution. Android API 35/36 and real handset GPU, RAM, FPS and thermal behavior remain unqualified.

```sh
godot --path game --rendering-driver opengl3 --resolution 540x1200 \
    --script res://tests/capture_touge_markings_barriers.gd -- /tmp/touge-portrait --bench
```
