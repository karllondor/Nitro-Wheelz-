# Task 06 · Crossover Pass

Crossover Pass is a directly playable, closed figure-eight in the existing Godot project. The red Lada crosses the same XZ at Y = 11 m on the east–west deck and Y = 2 m on the north–south underpass. The 0.8 m slab leaves 8.2 m clear below. A separate 34 m tunnel on the lower road has 5.2 m clear headroom, two framed portals and a continuous earth cap. The fixture uses `NitroTerrainField` with `jp_sakura`, seed 53, for its surrounding relief. An explicit cut-and-cover terrain proxy forms the bore.

Run from the checkout root with pinned Godot 4.7.2 stable (`ed1daf0bf`).

```sh
godot --headless --path game --editor --import
godot --path game res://scenes/labs/crossover_pass.tscn
godot --headless --path game --script res://tests/task06_crossover_test.gd
```

Use the existing steering, throttle, brake/reverse and handbrake bindings. Keyboard R returns to the last ordered gate, V restarts facing the other way and C switches camera. The touchscreen uses the existing racing pedals and stick, CAM switches view and the pause icon restarts in the other direction. The HUD shows the active segment, layer, lap, gate count and score. The gates are the west abutment, upper crossing, tunnel midpoint, lower crossing and west ascent. Passing the start again finishes a lap. The two crossing clip zones use the production Club judge and drift scorer. The lab keeps run state in memory.

**Branch** `experiment/v0167-multilevel-tracks` · **base** `7eeff8dd1a869dbb3a36b8982727ee391fdf7fd0` · **gameplay source** `3adf928077cf4a8ec45b82b73292f1e0c0985682`. Codex, GPT-6 family. The owner requested Astra at maximum effort. The serving variant and effort setting were unavailable. Both #106 and #107 are ancestors of the planning base. [Claim on #53](https://github.com/karllondor/Nitro-Wheelz-/issues/53#issuecomment-7439076480)

## Interface reviewed against the planning base

- **Acquiring the road.** `track_adapter.gd::configure(raw)` returns OK and a null route for existing files. `sample(world, {}, 0, old_track)` delegates those files to the original sampler. For a versioned fixture it validates and publishes the route. An invalid opt-in returns `ERR_INVALID_DATA` and an error for the editor. A cold query takes the car's world contact point. A live query takes the previous sample and a maximum travel distance in metres. It walks the ordered neighbouring spans in both directions, including the closed seam, then tests admissible arc and height. Losing contact returns an empty sample. The fixture recovers to the last valid gate on departure from the driveable ribbon.
- **Geometry and Task 07.** `route.frame(segment_id, t, lateral_m)` returns position, normal, right, tangent, arc, signed lateral offset, edge distance and surface identity. Positive lateral follows the right side of authored travel. Sample the left and right miter vertices at the ends of each span when building a strip. Use the same start-right to end-left diagonal for its two triangles. The resolver inverts those exact triangles in plan view and interpolates road Y on the selected face. Paint can offset along the returned normal. Barrier colliders follow the same edges and retain their deck height. Theme, material and breakable behavior belong to #55.
- **Camera and Task 02.** `camera_path(space, pivot, desired_eye, radius)` performs a swept sphere test against roads, slabs, abutments, supports, shell, terrain and portals. Its result contains `clear`, `usable` and `eye`. Use a visible, collision-free pivot on the recorded segment. Reject a fixed shot when `clear` is false. A chase can use the shortened eye when `usable` is true. Re-evaluate on the physics tick after a seek, restart or discontinuity. Record the layout identity plus segment ID, layer ID, t and arc with the pose. A seek can reconstruct the frame by ID. This branch exercises the contract in the lab camera. Task 02 owns the replay consumer.
- **Judging.** `race_info(contact, direction)` converts the contact to the tangent, centre, width, distance and direction-relative progress accepted by `event_judge.gd`. Use the route's **3D** length in metres to convert progress back to zone arc. The fixture runs the production judge with zones keyed to the upper and lower segment IDs. Its ordered checkpoints track signed travel, ignore wrong-way gate recrossings and restore the saved segment, parameter, height and heading on recovery.
- **Local light and collision ownership.** Floor, solid structure and terrain occupy layers 17–19 in the lab's physics world. The car sweeps its 2.1 × 1.48 × 4.6 m oriented hull against solids. Floor and wall queries have separate masks. The camera tests all three. The upper and lower visual receivers have separate light masks. The existing car's two spotlights affect only the active receiver and common geometry. Illustrative supports, portal wings, hill shape and transition from approach to upper/lower illumination are authored for this fixture.

### Proposed production call sites for Task 09

