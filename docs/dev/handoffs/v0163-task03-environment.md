# v0.1.63 — Task 03: procedural environment quality & geometry optimisation

```text
ISSUE / CLAIM / OWNER: Task 03 brief (owner QA list) — relates to #49 (Driftwood missing ground), #54 (vegetation;
  Forest Lab stays Developer opt-in, no new models / density work), #55 (mountain horizon, wall look). No issue claim
  comment was posted (brief said: no PRs, no release actions); the Lead Developer integrates.
MODEL / TOOL VERSIONS: Claude Code cloud session, model claude-opus-5-5 (session_context.model and last_served_model),
  container Claude Code 2.1.332; Godot v4.7.2.stable.official.ed1daf0bf (pinned, downloaded from godot-builds);
  headless + xvfb / Mesa llvmpipe OpenGL Compatibility for the captures.
BASE BRANCH + SHA: qa-channel @ ff2926944f0d76a8df63368ef9394c743e6846b8 (v0.1.62)
WORK BRANCH + HEAD SHA: feat/v0163-environment-polish @ 2387b879f337390d2a73cf5d1e6b34083d1b0ec8 (code commit; this line is updated in the follow-up handoff commit)
OTHER OPEN PRs REVIEWED: #15, #30, #32, #35, #36, #38 (all target older integration branches; none touches the
  files changed here on the qa-channel line).
PATHS TOUCHED: game/scripts/world/terrain/terrain_scenery.gd, terrain_world.gd, tree_spacing.gd (new),
  game/scripts/world/forest_lab/forest_lab_scatter.gd, game/scripts/world/drift_track.gd,
  game/scripts/events/event_paint.gd, game/tests/environment_polish_test.gd (new),
  game/tests/capture_environment_v0163.gd (new), game/tests/capture_driftwood_ground.gd (new),
  tools/run_godot_checks.sh (one test name appended), this handoff + evidence images.
PATHS NOT TOUCHED: race.gd, boot.gd, HUD, audio, shadow / lighting configuration (race_environment.gd), physics,
  scoring / event_layout / event_judge, vehicle lamps, VERSION / project.json / CHANGELOG / export presets, workflows.
```

## What was wrong (reproduced, not assumed)

