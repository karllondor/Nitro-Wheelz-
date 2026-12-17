# Handoff — #161 Phase D continued: general driver training v2 (Ferropolis + zero-shot transfer) — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #161 Phase D. Owner decision "OWNER DECISION — PHASE D CONTINUE" in chat on 2026-12-17: option B (rear bumper / corner to the physical wall), SAFE / PRO / CONTENT profiles with zero collisions, 200 runs per vehicle, best valid checkpoint kept, LADA OZ5 investigated separately, no memorised Ferropolis replay, Mondello / Warsaw held out, LAB zero-score overlay fix + selectable AI DRIVER mode. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (headless, --fixed-fps 120, Dummy audio; Movie Maker under xvfb + opengl3 / Mesa llvmpipe for the videos), Python 3 + matplotlib, ffmpeg.
BASE BRANCH + SHA: claude/gracious-pascal-148eed @ 353cc492 (Phase D step 1 handoff + scope guard).
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. Amendment 1 39ceabcf; 1a 3d943e02; 1b 8d549fd1; WIP 7cd0c866; 1c 29d76b46; 1d 004d705a; 1e b57651a9; 785d3599; checkpoints 5976f666 / 8a9ae702 / 84db487f (final game tree); CI workflow b7ab2a6c. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; main / QA70 untouched. KAIJU #149 not merged (production KAIJU = BEFORE #149 in every run).
PATHS TOUCHED (NTI paths only): game/scripts/track_intel/driver/{nti_driver_theta.gd, nti_drift_accel.gd, nti_ref_ai_driver.gd, nti_ref_pro_plan.gd, nti_ref_plan.gd, nti_ref_pro_session.gd, nti_pro_controller.gd, checkpoints/}, game/scripts/track_intel/reference/{nti_ref_lab_hub.gd, nti_ref_session.gd}, game/tests/track_intel/{nti_ai_driver_test.gd, nti_driver_test.gd, nti_academy_test.gd}, tools/track_intel/driver/{ref_train.gd, accel_check.gd, vehicle_envelope.gd, ai_driver_capture.gd}, docs/dev/track_intel/driver/{PHASE_D_PREREG_AMENDMENT_1.md, PHASE_D_TRAINING_V2_RESULTS.md, vehicle/, runs/REF-01-v2/, figures/}, docs/dev/track_intel/content/issue-161/phase-d-train-v2/v001, .github/workflows/nti-ref-lab-apk.yml.
PATHS NOT TOUCHED: production physics (drive_model.gd, car profiles, race_environment.gd), the #157 pro_driver files (subclassed only), the reference judge, Reference Score and NITRO CLASSIC scoring, historical recordings, track and layout files, saves, QA70 / STABLE packages, signers, main.
WHY / USER EVIDENCE: the owner's decision above. Every rule change was written as an amendment BEFORE the runs it governs (1a–1e); gates were never changed after a result.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_driver_theta.gd: θ = 15 general numbers per car and profile (angle, wall gaps, margins, speed scales, transition lead / half-length / speed, controller weights, horizon_s, drift_acc_id); clamp_theta(), plan_for(), load_checkpoint(); profile gates SAFE 20–30° / 1–2 m, PRO 32–45° / 0.3–0.6 m, CONTENT 40–55° / 0.1–0.3 m. No station, track or per-corner data.
  - nti_ref_pro_plan.gd _speed_profile(): with drift_acc_id > 0, the angle is capped at what the car holds without losing speed and the drift-station acceleration comes from the car's own identified in-drift acceleration (nti_drift_accel.gd, offline model copies only).
  - ref_train.gd: (1+1)-ES with 1/5 rule, train / theta / accept / transfer modes, acceptance by gates (1e), HOLDOUT guard (REF-04 / REF-05 refused), full history with trace hashes.
  - nti_ref_ai_driver.gd + nti_ref_lab_hub.gd + nti_ref_session.gd: REF LAB 1.7 AI DRIVER mode (track / car / profile / camera / telemetry; holdouts locked; recorder off; result labelled AI and shown at the finish only = zero-score overlay fix; TAKE OVER).
