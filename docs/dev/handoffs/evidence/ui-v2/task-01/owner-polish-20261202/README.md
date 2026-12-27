# UI/UX 2.0 Task 01 — owner polish evidence (2026-12-02)

Implements [../../../../ui-v2-task-01-owner-polish.md](../../../../ui-v2-task-01-owner-polish.md); handoff:
[../../../../issue-91-20261202-claude-ui-v2-task-01-owner-polish.md](../../../../issue-91-20261202-claude-ui-v2-task-01-owner-polish.md).

All images are real runtime captures of the normal game scenes and menus (Godot 4.7.2.stable, GL Compatibility, Mesa
25.2.8 llvmpipe under Xvfb, Linux), produced by `game/tests/capture_ui_v2.gd` with an isolated `XDG_DATA_HOME` and the
capture tool's fixture profile / records (never the owner's saves). No retouching; JPEG q86 at native resolution.
**Not evidence of:** physical Android / iOS devices (NOT RUN), Web or Windows exports (NOT RUN), GPU performance.

| Folder | Content |
|---|---|
| `runtime/<WxH>/<page>.jpg` | 19 pages at 800x600, 1280x720, 1920x1080, 3440x1440 and portrait 720x1280, 1080x1920 (simulated safe area 0,56,0,42 design units), 1080x2400 (0,64,0,42): 133 captures |
| `comparisons/A*–D*` | approved reference / concept (design/ui-ux-v2, now all 32 PNGs) next to the runtime capture, same height |
| `comparisons/BA_<size>_<page>.jpg` | BEFORE (committed Task 01 evidence `bdf2f26`, the look the owner reviewed) / AFTER (this polish), 20 sheets |
| `comparisons/O1_hero_direction_vs_main_desktop.jpg` | the owner's hero direction concept (not shipped) next to the desktop main menu |
| `exposure/hero_before_after.jpg` | the five hero renders before / after the lighting fix, on a flat dark fill |
| `exposure/garage_before_after.jpg` | the garage live preview: BEFORE (old studio), AFTER (rebalanced light + AgX, old studio disc), FINAL (same light, transparent preview: shown on a flat fill here; in game the approved plate is behind it, see `runtime/*/garage.jpg`) |
| `metrics/*.txt` | exposure numbers (Pillow on the PNGs): clipped share (any channel >= 250), blown share (all channels >= 245), mean luma, E30 body hue |
| `ci/` | GitHub CI: the 47de722 runtime QA failure (Park card title wraps), `ocr_votes.md` + `ocr_focus_ring_before_after.jpg` (focused DRIFT NOW / RESUME before / after), and `00fbc05_linux_runtime_qa_pass/` (the passing exported-runtime QA: screenshots, summary, log) |
| `park-title-fix/` | the owner-approved Park card title fix: main menu at 800x600 / 1280x720 / 1920x1080, polish test and its negative control, targeted regressions |
| `logs/` | `ui_v2_polish_test` (final code), the negative control on the owner-review tree, targeted regressions, the full `run_godot_checks.sh` log |

Key numbers:
- Clipping audit (`ui_v2_polish_test`): **0** problems over 5,540 controls on this branch; **173** on the owner-review tree
  56c6a53 (144 faces cut by scroll areas, 17 truncated captions, 11 overflowing labels, 1 face past the window).
- Garage preview, clipped car pixels before → after: E30 16.5 % → 0.0 %, red 5.3 % → 0.1 %, white 3.4 % → 0.1 %,
  blue 2.3 % → 0.2 %, flame 2.1 % → 0.0 %.
- Hero art: pearl-white blown highlights 23.1 % → 7.9 %; red paint channel clipping 22.0 % → 6.2 % (blown pixels on the
  red car 3.4 % → 4.8 %: lit headlights and chrome in a smaller frame); E30 body hue 60° (clipped) → 39° (43° in the neutral
  garage preview).
- Primary caption contrast (Ice White on every gradient stop / state): 4.77–10.65 : 1.

Masking: the host lobby shows `192.168.x.x (ADDRESS MASKED IN EVIDENCE)` (capture tool); log paths are shortened (`~`,
`<scratch>`) and any LAN address in logs is replaced by `<LAN-ADDR>`.
`SHA256SUMS.txt` lists every file in this folder.
