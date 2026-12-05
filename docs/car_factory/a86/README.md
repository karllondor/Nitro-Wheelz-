# A86 KITSUNE & KAIJU — Car Factory recipe build (issue #109, stage 2)

Two separate mechanical cars on bodies rebuilt from the owner's AI concepts
(`A86_WORKSHOP_INPUTS/kitsune_source.glb`, `kaiju_source.glb`; read only, SHA-256 checked,
never committed).

```
export A86_WORKSHOP_ASSETS=".../A86_WORKSHOP_INPUTS"
.venv/bin/python tools/car_factory/blender/import_ai_car.py -- --recipe tools/car_factory/data/a86_kitsune.json
.venv/bin/python tools/car_factory/blender/import_ai_car.py -- --recipe tools/car_factory/data/a86_kaiju.json
.venv/bin/python tools/car_factory/blender/a86_clearance.py -- --car a86_kitsune   # wheel / steering clearance
.venv/bin/python tools/car_factory/blender/render_a86.py -- --car a86_kitsune --views nine --sheet ...
```

## Method (v2: texture bake — owner review 2026-12-05)

The first build turned the AI texture into flat colour regions on a ~15 k triangle body. Owner
review: jagged region borders, crude lamps, a dented fender — not acceptable. The recipe now keeps
the AI model's look:

1. weld, nose to +Y, hub ring fit, ONE uniform scale for the 2.400 m wheelbase;
2. wheel cut: the full-resolution mesh is iso-cut along the larger of the AI tyre and the spec
   tyre (+10 mm), so arch edges are clean curves (no triangle sawtooth); a spec tyre larger than
   the AI's trims the arch lip;
3. per-face classification (colour, zones, glass windows with hole fill, pop-up lids, logo /
   text islands) — used for geometry decisions only (glass, lids, paint region);
   **Glass v3 (`"pane": true`, issue #109 audit):** a window is GEOMETRY, not colour. Reflections painted
   into the AI texture had left white "paint" strips and islands inside the openings (a band across the
   windscreen, ragged white bits along every frame, black outline rings around painted wiper arcs). Now:
   seed = the large dark components of the window; one quadric fitted to them; the pane outline = the
   seed's convex hull in the quadric frame, inset 4 mm with 30 mm rounded corners; the full-resolution
   mesh is **iso-cut exactly along that outline** (and along a second outline 16 mm further out for the
   black rubber seal), so pane and seal edges are smooth curves instead of the AI triangles' sawtooth.
   Pane = every face inside the outline that lies on the quadric (25 mm at the edge, up to 60 mm deep
   inside the pane, where the AI surface bulges), whatever its colour or rippled normal;
4. light Taubin smoothing (2); every pane vertex, rim included, projected on its quadric (one smooth pane);
5. ride height per axle: the AI hub becomes the spec tyre radius above the ground (rake);
6. two bodies by collapse decimation of the full-resolution mesh: **race** (`<id>.glb`,
   2048 px texture, inside the race budget with four LOD0 wheels) and **garage** (`<id>_hq.glb`,
   ~140 k triangles, 4096 px); glass and pop-up lid borders re-cut on the full-resolution
   classification;
7. smart UV unwrap per LOD and Cycles EMIT bakes from the full-resolution body:
   * albedo = the AI texture (flat colour only where cleaned: logo / text islands = their
     surroundings, glass + frame seals = black);
   * 3D position and normal per texel -> the recipe ZONES are applied per texel (plate blank,
     badge, KAIJU rear panel / indicator / reverse, lamp tags), so their edges are straight box
     planes or the texture's own colour edges;
   * paint mask = the paint faces refined to the texture's own colour edge; paint detail = luma
     over its local mean (panel gaps, vents; no baked lighting);
8. procedural parts on the atlas: arch liners (front inner wall clears the steering sweep),
   cabin, KITSUNE pop-up housings with xenon projectors + buckets, KAIJU red LED strips;
9. GLB: `NW_Body` (base colour = albedo, emissive slot = mask) + `NW_Glass` + `NW_Atlas`,
   wheel / pop-up hinge / exhaust empties; build report `<id>_build.json`.

In the game (`glb_car.gd`) `NW_Body` becomes the car's paint material running
`nitro_car_body.gdshader`: the same paint uniforms as `nitro_car_paint.gdshader` (garage PAINT
works), texture parts keep the AI colour, lamps light by the mask's tags (`car_lamps.gd`).

See the build reports, `*_clearance.json` and `renders/` for the measured numbers.
