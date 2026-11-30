# v0.1.63 Task 05 — Camera stability, CHASE CLOSE and tyre marks

## Task 05B runtime validation — 30 November 2026

Godot 4.7.2 runtime validation completed on `fix/v0163-camera-skid-lifecycle`, from verified remote head `105a7d442152d906632cf454c75055ea9ccd4e3b` and original v0.1.62 base `ff2926944f0d76a8df63368ef9394c743e6846b8`. The camera and ribbon implementations loaded and ran on the starting commit. Task 05B fixed three reproduced edge cases and retained the existing camera calibration and dark rubber shader.

- The Park plaza rendered 12 chords per corner while the ribbon surface check used 10. Matching the paved outline recovers a narrow strip of valid asphalt. A probe 40 mm inside the southwest corner now hits while the probe 40 mm outside misses.
- Entering pause breaks the live stroke immediately and preserves existing marks. A rapid pause/resume between physics ticks no longer connects the first resumed sample to the old stroke.
- The v0.1.62 engine stays paused while terrain is pending, including after a pause/resume input during the loading screen. When it becomes ready, playback follows the current race pause state. The same async loading test passed with Task 04's explicit activation API.

Platform was Debian 13 Linux x86_64 with Godot `4.7.2.stable.official.ed1daf0bf`. Each test used isolated XDG data, config and cache directories. Model and effort requested were GPT-6.2 Sol and High. Actual model, effort and token telemetry were unavailable.

### Runtime results

| Check | Result |
|---|---|
| Headless editor import | PASS, exit 0 and no parse or import errors |
| `task05_camera_skid_test` | PASS. Held-pose GAS/BRAKE in all three modes, input-driven forward/reverse/forward, landscape and portrait camera framing, Park paving and grass, straight and curved joins, road slope projection, handbrake input, teleport, pause and restart |
| `dynamic_camera_test` | PASS. Speed-dependent zoom, acceleration/braking smoothing, true-velocity lead, heading follow and usable in-frame car positions on Lada and RYU-32 |
| Camera preference with real input dispatch | PASS. Two camera actions selected CHASE CLOSE, then a second Godot process restored it from the same isolated XDG directory |
| `task05_camera_loading_test.tscn` | PASS with the v0.1.62 audio API and Task 04. Real async Fuji loads exercised a held pause and pause/resume before readiness |
| Driving and scoring | PASS. `driving_test`, `physics_modes_test`, `wall_body_test`, `drift_scoring_test`, `scoring_palette_test`, `event_workshop_test` |
| Park | PASS. `park_layout_test`, `park_site_test`, `park_stunt_test`, `park_damage_test`, `park_tutorial_test`, `park_navigation_test` |
| v0.1.62 audio | PASS. `garage_audio_test`, `engine_audio_test`, `audio_regression_test` |
| Multiplayer | PASS. `net_session_test`, `net_race_test`, `net_remote_view_test`, `multiplayer_lobby_test`, and all three `tools/test_net_rounds.py` invocations (default, `--park`, `--damage`) over loopback |
| Other scene regressions | PASS. `visual_identity_test`, `production_lighting_test`, `loading_screen_test`, `terrain_physics_test` |
| Python tests and protected art | PASS. 8 tests and `check_project.py --base-ref ff2926944f0d76a8df63368ef9394c743e6846b8` |
| Shared legacy regression cases | 2 integration failures described below. The full project suite has no pass verdict |

The driven camera trace used 120 Hz race updates with GAS, BRAKE and GAS. End-of-phase signed speeds were +10.98, −6.38 and +6.93 m/s in each mode. Maximum position and angular steps were 0.114 m and 0.031° for TOP-DOWN, 0.081 m and 0.246° for CHASE, and 0.080 m and 0.289° for CHASE CLOSE. A separate input run generated rubber with the handbrake while the driving model reported no scoring drift.

The focused test's 20,000 curved samples produced 19,999 mesh updates. CPU submission averaged **24.99 µs**, with a **2,122 µs** maximum in that run. The soak peaked at **15 chunks, 1,440 triangles and 288 rebuilt vertices per update**. It ended with 1,372 triangles. The soak cleanup and the race restart each removed all remaining chunks. This is a CPU wall-time sample around the immediate mesh rebuild. It excludes GPU draw time, projection queries and frame rate. Some Dummy-driver runs emitted an ObjectDB warning at shutdown, including the starting commit. A verbose focused run identified an `AudioStreamGeneratorPlayback` reference.

