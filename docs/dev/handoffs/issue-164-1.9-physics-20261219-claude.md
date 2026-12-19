# Handoff: #164 REF LAB 1.9 (versionCode 10), PHYSICS EXPERIMENT 1.0. Claude Code, 2026-12-19

```text
ISSUE / CLAIM / OWNER:
  #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.9, with #161 / #157.
  Owner authorisation "OWNER ADDITIONAL AUTHORISATION — EXTENDED PHYSICS RESEARCH — 3 HOUR SPRINT" (chat, 2026-12-18)
  with "NITRO PRO DRIVER — PHYSICS EXPERIMENT 1.0".
  Constraints: preserve QA70, main, production physics and scoring; no V4 training. Owner: karllondor.

MODEL / TOOL VERSIONS:
  Claude Code 2.1.347 (cloud session); session model as reported by get_session.
  Godot 4.7.2.stable.official (local and CI); Python 3 with matplotlib 3.11.2; ffmpeg; Android build-tools apksigner (CI).

BASE BRANCH + SHA:
  REF LAB 1.8 = claude/gracious-pascal-148eed @ ede73a91 (APK game tree 7e84af0a, versionCode 9).

WORK BRANCH + HEAD SHA:
  claude/physics-lab-ref19: an isolated experimental branch created from ede73a91, as the owner asked ("Work on an
  isolated experimental branch").
  APK game source c0e4e0aae58608e073dc6a0aebaca90be69d4e70; workflow commit e8f0691a.
  The results, data, figures and this handoff follow on the same branch. game/ is identical to c0e4e0aa at HEAD.
  The 1.8 branch claude/gracious-pascal-148eed is not changed.

OTHER OPEN PRs REVIEWED:
  None opened or changed. No PR, no merge. main / QA70 / STABLE untouched.

PATHS TOUCHED:
  - New: game/scripts/track_intel/physics/ (nti_lab_physics.gd, nti_lab_drive_model.gd, nti_physics_telemetry.gd + .uid)
  - nti_ref_session.gd, nti_academy_session.gd: apply the variant, HUD label
  - nti_style_controller.gd: predictor mirror for LAB models
  - nti_training_recorder.gd: physics_lab in the manifest
  - nti_ref_lab_hub.gd: REF LAB 1.9, PHYSICS LAB page, badges
  - New: game/tests/track_intel/nti_physics_lab_test.gd
  - .uid files of existing NTI driver scripts (repository policy: keep .uid tracked)
  - .github/workflows/nti-ref-lab-apk.yml (SOURCE_COMMIT c0e4e0aa, versionCode 10, PHYSICS LAB test step, branch trigger)
  - tools/track_intel/physics/ (open_loop*, manoeuvres, analysis/)
  - tools/track_intel/driver/ref_train.gd (--physics), vehicle_envelope.gd (--physics, --cars, --stock-only),
    ai_driver_capture.gd (--physics)
  - docs/dev/track_intel/physics/

PATHS NOT TOUCHED:
  game/scripts/driving/drive_model.gd and every production driving, race, car, vehicle and lab path (empty diff against
  ede73a91); car profiles; the #157 pro_driver files; the reference judge and Reference Score; NITRO CLASSIC scoring;
  track and layout files; saves; QA / STABLE packages and signers; production export presets; main. The V3 checkpoints
  are unchanged.

WHY THIS CHANGE / USER EVIDENCE:
  The owner's question after the V3 phone QA: are the late initiation and the slow, straightening transitions limited
  by the physics (yaw ceiling) or by the driver?

IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_lab_physics.gd apply(model, id):
    - A STOCK: nothing.
    - B / C: the yaw ceiling ×1.15 / ×1.30, through the LAB subclass nti_lab_drive_model.gd _yaw_rate_limit().
    - D ADAPTIVE: up to ×1.30 toward the new direction during a gated change of drift direction.
    - E1–I3: one existing drive_model parameter group each.
    - J: D + E2, chosen from the evidence.
    - The report lists every changed parameter (from → to). A recording replays only under its own variant.
  - The race applies the variant to the car; the AI DRIVER's predictor mirrors it (nti_style_controller.setup /
    _copy_state).
  - Hub PHYSICS LAB page:
    - A–D segments and an ADVANCED E–J selector;
    - RESET TO STOCK;
    - a technical panel;
    - TELEMETRY toggle, OFF by default;
    - variant badges on the menu, DRIVE and AI pages;
    - HUD label.
  - The variant resets to STOCK on app restart.

TESTS:
  - Local PASS: nti_physics_lab_test 61/0 (c0e4e0aa); nti_ai_driver_test 34/0, nti_driver_test 16/0,
    nti_academy_test 57/0, nti_ref_vehicle_setup PASS (1.9 tree); scope_check.sh PASS.
  - STOCK reproduces the V3 checkpoint hash b2077ba8f5968bdd (KAIJU PRO s1).
  - CI run 50427106534 SUCCESS on e8f0691a: game/ identical to c0e4e0aa, scope PASS, nti_reference_test 612/0,
    nti_ref_vehicle_setup PASS, union 147/0, academy 57/0, AI DRIVER 34/0, driver 16/0, PHYSICS LAB 61/0, APK build,
    signer and identity PASS ("installs as an update").
  - NOT RUN: physical Android, Xbox controller, Windows export.

ANDROID / WEB / DESKTOP DEVICE PROOF:
  NOT RUN. OWNER_PHONE_PASS pending. Renders are software (llvmpipe), not a phone.

APP VERSION / ARTIFACT LINK:
  - APK NITRO-REF-LAB_v0.1.70-lab-ref.10_code10_c0e4e0a.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 10,
    versionName 0.1.70-lab-ref.10.
  - Signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.8: installs as an
    update over versionCode 9).
  - APK SHA-256 281068a09f43a795d4a5626a58bc4caf4b3a7503af2386484a542e0f018a1cb1, 154 567 889 bytes.
  - Artifact 17284257842 NITRO-REF-LAB-10-e8f0691a… (expires 2027-01-18):
    https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50427106534

STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN ·
  PHYSICS DECISION pending (OWNER PHYSICS DECISION GATE)

REGRESSION RISKS:
  - A STOCK keeps the production script and numbers; the test checks that A changes nothing.
  - Variants B–J replace the car's script with the LAB subclass and keep every property.
  - SnowDrive and other non-default scripts get no ceiling variant; the panel says so.
  - The AI DRIVER on a non-STOCK variant is a STOCK-trained policy on other physics: expect more contacts (measured in
    the results).
  - TAKE OVER, WiseFab, setup, cameras and recordings unchanged.

WHAT REMAINS / WHY:
  - The owner's physics decision (G1–G4 in the results document) and the phone check.
  - No V4 training (not authorised).
  - Backlog, owner decision, not implemented: Academy "ZALICZONE" + chequered flag + unlock next exercise.

NEXT SAFE ACTION:
  The owner installs versionCode 10 (an update over 9), opens PHYSICS LAB and compares A / C / D in DRIVE (Academy
  S-bends, Ferropolis OZ4 → OZ5) and in AI DRIVER, then picks G1–G4.
  Results: docs/dev/track_intel/physics/PHYSICS_EXPERIMENT_1_RESULTS.md
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at the task start (2026-12-18) and again before this handoff (2026-12-19); drive-config.json read at the same commit.
CONTENT_PLAN: #164 comment 7831713349
CONTENT_STATUS: WAITING_FOR_UPLOADER (package). 9 of 18 assets are UPLOADED to private Drive, checked by file id and size: 4 charts, the 2x2 preview and 4 per-variant previews. 9 full-quality files are staged for the central uploader: 4 Movie Maker AVIs (A/B/C/D) and 5 CRF 14 masters (4 cuts + 2x2). source_quality REVIEW_REQUIRED. owner_test NOT RUN. Code / CI acceptance is separate: CI PASS (run 50427106534).
STORY: docs/dev/track_intel/content/issue-164/physics-experiment-1/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/physics-experiment-1/v001/manifest.json
DRIVE: 01_STORIES/2026-12-19_ISSUE-164_PHYSICS-EXPERIMENT-1 folder id 10exOGf8YGz3V12YD26oduD3WygBBKi69. Charts: stepsteer 1cbg9EkOHXcHrSwn_rZBELnjd_KtJ95M9, swing 1_t3-kKxUnotVm43FCXJlQp2SElGwY-Mb, telemetry 1zA6XDTTEzoYmuEdyf0ccJ-cGEExCB_qK, controllability 1BB1bJPCQtXLfFnWi1pHNsWo9j7cI63JR. Previews: 2x2 1BKN48ndnSNmNznSkh3nFW75PVNqpwwp4, A 1sgtZj8lOP9UKQ3JACnW2QsZIIiBWsASY, B 1FFvCDSk_7-kbz3GeBppOYXqzMgVLYHu3, C 15rrgEuC7xk9n3mdOYb6e71-FToNa5Bjx, D 1XGGlDewmZDFdlhcl7aB2yWHHZc50jNTv. Staged for the central uploader in this session's scratchpad, UPLOADER_PACKAGE_issue164_physics1_v001: 9 files, 2 378 684 320 bytes, SHA256SUMS (sha256sum -c all OK) + TRANSFER.md. Not on Drive until the uploader verifies it. The container may be reclaimed. The AI runs are deterministic, so they can be re-rendered from c0e4e0aa, but not byte-identical.
BRAKI: (1) The Movie Maker originals and CRF 14 masters are not on Drive yet (WAITING_FOR_UPLOADER). (2) Only CHASE was rendered. No TOP-DOWN, no figure-eight and no open-loop (identical-input) clips; Fig. 3 covers the open-loop comparison instead. (3) No variants E-J footage. (4) No phone recording of REF LAB 1.9. (5) The clips are rendered with llvmpipe under xvfb, not on a phone. (6) No Mondello / Warsaw (unseen by brief).
```
