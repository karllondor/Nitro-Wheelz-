# NITRO TRACK INTELLIGENCE LAB APK (Owner QA, #159)

Standalone Android diagnostic app: **Phase A TRACK ZONES LAB** + **Phase B EVENT INTELLIGENCE LAB** behind a start screen.
Read-only: no race, no physics, no judging, no saves, no records. Not a game release, not a production PASS.

| | |
|---|---|
| package | `com.karllondor.nitrowheelz.lab.nti` (separate from QA70 `com.karllondor.nitrowheelz.review.pr45` and STABLE `com.karllondor.nitrowheelz`) |
| launcher label | NTI LAB (in-app title NITRO TRACK INTELLIGENCE LAB) |
| versionName / versionCode | `0.1.70-lab-nti.1` / 1 (own sequence; raise for every new LAB build) |
| source | game/ tree of `b6fab50742adec8a67313c4ae13ca5080fd7f374` (on top of Gate B `0b3a2e6a73c090ca54deb908e8a6263c3b5973e9`) |
| build | `tools/track_intel/build_lab_apk.sh` (staging copy; `game/project.godot` and `game/export_presets.cfg` untouched) or workflow `NTI LAB APK` |

## Install
1. Download the APK from the delivery link in the #159 comment (GitHub Actions artifact `NTI-LAB-1-<sha>`; unzip it) and compare its SHA-256 with `SHA256SUMS`.
2. Open the APK on the phone, allow "install unknown apps" for the app you opened it with, install. It installs **next to** the game and QA70 (other package); nothing is overwritten.
3. Launcher: **NTI LAB** (yellow LAB band on the icon). Remove with a normal uninstall; the game's saves are untouched (the LAB writes none).
4. Signing: with the repository secret `NITRO_DEBUG_KEYSTORE_B64` the CI build uses the persistent debug key (later LAB builds update in place); without it a throw-away LAB key is used and an earlier NTI LAB must be uninstalled first. The APK-IDENTITY file names the real signer.

## Use
* Start screen: 1 TRACK ZONES LAB, 2 EVENT INTELLIGENCE LAB. **MENU** button or Android **BACK** returns; BACK on the start screen closes the app.
* One finger moves the map, two fingers zoom (and move). Touches that start on a panel never move the map.
* Event lab selectors: TRACK, CAR, EVENT TYPE (Practice / Club / Pro), DRIVING DIRECTION (Authored / Reversed), DRIFT PROFILE (SAFE / CONTENT / PRO, proposed, not validated), SCENERY, FIT MAP.
* Phone: top bar (track, event type, direction, one-line result) + bottom sheet tabs **LAYERS · LEGEND · CHECKS · SETUP · INFO**. Landscape: controls left, LAYERS / LEGEND / CHECKS right.
* Phone default SCENERY is off (lighter first load); SETUP → SCENERY turns terrain / props on. `MY TERRAIN / NODE TRACK` read this app's own storage: empty on a phone.

## Diagnostic layers (also in the app, tab LAYERS)
**SCORED, what the game judges**
* SCORED ZONES: OUTSIDE / CLIP / INIT / FLICK zones of the unchanged event layout generator, solid translucent fills, the only layer that scores points (Practice has none).
* GAME PAINT: the game's own road paint of those zones (visibility only). Must match SCORED ZONES.

**GEOMETRY ONLY, never scored**
* BANDS: five lateral bands Z1..Z5 (Phase A), a reference grid.
* EDGES: legal edges (hard / soft / virtual), distance ticks, crossing strands.
* KERBS: kerb strip on circuits.
* CANDIDATES: **geometric candidates**, dashed outlines of where a manoeuvre could fit from curvature alone (INIT, FLICK, OUTSIDE, CLIP, EXIT). Not scored, not validated. Compare with SCORED ZONES.
* FOOTPRINT: static top-down body outline of the selected car. No pose, no physics.

**REPORTS & LABELS, never scored**: VALIDATOR pins (FAIL / WARN / INFO; reports only), LABELS, LEGEND.
Trajectory, speed and angle readouts are NOT AVAILABLE (Phase C / D).

## Label fixes (owner-reported truncation)
Picker captions shortened (`WORKSHOP #29 · terrain road`), event buttons `PRACTICE / CLUB / PRO`, profile buttons `SAFE / CONTENT / PRO` under a captioned group, layer buttons sized for their text. `nti_lab_app_test.gd` measures every visible button and picker text against its width (portrait, five tabs, landscape, Phase A): no clipped text.

## Tests
`tools/track_intel/lab_app_test.sh <out>` stages the exact APK project and runs `nti_lab_app_test.gd` under a real display (xvfb): 70 checks (hub, BACK + double-BACK debounce, selectors, tracks, cars, label fit, layer explanations, SCORED vs CANDIDATE layers independent, synthetic touch tap / pan exactly once (no double pan from emulated mouse) / pinch, panel touches, Phase A lab) and writes the screenshots. `tools/track_intel/run_tests.sh`: NTI contract 399 + Phase B 519 checks + scope check. On-device: NOT RUN (no phone / emulator in the build host).
