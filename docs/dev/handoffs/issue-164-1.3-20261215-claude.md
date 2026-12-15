# Handoff — #164 REF LAB 1.3 (versionCode 4) — Claude Code, 2026-12-15

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.3. Claim comment 7725483189; correction comment 7726264827. Owner: karllondor. Scope approved by the owner in chat on 2026-12-15 (fix the invisible wall at the marked corner; correct the wrong explanations; Warsaw IZ3 geometry; true-scale line test on all 7 tracks; keep WiseFab, wheel setup, KAIJU A/B and old recordings; 1.3 = versionCode 4 based on 1.2).
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official.ed1daf0bf (local + CI), Python 3 + numpy/matplotlib/Pillow (fit and figures), Android build-tools 35.0.1 apksigner (CI).
BASE BRANCH + SHA: REF LAB 1.2 head b21a06ad (GPT-6.2, agent/gpt-ref-lab-1-2; versionCode 3, source 41fc85ec), fast-forwarded into claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. LAB code commit (APK source) 11839b6ebb6f0070176cdc4ffabd664640772383; workflow commit 3d98e525. Docs/content commits follow.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; nothing touched in main/QA70.
PATHS TOUCHED: game/scripts/track_intel/reference/{nti_reference_track.gd, nti_ref_lab_hub.gd}, game/tests/track_intel/{nti_reference_test.gd, nti_reference_union_test.gd, golden_reference_v11.json}, game/tracks/reference/v13/ (new), three 1.2 .uid files, tools/track_intel/{scope_check.sh, reference/fit_circuit_v11.py, reference/maps/REF05_wall_iz3.json}, .github/workflows/nti-ref-lab-apk.yml, docs (REFERENCE_PACK_1_3.md, corrections in the 1.1 doc/handoff/story/manifest, v13/evidence, content/issue-164/ref-lab-1-3/v001).
PATHS NOT TOUCHED: the v11 and 1.0 track files (byte-identical, scope guard), car profiles, drive model, QA/STABLE packages, signer, production export presets.
WHY THIS FIX / USER EVIDENCE: the owner circled the Warsaw waist corner (world ≈ 80, 9) as an invisible wall. A real-scene drive test reproduced it: 9 of 258 contacts with no drawn wall within 0.35 m. Warsaw IZ3: the 1.1 road ran half its width behind the official wall (target 9.6 m from the official box).
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_reference_track.gd union_true_sdn(): true depth inside shared asphalt (48-ray sphere trace, only where min-over-segments underestimates). Used by _u_resolve_wall and the union wall_clearance. _u_corner_joins adds a tip post at sharp infield wedges.
  - fit_circuit_v11.py --rev 1.3: wall_correction() shifts the Warsaw road so the edge sits on the traced wall (REF05_wall_iz3.json, 213 points), smoothstep ramps; true-scale line blended over 45 m in the wall stretch only. The new file is v13/ref05_warsaw_v13.json; the hub loads v13 and keeps the v11 link.
  - Default 1.1 output still reproduces the v11 files byte for byte.
TESTS (local, on 0859773b unless noted; label/uid-only change to 11839b6e re-tested):
  - PASS tools/track_intel/run_tests.sh: contract 399/0, Phase B 519/0
  - PASS tools/track_intel/run_godot_checks.sh: 130 tests (Godot import, real scenes, input, driving regressions)
  - PASS nti_ref_vehicle_setup_test 64/0
  - PASS nti_reference_test --drives all 549/0; --drives quick on 11839b6e 484/0
  - PASS nti_reference_union_test --drives all 83/0 (real boundary stops 3988/3988 Warsaw, 5297/5297 Mondello; 7 drives 0 contacts; into-wall control registers)
  - PASS lab_app_test.sh 70/0
  - Junction drive test: 0/255 invisible (was 9/258); top tip 0/333; Mondello 0/269
  - PASS scope_check.sh
  - CI run 49485496803 SUCCESS on 3d98e525: reference quick 484/0, setup PASS, union quick 74/0, scope PASS, game/ tree identical to 11839b6e
  - NOT RUN: Xbox controller, Windows export, physical Android
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.4_code4_11839b6.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 4, versionName 0.1.70-lab-ref.4; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.2, installs as an update); APK SHA-256 d42b7403e2b988e950cc7a0b528b3b73df705cfae8b45de242f5696fcdc96861. Artifact 16852618793 (expires 2027-01-14): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/49485496803
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: union_true_sdn costs extra ray marches only inside shared asphalt (counted as true_depth_queries); old recordings keep v11 via the hub "v11" link and the 1.1 golden set; WiseFab/ODESSA kits, stance and KAIJU #149 A/B from 1.2 are unchanged (setup test 64/0). The true-scale line was not adopted (zone gaps worse on 6/7 tracks).
WHAT REMAINS / WHY: owner phone drive through the junction and IZ3 (needs the APK on the phone). Rebuilding this exact APK later: dispatch the workflow from commit 3d98e525, because the workflow requires game/ at HEAD to equal 11839b6e and later commits (Phase C) may change it.
NEXT SAFE ACTION: owner installs versionCode 4 and checks the Warsaw marked corner and IZ3. Stop at the Owner Feasibility Gate for 1.3.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7), read at start and again before this handoff (2026-12-15)
CONTENT_PLAN: #164 comment 7725483189: junction before/after, IZ3 before/after, guide comparison; full stills on Drive, no bulk render
CONTENT_STATUS: READY_FOR_EDIT (stills). Video: CAPTURE_PENDING (owner phone)
STORY: docs/dev/track_intel/content/issue-164/ref-lab-1-3/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/ref-lab-1-3/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-3_11839b6 = 1ez0tKNNcI92qoLGD9iDnZhHZsgQiS8Eg; files 1A5HeT4xNrfHyeoFv5CH06CRjuHNksgDG (junction), 1ubxVfhajkzf27eHK-rHuXl7PuIx7DnQM (IZ3 with the official map, Drive only), 1R9EBl2mWIJBC-okperx2b3B3lAWrpG2B (guide test). Each verified by returned id, parent and byte size.
BRAKI: no 1.3 video. Next: owner phone recording of Warsaw (junction + IZ3). The 1.1 clip masters are still WAITING_FOR_UPLOADER (unchanged).
```
