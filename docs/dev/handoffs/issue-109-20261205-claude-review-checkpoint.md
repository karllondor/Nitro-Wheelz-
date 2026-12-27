# Issue #109 · A86 workshop — review checkpoint handoff (Claude Code)

Owner request 2026-12-05: publish the work in progress for independent review (ChatGPT + owner)
without waiting for the whole workshop. Earlier handoff (stage 1 + stage 2 start):
`issue-109-20261205-claude.md` (not modified). Gallery: `docs/review/issue-109/REVIEW_GALLERY.md`.

```text
ISSUE / CLAIM / OWNER: #109 (A86 workshop), claim by claude-opus-5.5 on branch feat/a86-workshop-engine-synth-v2.
MODEL / TOOL VERSIONS: Claude Opus 5.5 (claude-opus-5-5) in Claude Code, local Ubuntu (Linux 7.0);
  Godot 4.7.2.stable (GL Compatibility); Blender 5.3.0 bpy in the repo .venv (Python 3.13, numpy, scipy, Pillow).
BASE BRANCH + SHA: qa-channel 84637c8 (+ d5b9943 task spec).
WORK BRANCH + HEAD SHA: feat/a86-workshop-engine-synth-v2 — the checkpoint commit "[A86 checkpoint]" (SHA in the PR / git log).
OTHER OPEN PRs REVIEWED: gh pr list on 2026-12-05: #115-#121 (v0.1.67 tasks: sky, terrain lab, lighting 2.0,
  replay, UI polish, multilevel tracks, barriers) and older drafts. #117 "Vehicle Lighting 2.0" may touch
  car_lamps.gd / lamp shaders. This branch changes car_lamps.gd (tag mode for A86 cars only;
  other cars keep the position-based path) and nitro_car_atlas.gdshader (lamp_tags uniform, default
  false = unchanged behaviour). Expect a merge conflict to resolve there, not a behaviour clash.
PATHS TOUCHED (stage 2):
  tools/car_factory/blender/a86_recipe.py (new), a86_clearance.py (new), render_a86.py (new; --wire),
    import_ai_car.py (--recipe), nwcf.py (swatches); tools/car_factory/data/a86_kitsune.json, a86_kaiju.json
  game/assets/cars/a86/** (race + garage GLBs, Godot-extracted textures, .import)
  game/assets/shaders/nitro_car_body.gdshader (new), nitro_car_atlas.gdshader (lamp-tag mode)
  game/scripts/vehicles/glb_car.gd (NW_Body -> textured paint material, glb_showroom, pop-ups, lamp mechanics),
    car_catalog.gd (two entries), game/scripts/lighting/car_lamps.gd (tag mode, pop-ups, reverse),
    game/scripts/ui/garage.gd (studio exposure; car card names fit their card, _fit_caption)
  game/cars/a86_kitsune.json, a86_kaiju.json (new profiles)
  game/assets/ui/v2/hero/car_a86_*.png, hero_boxes.json (two new entries)
  game/tests/a86_cars_test.gd (new, added to run_godot_checks.sh), capture_a86.gd (new, display tool),
    physics_modes_test.gd (A86 cars in the stability list; identity run lifts at 95 km/h), render_ui_v2_art.gd (exposure)
  docs/car_factory/a86/** (README, build reports / logs, clearance), docs/review/issue-109/** (evidence)
PATHS NOT TOUCHED: approved references, other car profiles / GLBs, physics model code, audio code
  (stage 3 not started), main, release files. The source AI GLBs stay outside the repo.
WHY: spec section 2. Owner rejected v1 (flat-colour regions on ~15 k bodies, jagged edges, dent) and chose
  "texture + more polygons", with close-up acceptance before further integration. The owner later
  asked to publish this WIP checkpoint, unfinished versions included.
IMPLEMENTATION: docs/car_factory/a86/README.md; a86_recipe.main / bake_source / lowpoly / bake_pair /
  texel_zones / mask_texture / popup_parts / iso_cut_fast; glb_car.gd _body_material; car_lamps.gd _apply.
TESTS: see docs/review/issue-109/TECHNICAL_REPORT.md and FULL_SUITE.md.
  PASS a86_cars_test (race view 41 241 / 41 282 tris <= 42 000).
  Full suite: PASS after a garage caption fit fix (run 1 caught 22 clipped card names); see FULL_SUITE.md.
  NOT RUN: Android / Web device, frame time on a phone.
ANDROID / WEB / DESKTOP DEVICE PROOF: desktop Linux only (headless + Xvfb captures).
APP VERSION / ARTIFACT LINK: none built (no release).
REGRESSION RISKS: car_lamps.gd / glb_car.gd shared with every GLB car; the new paths are gated on
  model.lamps.preset / NW_Body material and the suite covers the other cars. Repo +~56 MB binary (46 MB game assets + 10 MB evidence)
  (HQ GLBs and 4096 px textures).
WHAT REMAINS / WHY: owner visual acceptance of the v2 bodies; front arch swept-volume cut (mid-lock
  contact up to 1.7 mm KITSUNE / 4.5 mm KAIJU); texture clean-up of painted-in reflections; stage 3
  (engine synth 2.0 + startup state machine, WAVs, analysis, tests); wrap-up docs.
NEXT SAFE ACTION: stage 3 on this branch (only engine_synth.gd / drive_audio.gd + new audio tests);
  do not rebuild the A86 bodies unless the owner asks for changes.
```