### Rendered comparison

All nine captures are 960×540 in the production race cameras at the DAY preset, using the cloud Xorg dummy display and OpenGL 4.5 Compatibility on Mesa 25.0.7 llvmpipe. Each track uses a fixed vehicle pose and the same scripted 45 m trail in all three modes. The trail runs through the race's handbrake audio/slip and mark recording path. The parked vehicle is partway along the trail so its foreground and distance are visible together. This setup isolates the rendering check from driver variation.

| Track | TOP-DOWN | CHASE | CHASE CLOSE |
|---|---|---|---|
| Nitro Wheelz Park, plaza arc | [Image](v0163-task05b-evidence/park-top-down.png) | [Image](v0163-task05b-evidence/park-chase.png) | [Image](v0163-task05b-evidence/park-chase-close.png) |
| Benchmark Oval, flat bend | [Image](v0163-task05b-evidence/flat-top-down.png) | [Image](v0163-task05b-evidence/flat-chase.png) | [Image](v0163-task05b-evidence/flat-chase-close.png) |
| Generated Touge, open route, +7.0% average grade | [Image](v0163-task05b-evidence/touge-top-down.png) | [Image](v0163-task05b-evidence/touge-chase.png) | [Image](v0163-task05b-evidence/touge-chase-close.png) |

Both ribbons stayed continuous across the five retained chunks in the nine views. The foreground strips followed the pavement without visible gaps, raised edges or clipping in the sampled views. The Touge marks stayed visible crossing the painted logo, and the distant marks narrowed with perspective. The near-road crop and matched hidden-mark renders showed dark cores and feathered edges. The approved 0.30 m width, 0.45 strength, 15% feather on each edge and dark tint remain in the production material. The existing chunk age multiplier ranges from 0.85 to 1.0. A light terrain discontinuity above the Touge bend appears in the hidden-mark control as well. [Feather comparison](v0163-task05b-evidence/flat-feather-detail.png)

The production recorder performed 100 mesh updates per track and retained 400 triangles in five chunks. The selected runtime logs include per-track CPU timings, the camera trace, integration output and negative-control failures. [Runtime logs](v0163-task05b-evidence/results.txt) The environment uses software rendering. Hardware GPU timing, Android and browser rendering, real handset controls and listening remain unverified. The grade sample covers one generated route and does not establish coverage of every crest, kerb edge or occlusion.

For reproduction, import first with Godot 4.7.2 and an isolated XDG profile. The capture uses the built-in Oval, Park and the `jp_touge` open-route generator with terrain seed `621727` and route seed `5`. On an active Xorg display, set `OUT_DIR` to a writable directory and `CONTROL=1` to save matched frames with marks hidden.

```sh
godot --headless --path game --editor --import
godot --headless --audio-driver Dummy --path game --script res://tests/task05_camera_skid_test.gd
godot --headless --audio-driver Dummy --path game --script res://tests/dynamic_camera_test.gd
godot --headless --audio-driver Dummy --path game res://tests/task05_camera_loading_test.tscn
LIBGL_ALWAYS_SOFTWARE=1 godot --path game --display-driver x11 --audio-driver Dummy \
  --rendering-driver opengl3 --resolution 960x540 --script res://tests/capture_task05b.gd
```

### Combined-branch checks and remaining integration work

- Task 04 at `f6d6b6808813268fc13920f603b28cd8f6c58cbf` was exercised with Task 05B in a disposable file overlay. Godot import, the focused camera/skid and async loading tests, `audio_lifecycle_test`, `audio_synth_golden_test`, `audio_regression_test` and `net_race_test` passed. The Fuji audio probe reported zero frames in an audible playback state during loading, then explicit activation once the terrain was ready. This measured the application's playback state under Dummy audio. Browser output, hardware listening and the complete v0.1.63 branch combination remain pending.
- `mobile_visual_test.gd` failed on the requested starting commit and the validated tree because its second toggle expects TOP-DOWN. Update the shared test to assert the full CHASE → CHASE CLOSE → TOP-DOWN cycle and keep the existing vehicle and touch assertions.
- `qa_hotfix_test.gd` emitted a script error in `qa_hotfix_checks.gd` when it tried to access the retired `skid_segments` field. Its later PASS line skipped the retry check, so this run is a failure. Update the shared retry fixture to seed real ribbons, verify 0.30 m width, 0.45 strength, shader core 0.70, and assert zero ribbon triangles and mesh children after DRIVE AGAIN. Preserve its score and paint reset assertions.
- `production_lighting_test.gd` passed but has a binary toggle before its overhead shadow assertions. Use `set_camera_mode(1,false)` for the chase stage and `set_camera_mode(0,false)` for overhead in the integrated test. Use explicit mode selection in older capture scripts that alternate views. Register the two Task 05 runtime tests in the shared runner after reconciling the combined branch.
- Rerun camera input and preference tests with Task 02 desktop controls. Repeat the capture matrix and road-edge/paint checks with the rendering and environment branches integrated. Shared tests, audio internals, terrain and release metadata were outside this task's file ownership.

