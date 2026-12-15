# Handoff — #160 Phase C step 1 (Academy survey, layout proposal, calibration v1, boundary logic) — Claude Code, 2026-12-15

```text
ISSUE / CLAIM / OWNER: #160 NITRO DRIVER ACADEMY. Claim comment 7726973738. Owner: karllondor (chat 2026-12-15: "continue to driver training").
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official.ed1daf0bf; Python 3 + numpy/matplotlib/Pillow.
BASE BRANCH + SHA: claude/gracious-pascal-148eed @ baf69daa (REF LAB 1.3; game/ = 11839b6e).
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed (see the commit that adds this file).
OTHER OPEN PRs REVIEWED: none opened or changed; no PR, no merge.
PATHS TOUCHED: tools/track_intel/academy/{park_survey.gd, plan_layout.py, calibrate.gd, nti_academy_boundary.gd, boundary_test.gd}, docs/dev/track_intel/academy/, docs/dev/track_intel/content/issue-160/academy-phase-c-step1/v001/, this handoff.
PATHS NOT TOUCHED: all of game/ (Park, Cargo, physics, car profiles, scoring, saves, LAN), QA/STABLE, workflows.
WHY: Phase C requires an annotated layout before any paint or placement, plus repeatable calibration and correct boundary logic.
IMPLEMENTATION:
  - park_survey.gd: real Park footprint dump + top-down render.
  - plan_layout.py: Builder-sized exercises (R = CELL_M/2 = 28; ROAD 12 / TRACK 24); raster clearance search; JSON + annotated figure.
  - calibrate.gd: game configure_model, 120 Hz / 2 substeps, 64 probes per car, physics fingerprint, repeat check; KAIJU #149 BEFORE vs exact 1.2 KAIJU_PATCH (isolated).
  - nti_academy_boundary.gd: windowed branch-safe projection; body corners and bumpers; breach invalidates the run (no collision); virtual-wall clip distance.
TESTS:
  - PASS boundary_test.gd 12/0
  - PASS calibrate.gd: 4/4 configurations repeat identical
  - PASS scope_check.sh
  - Park/game regressions: no game/ change (Godot suite 130 PASS on 0859773b for 1.3)
  - NOT RUN: closed-loop drift envelopes (angle–speed–radius); Android; owner review
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN (no app change).
APP VERSION / ARTIFACT LINK: none (no build; the latest LAB build is REF LAB 1.3 versionCode 4).
REGRESSION RISKS: none in the game (tools only). The proposal's clearances depend on the survey export; rerun park_survey.gd if the Park changes.
WHAT REMAINS / WHY:
  - owner layout decision (approve / move / drop each exercise; paint vs overlay-only; runoff targets);
  - closed-loop hold probes for drift envelopes and figure-eight transitions;
  - then wire the boundary module and the approved exercises into a LAB-only Academy mode.
NEXT SAFE ACTION: wait for the owner's layout decision on #160. Gate C is not passed; do not start Phase D.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7), read 2026-12-15
CONTENT_PLAN: #160 comment 7726973738
CONTENT_STATUS: READY_FOR_EDIT (stills + traces); video CAPTURE_PENDING
STORY: docs/dev/track_intel/content/issue-160/academy-phase-c-step1/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-160/academy-phase-c-step1/v001/manifest.json
DRIVE: folder 1Wik_Tdq4DJEOYxpmscXbGNxUq8sSShAR; files 1HxMJZMDrXP3V2QtvWc9pxCKlQpsCukAa (park before), 1cvsfjpNUihCcgD20Tz2EFHVjw628Jlde (proposal), 1ofe95D4pUXGKc9y0hCnO-Rk7Dm1K1q1W (calibration maps), 174ioC6HpErt3aEwVYd0GkzlpmZfLSxkL (raw traces zip). Each verified by id, parent and size.
BRAKI: no driving clip until an exercise is placed after the owner's approval.
```
