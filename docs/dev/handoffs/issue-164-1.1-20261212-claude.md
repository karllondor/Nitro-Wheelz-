# Handoff — #164 NITRO REFERENCE DRIFT PACK 1.1 · Owner QA FAIL correction · all seven tracks rebuilt · Owner Feasibility Gate

```text
ISSUE / CLAIM / OWNER: #164 · Owner QA FAIL spec https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648584640 · claim + CONTENT_PLAN https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648632445 · owner karllondor
MODEL / TOOL VERSIONS: Claude Code 2.1.346 (model recorded in the #164 comments, not in repository files) · Godot 4.7.2.stable.official (Linux x86_64; headless for tests, xvfb + Mesa llvmpipe 25.2.8 gl_compatibility for renders) · Python 3.13.18, numpy 2.5.3, Pillow 13.0.0 · ffmpeg 6.1.1 · Android build-tools 35.0.1 aapt2 + apksigner (local APK verification) · gh 2.89.0 · git 2.43.0
BASE BRANCH + SHA: 1.0 delivered LAB code 460609d09b0998babc223d4dee14aca8ce4b687b (Owner-tested APK 0.1.70-lab-ref.1) on the verified head b56b1455; main observed 7a96eea7453bc14135943d0c47546584bcced777 (unchanged during the task)
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed · 283e6691 1.1 A fit + physical union · be371ce2 union collision verification · 63e675dc guide/hub/HUD · f7aea416 uid · 44d8aee6 overlay emphasis = FINAL LAB CODE 44d8aee6536b49a5335b9d1adad28975ff0413b1 (the game/ tree in the APK) · 3b18c694 workflow source pin · evidence/content/handoff commits after it touch no game/ file (final head SHA in the #164 report comment). Plain pushes, no force, no merge, no PR.
OTHER OPEN PRs REVIEWED: 47 open PRs, all drafts, the same set as at the 1.0 handoff (none updated after 2026-12-10T17:21Z). None touches track_intel/**, tracks/reference/** or nti_ref_*. The race.gd / replay dependency notes of the 1.0 handoff still apply unchanged.
PATHS TOUCHED / PATHS NOT TOUCHED:
  - Added:
    - tools/track_intel/reference/fit_circuit_v11.py (fit tool);
    - game/tracks/reference/v11/** (7 tracks + 7 layouts, version 1.1, with V1 SHA-256 links);
    - game/tests/track_intel/nti_reference_union_test.gd (+ .uid) and golden_reference_v11.json;
    - docs/dev/track_intel/REFERENCE_PACK_1_1.md, docs/dev/track_intel/v11/** (fit report and plots, evidence);
    - docs/dev/track_intel/content/issue-164/ref-pack-1-1/v001/ (story package);
    - this handoff.
  - Modified, all LAB files:
    - game/scripts/track_intel/reference/nti_reference_track.gd (union collision: end cut, tie ownership, corner joins, two-sided shape);
    - nti_ref_session.gd (smooth guide, chevrons, current-visit emphasis, compact HUD, LAB drawer, DEBUG off);
    - nti_ref_lab_hub.gd (Nitro UI kit hub, v11 track list);
    - game/tests/track_intel/nti_reference_test.gd (1.0 + 1.1 sets, Phase B known list, golden hashes, DEBUG-off check);
    - .github/workflows/nti-ref-lab-apk.yml (versionCode 2, source 44d8aee6, union test step).
  - NOT touched:
    - V1 tracks/layouts, V1 runs, V1 content package v001, the 1.0 handoff;
    - race.gd, nti_ref_race.gd, the judge, PRO SCORE, CLASSIC, the training recorder / run store / export;
    - replay formats, physics, cars, cameras, controls;
    - Phase A / Phase B files and goldens, project.godot, export_presets.cfg, build_ref_lab_apk.sh;
    - QA70 / STABLE packages and signers, main.
WHY THIS FIX / USER EVIDENCE: Owner installed 0.1.70-lab-ref.1 and failed it (ten portrait screenshots): track geometry, collision boundaries (invisible walls inside the shared asphalt at Warsaw and Mondello), reference lines and the UI. Spec 7648584640 sections A–E.
IMPLEMENTATION + EXACT FILE/FUNCTION: see docs/dev/track_intel/REFERENCE_PACK_1_1.md (what changed, geometry table, union results, Phase B triage, hashes, UI, tests, APK).
  - Geometry: fit_circuit_v11.py, a deterministic penalised least-squares fit of the 1.0 in-game route, with a constant 24 m section, 1.25 m kerbs + 0.42 m to the wall, approach ≥ 25 m, runout ≥ 38 m, and zone stations mapped by ordered route position.
  - Union: nti_reference_track.gd union_sdn / u_edge_visible (U_TIE_M) / u_wall_visible (earlier-pass ownership) / _u_corner_joins / U_END_CUT_M; ConcavePolygonShape3D backface_collision.
  - Line: layout reference_line.raw_map_points_m (immutable), guide_points_m (drawn), points_m (feasible trajectory, scored), unresolved_constraints.
  - Overlay: nti_ref_session.gd _update_emphasis (window from 10 m behind to 150 m ahead; other parts at alpha 0.16).
  - UI: nti_ref_session.gd LAB card + drawer under STYLE.live_metrics; nti_ref_lab_hub.gd NWTheme/NWUI pages.
TESTS: PASS / FAIL / NOT RUN
  - PASS nti_reference_test.gd --drives quick on 44d8aee6: 357 checks, 0 failed (also in CI run 48962061481: 357/0).
  - PASS nti_reference_test.gd --drives all on 63e675dc (game diff to 44d8aee6 = overlay emphasis only): 422 checks, 0 failed.
    - All 7 tracks FINISHED with the grip-only LAB scripted driver.
    - Checks include: V1 hashes = 1.0 golden; 1.1 hashes = 1.1 golden; constant 24 m; V1 SHA links; exact Phase B known list; old-run identity; ordered sampling on both sets; DEBUG off by default.
  - PASS nti_reference_union_test.gd --drives all on 44d8aee6: 55 checks, 0 failed.
    - Edge audit; wall band; off-centre sweeps at every named Owner spot and shared station, on every visit, at 7 headings; mesh parity; negative and positive controls.
    - Real-input traversals of REF-05 and REF-04 at offsets −6/0/+6 m: 0 wall contacts, no teleport. Into-wall control: 1 contact.
    - CI (quick drives): 46/0.
  - PASS tools/run_godot_checks.sh (full production regression suite): EXIT 0, 163 PASS lines, "PASS: Godot import, real scenes, input and driving regressions". Its own NOT RUN line: Xbox real controller, Android, Windows export, physical device performance.
  - PASS tools/track_intel/run_tests.sh: scope PASS, nti_contract_test 399/0, nti_event_test 519/0.
  - PASS tools/track_intel/lab_app_test.sh (Phase B NTI LAB app): 70 checks, 0 failed.
  - PASS layout validators on all 14 tracks (1.0 + 1.1).
  - Phase B triage: 5 V1 findings cleared. New on 1.1: REF-05 TURN_MISMATCH IZ3 (~~smooth road removes a V1 digitising flick~~ — **corrected 2026-12-15:** the 1.1 road ran with half its width behind the official wall at IZ3, and V1 only got a STRAIGHT WARN there (R ≈ 725 m), not a pass via a flick; fixed in REF LAB 1.3, see `docs/dev/handoffs/issue-164-1.3-20261215-claude.md`; zone kept where the map puts it) — asserted exactly, Owner decision needed.
  - NOT RUN: drifting test (would need a driver model, out of scope; all drives are labelled grip-only scripted); phone install/update, touch, Android BACK, device FPS; Owner driving.
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN on a phone (no device in this cloud container). Desktop: xvfb renders only. APK identity verified locally (aapt2 badging, apksigner v2+v3).
APP VERSION / ARTIFACT LINK: NITRO REF LAB 0.1.70-lab-ref.2 (versionCode 2), package com.karllondor.nitrowheelz.lab.ref, label NITRO REF LAB, targetSdk 36.
  - Built from 44d8aee6 by CI run https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48962061481 (workflow on 3b18c694).
  - Artifact NITRO-REF-LAB-2-3b18c6944634539ce71ee4ffef28c5f835f05507 (id 16610884029, zip sha256 72e319370b4f5904f9e3f64487720e98c517c81d03e5bfce531a791377c7a816, expires 2027-01-11T10:19:28Z).
  - File NITRO-REF-LAB_v0.1.70-lab-ref.2_code2_44d8aee.apk, 154,270,217 bytes, SHA-256 c8f5ad3260e3b40a97bdc28601c7a0597b37a3acd4e108fa2e7f40e4bee19360.
  - Signer cert SHA-256 CD:1A:E2:A4:A2:54:19:1A:E4:23:BF:23:A6:BC:C6:0F:A8:2D:36:9D:13:96:51:4B:B1:75:4E:0C:66:9B:7B:E2 (CN=Nitro Wheelz Debug), the same as versionCode 1, so it installs as an update and keeps user:// LAB data.
  - Status: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (retained Actions artifact) · OWNER_PHONE_PASS NOT RUN.
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED:
  - Separate LAB package; production code and physics unchanged (full suite PASS).
  - V1 tracks and runs unchanged and still loadable: hash-asserted, and old runs keep their V1 identity.
  - Risks:
    (1) Warsaw IZ3 TURN_MISMATCH (Owner decision);
    (2) one 0.25 m² uncovered wall-band sample at Warsaw (75.4, −43.7), under the 0.5 m² limit;
    (3) the guide is limited by the swept body on 1–10 stretches per track (listed, labelled in DEBUG);
    (4) scale is still APPROXIMATE;
    (5) with DEBUG on, a world-space LINE LIMITED label can sit behind the open drawer (cosmetic);
    (6) update-in-place behaviour on the Owner's phone not yet observed;
    (7) the faster Content Lab capture driver (≤ 17 m/s) ~~slides wide into Warsaw OZ1 and~~ touches the visible outer wall (s 128 m, hard) — **corrected 2026-12-15:** no slide (drift ≈ 2° at impact); the car crossed the road at 45–68° and hit nose-first because the 1.1 guide crosses there too steeply (stretched with the road width); the second light touch is the car coasting after the capture released all inputs at 16 s — the slower test drivers make 0 contacts; this is the real boundary wall, not a phantom, but the reference line runs close to the wall there.
WHAT REMAINS / WHY: the repeated Owner Feasibility Gate (mandatory, next) — install the update over 0.1.70-lab-ref.1, check the old runs, drive all seven (Warsaw and Mondello crossings first), and decide on Warsaw IZ3. Autonomous training, Driver Academy work and any production merge are NOT started.
NEXT SAFE ACTION FOR THE NEXT AGENT:
  - Wait for the Owner verdict on #164.
  - Before any change, re-run nti_reference_test.gd --drives all, nti_reference_union_test.gd --drives all and tools/track_intel/run_tests.sh.
  - Geometry changes go through fit_circuit_v11.py. Any geometry change must edit golden_reference_v11.json in a reviewed commit: never refresh it silently.
  - Raise REF_LAB_VERSION_CODE (3 next) for every new LAB APK.
```

