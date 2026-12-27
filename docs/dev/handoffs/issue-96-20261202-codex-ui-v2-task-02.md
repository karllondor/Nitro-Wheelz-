# Issue #96 — UI/UX 2.0 Creative Tools

The latest pass covers three editor toolbars, the Developer shortcut and the shared Park HUD, including the two known solo restart input cases. [QA results and screenshot gallery](evidence/ui-v2/task-02/editor-edges/README.md)

The latest owner feedback pass covers the editor docks and history controls, the shared garage, tutorial and LAN Ready Room. The review archive includes 65 screens in portrait and desktop formats. [Latest results and archive](evidence/ui-v2/task-02/workshop-review/README.md)

## Delivery

The owner accepted Task 01 commit `650760cd585efb0309b6bcb65b61f2440a2524ef` as the common base for Tasks 02 and 03. The Task 02 branch is `feat/v0165-ui-v2-creative-tools`. Runtime source and focused layout tests are recorded at `9b8e0aea165fbeecf39dbf4e2d8a659dbb1ffb6e`. The draft PR stacks on `feat/v0165-ui-v2-main-experience`. [Issue #96 and claim](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7338248196) · [Task 01 CI and review](https://github.com/karllondor/Nitro-Wheelz-/pull/95#issuecomment-7336187004)

Codex and Godot `4.7.2.stable.official.ed1daf0bf` ran in the isolated Linux worktree. GPT-6.2 Sol and High were requested. The session did not expose the exact inference configuration. One agent performed the work.

## In-game changes

- The existing Track Builder menu leads to the Node Editor and Terrain Builder. Both reuse Task 01 controls, typography, focus treatment, safe-area metrics and visual tokens. Desktop and Web place tools and properties beside the canvas. Portrait places them below it, with an optional inspector and persistent file actions.
- The Node Editor draws the existing sampled road, affected spline segments and saved terrain. It shows selected node coordinates, circuit length and width when available, and validation reasons. File buttons use the existing geometry gates. The first-run Help has a scrollable body and a visible Close action. Saved open routes retain Terrain Builder dispatch.
- Terrain Builder uses the existing country, landscape, route and event workflow. Move and drawing preserve ownership of their own contacts. Fit accounts for the workspace's visible canvas. Save and Drive report validation and fitting state. Water, bridge and retaining-wall fitting continue through the same terrain logic.
- Garage opens Livery with one continuously updating preview. Presets, finishes, associated liveries and wheels come from the selected car. Cars with paint support also have an 18-color palette. A palette color keeps the selected finish, livery and wheels. Signature uses the existing reset and autosave. Garage, Livery and Tuning share the approved plate, low front three-quarter view and wet-floor reflections from the live model. The car returns to its resting angle after a drag at fixed zoom. [Latest owner review captures](evidence/ui-v2/task-02/owner-visual-polish/README.md)
- Owner visual follow-up adds full-face paint swatches and updates the shared menu button styling. Primary and selected buttons have a dark copper face and a darker outline at the requested 80% face opacity. Short amber marks identify focus independently of selection. [Issue #96 scope update](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7340106602)
- The subsequent IMG 1 review gives the six native Main Menu buttons their own illustrated faces, with a warm illuminated outline on DRIFT NOW. An original dusk paddock sets the main backdrop, with the selected real car. Settings has distinct section headers and active-tab focus. Developer groups its current actions by purpose. The live Garage adds violet and amber studio light and tighter paint highlights that are reflected with the car. [Latest Settings and Developer screenshots and design comparisons](evidence/ui-v2/task-02/menu-art-review/README.md) · [Owner-requested scope](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7341457958)
- The latest Developer review introduces a Settings-style workspace with separate Diagnostics, Vehicle, Graphics and Tools tabs. Actual option values and effect descriptions sit on aligned rows. Portrait uses fixed category buttons and Back with an independently scrolling list. Elevation Physics uses the same row layout. The four runtime vector icons share a generated visual study. [Developer screenshots and verification](evidence/ui-v2/task-02/developer-workspace/README.md) · [Owner-requested scope](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7341835810)
- The portrait review fits the illustrated main navigation, Park and Developer on one screen. The official logo is reserved for loading, the car stands without a caption in the portrait hero, and the menu backdrop no longer draws purple foreground stripes. Developer has compact inline controls. The driver portrait is more detailed and keeps the existing skin, hair, style and clothing settings. [Download and comparison images](evidence/ui-v2/task-02/portrait-fit/README.md) · [Owner-requested scope](https://github.com/karllondor/Nitro-Wheelz-/issues/96#issuecomment-7343741714)
- Tuning shows the selected profile, sourced power and torque, estimated mass and the current speed-dependent steering curve. Differential and steering kit concepts can be compared without modifying the car. Apply stays disabled. Test Drive uses the same Garage race route.

## Performance

At 1280×720, the Node Editor's valid-circuit p95 rose from 61.24 ms to 71.59 ms on Mesa llvmpipe. The Tatry Terrain Builder p95 moved from 405.39 ms to 371.60 ms, the RYU-32 preview from 111.43 ms to 93.08 ms, and the E30 preview from 85.85 ms to 80.45 ms. These software-rendered samples are for the local A/B comparison. [Percentiles and draw calls](evidence/ui-v2/task-02/performance/results.md)

## Scope and checks

Production changes are in `game/scripts/ui/{track_editor,terrain_builder,garage}.gd` and `game/scripts/ui/v2/creative/`. The owner-directed visual follow-ups also change the Main Menu, Settings and Developer in `boot.gd`, their shared navigation, backdrop and theme components, and add standalone illustrated menu assets in `game/assets/ui/v2/menu_art/`. No overlap was found with Task 03. Editor tests assert action bounds and pointer ownership against the new canvas positions. Focused tests cover geometry and modal gating, file conflicts, per-car looks, preset persistence, native navigation, directional focus and reflection refresh on drag. Track formats, asset locks, renderer settings, physics, scoring, networking, race HUD and controls, build identity and version files match the approved base.

The approved design branch was verified at `6b147a9a31b56a4d3cfe3da56d088580616c6dcc`. All 32 PNGs matched the preceding archive commit, and the six Sprint 03 images were inspected. Mobile references were translated from landscape concepts into portrait. Evidence includes actual runtime captures, comparisons, dimensions, source commits and software-rendered performance. [Evidence](evidence/ui-v2/task-02/README.md)

The new scripts can be run directly with isolated `XDG_DATA_HOME`. Shared test registration is reserved for Task 04.

```bash
godot --headless --audio-driver Dummy --path game --script res://tests/creative_tools_test.gd
godot --headless --audio-driver Dummy --path game --script res://tests/creative_tools_navigation_test.gd
PERSIST_CHECK=read godot --headless --audio-driver Dummy --path game --script res://tests/creative_tools_navigation_test.gd
```

Use the same fresh isolated data directory for the navigation and persistence commands. The persistence command expects the navigation test to have saved Teal with stripes on the RYU-32.

Physical Android, physical Xbox controller, Windows runtime and two-device LAN are **NOT RUN**. The Godot project remains v0.1.64. Integration, APK publication, release stamping and merge remain with the owner and Task 04.

## Owner feedback · global consistency pass

Implementation commits `079ae18a66a54170a0e574d522461862b38cd8dd` and `a0d2f9ad9878e42b91e78ecf443a69b183848950` follow the previous Task 02 head `37045af`. The [review gallery and QA measurements](evidence/ui-v2/task-02/global-consistency/README.md) cover the new golden selection state, continuous focus indicator, compact editors, frameless Garage collection, Forest Lab, Settings and selected-car loading. Owner review is pending.
