# Handoff — #164 REF LAB 1.6 (versionCode 7) — Claude Code, 2026-12-17

```text
ISSUE / CLAIM / OWNER: #164 NITRO REFERENCE DRIFT PACK, REF LAB 1.6. Owner phone feedback on 1.5, in chat on 2026-12-16: "Wygląda ok trochę przycina na początku a tak to jest ok powinna się trasa załadować zanim skończymy ładowanie i dojdzie do możliwości pierwszego przejazdu." Do not change QA70 or main. Owner: karllondor.
MODEL / TOOL VERSIONS: Claude Code 2.1.347 (cloud session); session model as reported by get_session. Godot 4.7.2.stable.official (local + CI), Python 3, Android build-tools 35.0.1 apksigner (CI).
BASE BRANCH + SHA: REF LAB 1.5 (game tree a4461a5f, handoff 712499f8) on claude/gracious-pascal-148eed.
WORK BRANCH + HEAD SHA: claude/gracious-pascal-148eed. 1.6 fix 35faed906475007d1c68a7d6944e9710228032d0. APK source game tree a320f85f5ebe88813aac5bcd74e33ac8b2dff482 (= 35faed90 plus the #161 Phase D driver WIP files, which the app does not load). Workflow commit 6818dd99da9a4c90fa5529fde79b1474516ff7bb. This handoff commit follows.
OTHER OPEN PRs REVIEWED: none opened or changed; no PR created; no merge; nothing touched in main / QA70.
PATHS TOUCHED: game/scripts/track_intel/reference/{nti_ref_session.gd, nti_ref_lab_hub.gd}, tools/track_intel/perf/startup_probe.gd, .github/workflows/nti-ref-lab-apk.yml, docs/dev/track_intel/{REFERENCE_PACK_1_6.md, ref_lab_1_6/, content/issue-164/ref-lab-1-6/v001}.
PATHS NOT TOUCHED: production race scene / race.gd, drive model, car profiles, track and layout files, Academy, saves, QA/STABLE packages, signer, production export presets, main.
WHY THIS FIX / USER EVIDENCE: a start-up probe (xvfb, llvmpipe, fresh shader cache) showed that in 1.5 three things happened after the car became drivable: the overlay, HUD and recorder build; first-draw material compiles; and the AUTO quality governor's step-downs. First frame after drivable was 233 ms (REF-01) and 247 ms (REF-05). The REF-05 worst frame while driving was 1628 ms. Details: docs/dev/track_intel/REFERENCE_PACK_1_6.md.
IMPLEMENTATION + EXACT FILE/FUNCTION:
  - nti_ref_lab_hub.gd: opens LOADING TRACK and keeps it over the scene change.
  - nti_ref_session.gd: holds the race tick from its _ready and builds overlay/HUD/recorder as soon as the race's _ready returns. Under the screen it draws every material once (whole-track overview with all overlay parts, a skid strip, both race cameras) and runs the AUTO decisions through the governor's own _govern(). Then it closes the screen and gives back the tick and pedals. session.built = warm.
  - tools/track_intel/perf/startup_probe.gd: frame times from load through 14–20 s of driving, plus the order of the AUTO decisions.
TESTS:
  - Local on the 1.6 code (before the driver files): PASS nti_reference_test 677/0, nti_reference_union_test 156/0, nti_academy_test 57/0, nti_ref_vehicle_setup_test 64/0; scope_check.sh PASS
  - CI run 49941211289 SUCCESS on 6818dd99 (game tree a320f85f): source commit check, scope PASS, nti_reference_test, nti_ref_vehicle_setup, nti_reference_union_test, nti_academy_test PASS, APK build, signer and identity PASS
  - NOT RUN: Xbox controller, Windows export, physical Android
ANDROID / WEB / DESKTOP DEVICE PROOF: NOT RUN. OWNER_PHONE_PASS pending. Probe numbers come from a software renderer, not a phone.
APP VERSION / ARTIFACT LINK: NITRO-REF-LAB_v0.1.70-lab-ref.7_code7_a320f85.apk, package com.karllondor.nitrowheelz.lab.ref, versionCode 7, versionName 0.1.70-lab-ref.7; signer SHA-256 cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2 (same as 1.0–1.5: installs as an update over versionCode 6); APK SHA-256 898442b946fe4b7fcb924d5c6199f83032f1f6e52e51ca54c42a7ddc13e32432. Artifact 17066221234 NITRO-REF-LAB-7-6818dd99… (expires 2027-01-16): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/49941211289
STATUS: CODE_READY yes · CI_PASS yes · APK_DELIVERED yes (Actions artifact) · OWNER_PHONE_PASS NOT RUN
REGRESSION RISKS: loading takes longer (on the software renderer, REF-01 14.5 s → 26.3 s and REF-05 4.1 s → 12.9 s until drivable; the phone will differ). The AUTO quality decision is now taken on the warm-up frames under the screen, not on the first driving frames. On REF-01 the probe saw 8 frames over 50 ms in a 20 s drive vs 4 in the 14 s 1.5 drive; the worst came 17 s into the drive.
WHAT REMAINS / WHY: owner phone check. Does the first drive start without the stutter, and is the load time acceptable? Backlog (owner decision, not implemented): Academy "ZALICZONE" + chequered-flag animation + unlock next exercise.
NEXT SAFE ACTION: owner installs versionCode 7 (update over 6, same signer), opens Ferropolis and Warsaw, and drives the first metres.
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 @ 92e369e318fede5aaf5156c71b98988e1121fed6 (main 7a96eea7453bc14135943d0c47546584bcced777), read at resume and again before this handoff (2026-12-17)
CONTENT_PLAN: before/after of the start of the first drive. A frame-time chart from the start-up probe (1.5 vs 1.6, Ferropolis and Warsaw); the phone video is the owner's.
CONTENT_STATUS: READY_FOR_EDIT (chart). Video: CAPTURE_PENDING (owner phone)
STORY: docs/dev/track_intel/content/issue-164/ref-lab-1-6/v001/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-164/ref-lab-1-6/v001/manifest.json
DRIVE: folder 01_STORIES/2026-12-17_ISSUE-164_REF-LAB-1-6 = 1r3rqnpadQ_AHuwIZ9QjGB7ehzCGI5jcO; ref-lab-1-6-first-frames__v001.png = 1NYRs_QcpW1wHEP33RzHv99zPJUR-Ck8p (133 801 bytes). Verified by returned id, parent and byte size.
BRAKI: no phone video and no phone load time; only the owner's phone can show the start without stutter.
```
