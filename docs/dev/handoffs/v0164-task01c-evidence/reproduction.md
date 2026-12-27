# Reproduce the shadow measurements

The comparison used Debian 13 x86-64, Godot `4.7.2.stable.official.ed1daf0bf`, Xorg 21.1.16 with the dummy display driver, and Mesa 25.0.7 llvmpipe. The container had a 16 GiB memory limit, four CPU cores of quota and no DRI device. Its software allocator uses host memory. The 8192 depth FBO completed before the 16384 trial. The 16384 race process peaked at 1,160,744 KiB resident. VRAM residency and hardware GPU time were unavailable.

## Prepare the two checkouts and the GL observer

Run in the 01C checkout with an X11 display. Xvfb or an Xorg dummy screen of at least 1040 × 580 also supports the resize check. `LAB` is a fresh directory outside the repository. The observer requires a C compiler and libGLX on Linux. Pillow and NumPy are used for the offline image analysis.

```bash
set -eu
CANDIDATE=$(pwd -P)
LAB=$(mktemp -d)
EVIDENCE="$CANDIDATE/docs/dev/handoffs/v0164-task01c-evidence"
BASE="$LAB/base"
git worktree add --detach "$BASE" c7e1ebcb96659e44da8bee48c31e1bb0d998f06a
cp game/tests/task01c_shadow_capture.gd "$BASE/game/tests/"
mkdir -p "$LAB"/{gl,raw,data,cache,config}
cc -Wall -Wextra -O2 -shared -fPIC "$EVIDENCE/observe_gl.c" \
   -Wl,--no-as-needed -l:libGLX.so.0 -ldl -o "$LAB/gl/libGL.so.1"
export XDG_DATA_HOME="$LAB/data" XDG_CONFIG_HOME="$LAB/config" XDG_CACHE_HOME="$LAB/cache"
export LD_LIBRARY_PATH="$LAB/gl${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4
godot --headless --path "$BASE/game" --editor --import
godot --headless --path "$CANDIDATE/game" --editor --import
```

For hardware measurements use the target GPU and its actual display driver. The two software-render environment variables above reproduce this lab only. On GLX the observer forwards Godot's attachment call and queries the currently bound depth texture's level zero, format, depth bits, framebuffer status and dimension limits. Its optional MSAA query reads the actual multisample renderbuffer sample count. On a different graphics API binding, record those same attachment observations in the device's graphics debugger. A WebGL2 capture can use the depth attachment identity, its `texImage2D` storage call and framebuffer completeness. The compact `ATLAS_GL` line format is in the native log. [Native measurements](native-gl.txt)

## Capture a matched run

The function parks the white Lada at the same arc station as the 01B captures. It uses the actual racing cameras, enables tree casters, freezes wind and cloud animation, and advances car and camera together by 0.04 m per pose. The first six rendered frames after settling are excluded from the 24 timed frame intervals. Readbacks and PNG writes run outside that interval. Timings use the wall clock even with a fixed simulation step.

```bash
capture() {
    local tree="$1" label="$2" atlas="$3" circuit="$4" cams="$5" presets="$6" near_m="${7:-}"
    local track=touge arc=942.657098650887 motion=chase-golden-hour
    if [[ "$circuit" == fuji ]]; then
        track=res://tracks/fuji_speedway_short.json
        arc=822.019679314659
        motion=
    fi
    OUT_DIR="$LAB/raw" LABEL="$label" PROFILE="${QUALITY:-HIGH}" TRACK="$track" \
    KERB_ARC_M="$arc" MOTION_VIEW="$motion" ATLAS="$atlas" TASK01C_NEAR_M="$near_m" \
    CAMS="$cams" PRESETS="$presets" TREES=1 QUICK=1 \
    godot --path "$tree/game" --display-driver x11 --audio-driver Dummy \
        --rendering-driver opengl3 --resolution 960x540 --fixed-fps 60 \
        --script res://tests/task01c_shadow_capture.gd > "$LAB/$label-$circuit.log" 2>&1
}
capture "$BASE" base 4096 touge chase,top 'GOLDEN HOUR,DAY'
```

Read the baseline GL limits and establish the device's shadow memory allowance before running the larger trials. D16 needs 128 MiB at 8192 and 512 MiB at 16384, plus the scene's other allocations. These were bounded software experiments on this host. Each capture below runs sequentially.

```bash
capture "$BASE" atlas8 8192 touge chase,top 'GOLDEN HOUR,DAY'
capture "$BASE" base 4096 fuji chase,top 'GOLDEN HOUR,DAY'
capture "$BASE" atlas8 8192 fuji chase,top 'GOLDEN HOUR,DAY'
capture "$BASE" atlas16 16384 touge chase 'GOLDEN HOUR'
for size in 16384 8192 4096; do
    capture "$BASE" "repeat$size" "$size" touge chase 'GOLDEN HOUR'
done
capture "$BASE" near26 4096 touge chase 'GOLDEN HOUR' 26
capture "$BASE" near36 4096 touge chase 'GOLDEN HOUR' 36
capture "$BASE" near36a8 8192 touge chase 'GOLDEN HOUR' 36
capture "$CANDIDATE" trial8 8192 touge chase,top 'GOLDEN HOUR,DAY'
capture "$CANDIDATE" trial8 8192 fuji chase,top 'GOLDEN HOUR,DAY'
```

