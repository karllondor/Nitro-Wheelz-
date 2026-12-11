# Handoff · #159 · PHASE B OWNER QA APK (NTI LAB)

BRANCH: `claude/gracious-pascal-148eed` · BASE: Gate B `0b3a2e6a73c090ca54deb908e8a6263c3b5973e9`
LAB CODE COMMIT (APK source): `b6fab50742adec8a67313c4ae13ca5080fd7f374` · workflow commit `cf6279a287f9f2a670eab836b0da2685b1321515` (game/ tree identical, checked by the workflow) · docs on top.
main stays `7a96eea7453bc14135943d0c47546584bcced777`, qa-channel `fbde76f4fc6caa185086f651c07773963959dcf7`. No PR, no merge, no version bump, no Phase C/D.

## Status (independent)
* CODE_READY: YES (b6fab50)
* CI_PASS: YES, run https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48868268333 (workflow `NTI LAB APK`, check_project + build + identity + upload)
* APK_DELIVERED: YES as a retained Actions artifact (30 days): https://github.com/karllondor/Nitro-Wheelz-/actions/runs/48868268333/artifacts/16567125684 (artifact `NTI-LAB-1-cf6279a287f9f2a670eab836b0da2685b1321515`, zip 133,389,498 B). GitHub Release route refused for this session type (HTTP 403), Drive connector limit 7 MB, so the artifact is the delivery route.
* OWNER_PHONE_PASS: PENDING (not run: no phone, no emulator; /dev/kvm missing on the build host). No diagnostic APK is a production PASS.

## The APK (verified after download from the real URL)
file `NTI-LAB_v0.1.70-lab-nti.1_code1_b6fab50.apk` · 153,903,786 bytes · SHA-256 `a274246c8c4f1f24fdf21f222019867738512b47cabbe5386ddaa8039d946963`
package `com.karllondor.nitrowheelz.lab.nti` · label `NTI LAB` · versionName `0.1.70-lab-nti.1` · versionCode 1 · targetSdk 36 · arm64-v8a + x86_64
signer SHA-256 `CD:1A:E2:A4:A2:54:19:1A:E4:23:BF:23:A6:BC:C6:0F:A8:2D:36:9D:13:96:51:4B:B1:75:4E:0C:66:9B:7B:E2` (the persistent project debug key, same signer as QA; apksigner verify OK, 1 signer) with a DIFFERENT package: it installs beside QA70 / STABLE and cannot overwrite them. QA70 (versionCode 70 line), channel signer and versionCodes unchanged.
Also built locally (throw-away key, SHA-256 1d1221db…0848, signer F6:86:…42:A6): same source, not the delivered file.
Toolchain: Godot 4.7.2.stable.official.ed1daf0bf + export templates 4.7.2.stable; CI JDK 17 (Temurin), local JDK 21.0.13.1; Android build-tools 35.0.1, platform android-35.

## Install
See `docs/dev/track_intel/LAB_APK.md`: download the artifact zip, unzip, check SHA256SUMS, install the APK ("NTI LAB" icon with a yellow LAB band); updates of later LAB builds work in place (same signer). Remove by uninstalling.

## What changed since Gate B (only NTI paths + the LAB workflow; scope check PASS, Phase A files byte-identical)
* `game/scripts/track_intel/lab/nti_lab_hub.gd` + `scenes/labs/nti_lab_hub.tscn`: start screen, BACK / MENU (700 ms double-BACK debounce).
* `nti_zones_lab_mobile.gd`: Phase A lab as a SUBCLASS (portrait UI, big targets, per-layer notes, touch); `nti_zones_lab.gd` untouched.
* `nti_event_lab.gd` (Phase B lab): portrait top bar + bottom sheet LAYERS / LEGEND / CHECKS / SETUP / INFO, landscape panels, captioned selector groups (TRACK, CAR, EVENT TYPE, DIRECTION, DRIFT PROFILE, VIEW), LAYERS tab with an explanation per layer grouped SCORED / GEOMETRY ONLY / REPORTS, clear ON state, SCENERY toggle (off by default on Android), no clipped labels. Layer ids and analysis unchanged.
* `nti_touch_nav.gd`: one-finger pan, two-finger pinch/pan by touch index, ignores the emulated mouse (no double pan), ignores touches that start on a panel.
* `tools/track_intel/build_lab_apk.sh`, `lab_app_test.sh`, `.github/workflows/nti-lab-apk.yml` (new, LAB only), `scope_check.sh` allowlist for them. Production `game/project.godot`, `export_presets.cfg`, autoloads, game scripts: untouched (the APK stage removes autoloads, sets the hub as main scene, 720x1280 canvas, package/label/version).
* Geometric candidates vs scored zones: labels, legend headings ("SCORED ZONES · judged by the game", "CANDIDATES · dashed · geometry only · NOT scored · NOT validated"), the info text and the LAYERS tab.

## Tests (own results)
* `tools/track_intel/run_tests.sh`: scope PASS; nti_contract_test 399 checks / 0 failures; nti_event_test 519 checks / 0 failed (golden files unchanged).
* `tools/track_intel/lab_app_test.sh` (staged APK project, real display, software GL): 70 checks / 0 failed on the committed tree: hub, BACK debounce, selectors (all 10 tracks, all cars), no clipped text (portrait 5 tabs, landscape, Phase A), 10 layer explanations, SCORED vs CANDIDATES independent layers, synthetic touch: tap, one-finger pan exactly once, pinch ratio 0.667, panel touches, MENU, Phase A lab incl. all 15 tracks.
* Gate B capture harness still renders (shots 01-03 re-rendered, PASS). `tools/check_project.py` PASS.
* Static APK: unzip -t, apksigner verify (v2+v3), apk_identity.py PASS, aapt2 badging (package, label, versionCode).
* NOT RUN: install/launch on a device or emulator, real touch, on-device performance (a first load with SCENERY on is untested on hardware).
* Known limits: first version of the LAB UI is verified only in software rendering; the Builder-saved tracks are empty on a phone (own app storage); the pinch is checked with synthetic events, not fingers; GL texture-leak ERROR lines at capture quit are harmless.

## Dev Log
WORKFLOW_REF: MEDIA_WORKFLOW v2.2 + drive-config at `92e369e318fede5aaf5156c71b98988e1121fed6` (read from main 7a96eea, start and end of task).
CONTENT_PLAN: before = Gate B truncated-label captures (Drive 1DPr6o8H…); attempt = first portrait UI with the map under the panel (fixed, not kept); after = APK-project screenshots below.
CONTENT_STATUS: PARTIAL, real phone screenshots NOT AVAILABLE (no device); renders from the APK project in software GL.
STORY: docs/dev/track_intel/content/issue-159/v002/STORY.md
MANIFEST: docs/dev/track_intel/content/issue-159/v002/manifest.json (10 files, ids, sizes, sha256)
DRIVE: https://drive.google.com/drive/folders/1ooFFglCNo9uYGkEyXp9ePUpREcOML0Bg (01_STORIES/2026-12-11_ISSUE-159_NTI-LAB-APK_b6fab50; direct upload, sizes verified from the connector reply; stored-copy hash not re-downloaded). The APK is not on Drive (7 MB connector limit).
BRAKI: none new.
