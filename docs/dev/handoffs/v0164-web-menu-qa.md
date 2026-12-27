# Web pause confirmation: coordinator follow-up to Task 01B

Model: GPT-6 Astra Pro. Branch: `fix/v0164-web-menu-qa`.
Base: `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`, draft PR #83.
This is a stacked QA change; it does not merge or release the receiver fix.

## Observed failure and limits of diagnosis

Both attempts of [Web run 46623222103](https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46623222103) exported the game successfully. The runtime validator failed at the main-menu assertion after `confirm("GARAGE MENU")`. The failure image still shows the pause menu. The captured console includes AUTO falling back to LOW after a software-render median of 3536 ms. That value is a CI software-render observation, not a hardware benchmark.

The old helper injected exactly two clicks at the original OCR coordinate, with fixed delays and no observation of the confirmation state. The application requires two accepted button presses within 2500 ms and restores its caption on expiry. Successful Playwright input injection does not prove the game accepted a press. The displayed original caption cannot distinguish a dropped first click, a dropped second click or expiry.

The concrete automation defect is the lack of recovery and state verification. Which input/timing event triggered the two historical CI failures remains unproven. The game callback directly changes to the boot scene; this patch makes no application or rendering change.

The exact CI Web artifact was recovered from the previous review workspace and all files verified against its SHA256SUMS.txt. Local browser replay was NOT RUN: the system Chromium launcher lacks its executable and the Playwright browser download returned HTTP 403. A portable official Chrome package was available, but browser startup was blocked by the environment's socket permission. Hosted Chromium CI is the runtime verification path; no local browser result is claimed.

The first diagnostic candidate (95ae634) failed on RESTART in hosted run 46646441496. Its trace observed the confirmation caption but delivered successive presses 6.3-6.9 seconds apart. Screenshot/OCR/input cycles exceeded the 2.5-second window, repeatedly rearming instead of confirming. This proves that merely observing/retrying the prompt is insufficient in this environment. It does not prove the exact lost-event sequence of the original PR #83 runs.

## Change

- Observe the action's initial caption or its exact confirmation caption in a narrow OCR crop. Dispatch an unarmed action's two real pointer presses without screenshot/OCR between them; Web uses a single Playwright double-click call after one hover settle.
- Reacquire the current label's position before clicking. Retry only while that action and the pause menu remain visible.
- Recover from missing presses and expired confirmation within a finite deadline.
- Require a dispatched confirmation attempt, a distinct destination label, and absence of both the pause heading and action captions. Reject an arrival label already visible in the initial pause frame. Restart uses CAMERA, which the game hides while paused; LAP behind the pause overlay is not accepted as its destination.
- Save an armed frame, an arrived frame and a confirmation event trace; preserve failure evidence and assertions.
- Run the existing OCR/layout suite, including the new confirmation negative controls, in the Web CI job as well as desktop.

Production game, receiver/shadow code, render profiles, input rules and version stamps are untouched.

## Validation

Focused Python suite: PASS, 20 tests on the paired-input candidate. Coverage includes dropped first/second presses, expired confirmation, a moved confirmation caption, broken navigation, missed pause-heading OCR, ambiguous HUD arrival and slow input/observation behavior. Existing exact OCR and layout negative controls remain enabled. Foundation unit tests: PASS, 8 tests. Project metadata/asset hashes and diff whitespace checks: PASS locally.

The helper cannot guarantee recovery when input delivery itself exceeds the application's 2.5-second confirmation window. It must time out with evidence in that case. Slow screenshot/OCR work is kept outside the pair; a separate negative control exercises persistent slow input. Hosted runtime traces, not the unit fixture alone, determine whether recovery works on the actual CI renderer.

Hosted Web runtime and desktop runtime: pending at draft creation. A successful export alone is not acceptance. No phone/hardware-GPU validation is claimed.

## Coordination

Astra's 01C and Claude's 01D start from the same 01B code SHA on independent branches. This work owns only QA harness/workflow paths and its own evidence. Merge/QA release decisions remain separate; no APK publication or version bump is part of this task.
