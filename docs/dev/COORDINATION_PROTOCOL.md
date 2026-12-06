# Nitro Wheelz — Shared AI Development Protocol v1.0

**Applies to ChatGPT/Codex, Claude Code, automation agents and human developers.**
**Owner:** Karll. **Development integration target:** `ccr-91dad981-53kkbi`, not stale `main`.
**Purpose:** no lost changes, silent overwrites, repeated fixes or false PASS claims.

## Which records are authoritative

1. **Owner-approved scope:** `docs/DECISIONS.md`, `docs/ART_LOCK.md`, current task brief and explicit owner feedback.
2. **Actual code state:** commit SHA, Git diff, tests, Android device evidence. Descriptions and chat claims cannot replace code.
3. **Single shared issue queue:** GitHub Issues; each bug/feature has one issue with owner, reproduction, touched files, acceptance.
4. **Open PRs:** inspect all before making overlapping changes. Unmerged does NOT mean lost; do not discard or blindly reapply.
5. **`docs/dev/WORK_STATE.json`:** searchable snapshot/index, NOT an automatic lock and NOT proof a fix shipped.
6. **Per-task handoff notes** in `docs/dev/handoffs/`; `HANDOFF.md` and `CHANGELOG.md` are release summaries, not a replacement for issues and PRs.

## Required FIRST action in every new Claude / ChatGPT session

From the real repository checkout:

```bash
git status --short
git branch --show-current
git rev-parse HEAD
git fetch origin --prune
git log -n 8 --oneline --decorate
gh pr list --state open --base ccr-91dad981-53kkbi
gh issue list --state open
```

If `gh` is unavailable use GitHub connector/REST; NEVER assume there are no open PRs. Read `CLAUDE.md`, `AGENTS.md`, `docs/dev/COORDINATION_PROTOCOL.md`, `docs/dev/WORK_STATE.json`, and the relevant issue. Look at uncommitted/untracked work before switching branch or regenerating assets. If unclear whose WIP exists, STOP and report the exact paths and SHA. Do not reset/clean forcefully.

## Exclusive task ownership (soft lock with conflict detection)

- Claim a GitHub issue by a visible issue comment: `CLAIM by <agent> | branch <branch> | base <SHA> | touch paths <glob...> | started <date>`. Assign the issue when possible.
- Only ONE agent edits overlapping production paths at a time. A second agent must comment `BLOCKED: conflict with #...` and work elsewhere.
- A claim is not an eternal lock. When abandoned, explicitly release/reassign with a comment. Check claims BEFORE each new session; do not silently assume they expired.
- Each task uses a dedicated branch: `agent/claude/issue-18-minimap`, `agent/chatgpt/issue-19-stream`, etc. No direct concurrent pushes to the shared development branch.
- Write `docs/dev/handoffs/issue-<N>-<date>-<agent>.md` in the task branch. Do not have two agents rewrite one shared handoff file. Work-state JSON changes belong in that task's PR, after reconciling the current base.

## Finish and integrate

- Create a PR targeting `ccr-91dad981-53kkbi`, link the issue, list all changed files, base/head SHAs, model, passed tests, actual device/browser tests, evidence screenshots, and known blockers. Mark Android `NOT RUN` unless tested on a real handset.
- Fetch and compare current target before merging; ensure PR is mergeable, CI is green, and no approval-locked asset/physics/UI is accidentally changed. If the target advanced, rebase or merge normally; no `--force`, silent `git reset --hard`, or replacing shared files from a stale branch.
- **Human owner approval required for merge/push to release/production.** Especially respect existing `AGENTS.md` no-push/no-merge policy; do not treat a completed PR as a shipped APK.
- After approved integration, note exactly which commit and artifact contains the fix; only close the issue after acceptance tests. A previous phone screenshot showing a regression reopens the issue, even if headless tests pass.
- When two PRs overlap, **diff both** and selectively port needed changes. Do not merge an entire old versioned PR wholesale if it would roll back `VERSION`, workflow files or newer systems.

## Active divergence — IMPORTANT

- **PR #15** `agent/nitro-v0.1.32b-mobile-feedback` is OPEN, unmerged and currently has conflicts with newer dev. It contains Car Factory garage/cosmetics, driver records and proposed rear-hub safeguards. Those changes were not automatically available in v0.1.33. Protect them; review selectively against current HEAD. See https://github.com/karllondor/Nitro-Wheelz-/pull/15
- **Issue #16** Android wheel visual still open. Rear pivot yaw=0 in automated tests is NOT sufficient; look at actual mesh and phone screenshots.
- **Issue #18** point-to-point minimap phantom closing segment (confirmed code defect).
- **Issue #19** Ojców stream / bridge overlap (phone report; geometry investigation needed).
- **Issue #20** vegetation sway vs jitter (shader has sway; actual visual concern pending verification).

