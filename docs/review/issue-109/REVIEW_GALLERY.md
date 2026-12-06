# Issue #109 · A86 workshop — REVIEW GALLERY (work-in-progress checkpoint)

Branch `feat/a86-workshop-engine-synth-v2` · draft PR (not for merge, no release).
Technical report: **[TECHNICAL_REPORT.md](TECHNICAL_REPORT.md)** · full suite: **[FULL_SUITE.md](FULL_SUITE.md)**

| Stage | Status |
|---|---|
| 1 · Wheel Factory 2.0 | DONE (`e90024a`) |
| 2 · KITSUNE & KAIJU | **QA APK candidate v0.1.67 (code 67)**: audit fixes (HQ garage bodies, glass v3, multiplayer reverse lamps); owner phone test pending |
| 3 · Engine Synth 2.0 + startup | **Checkpoint ready for owner listening** (branch `feat/a86-engine-synth-v2-audio`, not in the v0.1.67 APK, no owner pass). Parts 7 + 8 (latest): owner "still an 8/16-bit engine, the start not acceptable, refine revs and load, make an F40" → causes measured against real recordings; starter v6 (the cranking breath through the car's own exhaust, quieter whine), idle v8 (rounder pulse, drifting muffler / tail-pipe modes instead of fixed ringing tones), no zipper in revs, breathing turbo, valve-tick clusters, a reusable F40-style flat-plane twin-turbo profile; four files in `listen_v8/` (`KAIJU_START_AB.ogg`, `KAIJU_IDLE_AB.ogg`, `KAIJU_REVS_LOAD_AB.ogg`, `F40_FULL_CYCLE.ogg`). Part 6: the noise in the new samples traced to the synth's low-rev flow noise and bright valve ticks and removed at the source; the starter's six tones now ride on a broadband whirr (owner: "sounds like an Atari"); two A/B files in `listen_v6/` (`01_KAIJU_IDLE_current_vs_clean.ogg`, `02_KAIJU_START_current_vs_reworked.ogg`). Part 5: high revs measured against real clips; only the 13B rotary differed clearly (its odd shaft orders), fixed by an 8 cm rotor runner lag in its profile, before → new files in `listen_v5_high_revs/`. Part 4: starter v3 (the whine of a real starter, measured on the owner's reference start), low voice v4 (muffler boom, pipe body, longer blow-down, cam-synchronous valve ticks); v3 → new listening files ([status + listening files](03_engine_synth/README.md)). Part 3: low voice v3 tuned against real recordings, start-up v2 (no rev flare unless the throttle is held), each car its own exhaust colour, sound builds (exhaust / cams / intake) |

All images are real renders and captures from the committed assets. None are mock-ups.
Blender = Cycles. Godot = the game's own `CARS.make()` car nodes, `car_lamps.gd` and
`glb_car.gd`, rendered with GL Compatibility under Xvfb.

---

## 1 · Wheel Factory 2.0

Index with every link: [01_wheel_factory/README.md](01_wheel_factory/README.md).

**Designs (Blender)**
![wheel designs](../../car_factory/wheel_factory_v2/renders/sheet_designs.jpg)

**LOD comparison: Blender HQ / LOD0 / LOD1 / LOD2**
![wheel LODs](../../car_factory/wheel_factory_v2/renders/sheet_lods.jpg)

**Godot: LODs from the same camera**
![godot LODs](../../car_factory/wheel_factory_v2/godot/godot_lods_same_camera.jpg)

**Close-ups, staggered fitments, steering with calipers**
![closeups](../../car_factory/wheel_factory_v2/renders/sheet_closeups.jpg)
![stagger](../../car_factory/wheel_factory_v2/renders/sheet_stagger.jpg)
![steer caliper](../../car_factory/wheel_factory_v2/godot/godot_steer_caliper.jpg)

Triangle counts and QA: [qa_report.md](../../car_factory/wheel_factory_v2/qa_report.md) (PASS).
Assets: [game/assets/cars/wheels/v2/](../../../game/assets/cars/wheels/v2/).