## Apply the measured result through a regular race

The importer combines completed captures with their observed depth FBOs, requires the normal light/image settings, and retains the worst per-view p95 across the supplied runs. Supply the actual shadow byte allowance for the test device. A 128 MiB allowance was sufficient for this HIGH trial. The generated record belongs in that installation's Godot user-data directory. On Linux the example uses the isolated data directory above.

```bash
QUAL="$XDG_DATA_HOME/godot/app_userdata/Nitro Wheelz/nitro_shadow_qualification.json"
python3 "$EVIDENCE/qualify.py" --budget-mib 128 --output "$QUAL" \
    --run "$LAB/raw/trial8-touge.json" "$LAB/trial8-touge.log" \
    --run "$LAB/raw/trial8-fuji_speedway_short.json" "$LAB/trial8-fuji.log"
capture "$CANDIDATE" measured '' touge chase 'GOLDEN HOUR'
python3 "$EVIDENCE/measure.py" "$LAB/raw" "$LAB/analysis"
godot --headless --path "$CANDIDATE/game" --script res://tests/render_quality_test.gd
godot --path "$CANDIDATE/game" --display-driver x11 --audio-driver Dummy \
    --rendering-driver opengl3 --resolution 960x540 --script res://tests/capture_shadow_receivers.gd
```

For a device's ULTRA qualification, run `QUALITY=ULTRA capture ...` at its intended viewport, first with 8192 and then with 16384 if the smaller trial and memory budget justify it. Supply all measured profile/size pairs to the importer together. A HIGH run at 2× MSAA and 120 m cannot qualify an ULTRA run at 4× and 140 m. The atlas-only 16384 quality comparison above deliberately keeps HIGH's image and sun settings.

The stock option picker and race binding read the resulting record on launch and race entry. After a Godot, driver, adapter or model change the context check rejects the prior record. A window beyond the tested dimensions and a failed frame budget also select a lower tier. On this host `measured` reported HIGH, requested 8192, submitted 4096 and the measured 503.4 ms p95 reason.

## Isolate the integration regression from hardware approval

The regular receiver harness was also run at options 7, 8 and 9 in three disposable user-data directories. These positive policy fixtures used the lab's observed GL limits, complete D16 sizes, 960 × 540 and an explicitly synthetic 10 ms p95. Only the software binding, allocation and pixel verdicts from those runs are evidence. The measured device profile above is the one used for the actual eligibility decision. [Binding and receiver logs](native-gl.txt)

The following reproduces the positive binding checks on the measured lab. The measured installation stays in `$LAB/data`. The test profiles live under `$LAB/fixtures` and reuse the already observed attachment dimensions. The synthetic timing is used only to enter the positive selection path.

```bash
python3 - "$LAB" "$QUAL" <<'FIXTURES'
import json
from pathlib import Path
import sys

lab, measured = map(Path, sys.argv[1:])
for size, option, profile, aa in [(4096, 7, "MEDIUM", 0), (8192, 8, "HIGH", 1), (16384, 9, "ULTRA", 2)]:
    observation = (lab / f"repeat{size}-touge.log").read_text()
    assert f"size={size}x{size} format=0x81a5 depth_bits=16 fbo_status=0x8cd5" in observation
    record = json.loads(measured.read_text())
    record["budget_bytes"] = 512 * 1024**2
    record["trials"] = {f"{profile}/{size}": dict(width=size, height=size, depth_bits=16,
        fbo_complete=True, msaa=aa, p95_ms=10, window_width=960, window_height=540)}
    dest = lab / "fixtures" / str(size) / "godot/app_userdata/Nitro Wheelz"
    dest.mkdir(parents=True, exist_ok=True)
    (dest / "nitro_shadow_qualification.json").write_text(json.dumps(record))
    (dest / "nitro_dev.cfg").write_text(f"[developer]\nshadow_quality={option}\ntree_shadows=true\n")
FIXTURES
for size in 4096 8192 16384; do
    XDG_DATA_HOME="$LAB/fixtures/$size" godot --path "$CANDIDATE/game" \
        --display-driver x11 --audio-driver Dummy --rendering-driver opengl3 --resolution 960x540 \
        --script res://tests/capture_shadow_receivers.gd > "$LAB/bind$size.log" 2>&1
    rg "ATLAS_GL|PASS: directional shadow crosses" "$LAB/bind$size.log"
done
XDG_DATA_HOME="$LAB/fixtures/8192" capture "$CANDIDATE" stock '' touge chase 'GOLDEN HOUR'
XDG_DATA_HOME="$LAB/fixtures/8192" godot --path "$CANDIDATE/game" \
    --display-driver x11 --audio-driver Dummy --rendering-driver opengl3 --resolution 960x540 \
    --script res://tests/task01c_shadow_lifecycle.gd
```

The lifecycle check crosses the tested resolution in both directions and verifies viewport restoration. The native observer sees a fresh 4096 atlas when the following independent 3D scene draws.

## Run the existing checks

```bash
python3 tools/check_project.py --base-ref c7e1ebcb96659e44da8bee48c31e1bb0d998f06a
python3 tools/check_project.py --base-ref origin/main
python3 -m unittest discover -s tests -v
python3 tools/test_release_channel.py
bash tools/run_godot_checks.sh
```
