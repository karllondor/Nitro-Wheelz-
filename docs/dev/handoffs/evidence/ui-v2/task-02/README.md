# Creative Tools runtime evidence

The implementation and focused layout test were captured at `9b8e0aea165fbeecf39dbf4e2d8a659dbb1ffb6e`. The before images use the owner-approved Task 01 commit `650760cd585efb0309b6bcb65b61f2440a2524ef`. Design references are the original Sprint 03 PNGs on `design/ui-ux-v2` at `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`.

Native testing used Godot 4.7.2 on Debian 13, Linux 6.18.64, an Intel Xeon Platinum 8573C Cloud host and the OpenGL Compatibility renderer with Mesa 25.0.7 llvmpipe. Xorg supplied a virtual display. Test settings, track files, records and car choices were isolated from player data.

Native captures use the Shin-Kawa Full Circuit editable copy and a duplicate-knot validation fixture. Terrain uses the Japan Sakura landscape with seed 1, a Practice route generated with seed 12 and the builder top view. Garage uses the live RYU-32 and E30 models. The performance comparison uses a separate Tatry loop fixture documented with the measurements.

## Screens and comparisons

| Evidence | Contents |
|---|---|
| [Owner correction v2](owner-correction-v2/README.md) | Offline gallery with 122 runtime captures, current menu routes, restored editor controls and local QA |
| [Earlier portrait polish and whole-game gallery](portrait-fit/README.md) | Downloadable screenshots of 55 matched screen states, current/previous comparisons and the review logs |
| [1280×720 captures](runtime/1280x720) | Node Editor, Terrain Builder, Livery Editor and Tuning. Includes first-run Help, invalid geometry, unavailable actions, Save As, overwrite and stale-file error |
| [800×600 captures](runtime/800x600) | Compact desktop controls and the complete Livery preset palette |
| [720×1280 captures](runtime/720x1280) | Portrait workflows, expanded inspectors, safe-area margins and profile scroll |
| [1440×3200 captures](runtime/1440x3200) | Tall portrait control sizing and the four workspaces |
| [Before and after comparisons](comparisons) | Direct game images beside all six design references. The design images retain their original aspect ratios. Separate Terrain Builder pairs compare real Tatry terrain |
| [Performance](performance/results.md) | Frame-time percentiles, draw-call counters and raw renderer measurements |

The native test measured all ten requested viewport sizes. It checked first-run Help dismissal, map bounds, touch targets, canvas ownership, validity gates, file conflicts and Garage behavior. Portrait tests simulated a top inset and gesture bar. The visible landscape references were translated into vertical workspaces with touch targets and sticky file actions. [Matrix logs](logs/layout)

## Tests

| Check | Result |
|---|---|
| Pinned Godot import, Python unit tests (8), protected-art comparison against `origin/main`, large-file check | PASS |
| Builder touch, Terrain Builder, Node Editor open, editor geometry, My Tracks management | PASS |
| Native input from the main menu through Save As, Open, Drive, Edit Track, Terrain Builder, Livery Editor and Tuning Test Drive | PASS |
| Directional focus, per-car wheel and paint selection, Signature, RYU-32 stripe persistence after a separate process start | PASS |
| Vehicle profiles, factory cars and Garage audio, desktop layout and Android portrait UX simulation | PASS |
| Water and deck clearance | PASS. 1,113 bridge samples over the stream, 2.20 m minimum clearance |
| Local Chromium | PASS for local export and browser entry into all four workspaces at 1280×720. Chromium 156.0.8078.79 with WebGL2. [Browser captures](web) |
| Physical Android, Xbox controller hardware, Windows runtime and two-device LAN | NOT RUN |
| Full shared sequential Godot run | NOT RUN locally. Draft CI runs the existing shared suite |

The browser verification found a first-run Help dialog that extended below the viewport. The replacement was verified by the final layout matrix and a rendered Chromium capture. The broad browser session reached both editors and Livery before its time budget expired after returning to Garage. A separate browser session verified the Differential and Steering Kits views. Save, drive and return checks ran through the native game. The static matrix and Xorg screenshots describe simulated devices. [Handoff](../../../issue-96-20261202-codex-ui-v2-task-02.md)
