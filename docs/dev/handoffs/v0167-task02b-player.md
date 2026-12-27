# Task 02B · Cinematic replay player

The paused player uses circular SVG controls, a larger orange Play/Pause button, a thin orange timeline, and compact speed and camera readouts. The seven main actions have accessible names. The camera selector opens a list of named shots within the paused strip. Back dismisses that list first. In manual mode, circular controls offer Cancel, Reset, clean photo preview and Apply.

Branch `feat/v0167-cinematic-replay`. Previous visual baseline `47cbedfd667b357d068e95c75e6a492340d97e63`. Initial player implementation `2e247d5076fc61344878a2e6693e304f15913b57`. The row alignment revision follows compact player commit `76cb3cbffed7c6e79c1bf3fba4caf89880f34e05`. This follow-up targets the existing draft and its original integration base. The requested configuration was Astra / High. The runtime identifies the agent as Codex, GPT-6 family. [Draft PR #118](https://github.com/karllondor/Nitro-Wheelz-/pull/118) · [Issue #114](https://github.com/karllondor/Nitro-Wheelz-/issues/114)

## Portrait comparison

Both frames show the same red Lada at 0:00 on OVAL, at 390×844 in the Linux export. The top 630 rows of the original and revised portrait PNGs match exactly. The player uses the project’s vector library and three original replay SVGs for rewind five, forward five and the manual-camera aperture.

| Before | After |
| --- | --- |
| <img src="v0167-task02-replay/portrait-paused.webp" width="245" alt="Original portrait controls with two rows of slanted text buttons"> | <img src="v0167-task02b-player/portrait-paused.webp" width="245" alt="Revised portrait controls with a circular orange Play button, compact readouts and a thin timeline"> |

The 12-second clip is a silent recording of 360 consecutive Godot framebuffer samples. It shows a scrub, both jumps, Play, the invisible camera switch, viewport pause, speed, shot selection, manual orbit, a clean photo, Apply, Save and resume. [Portrait demonstration](v0167-task02b-player/portrait-controls.mp4) · [Orange progress](v0167-task02b-player/portrait-progress.webp) · [Camera picker](v0167-task02b-player/portrait-camera-list.webp) · [Manual framing](v0167-task02b-player/portrait-manual.webp) · [Clean playback](v0167-task02b-player/portrait-clean.webp)

### Panel spacing

The paused panel is 155 design units high, with 16 units of horizontal padding and 16 units of clearance from the bottom safe edge. The Linux export measured 155.3 px in height at 360×800 and 168.3 px at 390×844. In native captures at this size the panel fill occupied 165 fully painted pixel rows in both the original player and the compact revision, compared with 186 after the first margin change. [Earlier margin comparison](v0167-task02b-player/panel-margins.webp)

Play/Pause and the two five-second jumps retain their full diameter and glyph size. Other buttons draw their face and focus ring at 90% of their touch target, with proportionally sized icons or labels. This also applies to camera choices and the manual editor. The previous comparison shows the taller and compact versions of the panel at 390×844. [Compare the compact controls](v0167-task02b-player/compact-controls.webp)

The upper row now sits closer to the timeline by 7 design units and the lower row by 9. At 390×844 the upper icons moved down 8 rendered pixels and the lower icons moved up 10. The visible clearance at the top and bottom is approximately 17 px. Both captures put the rail at the same screen coordinates. Buttons take taps on their full targets, and the uncovered space between them accepts scrubbing. The comparison shows the previous layout on the left and the revised layout on the right. [Compare the row spacing](v0167-task02b-player/balanced-rows.webp)

The two five-second arrows and the aperture symbol were drawn for the replay player. The rest come from the Nitro Wheelz SVG library bundled with the game. [Replay SVG sources](../../../game/scenes/replay/icons) · [Shared icon provenance](v0166-task01/icon-provenance.json)

## Camera review

On the original OVAL recording, both native versions kept the intended subject in frame and clear of geometry. A separate negative control put a 0.8 m portal mesh at the camera eye 1.022 s into the opening shot. This location sits between the original director’s three probes. With the original director the drone moved **17.90 m in one 1/30 s step**. The revised director chose Side / Orbit for the whole shot. Its largest step was **0.34 m**.

The director checks candidate shots at the recording cadence and uses the wheel or bumper as the visibility target for detail shots. It caches its decisions chronologically and prepares the following shot midway through the current one. The headless dummy renderer also returned identity transforms for unreadable foliage instances, causing three false camera switches in the original headless audit. Native and browser runs check rendered geometry. [Framing measurements and runtime excerpts](v0167-task02b-player/runtime.txt)

## Acceptance

Godot 4.7.2.stable.official.ed1daf0bf, Compatibility renderer. Native graphics ran on Debian 13, X11 and Mesa llvmpipe. The exported QA main scene loaded a binary take produced by the production driving test. The shared entry points were rehearsed in a disposable checkout using the original Task 09 adapter. [Original integration handoff](v0167-task02-cinematic-replay.md)

| Result | Check | Evidence |
| --- | --- | --- |
| PASS | Native Linux export, 360×800, 390×844 and 960×540 | Each size passed 96 assertions. They cover the visible icon margins, stable rail position, panel height, button states, asymmetric safe-area insets and taps where the rows meet the scrubber. The smallest circular button’s touch target measured 44.2 and 47.8 physical pixels at the two portrait sizes. The scrubber retained a 44-unit hit area around the 3-unit rail. |
| PASS | Chromium 156, WebGL2/SwiftShader | All 96 assertions passed. The browser returned to a live replay library after Back. |
| PASS | Actual control input | Named buttons, speed cycling, routed timeline seek, ±5 s, camera choice, manual gestures, Cancel, Apply, Save and Back passed. The time stayed frozen through the exit tween. Ten upper-left taps changed shots with the strip hidden. |
| PASS | AUTO over 60 s | The native and browser tests sampled 1,800 camera poses each. They found zero offscreen focal points, zero obstructed sightlines and zero unscheduled shot changes. The largest step inside an ordinary shot was 0.41 m and 1.29° or less. Shot lengths stayed within 3–5 s. |
| PASS | Recording, library and persistence | The open route and three-lap OVAL completed. Both finish types passed WATCH REPLAY → Back → RETRY with the adapter applied. Score and non-replay file bytes matched. The five-minute recording produced 9,001 poses and five impacts in 812,222 bytes. |
| PASS | Foundation and protected art | Nine Python tests and trusted-base hash/structure checks passed. |
| OPEN | Process shutdown | Some native Godot processes still reported retained resources or ObjectDB instances on exit, as in Task 02. These diagnostics were separate from the playback assertions. |
| NOT RUN | Hardware qualification | Physical phone, Android emulator, Windows runtime, physical GPU, controller and listening/latency checks. The portrait images are Linux captures at phone dimensions. |

## Playback frame time

Both commits played the same red Lada OVAL take in AUTO, GOLDEN HOUR, fixed LOW, 640×360 output. Each run discarded 30 rendered frames and timed the next 120 using wall-clock time. The order was before, after, after, before on the same Linux llvmpipe adapter. The two revised runs fell on opposite sides of the baseline FPS range. These runs do not establish a device performance improvement.

| Run | p50 ms | p95 ms | Mean FPS | RSS KiB |
| --- | ---: | ---: | ---: | ---: |
| Before | 51.746 | 69.563 | 18.78 | 507,432 |
| After | 50.132 | 65.702 | 19.55 | 495,944 |
| After | 63.295 | 87.969 | 15.04 | 496,308 |
| Before | 51.683 | 80.971 | 17.44 | 494,364 |

## Files and reproduction

The UI is in `game/scripts/replay/replay_controls.gd` with its UID and `replay_studio.gd`. Camera changes are in `replay_director.gd` and `replay_sightlines.gd`. The three SVGs and import metadata are in `game/scenes/replay/icons/`. Updated tests are `studio_test.gd`, `storage_test.gd` and `capture_montage.gd`. All remaining Task 02B changes are evidence and handoff files.

Run the recording and studio tests in a fresh data directory. The test presses Save, so each independent repetition should start with a fresh profile or a fresh copy of the recording fixture. To reproduce the exported Linux and Web checks, use the disposable-project export procedure from Task 02. The browser test prints `WEB RETURN replay library ready` once the library opens.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
export XDG_CONFIG_HOME="$(mktemp -d)"
export XDG_CACHE_HOME="$(mktemp -d)"
godot --headless --path game --editor --import
godot --headless --fixed-fps 60 --path game --script res://tests/replay/recording_test.gd
godot --headless --fixed-fps 60 --path game res://tests/replay/studio_test.tscn
XDG_DATA_HOME="$(mktemp -d)" godot --headless --fixed-fps 60 --path game --script res://tests/replay/storage_test.gd
REPLAY_CAPTURE_DIR="$(mktemp -d)" REPLAY_CONTROL_CLIP=1 godot --path game --fixed-fps 30 --resolution 390x844 --script res://tests/replay/capture_montage.gd
```

Task 09 still owns the production results and menu wiring. The follow-up changes only replay-owned code and evidence. [Adapter patch](v0167-task02-replay/task09-entry-points.patch)