RESULTS (REF-01 Ferropolis, stock; details and tables: docs/dev/track_intel/driver/PHASE_D_TRAINING_V2_RESULTS.md):
  - No profile ACCEPTED. HOLD with root causes.
  - KAIJU: PRO CLEAN, NOT PRO (run 97: 0/0, 31.0°, 81 km/h, misses A1 by 1° and R); SAFE CLEAN, NOT SAFE (run 108, misses R); CONTENT CLEAN, NOT CONTENT (run 174, the only collision-free CONTENT run, 24.5°).
  - KITSUNE: PRO CLEAN, NOT PRO (run 96, 29.9°); SAFE CLEAN, NOT SAFE (run 121; runs 128 and 134 passed every SAFE gate on seed 1 and failed acceptance on R at seeds 2 / 3, runs 181–186); CONTENT FAIL (best 1 contact).
  - LADA: PRO FAIL (best 5 contacts); SAFE CLEAN, NOT SAFE (run 140: 0/0, 21.5°, 63 km/h, misses R and Z; first LADA clean runs after amendment 1d); CONTENT FAIL (best 3 contacts).
  - Collision-free Ferropolis runs: KAIJU 23, KITSUNE 36, LADA 18 (none for any car before amendment 1c).
  - LADA OZ5 root cause: the planner assumed 0.6 × straight-line drive in every drift station; LADA really gains 0.8–2.5 m/s² at 25° and nothing at 35°, so the plan's 76 km/h was unreachable (57 km/h) and the drift never started. Fixed for the plan by vehicle-specific speed + angle planning (1d), not by physics.
  - Vehicle configuration (vehicle/VEHICLE_CONFIG_REPORT.md): neither steering lock (WiseFab adds lock, not held angle) nor grip limits the angles at Ferropolis speeds; KAIJU AFTER #149 measured only, never merged; in-drift acceleration is the limit that matters for LADA.
  - Zero-shot transfer REF-03 Vallelunga / REF-02 Jarama (36 runs): all finished; 2 collision-free (KITSUNE SAFE, Vallelunga seed 1 and Jarama seed 2); not safe yet.
  - Checkpoint selection: best collision-free run, else best fitness (owner: preserve the best valid checkpoint). Only KAIJU CONTENT changed (176 -> 174); re-driven as run 194, same trace hash.
  - Budget: KAIJU 193, KITSUNE 198, LADA 192 of 200. REF-04 / REF-05: no runs, no tuning.
TESTS:
  - Local PASS: nti_ai_driver_test 30/0 (θ general, nine bundled checkpoints, overlay, AI DRIVER drive, hub page, holdouts locked), nti_driver_test 16/0 (S4 input-only scan with the listed offline-model allowance, plan round trip, real-scene drive, repeatability), nti_academy_test 57/0, scope_check.sh PASS.
  - CI: run 50059983740 SUCCESS on b7ab2a6c (game tree 84db487f): source commit check, scope PASS, nti_reference_test 612/0, nti_ref_vehicle_setup PASS, nti_reference_union_test 147/0, nti_academy_test 57/0, nti_ai_driver_test 30/0, nti_driver_test 16/0, APK build, signer + identity PASS. Earlier run 50056910001 failed one Academy heading check (fixed in 6f48fd6e); run 50058366087 cancelled (superseded checkpoint).
  - Determinism: the checkpoint seed-1 runs repeat bit-identically (acceptance seed 1 hashes; run 194 = run 174). The in-app AI DRIVER capture (hub -> drive_ai) of KAIJU PRO finished with the checkpoint's own PRO score 38.3.
  - NOT RUN: physical Android, Xbox controller, Windows.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN on a phone. Desktop headless runs plus offline renders only.
