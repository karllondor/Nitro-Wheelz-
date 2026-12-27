# TATRA 2 3D

A standalone A/B driving laboratory for Godot 4.7.2-stable, GL Compatibility. Both buttons load the same red Lada, production race scene, road, structures, CLASSIC vegetation, DAY lighting, Standard quality and Chase camera. The experiment imports the adapted Tatry ground into Terrain3D. Staging uses a new project outside the checkout with its own desktop user-data directory.

## Drive

From the repository root on Linux x86-64, with Python 3.9+, Git and the pinned Godot installed, choose a new destination.

```sh
python3 labs/tatra_terrain3d/stage.py /tmp/nw-tatra
godot --headless --path /tmp/nw-tatra --editor --import
godot --path /tmp/nw-tatra
```

Select **TATRY MOUNTAIN · ORIGINAL** or **TATRA 2 3D**. Drive with W/S and A/D, handbrake with Space, cycle cameras with C. The production controller and touch bindings are available. Use **LAB** at the top to return to the selector. Each selection starts at the same pose. The staged project retains the game's portrait mobile and landscape desktop settings.

On Windows x64, run the same staging and import steps in a new directory, then launch with `godot --path PROJECT --rendering-driver opengl3_angle`. The exported executable accepts the same driver argument. ANGLE/D3D11 passed the hosted Windows lab gate. The native Windows OpenGL driver remains unqualified.

`--archive PATH` uses a local copy of the upstream ZIP and checks the same SHA-256. `--original-only` stages a control project entirely without the addon. The original button remains playable when the library is absent. For engineering trials on other platforms, stage a separate build with `--qualify`. Export from its generated presets. Web uses the release, single-threaded dynamic-link template. The Android preset produces an unsigned ARM64 package for local inspection. Use a separate browser origin for the lab.

## Fixture and adapter

The pinned game contains the **TATRY MOUNTAIN** builder archetype (`pl_tatry`) and a deterministic physics regression circuit. There is no fixed Tatry entry in `game/tracks/`. The frozen lab input duplicates the recipe in `game/tests/terrain_physics_test.gd` with landscape seed **1**, loop seed **11** and track ID `gen_11`. Each variant loads the same 2,308-byte JSON. Existing player saves are independent of it.

`runtime/terrain_adapter.gd` provides the experiment ID `tatra_terrain3d_lab`, display name, availability reason and native builder. For Task 09, an opt-in catalog action can launch the separately qualified lab and pass `-- --terrain3d`; an unavailable target can offer the original builder's Tatry entry. Keep the standard game independent of the lab project, its class registry and its export presets. The handoff records the platform decisions.

The native adapter takes the original road-adapted 8 m field and palette, subdivides the bilinear surface to 2 m and imports height, colour and hole maps into 36 regions. It retires only the ground mesh instances in the disposable native run after import succeeds. The race keeps its original planar handling, road-height solver, walls, bridges, camera and vegetation. Six clipmap levels and the native full-region collider are active. Both runs initially build the existing landscape, so native load time includes that work plus conversion.

## Repeat the measurements

For release comparisons, stage a control and a native trial in separate directories. Use the matching official export templates and the same display, driver and desktop resolution. The Linux pair runner takes the two exported executables and a new evidence directory.

```sh
python3 labs/tatra_terrain3d/stage.py /tmp/nw-control --original-only
godot --headless --path /tmp/nw-control --editor --import
mkdir -p /tmp/nw-ab/a /tmp/nw-ab/b
godot --headless --path /tmp/nw-control --export-release 'Linux x86_64' /tmp/nw-ab/a/tatra
godot --headless --path /tmp/nw-tatra --export-release 'Linux x86_64' /tmp/nw-ab/b/tatra
python3 labs/tatra_terrain3d/tests/linux_pair.py /tmp/nw-ab/a/tatra /tmp/nw-ab/b/tatra /tmp/nw-ab/run1
python3 labs/tatra_terrain3d/tests/linux_pair.py /tmp/nw-ab/a/tatra /tmp/nw-ab/b/tatra /tmp/nw-ab/run2 --reverse
```

Each executable runs in a fresh process. The runner checks the fixture, 300 physics ticks, camera transform, render settings and sample window across the pair. It writes raw frame times, sampled process high-water RSS, geometry checks, chase captures and a second view across the circuit. The Windows workflow runs the same exported scene on a Windows x64 host with Godot's ANGLE/D3D11 Compatibility driver.

For Web, export the original-only project with the ordinary template and the native project staged with `--qualify` with the dynamic-link template. Both use the `Web` preset and an output named `index.html`. With Python Playwright and Chromium installed, run the two release directories in separate browser contexts.

```sh
python3 labs/tatra_terrain3d/tests/web_pair.py /tmp/nw-ab/web-a /tmp/nw-ab/web-b /tmp/nw-ab/web.json --chromium /usr/bin/chromium
```

For the selector and seed checks, run `godot --headless --path PROJECT --script res://lab/tests/selector.gd` and `godot --headless --path PROJECT --script res://lab/tests/fixture.gd` on both staged Linux projects. The production-save check takes a disposable profile seeded with the frozen track.

```sh
test_profile="$(mktemp -d)"
track_dir="$test_profile/godot/app_userdata/Nitro Wheelz"
mkdir -p "$track_dir"
cp labs/tatra_terrain3d/runtime/fixture.json "$track_dir/nitro_track_saved_tatry.json"
XDG_DATA_HOME="$test_profile" godot --headless --path game --editor --import
XDG_DATA_HOME="$test_profile" godot --headless --path game --script "$PWD/labs/tatra_terrain3d/tests/production_save.gd"
```

## Dependency inventory

Terrain3D v1.1.0-stable is MIT, tag object `f1034f45a4fe2435404d2c8ad5c3c8e5e087ecb8`, peeled commit `629bbd65526bbdc3d1aa371840c7028055c30b02`. Its upstream godot-cpp submodule is `60b5a4196de8442b43b32ba68ebe1e79cfcb762f`, also MIT. Both notices are included in the native export. The upstream descriptor sets a minimum Godot version of 4.5. Upstream lists 4.5–4.8+, GL Compatibility support and experimental mobile and Web support. [Release](https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable) · [Pinned platform notes](https://github.com/TokisanGames/Terrain3D/blob/629bbd65526bbdc3d1aa371840c7028055c30b02/doc/docs/platforms.md)

The 45,665,295-byte ZIP has SHA-256 `51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243`. Staging extracts the unmodified runtime descriptor, its icon, MIT notice and upstream Linux, Windows, Android and Web libraries. The demo, editor plugin, brushes and third-party extras are excluded. Native source or binaries are downloaded only for a staged lab. The game engine, original assets and shaders come from the repository's existing game. The qualification driver and diagnostic tools are host-side only.

See the [handoff and measurements](../../docs/dev/handoffs/v0167-task05-tatra-terrain3d.md).