| Planning-base file and site | Opt-in integration after review |
| --- | --- |
| `player_track_store.gd::_compile`, `track_dna.gd::compile` | Dispatch the optional versioned branch before running the existing XZ self-intersection validator. Preserve the old compiler and exact serialized data on the original path. Keep invalid opt-ins in the editor with their diagnostic. |
| `drift_track.gd::build`, terrain road deformation | Build the authored surface, separate collision bodies and cut-and-cover volumes for opted-in tracks. Keep legacy terrain, water, bridge generation and driveable widths on their current path. Reserve the lab's masks or map them explicitly in the integration scene. |
| `race.gd` initial sample near 191, terrain completion near 235, `_physics_process` near 556 and 571 | Create one adapter per layout and a contact per car. Acquire by spawn segment. Step the drivetrain, sweep the oriented body, resolve the resulting world point using the previous contact and this step's travel budget. Publish the result once. The executable reference is `crossover_lab.gd::drive`. |
| `_elevation_tick` near 262, judge/lap near 590, `_record_marks` near 753, HUD near 813 | Read the cached Y, tangent grade, normal, edge distance, progress and stable ID. Project skid endpoints to the same strip, breaking the stroke on recovery. Construct judged sectors on the same route arc. |
| `_update_chase_occlusion` near 886 and camera targets near 949 | Sweep the near-plane radius to the final desired eye and use the safe result for both chase and high views. The single-height terrain clamp near 1015 would raise a camera inside the bore. |
| `_reset_run` near 1190, respawn, LAN and replay initialization | Restore the segment-anchored frame before resolving the next live step. Record a replay discontinuity. Derive the minimap marker from ordered route arc. A future LAN opt-in needs peer capability/layout agreement and per-car hints. Existing protocol IDs remain in production. |

### Proposed saved data and editor behavior

The executable example is [crossover.json](../../../game/scripts/world/multilevel/crossover.json). The optional `multilevel` object carries `version: 1`, `closed`, `half_width` in metres and ordered `segments`. Each outgoing span has a persistent string `id`, a string `layer`, an XYZ `at` triplet and an optional `kind` of `road`, `bridge` or `tunnel`. The next knot is the end. An open chain terminates in a position-only knot. Travel direction is independent of serialization order. Preserve IDs on raise/lower, reverse driving, save and undo. Splitting a span needs a new ID and explicit remapping of gates, decorations and replay layout identity.

For the editor, expose the selected span and a side elevation alongside the existing plan view. Offer road/bridge/tunnel, layer selection and elevation handles. Show the car envelope, camera radius, clearance under the deck and the full intersecting footprint. Build an edited copy, validate it, then accept the change atomically for undo. The lab validator checks IDs, finite coordinates, span length, width (3–20 m half-width), 18% maximum centreline grade, folded miters and grade-separated intersections over both triangular footprints. It checks their vertices and diagonal breakpoints. It reserves at least 4.5 m headroom plus the upper slab, or the lower tunnel shell height where applicable. A same-layer crossing or a crossing with neither a bridge above nor a tunnel below is invalid. These are prototype limits. Production curve tessellation, variable widths, junction authoring and arbitrary terrain excavation need integration review.

## Verification and qualification

