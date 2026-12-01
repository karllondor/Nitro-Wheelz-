# DEVELOPER mode (v0.1.32)

Main menu > **DEVELOPER**. Developer / test options are stored in `user://nitro_dev.cfg`, **apart from the player's
settings** (`user://nitro_settings.cfg`: volumes, accent colour, sound on/off). Builds up to v0.1.31 kept them in the
player file under `[developer]` / `[physics_dev]`; the first start of v0.1.32 moves them over and removes them from
the player file. None of these options is saved into tracks or race results.

| Option (button) | Values (default **bold**) | Effect | Where |
|---|---|---|---|
| CONTROLLER DIAGNOSTICS | screen | Live view of keyboard / gamepad / touch actions, dead zones and the logical inputs the car receives. | `scenes/dev/input_monitor.tscn` |
| BASELINE PHYSICS FOR ALL CARS | ON / **OFF** | ON: every car drives on the Lada baseline handling (the way back to the old behaviour); looks and engine sound still follow the chosen car. | `car_catalog.gd baseline_physics_forced()` |
| AUDIO DEBUG OVERLAY | ON / **OFF** | Race overlay with the synth state: engine layout, rpm, gear, load, misfires, tyre squeal, scrape, player mix. | `ui/audio_debug_overlay.gd` |
| VEGETATION WIND | **DEFAULT** (1.0) / HALF (0.5) / OFF (0.0) (tap cycles) | Issue #20: strength of the foliage sway of terrain-track vegetation (trees sway at most ~0.2 m at the crown; the roadside planting sways ~0.03 m since v0.1.34). OFF = nothing in the scenery moves, which tells a phone test wind from any other movement. Read when a terrain world is set up (reopen the track). | `terrain_scenery.gd set_wind()` |
| RETAINING WALLS | **ALL** / ESSENTIAL / OFF | On the next generated terrain load, ALL builds the validated CUT/FILL walls, ESSENTIAL keeps tall walls, and OFF grades the slopes without generated CUT/FILL walls. Bridges, piers, road barriers and cliff parapets still apply. | `terrain_world.gd` |
| RENDER QUALITY | **AUTO** / LOW / MEDIUM / HIGH / ULTRA and five LAB trials, plus STANDARD / SOFT / SOFT + 4096 / SOFT + 4096 HIGH PRECISION / HARD + 4096 | The profiles set sun filtering, range, MSAA and 3D resolution for the next race. AUTO starts at HIGH on native desktop, MEDIUM on Android and desktop browsers, and LOW on mobile browsers. It can step down when frames are slow. The five legacy choices keep their original indices and are available for A/B. | `race_environment.gd`, `render_quality.gd` |
| TREE SUN SHADOWS | **OFF** / ON | Issue #48: terrain-track trees cast real sun shadows (DAY, DAWN, GOLDEN HOUR) instead of the flat blob under each tree. Costs shadow-pass draw time. Applied when the next race starts. | `race_environment.gd bind()` |
| CAR FACTORY GLB CARS | **ON** / OFF | v0.1.34 (owner decision 2026-11-22, issue #22): ON = the Lada RED / WHITE and the RYU-32 are the Car Factory GLB models, also in the player garage and race (PAINT / WHEELS from `game/cars/car_factory_cosmetics.json`). OFF = the earlier procedural Lada / RYU-32 for comparison (E30 and the FLAME AI test car have no procedural model and stay GLB). Looks only: handling, sound, collisions, saves unchanged. Stored as `legacy_procedural_cars` (the old `factory_test_models` key is ignored). | `car_catalog.gd factory_test_models()` |
| (removed in v0.1.34) RYU-32 TEST LOOK | — | The RYU-32 stripes are now the PAINT preset "BLUE + STRIPES" in the garage (same GLB, livery on / off). | `car_cosmetics.gd` |
| ELEVATION PHYSICS ▶ GRADE FORCE | **0** / 25 / 50 / 75 / 100 % | Share of the gravity component along the road on terrain tracks (planar acceleration). 0 % = exactly the flat handling. Flat tracks never change. | `world/terrain/physics_dev.gd` |
| ELEVATION PHYSICS ▶ CAMERA PITCH | **ON** / OFF | Race cameras follow the road grade (visual). | same |
| ELEVATION PHYSICS ▶ BANKING / BODY ROLL | ON / **OFF** | Visual body roll from lateral acceleration (+ road cross-fall, 0 on level roads). | same |
| ELEVATION PHYSICS ▶ SUSPENSION (VISUAL) | ON / **OFF** | Visual heave / pitch from longitudinal acceleration. | same |
| ELEVATION PHYSICS ▶ GROUNDING | **SNAP** / SMOOTH | SNAP: car height = road height every tick; SMOOTH: damped follow (visual). | same |
| ELEVATION PHYSICS ▶ TELEMETRY OVERLAY | ON / **OFF** | Race readout of grade, pitch, roll, grounding, traction values. | `race.gd telemetry_text()` |
| DIAGNOSTIC OVERLAYS (v0.1.52, first row) | shows which overlays are ON; tap = **all OFF** | One switch for TOUCH DIAGNOSTICS, AUDIO DEBUG OVERLAY and ELEVATION > TELEMETRY. The touch overlay itself also has a **DIAG OFF ✕** button (top right, under the header) that switches it off where it is seen. | `boot.gd overlays_off()`, `touch_diagnostics.gd turn_off()` |
| TOUCH DIAGNOSTICS | ON / **OFF** | Overlay in the Track Builder and the race: every touch with its ID and **who takes it** (the top-most input-stopping control or SCENE), red outlines of all input-stopping hitboxes, the map area in green, the event order, FPS, frame / physics time, draw calls; Builder: stage, MOVE / DRAW, navigating, map rectangle, camera, last terrain generate / road-fit times, number of road fits and how many ran during a camera move (must stay 0); Race: the visual angle of each wheel vs the body (rear must read 0.0), steering, drift, speed. | `ui/touch_diagnostics.gd` |
| DRIFT LAYER ISOLATION | **OFF** / HIDE SMOKE / HIDE SKID / HIDE SHADOW / HIDE WHEELS (tap cycles) | Issue #16: hides ONE visual layer of the car in a race (tyre smoke, skid marks, contact shadow, rolling wheels) so a phone test can tell which layer draws a black shape on the first drift. Visual only; TOUCH DIAGNOSTICS prints `LAYER HIDDEN: ...` in the race. | `race.gd _apply_layer_isolation()` |
| RESET DEVELOPER DEFAULTS | action | Deletes `nitro_dev.cfg`: every option above back to its default. The player's settings stay. | `dev_settings.gd reset_defaults()` |
| EXPORT DEVELOPER PRESET | action | Writes `user://nitro_dev_preset_<date_time>.cfg` and copies the same text to the clipboard (paste it into a bug report). | `dev_settings.gd export_preset()` |
| AUDIO BENCHMARK | action | Synth cost per second of audio for the Lada I4 and the RYU-32 V8 on this device. | `boot.gd audio_benchmark()` |
| (info line) | — | Godot version and renderer of this build. | `boot.gd` |
| FOREST LAB | **CLASSIC** / ON | Issue #54: the eight new tree species on **TOUGE** routes only (other landscapes never change). Stored in `user://nitro_dev.cfg` `[forest_lab]`; saves, records and track files are untouched. | `world/forest_lab/*`, `terrain_scenery.gd` |
| FOREST DENSITY | LOW / **MEDIUM** / HIGH | Trees per area for FOREST LAB (about 0.8x / 1.4x / 2x of the CLASSIC count); costs triangles, see `docs/FOREST_LAB.md`. | `forest_lab_settings.gd` |
| TREE DESIGNER | screen | Look at, tune and save presets of the eight species (EDITED / COMPARE / GALLERY / STAND, orbit / pinch / fly camera). USE ON TOUGE selects a preset, STOCK GEOMETRY removes it. | `scenes/forest_lab_designer.tscn` |

## Proposed, NOT implemented yet

The owner's "Nitro Dev Lab" proposal — live handling sliders (steering response, front / rear grip, countersteer assist,
yaw damping, handbrake grip) with units, RESET per value and saved presets — is not in this build. The handling values
live in `game/cars/*.json` (`handling`), so such a panel can edit a developer copy of a profile without touching the
car files. Bugs (map panning, dead touch areas, wheel visuals) are fixed in code, never hidden behind sliders.

