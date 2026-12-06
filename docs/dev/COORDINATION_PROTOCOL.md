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

## Content Lab handoff — durable project workflow

Canonical operational contract: [`docs/content-lab/MEDIA_WORKFLOW.md`](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/MEDIA_WORKFLOW.md). Destination and folder IDs: [`docs/content-lab/drive-config.json`](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/drive-config.json). Read the current published `main` copies when an older task branch lacks these files. Record the workflow commit used; do not treat a remembered prompt as the contract.

1. **At claim/resume:** record `CONTENT_PLAN` in the existing task handoff: the intended before/after proof, source version and required still/clip/audio. Record the current environment's Drive state (`READ_WRITE_VERIFIED`, `READ_ONLY_VERIFIED`, `NO_CONNECTOR`, `AUTH_REQUIRED` or `UNTESTED`). Permission to read a shared folder and credentials for uploading are separate facts.
2. **During work:** preserve each meaningful result and rejected attempt before overwriting the working output. Keep original image/video/audio masters on the configured Drive account. Export separate square/portrait views in addition to any QA contact sheet. Use existing capture/replay tooling where present.
3. **Unique package:** originals, derivative clips/stills, audio and any private extended notes/logs live together in a private Drive story folder. Write a short public-safe `STORY.md` (goal → attempt → feedback → change → result → next) and `manifest.json` beneath `docs/content-events/YYYY-MM-DD/task-ID/source-SHA/`; use a new timestamped subdirectory for another capture at the same SHA. Each asset records its own actual source SHA and capture time, which can differ across a before/after pair. A WIP package records the base SHA, dirty-state flag and a unique WIP identifier.
4. **Delivery:** verify the returned Drive IDs, parent folder, file size and checksum available through the transfer path. Do not use expiring download URLs or a workstation-only path as the sole source. Record missing access as `WAITING_FOR_UPLOADER` and preserve the staged archive until the authorized uploader confirms receipt.
5. **Final task report:** include `CONTENT_STATUS`, the Git story/manifest paths, Drive package ID, capture method, feature status, unverified claims and missing material. Private transcripts and extended working notes remain in Drive. Code can be ready while content delivery is pending; do not conceal one behind the other.
6. **Collector:** one designated collector reads unique packages and updates the shared editorial index and usage registry. It imports metadata/media references only, never whole gameplay branches. Agents must not concurrently rewrite a common index or overwrite older attempts.
7. **Existing tasks:** apply the same contract retrospectively to existing gallery/capture evidence. Preserve the original historical source and label `retroactive=true`, the reconstruction date, and unknown chronology. Do not manufacture an absent before/failure clip. A new capture of an old commit is dated as a new capture.
8. **Adoption:** updating main or posting an issue does not wake a running agent. Current sessions must receive the workflow link through their existing authorized task channel at a safe boundary. Track their actual acknowledgement or delivered package; until then mark `ACK_PENDING`.

This content workflow supplements the existing owner QA packet and per-task technical handoff. Execute routine work within the owner's existing scope without a new per-item approval loop. It does not replace device acceptance, grant Drive credentials, widen folder sharing, or change production integration/release authority.

An unavailable upload keeps the content package pending; it does not turn a passing code test into FAIL or authorize a game merge/release. Report the two states independently. The canonical entrypoint for every active branch remains the current `main` copy of MEDIA_WORKFLOW.md.