APP VERSION / ARTIFACT LINK: REF LAB 1.7 versionCode 8 (#164 handoff issue-164-1.7-20261217-claude.md): NITRO-REF-LAB_v0.1.70-lab-ref.8_code8_84db487.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 8, signer cd1ae2a4…7be2, APK SHA-256 1d49e2763035cc87b2729794c0f026f5cfe1519ae0756892ac22a0b14e7b0e50, artifact 17121037209 (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50059983740
STATUS: training iteration complete within budget; SAFE / PRO / CONTENT HOLD on every car (no ACCEPTED profile); AI DRIVER mode CODE_READY, OWNER_PHONE_PASS NOT RUN.
REGRESSION RISKS: AI runs are isolated (recorder off, AI-labelled result); the player's normal LAB flow is unchanged apart from the overlay fix and the AI DRIVER entry. The KAIJU PRO clip was rendered from game tree 5976f666 (same KAIJU PRO θ as the final tree).
DISCLOSURES: the restarted ES processes (series 1c / 1d) reset their "best" to their own start, so "NEW BEST" lines are per process; final selection compares across series. LADA PRO's checkpoint file said "CANDIDATE" (saved mid-run); its verdict is set to FAIL by the trainer's own rule, θ unchanged. Run number 193 (KAIJU) is unused. Transfer drove KAIJU CONTENT run 176's θ (recorded before the selection rule was applied).
WHAT REMAINS / WHY: R (rear gap per Outer Zone) fails under seed noise: a rear-gap feedback term in the controller is the next lead. PRO is 1–2° short of 32°. CONTENT is not cleanly reachable. LADA PRO / CONTENT not collision-free. The fitness can rank a contact above a clean run: propose "collision-free always ranks first" as an amendment before any next run. Multi-track training (REF-02 / REF-03) needs its own pre-registered stage and budget; holdouts after that.
NEXT SAFE ACTION: owner phone check of REF LAB 1.7 (AI DRIVER on Ferropolis, each car / profile). Owner decision on the next iteration (rear-gap feedback, fitness ordering, multi-track stage and budget). Do not run REF-04 / REF-05. Do not lower gates.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: #161 comment 7804186494 (written before the changes). Before = step-1 driver and LADA OZ5 failure; attempt = training progression across the series; after = AI DRIVER mode runs rendered from the LAB hub like the owner starts them.
CONTENT_STATUS: WAITING_FOR_UPLOADER for the 4 full-quality video files (2 Movie Maker originals, 2 CRF 14 masters). The 2 charts, 3 stills and 2 review previews are on Drive and READY_FOR_EDIT.
STORY: docs/dev/track_intel/content/issue-161/phase-d-train-v2/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-161/phase-d-train-v2/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-161_PHASE-D-TRAINING-V2 = 1hY7h-W6Jk3G7jAwZeOOxZENOJEdnEng2. Uploaded and verified by id, parent and byte size:
  - ref01-training-progress__v001.png = 1KqprxTmiBhQpHKmduO_H9s_YjqzDndNt (454 129 bytes)
  - ref01-lada-oz5-before-after__v001.png = 1Gu8P7NF49MgdjUOYHLpHHzWrAt6-_si9 (308 581 bytes)
  - ref01-kaiju-ai-driver-pro-chase__preview__v001.mp4 = 11QDssxhFCq2uMf7HOrlIQLcbvxsu2mps (7 024 876 bytes)
  - ref01-kaiju-ai-driver-pro-chase-oz5__v001.png = 1kSv_J4axxsV0ZhRc3n9uCD_refkTEQRw (2 201 808 bytes)
  - ref01-kaiju-ai-driver-pro-chase-result__v001.png = 1YVp46HjEI_EPj2HOGpWzhoc1VI7Ty3C0 (1 984 852 bytes)
  - ref01-lada-ai-driver-safe-chase__preview__v001.mp4 = 1vdhU2T_KSF7N0nKQguzxmSjRfQEge9mn (7 031 489 bytes)
  - ref01-lada-ai-driver-safe-chase-oz5__v001.png = 1hFb2iyu31Jqkyna_DHjC-OKk5-zWxNmo (2 386 517 bytes)
  Staged for the central uploader (SHA256SUMS verified + TRANSFER.md): /tmp/claude-0/s/030147162281/scratchpad/UPLOADER_PACKAGE_issue161_phased_v2_v001, 4 files, 1 389 459 888 bytes:
  - KAIJU PRO Movie Maker original AVI 489 783 410 bytes (sha256 ecdd86cd…6a59), CRF 14 master MOV 163 057 893 bytes (e0a4c6a6…ef9b)
  - LADA SAFE Movie Maker original AVI 560 942 208 bytes (de54eb9f…7061), CRF 14 master MOV 175 676 377 bytes (1990a4bb…f8bf)
BRAKI: the four full-quality video files are not on Drive yet (over the ~7.5 MB connector limit; central uploader; the staging disappears when the container is reclaimed, and both runs can be re-rendered from the committed checkpoints with ai_driver_capture.gd, same trace, not byte-identical). No phone recording of the AI DRIVER mode. No video of PRO-accepted driving (no profile is accepted).
```
