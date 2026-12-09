# Claude project entrypoint

Read AGENTS.md, PROJECT_BRIEF.md, docs/ART_LOCK.md and HANDOFF.md. AGENTS.md is authoritative; do not duplicate or contradict it. Verify whether your installed Claude Code already discovers AGENTS.md before adding imports.

Record the exact model and tool versions if actually observable. Do not invent test evidence or claim to have remembered previous projects.

See .claude/settings.json for conservative permissions; GitHub branch protection and CI provide stronger enforcement than local agent settings alone.


## Nitro Wheelz — required shared state check
Read `docs/dev/COORDINATION_PROTOCOL.md`, `docs/dev/WORK_STATE.json`, and `docs/dev/REVIEW_2026-11-21.md` BEFORE modifying game code. This prevents overwriting another agent's work (notably open/unmerged PR #15). Start with `git status`, `git fetch`, `gh pr list`, and `gh issue list` or equivalent connector actions; choose a non-overlapping issue branch. Use `docs/dev/HANDOFF_TEMPLATE.md` for your end-of-task report.

## Dev Log — mandatory task lifecycle

Follow AGENTS.md's **Dev Log content handoff — required in every task** section for every normal issue, update and fix. At task start/resume and before the final handoff, always read the current published `main:docs/content-lab/MEDIA_WORKFLOW.md` (v2.2 or later) and `main:docs/content-lab/drive-config.json`, even if local copies exist. Record the actual canonical commit as `WORKFLOW_REF`; use the connector/read-only fetch without disturbing a dirty checkout.

Write `CONTENT_PLAN` before changes, preserve meaningful before/attempt/after during work, and include `CONTENT_STATUS`, `STORY`, `MANIFEST`, `DRIVE` and `BRAKI` in the final report. Full media retain their maximum available original quality on the configured private Drive; Git stores short stories, manifests/indexes and permitted small previews. Verify upload in this execution environment; otherwise keep the real staged package and report `WAITING_FOR_UPLOADER`. Explain `NO_MEDIA_NEEDED` explicitly.

A normal future issue prompt is sufficient: execute this lifecycle without a separate content reminder. `main:docs/content-lab/BACKFILL_TRIGGER.md` is only the one-time seven-task pilot. Repository text does not wake dormant agents or install a continuous observer. Keep code/device acceptance and content status separate.

## Dev Log quality 2.2

Read and follow AGENTS.md and the current [CONTENT_QUALITY.md](https://github.com/karllondor/Nitro-Wheelz-/blob/main/docs/content-lab/CONTENT_QUALITY.md). Inspect actual source ranges, report SOURCE_QUALITY and QUALITY_REVIEW, and require the source gate before narration/editing plus final gate before publishing. Missing quality review or an active content hold blocks production. Supporting links and owner recordings receive the same review. Keep the future showcase driver in POST-QA backlog.
