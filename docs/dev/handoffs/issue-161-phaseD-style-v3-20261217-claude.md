# Handoff — #161 Phase D: driving style V3 (owner phone QA "DRIVING STYLE FEEDBACK") — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #161 Phase D. Owner phone QA "OWNER PHONE QA — DRIVING STYLE FEEDBACK" in chat on 2026-12-17: more aggressive, earlier initiation; faster, sharper controlled transitions; RPM and momentum kept between corners; less straightening; adaptive Scandinavian flick; stronger throttle; aggressive exits; no needless braking / coasting; SAFE / PRO / CONTENT personalities; no reward for artificial steering oscillation, needless handbrake or spins; zero collisions and every safety / generalisation rule kept; real physics and player inputs only; before / after footage of identical corner sequences. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (headless, --fixed-fps 120, Dummy audio; Movie Maker under xvfb + opengl3 / Mesa llvmpipe for the videos), Python 3 + matplotlib + PIL, ffmpeg.
BASE BRANCH + SHA: claude/gracious-pascal-148eed @ 2e3d56d3 (training v2 handoffs + Dev Log phase-d-train-v2).
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. Pre-registration 3527b7b7 (amendment 2, before any counted run); capture --stations f8a9f107; clarifications 23959ad3 (transfer) and 215a9ab9 (final seed 1-3 measurement), each before the runs they govern; REF LAB 1.8 game tree 7e84af0a; CI workflow 2eac7624; results b0f3271f. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; main / QA70 / STABLE untouched. KAIJU #149 not merged (production KAIJU = BEFORE #149 in every run).
PATHS TOUCHED (NTI paths only): game/scripts/track_intel/driver/{nti_style_metrics.gd (new), nti_style_controller.gd (new), nti_driver_theta.gd, nti_ref_pro_plan.gd, nti_ref_pro_session.gd, checkpoints/}, game/scripts/track_intel/reference/nti_ref_lab_hub.gd, game/tests/track_intel/nti_ai_driver_test.gd, tools/track_intel/driver/{ref_train.gd, ai_driver_capture.gd}, docs/dev/track_intel/driver/{PHASE_D_PREREG_AMENDMENT_2.md, PHASE_D_STYLE_V3_RESULTS.md, runs/REF-01-v3/, figures/fig_style_v3_before_after.png}, docs/dev/track_intel/content/issue-161/phase-d-style-v3/v001, .github/workflows/nti-ref-lab-apk.yml.
PATHS NOT TOUCHED: production physics (drive_model.gd, car profiles, race_environment.gd), the #157 pro_driver files (subclassed only), the reference judge, Reference Score and NITRO CLASSIC scoring, historical recordings, track and layout files, saves, QA70 / STABLE packages, signers, main.
WHY / USER EVIDENCE: the owner's phone QA above. Gates were never lowered after a result; every rule change was committed before the runs it governs.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_style_metrics.gd: per-tick style measures (transition duration, peak / mean yaw and yaw use vs the production ceiling, time below 10 deg, entry / exit speed, on-throttle / coast / brake shares, RPM drop from the engine model, first-initiation distance, re-initiations, drift continuity, handbrake pulls / seconds, steering reversals per minute, unplanned flips); per-profile style targets (15 gates) and anti-cheat penalties.
  - nti_style_controller.gd: subclass of the #157 NitroProController; 16 general style numbers (swing timing / throttle / tap, slide hold through a change, initiation throttle and lead, hold throttle and floor, brake scale, exit throttle, flick); neutral values reproduce v2 bit for bit (trace hash).
  - nti_driver_theta.gd: theta-2 = 31 general numbers per car and profile; nti_ref_pro_plan.gd: trans_hold_m; nti_ref_pro_session.gd uses the style controller.
  - ref_train.gd --amend 2: probes once per profile (nine objective families + their combination), style-weighted (1+1)-ES, the v2 checkpoint kept unless beaten; ai_driver_capture.gd --stations logs the frame at given judge stations (same-position cuts).