| Owner report | Cause found in code | Evidence |
|---|---|---|
| Trees overlap / intersect at almost the same spot | Forest scatter is a jittered 11–12 m grid (neighbours can land 2.2 m apart) with crowns up to ~0.45 × height; the road forest-edge row and Irish hedgerows add trees on top of the scatter; chunks never look at each other. No separation test existed. | `environment_polish_test`: 92–248 conflicting pairs per test world before, 0 after |
| Japanese mountain = crude cone with seams | `_volcano()` built 28 flat facets whose mid ring used a jag factor on one side of each facet only (`m0` jagged, `m1` not): neighbouring facets did not share vertices, the sky showed through the cracks (white lines). | `pairs-mountain.jpg` before |
| Cut / fill walls intersect terrain and trees; thin isolated fragments | Wall points were placed from RAW `base_at()` samples while the terrain step comes from a separate per-vertex rule on an 8 m grid, so the earth ramp crossed the wall line (walls 30–100 % buried); runs of 1–2 samples became stand-alone fragments; trees used only the road strip clearance and grew through walls. | `pairs-cut-wall*.jpg`, `pairs-sakura-fill-wall-above.jpg` before |
| Driftwood missing ground (#49) | "Ground outside track" was a fixed 900 × 900 m plane at the origin; Driftwood's road edges reach z −533 … +547 m (x −345 … +342), so north/south of ±450 m the car drove past the grass and the sky's below-horizon colour showed. Camera far planes (chase 4000 m, event overhead 320 m ortho) and mesh visibility were audited and are not involved; trees / kerbs / barriers were already built — only the ground ended. | `pairs-driftwood-*.jpg` before (captured in a real race at the four extreme samples) |
| White centre line penetrates drift zones | ROAD-style centre dashes (4 m every 10 m, d = 0) and the coloured zones were emitted into the SAME "Road paint" mesh at the same 81 mm lift; FLICK / INIT zones span the full road (d = 0) so the dash and zone were coplanar → z-fighting. | geometric overlap test (white triangles inside zone triangles) |

## Implementation

**A. Vegetation — `tree_spacing.gd` (new, `NitroTreeSpacing`), `terrain_scenery.gd`, `forest_lab_scatter.gd`**
- Separation `max(1.6 m, 0.7 × (r_a + r_b))`, r = crown radius of the species shape (`CROWN` table measured from `_species_mesh()`, e.g. round 0.36 h, spire 0.20 h, mat 1.25 h) × height × the tree's own width factor. Forest Lab uses its existing `CROWN_PER_H`.
- Deterministic and order-independent: priority = hash(position, world seed); a tree is kept when no conflicting higher-priority tree is kept, evaluated to odd depth 3 (never keeps a conflicting pair; needs only candidates within 3 × max separation). A uniform spatial hash gives the neighbour lookups.
- Road edits: a rebuilt chunk whose tree candidates within 48 m of its edges changed also rebuilds its 8 neighbours, so the result after any edit equals a full rebuild (asserted by the test).
- Each chunk is now PLANNED (`_plan()`: forest scatter + road forest-edge row + hedgerows, same per-chunk RNG streams as before, so every surviving tree is byte-identical to v0.1.62), resolved against the plans of its 8 neighbours (cached per rebuild pass), then committed into the same per-species MultiMeshes with the same wind material and blob shadows. Removed trees also drop their blob shadow quad.
- Trees (crown + 1 m) and rocks keep clear of the final retaining-wall lines.
- Forest Lab: `plan_chunk()` + the same resolver against neighbour lab plans; `build_chunk()` keeps its signature (new args optional).
- Not covered: Japan City avenue trees (`_city_street_kit`) are placed on their own grid and are not part of the pass.

**B. Mountain — `terrain_scenery.gd` `_volcano()` / `mountain_mesh()`**
- One indexed ring grid (48 segments × 15 height rings + crater): every ring shares vertices with the next and closes on its own first vertex → no seam; smooth normals; concave Fuji-like profile (t = ((1−ρ)/(1−ρ_top))^1.7), low-frequency ridges / gullies, one shoulder, uneven rim and shallow crater, snow cap whose lower edge runs down the gullies, forest → blue-grey rock → snow colours, foot blended 40 % into the sky's horizon colour (aerial perspective, Drift Park mountain palette). Same site, height (1050 m) and base radius (1500 m); separate `MeshInstance3D` "Distant mountain" (no shadows).

**C. Retaining walls — `terrain_world.gd`**
- `_wall_point()` validates against the FINAL deformed terrain: cut needs ≥ 1.2 m of retained ground 3 m behind; fill needs ≥ 1.2 m drop; a cut point mostly buried on the road side (front ground above 55 % of the wall) is rejected.
- Cut runs stand at the measured toe of the final cut slope (median per run, so the wall stays parallel to the road) instead of the fixed bench edge → no earth ramp across the wall face.
- `_wall_runs()`: closes single-sample gaps inside a run, joins the run across the start of closed loops, drops CUT / FILL runs shorter than 20 m or 3 points (no isolated fragments). Cliff parapets (coast) unchanged.
- `wall_clearance(p)` + 32 m spatial hash of the wall lines for the scenery.
- Option: `wall_mode` "all" (default) / "essential" — from the world descriptor key `retaining_walls` or Developer setting `developer/retaining_walls`. ESSENTIAL keeps only cut walls ≥ 3.5 m and fill walls ≥ 3.0 m and grades the rest of the cut / fill as earth slopes (the deformation uses the same thresholds). Bridges, piers, cliff walls, road barriers (drift_track) and the stream / water clearance code are not affected (test asserts equal bridge metres and pier counts in both modes).

**D. Driftwood ground — `drift_track.gd` `ground_rect()`**
- The plane = legacy 900 m square merged with the road edges' bounds grown by 300 m (still one two-triangle PlaneMesh; UV scale keeps the 18 m grass tile). Driftwood: 1286 × 1679 m. The Park still resizes its own plane afterwards (unchanged).

**E. Road paint — `event_paint.gd`**
- `clip_dash()`: a centre dash is cut along the road wherever a zone's lateral band overlaps the dash band (10 cm free asphalt to the zone, remnants < 0.4 m dropped; closed loops also check zones shifted by ± lap length). Zone strips are emitted exactly as before (dimensions, colours, slope normals, the 81 mm lift and the responsive / shadow-receiving road material conversion in race_environment.gd are untouched).

## Measurements (headless, same seeds before / after)

Tree separation (`environment_polish_test`, separation OFF = v0.1.62 placement on the same world + road):

| World + generated loop | Trees off → on | Conflicting pairs | Pairs < 1.5 m | Triangles removed |
|---|---|---|---|---|
| jp_touge seed 2 (loop 5/18) | 2841 → 2748 (−93, 3.3 %) | 94 → 0 | 0 → 0 | 3304 |
| jp_forest seed 1 | 3849 → 3699 (−150, 3.9 %) | 156 → 0 | 0 → 0 | 7380 |
| jp_sakura seed 3 | 2791 → 2738 (−53, 1.9 %) | 53 → 0 | 0 → 0 | 5124 |
| ie_hills seed 1 (hedgerows) | 5210 → 4977 (−233, 4.5 %) | 248 → 0 | 41 → 0 | 11704 |
| total | 14691 candidates, 529 removed (3.6 %) | | | 27 512 |

Whole terrain world `mesh_stats()` (all meshes, instances × triangles), spacing off → on: Touge 185 848 → 182 544, Forest 260 616 → 253 236, Hills 323 534 → 311 830 triangles; draw calls unchanged or −2. Forest Lab (Touge test world, MEDIUM): 4083 → 3855 lab trees (`terrain_forest_lab_test`). Scenery rebuild cost (desktop, headless, other jobs running, so noisy): +18 … +108 ms per full world rebuild with the pass on (Touge 155 → 173 ms, Forest 213 → 321 ms, Hills 342 → 401 ms). Road edits (Forest seed 1): first road 168 → 253 ms (8 → 16 scenery chunks rebuilt), a local 40-sample height edit 88 → 149 ms (1 chunk + neighbour plans). NOT measured on Android — Terrain Builder edit latency on a phone is the main cost risk.

Retaining walls (capture worlds, v0.1.62 → v0.1.63 default "all" → "essential"):

| World | v0.1.62 cut + fill | v0.1.63 all | runs / dropped short runs | essential | bridges |
|---|---|---|---|---|---|
| jp_touge s2 | 515 + 72 m | 420 + 54 m | 8 / 9 | 241 m | 343 m, 14 piers (unchanged) |
| jp_forest s1 | 363 + 19 m | 267 + 0 m | 5 / 12 | 129 m | 404 m, 16 piers (unchanged) |
| jp_sakura s3 | 131 + 51 m | 131 + 0 m | 2 / 4 | 63 m | 140 m, 6 piers (unchanged) |

Mountain: v0.1.62 140 flat-shaded triangles with open cracks → v0.1.63 1488 triangles / 769 vertices, 0 open edges except the buried foot ring, one draw call (it was merged into "Landmark buildings" before: +1 draw call on Japanese landscapes).

Ground: driftwood 1286 × 1679 m (road z −533 … 547), testandori 960 × 900, shin_kawa_full 1022 × 1254, shin_kawa_v2 904 × 984; fuji_speedway_short is a generated-terrain track (no flat plane).

Road paint: event_workshop_29 (ROAD, club, 9 zones): 1 centre dash clipped, 0 white triangles inside zone triangles (670 white triangles checked).

## Deterministic seed tests

`game/tests/environment_polish_test.gd` (added to `tools/run_godot_checks.sh`):
- no conflicting tree pair anywhere (all chunks, across borders) on 4 archetype seeds; separation only removes trees; trees stay MultiMeshes with the wind material;
- same seed + road in a fresh world → identical kept trees (hash); one chunk rebuilt alone → identical; whole world built in reverse chunk order → identical;
- mountain mesh closed (edge manifold), unique vertices, < 2000 triangles, snow cap, outward normals, deterministic, present in the Touge world;
- every wall point re-checked on the final terrain, no run < 20 m / 3 points, no kept tree crown within 1 m of a wall line, ESSENTIAL keeps every bridge / pier and only tall walls;
- ground covers road + 300 m on every shipped flat-ground track and every roadside tree;
- `clip_dash()` unit cases + geometric no-overlap check of the real "Road paint" mesh.

## Captures (before = base worktree at ff29269, after = this branch; same script, seeds and cameras)

In `docs/dev/handoffs/evidence/v0163-task03/` (left BEFORE, right AFTER):
`pairs-mountain-sakura-s3.jpg`, `pairs-touge-cut-wall.jpg`, `pairs-touge-cut-wall-above.jpg`,
`pairs-forest-cut-wall.jpg`, `pairs-sakura-fill-wall-above.jpg`, `pairs-forest-oblique.jpg`,
`pairs-driftwood-south-chase-day.jpg`, `pairs-driftwood-north-top-day.jpg`, `pairs-driftwood-west-chase-night.jpg`.
Rebuild: `OUT_DIR=… LABEL=… xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_environment_v0163.gd`
and `… --resolution 1200x540 --script res://tests/capture_driftwood_ground.gd`. The terrain captures show the
terrain world alone (no drift_track road surface), which is why only bridge decks appear as road.

## TESTS: PASS / FAIL / NOT RUN

- PASS (headless Godot 4.7.2): full `GODOT_BIN=… bash tools/run_godot_checks.sh` — all 75 specs including the
  editor import and the new `environment_polish_test`, exit 0, no FAIL line, no killed-after-PASS warning. The last
  code change (road-edit neighbour rebuild) landed while that run was at spec 33, so every terrain / forest spec was
  run again on the final code: terrain_world, terrain_scenery, terrain_builder, terrain_physics,
  terrain_route_minimap, terrain_water_road, terrain_water_footprint, vegetation_stability,
  terrain_integration_matrix, terrain_forest_lab, forest_lab_designer, forest_lab_factory and environment_polish —
  all PASS.
- PASS: `python3 tools/check_project.py`.
- NOT RUN: Android / Web / Windows device runs, FPS / memory / thermal on a phone, owner visual acceptance,
  Linux / Web export CI. Wind animation was not re-measured on device (code path unchanged; covered headless by
  `vegetation_stability_test`).

## Developer setting for the Lead Developer (new, not wired into the DEVELOPER menu)

`user://nitro_dev.cfg` `[developer] retaining_walls = "all" | "essential"` (default "all"). Read by
`NitroTerrainWorld.setup()` (both the Terrain Builder and the race read the same file, so they match). A menu cycle
like VEGETATION WIND in boot.gd plus a line in docs/DEVELOPER_MODE.md are needed — boot.gd is outside this task's
ownership. A changed value applies to the next generated / loaded world.

## Regression risks / approved look preserved

- Surviving CLASSIC trees keep their exact position, size, colour and crown variant; only conflicting ones go
  (−2 … −5 % trees). Forest density is a little lower; #54 density work is still paused by the owner.
- Walls: less concrete overall, more continuous runs; the toe placement moves cut walls up to 6 m towards the road
  (never inside verge + barrier + 1.5 m). Terrain under ESSENTIAL differs (graded slopes where walls were removed).
- Ground plane: bigger only where a track exceeded the old square; legacy tracks inside ±150 m keep the old plane.
- Paint: only ROAD-style centre dashes change.
- City avenue trees not in the spacing pass; walls are still drawn on an 8 m terrain grid, so the slope behind a
  wall is a ramp, not a perfect vertical cut.

## NEXT SAFE ACTION FOR THE NEXT AGENT

1. Lead Developer: review / merge `feat/v0163-environment-polish` into the v0.1.63 integration branch, optionally add
   the RETAINING WALLS developer menu entry (boot.gd) and DEVELOPER_MODE.md line, and update WORK_STATE.json.
2. Owner QA on the QA APK: Driftwood full lap (north and south ends) in all four presets, a Touge / Forest route
   (cut walls, tree spacing from CHASE and TOP-DOWN), a Japanese landscape horizon (mountain), a ROAD-style club
   event with FLICK / INIT zones (centre dashes). Record FPS against v0.1.62.
```
