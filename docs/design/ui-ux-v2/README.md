# Nitro Wheelz UI/UX 2.0 — Underground Motorsport

Status: **Sprint 01 concept package; owner review pending; binary upload outstanding**.
Model: GPT-6.2; requested effort High (runtime effort not independently verifiable). No subagents.
QA base: v0.1.63, qa-channel, a3ff84149e0383101ad64260f8218088cb9bc43a. PR #82 head f0a5e95b8e20aeca8f3756b4bd66edbc0371b981 had five successful workflows (Foundation, Godot import/smoke, Android Debug APK, playable Web, native desktop). These are base checks, not tests of this design.
Design branch: design/ui-ux-v2. No changes to game code, approved asset locks or release branches. No APK.
The eight full-resolution PNGs and nine available original references are in the separately delivered local ZIP; this GitHub commit contains documentation only. The connector cannot bridge local binary files into the GitHub blob API in this session. No dummy PNGs are committed. Import the actual files using the manifest; missing reference: original portrait mobile track selection. Do not claim the binary assets are on GitHub until verified.
Use [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md), [DESIGN_TOKENS.json](DESIGN_TOKENS.json), [SCREEN_INDEX.md](SCREEN_INDEX.md), [UX specification](sprint-01/UX_SPECIFICATION.md) and [review](sprint-01/REVIEW.md).
All screenshots are design concepts, not runtime captures. Four selected standalone ImageGen screens (pause/loading), four full-resolution precision-composited UI mockups (settings/profile, with generated art). Rejected collage outputs are not deliverables.
Sprint 02 starts only after owner approval. Preserve the existing handbrake mechanism and separately confirm the five-star migration.

## Sprint 02 — continuation (2026-12-01)

The owner requested Sprint 02. Design system 0.1 and Sprint 01 tokens remain unchanged. Eight separate binary PNG mockups are included in the Sprint 02 directory and indexed in SCREEN_INDEX.md. The actual runtime reference remains QA v0.1.63 at a3ff84149e0383101ad64260f8218088cb9bc43a; starting design commit 42b38e7a26e31b8b3e5247fcacf567c0ff520983. ImageGen is unavailable in this session: these are deterministic design compositions, not new cinematic ImageGen renders. Read [Sprint 02 review](sprint-02/REVIEW.md) before implementation. Sprint 01 original images/references remain a separate verified local ZIP, not in GitHub; do not infer their upload from Sprint 02 success. No release, APK, merge, gameplay or network modifications. Await owner approval for Sprint 03.

## Sprint 03 — final proposed package
Six corrected ImageGen-art PNGs, missing original mobile Track Select portrait reference and final design documentation added. See [final design system](FINAL_DESIGN_SYSTEM.md), [feature status](FEATURE_STATUS_MATRIX.md), [implementation plan](GODOT_IMPLEMENTATION_PLAN.md), [final review](FINAL_DESIGN_REVIEW.md), [screen index](SCREEN_INDEX.md). 22 concepts exist; 14 on this branch, eight S01 remain local. Ten original references recovered (one on branch, nine local). No production changes. Await owner approval. No engine migration authorized.
