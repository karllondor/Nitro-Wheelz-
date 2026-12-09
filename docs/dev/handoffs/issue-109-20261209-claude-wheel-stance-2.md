# Issue #109 · Wheel stance 2 · handoff (Claude, 2026-12-09)

```text
CHECKPOINT: Wheel Factory & Tuning (issue #109 owner brief 2026-12-09), closed. No new features after this.
BRANCH / PR: experiment/wheel-stance-2, PUSHED to origin 2026-12-09 (no PR opened, no issue claim comment). Final SHA: see `git log -1` of the branch; planning note: docs/dev/handoffs/NOTE-for-GPT-wheel-standard-20261209.md. Base 602af33 (agent/developer-quick-panel). Commits: d59f175, 7e711dc, a2917cf, 93a9006, 88df777, ea4c63f (duplicate merge) + this handoff commit = branch HEAD.
PR #149 also edits game/cars/a86_kaiju.json (handling block); this branch edits its model/wheel lists (expect a trivial merge).

VISUAL CHANGES (no effect on driving):
 - stretched tyres, wheels out of the arches, A86 arch liner fix, garage camera zoom to the wheel
 - wheel atlas 1024x2048, 9 designs + 8 legacy ids as aliases, 49 GLBs (47 MB)
 - designs: NW-BLADE (3-spoke), NW-STAR (5-spoke), NW-WEAVE (mesh) [merged colour duplicates], NW-HEX, NW-RAZOR, NW-TURBO, NW-DEEP, NW-LACE, NW-GRID (all designs now NW- named)
 - wheel colour editor (15 colours, per car, user://nitro_stance.cfg), nitro_wheel.gdshader paint mask
 - replay stores and shows the stance/kit/colour of the recorded run (optional validated meta.stance; NWR format unchanged)
PHYSICS CHANGES (STANDARD kit + default stance = identical to base):
 - car_stance.gd grip model: camber optimum -3 deg, 0.004/deg^2, spacers +0.08 %/mm up to 20 mm (ESTIMATES, not measured)
 - steering kits change the real steering lock via car_catalog.configure_model (steering_kits.json); kit lap times are NOT yet a separate score class (owner: separate later, with car classes)
SCOPE vs OPUS Engine System 2.1: no engine, power, gearbox, drivetrain or OPUS file touched (checked by file list against base). Overlap is limited to car_catalog.gd (grip/lock hooks only) and game/cars/*.json (wheel lists). Integrate either one first.
NOT TOUCHED: scoring, garage / progression saves, multiplayer protocol, version files.
TESTS (clean XDG profile each, after the merge): PASS wheel_factory_v2_test (49 GLBs), wheel_stance_test, garage_stance_test, a86_cars_test, factory_models_test, e30_factory_car_test, check_project.py. PASS before the merge (not re-run): physics_modes_test, creative_tools_test, replay recording/storage/integration/studio. NOT RUN: full run_godot_checks.sh, phone, APK, frame time, replay render of a recoloured wheel.
REGRESSION RISKS: draw-call / triangle budgets raised for E30, Lada, RYU (see REPORT); legacy wheel ids alias v2 designs (an old SILVER/GUNMETAL id now shows the merged design in its default colour, e.g. E30 signature mesh is now NW-WEAVE cyan until recoloured); kit angle exceeds the physical lock (look only); +~23 MB in wheel GLBs.
NEXT (not started): phone review build, APK size, kit score class, default colour per alias.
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
