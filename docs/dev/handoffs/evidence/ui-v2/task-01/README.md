# UI/UX 2.0 Task 01 — runtime evidence

All images are **real runtime captures** of the normal game scenes (boot.tscn menu pages, garage.tscn, multiplayer_lobby.tscn,
race.tscn with its real pause menu and results board, the real NitroBusy loading overlay), made by
`game/tests/capture_ui_v2.gd` with Godot 4.7.2.stable under Xvfb (GL Compatibility, Mesa llvmpipe — software
rendering) at the window size in the folder name, then stored as JPEG q86 by `tools/ui_v2_evidence.py`
(`SHA256SUMS.txt` lists every file). Nothing is painted over except one privacy mask: the host page's LAN address line
reads "192.168.x.x (ADDRESS MASKED IN EVIDENCE)" because the capture machine's real address and Wi-Fi adapter name
(MAC-derived) would otherwise be published.

- **Isolated data:** every run used a fresh `XDG_DATA_HOME` with a fixture profile (driver "Karll QA", 5 local runs, two
  saved player tracks, one track in the Track Trash). The owner's real saves were never read or written.
- **Phone sizes are portrait-only** (owner session instruction): 720x1280, 1080x1920, 1080x2160, 1080x2400, 1440x3200.
  Safe areas were SIMULATED (`SAFE` design-unit insets: 56/42 on 1080x1920 and 1080x2160, 64/42 on 1080x2400 and
  1440x3200). **This is simulated viewport QA, not physical Android QA.**
- **Desktop:** 1280x720, 1920x1080, 2560x1440, 3440x1440 (ultrawide) and 800x600 (task-file minimum).
- `comparisons/`: the owner's reference / concept PNG (left, only scaled) next to the runtime capture (right).
  Mockups show XP, currency, levels, daily challenges, rarity, tuning, five stars, ghosts and room codes; the runtime
  shows only implemented data (see the handoff's "not built" list). The hero art is rendered from the in-game car
  models (assets/ui/v2/hero/PROVENANCE.md), not a painted scene.

## Capture state

Captured from the branch working tree after commit `ed04834` plus the follow-up changes of the second commit (modal
restyle, phone main fit, pause shade, results safe top) — phone main / pause / results were re-captured after those.
The track-outline halo optimisation (non-antialiased glow line) landed after the 1280x720 / 1920x1080 captures; it
changes the outline halo edge only.

## Performance (`perf_*.txt`, same probe in base v0.1.64 and in this branch, 240 frames after 30 warm-up frames)

| Screen @1280x720 | Intel HD 6000 (real GPU, vsync off) base → v2 p50 / p95 ms | draw calls base → v2 | texture MB base → v2 |
|---|---|---|---|
| Main menu | 3.87 / 8.93 → 3.88 / 7.70 | 38 → 90 | 9.1 → 14.1 |
| Garage (live preview) | 5.99 / 10.62 → 4.69 / 6.76 | 45 → 138 | 37.4 → 37.8 |
| Track select | 3.49 / 6.44 → 4.40 / 7.86 | 25 → 151 | 33.5 → 39.3 |

Software rendering (llvmpipe, `perf_xvfb_llvmpipe.txt`) is fill-rate bound and shows the v2 menu at ~2x the CPU frame
time of the narrow legacy column (larger art and panels); it is reported for transparency, not as a device estimate.
Android / Web frame times: **NOT RUN**.