## Task 05 source handoff at `105a7d4`

The following notes describe source work and verification as of the Task 05 starting commit. See the Task 05B section above for current runtime results.
**Status: SOURCE CANDIDATE PUSHED — STATIC CHECKS PASS, RUNTIME VALIDATION BLOCKED. Do not promote as QA PASS.**

- Model: GPT-6.2. Requested effort: High; actual runtime effort/usage telemetry unavailable.
- Base: `qa-channel` @ `ff2926944f0d76a8df63368ef9394c743e6846b8` (v0.1.62), verified from GitHub at start.
- Branch: `fix/v0163-camera-skid-lifecycle`.
- Issue: #47, claim comment 7287114295. Owner explicitly authorized Task 05.
- Environment: GitHub connector and isolated Linux container; no local repository checkout, Godot executable, GDScript parser or direct GitHub network access from container (git ls-remote DNS resolution failed). No subagents, exports, PRs, merges or version changes.
- Repository instructions, issue #47, Task 04 handoff and actual API, base road geometry, Park site geometry, camera tests and currently visible open PR/issue metadata inspected. Task 02/03/04 branch comparisons inspected; none of those compared heads changed race.gd. Task 03 owns road/paint and Task 02 owns UI; integration must still recheck current heads.

## 1. Camera

Confirmed in base source, not independently reproduced on device: chase look-ahead hard switches 8 m to 2 m when signed forward speed crosses -0.3 m/s; heading weighting also changes abruptly at signed speed 2 and absolute speed 5 m/s. Chase position is damped, but the old look-at applies orientation immediately. These are plausible causes of the observed snap, not a verified explanation of every owner recording.

- Replace hard reverse look target with continuous smoothstep across 0.5–4.0 m/s reverse motion.
- Smooth heading contribution across 2–5 m/s signed and 5–8 m/s absolute motion; use angular interpolation instead of normalizing a potentially zero antipodal lerp. Smooth chase orientation separately (8/s exponential).
- Preserve original top-down zoom calibration, drone offsets and ordinary CHASE distance 13.5–19 m, height 7–9.5 m, FOV 75.5–83.5 degrees.
- CHASE CLOSE is a third mode using the same chase Camera3D, not an additional render camera. Candidate calibration: distance 9.5–14 m, height 5.5–7.5 m, FOV 69–77 degrees, 75% ordinary chase look distance. Occlusion query uses current rig, with 8 m minimum close obstruction candidate distance versus 12 m for ordinary CHASE. Both chase modes keep the existing widest-FOV shadow fit.
- Camera preference stored separately in `user://nitro_camera.cfg`, default TOP-DOWN, range clamped. Actual camera button and keyboard/controller action persist; programmatic toggles default to non-persisting. Reset/pause do not overwrite the selected mode.
- Public UI integration: `race.CAMERA_NAMES`, `race.camera_mode` (0 TOP-DOWN, 1 CHASE, 2 CHASE CLOSE), `race.set_camera_mode(index, persist=true)`; `_on_camera_requested()` cycles and persists. Both existing touch and desktop camera_requested signals are wired. Existing HUD mode property receives label; no HUD/boot/pause layout modified. Task 02 may expose a direct selector or tooltip without changing race internals.
- Safety clearance against terrain/buildings remains; those emergency clearance clamps can still cause abrupt motion near geometry. Portrait/landscape composition, near-wall and high-angle drift framing require actual capture and tuning.

## 2. Tyre marks

