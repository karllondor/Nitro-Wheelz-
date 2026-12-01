# UI/UX 2.0 — Task 01 Foundation (#91)
Status: implementation candidate, **runtime validation pending**. Model GPT-6.2, High requested (runtime effort not observable). Executor: ChatGPT with GitHub connector, not a Codex runtime; no subagents. QA base a3ff84149e0383101ad64260f8218088cb9bc43a v0.1.63, design source 3bb0b2489510d9f46dc1ce192c193d48ff539cce, branch agent/chatgpt/ui-v2-foundation. Pending rendering integration PR #90 is not merged here. Existing art, project.godot, legacy HUD/menu/race/physics/input/scoring/save/network paths and engine/renderer unchanged.
## What is added
- game/scripts/ui/v2/nw_tokens.gd: central exact palette, typography, spacing and geometry tokens from approved design, contrast helper.
- nw_layout.gd: pure responsive metrics, native mobile safe-area conversion and approximate density, compact desktop/Web, profile/scale preview. No changes to actual platform config.
- nw_theme.gd: shared native Theme resource factory, existing Exo 2 weights/fallback, native Button variations and visual states, Panel, Label, OptionButton, LineEdit, HSlider, PopupMenu. Stronger interactive boundary color #9299AB for contrast; flat restrained panels rather than costly glow. Orange action / purple brand / gold reward / danger preserved, no production accent mutation. No generated full-screen UI texture.
- nw_components.gd: native reusable constructors, labels/cards, existing SVG icons, touch target min size, Tab focus order, short opt-out panel transition; no hitbox movement.
- nw_confirm.gd: native Control modal preview, Cancel default, AndroidBack modal group, focus restoration and host input suppression; no real data operations.
- game/scenes/dev/ui_v2_showcase.tscn with dev script: four responsive sections, action callbacks, native selector, scale and motion previews, slider/text input, palette, modal. Preview-only; not connected to boot/menu. Does not modify user settings. Existing autoloads still run as normal when launching project.
- game/tests/ui_v2_foundation_test.gd: executable focused tests for metrics, states, source token contrast, native scene and callbacks. Test not executed in current session.
## Run with pinned Godot 4.7.2
From repository root after fetching isolated branch, check status and exact HEAD.
```bash
godot --version
godot --headless --path game --editor --import
godot --headless --audio-driver Dummy --path game --script res://tests/ui_v2_foundation_test.gd
godot --path game res://scenes/dev/ui_v2_showcase.tscn
python3 -m unittest discover -s tests -v
python3 tools/check_project.py
bash tools/run_godot_checks.sh
```
Use isolated user-data dir and no APK/build publication. The focused test is registered in the existing suite on this isolated branch; reconcile the one-line addition with PR #90's runner when integrating. No release workflows changed.
## Acceptance before Task 02
Verify import/parse and focused test; no claim of passing based on source alone. Capture real Showcase at 800x600, 1280x720, 1920x1080, 2560x1440 and 20:9/19.5:9 mobile and browser; check actual controls stay within safe area, no horizontal clipping, scroll accessible, label/contrast/readability, 48dp touch targets physically verified. Test mouse press/release, vertical drag vs tap using existing NitroTouchScroll, native keyboard Tab/arrows/Enter/Esc, controller D-pad/A/B, disabled buttons, toggle, slider, line edit, OptionButton popup, confirmation cancel/confirm and focus restoration, system Back; resize with popup/modal. Verify actual Android DPI/safe area and browser touchscreen behavior; profile override only simulates layout and is NOT device test. User scale 80/100/120 preview; reduced motion preview not persistent feature. Legacy UI retains user accent; foundation palette fixed pending future adapter. Text and button colors are separate from scoring semantics.
## Test evidence / blockers
Repository connector readback, exact palette parity and independent contrast arithmetic checks passed. Initial candidate bb756a29f9fca8da58bd76c28b9a17c7e4cffc91 Foundation checks workflow reported success (https://github.com/karllondor/Nitro-Wheelz-/actions/runs/46686670040); its Godot workflow was in progress at observation. Latest candidate CI results must be checked separately; no local checkout (DNS unavailable), no Godot binary, no Codex executor, no Godot import, Python suite, CI, Android, Web, Windows/Linux render, controller, FPS or physical QA performed. Focused test prepared, NOT RUN. No screenshot of a running scene. No merge or APK. Shared release CHANGELOG/HANDOFF/QA matrix updates deferred to the integration owner because this is an isolated, non-release candidate and PR #90 is active. Remaining S01 PNG/reference transfer: design branch has 14/22 mockups and one recovered reference; original ZIP available to owner. Do not substitute mockup for runtime screenshot. Gate: Codex/local Godot verification, owner visual review, then consider isolated merge into UI integration branch after #90 settles. Stop before Task 02.
