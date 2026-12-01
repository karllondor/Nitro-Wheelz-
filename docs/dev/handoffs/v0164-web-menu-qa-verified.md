# Web runtime QA: verified coordinator result

Model: GPT-6 Astra Pro. Verified 2026-12-01, Europe/London.

## Exact candidate and result

- PR: [#84](https://github.com/karllondor/Nitro-Wheelz-/pull/84), draft and unmerged.
- Branch: `fix/v0164-web-menu-qa`.
- Tested head: `a17ad6931d892d80d357eb0edc75978011e730e7`.
- Code base: `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`, unmerged Task 01B / PR #83.
- All five workflow runs below completed successfully on exactly this head. This is one successful hosted Web run of the final candidate, not a repeated-run reliability claim.

| Check | Result | Evidence |
| --- | --- | --- |
| Foundation / asset and project metadata | PASS | [46648735641](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46648735641) |
| Android debug build | PASS; device job skipped | [46648735518](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46648735518) |
| Linux and Windows exports; shipped Linux runtime | PASS | [46648735503](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46648735503) |
| Pinned Godot import, scenes, input and driving regressions | PASS | [46648735643](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46648735643) |
| Web export and shipped Chromium/WebGL2 runtime | PASS | [46648735551](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46648735551) |

Windows interactive runtime and physical Android/hardware-GPU acceptance: NOT RUN. No APK publication, version change, release or merge was performed.

## Finding and change

PR #83's original Web export succeeded, while its runtime validator remained in the pause menu after GARAGE MENU. The helper assumed two injected clicks meant two accepted presses; it did not recover or verify the confirmation state. The application requires two accepted presses within 2500 ms. The exact dropped-event/expiry sequence in those historical runs remains unproven.

Diagnostic candidates `95ae634` and `984e91e` remained red. The first diagnostic trace measured screenshot/OCR/input cycles of 6.3–6.9 seconds, longer than the application's confirmation window. Observing the prompt between every press repeatedly rearmed the action instead of completing it.

The accepted QA candidate sends an unarmed action's two real pointer presses without screenshot/OCR between them, reacquires visible captions for bounded retries and requires a distinct destination after the pause overlay closes. Restart uses CAMERA, which is hidden during pause; LAP remains visible behind the overlay and cannot prove a restart. Negative controls reject ambiguous arrival labels, missed pause-header OCR and navigation that never happens.

Only `tools/qa_platform_runtime.py`, `tools/qa_web_browser.py`, `tools/test_qa_runtime_ocr.py`, `.github/workflows/web-preview.yml` and the initial handoff changed. Production game, input semantics, renderer, profiles, art, receiver fixes and version stamps are unchanged.

## Runtime evidence checked

Both Linux and Web passed RESTART -> CAMERA and GARAGE MENU -> NITRO WHEELZ PARK. The final Web trace recorded one two-press attempt for each action. The two corresponding Web screenshots were visually inspected: the restarted race has visible CAMERA/PAUSE controls and no pause overlay; the second image is the main menu. Linux main-menu arrival was also visually inspected.

The full runtime scenarios passed keyboard throttle, camera cycles, Park time-of-day presets, headlight switching and brake-light checks. Web additionally passed the 800x600 camera cycle and pause/resume checks, with no detected fatal console errors. Chromium version: `158.0.8127.36`.

The 20 focused OCR/layout/confirmation tests passed locally and in both hosted runtime jobs. Eight foundation unit tests and project/asset/whitespace checks also passed locally. Read-only review found no material false-pass or production-impact defect in the final patch; actual hosted Web execution remains the browser-specific evidence.

The Web driver call took 2.709 s for restart and 2.894 s for the menu action, including hover/driver overhead. These values do not measure the interval between the game's two accepted presses. The observed destination proves completion. Linux's paired driver calls each took 0.642 s.

Full machine-readable summaries are preserved in [v0164-web-menu-qa-verified.json](v0164-web-menu-qa-verified.json).

| Runtime artifact | SHA-256 of downloaded ZIP |
| --- | --- |
| Web: artifact 15488569990, 31 PNG captures | `8e06b5675fb56ac63d5453ce8fc99befaf99c32a5c4ab71cae3d8e926f727a79` |
| Linux: artifact 15488978567 | `14f8e9b671a8a04acb0fba2bff4116372bab86d021e3a14a70af5df855f075df` |

Both hashes match GitHub's artifact digests. The linked workflow runs expose their runtime artifacts, with current expiry 2026-12-31. The JSON summaries remain versioned here.

## Interpretation and parallel work

Web was tested through Chromium with SwiftShader and the existing Compatibility renderer. AUTO downshifted to LOW in the software environment. Its requestAnimationFrame median was 350.0 ms (64 samples); this is browser frame cadence in CI, not hardware GPU time or an Android/desktop performance benchmark. Linux's mixed runtime timing sample is also not a controlled 01E benchmark.

This resolves the observed hosted Web QA blocker for the exact candidate. It does not approve 01C/01D visual quality or physical-device performance.

Astra 01C and Claude 01D continue from the agreed common code base `c7e1ebc` on their separate branches. They must not change their base, merge PR #84, or duplicate edits to QA scripts. Their branches still contain the older harness until the coordinator integrates the reviewed changes. A recurrence of that known baseline Web failure belongs to the coordinator. Integrate the QA fix and both rendering tasks into one candidate before final cross-platform acceptance.
