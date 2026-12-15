# Handoff — #160 Phase C step 2: Driver Academy layout v2, LAB overlay, closed-loop driver — Claude Code, 2026-12-15

```text
ISSUE / CLAIM / OWNER: #160 Driver Academy / Phase C. Step-1 claim 7726973738, report 7727156224. Owner feedback 2026-12-15 (relayed in chat): all 5 exercise types approved, placement rejected (no overlapping turns), own space per exercise, use the free centre, retry R56 without lowering margins, keep donuts/eights/routes/access, 10 m / 6 m approved, LAB overlay for the active exercise, no physical obstacles, agent may self-approve a layout that meets the requirements, deliver before/after top-down; continue driver training (target-drift controller, maps per car incl. WiseFab, tyre setups, KAIJU before/after #149, smooth eights, next stage per plan and gates, SAFE/PRO/CONTENT, real control only); do not change QA70 or main.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official, Python 3 + numpy/matplotlib/Pillow.
BASE BRANCH + SHA: step 1 head 04a70c48 on claude/gracious-pascal-148eed (REF LAB 1.3 game/ tree).
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed: 6301e0fe (controller + map harness + planner v2), 18292077 (layout v2, overlay, hub, test, results), fa55a9fb (LAB code commit = REF LAB 1.4 APK source), d65912d1 (workflow + Dev Log).
OTHER OPEN PRs REVIEWED: none opened or changed; no PR; no merge; main / QA70 untouched.
PATHS TOUCHED: game/scripts/track_intel/academy/{nti_drift_controller.gd, nti_academy_boundary.gd (moved from tools), nti_academy_session.gd, academy_layout.json}, game/scenes/labs/nti_ref_academy.tscn, game/scripts/track_intel/reference/nti_ref_lab_hub.gd (DRIVER ACADEMY page), game/tests/track_intel/nti_academy_test.gd, tools/track_intel/academy/{plan_layout_v2.py, export_layout.py, drift_maps.gd, academy_drive.gd, academy_capture.gd, boundary_test.gd}, docs/dev/track_intel/academy/{GATE_C_STEP2.md, README.md (dated pointer), academy_layout_v2.json, phase_c/, evidence/}, content/issue-160/academy-phase-c-step2/v001.
PATHS NOT TOUCHED: park_layout.gd, Park scenes/props, drive model, car profiles, Cargo, progression/saves, QA/STABLE, main.
WHY / USER EVIDENCE: owner rejected the v1 placement (three overlapping orange turns in one NE slot).
IMPLEMENTATION:
  - Layout v2: beam search (10° rotations, 2 m steps, both hands), ≥ 10 m from every Park feature AND every other exercise, ≥ 6 m to the edge line. 5 placed incl. FAST SWEEPER R56 (now fits in the free centre/north); CONSTANT ARC R28 at TRACK 24 m has no place anywhere (tried first and second) and is listed as NOT PLACED — margins not lowered. Self-approved under the owner's delegation; criteria listed in GATE_C_STEP2.md §1.
  - Overlay: hub → DRIVER ACADEMY → exercise → real Drift Park in FREE DRIVE with only that exercise drawn (corridor, edges, dashed centre, start, chequered finish; clip: red/white VIRTUAL wall + see-through curtain + clip window). No collision objects. Virtual boundary marks INVALID with body point/station; HUD with VALID/INVALID, progress, angle, speed, closest approach; ◀ / TO START / ▶; nothing saved.
  - Driver: nti_drift_controller.gd reads path curvature, plans drift direction (links straights < 45 m), holds the angle with gas PI-D, tracks curvature with steer, caps speed v = √(a·R), handbrake entry, spin guard; outputs only steer/gas/brake/handbrake into drive_model.step (120 Hz, 2 substeps). Per-car gains from a seeded tuner.
TESTS (local on fa55a9fb game/ tree):
  - PASS nti_academy_test 57/0 (independent layout re-check from park_layout.gd; real scene on the real Park; overlay 0 collision objects; centre runs VALID, edge runs INVALID with breach, clip 0.54 m counted; hub page and REF LAB 1.4 heading)
  - PASS academy boundary_test 12/0 (after the move into game/)
  - Drift maps: 4 cars × 6 setups × 60 circles = 1440, 0 spins, all repeat-identical; eights 272/1082 transitions smooth (KAIJU after #149 167/260)
  - Academy drives: 360 runs (4 cars × 6 setups × 3 profiles × 5 exercises), 348 VALID, 0 spins, 1 DNF, repeat-identical; clip 58/72 in 0.25–1.0 m with no contact (median 0.70 m, median 3 practice runs), 9/72 over the virtual wall
  - Other suites: see issue-164-1.4-20261215-claude.md
ANDROID / DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending.
STATUS: CODE_READY yes (in REF LAB 1.4 versionCode 5) · CI_PASS yes (run 49540013244, academy 57/0) · APK_DELIVERED yes (artifact 16880710507) · OWNER_PHONE_PASS NOT RUN
GATE C (step 2): layout PASS (self-approved); overlay PASS; maps PASS; target-drift hold PARTIAL (10–20° on most cars, PRO 28° / CONTENT 38° above what most cars hold steadily; targets capped at each car's measured map); eight transitions PARTIAL; contact-free wall approach PARTIAL (58/72).
REGRESSION RISKS: academy scene is a separate LAB scene; the Park and its exercises are unchanged; hub adds one page.
WHAT REMAINS / WHY: higher sustained angle (KITSUNE especially), R19 eight transition lateral error 3–7 m, approach learning with 0 contacts in ≤ 3 runs, then the same driver on the REF LAB circuits with real walls. Owner phone run of the Academy.
NEXT SAFE ACTION: owner drives each exercise in versionCode 5 and confirms or vetoes the self-approved layout.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and before this handoff (2026-12-15)
CONTENT_PLAN: #160 report comment of this session (before/after layout, in-game overlay stills, maps, driver traces)
CONTENT_STATUS: READY_FOR_EDIT (stills + data). Video: CAPTURE_PENDING
STORY: docs/dev/track_intel/content/issue-160/academy-phase-c-step2/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-160/academy-phase-c-step2/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-15_ISSUE-160_ACADEMY-PHASE-C-STEP2 = 1olyFMfDeiCu8RIN6RUw3x0XUmZq7Qiqr; 12 files (ids in the manifest), each verified by returned id, parent and byte size.
BRAKI: no rendered video of the driver (drives run in the drive model without rendering); no owner phone run. Next: rendered replay of the controller on the clip exercise, owner phone drive.
```