Base marks were independent transparent rectangles, using a single car-centre height per segment, gated by `model.is_drifting()`; each addition rebuilt all 700 retained rectangles. New `tyre_mark_ribbons.gd` uses shared cross-sections: the end edge of one quad is the identical start edge of the next, including chunk boundaries. This removes independent-rectangle seams as a construction defect. Sharp reversals/cusps reseed instead of folding the strip; normal tight bends and self-crossing trails still need visual verification.

- Width 0.30 m (0.15 m each side); dark rubber tint unchanged; strength 0.45; shader core 0.70 gives 15% feather width on each side.
- Sample the exact two asphalt triangles per road segment using projected barycentrics; each edge vertex gets its own height and upward geometric normal. Search around the already sampled road index, with fallback nearest segment query. Reject vertices outside road. No terrain generation changes.
- Asphalt is at road datum +0.05 m, Club/Pro paint at +0.081 m. Candidate mark datum +0.095 m (45 mm above asphalt, 14 mm above zone paint). This is an engineering choice to avoid z-fighting and paint burial. Steep crests, near-grazing chase views and kerb edges need visual QA; endpoints are projected, not a full triangle-clipped decal.
- Park plaza uses the rendered rounded pad outline; Park 2 technical loop, access roads, parking and stunt paving use the actual Site asphalt mesh triangles indexed in 12 m cells once at setup. No marks on grass, airborne cars or ramp decks. Site asphalt has its own height; use same 45 mm lift above actual paving.
- Per-physics-tick eligibility and discontinuity check; no connection across loss of slip, collisions, pause/freeze, reset, or implausible movement. Park recovery's existing had_skid signal remains supported. Both solo and shared Park paths record; circuit and solo Park restart clear all marks, shared Park local recover action also clears local marks. No remote tyre replication added.
- Sampling is distance/time adaptive (0.40 m or at least 0.15 m after 0.05 s); very small wheel movement is ignored and individual wheel jumps >2 m reseed. Slip at zero meaningful movement (below 0.25 m/s) produces no line.
- Each chunk has 24 paired wheel samples; cap 15 chunks. Completed chunks never rebuild, old chunks evicted on rollover, opacity ages 0.85–1.0 per chunk. Age updates occur only on rollover. No wall-clock fade added; marks persist until evicted or reset, as on base. At high sample cadence retention duration is shorter than the old ~26 s, an explicit trade-off for smooth geometry and bounded work. Owner should assess persistence in long Park donuts; retune chunk capacity only after real GPU profiling.

## 3. Audio contract

Verified Task 04 source at `f6d6b6808813268fc13920f603b28cd8f6c58cbf`: `auto_activate`, `activate()`, and `is_tyre_slipping(threshold=SLIP_MARK_THRESHOLD)` are present. The latter reads the slip last published by drive_tick. Task 05 calls it only after drive_tick; scoring remains independent. On unmerged base, the fallback is the exact same slip formula: clamp((abs(angle)-8)/30), handbrake >0.45 and speed >10 km/h supplies at least 0.6, threshold 2/30. The base driving model zeroes angle in reverse, so visual/audio use the same available signal rather than invent a reverse-slip physics model.

Race sets auto_activate=false before add_child when Task 04 API exists, then calls activate immediately after optional terrain await and before multiplayer report_scene_ready. On the pinned old audio version only, pause_audio(true) immediately after add_child and pause_audio(false) at the same completion point provide compatibility; this old player is instantiated early but is held silent while loading. Runtime audio lifecycle, audible start and browser gaps NOT RUN. No audio implementation or project audio setting changed, no Task 04 branch merge.

## 4. Verification and performance

**Executed in connector: 20 source/numerical checks PASS after correcting two verification-harness issues (top-level comment attribution in function comparison and numerical road sample that needed both asphalt triangles).** This is not GDScript execution.

