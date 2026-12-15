# Handoff — #164 REF LAB 1.4 (versionCode 5) — Claude Code, 2026-12-15

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.4 (+ #160 Driver Academy in the same build). Owner feedback relayed in chat on 2026-12-15 ("OWNER FEEDBACK — REF LAB 1.4 + DRIVER ACADEMY"): round the Warsaw junction spike at about (80, 9) like the original track, keep asphalt/kerb/wall smooth with visual = collision, check similar junctions on Warsaw and Mondello, keep old recordings and all 1.2/1.3 improvements; new APK REF LAB 1.4 versionCode 5; do not change QA70 or main. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (local + CI), Python 3 + numpy/matplotlib/Pillow, Android build-tools 35.0.1 apksigner (CI).
BASE BRANCH + SHA: REF LAB 1.3 (LAB code 11839b6e, workflow 3d98e525) on claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. Junction commit 6577590c; LAB code commit (APK source, game/ tree) fa55a9fb48437f80edc6a04223176c6b1c98faac; workflow commit d65912d1. Docs commits follow.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; nothing touched in main / QA70.
PATHS TOUCHED (1.4 junctions): game/scripts/track_intel/reference/{nti_reference_track.gd, nti_ref_lab_hub.gd}, game/tracks/reference/v14/ (new), game/tests/track_intel/{nti_reference_test.gd, nti_reference_union_test.gd, golden_reference_v11.json}, tools/track_intel/{reference/make_v14_noses.py, scope_check.sh}, .github/workflows/nti-ref-lab-apk.yml, docs/dev/track_intel/v14/evidence, content/issue-164/ref-lab-1-4/v001. Academy paths: see issue-160-phaseC-step2-20261215-claude.md.
PATHS NOT TOUCHED: v13 / v11 / 1.0 track files (byte-identical, scope guard), car profiles, drive model, QA/STABLE packages, signer, production export presets, main.
WHY THIS FIX / USER EVIDENCE: owner accepted the 1.3 invisible-wall fix but the junction tip at (80, 9) remained a spike unlike the original; 1.3 closed it with tip posts.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_reference_track.gd: junction fillets from the track file (junction_fillets: near point + radius). _u_find_fillets pairs visible-edge ends from different passes; _u_make_fillet places the centre at the crossing of both edges offset by R (exact tangency) and builds one arc; union_sdn = min(passes, fillet sdf) (_u_fillet_sdn, custom PNPOLY _u_in_poly); the same arc drives the driving surface, verge, kerb, edge line and the wall/collision mesh (_u_barriers, _u_surface, _build_kerbs, _u_edge_line).
  - v14 files (make_v14_noses.py, byte-identical on rerun): Warsaw R7 at (80.2, 9.2) and R9 at (68.5, −34.7); Mondello R5 at (−40.1, 117.8). Hub loads v14 and keeps v13 / v11 links; label "1.4 circuit"; heading REF LAB 1.4.
TESTS (local on fa55a9fb game/ tree):
  - PASS tools/track_intel/run_tests.sh: contract 399/0, Phase B 519/0
  - PASS nti_reference_test --drives all 677/0 (includes v14 checks and the 1.4 golden = 1.3 hashes)
  - PASS nti_reference_union_test --drives all 144/0: tip posts 0 (v13: 2); per nose radius/tangency, collision on the arc, asphalt mesh = collision, kerb and wall on the arc, verge rounded; real-input drives at the noses Warsaw R7 72 drives / 47 contacts, R9 69 / 51, Mondello R5 60 / 44 — 0 contacts without a visible wall within 0.35 m
  - PASS nti_ref_vehicle_setup_test 64/0 (WiseFab / Odessa / stance / KAIJU A/B from 1.2 unchanged)
  - PASS nti_academy_test 57/0; academy boundary_test 12/0
  - PASS lab_app_test.sh 70/0
  - PASS scope_check.sh
  - PASS tools/run_godot_checks.sh: 130 tests (Godot import, real scenes, input, driving regressions), rc 0
  - CI run 49540013244 SUCCESS on d65912d1: game/ tree identical to fa55a9fb, scope PASS, reference quick 612/0, setup 64/0, union quick 135/0, academy 57/0, APK identity PASS
  - NOT RUN: Xbox controller, Windows export, physical Android
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.5_code5_fa55a9f.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 5, versionName 0.1.70-lab-ref.5; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.3: installs as an update over versionCode 4); APK SHA-256 55d30c184953be07a269d04f153d652c90c32b055b9cc04ece8ee1ffff62f3a7. Artifact 16880710507 NITRO-REF-LAB-5-d65912d1… (expires 2027-01-14): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/49540013244
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: fillet SDF evaluated only near the 3 noses (skipped when the pass distance is already deep inside); v13/v11 recordings keep their files and golden hashes; driving-surface holes dropped unchanged vs v13 (3).
WHAT REMAINS / WHY: owner phone drive through Warsaw (80, 9), (68.5, −34.7) and the Mondello junction.
NEXT SAFE ACTION: owner installs versionCode 5 (update over 4, same signer) and drives the junctions and the Driver Academy.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-15)
CONTENT_PLAN: #164 report comment of this session (before/after junction figures; official-map version Drive only)
CONTENT_STATUS: READY_FOR_EDIT (stills). Video: CAPTURE_PENDING (owner phone)
STORY: docs/dev/track_intel/content/issue-164/ref-lab-1-4/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/ref-lab-1-4/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-4 = 1v5vVGva6-aoG84Vk585DG2EMLzzQgLB1; files 1Imp36eDQGDbP9dtqpoqrQW6hJ3cUjWT_ (with official map, Drive only), 197fgdcQyKVYTF5JQ767RMIaab0JVBq1k (no map). Verified by returned id, parent and byte size.
BRAKI: no 1.4 video; next = owner phone recording through the rounded junctions.
```
