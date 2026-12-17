# Handoff — #164 REF LAB 1.8 (versionCode 9) — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.8, with #161 Phase D driving style V3 (owner phone QA "OWNER PHONE QA — DRIVING STYLE FEEDBACK", chat, 2026-12-17). Preserve QA70 and main. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (local + CI), Python 3, Android build-tools 35.0.1 apksigner (CI).
BASE BRANCH + SHA: REF LAB 1.7 (game tree 84db487f, workflow b7ab2a6c, handoff issue-164-1.7-20261217-claude.md) on claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. APK source game tree 7e84af0ae4736fbbfd070c25d5a3f37f5ccd7a2a. Workflow commit 2eac762465c6d29848f1914ead992b969c364bf4. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; main / QA70 / STABLE untouched.
PATHS TOUCHED: game/scripts/track_intel/driver/ (V3 style controller and measures, theta-2, checkpoints/), game/scripts/track_intel/reference/nti_ref_lab_hub.gd (heading REF LAB 1.8, AI DRIVER page note), game/tests/track_intel/nti_ai_driver_test.gd, .github/workflows/nti-ref-lab-apk.yml (SOURCE_COMMIT 7e84af0a, versionCode 9, 1.8 step names).
PATHS NOT TOUCHED: production race scene / race.gd, drive model, car profiles, the #157 pro_driver files, the reference judge and Reference Score, NITRO CLASSIC scoring, track and layout files, saves, QA / STABLE packages and signers, production export presets, main.
WHY THIS CHANGE / USER EVIDENCE: the owner's driving style feedback on the 1.7 AI DRIVER; the 1.8 app carries the V3 checkpoints so the owner can judge them on the phone (#161 handoff issue-161-phaseD-style-v3-20261217-claude.md).
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - AI DRIVER bundles the V3 checkpoints: KAIJU and KITSUNE PRO / CONTENT / SAFE, LADA SAFE / CONTENT (theta-2, style controller). LADA PRO keeps its 1.7 checkpoint (theta-1, neutral style).
  - The page shows each checkpoint's verdict ("CLEAN, NOT <PROFILE> STYLE" or "FAIL"); none is ACCEPTED.
  - nti_ref_lab_hub.gd: heading "REF LAB 1.8"; AI page text adds "1.8: driving style V3 (faster changes of direction, throttle and revs kept between corners; each driver's verdict is shown on its run)".
TESTS:
  - Local PASS on 7e84af0a: nti_ai_driver_test 34/0, nti_driver_test 16/0, nti_academy_test 57/0, nti_reference_test 612/0, nti_reference_union_test 147/0, nti_ref_vehicle_setup 64/0, scope_check.sh PASS.
  - CI run 50145092420 SUCCESS on 2eac7624 (game tree 7e84af0a): game/ identical to SOURCE_COMMIT, scope PASS, nti_reference_test 612/0, nti_ref_vehicle_setup PASS, nti_reference_union_test 147/0, nti_academy_test 57/0, nti_ai_driver_test 34/0, nti_driver_test 16/0, APK build, signer and identity PASS ("installs as an update"). The icon badge step was skipped (no PIL on the runner), as in 1.7.
  - NOT RUN: physical Android, Xbox controller, Windows export.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending. Renders are software (llvmpipe), not a phone.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.9_code9_7e84af0.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 9, versionName 0.1.70-lab-ref.9; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.7: installs as an update over versionCode 8); APK SHA-256 ac87f480a3d635e05788230cb2a3b6f84e4e5dc7177f4537128ab07aa0bb00e8. Artifact 17159036234 NITRO-REF-LAB-9-2eac7624… (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50145092420
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: the AI DRIVER builds the style controller for theta-2 files; LADA PRO's theta-1 file runs the neutral style (= 1.7 drive). KITSUNE CONTENT's V3 checkpoint is clean on seed 1 but uses the handbrake heavily (flagged in #161). AI runs stay unrecorded; the player's LAB flow is unchanged.
WHAT REMAINS / WHY: owner phone check of the V3 AI DRIVER. No driver profile is ACCEPTED (#161). Backlog (owner decision, not implemented): Academy "ZALICZONE" + chequered-flag animation + unlock next exercise.
NEXT SAFE ACTION: owner installs versionCode 9 (update over 8, same signer), opens AI DRIVER, picks Ferropolis / KAIJU / SAFE (then PRO) / CHASE / telemetry on, and compares with the before / after clips.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: #161 comment 7813915344 (covers V3 and REF LAB 1.8). One shared Dev Log package with #161.
CONTENT_STATUS: see the #161 package: WAITING_FOR_UPLOADER for the 12 full-quality video files; chart, panels and previews on Drive, READY_FOR_EDIT.
STORY: docs/dev/track_intel/content/issue-161/phase-d-style-v3/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-161/phase-d-style-v3/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-161_PHASE-D-DRIVING-STYLE-V3 = 1DvrZZavpatI12LUaqtV4Aw1xFfOQOkpy (details in the #161 handoff issue-161-phaseD-style-v3-20261217-claude.md)
BRAKI: no phone recording of REF LAB 1.8; the full-quality renders wait for the central uploader.
```