---

## 2 · A86 KITSUNE & KAIJU (v2: baked AI texture on a simplified mesh)

### 2.0 Audit fixes for the v0.1.67 QA APK (newest first)
- **Glass v3:** one smooth pane per window, cut along a rounded outline with an even black seal. This
  removed the white streaks, wavy panes and ragged glass–pillar edges.
  [Before / after, mirror check, in-game](02_a86_cars/glass_v3/README.md)
  ![glass in game](02_a86_cars/glass_v3/godot_glass_before_after.jpg)
- **Garage HQ bodies wired:** `model.glb_showroom` was missing, so the garage showed the race body.
  The garage now follows the render quality setting: HIGH / ULTRA load HQ, and the Android default
  MEDIUM keeps the race body. [Loaded body and texture memory](02_a86_cars/garage_probe/README.md)
- **Multiplayer:** the other player's car now shows reverse lamps and rolls backwards (signed speed).
- **Triangles after glass v3:** race view KITSUNE 38 776 / KAIJU 38 255 (budget 42 000); garage
  body 136 178 / 135 745. The table below shows the earlier build.
- **Up to date:** sections 2.4 (Godot) and 2.0 show the current models. Sections 2.1–2.3
  (Blender close-ups, nine views, wireframes) are renders from **before glass v3**. Apart from the
  windows, the body is unchanged.

Method: [docs/car_factory/a86/README.md](../../car_factory/a86/README.md).
Build reports: [KITSUNE](../../car_factory/a86/a86_kitsune_build.json) · [KAIJU](../../car_factory/a86/a86_kaiju_build.json) (+ `.log`).
Clearance: [KITSUNE](../../car_factory/a86/a86_kitsune_clearance.json) · [KAIJU](../../car_factory/a86/a86_kaiju_clearance.json).

**GLB assets:**
- race: [a86_kitsune.glb](../../../game/assets/cars/a86/a86_kitsune.glb) · [a86_kaiju.glb](../../../game/assets/cars/a86/a86_kaiju.glb)
- garage HQ: [a86_kitsune_hq.glb](../../../game/assets/cars/a86/a86_kitsune_hq.glb) · [a86_kaiju_hq.glb](../../../game/assets/cars/a86/a86_kaiju_hq.glb)

Profiles: [game/cars/a86_kitsune.json](../../../game/cars/a86_kitsune.json) · [game/cars/a86_kaiju.json](../../../game/cars/a86_kaiju.json).

| | race body | garage body | race view incl. LOD0 wheels (budget 42 000) |
|---|---:|---:|---:|
| KITSUNE | 28 859 tris, 2048 px | 143 884 tris, 4096 px | **41 241** |
| KAIJU | 26 528 tris, 2048 px | 146 232 tris, 4096 px | **41 282** |

### 2.1 Close-ups: the AI source (left) vs the new garage model (right), same camera
![KITSUNE source vs built](02_a86_cars/blender_closeups_vs_source/a86_kitsune_source_vs_built_hq.jpg)
![KAIJU source vs built](02_a86_cars/blender_closeups_vs_source/a86_kaiju_source_vs_built_hq.jpg)

The "source" side is a render of the owner's own AI concept for comparison. The concept GLBs
are not in the repo. The left side shows the AI model's original plate and badge text, which the
build removes.

### 2.2 Nine orthographic views: front, rear, left, right, top and four 45° views (race LOD0 + wheels, one fixed ortho scale, triangle counts in the header)
![KITSUNE nine](02_a86_cars/blender_nine_views/a86_kitsune_nine_race_lod0.jpg)
![KAIJU nine](02_a86_cars/blender_nine_views/a86_kaiju_nine_race_lod0.jpg)

Blender shows the baked texture colour. In the game the paint areas take the profile colour
(KAIJU: Nardo-style grey), as in 2.4.

