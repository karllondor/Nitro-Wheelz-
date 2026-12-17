# Handoff — #161 Phase D, PRO driver on REF-01 Ferropolis — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #161 Phase D. Dispatch by the owner in chat on 2026-12-16: "Dobra zacznij trenować naszego drivera". Claim comment 7789897812 (2026-12-17). Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (headless, --fixed-fps 120, Dummy audio; Movie Maker under xvfb + opengl3 / Mesa llvmpipe for the video), Python 3 + matplotlib (figures), ffmpeg (video derivatives).
BASE BRANCH + SHA: claude/gracious-pascal-148eed @ 712499f8 (REF LAB 1.5 handoff).
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. Pre-registration 0bd2c858. Driver/harness commits a6383187, a320f85f, c2799fcd, 3be17d1d. Results 985c419d. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; main / QA70 untouched. KAIJU #149 not merged (production KAIJU only).
PATHS TOUCHED (all new, claimed): game/scripts/track_intel/driver/{nti_ref_plan.gd, nti_ref_pro_plan.gd, nti_ref_pro_session.gd, nti_pro_controller.gd, nti_ref_driver.gd}, game/tests/track_intel/nti_driver_test.gd, tools/track_intel/driver/{ref_train.gd, ref_driver_capture.gd}, docs/dev/track_intel/driver/{PHASE_D_PREREG.md, PHASE_D_REF01_RESULTS.md, plans/, runs/REF-01/}, docs/dev/track_intel/content/issue-161/phase-d-ref01/v001.
PATHS NOT TOUCHED: the #157 pro_driver files (subclassed only), drive model, car profiles, race / scoring / saves, the reference judge and score, track and layout files, Academy, the REF LAB hub (no AI DRIVER entry: no validated PRO), APK workflow for the driver (the app does not load the driver).
WHY / USER EVIDENCE: the owner asked to start training the driver after the REF LAB 1.5 phone check. The protocol and gates are pre-registered (PHASE_D_PREREG.md @ 0bd2c858, before any practice run). They were not changed after the results.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_ref_pro_session.gd attach_reference(): the #157 session (inputs via InputMap, isolation, safety, MPC controller) with a reference plan and two profile numbers (clearance_m 0.35, line_pull 0.05).
  - nti_ref_pro_plan.gd _target_line() / _drift_reference(): the official reference line plus the learned offsets; drift direction from the briefing (left IZ1–OZ4, right OZ5, left OZ6–OZ8); a base angle in every OZ window.
  - nti_ref_plan.gd zone_targets() / apply_zone_line() / direction() / to_json() / from_json(): the zone line from the judge's car footprint, the briefing direction, and the plan file format.
  - ref_train.gd: practice (ILC on lateral offset + speed scale; drives the JSON form of the plan; stops at the first run clean by S1–S3; --start-plan / --first continue a series inside the 40-run budget), assess (3 fresh loads, gates S1–S3, S5, P1–P3), old (#157 PRO/SAFE), baseline; per-tick telemetry dumps.
  - ref_driver_capture.gd: Movie Maker capture of an assessed run. It prints the same trace hash as the assessment.
  - nti_pro_controller.gd / nti_ref_driver.gd: the earlier Academy-based controller. Superseded; nothing loads it.
RESULTS (REF-01, stock, PRO; details docs/dev/track_intel/driver/PHASE_D_REF01_RESULTS.md):
  - KITSUNE: practice 26/40. Assessment #2: CLEAN, NOT PRO (S1–S5 PASS; P1 FAIL 23.5° mean; P2 FAIL; P3 PASS). Trace f88ba2eb86bf ×3. Assessment #1 (the plan saved for run 19) = FAIL because of a harness defect (1 mm rounding of the saved plan). Fixed, disclosed, both reported.
  - KAIJU (production): practice 18/40. CLEAN, NOT PRO (S1–S5 PASS; P1 FAIL 29.7°; P2 FAIL; P3 PASS 0.37 m / 1.00). Trace 7914f7cb6a1b ×3.
  - LADA red: practice 40/40, no clean run (best reach 375 m). Assessed best plan FAIL (5 race / 7 judge contacts, reverse). Root cause: the left→right transition into OZ5 (the path turns tighter than the road at s 373–375).
  - Old #157 driver (one run each): PRO FAIL on all 3 cars (contacts); SAFE clean at ~3° (no drift, P gates far off).
  - PRO = HOLD. P2 (rear bumper ≤ 0.6 m) conflicts with S2 (no contact) and the P1 max of 55° through the car's own footprint: a corner is half_width·cos β closer than the bumper centre. Pre-registration defect; owner decision (a/b/c in the results doc). The gate is not lowered.
  - SAFE / CONTENT not derived (no validated PRO). Held-out REF-04 / REF-05: no runs, no tuning.
TESTS:
  - PASS nti_driver_test 15/0 (S4 input-only scan incl. scanner self-test; #157 base isolation writes only; plan JSON round trip exact; real-scene drive presses throttle + steering; two fresh loads same trace).
  - PASS scope_check.sh.
  - S5 by the harness: 3/3 identical hashes for every assessed car. The video capture reproduced the KAIJU assessed hash 7914f7cb6a1b (rendered at 60 fps, physics 120 Hz).
  - NOT RUN: physical Android (the driver is not in the app), Xbox controller, Windows.
ANDROID / WEB / DESKTOP DEVICE PROOF: not applicable (no app change). All runs headless on the desktop, plus one offline render.
APP VERSION / ARTIFACT LINK: no new APK for Phase D. REF LAB 1.6 (versionCode 7, #164) contains early driver files but does not load them.
STATUS: PRO HOLD (gate conflict + P1); KITSUNE and KAIJU CLEAN, NOT PRO; LADA FAIL
REGRESSION RISKS: none in the app (new files only, not loaded). Bug found, not fixed: the #157 isolation flag makes the LAB session show a frozen REFERENCE RESULT panel during an AI run. Visual only; fix it before an AI DRIVER view goes into the hub.
DISCLOSURES: about 77 KITSUNE practice runs with the superseded Academy-based controller plus diagnostic runs shaped the controller, so KITSUNE is not a blind test. Common settings (clearance 0.35, line pull 0.05, speed floor 0.55, learning gains) were set on KITSUNE. KITSUNE run 20 ran past the first clean run (harness did not stop yet). KITSUNE was assessed twice (FAIL, then CLEAN after more practice inside the budget).
WHAT REMAINS / WHY: owner decision on P2 (a keep / b amend to the closest body point / c judge change). Then: raise the drift angle into 32–45° (P1); LADA transition into OZ5; fix the result-panel interaction; only then an AI DRIVER watch entry, SAFE / CONTENT derivation and the held-out tracks.
NEXT SAFE ACTION: wait for the owner's P2 decision. Do not lower gates and do not run REF-04 / REF-05.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: claim comment 7789897812. Before = old driver and untuned traces; attempt = practice progression; after = the assessed run as a trace plus a genuine offline render (portrait 1080×1920, no music, uncut).
CONTENT_STATUS: WAITING_FOR_UPLOADER (video original + edit master). The charts and the review preview are READY_FOR_EDIT.
STORY: docs/dev/track_intel/content/issue-161/phase-d-ref01/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-161/phase-d-ref01/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-161_PHASE-D-REF01-PRO-DRIVER = 1AWOCTXo7ZO24IFNds0imr4Vaky_avB18. Uploaded and verified by id, parent and byte size:
  - ref01-kaiju-traces-before-after__v001.png = 1S_DROD041fa4hruXqgpNaN600IQs2ysb
  - ref01-practice-progression__v001.png = 1C_TP-bFKSps7bvwQcDaaI6nH8J0Uj_SX
  - 33 s review preview mp4 (7 007 315 bytes) = 1r6R3dxTuUXHWiQqxbxky5AtrVJzKC4Ol
  Staged for the central uploader (SHA256SUMS + TRANSFER.md): /tmp/claude-0/s/030147162281/scratchpad/UPLOADER_PACKAGE_issue161_phased_v001:
  - Movie Maker original AVI, 576 359 326 bytes, sha256 b6a7715c…1b51e
  - CRF 14 edit master MOV, 247 790 976 bytes, sha256 bdf80f4c…ac19a
BRAKI: the two full-quality video files are not on Drive yet (over the ~7.5 MB connector limit; central uploader; the staging disappears when the container is reclaimed, and the run can be re-rendered from the committed plan with the same trace hash). No video of the old driver or the untuned run, only traces.
```
