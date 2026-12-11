# NITRO TRACK INTELLIGENCE 1.0 — geometry contract `nitro-track-geometry` 1.0.0

Phase A of [#158](https://github.com/karllondor/Nitro-Wheelz-/issues/158), master plan
`docs/dev/tasks/NITRO_TRACK_INTELLIGENCE_1_0.md` at `9cc9dd83f65990c1d1f831d803e5e27a95ba9576`.
The contract is **read-only**: it measures the geometry the game already compiles and changes no
track, collider, event layout, score, record or save. Phase B (driving lines, academy, AI) is not part
of it.

Code: `game/scripts/track_intel/` (`class_name` in brackets)

| File | Role |
|---|---|
| `nti_geometry.gd` (`NitroTrackGeometry`) | The contract: uniform stations, bounds, five bands, projection, corners, reverse view, validation, hashes, export |
| `nti_adapters.gd` (`NitroTrackAdapters`) | Deterministic adapters from the existing game sources (no second geometry system) |
| `nti_cursor.gd` (`NitroTrackCursor`) | Continuity-window projection for moving points (never jumps strands) |
| `nti_event_bridge.gd` (`NitroEventZoneBridge`) | Read-only mapping of the existing #29 event layout onto Z1..Z5 |
| `nti_cache.gd` (`NitroTrackGeometryCache`) | Non-authoritative in-memory LRU keyed by source hash + direction |
| `nti_zone_overlay.gd` (`NitroZoneOverlay`) | Read-only debug visualization (meshes and labels only; no collision objects) |
| `lab/nti_zones_lab.gd` + `game/scenes/labs/track_zones_lab.tscn` | TRACK ZONES LAB viewer (not linked from a production menu) |

## 1. Frame and signs

Identical to `NitroProRoute` (#157) and `event_layout.gd` (#29):

* World metres. Planar `x` = world X (east), planar `z` = world Z (south), `y` = world Y (up).
* Station `s` increases in the travel direction; closed loops `s ∈ [0, length)`, the seam is station 0.
* Unit tangent `t = (tx, tz)` along travel; right normal `r = (-tz, tx)` = the driver's right.
* Lateral offset `> 0` = right of travel (the `d` of `event_layout.gd` uses the same sign).
* Curvature `kappa > 0` = right-hand corner (heading increases); `< 0` = left-hand corner. The event
  layout `turn` has the same sign. The outside of a right-hand corner is on the **left** (Z1 side).
* `grade = dy/ds` in the travel direction (+ = uphill).

## 2. Stations

`n` stations, uniform step `step = length / n` (closed) or `length / (n - 1)` (open),
`n = max(8, floor(length / 1 m))` (+1 for open routes) — exactly the `NitroProRoute` resampling, so the
two share sample positions (tested). Per station (packed arrays):
`x z y tx tz kappa grade left_legal right_legal left_hard right_hard left_type right_type layer segment surface flags`.

* **Legal bounds** `left_legal`, `right_legal` (m, ≥ 0): distance along `∓r` from the station centre to
  the edge of the legal drivable area. Track DNA roads: the intersection of the station normal with the
  compiled asphalt edge polylines (`left_edge`/`right_edge`) — the *actual* effective width, never the
  TRACK 24 m / ROAD 12 m nominal preset (that is kept only as `nominal_width_m` metadata).
* **Hard bounds** `left_hard`, `right_hard`: distance to a solid face (wall collider), or `-1` (`NO_LIMIT`).
  Track DNA: the normal intersected with the barrier-face polylines `edge ± across·0.10 m`, exactly as
  `NitroDriftTrack._build_barriers()` places the wall mesh and `ConcavePolygonShape3D`.
* **Boundary type** per side: `hard` (contact = collision), `soft` (painted/asphalt edge, no wall:
  leaving = off-track), `virtual` (painted/virtual training boundary: a breach is an **invalid practice
  run, never a collision**), `none`. Legal and hard semantics are separate fields.
* `layer`/`segment`/`surface` index name tables (`layer_names`, `segment_names`, `surface_names`):
  layers separate stacked strands (Cargo `ground`/`upper`, layered `lower`/`approach`/`upper`, Park
  eight parts), segments are the source identity (Track DNA knot `K<i>`, layered span, Park part).
* Station ID `"<layer>:<centimetres>"`, stable while `geometry_hash()` is unchanged.
* Flags: structural `IN_ROUTE` (between start and finish), `JUMP`, `DECK` (hashed); derived `SEAM`,
  `CROSSING` (another distant part of the route overlaps in plan), `BOUNDS_STEP` (width jumps > 0.75 m).

Route structure: `closed`, `start_s`, `finish_s`, `gates`, open-route `end_caps` (Track DNA open routes
end in barrier caps 0.10 m beyond the ends), `notes`, `stats` (adapter diagnostics, not hashed).

## 3. The five lateral zones

At every station the legal interval `[-left_legal, +right_legal]` is split into five equal bands:
**Z1 (leftmost) … Z5 (rightmost)**. Six edges `zone_edges(k)`; normalized coordinate
`u = (offset + left_legal) / (left_legal + right_legal)`, `zone = floor(5u) + 1` (0 = beyond the left
legal edge, 6 = beyond the right one). They are continuous normalized bands, **not lanes**, independent
of car, profile and event, and follow variable width station by station. `frame_at(s)` interpolates
position, tangent, bounds and band edges between stations. `centre_interval()` is only a *static
footprint* helper (rectangle of given half extents at a given relative yaw), not a swept-body check.

Corner runs (`corner_runs()`): signed-curvature runs (origin = middle of the longest straight; runs may
cross the seam; a constant-curvature loop is one `RING`). Each has `id`, `dir` (+1 right / −1 left),
`hand`, `s_from/s_to`, `apex_s`, `min_radius_m`, `turn_deg`, `crosses_seam`, `inside_zone`
(Z5 for a right-hand corner, Z1 for a left-hand one) and `outside_zone`.

## 4. Direction

`reversed()` is an exact view of the same source: closed `k' = (n − k) mod n` (station 0 stays the
seam), open `k' = n − 1 − k`; left/right bounds and types swap, `t`, `kappa`, `grade` negate,
start/finish/gates/end caps mirror. Consequently Z(6−i) of the reversed route is the same world strip
as Zi of the original (tested to < 1 mm). `direction` (+1/−1) is part of `geometry_hash()`. Node Editor
REVERSE (`track_edit_tools.reverse_direction`) rebuilt through Track DNA matches the reversed view to
< 2 cm / 2e-3 1/m; it may land on a different `floor(length)` when the length is within float noise of
a whole metre (Fuji 1285/1286 stations), so the comparison is by arc length, not by index.

## 5. Projection

* `project_global(p)` — cold projection of a 3D point. A candidate is rejected when it is more than
  2.5 m above/below the strand surface (`LAYER_TOLERANCE_M`) or beyond the legal width + margin, so a
  bridge deck and the road under it are separated by height. When distant parts of the route both
  contain the point (figure-eight crossing, parallel strand) the result is flagged `ambiguous` and lists
  every candidate; it never silently picks one.
* `project_near(p, hint_s, window)` / `NitroTrackCursor` — continuity window around the previous
  station; it cannot jump across a parallel road, a figure-eight crossing or a bridge layer. Results
  carry `s`, `offset`, `u`, `zone`, `layer`, `station`/`station_id` (nearest station of the segment)
  and `inside`.

## 6. Hashing, cache and invalidation

* `geometry_hash()` — SHA-256 over a header (`contract`, `version`, closed, direction, n, step,
  length, start/finish, gates, end caps, layer/surface/segment name tables) and 12 integers per
  station: x, z, y, the four bounds (mm; −1 = no hard limit), both side types, layer, segment,
  surface and the structural flags. Tangent, curvature and grade are derived from the positions and
  are therefore covered without being hashed separately.
* `zones_hash()` — SHA-256 of the band edges at every station (mm).
* `NitroTrackAdapters.source_key(data, direction)` — SHA-256 of the canonical JSON (sorted keys) of the
  geometry-relevant source keys (`schema_version closed topology control_points widths_m width_m
  elevation road_style start_index event_version`, whether a terrain world is set) + direction +
  contract version. Renaming a track does not invalidate;
  moving a knot, changing a width or the direction does (tested).
* `NitroTrackGeometryCache` is in-memory only and **non-authoritative**. Nothing is written into track
  data or saves; the track save schema is unchanged. Derived exports are files the caller chooses.

Bump `VERSION` on any change of sampling, conventions, adapter semantics or hashing; the golden
baseline `game/tests/track_intel/golden_phase_a.json` pins 1.0.0.

## 7. Adapters (sources)

| Adapter | Source of truth reused | Bounds |
|---|---|---|
| `from_track(node)` / `from_data(dict)` / `from_file(path)` | `NitroDriftTrack` / Track DNA `compile()` (built-ins, Node Editor, Tile Builder `NitroTrackGrid.to_track_data`, Terrain Builder AUTO routes) + `NitroProRoute.from_track` resampling | legal = asphalt edges, hard = barrier faces, both `hard` |
| `from_park_exercise(id)` | `park_layout.gd` exercises: `route` (7 m cone corridor), `eight_large` R19, `eight_small` R9, `donut_left/right` R10 | `virtual` legal corridor, no hard limit (open plaza) |
| `from_cargo()` | `park_site.gd` Cargo Crossover + `NitroProRoute.from_cargo` | railed deck `hard`, painted road `soft`, deck/jump flags, `ground`/`upper` layers |
| `from_layered(multilevel)` | `layered_route.gd` (`crossover.json`, bridge at y 11 over the road at y 2) | barrier spans `hard`, others `soft` |

The Park corridor width is the exercise's own 7 m cone corridor for `route`; for the eights and donuts
it is an analysis parameter (`corridor_m`, default 7 m) recorded in `notes` — the Park pad itself has no
edge there. The Drift Park plaza (340 × 260), donut R10, eights R9/R19 and the 7 m corridor are read,
never modified (tested).

## 8. Known limitations (Phase A)

* Width tier MEDIUM (#51) does not exist in the base; only the TRACK 24 m and ROAD 12 m nominal presets
  do. Widths are always read from the compiled geometry.
* Terrain bridge classes and the multilevel tunnel bore are not sampled as separate hard faces (the
  layered adapter marks barrier spans only).
* Authored polylines (Cargo deck, layered spans) keep their source kinks (0.234 / 0.365 rad between
  neighbouring stations); spline sources are smooth (< 0.2 rad).
* Track DNA open routes: at the very first/last stations the normal can miss the edge polyline; the
  adapter then keeps the `NitroProRoute` estimate (Workshop: 2 of 2448 side measurements).
* Event layouts exist only in the authored direction; the bridge returns nothing for a reversed view.
