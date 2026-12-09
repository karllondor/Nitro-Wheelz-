# Agent contract (Codex, Claude and other AI developers)

Before work, inspect README.md, PROJECT_BRIEF.md, docs/TECH_SPEC.md, docs/ART_LOCK.md, docs/DECISIONS.md, HANDOFF.md and current git status. State the exact model when known; otherwise say unknown. Run from repository root, never from an unrelated home directory.

## Non-negotiable
- Never modify an approved reference in-place. New approved versions have a new stable ID, new path and explicit human approval.
- Never remove a manifest entry, bypass the protected-art gate or hide a failed test.
- Never delete, force-push, reset --hard, change main, push, merge or publish without owner authorization.
- Work in isolated agent/* branches/worktrees where possible; avoid two agents editing the same scene.
- Preserve game genre, pinned engine, renderer, project identity, approved visual style and target platforms.
- No copying proprietary code/assets; REA research must distinguish observations from hypotheses and independently implemented mechanics.
- Inspect first, implement the smallest testable slice, run checks, report what was **NOT RUN**.
- Never infer working Android/Windows/Xbox support from headless scripts alone.
- Ask for approval before substantial destructive/irreversible action; prefer reversible changes.

## Definition of Done
1. Scope and acceptance tests identified, files changed are within scope.
2. Python checks pass; Godot import/smoke tests run where Godot is available.
3. Negative controls are verified for new safety gates.
4. Required hardware/browser tests have evidence, else explicitly NOT RUN.
5. Approved assets untouched and manifest comparison against protected base passes.
6. CHANGELOG.md, HANDOFF.md and QA_MATRIX.md reflect actual evidence.
7. Report model, branch/commit, tests, device/OS, remaining blockers and next action.

## Interface
Keyboard and Xbox controller support by default, touch on mobile-target games. Menu uses built-in ui_* actions, gameplay actions are context-specific. Xbox Guide and Share buttons cannot be required. See docs/INPUT_XBOX.md.

## Handoff response
MODEL | BRANCH/COMMIT | FILES | TESTS (PASS/FAIL/NOT RUN) | DEVICE | EVIDENCE | APPROVED ART | BLOCKERS | NEXT ACTION


## Nitro Wheelz shared work + conflict safety (2026-11-21)
Before every new session on Nitro Wheelz, read [docs/dev/COORDINATION_PROTOCOL.md](docs/dev/COORDINATION_PROTOCOL.md), [docs/dev/WORK_STATE.json](docs/dev/WORK_STATE.json), and [docs/dev/REVIEW_2026-11-21.md](docs/dev/REVIEW_2026-11-21.md). Then inspect ALL open PRs and issues (especially unmerged PR #15 and #16/#18/#19/#20) before editing overlapping files. Claim the issue, work on an isolated branch, provide an issue-specific handoff, and only integrate after reviewed approval. No regression may be declared fixed only because automated headless tests pass. The old HANDOFF.md is a release summary, not a substitute for the per-task ledger.

## Dev Log content handoff — required in every task

The owner's series is **Dev Log**, a daily development diary. Content planning, evidence preservation and delivery are part of every normal issue, update and fix; a separate content trigger is not required for future tasks.

At normal task start/resume and before the final handoff, always read the current published canonical contract (v2.2 or later) and destination configuration, even when this branch already contains older copies:

- https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md
- https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json

Record the exact canonical commit in `WORKFLOW_REF`. Read through the connector or a separate read-only fetch; do not switch, reset or overwrite a dirty working checkout to obtain instructions. If the current contract cannot be read, report that limitation and the actual revision available.

1. **Before changes:** write `CONTENT_PLAN` in the task handoff: the player-facing goal, intended before/after evidence, source version, and relevant stills, clips or audio. Every task records a plan or a concrete `NO_MEDIA_NEEDED` reason.
2. **During work:** preserve meaningful before/start, actual attempts/feedback, changed approach and after/evidence before overwriting outputs. Preserve genuine chronology and limitations. Do not invent missing failures, owner approval or device tests. Not every commit needs a capture.
3. **Quality and storage:** all full content images, renders, video, audio and masters belong in the configured private Google Drive, at the highest genuinely available original quality. Keep uncropped originals; previews and crops are separate derivatives. Do not recompress or downscale a master merely to fit Git. Existing game assets and archived QA evidence remain in place.
4. **Git handoff:** save a short public-safe `STORY.md` and `manifest.json` in a unique package under `content-lab:docs/content-events/`, following the canonical path/template. Git stores instructions, stories, metadata, the index and permitted small previews; a contact sheet does not replace full individual source images on Drive.
5. **Transfer:** use local staging, then the authorized Drive connector or uploader. Verify the real destination, returned file IDs and transfer evidence before claiming delivery. Preserve staged originals until confirmed. A working ChatGPT connector does not prove this Claude/Codex environment can upload. When unavailable, report `WAITING_FOR_UPLOADER` with the real package and an accessible transfer route.
6. **Completion:** include `WORKFLOW_REF`, `CONTENT_PLAN`, `CONTENT_STATUS`, `STORY`, `MANIFEST`, `DRIVE` and `BRAKI` in the existing task/PR handoff. Use verified links/IDs, or explicit pending status and missing material. `READY_FOR_EDIT` requires available verified sources; `NO_MEDIA_NEEDED` requires a concrete reason.

Keep content delivery, code readiness, actual device acceptance and game integration/release independent. The single designated collector updates shared editorial indexes; workers create unique packages rather than concurrently rewriting the index.

The one-time retrospective trigger for the seven existing Task 01–07 implementations is `main:docs/content-lab/BACKFILL_TRIGGER.md`. It is a pilot/backfill instruction, not a new requirement for Karll to ping every future task. These repository instructions govern an agent once its normal session starts; they do not create an always-on observer or wake a dormant process.

## Dev Log quality — required before editing/publication (2.2)

At normal task start/resume and final handoff also read the current canonical [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Owner instruction dated 2026-12-09 requires controlled clean driving for showcase footage: no wall impacts/scrapes, uncontrolled spins, resets or wall pushing. A feature-demo title does not excuse bad driving. Preserve genuine defect evidence separately with explicit purpose and labeling.

Producers inspect the whole selected capture with context before delivery and report SOURCE_QUALITY (APPROVED / REJECTED / REVIEW_REQUIRED), QUALITY_REVIEW, exact source hashes/ranges and blockers. Dotek applies the source gate before narration/editing and the exact-export final gate before publishing/scheduling. Every selected source is in scope, including supporting_media and ad-hoc links. Upload verification and legacy READY_FOR_EDIT are not content acceptance. Follow the current hold registry on content-lab and keep known parent hashes for derivatives. Missing review means stop that production stage, not assume PASS.

Use the existing workflow and preserve good text/audio/project work when recapturing a bad run. The demonstration/training driver is POST-QA backlog only; this content correction does not authorize gameplay changes during the freeze.

## APK / LAB delivery — required when a playable build is requested

At task start/resume and before final handoff, read the current canonical [release and LAB delivery policy](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/dev/RELEASE_CHANNELS.md), even when local branch copies are older. Use an isolated owner-authorized LAB route for experiment/device QA; keep both permanent QA/STABLE channels and their identity/signing/version gates intact. A build that exists only in a local workspace or task attachment is not delivered. Reuse an existing signed APK where possible. Publish the actual binary as a verified owner-accessible GitHub LAB Release asset or retained Actions artifact (private Drive fallback), with source commit, package, version/code, signer, byte size, SHA-256, expiry if applicable and direct download link. Record `APK_DELIVERY: DELIVERED / DELIVERY_BLOCKED / NOT_REQUIRED` separately from code, CI and device PASS. Never claim delivery without verified access. If blocked, preserve staged bytes and report the blocker; rebuilding a missing APK needs owner authorization. The policy does not wake a dormant agent or change CI automatically. No experimental upload consumes the official QA/STABLE version or authorizes release/merge.
