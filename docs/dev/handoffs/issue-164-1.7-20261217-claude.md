# Handoff — #164 REF LAB 1.7 (versionCode 8) — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.7, with #161 Phase D. Owner decision "OWNER DECISION — PHASE D CONTINUE" in chat on 2026-12-17, point 7: "Fix the persistent zero-score overlay." "Prepare a selectable AI DRIVER mode so I can watch the trained driver in the LAB." "Include vehicle selection, driver profile, camera selection and optional telemetry." Preserve QA70 and main. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (local + CI), Python 3, Android build-tools 35.0.1 apksigner (CI), ffmpeg (renders).
BASE BRANCH + SHA: REF LAB 1.6 (game tree a320f85f, workflow 6818dd99, handoff issue-164-1.6-20261217-claude.md) on claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. APK source game tree 84db487f10b61faad3c215b196010813998b73b9. Workflow commit b7ab2a6c4f7f3663af757e100ed0827de7fb8605. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; main / QA70 / STABLE untouched.
PATHS TOUCHED: game/scripts/track_intel/reference/{nti_ref_lab_hub.gd, nti_ref_session.gd}, game/scripts/track_intel/driver/ (AI DRIVER + the #161 driver, checkpoints/), game/tests/track_intel/{nti_ai_driver_test.gd, nti_driver_test.gd, nti_academy_test.gd}, tools/track_intel/driver/ai_driver_capture.gd, .github/workflows/nti-ref-lab-apk.yml.
PATHS NOT TOUCHED: production race scene / race.gd, drive model, car profiles, the #157 pro_driver files, the reference judge and Reference Score, NITRO CLASSIC scoring, track and layout files, saves, QA / STABLE packages and signers, production export presets, main.
WHY THIS FIX / USER EVIDENCE: the owner's point 7. The zero-score overlay: the #157 driver keeps race.results_open set as its isolation flag, so the LAB showed the REFERENCE RESULT panel frozen at 0 from the start of every AI run (found and disclosed in the Phase D step-1 handoff).
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_ref_session.gd _process(): while a LAB-attached driver ("Nitro Pro Driver") is in the race, the reference result opens only at the finish. _show_results() labels it "AI DRIVER RUN · <profile> · θ <verdict> (trained on REF-01) · not the player's run, not recorded". _build(): attaches the AI DRIVER once the track is built and warm.
  - nti_ref_lab_hub.gd: AI DRIVER page (track: REF-01 ★ trained, REF-02, REF-03, REF-06, REF-07; REF-04 Mondello / REF-05 Warsaw locked as held-out tests; car KITSUNE / LADA / KAIJU; profile SAFE / PRO / CONTENT with the checkpoint verdict; camera; telemetry on/off); drive_ai() starts a stock-setup run with the recorder off. Hub heading now "REF LAB 1.7" (1.6 still showed "REF LAB 1.5").
  - nti_ref_ai_driver.gd: loads the bundled checkpoint (game/scripts/track_intel/driver/checkpoints/theta_REF-01_<car>_<profile>.json), builds the plan from the chosen track's own geometry + briefing + θ, attaches the #157 session (InputMap actions only, seed 1); telemetry panel (angle vs target, speed, rear-to-wall, gap aim) placed under the LAB's NEXT-zone card; TAKE OVER / any key or pad input hands the car back.
  - Nine checkpoints (3 cars × SAFE / PRO / CONTENT, Ferropolis): best collision-free run per profile, else best fitness (see #161 PHASE_D_TRAINING_V2_RESULTS.md). None is ACCEPTED; the page shows each verdict.
TESTS:
  - Local PASS: nti_ai_driver_test 30/0, nti_driver_test 16/0, nti_academy_test 57/0, scope_check.sh PASS.
  - CI run 50059983740 SUCCESS on b7ab2a6c (game tree 84db487f): source commit check, scope PASS, nti_reference_test (612/0), nti_ref_vehicle_setup PASS, nti_reference_union_test (147/0), nti_academy_test (57/0), nti_ai_driver_test (30/0), nti_driver_test (16/0), APK build, signer and identity PASS.
  - CI run 50056910001 (game tree 8a9ae702) FAILED one Academy check ("hub heading REF LAB 1.5", the heading is now 1.7); fixed in 6f48fd6e. Run 50058366087 was cancelled by me (superseded checkpoint).
  - Offline render from the hub (ai_driver_capture.gd): KAIJU PRO finished 0 contacts with PRO score 38.3 = the checkpoint's training score; panel below the zone card; no result panel before the finish.
  - NOT RUN: physical Android, Xbox controller, Windows export.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending. Renders are software (llvmpipe), not a phone.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.8_code8_84db487.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 8, versionName 0.1.70-lab-ref.8; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.6: installs as an update over versionCode 7); APK SHA-256 1d49e2763035cc87b2729794c0f026f5cfe1519ae0756892ac22a0b14e7b0e50. Artifact 17121037209 NITRO-REF-LAB-8-b7ab2a6c… (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50059983740
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: the result panel now waits for the finish whenever a LAB driver is attached (player runs without a driver are unchanged). The AI DRIVER adds one hub page and one node in the race only when chosen. The AI runs are not recorded and never enter the owner's run list. The driver builds its plan once when it attaches, right after the loading screen closes; that step's time on a phone is not measured (a short pause at the start is possible). The on-screen touch controls are hidden while the AI drives and come back on TAKE OVER.
WHAT REMAINS / WHY: owner phone check of the AI DRIVER page and runs (each car / profile on Ferropolis; optionally Vallelunga / Jarama, where the Ferropolis θ is not yet safe). No driver profile is ACCEPTED (#161). Backlog (owner decision, not implemented): Academy "ZALICZONE" + chequered-flag animation + unlock next exercise.
NEXT SAFE ACTION: owner installs versionCode 8 (update over 7, same signer), opens AI DRIVER, picks Ferropolis / KAIJU / PRO / CHASE / telemetry on, watches, then tries TAKE OVER.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: #161 comment 7804186494 (covers the 1.7 AI DRIVER mode). One shared Dev Log package with #161.
CONTENT_STATUS: see the #161 package: WAITING_FOR_UPLOADER for the 4 full-quality video files (2 Movie Maker originals, 2 CRF 14 masters). The 2 charts, 3 stills and 2 review previews are on Drive and READY_FOR_EDIT.
STORY: docs/dev/track_intel/content/issue-161/phase-d-train-v2/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-161/phase-d-train-v2/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-161_PHASE-D-TRAINING-V2 = 1hY7h-W6Jk3G7jAwZeOOxZENOJEdnEng2 (details in the #161 handoff issue-161-phaseD-train2-20261217-claude.md)
BRAKI: no phone recording of the AI DRIVER mode; the full-quality renders wait for the central uploader.
```