## Handoff format

```text
MODEL / TOOL VERSIONS:
BASE SHA / CURRENT SHA / BRANCH:
ISSUE(S) / OWNERSHIP CLAIM:
FILES CHANGED (and files not touched):
USER-APPROVED SCOPE / NEW DECISIONS / REJECTED DECISIONS:
IMPLEMENTED (code refs) / NOT IMPLEMENTED:
TESTS PASS / FAIL / NOT RUN:
CAPTURES, SEED, TRACK ID, DEVICE BUILD:
REGRESSIONS / UNMERGED PR DEPENDENCIES:
NEXT EXACT COMMAND/ACTION FOR OTHER AGENT:
```

**Single rule:** An agent cannot call something DONE until its own code, tests, CI status and necessary phone proof are linked to a specific merged SHA.

## Dev Log — durable content workflow 2.1

Canonical contract: [main:docs/content-lab/MEDIA_WORKFLOW.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md).
Destination IDs: [drive-config.json](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json).
Always read the current published main copies at task start/resume and final handoff, even if the task branch contains older local copies. Record the commit actually read. Do not disturb a dirty checkout to obtain instructions.

1. **Normal task start:** write CONTENT_PLAN in the existing task handoff. Plan useful before/after proof, source build and image/video/audio. Verify this execution environment's Drive capability. Every task records a plan or a concrete NO_MEDIA_NEEDED reason.
2. **During work:** preserve meaningful real attempts, feedback and outcomes before overwriting outputs. All full content images, video, audio and masters go to the configured private Drive at the highest available original quality. Keep full originals; crops, short clips and previews are separate derivatives.
3. **Task finish:** save short public-safe STORY.md and manifest.json under a unique content-lab:docs/content-events/YYYY-MM-DD/task-ID/source-SHA-or-source-unknown/vNNN/ package. Record source/build, actual times and media parameters, verified Drive file IDs and transfer evidence. Unknowns remain explicit.
4. **Unavailable upload:** preserve the real staged package and report WAITING_FOR_UPLOADER with a usable transfer route. A ChatGPT connector or shared link does not prove another Claude/Codex environment has credentials. Local staging is not confirmed delivery.
5. **Final report / PR:** include WORKFLOW_REF, CONTENT_PLAN, CONTENT_STATUS, STORY, MANIFEST, DRIVE and BRAKI. Keep media delivery independent of code readiness, phone tests, merge and publication. This adds no new gameplay test gate or release authorization.
6. **Existing Dotek process:** at each run read new/changed agent manifests AND the raw owner files in configured 04_KARLL_TESTS, including pending items and all result pages. Follow OWNER_CAPTURE_INBOX.md. Karll need not prepare a manifest; Dotek records provenance and an explicit owner verdict or unknown. Upload time is not capture time; replay export is not automatically phone evidence.
7. **Shared records:** one existing collector/consumer updates editorial indexes and reuse records, including reserved and scheduled episodes. Workers deliver unique packages. Preserve concurrent edits, source identities and historical versions; no force-push or whole gameplay branch merge for metadata. Legacy workflow 2.0 packages remain readable.
8. **One-time pilot:** BACKFILL_TRIGGER.md covers Task 01–07 / PR116, PR118, PR121, PR117, PR115, PR119, PR120. It retroactively gathers existing material. Future normal issues already include the full content lifecycle through repository instructions and do not require a separate ping prompt.
9. **Adoption evidence:** repository text does not wake dormant agents or install an observer. Record actual acknowledgement and delivered packages. Apply the Dotek update to its existing process with DOTEK_START_PROMPT.md; preserve the existing schedule and authorized publication scope.

Dev Log is the daily development diary: a meaningful attempt, discovery, test or decision can be a story even when a feature is not released. Source details and evidence must support the narration. Use original Drive downloads for editing; small Git previews are browsing aids. Keep private working logs and raw voice samples out of the public repo.

Continue routine capture and delivery within the owner's existing authorization without a new per-item approval loop. Follow existing game integration/release rules independently. Preserve the old archive; no bulk migration is required.
