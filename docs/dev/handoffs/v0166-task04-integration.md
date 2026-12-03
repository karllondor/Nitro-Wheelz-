# Nitro Wheelz v0.1.66 · Task 04 unified QA candidate

Codex Cloud, GPT-6 family. The exact serving variant and reasoning effort were unavailable. Pinned Godot 4.7.2 stable `ed1daf0bf`. Integration [PR #108](https://github.com/karllondor/Nitro-Wheelz-/pull/108) targets `qa-channel`; candidate branch is `integration/v0166-unified-qa`. [Task brief](https://github.com/karllondor/Nitro-Wheelz-/blob/249eca36794e77af8a591800c3b6528a5280ba67/docs/design/v0166-visual-polish/tasks/04-integration-qa.md) · [Task 04 claim](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7387713501)

## Integrated source

| Source | Exact commit | Evidence |
| --- | --- | --- |
| QA v0.1.65 | `ce52eaf731a85e5511ee482bdd9322af03cee2d7` | [Merged PR #103](https://github.com/karllondor/Nitro-Wheelz-/pull/103) |
| Read-only visual reference | `249eca36794e77af8a591800c3b6528a5280ba67` | [Design pack](https://github.com/karllondor/Nitro-Wheelz-/tree/249eca36794e77af8a591800c3b6528a5280ba67/docs/design/v0166-visual-polish) |
| Task 01 shared controls | `047dead82049be010bf8eea6c65cccc12dccdc68` | [Handoff](v0166-task01-design-system.md) · [Checks](https://github.com/karllondor/Nitro-Wheelz-/pull/105/checks) |
| Task 02A menus and editors | `9ac49af4dd89cdfe41593a1272fe1ecdcebe9732` | [Handoff](v0166-task02a-menus-editors.md) · [Checks](https://github.com/karllondor/Nitro-Wheelz-/pull/107/checks) |
| Task 02B shadows and HUD | `1ca6e6723ea5f286e763ef1648c7a36e5880eb17` | [Handoff](v0166-task02b-rendering-hud.md) · [Checks](https://github.com/karllondor/Nitro-Wheelz-/pull/106/checks) |
| Combined source tree before stamping | `1883800e8552b91b823255c700ecefa2782f75ea` | Task 02A is the first parent and Task 02B is the second. |

Both Task 02 branches share the accepted Task 01 head as their merge base. Both file claims were released. Their post-Task 01 path sets were disjoint and Git merged them without conflicts. Foundation, Android export and signer identity, desktop exports and Linux runtime, and Godot passed on each source head. Task 01's first Godot attempt failed with a texture RID leak at shutdown; its same-head retry passed. Source evidence includes the control inventory, native viewport comparisons, cached and fallback thumbnails, bridge controls and all three camera angles. [Acceptance and dispatch](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7386042738) · [Task 02A release](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7387103881) · [Task 02B release](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7387390664)

## Signed upgrade baseline

The last delivered QA APK was built from the verified QA base. The release job printed the enclosed APK digest. The two independent replay jobs downloaded the same artifact, checked the enclosed APK bytes with `sha256sum -c`, read its package and version, and verified its signing certificate. Cloud access to the artifact's download redirect was denied. [Signed artifact](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47006480458/artifacts/15673270675) · [Release job](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47006480458/job/143912872413) · [Replay](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/47008809749)

| Field | Verified v0.1.65 value |
| --- | --- |
| Source SHA | `ce52eaf731a85e5511ee482bdd9322af03cee2d7` |
| Package | `com.karllondor.nitrowheelz.review.pr45` |
| Version | `0.1.65` / `65` |
| APK SHA-256 | `3d3ae4c97782ae0a5e0042f7243e95dc31aae65a2969614a978b5f5ea8390ca4` |
| Signing certificate SHA-256 | `cd1ae2a4a254191ae423bf23a6bcc60fa82d369d1396514bb1754e0c669b7be2` |

The v0.1.66 / 66 stamp updates all version sources and advances the QA upgrade baseline. The Android channel IDs and certificate pin retain their existing values.

## Home system BACK

The original Android smoke log showed `BACK -> ui_cancel (boot/main)` just before the test lost its Boot instance. The same failure reproduced through the AndroidBack autoload on the stamped integrated tree. Home embeds a Garage preview. Its inherited cancel handler requested a new Boot scene before the parent could show the exit prompt. The fix excludes the preview from that handler. The standalone Garage retains its existing BACK path. The negative control and corrected Godot regression use the same input dispatcher.

The Android fixture writes PASS only after every assertion has completed on the live scene. PR #108 runs the existing API 35/36 smoke checks against a signed runner-local build before any QA release. It downloads the previously delivered APK and uploads evidence only. [Before and after regression logs and integrated captures](v0166-task04/README.md)

## Regression status

| Check | Result |
| --- | --- |
| Foundation and protected artwork | Local checks pass against both `origin/main` and `origin/qa-channel`. |
| Compute, UI, physics and LAN regression | The full pinned suite is attached to the exact [integration PR checks](https://github.com/karllondor/Nitro-Wheelz-/pull/108/checks). The focused Home BACK regression passed with the fix and failed without it. |
| Integrated Android identity, Foundation, Godot, desktop exports and Linux runtime | See checks on the integration draft for the exact head. |
| Native Linux and Windows exports | Both exported locally. Runtime and downloadable binaries are attached to [PR #108 checks](https://github.com/karllondor/Nitro-Wheelz-/pull/108/checks). |
| Software captures | Home, Freestyle, Track Select cache and fallback, editors, portrait HUD and Touge bridge checked on llvmpipe. [Images](v0166-task04/README.md) |
| Web | Skipped under the existing PR workflow. |
| v0.1.65 Android emulator replay | Both API 35 and 36 passed in-place installation, six byte-for-byte save comparisons through launch, and real-input Developer scrolling. The original debug fixture failed on a freed Boot instance. The independent normal-launch replay failed to see the first Home BACK prompt on both APIs. Owner handset BACK passed. |
| v0.1.66 signed upgrade and real system BACK/scroll | The [integration Android job](https://github.com/karllondor/Nitro-Wheelz-/pull/108/checks) records the per-API preflight results. The release check uses the signed APK from the QA merge. |
| Physical Android and hardware GPU, physical controller, Windows runtime, two-device LAN | NOT RUN. |

## Owner acceptance checklist

1. Install the signed v0.1.66 QA APK over v0.1.65. Verify tracks, records/stars, player profile, cosmetics, settings and Park progress.
2. Navigate Home, Garage, Freestyle and Track Select. Scroll a long list from over a card. Compare an existing cached preview with its outline fallback. Press system BACK from Developer, then once from Home and check the exit prompt.
3. Open, edit, save, Save As, rename, undo and redo in the editors. Check discard confirmation and drive the saved route. Verify Settings save-failure recovery and Developer LAB reset after relaunch.
4. Drive all three cameras and compare bridge deck, shoulders and lower terrain in Day, Dawn and Golden Hour. Check portrait speed/RPM, gas/steering/handbrake, scoring and Park. Verify LAN with two physical peers.
