# Task 02B · Local shadows, bridge materials and portrait HUD

Task 02B uses the accepted Task 01 commit `047dead82049be010bf8eea6c65cccc12dccdc68` on `fix/v0166-shadows-hud`. The QA ancestor is `ce52eaf731a85e5511ee482bdd9322af03cee2d7`. The production code was last changed at `9c26af83ecf2fcfe7c7fd1645185efde1c798de8`. The evidence directory contains the fixture inputs, native comparison images and per-pose measurements. In each bridge or HUD pair the accepted base is on the left and the candidate is on the right. In the caster controls the left view has the selected caster disabled and the right view has it enabled. [PR #106](https://github.com/karllondor/Nitro-Wheelz-/pull/106) · [Owner acceptance](https://github.com/karllondor/Nitro-Wheelz-/issues/26#issuecomment-7386042738) · [Visual reference](https://github.com/karllondor/Nitro-Wheelz-/tree/249eca36794e77af8a591800c3b6528a5280ba67/docs/design/v0166-visual-polish)

## Bridge reproduction and correction

The original handset seed and coordinates were unavailable. On the seed-1 Touge Club route the car sits 315.379 m from the start at X/Z (250.6524, −288.4326), 17.7525 m above the lower terrain. The stock barriers and RYU independently project through the open deck. With the camera stationary, toggling only the barriers removes the narrow bands. Toggling only the vehicle caster removes its separate silhouette. Restoring the flags reproduces the original frame. The second fixture places the same route plan on Ojców terrain with solver-generated heights. Its masonry bridge station is 417.720 m at (196.7021, −217.9767), with 9.8571 m clearance. [Touge Day](v0166-task02b-evidence/touge/top-down-day.webp) · [Ojców Day](v0166-task02b-evidence/ojcow/top-down-day.webp)

Each class-4 bridge run uses its existing slab, piers or arch barrel as a locally bounded, double-sided caster. The structural deck closes 20 cm below the road. A first rendered trial using only the original soffit showed narrow self-shadow bands underneath at Golden Hour. Closing the cross-section removed them. Adjacent retaining and cliff walls remain in the non-casting batch. The driving surface continues to receive directional light. Rural bridges use concrete slab texture inside the span and its immediate transition segments. The shoulder follows the structural lip, 1.2 m in Japan and 1.0 m on masonry. The road centreline, sampled heights, barriers, collisions, water and bridge clearances keep their production inputs. [Touge underside](v0166-task02b-evidence/touge/lower-stock.webp) · [Ojców underside](v0166-task02b-evidence/ojcow/lower-stock.webp)

## Environment caster policy

| Geometry | Effective daytime setting | Scope |
| --- | --- | --- |
| Terrain, horizon, flat road, shoulders, paint and zones | OFF for the cast pass | Lit road, kerbs, markings, drift zones, shoulder and ground can receive a shadow. |
| Bridge | DOUBLE_SIDED | One visible structural mesh per run. Retaining walls are OFF. |
| Barrier and RYU | ON for solid barriers and wheels, SHADOWS_ONLY for the RYU body proxy | The factory body mesh and barrier advertising remain OFF. |
| Major trees | ON when the existing tree-shadow option is enabled | Daylight uses the existing directional caster. The production fallback retains contact quads. |
| Low planting, roadside stones and ordinary boulders | OFF | Diagnostic toggles measure the cost of casting an existing roadside batch. |
| Tall limestone pillars | ON | Only the existing pillar variant in the relevant terrain chunks participates. |
| City blocks | OFF | The city retains its existing facade treatment and local contact art. |
| Venue | DOUBLE_SIDED for substantial structures | Pit garages, tower, cabin, grandstand, gantry, start lights and open-route end structures cast. Venue paving, bay markings and small decorations remain in the non-casting mesh. |

At Night the directional sun stops casting. Day, Dawn and Golden Hour retain their production angles of 45°, 25° and 30°. Profile and preset census data records the actual flags separately from directional light state. The viewport’s shadow primitives and matched framebuffer differences check the rendered effect. [Projection controls](v0166-task02b-evidence/projection-controls.csv) · [Caster costs](v0166-task02b-evidence/isolated-cost.csv)

## Portrait HUD

The digital backing now spans 35% of the safe width and retains its 13.4% height. The content moves left inside the safe area while the backing can bleed to the screen edge. Speed and drift text keep the old content width and heights, and the RPM bar uses the same height fraction, redline source and gradient. The track name occupies the upper left with a measured single-line ellipsis. LAP and its fraction use the left column beneath it. Both previous fraction font sizes are preserved for event and non-event races. The timer moves to the top of the middle column, leaving the area below it clear. The points block, thresholds and progress line shift ten pixels left and five down at 691 px safe width. A centred cutout can consume a small amount of label padding. The numeric score stays right-aligned. The bank caption and event microtext leave the portrait draw path. Gameplay continues to supply event, standings-related LAN status, countdown and score data through the existing interfaces. Task 01 continues to supply the icon registry. [Three-digit speed](v0166-task02b-evidence/hud/691-123.webp) · [Reverse](v0166-task02b-evidence/hud/390--18.webp) · [LAN countdown](v0166-task02b-evidence/hud/14-countdown.webp)

## Reproduction

Use Godot 4.7.2-stable `ed1daf0bf`, GL Compatibility and an isolated user-data/config directory. The capture host was Linux x86-64 with Mesa 25.0.7 llvmpipe, a 540 × 900 native window and 18,882,637,824 bytes of reported host RAM. This session exposed Codex in the GPT-6 family. The precise model variant and reasoning setting were unavailable.

Import the corresponding revision with `godot --headless --path game --import`. Run the commands below from each checkout on a rendering display. Use the candidate capture script by absolute path on the accepted base. Point FIXTURE at the candidate evidence directory. Set a fresh output directory for each run. The default measures 24 frame intervals after warmup, without synchronous image readbacks inside the measurement loop. MOTION=1 samples four consecutive poses at 12 Hz from a 10 m/s entry speed, with 240 Hz model steps. AUDIT=1 is a candidate-only experiment on existing mesh batches. CITY=1 checks the same route plan on a generated city.

```sh
export FIXTURE=/absolute/path/to/v0166-task02b-evidence/fixtures/touge-route.json
export OUT_DIR=/absolute/path/to/new-output
export REVISION="$(git rev-parse HEAD)"
godot --path game --rendering-driver opengl3 --audio-driver Dummy --resolution 540x900 \
  --script /absolute/path/to/game/tests/task02b_bridge_capture.gd
```

Repeat with ojcow-route.json. Run the HUD state, layout and loopback LAN scripts on a rendering display with `NW_PROFILE=mobile`, `OUT_DIR`, and `-- --digital-meter`. The long-title test is `game/tests/task02b_hud_capture.gd`. Run the shipped receiver test at its required 960 × 540 landscape resolution. A portrait invocation sampled outside the image and failed. The landscape run independently checked the eleven intended receiver points. [Measurements](v0166-task02b-evidence/performance.csv) · [Pixel checks](v0166-task02b-evidence/pixel-checks.csv)

## Measurements and regression checks

The figures below are medians across the nine stationary camera and daylight combinations at each bridge. Each cell lists the accepted base followed by Task 02B. Frame times are wall-clock measurements on a shared software-rendering host. The Touge median frame time increased 6.8% and Ojców increased 0.6%. The runs do not establish handset frame rate or frame pacing.

| Site | FPS | Frame p50, ms | Frame p95, ms | Visible draws | Shadow primitives | Godot-tracked video bytes |
| --- | --- | --- | --- | --- | --- | --- |
| Touge | 3.40 → 3.17 | 293.14 → 312.98 | 309.48 → 342.36 | 79 → 83 | 50,836 → 52,196 | 75,663,090 → 76,728,225 |
| Ojców | 2.93 → 2.92 | 340.51 → 342.53 | 365.80 → 371.80 | 119 → 127 | 63,482 → 70,458 | 77,207,622 → 78,289,029 |

With the camera and other geometry fixed, enabling the bridges added 1,360 shadow primitives on Touge and 6,240 on Ojców. The venue added 340 and 520 respectively. The Ojców pillar batch added 184. Enabling a single existing roadside planting batch added 6,440 and 11,888 respectively, and roadside stones added 1,776 and 1,968. These measurements informed the decision to leave the low batches excluded. Mesa returned zero for the dedicated shadow draw counter even where shadow primitives and framebuffer pixels changed. Godot’s video-memory counter excludes the directional atlas. [Garage and paddock](v0166-task02b-evidence/controls/high-touge-paddock.webp) · [Start lights](v0166-task02b-evidence/controls/high-touge-start-lights.webp) · [Limestone pillars](v0166-task02b-evidence/controls/high-ojcow-rocks-pillar.webp) · [City block diagnostic](v0166-task02b-evidence/controls/high-city-block.webp)

The baseline and candidate requested and submitted a 4096 px atlas in every fixed HIGH comparison. The backend did not expose its allocated texture size. LOW requested/submitted 2048, MEDIUM and HIGH 4096, and AUTO initially resolved to HIGH with adaptation active. ULTRA requested 8192 and submitted the qualified 4096 fallback. The raw per-preset reports include the active profile, sun angle and shadow bounds. Native animations contain four matched frames each. [Touge chase at dawn](v0166-task02b-evidence/touge/chase-dawn-motion.webp) · [Ojców close chase at Golden Hour](v0166-task02b-evidence/ojcow/chase-close-golden-hour-motion.webp) · [Raw measurements](v0166-task02b-evidence/data)

| Regression check | Result |
| --- | --- |
| Bridge pose and image verification | PASS. All 18 stationary and 72 moving camera poses match the accepted base. In Touge DAY, the roof and asphalt control regions match byte for byte. Mean ground luminance fell from 98.52 to 32.35 on a 0–255 scale. Every stock lower view reproduced after restoring the vehicle and barriers. |
| Effective bridge and venue casting | PASS. Both structures produced pixel differences in daylight and identical restored frames in all six profile/site runs. Their NIGHT on/off controls matched. The diagnostic city batch is OFF in production. Forcing it ON added 5,460 shadow primitives and changed 3,867 pixels by at least ten levels on one RGB channel. |
| Terrain, shoulders and original vehicle shadows | PASS. The terrain suite covers all eight archetypes and venue sizes. The two rural bridge fixtures enforce the classified concrete vertex count and the adjacent dirt material. Eleven receiver samples darkened under the shadow. The RYU wheel-arch ray test retained physical clearance. |
| HUD and inputs | PASS. The live contract passed 15 layouts. All 55 mobile input transitions and their hit rectangles matched the base across five portrait sizes. The five desktop sizes and one Web-profile layout also matched on native Linux. All thirteen race/Park captures agreed on lap-independent gameplay telemetry including time, camera, speed, banked points, chain and RPM. Two score-flight animation timestamps varied with frame timing. |
| Loopback LAN | PASS. Two local ENet peers completed countdown, driving after GO and a shared restart. An earlier successful run reported four ObjectDB instances and two resources during shutdown. The final run exited cleanly. |
| Hardware and owner site | NOT RUN. Physical Android/GPU frame pacing, on-device touch, two-device LAN and the owner's exact bridge coordinates require external hardware or the original route. Web export is disabled. |

Production paths are the bridge/shoulder builder in `game/scripts/world/drift_track.gd`, structure and scenery generation in `game/scripts/world/terrain/`, and the portrait layout and paint paths in `game/scripts/ui/{hud_style,race_hud}.gd`. Regression changes are in `game/tests/{terrain_scenery_test,ui_v2_hud_contract}.gd` and the two Task 02B capture scripts. The bounded comparisons use the existing game textures, fonts and Task 01 icons. Source commits for caster, material and HUD start at `90f10cf`, `12c8482` and `292373a`. The final test fix before the evidence commit is `cbf8bb1c92cddfd40f8a168d6a88dec352c48a3c`. The PR records the full evidence commit SHA and its Foundation, Godot, Android and desktop checks. [Exact-head checks](https://github.com/karllondor/Nitro-Wheelz-/pull/106/checks) · [Selected runtime log lines](v0166-task02b-evidence/regression.txt)

To verify raw captures with Python and Pillow, run the command below. Supply an additional `--audit` argument per profile/site run.

```sh
python3 docs/dev/handoffs/v0166-task02b-evidence/check_captures.py \
  --before /absolute/path/to/base-runs --after /absolute/path/to/candidate-runs \
  --audit /absolute/path/to/high-touge --audit /absolute/path/to/high-ojcow
```
