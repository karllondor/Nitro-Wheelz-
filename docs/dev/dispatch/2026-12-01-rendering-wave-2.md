# Rendering wave 2: owner-authorized parallel work

Owner: Karll. Coordinator: GPT-6 Astra Pro. Date: 2026-12-01.

The owner requested the next Astra prompt before the coordinator investigates the Web failure and invited parallel Astra/Claude assignments. Each implementation session remains single-agent: no nested agents or hidden additional workers.

## Verified starting point

- Repository: https://github.com/karllondor/Nitro-Wheelz-
- Current QA: `qa-channel` at `a3ff84149e0383101ad64260f8218088cb9bc43a`, v0.1.63.
- Task 01B: draft PR #83, `fix/v0164-shadow-receivers`, exact shared code base `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`.
- 01B's kerb-winding and paint-UV fixes have software-render evidence. The branch is not merged; physical Android acceptance is pending.
- Foundation, Godot and Android/desktop CI passed at that head. Web export passed, but the runtime check failed twice while returning from pause to the main menu. The cause has not yet been established.

## Assignments and dependency order

| Owner | Task | Branch | Production ownership |
| --- | --- | --- | --- |
| Astra Pro, High | 01C: unlock real shadow quality | `feat/v0164-task01c-shadow-quality` | Existing shadow policy in `render_quality.gd`, `race_environment.gd`; new shadow-capability helpers |
| Claude, selected model reported exactly | 01D: render scale, AA and image clarity | `feat/v0164-task01d-image-quality` | New `image_quality.gd` module and task-specific shader/test files; proposed integration patch only |
| Coordinator | Diagnose/fix Web runtime failure and later combine changes | `fix/v0164-web-menu-qa` | Web/runtime QA scripts and focused QA tests; pause/menu application code only if runtime evidence proves it necessary |

Both model tasks start from the exact 01B SHA above. Their draft PRs target `fix/v0164-shadow-receivers` as stacked changes. The coordinator later retargets/integrates in dependency order. Do not merge PR #83 or a sibling branch to manufacture a common base.

01C and 01D must record comparable frame-time evidence as part of their work. Full 01E optimization follows the combined quality candidate; 01F visual/art polish follows performance characterization; 01G integrates and verifies Android, Web, Linux and Windows. No worker claims those later tasks complete.

## Prevent overlapping edits

Astra owns existing `game/scripts/lighting/render_quality.gd`, `game/scripts/lighting/race_environment.gd` and shadow assertions in `game/tests/render_quality_test.gd`. It preserves image-policy fields (`msaa`, `budget`, `pixel_budget`, `resolved_id`, `platform`) and existing viewport behavior for Claude's integration.

Claude reads those files but does not edit them. Its working implementation is `game/scripts/lighting/image_quality.gd`, with task-specific live-scene capture/tests. It supplies `docs/dev/integration/task01d-image-quality-hook.patch` containing the minimal connection to the existing runtime. The coordinator applies that connection after reviewing Astra's changes. This is an explicit integration dependency, not a claim that unconnected code is already shipped.

The agreed module interface uses existing profile IDs AUTO=0, LOW=1, MEDIUM=2, HIGH=3, ULTRA=4 and platform names desktop/mobile/web/web_mobile:

```gdscript
static func settings(profile: int, where: String = "") -> Dictionary
static func apply_profile(viewport: Viewport, profile: int, where: String = "", overrides: Dictionary = {}) -> Dictionary
static func restore(viewport: Viewport) -> void
static func describe(viewport: Viewport) -> Dictionary
```

The image module does not modify directional-shadow state. `apply_profile` returns image diagnostics. The integration patch calls it from the viewport portion of `render_quality.apply_global` with `s.resolved_id` and `s.platform`; legacy/menu restoration calls `restore`. It updates the existing render-scale/AA diagnostic fields coherently, without discarding shadow diagnostics.

Each worker creates its own capture/test filenames and handoff/evidence folder. Shared capture scripts, workflow files, version stamps, release summaries and existing receiver geometry remain coordinator-owned or read-only unless the task explicitly names them.

## Evidence available without chat attachments

Owner screenshots and the existing video contact sheet are now published in a pinned evidence bundle:
https://github.com/karllondor/Nitro-Wheelz-/blob/f019c4b946312e0bccbe77f596c00ad1be8fff17/docs/dev/owner-qa/evidence/v0.1.63-2026-12-01/README.md

Fetch `docs/v0164-rendering-dispatch` and inspect evidence commit `f019c4b946312e0bccbe77f596c00ad1be8fff17` without merging this documentation branch into the task code. It contains eight unchanged Nitro WebP screenshots, one Drift It reference and one contact sheet. The original video has an authorized attachment link; the video bytes are not included in the repository bundle. Per-file profile assignments remain uncertain.

- `docs/dev/handoffs/v0164-task01b-shadow-receivers.md`
- `docs/dev/handoffs/v0164-task01b-evidence/fixed-caster.png`
- `docs/dev/handoffs/v0164-task01b-evidence/race-comparison.jpg`
- `docs/dev/handoffs/v0164-task01b-evidence/matrix.csv`
- `docs/dev/handoffs/v0163-task01-rendering.md`
- `docs/dev/handoffs/v0163-task01-evidence/`
- `docs/dev/owner-qa/v0.1.63.md`
- GitHub issue #48 and PR #83, including current checks.

01B's captures are reproductions. The newly linked owner images are v0.1.63 baseline observations, not physical-device acceptance of 01B/01C/01D. Do not claim continuous-motion review from a contact sheet or claim to have reviewed an inaccessible video.

## Delivery authorization and boundaries

The owner requested implementation work and reviewable task results. Workers may create their named feature branches, commit/push in-scope changes and open draft PRs. This does not authorize merging, main/QA pushes, release publication, APK delivery, unrelated refactoring, renderer migration, or version bumps. Keep v0.1.63 until coordinated release stamping. Do not overwrite other agents' work.

Every handoff records exact model (unknown if not exposed), base/head SHA, changed files, reproduction, tests PASS/FAIL/NOT RUN, actual renderer/device, evidence links, requested versus observed settings, remaining blockers, and exact integration instructions.

Full executable briefs: [Astra 01C](TASK-01C-ASTRA.md), [Claude 01D](TASK-01D-CLAUDE.md).

## Coordinator Web verification update, 2026-12-01

The coordinator's stacked draft [PR #84](https://github.com/karllondor/Nitro-Wheelz-/pull/84), head `a17ad6931d892d80d357eb0edc75978011e730e7`, passed all five hosted workflows, including the complete Web and Linux runtime scenarios. See [the verified report](../handoffs/v0164-web-menu-qa-verified.md).

Your task code base remains `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`. Do not merge PR #84 or edit its QA paths; the coordinator will integrate it. If the older harness fails on your branch, record the exact failure and link the known fix instead of duplicating this work. Physical-device graphics/performance acceptance remains separate.