- Changed-function allowlist confined to camera, skid, and audio lifecycle hooks. Base _drift_scoring, _lap_logic, _elevation_tick, _read_lamps, refresh_road_lighting, _toggle_pause and _show_results bodies unchanged; physics step and scoring call statements unchanged.
- Task 04 actual API names and activation ordering checked; shared slip read follows drive_tick.
- Shader 0.70 core, 0.45 strength, 0.15 half-width and tint checked.
- Active-only mesh rebuild, fixed chunk cap, Park site geometry cache and exact road triangles checked.
- Numerical mirror, not engine: old look target differs 6 m across signed speeds -0.29/-0.31 m/s; new target differs 0 m. Handbrake 20 km/h/angle 0/0.8 -> 0.6 slip; 5 km/h -> 0.0; angle 10 degrees -> 2/30. Sloped synthetic 2 m rise per 10 m yields mark y=1.095 at mid-segment, including diagonal seam; outside point rejected.
- Analytical work bound: old 700 rectangles * 6 = 4200 submitted vertices per full-history rebuild; new 24 pairs * 12 = 288 per active rebuild maximum (93.14% lower worst-case vertex submissions **per update**, not frame-time or FPS). Total retained geometry 1440 triangles (base 1400), up to 15 chunk draw calls versus old one. Higher sampling frequency and extra draw calls may offset some gain on Web/mobile. Park geometry cache consumes bounded map-size memory, not growing with session time.
- Actual mesh submission instrumentation: update_count, update_usec_total, update_usec_max, last_rebuilt_vertices, triangle_count(); test prints measured mean/max microseconds when run. No actual Godot CPU/GPU time, memory soak or device FPS obtained in this environment.
- No before/after visual captures available; no claim of visual acceptance.

### Focused test commands (NOT RUN)

From repository root, with pinned Godot 4.7.2 and isolated test user data:

```sh
godot --headless --path game --editor --import
godot --headless --audio-driver Dummy --path game --script res://tests/task05_camera_skid_test.gd
godot --headless --audio-driver Dummy --path game --script res://tests/dynamic_camera_test.gd
```

New dedicated test covers stationary held-pose GAS/BRAKE, actual signed-speed threshold variation, three modes, close distance, preference round trip, requested landscape/portrait, Park site road/grass, exact slope height/normal, seam reuse, width, discontinuity, 2000 sample chunk stress with timing, handbrake activation, pause and restart. It has NOT been parsed or executed by Godot here. The held-pose input test isolates camera logic, not real vehicle dynamics. Owner physical input reproduction is still required. Existing dynamic_camera_test uses explicit non-persisted camera selection to avoid two-mode assumptions. Integrator: add task05_camera_skid_test to tools/run_godot_checks.sh after reconciling the other task branches; this shared file is deliberately untouched. Existing production_lighting_test.gd also has binary camera assumptions: replace its initial toggle and chase selection with race.set_camera_mode(1,false), and its toggle before overhead cascade checks with race.set_camera_mode(0,false). This unrelated test file remains untouched under Task 05 ownership. Run it once after integration.

| Test / evidence | Status |
|---|---|
| Repository file scope, source review, numerical checks | PASS (source only) |
| Godot import / parsing / new focused runtime test | NOT RUN |
| Existing dynamic camera, audio, driving, scoring, lighting, net tests | NOT RUN |
| Before/after actual camera recording and visual marks | NOT RUN |
| Android, Web, Linux, Windows acceptance and long Park soak | NOT RUN |
| Full project/protected-art gate, full CI | NOT RUN |
| Build/export, PR, merge | Deliberately not performed |

## 5. Source commits and next action

- bf8ce4d14d29f9ed8e272aadb8022152a572d345 — camera source candidate.
- ab0eb177e1fe5484999a95000c8fee22c0371a21 — joined ribbon geometry/shader/audio bridge.
- 5f5c6a1a3c979d5b68189a89d96b794d3faba28a — Park surface cache, preference helpers and existing camera test adaptation.
- 4619750bb7e3419ec8118583bf6976776f7a0605 — new focused regression script.
- 53d84de3c306eb5fcca3bcfa9c9e8d3ca076f6da — persist only user camera cycling.
- Handoff commit follows; use branch HEAD for final checkout.

Changed files: race.gd, tyre_mark_ribbons.gd, skid_marks.gdshader, dynamic_camera_test.gd, task05_camera_skid_test.gd, this handoff. Shared CHANGELOG/HANDOFF/QA_MATRIX and runner not changed (task-specific ownership); integration lead records actual results. No approved reference art files, physics, score rules, HUD layout, boot, terrain, lamps, audio internals or version metadata edited.

**Next safe action:** In a real Godot 4.7.2 development checkout of this branch, import and run the two focused tests first, fix any parse/runtime errors, then verify with Task 04 and other task heads. Record real phone/browser chase and skid A/B, monitor CPU/GPU stats during long Park and terrain circuit sessions. Only after these tests should this be called code-ready or owner-QA-ready. Do not merge directly to qa-channel/main. Session usage/token data unavailable.
