# NITRO WHEELZ — v0.1.66 visual refinement reference
Owner decisions: 2026-12-03. Reference branch: design/v0166-visual-polish-reference. Verified QA baseline: ce52eaf731a85e5511ee482bdd9322af03cee2d7 (v0.1.65).
This directory is a design/engineering handoff, not production implementation. Original approved references and game assets remain untouched.

## Approved visual decisions
- Main Menu and Developer Mode are the appearance source of truth. Preserve their automotive slanted, rounded graphite/gold style, text and illustrations. A single reusable theme/component contract must serve every screen. No per-page recreation of the same button.
- [Button states](references/button-states.svg): neutral, primary CTA, selected, focus, danger, disabled. Gold primary emphasis for DRIFT NOW, DRIFT and RESUME; real selected values have gold fill. No persistent gold frame from a tap, hover or arbitrary first focus. A separate non-gold focus affordance for keyboard/controller navigation must remain. No size changes by state.
- [Icon catalog](references/icon-catalog.svg): 93 standalone SVGs, 12 approved assets retained byte-for-byte and 81 new. See [manifest](ICON_MANIFEST.json), [icon usage](icons/README.md). Newly drawn assets require actual in-game review at small sizes.
- [Menus](references/menus-and-track-cards.svg): exact labels TRACK SELECT and CAR SELECT. Freestyle order TRACK → TIME OF DAY → CAR. Actual track name from source data. Five equal AUTO/LOW/MEDIUM/HIGH/ULTRA options in one line, no extra checkmark.
- [Editor shells](references/editor-shells.svg): shared left-arrow BACK at top left, centered editor name and track name underneath, ? HELP at right. Equal matching tools, aligned common file actions, bottom breathing room. Remove separate Node Editor trash; NEW opens BLANK/CIRCLE without silently overwriting a saved track.
- [HUD](references/hud-layout.svg): remove BANKED SCORE label and unreadable micro-cue, track name upper left, LAP and unchanged-sized fraction below, time higher at center, gold points and progress together shifted left/down as owner specified; reserve future multiplayer information without inventing network data.
- Track Select must scroll smoothly, use balanced rounded cards, vertical right edge and coordinated image/frame geometry. Attempt actual generated track previews cached at save; use biome image + real route outline when capture unavailable. No expensive render per list row or while scrolling.

## Work organization (owner-approved sequence)
1. [TASK 01 — Design System & Icons](tasks/01-design-system-icons.md). Establish one approved UI contract and migrate global button/selector states. Complete the visual/state gate before handing its exact SHA to the next agents.
2. [TASK 02A — Menus & Editors](tasks/02a-menus-editors.md) and [TASK 02B — Rendering & HUD](tasks/02b-rendering-hud.md). Independent branches from the verified Task 01 handoff; no overlapping ownership.
3. [TASK 04 — Unified integration & QA](tasks/04-integration-qa.md). One candidate v0.1.66/66 after owner authorization. Preserve QA signing/saves; main/STABLE untouched.

See [audit and acceptance matrix](AUDIT.md), [design tokens contract](DESIGN_CONTRACT.json).
The prior v0.1.65 PR #103 is already integrated; start from the actual qa-channel, not old #98/#99/#101 draft heads.

## Scope boundary
Graphics Settings expansion #102 (new display options, adaptive budgets etc.) remains future scope. No renderer migration, scoring/physics changes, web re-enable, portrait-landscape redesign or subagents. No code change or merge authorization is implied by this reference-only commit.

## Reference fidelity
The SVG sheets reconstruct the approved concepts in the conversation and owner notes. They are reference diagrams, not captured gameplay, exact pixel exports of the uploaded screenshots, or engine-verified UI. Measurements such as 35% meter width, 8–12% menu face height increase, 15–20% icon enlargement, and roughly 10 px editor bottom gap are starting recommendations; exact positions must be verified responsively. Original approved screenshot binaries have not been committed in this pack. Preserve the existing in-game fonts; no fonts redistributed.
