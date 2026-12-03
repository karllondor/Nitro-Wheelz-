# Nitro Wheelz v0.1.65 · Task 04 unified QA integration

Codex Cloud, GPT-6 family. Exact model variant and reasoning effort were unavailable to the session. Godot 4.7.2 stable `ed1daf0bf`. [Owner authorization](https://github.com/karllondor/Nitro-Wheelz-/issues/91#issuecomment-7362681920)

## Source history

| Source | Exact SHA |
| --- | --- |
| `qa-channel`, v0.1.64 | `49a888eaec43a7689fd55853491ec5d61917da88` |
| [#95 Main UI/UX](https://github.com/karllondor/Nitro-Wheelz-/pull/95) | `650760cd585efb0309b6bcb65b61f2440a2524ef` |
| [#98 Creative Tools](https://github.com/karllondor/Nitro-Wheelz-/pull/98) | `3f446965909204994ae92ac16f196f7513c43522` |
| [#99 Gameplay HUD](https://github.com/karllondor/Nitro-Wheelz-/pull/99) | `4912045b3e562d77a867561d509e320bba1e38cb` |
| [#100 Hardware / LAB](https://github.com/karllondor/Nitro-Wheelz-/pull/100) | `e04f511ef9c53167fc27687d5d2331a55c8b04d8` |
| [#101 Shadows / lighting](https://github.com/karllondor/Nitro-Wheelz-/pull/101) | `98eeb68d83ea0561ea09cf373559671ad9434aa0` |

The working branch is `integration/v0165-unified-qa`. #98 and #99 have #95 as their merge base. #101 descends from #100. Both histories are included through their exact heads.

- `b665c93` resolves UI conflicts. #98 had previously copied #99 HUD sources from `db042fc`. Resolving shared HUD and test files against that content base retains the latest #99 instruments, controls and art, plus #98's independent button styles and pause OCR. The reviewed Home/Settings terminal shortcut stays in #98's shared header with return-to-origin behavior. Menu tests assert visibility, icon, accessibility and navigation. Both OCR fixtures remain active. The Linux runtime waits for the rendered camera frame to match its reference within the existing observation limit.
- `b5fca45` brings in #101 with #100 already in its ancestry. Rendering files merge cleanly. The four conflicted release, Developer and QA documents combine source findings and retain the application-session LAB description.
- Settings and Developer now refresh the actual selected option and show an error after a failed save. The focused regression blocks the config staging write, exercises both controls and retries after the blocker is removed. The runner includes both UI test sets and the RYU-32 arch check.
- The two inherited strict touch restart failures are addressed at the reset boundary. Pause can clear its own just-registered contact, and every run reset clears held touch axes. Touch targets and driving bindings retain Task 03 geometry. Native Android portrait launches the existing digital speed/RPM strip. The desktop capture flag remains available for simulated portrait QA.
- Android device QA follows the active Developer scroll container and verifies installation versions plus the saved track, records/stars, player profile, cosmetics, preferences and Park progress. The signed APK workflow reports the byte hash separately from the ZIP artifact digest.

## Android upgrade reference

A GitHub Actions audit downloaded the original artifact and independently calculated the enclosed APK's SHA-256, checked the archived sidecar and ran `apksigner` v2/v3 verification. The audit workflow was removed from the candidate tree.

| Fact | Verified v0.1.64 value |
| --- | --- |
| Source | `qa-channel` at `49a888eaec43a7689fd55853491ec5d61917da88` |
| Manifest | `com.karllondor.nitrowheelz.review.pr45`, versionName `0.1.64`, versionCode `64` |
| APK SHA-256 | `26e69b510c46d5d834b4a3080f2ca93b7f90166043190ef31c74a21fcd8ddb2c` |
| Certificate subject | `CN=Nitro Wheelz Debug, OU=Development, O=Karll Studio, C=GB` |
| Certificate SHA-256 | `CD:1A:E2:A4:A2:54:19:1A:E4:23:BF:23:A6:BC:C6:0F:A8:2D:36:9D:13:96:51:4B:B1:75:4E:0C:66:9B:7B:E2` |

[Original QA run](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46722461011) · [v0.1.64 artifact](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46722461011/artifacts/15527956191) · [Independent APK verification](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47001985551/job/143896812922)

## Local viewport and input verification

The eight requested desktop and simulated portrait viewport sizes produced 48 native-resolution captures. All 55 driving pointer transitions and the hit geometry matched Task 03. Pinned Godot passed the focused LAB, lighting and touch lifecycle checks and rejected the deliberate HUD clipping and scoring-colour controls. The archived framebuffer run verified 216 hardware-art pixels on two backgrounds with the controls released and held. [Native software-rendered evidence](evidence/task04-unified/README.md)

## Exact-head CI and QA delivery

[Unified PR #103](https://github.com/karllondor/Nitro-Wheelz-/pull/103) passed at head `78ca839f23f91272b97a8bb5ce22e7f8ab2bd025`. GitHub tested merge tree `101ada2f85ea177de08cdf4e2abf5d5d9bdee1c0`. The approved base remained at `49a888eaec43a7689fd55853491ec5d61917da88` up to the merge. The actual QA merge `ce52eaf731a85e5511ee482bdd9322af03cee2d7` has those two parents and that same tree.

| Exact-head gate | Result |
| --- | --- |
| Foundation, protected asset validation and Python negative controls | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47004428349) |
| Godot 4.7.2 import and full regression, 94 test entries and three two-process ENet suites | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47004428540) |
| Android QA APK build and pinned certificate identity in PR | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47004428352) |
| Native Linux and Windows exports, including exported Linux X11 runtime QA | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47004428734) |
| Web | [SKIPPED](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47004428436) per the owner decision |
| Normal QA push, signed APK export and identity | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47006480458/job/143912872413) |
| Original Android API 35/36 debug UI and upgrade jobs | [FAIL](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47006480458) after successful installs. The app fixture accessed a freed Boot instance and printed a premature PASS at the screenshot handshake. [Fixture diagnostics](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008157594/job/143918733833) |
| Android 15 / API 35 in-place install and data preservation through a normal launch | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008809749/job/143920994382) |
| Android 16 / API 36 in-place install and data preservation through a normal launch | [PASS](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008809749/job/143920994426) |
| Android real-input Developer scrolling | **PASS** on both APIs. The credited swipe revealed Tree Designer without changing a saved option. |
| First Home system BACK exit prompt | **FAIL** on both APIs in the real-input probe. The captured screen stayed on Home, with the expected prompt absent. [Saved frame review](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47009764968) |

The full 94-entry Godot suite and all two-process ENet suites also passed locally on the exact PR head. Local Python ran eight project, 14 release-channel and 28 OCR tests. The two deliberate HUD failure injections and the missing APK / corrupt-payload Android guards were rejected.

The signed release workflow exported a single APK. The independent emulator replay downloaded and checked those same bytes, installed over the verified v0.1.64 APK, launched Home normally, and compared six files before upgrade, immediately after installation and after launch. The saved track, personal bests and stars, player profile, cosmetics, settings and Park progress remained byte-identical on both Android APIs. The Android workflow still reports the original fixture failure. The replay jobs report their later Home BACK check separately in their logs.

| Signed v0.1.65 APK | Verified value |
| --- | --- |
| File | `Nitro-Wheelz-QA_v0.1.65_code65_ce52eaf7.apk` |
| Manifest | `com.karllondor.nitrowheelz.review.pr45`, versionName `0.1.65`, versionCode `65` |
| APK SHA-256 | `3d3ae4c97782ae0a5e0042f7243e95dc31aae65a2969614a978b5f5ea8390ca4` |
| Certificate subject | `CN=Nitro Wheelz Debug, OU=Development, O=Karll Studio, C=GB` |
| Certificate SHA-256 | `CD:1A:E2:A4:A2:54:19:1A:E4:23:BF:23:A6:BC:C6:0F:A8:2D:36:9D:13:96:51:4B:B1:75:4E:0C:66:9B:7B:E2` |

[Download the signed QA APK archive](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47006480458/artifacts/15673270675) · [Android 15 upgrade and UI evidence](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008809749/artifacts/15673896408) · [Android 16 upgrade and UI evidence](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008809749/artifacts/15671569910)

The strict pause/restart regression reproduced two inherited contact bugs before the integration fix. The final test passed unchanged. An earlier Linux export check sampled a stale camera frame, and an earlier Godot suite let saved terrain drafts contaminate the Creative Tools fixtures. The final runtime check requires the same rendered framing and the final Godot runner starts Creative Tools with a fresh profile. Livery persistence uses a second process with the same test profile.

## Known limitations

- **NOT RUN** on physical Android, a hardware GPU, a physical Xbox controller, Windows runtime or a two-device LAN. Software GL used the existing LOW profile for the rendered portrait LAN retry. The desktop cold software capture missed the countdown. Its warmed fixture observed countdown, GO and restart before a nonzero process exit. The required two-process ENet race, Park, ghost and damage checks passed with both host roles.
- **FAIL** on both Android emulators for the expected exit prompt following a single system BACK at Home. Include the Home BACK sequence in owner QA. The signed v0.1.65 APK includes the original debug fixture, which aborts on a stale Boot reference. The independent verification evidence exercises the shipped payload through normal launch and OS input.
- **NOT RUN** at the two original reported off-track shadow locations. The owner clip or coordinates are needed. Task C identified legitimate terrain shadow projections at its comparison sites.
- **FAIL** against 33.3 ms in Task B/C's llvmpipe benchmarks. Hardware qualification remains pending. The unchanged diagnostic keeps an existing lever contact after synthetic focus notification alone. A backend cancel clears it.
- The live lighting regression verifies Dawn 25°, Golden Hour 30°, Day 45° and the existing Night direction. The UI, resolver and shadow code retain the source palettes, intensity and safety limits.

## Physical owner QA checklist

1. Install the signed QA APK over v0.1.64. Confirm custom tracks, personal bests, stars, player card, car cosmetics, settings and Park progress.
2. In portrait, use the Home Developer shortcut and Back. At Home, press system BACK once and check that the app stays open and shows the exit prompt. Try Garage/Livery, My Tracks and both editor workspaces. Confirm the speed/RPM strip and multitouch while holding GAS, steering and applying handbrake. Check Brake, Pause, Resume and Restart.
3. Enable Touch Diagnostics and exercise LAB at 4096 first. Switch cars, tracks and cameras, and enter Park. Relaunch the app and confirm AUTO. Record device, OS, reported physical RAM, submitted and observed graphics values and fallback reason before testing higher LAB settings.
4. Drive Fuji and Touge across all three cameras and four lighting presets. Check cedar-shadow continuity, RYU-32 roof and wheel arches, the original two off-track locations, lights and tyre marks. Retest LAN on two physical devices.
