"""Compare Touge A/B and Fuji A/B captures, then the separate quiet Touge A/B timings."""
import csv
import gzip
import hashlib
import json
from pathlib import Path
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

bridge_a, bridge_b, fuji_a, fuji_b, timing_a, timing_b, out = map(Path, sys.argv[1:])
out.mkdir(exist_ok=True, parents=True)
cameras = ("top-down", "chase", "chase-close")
presets = ("dawn", "day", "golden-hour", "night")
keys = [f"{camera}-{preset}" for camera in cameras for preset in presets]


def read_manifest(folder):
    return json.loads((folder / "capture.json").read_bytes())


def frame(folder, key):
    with Image.open(folder / f"{key}.png") as image:
        assert image.size == (960, 540)
        return image.convert("RGB")


def paired(a, b, key):
    result = Image.new("RGB", (1920, 540))
    result.paste(frame(a, key), (0, 0))
    result.paste(frame(b, key), (960, 0))
    return result


def shadow_mask(folder):
    lit = np.asarray(frame(folder, "top-down-day"), dtype=float).mean(axis=2)
    clear = np.asarray(frame(folder, "overhead-without-directional-shadows"), dtype=float).mean(axis=2)
    return (clear - lit > 5) & (clear - lit > 0.20 * clear)


timings = []
timing_runs = [read_manifest(folder) for folder in (timing_a, timing_b)]
for stage, folder in [("before", timing_a), ("after", timing_b)]:
    (out / f"timing-{stage}.json.gz").write_bytes(gzip.compress((folder / "capture.json").read_bytes(), mtime=0))
checksums = []
for course, a, b in [("touge", bridge_a, bridge_b), ("fuji", fuji_a, fuji_b)]:
    left, right = read_manifest(a), read_manifest(b)
    for field in ["adapter", "api", "resolution", "station_m"]:
        assert left[field] == right[field], (course, field)
    for field in ["atlas_submitted_px", "atlas_requested_px", "atlas_16_bits", "filter", "msaa_3d", "render_3d_px"]:
        assert left["quality"][field] == right["quality"][field], (course, field)
    for key in keys:
        assert left["poses"][key] == right["poses"][key], (course, key, "pose")
        case_a, case_b = left["cases"][key], right["cases"][key]
        opts = case_a.keys() - {"timing", "allocator_bytes"}
        assert all(case_a[k] == case_b[k] for k in opts), (course, key, "directional configuration")
        paired(a, b, key).save(out / f"{course}-{key}.webp", quality=90, method=4)
        if course == "touge":
            assert case_a["timing"]["shadow_primitives"] == case_b["timing"]["shadow_primitives"]
            for stage, run, original in zip(["before", "after"], timing_runs, [left, right]):
                state = run["cases"][key]
                assert run["poses"][key] == original["poses"][key]
                assert state["timing"]["shadow_primitives"] == original["cases"][key]["timing"]["shadow_primitives"]
                t = state["timing"]
                timings.append([key, stage, *[round(t[k], 3) for k in ["median_ms", "p95_ms", "fps"]],
                                t["visible_draws"], t["shadow_primitives"], state["allocator_bytes"], t["reported_video_bytes"]])
    for stage, folder in [("before", a), ("after", b)]:
        name = f"{course}-{stage}"
        (out / f"{name}.json.gz").write_bytes(gzip.compress((folder / "capture.json").read_bytes(), mtime=0))
        for png in sorted(folder.glob("*.png")):
            checksums.append(f"{hashlib.sha256(png.read_bytes()).hexdigest()}  {name}/{png.name}")

with (out / "performance.csv").open("w", newline="") as report:
    writer = csv.writer(report, lineterminator="\n")
    writer.writerow(["pose", "revision", "p50_ms", "p95_ms", "average_fps", "visible_draws", "shadow_primitives",
                     "godot_allocator_bytes", "godot_tracked_video_bytes"])
    writer.writerows(timings)
(out / "frame-sha256.txt").write_text("\n".join(checksums) + "\n")
overview = Image.new("RGB", (960, 600), (22, 25, 32))
labels = ImageDraw.Draw(overview)
for index, preset in enumerate(presets):
    key = "sky-" + preset
    paired(fuji_a, fuji_b, key).save(out / f"{key}.webp", quality=92, method=4)
    x, y = index % 2 * 480, index // 2 * 300
    labels.text((x + 10, y + 4), preset.replace("-", " ").upper(), fill="white", font=ImageFont.load_default(size=18))
    overview.paste(frame(fuji_b, key).resize((480, 270), Image.Resampling.LANCZOS), (x, y + 30))
overview.save(out / "four-looks.webp", quality=91)
for key in ["lower-stock", "lower-repeat", "overhead-without-directional-shadows"]:
    paired(bridge_a, bridge_b, key).save(out / f"{key}.webp", quality=91, method=4)
a, b = shadow_mask(bridge_a), shadow_mask(bridge_b)
overlap = np.count_nonzero(a & b) / np.count_nonzero(a | b)
summary = {"shadow_iou": overlap, "mask_before_px": int(a.sum()), "mask_after_px": int(b.sum()),
           "new_mask_px": int((b & ~a).sum()), "lost_mask_px": int((a & ~b).sum())}
for name, folder in [("before", bridge_a), ("after", bridge_b)]:
    log = ((timing_a if name == "before" else timing_b) / "render.log").read_text()
    summary[f"{name}_peak_rss_kib"] = int(re.search(r"peak_rss_kib (\d+)", log)[1])
    assert np.array_equal(frame(folder, "lower-stock"), frame(folder, "lower-repeat")), (name, "restored bridge")
    stock = np.asarray(frame(folder, "lower-stock"), dtype=int)
    for caster in ["vehicle", "barriers"]:
        without = np.asarray(frame(folder, "lower-without-" + caster), dtype=int)
        changed = np.abs(stock - without).max(axis=2) >= 4
        summary[f"{name}_lower_{caster}_delta4_px"] = int(changed.sum())
    raw = np.array(frame(folder, "cloud-00"), dtype=float)
    summary[f"{name}_60s_mean_abs_channel_delta"] = round(float(np.abs(raw - np.asarray(frame(folder, "cloud-60"))).mean()), 3)
frames = []
for seconds in [0, 15, 30, 45, 60]:
    key = f"cloud-{seconds:02d}"
    panel = paired(bridge_a, bridge_b, key).resize((1280, 360), Image.Resampling.LANCZOS)
    draw = ImageDraw.Draw(panel)
    draw.text((10, 8), f"Baseline   {seconds} s", stroke_width=2, stroke_fill="black", fill="white")
    draw.text((650, 8), f"Task 01   {seconds} s", stroke_width=2, stroke_fill="black", fill="white")
    frames.append(panel)
frames[0].save(out / "cloud-minute.webp", save_all=True, append_images=frames[1:], duration=1100, loop=0, quality=87)
(out / "comparison.json").write_text(json.dumps(summary, indent=2) + "\n")
print(json.dumps(summary, indent=2))