## Dev Log content handoff

```text
WORKFLOW_REF: https://github.com/karllondor/Nitro-Wheelz-/blob/92e369e318fede5aaf5156c71b98988e1121fed6/docs/content-lab/MEDIA_WORKFLOW.md — v2.2, commit 92e369e318fede5aaf5156c71b98988e1121fed6, read from main 7a96eea7453bc14135943d0c47546584bcced777 at task start (08:49Z) and again at 10:29Z and 10:48Z before this handoff (drive-config.json same main commit, unchanged)
CONTENT_PLAN: posted with the 1.1 claim on #164 before changes (https://github.com/karllondor/Nitro-Wheelz-/issues/164#issuecomment-7648632445)
CONTENT_STATUS: WAITING_FOR_UPLOADER — 26 stills (7 V1-vs-1.1 top-down pairs, 9 union spots, 5 hub pages, 5 race/HUD) + 1 CRF 32 review preview of the 18 s Warsaw clip on Drive (verified: returned ID, parent folder, title, fileSize = local bytes; stored-copy hash not re-downloaded). The 2 full-quality clip files (Movie Maker original 278,893,778 B, CRF 14 edit master 127,863,163 B, 1080x1920 60 fps with game audio) follow the central-uploader route (Owner decision 2026-12-12): unchanged, SHA256SUMS + TRANSFER.md. SOURCE_QUALITY = REVIEW_REQUIRED. The 1.0 story's V1 masters stay WAITING_FOR_UPLOADER (unchanged).
STORY: docs/dev/track_intel/content/issue-164/ref-pack-1-1/v001/STORY.md (intended content-lab path docs/content-events/2026-12-12/issue-164/44d8aee6536b49a5335b9d1adad28975ff0413b1/v001/)
MANIFEST: docs/dev/track_intel/content/issue-164/ref-pack-1-1/v001/manifest.json
DRIVE: 01_STORIES/2026-12-12_ISSUE-164_REF-PACK-1-1_44d8aee — folder 1j62QJbQs3taH_TY4zIBuQNhX8rrYR_Op https://drive.google.com/drive/folders/1j62QJbQs3taH_TY4zIBuQNhX8rrYR_Op (direct upload with this session's Google Drive connector). Central-uploader package: /tmp/claude-0/s/030147162281/scratchpad/r11/UPLOADER_PACKAGE_issue164_ref11_v001 in this ephemeral session container (2 files, 406,756,941 bytes, expiry unknown).
BRAKI: (1) TRANSPORT GAP as in 1.0: no retained-artifact / large-file route from this session for the 2 clip masters (and the 12 V1 masters); they are lost when the container is reclaimed (re-render command in the manifest, not byte-identical); (2) no Owner driving or phone capture on 1.1 (repeated gate not reached); (3) stored-copy hashes not re-verified by download; (4) CONTENT_QUALITY manual review and holds registry not done; (5) package not pushed to content-lab (collector branch); (6) attempt stages (union wall gaps, Mondello finish mark) are documented as test numbers and text, not stills (failing builds were not captured).
```
