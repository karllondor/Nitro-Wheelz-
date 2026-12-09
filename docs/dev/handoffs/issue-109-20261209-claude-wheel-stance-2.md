# Issue #109 · Wheel stance 2 · handoff (Claude, 2026-12-09)

```text
ISSUE / CLAIM / OWNER: #109 owner brief 2026-12-09 (stretched tyres, camber, steering kits, wheels out of arches). No issue claim comment posted; NOT pushed.
BASE + BRANCH: agent/developer-quick-panel 602af33 -> experiment/wheel-stance-2 (local). PR #149 also edits game/cars/a86_kaiju.json (handling block); this branch edits its model block.
PATHS TOUCHED: tools/car_factory/blender/{wheel_factory2,build_wheels_v2}.py, game/assets/cars/wheels/v2/**, game/cars/*.json + models/*.json, game/cars/steering_kits.json, game/scripts/vehicles/glb_car.gd, game/tests/{wheel_stance,wheel_factory_v2,factory_models,e30_factory_car}_test.gd, docs/review/wheel-stance-2/.
TOUCHED LATER (rounds 2-4): player drive model grip/lock via car_catalog.configure_model (default stance and STANDARD kit unchanged), garage tabs (tuning_panel.gd, garage.gd), replay recorder/stage/store (optional meta.stance), nitro_wheel.gdshader, wheel atlas (1024x2048) + 6 new designs + wheel colour editor, car_stance.gd (own save file user://nitro_stance.cfg).
NOT TOUCHED: scoring, garage / progression saves, multiplayer protocol, version files.
TESTS: PASS wheel_stance_test, garage_stance_test, wheel_factory_v2_test, factory_models_test, e30_factory_car_test, a86_cars_test, physics_modes_test, creative_tools_test (full, clean profile), replay recording/storage/integration/studio tests (clean profile), check_project.py. NOT RUN: full run_godot_checks.sh, phone, APK, frame time.
REGRESSION RISKS: draw-call / triangle budgets raised for E30, Lada, RYU (see REPORT); legacy wheel ids alias v2 designs; kit angle exceeds the physical lock (look only).
NEXT: owner looks at the renders, then a review build on a phone; decide the kit lock vs physics; point me at the black bumper strips.
```

## Dev Log content handoff

```text
WORKFLOW_REF: main 3582a3e3307eaa48db19a7dd3d1ab9b8fb166835 (v2.1); drive-config.json read at the same commit (root 16kjqT6myF2dVagWOTrdq536Ry8WX8e4R).
CONTENT_PLAN: before = flat legacy wheels, camber 1-4 deg, wheels recessed; after = stretched tyres, drift camber, wheels out, steering kits. Capture = Blender renders of the game's mount.
CONTENT_STATUS: WAITING_FOR_UPLOADER (no Drive connector here; nothing uploaded).
STORY / MANIFEST: not written as separate files: the staged package carries SHA256SUMS.txt; Dotek's STORY is still to do.
DRIVE: staged at /home/karll/NITRO Wheelz/content-staging/2026-12-09/wheel-stance-2/v001/ (original quality, SHA256SUMS.txt inside).
BRAKI: upload and Drive verification; STORY + manifest.json; any phone capture; a BEFORE render of the old wheels.
```
