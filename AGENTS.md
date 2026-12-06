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

## Content evidence and Google Drive delivery (owner instruction, 2026-12-06)

Content handoff is part of every relevant visual, gameplay, asset or audio task. At task start, on resume, and before the final handoff, read `docs/content-lab/MEDIA_WORKFLOW.md` and `docs/content-lab/drive-config.json`. If the current branch lacks them, read the current published copies from `main` through the GitHub connector or a separate read-only fetch; record that workflow commit. Do not switch or overwrite a working checkout merely to obtain instructions.

Canonical entrypoint, including for active QA/task branches: https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md

- Preserve the real process while working: reference, before, attempts/failures when they occurred, owner feedback, changed approach, after and remaining limitations. Do not recreate a failure or imply approval that did not happen.
- Write a unique `docs/content-events/YYYY-MM-DD/task-ID/source-SHA/` handoff containing a short public-safe `STORY.md` (goal → attempt → feedback → change → result → next) and `manifest.json` with the verified Drive folder/file IDs. Original images, clean short video clips, audio masters and any private extended notes/logs belong in the owner's configured private Drive story package. A repeated capture of the same SHA uses a new timestamped subdirectory. Mark local WIP explicitly with its base SHA and a unique WIP identifier.
- Git contains workflow instructions, short factual stories, schemas, metadata/pointers and optional small public-safe previews. A contact sheet is not a replacement for individual source images on Drive. Preserve existing QA evidence and approved references; do not copy private raw material, transcripts or full working logs into this public repository.
- Check Drive capability in the actual execution environment. A shared folder or a working ChatGPT connection does not give another Claude/Codex process credentials. Upload only through an authorized working connector/uploader. Record `WAITING_FOR_UPLOADER` with the real staged package and transfer route when unavailable; never claim an upload from a local path alone.
- Capture actual dimensions, FPS/duration when applicable, checksum, source/build, renderer/device and publication-use status. Prefer 1080×1920 clean 5–10 s clips and 1080×1080 or portrait stills; keep uncropped originals and report lower-resolution evidence honestly. Never turn an offline capture into phone-performance proof.
- Final handoff and existing task/PR report must include `CONTENT_STATUS`, the Git story/manifest paths, Drive package ID or exact blocker, and the next missing shot. `NO_MEDIA_NEEDED` requires a concrete reason. `CAPTURE_PENDING` or `WAITING_FOR_UPLOADER` is not `READY_FOR_EDIT`.

The single collector maintains the editorial index; individual agents do not race to rewrite it. Continue routine capture, storage and content already within the owner's authorization without asking again for each item. These additions do not change game merge/release rules or widen the existing social-publication scope.

A blocked upload is a content-delivery blocker only. Keep code readiness, test results and device acceptance independent; this contract introduces no new gameplay acceptance gate and no automatic merge or release.
