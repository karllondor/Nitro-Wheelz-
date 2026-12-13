# Visual recovery — first controlled comparison

MODEL: GPT-6 Astra Pro. Godot: 4.7.2 stable. Date: 2026-12-12.

BASE: QA70 `fbde76f4fc6caa185086f651c07773963959dcf7`.
BRANCH: `agent/visual-recovery-snow-proof-20261212`.

## Owner request and scope

The owner requested help raising the drift game's car, environment and snow quality to a supplied winter-driving visual reference. A later screenshot shows the reference author reporting Three.js, browser play, GPT-6.3 Astra Light and approximately 40 minutes of iterative prompting. Those are the author's reports; asset source and snow algorithm remain unknown.

This response audits current QA70 and adds a bounded comparison scene. Production freeze remains in place. The new request authorizes this isolated investigation; it does not grant main merge, a renderer migration, new physics or a stable release. Shared production paths and approved assets are unchanged. No issue comment was posted and no dormant worker was dispatched.

## Source-backed findings

- Current A120 pavement vertices remain flat. `snow_relief` changes colour and derivative normals only. A120 is visual shading scale; the CPU snow field still starts at 55 mm.
- Optical wheel contours already use 40 mm sampling. More global map resolution alone cannot create missing geometric volume.
- Archived B/C work at `ee31b497f5f375730e0dfcc6473cfe31cd38bdbd` clipped/tessellated road triangles and built meshes during local-window updates. It is a plausible source of observed stutter, not a measured diagnosis in this session. Do not restore that design blindly.
- Current A86 body shader uses synthetic studio illumination through emission. An ordinary scene-lit candidate is a valid comparison, but no superiority is claimed without pictures.
- Issue #113's current owner group results remain Q05 FAIL, Q08 FAIL, Q06 PASS. This experiment does not supersede any of those results.

## Implemented

All runtime additions are confined to `game/labs/visual_recovery/`:

- Existing QA70 SnowMap / SnowAtlas reuse, a fixed 12 m mesh and one geometric-depth switch.
- Existing KAIJU race model, original textures and a scene-lit body candidate, separately switchable.
- Three comparison cameras, daylight/golden lighting and four independent treatment combinations.
- A native image-capture script with explicit headless refusal and per-image provenance.
- CPU invariants covering map identity, mesh identity, stamps, material binding and stable car pose.

Nothing is wired into boot, racing, replay, saves, the renderer settings or version identity. No car mesh or protected-art source was edited.

## Validation

| Check | Result |
| --- | --- |
| Pinned project import | PASS |
| New scene assembly and controls, headless | PASS |
| 576 valid stamps; physical and optical pages | PASS |
| 90,601 vertices / 180,000 triangles, same mesh across A/B | PASS |
| Canonical and optical snow bytes unchanged across A/B | PASS |
| Original/candidate body switching and stable car transform | PASS |
| Existing `winter3_profile_test.gd` | PASS |
| `check_project.py` with pinned QA70 protected base | PASS |
| Headless capture rejects with exit 2 | PASS, expected negative case |
| GPU compile / actual images / visual quality | NOT RUN |
| Android frame time, memory, thermal stability | NOT RUN |
| Production road/replay/LAN integration | NOT IMPLEMENTED |
| Full combined gameplay regression / CI | NOT RUN locally |

Canonical fixture digest: `f2e4b39db9bbe45c7be94c55a3f4e380192297ad6543bf17494156a62ec4fdd1`.
Physical map storage: 262,144 bytes; optical profile storage: 1,292,832 bytes for four pages. These are CPU values, not total renderer/game memory. GPU atlas is not allocated in headless validation.

Initial scene parsing found an incorrect Environment enum name; this was corrected to the existing project's `Environment.REFLECTION_SOURCE_SKY`. Final scene execution exited 0. That correction is not visual evidence.

## Blocking evidence

No existing X display was available. Local Xorg with its installed dummy driver failed because socket creation was denied (`EPERM`). The proper escalation request was rejected by the automatic granular approval policy (`sandbox_approval: false`). No workaround of that restriction was attempted. Native Godot rendering and mobile review remain pending.

The scene is only a testable hypothesis. The dense mesh is not mobile-qualified; generic fixture wheel spacing is not a verified KAIJU tyre-contact model; the body candidate retains existing glass/wheel shading and does not exercise `car_lamps` runtime binding. Production integration requires additional work only after a convincing rendered result.

## Next concrete action

Run `game/labs/visual_recovery/check_and_capture.gd` on a native-display Godot 4.7.2 environment using the command in the lab README. Inspect all eight matching captures. Select or reject geometric snow and the body candidate independently. If the direction passes, implement reusable bounded production patches, then test the primary Android device before changing QA defaults.

## Content handoff

WORKFLOW_REF: `main@7a96eea7453bc14135943d0c47546584bcced777`, MEDIA_WORKFLOW/CONTENT_QUALITY 2.2 and current drive-config read during this task.

CONTENT_PLAN: document the real discovery (flat shading relief), compare the same car/snow state under four treatments, preserve actual native stills and subsequent owner/device results. These are laboratory comparison stills; do not narrate them as clean gameplay or a completed graphics fix.

CONTENT_STATUS: CAPTURE_PENDING. SOURCE_QUALITY: REVIEW_REQUIRED.
STORY/MANIFEST: capture contract in the lab README and generated `capture_manifest.json` when the native renderer actually runs; no editorial package or media upload is claimed yet.
DRIVE: no new media exists to upload. BRAKI: native-display capture, full image review, qualified phone evidence and any later production integration.
APK_DELIVERY: NOT_REQUIRED for this source-only visual proof. No build publication or release authorization is implied.
