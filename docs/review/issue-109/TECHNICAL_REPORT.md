# Issue #109 · A86 workshop — technical report (review checkpoint, 2026-12-05)

Branch `feat/a86-workshop-engine-synth-v2`; base `qa-channel` 84637c8 (QA v0.1.66). This is a
**work-in-progress checkpoint** published for independent review. It is not a release and it is
not for merge. The evidence gallery is [`REVIEW_GALLERY.md`](REVIEW_GALLERY.md).

Tools: Claude Opus 5.5 (`claude-opus-5-5`) in Claude Code on local Ubuntu; Godot 4.7.2.stable
(GL Compatibility); Blender 5.3.0 as the `bpy` module in the repo `.venv` (Python 3.13, numpy,
scipy, Pillow).

## Status per stage

| Stage | Status | Commit |
|---|---|---|
| 1 · Wheel Factory 2.0 | **DONE** (QA PASS, full suite PASS on the stage 1 tree) | `e90024a` |
| 2 · A86 KITSUNE & KAIJU | **IN PROGRESS.** Built, integrated in the game and tested; v2 bodies **awaiting owner visual acceptance** | this checkpoint |
| 3 · Live Engine Synth 2.0 + startup | **NOT STARTED** | — |
| Wrap-up (CHANGELOG, QA matrix, final handoff) | NOT STARTED | — |

## Completed work

### Stage 1 · Wheel Factory 2.0
See [`01_wheel_factory/README.md`](01_wheel_factory/README.md):
- 8 measured, closed and smooth wheel GLBs (4 designs × 2 fitments), each with HQ / LOD0 / LOD1 /
  LOD2 meshes and real calipers and rotors;
- shared textures and the `nitro_wheel` shader;
- per-axle fitments in `glb_car.gd`;
- QA PASS, with a byte-identical repeat build.

### Stage 2 · KITSUNE & KAIJU (current state)
**Pipeline.** `tools/car_factory/blender/import_ai_car.py --recipe tools/car_factory/data/<id>.json`
runs `a86_recipe.py`. Full method: [`docs/car_factory/a86/README.md`](../../car_factory/a86/README.md).
Inputs are the owner's two AI concept GLBs. They are read only, SHA-256 verified and never committed.
- **v1 (rejected by the owner, 2026-12-05):** about 15k-triangle bodies in flat colour regions. Ragged
  colour borders, crude lamps and a dented fender. Kept only as the "before":
  `02_a86_cars/v1_rejected_flat_colour/`.
- **v2 (current):**
  - the AI model's own texture is baked onto a simplified mesh: Cycles selected-to-active,
    per-LOD smart UV;
  - logos, text and the plate are removed;
  - paint becomes repaintable through a baked mask that follows the texture's own colour edges;
  - lamp zones are tagged per texel through a position/normal bake;
  - glass is real geometry, projected onto a fitted quadric;
  - arch edges are iso-cut along the tyre cylinders.

**Assets** (`game/assets/cars/a86/`):

| | race GLB (`<id>.glb`) | garage GLB (`<id>_hq.glb`) |
|---|---|---|
| KITSUNE body (body / glass / atlas) | 28 859 tris (24 230 / 3 873 / 756), 2048 px | 143 884 tris (130 753 / 12 375 / 756), 4096 px |
| KAIJU body | 26 528 tris (21 564 / 4 388 / 576), 2048 px | 146 232 tris (126 257 / 19 399 / 576), 4096 px |
| **Race view incl. 4 LOD0 wheels + calipers** (Godot test) | **KITSUNE 41 241 / KAIJU 41 282** (budget 42 000) | — |

**Dimensions** (measured on the built GLB, uniform scale, wheelbase **2.400 m** both):

| | KITSUNE | KAIJU |
|---|---|---|
| Length × width (overall) × height | 4.360 × 1.987 × 1.359 m | 4.305 × 1.946 × 1.432 m |
| Track front / rear | 1.699 / 1.678 m | 1.691 / 1.670 m |
| Wheels front / rear | TRI-03 crimson 225/45R16 8J / 245/40R16 9J | mesh cyan 235/45R16 8.5J / 265/40R17 9.5J |
| Ride height | AI hub → spec tyre radius per axle: front −10.5 mm, rear −17.9 mm | front −5.5 mm, rear +9.6 mm (rake 0.36°); rear arch trimmed for the 265/40R17 |

