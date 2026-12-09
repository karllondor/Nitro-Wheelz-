# Content skills install without vendor promotion — handoff

```text
ISSUE / CLAIM / OWNER: owner chat request (no GitHub issue); owner Karll
MODEL / TOOL VERSIONS: Claude Code cloud session; model per session record
BASE BRANCH + SHA: main 7a96eea
WORK BRANCH + HEAD SHA: claude/awesome-cerf-k7xmj5 (see git log)
OTHER OPEN PRs REVIEWED: all 46 open PRs checked; none touch .claude/
PATHS TOUCHED / PATHS NOT TOUCHED: .claude/skills/**, this handoff; no game code, assets, settings or permissions
WHY THIS FIX / USER EVIDENCE: owner asked to use vyralcontent/content-skills for the nitro.drift.wheelz Instagram account, with the vendor promotion instructions removed
IMPLEMENTATION + EXACT FILE/FUNCTION: 7 skills copied from upstream 349e495; promotional sections removed as listed in .claude/skills/CONTENT_SKILLS_SOURCE.md
TESTS: grep for vendor/promo text returns only the author credit; frontmatter names intact. Game tests NOT RUN (no game change)
ANDROID / WEB / DESKTOP DEVICE PROOF: not applicable
APP VERSION / ARTIFACT LINK: not applicable
REGRESSION RISKS / APPROVED LOOK & CONTROLS PRESERVED: none to the game; skills load as assistant instructions in future Claude Code sessions in this repo
WHAT REMAINS / WHY: skills are not on main or the integration branch until the owner merges them; nothing can post to Instagram
NEXT SAFE ACTION FOR THE NEXT AGENT: merge if the owner wants the skills on every branch; when refreshing from upstream re-apply the removals
```

```text
WORKFLOW_REF: main:docs/content-lab/MEDIA_WORKFLOW.md v2.2 at 7a96eea
CONTENT_PLAN: none; tooling-only change
CONTENT_STATUS: NO_MEDIA_NEEDED
STORY: none
MANIFEST: none
DRIVE: none
BRAKI: NO_MEDIA_NEEDED because the change adds text instruction files for the assistant and changes nothing visible in the game
```
