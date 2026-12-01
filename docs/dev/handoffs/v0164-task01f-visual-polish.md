# Task 01F · Visual polish

The production asphalt now shows a subdued metre-scale variation and a finer mineral grain up close. The surface brightens enough for the dark tyre ribbons to stand out through the bend. On both circuits the grass shifts toward sage, so the scoring colours and kerbs draw the eye in daylight. The coordinator patch additionally reserves daylight highlight headroom for white kerbs and concrete and softens the orange cast at Golden Hour.

![Native race crops from the dispatched base, production shaders and optional palette](v0164-task01f-evidence/surface-comparison.webp)

[Full-resolution before/after gallery, four motion sequences and reproduction](v0164-task01f-evidence/README.md) · [Optional palette patch](../integration/task01f-visual-hook.patch)

| Provenance | Record |
| --- | --- |
| Base and PR target | `86dc2808a9ccbd42da15fe44e669983481448b96` on `integration/v0164-rendering-qa` |
| Work branch | `feat/v0164-task01f-visual-polish` |
| Tested implementation | `52545e4c6c8b8e74e7591f9b4a8981846c98be34` |
| Agent | Codex, GPT-6, one agent. The runtime did not expose a more specific served model ID or reasoning-effort setting. |
| Display | Godot 4.7.2.stable.official.ed1daf0bf, Debian 13, Xorg, OpenGL Compatibility, Mesa 25.0.7 llvmpipe. Hardware GPU and physical phone tests are open. |
| Reference | Inspected the eight owner stills and Drift It reference at `f019c4b`; all ten entries including the contact sheet passed their recorded SHA-256 check. The owner views show the road, rubber, event colours and kerbs together at phone scale. [Owner bundle](https://github.com/karllondor/Nitro-Wheelz-/tree/f019c4b946312e0bccbe77f596c00ad1be8fff17/docs/dev/owner-qa/evidence/v0.1.63-2026-12-01) |

## Materials and lighting

- **Asphalt.** The 256 px source has RGB standard deviations of 0.75, 0.97 and 0.98 on a 0–255 scale. The road shader retains its anisotropic pavement sample and its world UVs. Two continuous noise fields add aggregate at 1 m and 19 cm spacing in the 7 m tile. The pixel footprint fades both bands toward their mean as they recede. A brighter, slightly cooler binder lifts the road out of the black rubber. The shader still samples just one texture. There are no new texture assets.
- **Scoring paint and rubber.** Drift zones and centre dashes share the road shader and sample white. The surface treatment has zero weight there. The existing slope normals, receiver lighting function, paint lift and tyre ribbon geometry remain in use. In the fixed Fuji scoring-paint region every RGB pixel matched across revisions in all four presets. [Native crop measurements](v0164-task01f-evidence/matched/surfaces.csv)
- **Environmental colour.** Both generated race environments use `terrain_ground.gdshader`. Its new tint targets green-dominant terrain before the city, rock and snow finishing steps. The sampled Fuji DAY grass went from mean RGB 160/230/98 to 153/180/126. Existing terrain detail and shadows still modulate it. `park_verge.gdshader` serves the training plaza and `pavement_paint.gdshader` draws its approved logo. Neither supplies the circuit terrain or event markings. The source asphalt, slab texture, logos and art registry are intact.
- **Kerbs, concrete and sky light.** The base binds the kerbs and barrier walls as standard lit materials in the coordinator-owned environment script. The optional patch applies the daylight tint to those live material instances and restores their original albedo on preset changes. Golden Hour uses a less orange key and cooler ambient fill with the original sun angles and energies. The patch applies cleanly to the pinned base and was rendered in a separate copy. All eight DAWN and NIGHT optional stills exactly match the shader-only frames. [Patch](../integration/task01f-visual-hook.patch) · [Optional race captures](v0164-task01f-evidence/optional/)

## What the captures establish

| Check | Outcome |
| --- | --- |
| Matched race rendering | **PASS**. Sixteen matched pairs across Fuji and Touge, both driving cameras and all four presets. The harness recorded equal car and camera poses, lens settings, lamp bits, sun rotations and per-camera blend flags. Four 12-pose Golden Hour sequences cover 3.85 m each. |
| Road detail in motion | **PASS** for the sampled sequence. In the Fuji CHASE asphalt crop, mean absolute detail around a 2 px Gaussian blur rose from 0.14 to 0.59 display levels in DAY. At Golden Hour the 95th-percentile adjacent-pose luminance change was 3.72/255 in the CHASE motion crop and at most 4.70/255 across the four measured road regions. This includes the intended movement of the grain. [Motion measurements](v0164-task01f-evidence/matched/motion.csv) |
| 01B sun receivers | **PASS**, all 11 probes on the base, branch and optional preview. The drift-zone clear/shadow means were 0.862/0.330 on all three. The centre dash was 1.000/0.468. The branch asphalt was 0.329/0.112. In the optional DAY treatment both white kerbs went from 1.000/0.399 to 0.945/0.325, and the wall top from 0.781/0.264 to 0.731/0.247. [Receiver images](v0164-task01f-evidence/matched/shadow-receivers.webp) · [Optional receiver log](v0164-task01f-evidence/data/optional-receivers.log) |
| NIGHT beams | **PASS** for centred road visibility. Across the four centred views the mean beam gain on the same lit pixels increased by 2.8–6.4%, and coverage above the 4/255 threshold grew in every view. At the kerb station the beam also strikes the darker grass. The whole-image mean gain there fell by 0.15–0.53 display levels on the fixed mask, with up to 0.9% fewer pixels above threshold. [Lane test](v0164-task01f-evidence/lane/headlights.csv) · [Kerb test](v0164-task01f-evidence/matched/headlights.csv) |
| Submissions | **PASS**. Visible draw calls (41–235), visible/shadow primitive counts and reported texture memory matched in all 16 views. The driver reported zero separate shadow draw calls, including views with nonzero shadow primitives. [Per-view cost](v0164-task01f-evidence/matched/cost.csv) |

## Cost and verification

The first 20-frame pass put the median of the 16 per-view medians at 245.5 ms on the base and 308.0 ms with the shaders. Individual views moved in both directions. This is a software-renderer wall-time regression in the initial sweep. The repeat harness swaps the two shader sources in one loaded race and alternates their order to test how much of the difference repeats. [Full matrix](v0164-task01f-evidence/matched/cost.csv)

**PASS** for pinned import, the complete local Godot check script (85 import/test stages and the race, Park and damage two-peer runs), eight Python foundation tests, and the approved-art gate against both the dispatched SHA and `origin/main`. The headless suite exited successfully and logged ObjectDB shutdown warnings. All eleven receiver checks ran on real GL in addition to the headless suite. [Godot log](v0164-task01f-evidence/data/godot-checks.log) · [Foundation and patch checks](v0164-task01f-evidence/data/foundation.txt) · [Capture verification](v0164-task01f-evidence/data/verification.txt)

**NOT RUN** on a physical phone, hardware GPU, browser, Windows or Xbox. Phone frame pacing, thermals and owner visual acceptance are open. The repository's Android workflow exports an APK on every pull-request event, so the draft head requests a CI skip. The coordinator owns integration and review of the optional colour patch.