RESULTS (REF-01 Ferropolis; details: docs/dev/track_intel/driver/PHASE_D_STYLE_V3_RESULTS.md):
  - No profile ACCEPTED (no run passed every style gate of its profile; no acceptance check triggered).
  - KAIJU PRO / CONTENT / SAFE, KITSUNE PRO / CONTENT / SAFE, LADA SAFE: CLEAN, NOT <PROFILE> STYLE (collision-free on seed 1, better than v2 under the pre-registered fitness). LADA PRO FAIL (v2 kept: the best V3 run tied), LADA CONTENT FAIL (V3 run 126, 3/4 contacts like v2).
  - Seed 1, before -> after: transition time KAIJU PRO 1.26 -> 0.93 s, KITSUNE PRO 1.25 -> 1.03, KAIJU SAFE 1.79 -> 1.38, KITSUNE SAFE 1.92 -> 1.25; RPM drop lower in 5 of 6 A86 checkpoints; braking lower in 5 of 6; drift continuity higher in 4 of 6.
  - Not achieved: the 0.5-0.8 s straightening before OZ5 / OZ6 (every checkpoint fails the re-initiation gate); first initiation still 4.5-9.5 m after the OZ2 entry (KAIJU, KITSUNE PRO); CONTENT about 24 deg; A1 / R still fail on PRO / CONTENT.
  - KITSUNE CONTENT flagged: collision-free only through the skill stage (2-23 % slower in 10 of 12 bins), 21 handbrake pulls, 30 steering reversals / min; the checkpoint by the pre-registered rule, not the driving asked for.
  - Final measurement (Ferropolis seeds 1-3): KITSUNE SAFE and LADA SAFE clean on all three; KAIJU V3 checkpoints have contacts on seeds 2 / 3 (KAIJU SAFE was clean on all three in v2: regression). Seed 1 repeats every checkpoint's trace hash (8 of 8).
  - Transfer REF-03 / REF-02 seeds 1-2: 4 of 32 runs collision-free for the re-driven V3 checkpoints against 2 of 32 for v2; KAIJU 0 of 12.
  - Budget: 200 training runs per car; transfer 12 / 12 / 8; final measurement 9 / 9 / 6. REF-04 / REF-05: no runs, no tuning.
  - Yaw: every transition, before and after, reaches the production yaw-rate ceiling (yaw use 0.98-1.00); V3 gained by timing, speed and revs kept.
TESTS:
  - Local PASS on game tree 7e84af0a: nti_ai_driver_test 34/0, nti_driver_test 16/0, nti_academy_test 57/0, nti_reference_test 612/0, nti_reference_union_test 147/0, nti_ref_vehicle_setup 64/0, scope_check.sh PASS.
  - CI run 50145092420 SUCCESS on 2eac7624 (game tree 7e84af0a): source commit check, scope, all six tests, APK build, signer and identity.
  - Footage renders repeat their training runs: lap time within 0.02 s for all six KAIJU renders.
  - NOT RUN: physical Android, Xbox controller, Windows.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN on a phone. Desktop headless runs plus offline software renders only.