KITSUNE pop-ups open:
![KITSUNE pop-ups open](02_a86_cars/blender_nine_views/a86_kitsune_popups_open.jpg)

### 2.3 Wireframes (every triangle, hidden lines removed)
(The thin straight lines in the background are the triangles of the studio backdrop.)

Race LOD0:
![KITSUNE wire](02_a86_cars/blender_wireframe/a86_kitsune_wire_race_lod0.jpg)
![KAIJU wire](02_a86_cars/blender_wireframe/a86_kaiju_wire_race_lod0.jpg)

Garage HQ:
![KITSUNE wire HQ](02_a86_cars/blender_wireframe/a86_kitsune_wire_garage_hq.jpg)
![KAIJU wire HQ](02_a86_cars/blender_wireframe/a86_kaiju_wire_garage_hq.jpg)

### 2.4 Godot (integrated; the race car nodes)
Day, close-ups and steering at 25° (wheel fitment and stance):
![KITSUNE day](02_a86_cars/godot/sheet_kitsune_day.jpg)
![KAIJU day](02_a86_cars/godot/sheet_kaiju_day.jpg)

Paint change on the textured body (KITSUNE red / sky blue, KAIJU signal yellow / deep blue):
![paint](02_a86_cars/godot/sheet_paint_change.jpg)

KITSUNE pop-ups 0 / 50 / 100 % and night:
![popups](02_a86_cars/godot/sheet_kitsune_popups.jpg)

Lamps: night front, night rear, brake, reverse:
![KITSUNE lamps](02_a86_cars/godot/sheet_kitsune_lamps.jpg)
![KAIJU lamps](02_a86_cars/godot/sheet_kaiju_lamps.jpg)

Single frames (PNG): [02_a86_cars/godot/](02_a86_cars/godot/).

Menu hero art (from the in-game models): [KITSUNE](../../../game/assets/ui/v2/hero/car_a86_kitsune.png) · [KAIJU](../../../game/assets/ui/v2/hero/car_a86_kaiju.png).

### 2.5 Before: v1, rejected by the owner (flat colour regions on a ~15k body)
Kept for the record only. This is what the v2 rebuild replaced:
[KITSUNE](02_a86_cars/v1_rejected_flat_colour/a86_kitsune_nine_closed.jpg) ·
[KITSUNE pop-ups open](02_a86_cars/v1_rejected_flat_colour/a86_kitsune_nine_open.jpg) ·
[KAIJU](02_a86_cars/v1_rejected_flat_colour/a86_kaiju_nine_closed.jpg)

---

## 3 · Live Engine Synth 2.0 + engine startup

Synth 2.0 checkpoint, separate from the v0.1.67 APK (which keeps the old sound):
- **Low voice v3** (part 3, after the owner's feedback on part 1):
  - muffler chambers, tail-pipe radiation, flow noise, valvetrain and slow-burn cycles;
  - tuned against real idle recordings (reference analysis only). Its 1/3-octave distance to the real idle is
    3.6–5.5 dB (v0.1.66: 13.8–18.0, part 1: 9.5–12.9; real cars among themselves: 3.7–5.4);
  - above 3,600 rpm the sound is bit-identical to v0.1.66.
- **Engine start-up v2:** OFF → CRANKING → CATCH → RUNNING in 0.95 s.
  - No rev flare unless the throttle is held.
  - A gritty starter that pulses with every compression stroke, then distinct first firings.
- **Sound builds:** exhaust stock / sport / straight, cams stock / fast / race, intake airbox / pod / ITB.
- **Limiter:** tested through the real control path.
- **A/B listening files:** v0.1.66 → part 1 → new, for KITSUNE, KAIJU, N20, RYU-32, 13B and E30, plus start-up
  and build demos.
Status and listening files: [03_engine_synth/README.md](03_engine_synth/README.md).

Videos: none were recorded. The evidence is the stills above plus the reproducible capture
scripts (`game/tests/capture_a86.gd`, `tools/car_factory/blender/render_a86.py`).
