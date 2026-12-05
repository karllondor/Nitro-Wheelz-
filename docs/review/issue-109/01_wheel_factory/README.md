# Issue #109 · Stage 1 · Wheel Factory 2.0 — evidence index

Status: **DONE**, committed in `e90024a` ("Wheel Factory 2.0: measured, smooth v2 wheel set with LODs
and real calipers (#109 stage 1)"). Nothing in stage 1 was rebuilt for this review: the evidence
below is the committed evidence of that stage, linked in place (not copied).

| What | Where |
|---|---|
| Method, conventions, fitment and LOD tables | [`docs/car_factory/wheel_factory_v2/README.md`](../../../car_factory/wheel_factory_v2/README.md) |
| QA report (triangles per LOD, fit, closedness, symmetry, smoothness, repeat build) | [`qa_report.md`](../../../car_factory/wheel_factory_v2/qa_report.md) · [`qa_report.json`](../../../car_factory/wheel_factory_v2/qa_report.json) |
| Build report | [`build_report.json`](../../../car_factory/wheel_factory_v2/build_report.json) |
| Source measurements (AI wheel, reference only) | [`source_measurements.png`](../../../car_factory/wheel_factory_v2/source_measurements.png) |
| Blender renders: four designs | [`renders/sheet_designs.jpg`](../../../car_factory/wheel_factory_v2/renders/sheet_designs.jpg) |
| Blender renders: close-ups | [`renders/sheet_closeups.jpg`](../../../car_factory/wheel_factory_v2/renders/sheet_closeups.jpg) |
| Blender renders: LOD comparison (HQ / LOD0 / LOD1 / LOD2) | [`renders/sheet_lods.jpg`](../../../car_factory/wheel_factory_v2/renders/sheet_lods.jpg) |
| Blender renders: staggered fitments | [`renders/sheet_stagger.jpg`](../../../car_factory/wheel_factory_v2/renders/sheet_stagger.jpg) |
| Godot: LODs from the same camera | [`godot/godot_lods_same_camera.jpg`](../../../car_factory/wheel_factory_v2/godot/godot_lods_same_camera.jpg) |
| Godot: rotation per design | [`five05_black`](../../../car_factory/wheel_factory_v2/godot/godot_rotation_wheel_five05_black.jpg) · [`five05_silver`](../../../car_factory/wheel_factory_v2/godot/godot_rotation_wheel_five05_silver.jpg) · [`mesh_cyan`](../../../car_factory/wheel_factory_v2/godot/godot_rotation_wheel_mesh_cyan.jpg) · [`tri03_crimson`](../../../car_factory/wheel_factory_v2/godot/godot_rotation_wheel_tri03_crimson.jpg) · [`rotation_symmetry.json`](../../../car_factory/wheel_factory_v2/godot/rotation_symmetry.json) |
| Godot: showroom cars, steering with calipers | [`godot_showroom_cars.jpg`](../../../car_factory/wheel_factory_v2/godot/godot_showroom_cars.jpg) · [`godot_steer_caliper.jpg`](../../../car_factory/wheel_factory_v2/godot/godot_steer_caliper.jpg) |
| Wheel GLBs (8 fitments) + shared textures | [`game/assets/cars/wheels/v2/`](../../../../game/assets/cars/wheels/v2/) |
| Tests | `game/tests/wheel_factory_v2_test.gd` (in `tools/run_godot_checks.sh`) |

## Triangles per LOD (from qa_report.md)

| wheel | HQ | LOD0 | LOD1 | LOD2 | caliper HQ / LOD0 |
|---|---:|---:|---:|---:|---:|
| five05 (black / silver) 225/45R16 8J | 28 932 | 3 184 | 888 | 594 | 764 / 108 |
| five05 (black / silver) 245/40R16 9J | 29 508 | 3 304 | 984 | 594 | 764 / 108 |
| mesh cyan 235/45R16 8.5J (KAIJU front) | 32 652 | 3 552 | 984 | 594 | 764 / 108 |
| mesh cyan 265/40R17 9.5J (KAIJU rear) | 33 196 | 3 608 | 984 | 594 | 764 / 108 |
| TRI-03 crimson 225/45R16 8J (KITSUNE front) | 27 478 | 2 897 | 792 | 594 | 764 / 108 |
| TRI-03 crimson 245/40R16 9J (KITSUNE rear) | 28 054 | 3 077 | 888 | 594 | 764 / 108 |

QA result: **PASS** (8/8 wheels; repeat build 12/12 files byte-identical; every tyre closed in every
LOD; sub-pixel silhouette error at the distance where each LOD is shown).
Not run: Android / Web device, owner visual acceptance of the wheels on their own.