APP VERSION / ARTIFACT LINK: REF LAB 1.8 versionCode 9 (#164 handoff issue-164-1.8-20261217-claude.md): NITRO-REF-LAB_v0.1.70-lab-ref.9_code9_7e84af0.apk, package com.karllondor.nitrowheelz.lab.ref, signer cd1ae2a4…7be2, APK SHA-256 ac87f480a3d635e05788230cb2a3b6f84e4e5dc7177f4537128ab07aa0bb00e8, artifact 17159036234 (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/50145092420
STATUS: V3 training complete within budget; SAFE / PRO / CONTENT HOLD on every car (no ACCEPTED profile); REF LAB 1.8 CODE_READY, CI_PASS, APK_DELIVERED (Actions artifact), OWNER_PHONE_PASS NOT RUN.
REGRESSION RISKS: the AI DRIVER now loads theta-2 checkpoints through the style controller; LADA PRO keeps a theta-1 file (neutral style, same drive as 1.7). KAIJU's V3 checkpoints are less robust off seed 1 than v2's. Player LAB flow unchanged.
DISCLOSURES: identical-drive checkpoints (ES keeps equal fitness): KAIJU PRO 52 = 40, KITSUNE PRO 66 = 46, KAIJU SAFE 189 = 152 / 164 / 167. Two probes logged "NEW BEST" by equal fitness only (KAIJU PRO flick, LADA SAFE swing throttle: same trace hash). Development runs (amendment 2 G, runs/REF-01-v3/dev_runs.json) used the draft targets and are never checkpoint candidates. The seed 1-3 and transfer clarifications were added after the counted training started, before any run they govern. The KAIJU CONTENT footage panel was re-assembled after a script fix (no re-render).
WHAT REMAINS / WHY: the straightening before OZ5 / OZ6 (plan grip gap) needs an owner decision (plan change vs slower entry). CONTENT has no showcase checkpoint. KITSUNE CONTENT checkpoint choice (flagged V3 vs v2 with one contact) is the owner's. A multi-seed fitness would address KAIJU's off-seed regression but needs a new pre-registration and budget. LADA PRO / CONTENT still FAIL (v2 cause).
NEXT SAFE ACTION: owner phone check of REF LAB 1.8 (AI DRIVER, Ferropolis: KAIJU SAFE and PRO first, then KITSUNE). Owner decisions on the points above. Do not run REF-04 / REF-05. Do not lower gates.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: #161 comment 7813915344 (written before the changes). Before = v2 checkpoints re-driven; attempt = training and probes; after = V3 checkpoints, cut at the same track positions.
CONTENT_STATUS: WAITING_FOR_UPLOADER for the 12 full-quality video files (6 Movie Maker originals, 6 CRF 14 masters). The chart, 3 panels and 6 review previews are on Drive and READY_FOR_EDIT.
STORY: docs/dev/track_intel/content/issue-161/phase-d-style-v3/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-161/phase-d-style-v3/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-161_PHASE-D-DRIVING-STYLE-V3 = 1DvrZZavpatI12LUaqtV4Aw1xFfOQOkpy. Uploaded and verified by id, parent and byte size:
  - ref01-style-v3-before-after-chart__v001.png = 1egd5y_BGwrtIUYFhvdolPLcTB8jxfnYA (266 522 bytes)
  - ref01-kaiju-pro-before-after-side-by-side__preview__v001.mp4 = 1t8qm2NG-7PXJA5ZWhqdtYrpIwIhtjBO0 (2 654 995)
  - ref01-kaiju-pro-before-after-sequential__preview__v001.mp4 = 177y8IWnYoQ0ApNyQxs_v3W0Ypgi5ttkz (5 331 482)
  - ref01-kaiju-pro-before-after-panel__v001.png = 1_DGkZ-1gEMf6I1ni6jrj2OOpZqJTSs8o (150 148)
  - ref01-kaiju-safe-before-after-side-by-side__preview__v001.mp4 = 1G1YZPVl751L0pyJc-4RwslgVmPE1lgC5 (2 863 437)
  - ref01-kaiju-safe-before-after-sequential__preview__v001.mp4 = 1MrEyWX6GoEpjJ7Fq50AWguVaaV26WZF_ (5 460 658)
  - ref01-kaiju-safe-before-after-panel__v001.png = 1IjbZH2qhXY3vN_ZlLNfcFf4wUYS_5JkC (148 544)
  - ref01-kaiju-content-before-after-side-by-side__preview__v001.mp4 = 16ie2-Zjg2OX7KVz_R_2taJ1Hrinm75mI (2 690 272)
  - ref01-kaiju-content-before-after-sequential__preview__v001.mp4 = 1vjVBdYGPHnYpMsh3BEJPSpszMlqXj7-x (5 337 727)
  - ref01-kaiju-content-before-after-panel__v001.png = 1o_j2yRPxp_YboCYgZ5fcAB1L6B9k9pZt (128 228)
  Staged for the central uploader (SHA256SUMS verified + TRANSFER.md): /tmp/claude-0/s/030147162281/scratchpad/UPLOADER_PACKAGE_issue161_phased_v3_v001, 12 files, 3 393 971 812 bytes (6 Movie Maker AVIs, 485-506 MB each; 3 side-by-side and 3 sequential CRF 14 masters, 30-108 MB each); checksums in manifest.json.
BRAKI: the 12 full-quality video files are not on Drive yet (over the ~7.5 MB connector limit; central uploader; the staging disappears when the container is reclaimed; the runs can be re-rendered from the committed checkpoints with ai_driver_capture.gd, same trace, not byte-identical). Footage covers KAIJU only. No phone recording of REF LAB 1.8. No accepted-profile footage (none is accepted).
```