## v0.1.64 — One-race rendering LAB

DEVELOPER > RENDER QUALITY cycles through the existing profiles and five appended trial modes. Enable TOUCH DIAGNOSTICS, choose a trial, and enter a race. Restart within that race session retains the trial. Leaving and re-entering a race (or restarting the app) returns to AUTO unless a new trial is selected.

| Trial | Directional atlas submitted if eligible | Linear 3D scale | Requested AA |
|---|---:|---:|---|
| LAB 4096 | 4096 | 1.0 | MSAA 2x |
| LAB 8192 | 8192 | 1.0 | MSAA 2x |
| LAB 16384 | 16384 | 1.0 | MSAA 2x |
| LAB SS 150% | 4096 | 1.5 | MSAA 2x |
| LAB SS 200% | 4096 | 2.0 | MSAA 2x |

All use the same ULTRA lighting and per-camera blend rule. Large atlas and supersampling are deliberately not combined. Native Compatibility only, D16, identified non-software adapter, reported viewport bounds, RAM guard (6 GiB for larger atlas/SS, 16 GiB for desktop 16K); mobile 16K additionally needs independent GL allocation qualification of this combined policy. These guards do NOT prove allocation or available VRAM. SS remains inside 8.4 MP and render target side bounds; 1080x2400 at 200% exceeds the proposed budget. Failed selection reports a fallback and never claims the requested setting was observed. A fresh read of the developer config must prove AUTO was saved before allocation. NITRO_RENDER and touch diagnostics show requested/submitted atlas, actual viewport properties and fallback. Headless/browser trials are refused. Actual mobile GPU stability, motion and allocation still require real QA. Do not fabricate a qualification record.

### 01F A/B — SURFACE POLISH

ON (QA default) uses the 01F road grain, terrain tint and optional DAY kerb/concrete + Golden Hour palette. OFF restores the original material and palette calculation on the next race, without changing render quality, tree shadows, shadow blend policy or MSAA. Compare ON/OFF with the same scene, camera, profile and exposure. The software renderer measured a cost increase in 3/4 repeated views; hardware cost and visual acceptance remain pending. OFF is a comparison/fallback, not a guarantee of byte-identical frame time. The diagnostics report surface_polish. The option is a coordinator addition, not part of the original independent 01F result.