| Check | Result | Evidence |
| --- | --- | --- |
| Same XZ, both directions, repeated driving | PASS | Native and Web each drove two complete 815.31 m laps per direction. Forward took 12,766 simulated ticks and reverse took 12,765. Both passed ten gates across two laps, visited the bridge, underpass and tunnel, and recovered once on each crossing level. Each step checked for an unexpected jump over 1 m. The production XZ sampler on the same 27 spans returns 11 m for the 2 m lower crossing. |
| Floor, grade, surface continuity | PASS | 324 probes at four longitudinal and three lateral positions per span matched rendered-frame inversion, collider height within 5 mm and normal dot product above 0.999. Terrain stayed below the road probes. Disallowed layer jumps, a midair point, an offroad shoulder and open-route endpoints have distinct test cases. |
| Structure and camera collision | PASS | Engine queries hit the physical deck underside, barrier, pier, portal, bore wall, ceiling and terrain cap. A 4.6 m oriented car hull struck the upper barrier at speed. Three lower-passage clearance rays missed all obstructions. The near-plane sphere shortened high/side shots, cleared the bore's axial shot and rejected origins embedded in the slab and hillside. |
| Scoring, gates, respawn | PASS | The current Club judge claimed only the intended clip zone for upper/lower × forward/reverse. Repeat sampling at the same arc produced zero extra technical points. The wrong-way start seam preserved the judging frontier. Both level-specific restores and offroad recovery ran through the lab controller. |
| Saved data | PASS | A layered file round-tripped through disk with identical frame/ID/arc. Invalid version, duplicate ID, grade, clearance, same-layer and malformed-coordinate controls failed configuration. A real schema-1 oval entered the player store, matched the production road sampler/height and retained identical bytes. The repository suite also exercised old terrain routes, editor tracking and minimap regression cases. |
| Lighting and shadow | PASS | The stock Lada lamps increased the bore sample's mean RGB by (34.52, 34.11, 29.89). A stress shot aimed the two lamps down from the upper approach. The masked and lights-off images were identical across all 960 × 540 pixels. Enabling the lower receiver increased the underpass sample by (25.47, 24.15, 19.96). Disabling the fixture's structural casters brightened the lower roadway by (69.86, 74.55, 78.84). [Pixel verifier](v0167-task06-evidence/check_pixels.py) |
| Repository and protected art | PASS | Nine Python unit tests, foundation and protected manifest checks against origin/main and the planning SHA. The pinned repository runner passed import, 96 named stages, and the three two-process LAN modes. Some existing regression processes emitted nonfatal ObjectDB shutdown warnings. The final feature and native capture processes exited cleanly. |
| Desktop and Web | PASS on native Linux GL and Chromium 156.0.8078.79 WebGL 2 | Chromium accepted real W/V keyboard input. Its single-threaded export independently ran the physics, scoring and persistence tests with the same results as native. To launch the lab in the official Web release template, a temporary project copy selected the lab as its main scene. A second temporary export registered the feature test as its SceneTree main loop. The template rejects command-line scene overrides. [Web drive](v0167-task06-evidence/web-forward.png) · [Reverse restart](v0167-task06-evidence/web-reverse.png) |
| Android API 35/36, handset, hardware GPU, Windows runtime, multilevel LAN and production editor/replay | NOT RUN | This host has no Android SDK, emulator, KVM or physical GPU. Production builder, network and replay consumers require Task 09 integration. The local Linux and browser measurements do not qualify a phone. |

[Bridge overview](v0167-task06-evidence/bridge.png) · [Lower approach](v0167-task06-evidence/lower-approach.png) · [Tunnel portal](v0167-task06-evidence/portal.png) · [Inside the bore](v0167-task06-evidence/bore-lamps-on.png) · [Caster comparison](v0167-task06-evidence/bridge-shadow-control.png)

### Native frame cost

Debian 13 x86-64, AMD EPYC 9V45, Mesa 25.0.7 llvmpipe / LLVM 19.1.7, OpenGL Compatibility, 960 × 540 X11. The same seed, road, car, throttle, chase camera, daylight and project rendering settings ran in fresh processes, ordered bare/full/full/bare. The bare run includes the road, terrain, car and resolver. The full run adds the deck structures, colliders, tunnel shell, hill and lamps. Each trial warmed up for 24 frames, reset the car and drove 120 measured frames at one 1/60 s simulation step per rendered frame. All four finished at (0, 2, −8.476821). The driver does not support changing VSync. RSS is native process resident memory after the measured interval.

| Trial | Median frame ms | p95 frame ms | Mean FPS | RSS MiB |
| --- | ---: | ---: | ---: | ---: |
| Bare 1 | 35.74 | 44.02 | 27.21 | 297.0 |
| Full 1 | 44.48 | 54.30 | 22.12 | 298.8 |
| Full 2 | 46.59 | 55.87 | 21.23 | 298.7 |
| Bare 2 | 36.16 | 42.64 | 27.55 | 297.0 |

Across the two trials, adding structures cost 9.59 ms at the median and 11.75 ms at p95, comparing the means of the two per-trial statistics. Mobile frame pacing is an open qualification item. [Per-trial measurements](v0167-task06-evidence/native-gl.csv)

On a rendering display, set OUT_DIR to an external directory and run the command below. Append `-- --bare` for the baseline. The pixel checker accepts the full run's OUT_DIR.

```sh
OUT_DIR=/tmp/task06-captures godot --path game --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 960x540 --disable-vsync --script res://tests/task06_capture.gd
python3 docs/dev/handoffs/v0167-task06-evidence/check_pixels.py /tmp/task06-captures
```

## Changed paths

- `game/scenes/labs/crossover_pass.tscn` and `game/scripts/world/multilevel/crossover.json` are the sole entry and route fixture.
- `game/scripts/world/multilevel/{layered_route,track_adapter,checkpoint_run,crossover_world,crossover_lab}.gd` and their Godot UIDs implement the lab.
- `game/tests/task06_{crossover_test,capture}.gd` and UIDs provide the physics/compatibility regression and native capture/performance run.
- This handoff and the accompanying `v0167-task06-evidence/` directory contain the measurements and captures.

The next integration decision is whether to admit this fixture behind a developer gate and run it on API 35/36 and an owner handset. Production builder save/open/undo, live replay integration and two-device multilevel LAN remain with their respective owners. Issue #53 remains open for owner acceptance.
