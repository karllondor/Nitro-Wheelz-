# Reproduce the 01E measurements

Use two checkouts, the dispatched base at `86dc2808a9ccbd42da15fe44e669983481448b96` and the PR head. Copy only `game/tests/task01e_capture.gd` into the base for the main comparison. Run each command from the corresponding repository root. Supply an X11 rendering display and the pinned Godot 4.7.2 binary. Create the scratch directory once and keep it when switching checkouts. The measurements used a local Xorg dummy display, isolated game data, a warmed Mesa shader cache and the standard editor executable.

```bash
export LAB=$(mktemp -d)
export XDG_DATA_HOME="$LAB/data" XDG_CACHE_HOME="$LAB/cache" XDG_CONFIG_HOME="$LAB/config"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4
godot --headless --path game --import
render=(godot --path game --display-driver x11 --audio-driver Dummy --rendering-driver opengl3
        --disable-vsync --fixed-fps 60 --resolution 960x540)
export QUICK=1 PROFILE=HIGH TREES=1 CAMS=chase,top,chase-close PRESETS='GOLDEN HOUR,DAY'
export LABEL=base  # use candidate in the candidate checkout
export OUT_DIR="$LAB/runs/$LABEL"
mkdir -p "$OUT_DIR"
TRACK=touge KERB_ARC_M=942.657098650887 MOTION_VIEW=chase-golden-hour \
    "${render[@]}" --script res://tests/task01e_capture.gd
TRACK=res://tracks/fuji_speedway_short.json KERB_ARC_M=822.019679314659 \
    "${render[@]}" --script res://tests/task01e_capture.gd
TRACK=park "${render[@]}" --script res://tests/task01e_capture.gd
```

For the starting-line census run the base’s `res://tests/capture_rendering_quality.gd` with `TRACK=touge`, no kerb station, `CAMS=chase PRESETS=DAY BENCH_FRAMES=8`, and `TREES=0` then `TREES=1`. Use separate labels. Full-resolution caster counts and previous per-frame LOD submissions describe different quantities.

For the separately traced scale runs compile the GLX observer in the candidate checkout. Its lookup forwards calls to Mesa. Use the same library for both checkouts. Run the candidate then the base for each scale with `TRACK=touge`, the same kerb station, `CAMS=chase PRESETS='GOLDEN HOUR'`, no `MOTION_VIEW`, and separate output directories. Set `SS_SCALE` to 1, 1.5 or 2.0. The guard in the ordinary LAB menu continues to reject software adapters. An `ATLAS_GL` line must show a complete (`0x8cd5`) D16 4096² attachment. The two `ATLAS_PASS` lines per stationary frame give actual near and far cascade submissions.

```bash
mkdir -p "$LAB/gl"
cc -Wall -Wextra -O2 -shared -fPIC docs/dev/handoffs/v0164-task01e-evidence/shadow_draws.c \
   -Wl,--no-as-needed -l:libGLX.so.0 -ldl -o "$LAB/gl/libGL.so.1"
export LD_LIBRARY_PATH="$LAB/gl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
```

For the in-process Fuji repeat use the candidate and `--script ../tools/task01e_repeat.gd` with `CAMS=chase`, both daylight presets, the Fuji track and kerb station. Clear `LD_LIBRARY_PATH` (or restore its prior value) and `SS_SCALE` before the repeat. Each arm restores the initial pose and gives the renderer six settling frames. DAY runs base, candidate, candidate, base. GOLDEN HOUR uses the reverse order. The unchanged renderer and visible body stay loaded. The original-arm control hides the proxy and re-enables casting on the visible body.

Use `tools/task01e_park_pair.gd` with the Park scenario, DAY and one chase view for both Lada slots, wheel poses, hanging bumpers, flying debris and repair. The existing `res://tests/capture_garage_default.gd` captures all garage variants, including live paint and wheel changes. The older `raw/closeups` Park capture froze the debris immediately after detachment. The committed runner advances 24 physics ticks before freezing it in `raw/damage-motion`. Both conditions have matched images. The existing `res://tests/capture_shadow_receivers.gd` measures the 11 receiver probes.

The bake uses the imported authored mesh. Run it in a scratch checkout to reproduce the smaller rejected prototype, as the `--coarse` argument writes to the same three output paths. The normal bake restores the retained per-LOD geometry.

```bash
godot --headless --path game --script ../tools/task01e_bake_shadow.gd -- --coarse
godot --headless --path game --script ../tools/task01e_bake_shadow.gd
godot --headless --path game --script res://tests/task01e_shadow_proxy_test.gd
python3 tools/task01e_compare.py "$LAB/runs/base" "$LAB/runs/candidate" "$LAB/summary"
```

## Reading the saved evidence

`raw/` contains the original Godot JSON and logs. Each sample row identifies its columns and records wall-clock milliseconds, visible draws and primitives, and shadow draws and primitives. The base and candidate directories contain three full race manifests apiece. The Python reducer requires Pillow and NumPy. It checks camera settings and driving endpoints before summarizing.

`frames.json` maps every original PNG filename to a lossless WebP and the SHA-256 values of the original PNG file and its decoded RGBA bytes. Identical frames share a file. In the example below, changing the frame key selects any source image. Run from this evidence directory.

```python
import hashlib, json
from PIL import Image

frames = json.load(open("frames.json"))
entry = frames["candidate/candidate-touge-chase-golden-hour-00-lit.png"]
frame = Image.open(entry["image"]).convert("RGBA")
assert hashlib.sha256(frame.tobytes()).hexdigest() == entry["rgba_sha256"]
frame.save("reconstructed.png")
```
