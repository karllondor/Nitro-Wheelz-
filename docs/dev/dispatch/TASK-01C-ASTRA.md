# NITRO WHEELZ: TASK 01C — Unlock real shadow quality

MODEL: Astra Pro. EFFORT: High. Report the exact model variant if exposed; do not invent it.
ROLE: Principal Godot Rendering Engineer.
EXECUTION: ONE agent. No subagents, delegation, parallel model workers or effort escalation to Max/Ultra. The coordinator owns parallel work outside this task.

## Start from the verified candidate

REPOSITORY: https://github.com/karllondor/Nitro-Wheelz-
EXACT BASE: `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`
BASE BRANCH: `fix/v0164-shadow-receivers` (draft PR #83, unmerged 01B)
WORK BRANCH: `feat/v0164-task01c-shadow-quality`
INITIAL DRAFT PR TARGET: `fix/v0164-shadow-receivers`
QA RELEASE BASE FOR CONTEXT: `qa-channel` at `a3ff84149e0383101ad64260f8218088cb9bc43a`, v0.1.63.

Read AGENTS.md, current coordination instructions, open PRs and issue #48. Inspect the exact base and dirty state before editing. Do not reset another session or silently switch to a newer base. Read the wave-2 coordination brief and these available repository materials:

- `docs/dev/handoffs/v0164-task01b-shadow-receivers.md` and its evidence folder.
- `docs/dev/handoffs/v0163-task01-rendering.md` and its evidence folder.
- `game/scripts/lighting/render_quality.gd`
- `game/scripts/lighting/race_environment.gd`
- `game/tests/render_quality_test.gd`
- `game/tests/capture_rendering_quality.gd` and `capture_shadow_receivers.gd` (read-only references).

Owner baseline screenshots and the existing video contact sheet are now available here:
https://github.com/karllondor/Nitro-Wheelz-/blob/f019c4b946312e0bccbe77f596c00ad1be8fff17/docs/dev/owner-qa/evidence/v0.1.63-2026-12-01/README.md
Read the evidence README, inspect the actual images and record their provenance. Fetch the documentation ref/commit into a separate read-only workspace if needed; do not merge it into the code branch. Per-file HIGH/ULTRA/SOFT assignments remain uncertain. The original video is linked as an authorized ChatGPT attachment but is not in GitHub; do not claim to have inspected it if inaccessible. Continue with controlled reproduction and mark any missing motion validation NOT RUN. Do not ask the owner to reattach already-published screenshots.

## Mission

Replace blanket platform-based shadow limits with an evidence-based quality policy. Provide a genuine 4096 -> 8192 -> 16384 progression where the installed renderer, GPU limits and allocation/performance budget support it. Improve near-car and barrier shadow edge detail and motion stability. A larger number in a menu or diagnostic dictionary is not proof of a larger usable shadow atlas.

The current code uses HIGH=4096, ULTRA=8192 and clamps every non-desktop platform to 4096. Audit this exact restriction first. Android/Web must not be capped solely because of a platform label. Conversely, do not force 16384 on unsupported or unvalidated devices.

## Bounded work sequence

1. Audit the actual Godot 4.7.2 Compatibility implementation and available runtime capability APIs. Establish atlas limits, relevant texture/renderbuffer limits, depth format, allocation behavior and which filter qualities are actually distinct. Cite official source/docs. Do not use an unverified API or infer free GPU memory from device names.
2. Reproduce the baseline with one fixed scene containing the car, barrier, tree, asphalt, kerb and painted zone. Preserve 01B's receiver corrections. Record stationary and short deterministic moving-car/camera evidence.
3. Change atlas size first, holding render scale, AA, light direction, scene, camera, bias, filter and distance constant. Try 8192, then 16384 only when capabilities and the test environment justify it. Distinguish requested, engine-accepted and directly observed settings; mark effective allocation unknown if no readback exists.
4. If atlas size alone leaves a defect, make at most two targeted variants of cascade fit/filter/bias, each based on evidence. Preserve proper contact and avoid hiding defects with excessive bias, shortened useful range, disabled tree shadows, or a generic shadow blob.
5. Implement clear supported fallback behavior and diagnostics. AUTO remains conservative; explicit HIGH/ULTRA must not silently collapse to MEDIUM. Record the limitation/fallback reason. Unknown capabilities require an honest conservative path, not fake verification. Preserve existing profile IDs and legacy A/B settings.
6. Capture matched before/after views and a brief motion sequence. Check Touge/Fuji in both driving cameras and DAY/GOLDEN HOUR using a bounded representative matrix. Do not repeat a huge full matrix for every speculative tweak.

## File ownership

You own:
- Shadow-related policy and functions in `game/scripts/lighting/render_quality.gd`.
- `game/scripts/lighting/race_environment.gd` as needed for shadow application/diagnostics.
- A new focused shadow-capability helper if justified.
- Shadow-specific updates to `game/tests/render_quality_test.gd` and new `task01c_*` tests/captures.
- `docs/dev/handoffs/v0164-task01c-shadow-quality.md` and `docs/dev/handoffs/v0164-task01c-evidence/`.

Claude owns 01D in a separate image-quality module. Preserve current `msaa`, `budget`, `pixel_budget`, `resolved_id`, `platform`, viewport scale/AA/restoration behavior and public integration keys. Do not create or edit `image_quality.gd`. Do not edit shared capture scripts, Web/runtime QA, workflow files, UI layouts, receiver mesh/paint code, physics, approved art or release/version files. Put any necessary cross-boundary request in the handoff; the coordinator applies it.

## Evidence and acceptance

- Automated tests must cover policy limits/fallbacks and detect the old blanket cap; source-only assertions do not establish actual GPU support.
- 01B receiver behavior stays correct. Avoid reinstating acne, detached shadows, pop-in, unstable cascades or invalid allocations.
- At least one supported higher tier must show a measurable/visible improvement over the same-scene 4096 baseline, or document why the available environment cannot demonstrate it and leave hardware acceptance NOT RUN.
- Record actual adapter/backend, viewport dimensions, atlas request/observability, filter, cascades, bias, frame median/p90/p95, draw/primitives counters when available, and memory/allocation evidence when available. Do not invent GPU time or memory counters.
- llvmpipe/SwiftShader results are software-render evidence. They are not Xiaomi/RTX performance claims. No claim of passing Android/Windows device QA from headless Linux tests.
- Store compact captures, metrics and exact reproduction commands in the repository. Avoid large raw captures or redundant build loops.

## Finish

Run relevant existing checks and the new meaningful regression checks once the candidate is stable. Report all failures honestly. Commit/push only the named feature branch and open one draft PR against the stated base. Do not merge, publish APKs/releases, bump versions or start 01D/01E/01F/01G.

Final report: MODEL | BASE/HEAD/BRANCH | ROOT CAUSE | IMPLEMENTED POLICY | FILES | TESTS PASS/FAIL/NOT RUN | ACTUAL DEVICE/RENDERER | EVIDENCE LINKS | 8192/16384 STATUS | COST | BLOCKERS | COORDINATOR NEXT STEP.

## Coordinator Web verification update, 2026-12-01

The coordinator's stacked draft [PR #84](https://github.com/karllondor/Nitro-Wheelz-/pull/84), head `a17ad6931d892d80d357eb0edc75978011e730e7`, passed all five hosted workflows, including the complete Web and Linux runtime scenarios. See [the verified report](../handoffs/v0164-web-menu-qa-verified.md).

Your task code base remains `c7e1ebcb96659e44da8bee48c31e1bb0d998f06a`. Do not merge PR #84 or edit its QA paths; the coordinator will integrate it. If the older harness fails on your branch, record the exact failure and link the known fix instead of duplicating this work. Physical-device graphics/performance acceptance remains separate.
