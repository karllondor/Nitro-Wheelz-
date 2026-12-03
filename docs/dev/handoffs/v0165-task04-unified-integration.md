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

## Release gates

The unified PR requires Foundation and protected assets, pinned import and full Godot regression, Android QA APK identity, Linux and Windows exports, and the exported Linux runtime. The signed release and Android 15/16 emulator upgrades run from the verified QA merge. Web is disabled for this release.

The physical results remain **NOT RUN**. The source Tasks B/C software renderer missed the 33.3 ms budget. The two originally reported off-track shadow locations require the owner's clip or coordinates. The tracked changes keep valid terrain shadows, the current lighting palettes and Night, with Dawn 25°, Golden Hour 30° and Day 45°.

## Physical owner QA checklist

1. Install the signed QA APK over v0.1.64. Confirm custom tracks, personal bests, stars, player card, car cosmetics, settings and Park progress.
2. In portrait, use the Home Developer shortcut and Back. Try Garage/Livery, My Tracks and both editor workspaces. Confirm the speed/RPM strip and multitouch while holding GAS, steering and applying handbrake. Check Brake, Pause, Resume and Restart.
3. Enable Touch Diagnostics and exercise LAB at 4096 first. Switch cars, tracks and cameras, and enter Park. Relaunch the app and confirm AUTO. Record device, OS, reported physical RAM, submitted and observed graphics values and fallback reason before testing higher LAB settings.
4. Drive Fuji and Touge across all three cameras and four lighting presets. Check cedar-shadow continuity, RYU-32 roof and wheel arches, the original two off-track locations, lights and tyre marks. Retest LAN on two physical devices.
