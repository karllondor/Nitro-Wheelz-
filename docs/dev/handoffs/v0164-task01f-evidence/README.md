# Matched race captures

Each still and animation in `matched/` has the dispatched base on the **left** and the shader changes on the **right**. Each half is the original 960 × 540 Godot RGB readback. The comparison script checks every decoded pixel after lossless WebP packing. The optional palette patch was applied only to a separate preview project. Its full frames are in [optional](optional/).

| Track and camera | Dawn | Day | Golden Hour | Night with headlights | Motion |
| --- | --- | --- | --- | --- | --- |
| Touge overhead | [Still](matched/touge-top-dawn.webp) | [Still](matched/touge-top-day.webp) | [Still](matched/touge-top-golden-hour.webp) | [Still](matched/touge-top-night.webp) | [12 poses](matched/touge-top-golden-hour-motion.webp) |
| Touge chase | [Still](matched/touge-chase-dawn.webp) | [Still](matched/touge-chase-day.webp) | [Still](matched/touge-chase-golden-hour.webp) | [Still](matched/touge-chase-night.webp) | [12 poses](matched/touge-chase-golden-hour-motion.webp) |
| Fuji overhead | [Still](matched/fuji-top-dawn.webp) | [Still](matched/fuji-top-day.webp) | [Still](matched/fuji-top-golden-hour.webp) | [Still](matched/fuji-top-night.webp) | [12 poses](matched/fuji-top-golden-hour-motion.webp) |
| Fuji chase | [Still](matched/fuji-chase-dawn.webp) | [Still](matched/fuji-chase-day.webp) | [Still](matched/fuji-chase-golden-hour.webp) | [Still](matched/fuji-chase-night.webp) | [12 poses](matched/fuji-chase-golden-hour-motion.webp) |

![Native crops from the two tracks with the baseline, production shaders and optional palette](surface-comparison.webp)

## Capture controls

Godot 4.7.2 Compatibility ran the production race scene on Debian 13 x86-64 with Xorg, Mesa 25.0.7 and llvmpipe (LLVM 19.1.7, 256 bits). The window and 3D buffer were both 960 × 540, at fixed desktop HIGH, scale 1, 2× requested MSAA, 4096 submitted directional atlas and tree shadows enabled. The scene used the white Lada and automatic lamps. The harness hid the overlays, froze race processing and wind, and used a 1/60 s simulation step. The draw calls and timings were sampled with a real GL display.

The Touge Club circuit used terrain seed 1 and route seed 7. Fuji used the bundled Sakura Pro circuit. Both used the 01B kerb stations and production camera rigs. The capture harness fed 45 deterministic pairs to the production tyre-ribbon sampler so the strips cross bare asphalt and scoring paint. Each Golden Hour animation advances the car 0.35 m per pose along the kerb with the race camera snapped at every step. Playback uses 100 ms per frame. These sequences measure a camera-relative path independent of player input or frame rate.

The night control hides only the two spotlights for a second readback. Lens emission, ambient lighting, materials and projection stay fixed. A second series places the car 16 m earlier, centred in the driving lane, to isolate the beam on bare asphalt. Luminance uses Rec. 709 weights on display code values. The mask contains pixels where the **baseline** beam adds at least 4/255. The same mask is used for both mean gains. [Kerb station measurements](matched/headlights.csv) · [Lane measurements](lane/headlights.csv) · [Centre-lane on/off images](lane/)

The fixed caster uses the existing 01B bar and its eleven 3 × 3 probes. Both materials are exercised by the same sun with the caster hidden and visible. The race manifests also record each camera and car transform, preset, lens, sun rotation, cascade blend, lamp bits, geometry counters and frame-time summary. [Receiver image](matched/shadow-receivers.webp) · [Raw logs and manifests](data/) · [Frame times and draw calls](matched/cost.csv) · [Surface crop measurements](matched/surfaces.csv)

## Reproduction

Use the pinned engine and a working X11 display. Start with an isolated game data directory since the capture harness uses developer settings and the existing Touge builder. On the dispatched base, copy the Task 01F capture script into the base worktree so both revisions use the same harness. Run the following from each repository root, with a different absolute `run` directory for each revision.

```bash
run=/tmp/nitro-01f-after
mkdir -p "$run"/{frames,lane,data,config,cache}
export XDG_DATA_HOME="$run/data" XDG_CONFIG_HOME="$run/config" XDG_CACHE_HOME="$run/cache"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 BENCH_FRAMES=20
godot --headless --path game --import
gl=(godot --path game --display-driver x11 --rendering-driver opengl3 --audio-driver Dummy
    --disable-vsync --fixed-fps 60 --resolution 960x540 --script)
for track in fuji touge; do
    TRACK="$track" OUT_DIR="$run/frames" "${gl[@]}" res://tests/task01f_capture.gd
    TRACK="$track" OUT_DIR="$run/lane" LANE_BEAM=1 "${gl[@]}" res://tests/task01f_capture.gd
done
OUT_DIR="$run/frames" "${gl[@]}" res://tests/capture_shadow_receivers.gd
```

To reproduce the matrix with Pillow and NumPy, pass the two frame directories and an output path to `python3 tools/task01f_compare.py`. Pass `--lane` and the two lane directories for the second beam test. For the optional preview, apply the patch to a disposable copy of the candidate and run with `STILLS_ONLY=1`. For repeated same-scene timings run `res://tests/task01f_cost.gd` on the candidate with `TRACK`, `OUT_DIR`, `BENCH_FRAMES=20` and `BASE_SHADERS` set to the absolute pinned-base shader directory.
