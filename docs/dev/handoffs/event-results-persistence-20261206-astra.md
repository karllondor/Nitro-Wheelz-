# Event result persistence — owner report, 2026-12-06

MODEL: GPT-6 Astra Pro. Godot 4.7.2.stable.official.ed1daf0bf.
BRANCH: agent/event-result-persistence-20261206.
BASE: qa-channel@7bf780e943a8c1af704bfe3e6259c77bb97f18d6 (QA v0.1.68).
ISSUE / OWNERSHIP: [#128](https://github.com/karllondor/Nitro-Wheelz-/issues/128), root owns result/race integration; delegated consumers and tests have disjoint file ownership.

## Scope and acceptance

Save completed solo runs for standard, Practice, Club and Pro tracks, including open routes, closed circuits and generated/editor layouts. Retain score, time, laps, driver/car, real layout identity and event context. Records must be visible after a fresh process even if the original temporary layout no longer exists. Preserve existing standard history, star rules, multiplayer/diagnostic exclusions and replay behavior. A failed write must remain visibly unsaved and preserve old history. Audio, handling and approved art are outside scope.

## CONTENT_PLAN — recorded before runtime edits

- Player goal: finishing an event should retain the result and expose it in local records.
- Before: owner's original portrait screenshot, TERIJAKI / PRO EVENT / 49,367 points / three laps / THIS RUN IS NOT SAVED. Filename refers to review.pr45; depicted commit and exact app version are UNKNOWN, not inferred from upload date.
- Source inspected: QA v0.1.68, commit above; confirms events deliberately bypass save_run, while profile history hides IDs absent from the current track catalog.
- Attempts/evidence: preserve actual targeted Godot write/read regression logs, including a second process using the same isolated data directory. Preserve actual failures without rewriting chronology.
- After: capture the real desktop event board and records/history if rendering is available, labelled as a runtime fixture rather than a phone playtest. Owner handset acceptance remains NOT RUN.
- Full images go to the configured private Drive without recompression. Unique public-safe STORY/manifest package goes to content-lab; no audio/reference masters are modified.

WORKFLOW_REF: main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835, docs/content-lab/MEDIA_WORKFLOW.md v2.1 and drive-config.json (read at task start).
CONTENT_STATUS: CAPTURE_PENDING for after visuals; both owner before images and actual test logs delivered and verified.
STORY / MANIFEST: [published story](https://github.com/karllondor/Nitro-Wheelz-/blob/9100f7408f03c6ea53840ff5a7420ed0294d0095/docs/content-events/2026-12-06/issue-128/source-unknown/v001/STORY.md) and [manifest](https://github.com/karllondor/Nitro-Wheelz-/blob/9100f7408f03c6ea53840ff5a7420ed0294d0095/docs/content-events/2026-12-06/issue-128/source-unknown/v001/manifest.json), two unique files only on content-lab.
DRIVE: [owner's original screenshot](https://drive.google.com/file/d/1YZKLPvALegnbVxrXuRfhOS5qTYlz1zqL/view), file ID 1YZKLPvALegnbVxrXuRfhOS5qTYlz1zqL, parent 04_KARLL_TESTS / 1yEbtdhX9siVdLzMh4Eqo9z-Y331gxxJc. Original 60,874 bytes, 691×1536, local and Drive SHA-256 1fbf02ef6f5d35437dc7a5c5f62b12d7ed96e5fb1ef663b84c0b515266472a66; no recompression. Uploaded 2026-12-06T22:19:53.340Z, not a capture timestamp.
BRAKI: physical-phone after-test; exact original screenshot build identity; rendered after image. Local Xorg capture setup could not establish a listening socket, so no screenshot is claimed from that attempt.

The owner's second report during validation confirms Practice on their self-built MY TOUGE CIRCUIT: 20,681 points / 3 laps / 3:04.47, sectors off and the same unsaved footer. [Original Practice screenshot](https://drive.google.com/file/d/1nhMkJ9MZM44YNTra61jXt--JGrza1Rkr/view), unchanged 55,394 bytes / 691×1536, SHA-256 c64b06ee93f5d499bdbaf11ec8e3a51f17ece1a4483a032ba66c54eeca449b2d. This is before evidence, not a new-candidate phone failure. The verified [12-log evidence bundle](https://drive.google.com/file/d/1vVabGWpWFlukFQfJIMITEOyKZbmBn3cM/view) preserves actual local attempts, PASS results, guard negative controls and the failed display setup.

## Implementation and verification

Events now pass their real layout ID into the common history writer. Each run retains the name, scoring mode, score/time/stars, laps, driver/car, route/lap format and serializable result statistics. Only standard races award the existing stars. Mode-less old records remain standard, byte-equivalent as JSON values; imported same-ID modes cannot mix leaderboards. The result view retains its sector presentation and reports actual successful or failed saving.

History writes stage a complete file, flush and verify its bytes, then rename it over the prior history. Invalid existing JSON is preserved and reported unsaved rather than replaced. Progress starts from stored runs, enriching them with the current catalog, and retains unavailable layouts with a working RECORDS action and no fake DRIVE action. Catalog lookup and best-score cards carry the mode. Record storage remains local to this device, with the existing rolling 250-run limit.

### Verified local evidence (Linux, pinned Godot)

- PASS: pinned import; Python foundation/provenance suite (9 tests); project/version/protected-asset check against QA68; release-channel suite (14 tests) and identity audit.
- PASS: results_screen_test, player_profile_test, editor_results_test, track_records_test, driver_profile_test, main_menu_test, track_management_test, qa_hotfix_test, terrain_integration_matrix_test and replay/integration_test.
- PASS: event_results_persistence_test write phase: eight programmatically completed real race scenes (standard/Practice/Club/Pro × open/closed), a completed Pro retry, final chain banking, exact time/score/laps and metadata, distinct mode records, failed physical replacement and corrupt-history preservation, diagnostic/LAN exclusions.
- PASS: separate cold Godot process restores ten records (one old-format standard record + eight finishes + retry), opens scratch Pro records from the player card, switches to the legacy standard record and offers DRIVE only for the matching current Pro file. These reads/navigation do not alter the saved history.
- Actual earlier test attempts: first new regression comparison failed because typed in-memory arrays and JSON-decoded values were compared directly; the oracle now compares ordered numeric lap/event fields. Existing qa_hotfix_test exposed its old explicit event-no-save contract; that test and terrain_integration_matrix_test now assert exactly one saved event, exact score/time/mode, zero event stars, preservation of earlier records and mode isolation. Their first revised nested-array comparisons were likewise corrected to scalar numeric checks; both suites then passed. The original failure logs are retained.
- NOT RUN: physical handset restart/upgrade/visual acceptance; hardware GPU, Windows runtime, controller. Full combined CI and signed Android preflight pending at this handoff revision.

### Upgrade baseline and known unrelated gate

Candidate version 0.1.69 / code69 keeps the permanent QA package and signer. The previous APK is QA68 from run 47685121084 / artifact 16003065645 / source 7bf780e943a8c1af704bfe3e6259c77bb97f18d6. Its actual APK SHA-256 is 18ac5d18c7ec13fbce3ffd3e6ed7c497481e02ec39b5c9bdd1cda262a69dc86b (not the ZIP hash).

QA68 Android export and API35 upgrade passed. Its post-merge API36 gesture job 146195381574 failed the Developer-page swipe (no scroll; option activated). Preserve this pre-existing result. The candidate retains both API35/buttons and API36/gesture gates, with an exact same-repository branch allowlist for PR preflight; no gate was disabled. Later audio integration must take the next available version after this fix, and retain this persistence work.

### First combined CI and layout correction

First remote candidate fa75cee7ed5f8522202d52092fe3da41f8f7eaea (tested tree 1bd091aed6465f309ba2926ea9c5e6a6a3f75710): foundation run 47710244954 PASS; desktop run 47710244934 PASS (Linux/Windows export plus shipped Linux runtime); Android run 47710244933 PASS, including both API35 and API36 QA68→69 upgrades, persistent signer, swipe/BACK and six byte-identical saved files. The earlier QA68 API36 swipe failure did not recur on this candidate. Windows runtime remains NOT RUN; Web preview is intentionally skipped for PRs under the existing workflow policy.

Godot full-suite run 47710245037 stopped at ui_desktop_layout_test: at 800×600, the newly visible unavailable-track card gains a third line and stretched its adjacent RECORDS action to 121 UI units, above the unchanged 115.2-unit limit. This is a real layout regression, not a failure of result persistence. The narrow correction centers that action vertically while preserving its minimum touch size. The exact failure was reproduced with the existing qa_local_only history fixture; the unchanged layout suite then passed across six sizes × PC/Web, eight pages, pause and garage. No test threshold or status text was removed. The corrected head requires its own combined CI before promotion; PR #129 tracks the current exact-head status.

### Device acceptance

Install the actual resulting QA update over the existing app, finish an event, return to Player Card → RECORDS, then fully close and reopen the app and verify the same score/time/mode. Repeat for an open route and a generated layout after generating a different route. The old 49,367-point screenshot is evidence of the bug; no recovery or fabricated insertion of that previously unsaved run is claimed.

### Second combined CI and Android setup correction

Remote head 42ec4cb161d1bc07722a9dd4bb96e68608bb4d54 / tree e10fce8054dba0c18e8bb0b8d69b8d2779ec6b1f passed the full Godot suite (47711670717), foundation (47711670702), desktop exports and shipped Linux runtime (47711670666). Android run 47711670655 passed API35, but failed API36's first Developer/main BACK assertions. Its original evidence is retained as artifact 16014410058, ZIP SHA-256 75a46a5be734093c4590f5ea49e9ea82eca6fe370bfbb8885bacb6e3f4c6259c. These are this candidate's results, separate from the earlier QA68 swipe failure.

Two independent screenshot inspections found Android SystemUI's “Viewing full screen” / “Got it” education overlay covering the Developer page. The list underneath had scrolled. Early BACK receipts were absent from the app log; later dialog BACK events arrived and were handled. The existing immersive_mode_confirmations setting had not suppressed this overlay.

CONTENT_PLAN extension, agreed before implementing this setup correction: retain the genuine failed API36 screenshots/logs, then preserve before/after SystemUI XML, window dumps and original screenshots from the next emulator run. This changes test setup only and creates no new game visual. The canonical workflow/config were reread on resume at the same main@3582a3e3307eaa48db19a7dd3d1ab9b8fb166835. The existing [v002 story](https://github.com/karllondor/Nitro-Wheelz-/blob/a33cbf6a29dac1a745e33f0d37072efef9ba95c1/docs/content-events/2026-12-06/issue-128/source-unknown/v002/STORY.md) and [manifest](https://github.com/karllondor/Nitro-Wheelz-/blob/a33cbf6a29dac1a745e33f0d37072efef9ba95c1/docs/content-events/2026-12-06/issue-128/source-unknown/v002/manifest.json) preserve the earlier layout attempt and correction; after-result visuals and physical-phone acceptance remain pending.

The UX harness now inspects the actual UI hierarchy before each measured input stage. It dismisses only a uniquely identified SystemUI-owned education dialog using the returned, validated “Got it” bounds, records original before/after evidence and verifies that the overlay is absent. Ambiguous, malformed, disabled or persistent dialogs fail setup. App-owned lookalikes send no setup input. There is at most one dismissal tap; no extra BACK is injected. Existing app routing/debounce, measured swipe/BACK commands, time thresholds and assertions are unchanged.

PASS locally: 11 focused detector/guard tests, including wrong ownership/window, ambiguous controls, invalid bounds/XML and a persistent overlay that receives exactly one tap; Python compilation; shell syntax; diff whitespace. No local Android emulator is available. The next exact remote head still requires its own full CI and both signed Android variants before promotion.
