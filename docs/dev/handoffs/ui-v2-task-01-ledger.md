# UI/UX 2.0 Task 01 — checkpoint ledger (Claude Code, Opus 5.5 high)

Branch `feat/v0165-ui-v2-main-experience`, base `49a888eaec43a7689fd55853491ec5d61917da88` (qa-channel v0.1.64).
Claim: issue #91 comment 7324271469. Draft PR target: `qa-channel` (owner session instruction). No merge, no APK, no
version stamp (VERSION / project.godot stay 0.1.64).

Owner session instruction 2026-12-01 (supersedes the task file's "mobile landscape" line): **mobile is portrait-only**
(720x1280, 1080x1920, 1080x2160, 1080x2400, 1440x3200); desktop landscape (1280x720, 1920x1080, 2560x1440, 3440x1440).
Layout mode = viewport aspect (portrait → phone layout), see `game/scripts/ui/v2/nw_tokens.gd`.

## Checkpoints

| # | Slice | State |
|---|---|---|
| 0 | Preflight: QA base verified (49a888e = origin/qa-channel, VERSION 0.1.64), Godot 4.7.2.stable matches `.godot-version`, gh auth OK, design branch 3bb0b24 read in a separate worktree, owner ZIP references inspected (pc-main/garage/track-select/results, mobile portrait main/garage/track-select/results, S01/S02/S03 concepts) | done |
| 1 | Foundation: `scripts/ui/v2/` tokens, theme, components, data adapter, backdrop, track map, nav tile; 33 new vector icons; hero art tool + 5 car heroes / thumbs from the in-game models | done |
| A | Main menu (desktop + portrait), YOUR RACE, header / profile chip, footer key hints, sticky DRIVE | done, captured |
| B | Track Select (cards from compiled geometry, inspector), My Tracks actions, Track Trash; Garage v2 (live preview, livery, facts with provenance, collection cards) | done, captured |
| C | Pause v2, Settings tabs (sound/style, graphics = existing dev keys, controls overview), Loading (no permanent bar), Results restyle, Player card, Leaderboards page, confirmation modal | done, captured |
| D | Lobby v2 (menu tiles, roster cards with car thumbs, session panel, actions), session results | done, captured (ready room needs two peers: NOT captured) |
| R | Unified review, full regression, evidence (121 captures, 15 comparisons, perf), handoff, draft PR | done (see handoff) |
| P | Owner polish (decisions of 2026-12-01, review commit 56c6a53): owner assets committed (9/9 SHA OK), 17 original references imported to design/ui-ux-v2 (62b986d), NWSlantBox faces drawn inside their rect, approved primary gradient, approved garage plate + layered in-game car, hero / garage overexposure fixed (own SubViewport environments only), real track previews, Results recomposed (PC + portrait), clipping audit `ui_v2_polish_test` (0 vs 173 on 56c6a53), 133 captures + 36 comparisons | done — [handoff](issue-91-20261202-claude-ui-v2-task-01-owner-polish.md); CI 47de722: all green except Native desktop builds (exported-runtime OCR: Park card title wrapped — regression); fixed (owner-approved) with a one-line fit + polish-test guard; then focused DRIFT NOW / RESUME unreadable by the OCR (focus ring flush on the orange face) — fixed with a ring gap + dark band and DRIFT NOW word space; **CI all green on 00fbc05**; owner acceptance pending |

## Resume commands

```bash
cd "/home/karll/NITRO Wheelz/dev-v0165/game"
# isolated user data (never the owner's saves)
X=$(mktemp -d); XDG_DATA_HOME=$X godot --headless --path . --editor --import
XDG_DATA_HOME=$X OUT_DIR=/abs/out TAG=v2 FIXTURE=1 xvfb-run -a -s "-screen 0 3440x3200x24" \
  godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/capture_ui_v2.gd
```
