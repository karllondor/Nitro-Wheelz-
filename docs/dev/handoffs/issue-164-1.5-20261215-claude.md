# Handoff — #164 REF LAB 1.5 (versionCode 6) — Claude Code, 2026-12-15

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.5. Owner phone feedback on 1.4, relayed in chat on 2026-12-15 with 2 screenshots: (1) the hub track preview lines look scribbled ("jak by kura pazurem je narysowała"); (2) severe frame-by-frame stutter on Warsaw and Mondello ("Wszędzie przycina"); (3) a zone sticks out beyond the kerb, and corner zones should cover the whole corner, not only the entry. Do not change QA70 or main. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (local + CI), Python 3, Android build-tools 35.0.1 apksigner (CI).
BASE BRANCH + SHA: REF LAB 1.4 (LAB code fa55a9fb, workflow d65912d1) on claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. LAB code commit (APK source, game/ tree) a4461a5f7612d197391eaf2e82b9abc63733e823; workflow + docs commit a20fe5d90eb5b80a7ca0513a1c5ce035ee35c558. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; nothing touched in main / QA70.
PATHS TOUCHED: game/scripts/track_intel/reference/{nti_reference_track.gd, nti_training_recorder.gd, nti_reference_layout.gd, nti_ref_session.gd, nti_ref_lab_hub.gd}, game/tests/track_intel/{nti_academy_test.gd, nti_reference_union_test.gd}, tools/track_intel/{perf/perf_probe.gd, perf/clearance_sweep.gd, hub/hub_cards_capture.gd, zones/zone_capture.gd, zones/zone_spans.gd}, .github/workflows/nti-ref-lab-apk.yml, docs/dev/track_intel/{REFERENCE_PACK_1_5.md, ref_lab_1_5/, evidence/*1_4_vs_1_5.jpg, content/issue-164/ref-lab-1-5/v001}.
PATHS NOT TOUCHED: all track and layout files (v14 / v13 / v11 / 1.0 byte-identical, scope guard), car physics wall resolve (_u_resolve_wall still uses union_true_sdn), car profiles, drive model, QA/STABLE packages, signer, production export presets, main.
WHY THIS FIX / USER EVIDENCE: a headless per-tick probe showed the recorder's wall clearance (48-ray sphere trace x 10 body probes, every tick, even with recording off) cost 2.3–4.7 ms per tick on the union tracks with spikes up to 167 ms; single-pass tracks 0.1 ms. Render load was comparable across tracks. Details: docs/dev/track_intel/REFERENCE_PACK_1_5.md section 1.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_reference_track.gd: _u_boundary_build() stores the union boundary once (visible-edge interval segments, fillet arcs, open-route end caps) in a 2 m grid; union_boundary_depth(); wall_clearance_min(points, hint) with lower-bound prune. u_edge_intervals() cache shared by edge lines, kerbs and the boundary.
  - nti_training_recorder.gd: _post_tick uses wall_clearance_min; run manifest records zones_bound.
  - nti_reference_layout.gd: apply_corner_spans() (idempotent) widens outer zones with estimated length over the whole corner from curvature_at(s); clamped to neighbours (2 m) and scoring start..finish; never shorter than the file.
  - nti_ref_session.gd: outer-zone band drawn only where the real edge exists (0.5 m steps); IZ/TG discs clipped to the road polygon.
  - nti_ref_lab_hub.gd: RouteMap draws the sampled centre line from the track control points (smooth, casing + core, start/finish dots); heading REF LAB 1.5.
TESTS (local on a4461a5f game/ tree):
  - PASS nti_reference_test --drives all 677/0
  - PASS nti_reference_union_test --drives all 156/0 (12 new 1.5 checks: 0 contact flips over 600 poses, near-wall within 3 cm, >= 5x faster, boundary built, corner rule)
  - PASS nti_ref_vehicle_setup_test 64/0; nti_academy_test 57/0; contract 399/0; Phase B 519/0; lab_app_test.sh 70/0; scope_check.sh PASS
  - PASS tools/run_godot_checks.sh: 130 tests, rc 0
  - PASS clearance sweep 20 000 poses: 0 contact flips, within 2.5 cm of an exact referee (ref_lab_1_5/clearance_sweep.txt)
  - CI run 49580156955 SUCCESS on a20fe5d9: source commit check, scope PASS, reference, setup, union (incl. 1.5 checks), academy, APK build, signer and identity PASS
  - NOT RUN: Xbox controller, Windows export, physical Android
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending. Desktop per-tick numbers are not phone numbers.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.6_code6_a4461a5.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 6, versionName 0.1.70-lab-ref.6; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.4: installs as an update over versionCode 5); APK SHA-256 967ce483bff027d48eaafa2bac3c69a9345c9b2a4748dc53bd7ddc749af14282. Artifact 16899608700 NITRO-REF-LAB-6-a20fe5d9… (expires 2027-01-14): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/49580156955
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: recorder clearance on curves may differ up to ~2 cm from the exact value (edge polyline chord); contact flag identical in all sampled poses. Reference score of 1.5 runs is not directly comparable to 1.4 runs (corner spans are wider). Layout files unchanged; old runs stay readable.
WHAT REMAINS / WHY: owner phone drive on Warsaw and Mondello to confirm the stutter is gone; owner check of the new card lines and corner zones. Backlog (owner decision, not implemented): Academy "ZALICZONE" + chequered-flag animation + unlock next exercise.
NEXT SAFE ACTION: owner installs versionCode 6 (update over 5, same signer) and drives Warsaw and Mondello.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-15)
CONTENT_PLAN: #164 report comment of this session (CONTENT_PLAN section): before/after stills of hub cards and two Warsaw zones; perf numbers as text
CONTENT_STATUS: READY_FOR_EDIT (stills). Video: CAPTURE_PENDING (owner phone)
STORY: docs/dev/track_intel/content/issue-164/ref-lab-1-5/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/ref-lab-1-5/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-15_ISSUE-164_REF-LAB-1-5 = 1KEcYaOt_YfMixIVRgXn6Nbgb9HiUPi1i; 6 files (hub cards 1.4/1.5, Warsaw OZ5 1.4/1.5, Warsaw OZ1 1.4/1.5). Verified by returned id, parent and byte size.
BRAKI: no 1.5 video; the stutter fix can only be shown on the owner's phone.
```