**Game integration:**
- catalog entries;
- profiles `game/cars/<id>.json`, with the owner's tuning tables (PS check: 419.8 PS @ 7800 vs 420
  stated; 649.6 PS @ 6800 vs 650 stated);
- calibrated drive model;
- `nitro_car_body.gdshader` (textured body, same paint uniforms as the paint shader);
- lamp presets via `car_lamps.gd`. KITSUNE has white xenon pop-ups: closed when off, animated
  0.45 s, beams only when fully open, independent yellow fogs. KAIJU has fixed yellow headlamps,
  yellow fogs and dual red LED rear strips;
- reverse lamps, brake lamps, paint change in the garage, HQ body in the garage, hero art and
  thumbnails.

## Test results (this checkpoint)

| Test | Result |
|---|---|
| `game/tests/a86_cars_test.gd` (headless) | **PASS**: catalog, PS check, characters, REAL_POWER, GLB on the ground with fitments **inside the race budget**, lamp tags + presets, pop-ups, fixed lamps, reverse, paint change, garage |
| `tools/run_godot_checks.sh` full suite (fresh `XDG_DATA_HOME`) | **PASS** after one fix: run 1 caught 22 clipped garage card names (7 cars in the row), fixed in `garage.gd`, then the rest of the suite passed. Details in [`FULL_SUITE.md`](FULL_SUITE.md) |
| Wheel clearance (`a86_clearance.py`, static, exact BVH overlap) | at rest all clear: KITSUNE 18.9–22.5 mm, KAIJU 8.6–17.6 mm. KITSUNE full lock clear (5.4–6.9 mm). Mid-lock contact: see known problems |
| Wheel QA (stage 1) | PASS |
| Android / Web device, frame time on a phone | **NOT RUN** (no handset used) |
| Owner visual acceptance of the v2 bodies | **PENDING** |

## Known problems and proposed solutions

1. **Front tyre touches the arch at mid steering lock.** Static, at the game's lock:
   - KITSUNE: 0–1.7 mm at ±18.5°, clear at full lock.
   - KAIJU: 0–4.5 mm at ±18°, and 17–18 faces touching (0 mm deep) at ±36°.

   *Fix:* cut the front arches along the **swept volume** of the tyre over the steering range
   instead of the straight cylinder, and move the liner wall to that sweep.
2. **Painted-in reflections in the AI textures.**
   - Spoiler lip, rear deck and a few window-frame spots still show light or dark streaks baked
     into the source texture.
   - The KAIJU rear panel (white reverse block, orange indicator) is a flat colour zone by spec,
     so it looks blocky next to the AI lamps.

   *Fix:* (a) per-zone texture clean-up masks (fill with the zone median and keep the detail map
   only for real seams); (b) optionally keep the AI lamp texture on the KAIJU rear and only tag
   it. Owner's choice.
3. **The garage HQ GLBs are heavy:** 12.1 / 13.4 MB plus extracted 4096 px textures.

   *Fix:* reduce the HQ texture to 3072 px or KTX2 and the HQ body to about 100k, if the
   owner's phone needs it. Not measured on a phone yet.
4. **No real-device frame-time measurement** for the textured body shader. *Fix:* the owner's
   Android run (the profile is ready).
5. **Engine synth not started** (stage 3). See [`03_engine_synth/README.md`](03_engine_synth/README.md).

## Remaining tasks
- Owner acceptance of the v2 bodies; the fixes 1–2 above if requested.
- Stage 3 complete: harness, before WAVs, synth 2.0, startup state machine, after WAVs, FFT /
  engine-order analysis, tests, commit.
- Wrap-up: CHANGELOG.md, HANDOFF.md, docs/QA_MATRIX.md, final handoff, tests on the final commit,
  draft PR description update. No merge, no release.

## Commits
See the PR and `git log`: `e90024a` (stage 1), `b5b13cd` (stage 2 recipe WIP), then the
checkpoint commit `[A86 checkpoint]` that adds the v2 bodies, the integration and this evidence.
