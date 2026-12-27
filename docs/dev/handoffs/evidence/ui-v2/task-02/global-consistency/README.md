# Owner review · global UI consistency

[Download the offline gallery](nitro-wheelz-ui-porownanie.zip) and open `index.html`. The gallery contains 124 current Godot runtime screenshots, 110 before images, and 10 owner design references. The two native windows are 720 × 1280 portrait with simulated system insets and 1280 × 720 desktop. Before images are from the previous branch gallery. Its source at 7c4812b has the same production scripts as the starting head 37045af. Additional tool-drawer states and the custom loading view have after images only. Race, pause, Park gameplay and results are included as navigation context.

[Settings and Developer](settings-developer.jpg) · [Portrait editor comparisons](edytory-przed-po.jpg)

## Scope

- The shared UI/UX 2.0 theme, navigation tiles and popup menus supply the selected, pressed, disabled and focus styles on desktop and portrait. The selected fill is #75401F with #EBC576 text. The pressed fill is #945429 with #F2D18B text. Button face stops use 80% opacity. The focus outline is continuous and silver-violet. The corner-marker drawing path was removed. Paint swatches retain their own paint colour.
- The menu shell carries this theme through Main, Welcome, Driver Profile, Records, Tracks, Track Trash, Race Setup, Park menu and Builder selection. Native Settings, Developer, Garage, Livery, Tuning, multiplayer menu and shared confirmation controls inherit it. Menus keep their existing platform-specific compositions. Developer and Forest Lab use the same popup skin. The latter also has a fixed Back button above the safe inset.
- Garage collection thumbnails are frameless with a centred name below the vehicle. Current selection uses the caption and check mark. Input focus remains visible. Car selection, ownership and progress use the existing code.
- Node Editor and Terrain Builder retain immediate placement, deletion or erasing, Undo and Fit. Route, Files and Details expose additional tools on demand. Actual gesture bounds follow the canvas as panels open and close. The legacy 3D tile builder uses rectangular controls from the same theme.
- Settings reclaims header space and puts the five legacy render profiles in one portrait dropdown. All profiles remain selectable. At both reference sizes all three tabs measured zero scroll travel. The previous desktop Sound and Graphics tabs each had 10 px of travel. Portrait Graphics previously had 228 px. Developer sections with long option lists retain scrolling and fixed Back.
- Full-screen in-game loading now presents the selected car and its floor reflection on both platforms. Custom paint, stripes and wheels come from the Garage preview. Each customised vehicle keeps one still, capped at 720 px, validated against its current appearance. A pre-existing custom save without a still triggers one offscreen frame. Native readiness does not wait for that frame. Factory looks reuse shipped hero textures. The engine splash precedes access to saved player data.

## Editor measurements

The numerator is the rectangle accepting map gestures. The workspace denominator excludes the shared safe margins. The final column uses the entire window. Rows were measured on both revisions with optional tool groups closed and identical simulated insets.

| Window | Editor | Prior workspace | Current workspace | Entire window, prior → current |
|---|---|---:|---:|---:|
| 720 × 1280 | Node | 37.1% | 75.4% | 31.1% → 63.1% |
| 720 × 1280 | Terrain building | 38.3% | 71.2% | 32.1% → 59.6% |
| 1280 × 720 | Node | 47.1% | 78.0% | 42.4% → 70.2% |
| 1280 × 720 | Terrain building | 51.4% | 69.9% | 46.2% → 62.9% |

## Design comparison

The main navigation retains illustrated faces, narrow type and the chequered launch flag. Focus and selection follow the owner's updated screenshot feedback. The garage uses the in-game vehicle, livery and wheels. Node and Terrain prioritise the editable map and expose tools in drawers in place of the large button banks in the prior captures. The archive pairs the original menu, Settings, Livery, Tuning and Builder concepts with game captures. Concept-only editing and upgrades remain future features.

## Verification and limits

The seven creative-layout runs covered 800 × 600, 1366 × 768, 1920 × 1080, 2560 × 1080, 720 × 1280, 1080 × 1920 and 1080 × 2340. Tests cover focus, touch targets, map gesture ownership, real navigation through both editors, Save As/Open/Drive/return, conflicts, track identity, undo, terrain/water, per-car appearance and read-only tuning. A separate rendered check exercised a legacy RYU-32 save using teal paint and stripes, then restarted with the same data directory and verified the matching cached image. Connected multiplayer captures use a local host and guest.

Godot 4.7.2 and software OpenGL rendered the gallery. Portrait checks simulate a phone. Hardware touch feel, mobile GPU frame time and physical gamepad operation still require device QA. Some offscreen runs report two resources in use during engine shutdown after successful assertions, also recorded in the previous review. No owner visual acceptance has been recorded for this pass.

The [verification log](verification.txt) records the Godot suites and measurements. Chromium 156 with WebGL2 reached Node Help and the editing canvas, Terrain setup and editing tools, Garage, Livery and Tuning using the game's visible controls. A separate run on the final local Web export opened Settings and Developer Graphics and checked their displayed content against the native captures. The first automation attempt mistook the Garage preset shortcut for arrival in the Livery Editor. The successful run verified the Livery-specific Signature Reset control before continuing to Tuning.
