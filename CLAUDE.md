# Claude project entrypoint

Read AGENTS.md, PROJECT_BRIEF.md, docs/ART_LOCK.md and HANDOFF.md. AGENTS.md is authoritative; do not duplicate or contradict it. Verify whether your installed Claude Code already discovers AGENTS.md before adding imports.

Record the exact model and tool versions if actually observable. Do not invent test evidence or claim to have remembered previous projects.

See .claude/settings.json for conservative permissions; GitHub branch protection and CI provide stronger enforcement than local agent settings alone.


## Nitro Wheelz — required shared state check
Read `docs/dev/COORDINATION_PROTOCOL.md`, `docs/dev/WORK_STATE.json`, and `docs/dev/REVIEW_2026-11-21.md` BEFORE modifying game code. This prevents overwriting another agent's work (notably open/unmerged PR #15). Start with `git status`, `git fetch`, `gh pr list`, and `gh issue list` or equivalent connector actions; choose a non-overlapping issue branch. Use `docs/dev/HANDOFF_TEMPLATE.md` for your end-of-task report.

## Required content handoff

Follow AGENTS.md's **Content evidence and Google Drive delivery** section. At every task start/resume and before reporting completion, read `docs/content-lab/MEDIA_WORKFLOW.md` plus `docs/content-lab/drive-config.json`, including their current published `main` copies when this task branch is older. Record the workflow revision used.

Save the actual development story and individually usable image/video/audio sources under that contract. Report the media state separately from code/test state. Drive upload capability must be verified for this Claude environment; access in ChatGPT or a shared Drive link is not a configured uploader. When upload is unavailable, prepare the real package, declare `WAITING_FOR_UPLOADER`, and use the configured authorized relay without deleting local originals. Do not silently omit the content handoff.
