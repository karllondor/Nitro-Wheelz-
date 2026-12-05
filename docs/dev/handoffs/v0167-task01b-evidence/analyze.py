"""Summarize the two counterbalanced blocks and assemble the native frame comparisons."""
import argparse
import csv
import gzip
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

STATES = ("original", "previous", "on", "off")
LABELS = ("Original atmosphere", "PR 116 before polish", "Task 01B · clouds ON", "Task 01B · clouds OFF")
PRESETS = ("dawn", "day", "golden-hour", "night")
CAMERAS = ("top-down", "chase", "chase-close")
KEYS = [f"{camera}-{preset}" for camera in CAMERAS for preset in PRESETS]
FONT = ImageFont.load_default(size=20)


def manifest(folder):
    return json.loads((folder / "capture.json").read_bytes())


def summary(samples):
    return dict(p50_ms=round(float(np.median(samples)), 2), p95_ms=round(float(np.percentile(samples, 95)), 2),
                fps=round(1000 / float(np.mean(samples)), 3), intervals=len(samples))


def read_frame(folder, name):
    with Image.open(folder / (name + ".png")) as image:
        assert image.size == (960, 540)
        return image.convert("RGB")


def pixel_data(folder, name):
    return np.array(read_frame(folder, name), dtype=np.int16)


def panel(images, labels, columns=2):
    width, height = images[0].size
    header = 32
    result = Image.new("RGB", (columns * width, ((len(images) + columns - 1) // columns) * (height + header)), "#1b2028")
    draw = ImageDraw.Draw(result)
    for i, (frame, label) in enumerate(zip(images, labels)):
        x, y = i % columns * width, i // columns * (height + header)
        draw.text((x + 12, y + 4), label, fill="#f6f6f4", font=FONT)
        result.paste(frame, (x, y + header))
    return result


def benchmark(run, out):
    rows, stats, raw = [], {}, {}
    baseline = manifest(run / "a-original")
    for state in STATES:
        all_samples = []
        by_camera = {camera: [] for camera in CAMERAS}
        blocks, rss, allocator, video = {}, [], [], []
        for block in ("a", "b"):
            folder = run / (block + "-" + state)
            current = manifest(folder)
            raw[folder.name] = current
            for field in ("station_m", "resolution", "api", "adapter"):
                assert baseline[field] == current[field], (field, folder)
            for field in ("atlas_submitted_px", "atlas_requested_px", "atlas_16_bits", "filter", "msaa_3d", "render_3d_px"):
                assert baseline["quality"][field] == current["quality"][field], (field, folder)
            if state in ("on", "off"):
                assert current["animated_clouds"] == (state == "on")
            rss.append(int(re.search(r"peak_rss_kib (\d+)", (folder / "render.log").read_text())[1]) / 1024)
            block_samples = []
            for camera in CAMERAS:
                for preset in PRESETS:
                    key = camera + "-" + preset
                    case, ref = current["cases"][key], baseline["cases"][key]
                    assert current["poses"][key] == baseline["poses"][key], (key, "pose", folder)
                    assert all(case[k] == ref[k] for k in ref.keys() - {"timing", "allocator_bytes"}), (key, "sun", folder)
                    timing = case["timing"]
                    assert timing["shadow_primitives"] == ref["timing"]["shadow_primitives"], (key, folder)
                    draws = timing["visible_draws"] - ref["timing"]["visible_draws"]
                    expected = state in ("previous", "on") and (state != "on" or key != "top-down-night")
                    assert draws == int(expected), (key, folder, draws)
                    samples = timing["samples_ms"]
                    assert len(samples) == 24
                    block_samples.extend(samples)
                    by_camera[camera].extend(samples)
                    allocator.append(case["allocator_bytes"] / 2**20)
                    video.append(timing["reported_video_bytes"] / 2**20)
                    rows.append([state, block, camera, preset, *summary(samples).values(), timing["visible_draws"], timing["shadow_primitives"]])
            blocks[block] = summary(block_samples)
            all_samples.extend(block_samples)
        stats[state] = {"overall": summary(all_samples), "blocks": blocks,
                        "cameras": {k: summary(v) for k, v in by_camera.items()},
                        "process_peak_rss_mib": rss, "allocator_peak_mib": round(max(allocator), 2),
                        "video_peak_mib": round(max(video), 2)}
    with (out / "per-pose.csv").open("w", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(["state", "block", "camera", "preset", "p50_ms", "p95_ms", "fps", "intervals", "visible_draws", "shadow_primitives"])
        writer.writerows(rows)
    controls = {}
    for folder in ("cost-previous", "cost-final", "cost-static"):
        data = manifest(run / folder)
        raw[folder] = data
        controls[folder] = {k: summary([x for rep in v for x in rep["samples_ms"]]) for k, v in data["cases"].items()}
    (out / "timings.json.gz").write_bytes(gzip.compress(json.dumps(raw, separators=(",", ":")).encode(), mtime=0))
    return {"frame_time": stats, "controls": controls}


def images(run, original_fuji, out):
    fuji = [original_fuji, run / "vista-previous", run / "final-vista-on", run / "final-vista-off"]
    for course, folders in [("fuji", fuji), ("touge", [run / ("a-" + state) for state in STATES])]:
        manifests = [manifest(d) for d in folders]
        keys = KEYS + (["sky-" + p for p in PRESETS] if course == "fuji" else [])
        for key in keys:
            assert all(m["poses"][key] == manifests[0]["poses"][key] for m in manifests)
            panel([read_frame(d, key) for d in folders], LABELS).save(out / f"{course}-{key}.webp", quality=89, method=3)
    overview = [read_frame(fuji[2], "sky-" + p).resize((480,270), Image.Resampling.LANCZOS) for p in PRESETS]
    panel(overview, [p.upper().replace("-", " ") for p in PRESETS]).save(out / "four-skies.webp", quality=92)
    prior, final = fuji[1:3]
    left, right = [pixel_data(d, "sky-dawn") for d in (prior, final)]
    bare_a, bare_b = [pixel_data(d, "dawn-without-event-paint") for d in (prior, final)]
    assert np.array_equal(left, pixel_data(prior,"dawn-restored-paint"))
    assert np.array_equal(right, pixel_data(final,"dawn-restored-paint"))
    r, g, b = left.astype(float).transpose(2,0,1)
    pink = (r > 1.7*g) & (b > 1.4*g) & (r > b) & (r > 120)
    pink[:310] = False
    identified = pink & (np.abs(left-bare_a).max(axis=2) > 12)
    def saturation(pixels):
        hi = pixels.max(axis=-1)
        return round(float(np.mean((hi - pixels.min(axis=-1)) / np.maximum(1, hi))), 4)
    paint = {"queried_pink_px": int(pink.sum()), "event_paint_px": int(identified.sum()),
             "identified_fraction": round(float(identified.sum()/pink.sum()), 5),
             "prior_mean_rgb": left[identified].mean(axis=0).round(2).tolist(),
             "final_mean_rgb": right[identified].mean(axis=0).round(2).tolist(),
             "prior_saturation": saturation(left[identified]), "final_saturation": saturation(right[identified]),
             "restored_exact": True, "final_hidden_change_fraction": round(float((np.abs(right-bare_b).max(axis=2)[identified] > 12).mean()), 5),
             "sky_band_prior_saturation": saturation(left[20:215]), "sky_band_final_saturation": saturation(right[20:215])}
    assert paint["identified_fraction"] > 0.99 and paint["final_hidden_change_fraction"] > 0.99
    assert paint["final_saturation"] < paint["prior_saturation"]
    assert paint["sky_band_final_saturation"] < paint["sky_band_prior_saturation"]
    panel([Image.fromarray(a.astype("uint8")).crop((0,310,960,540)) for a in (left,right,bare_a,bare_b)],
          ["PR 116 · paint", "Task 01B · paint", "PR 116 · mesh hidden", "Task 01B · mesh hidden"]).save(out/"transfer-zone.webp",quality=93)
    def mask(folder):
        shadow = pixel_data(folder,"top-down-day").mean(axis=2)
        clear = pixel_data(folder,"overhead-without-directional-shadows").mean(axis=2)
        return (clear-shadow > 5) & (clear-shadow > 0.2*clear)
    old, new = [mask(run / d) for d in ("a-previous","a-on")]
    geometry = {"day_shadow_mask_iou": round(float((old & new).sum() / (old | new).sum()),5)}
    for stage in ("previous","on","off"):
        folder=run/("a-"+stage)
        stock=pixel_data(folder,"lower-stock")
        assert np.array_equal(stock,pixel_data(folder,"lower-repeat"))
        geometry[stage+"_underside_vehicle_pixels_delta4"] = int((np.abs(stock-pixel_data(folder,"lower-without-vehicle")).max(axis=2)>=4).sum())
    refl = {}
    for preset in ("day","night"):
        sky,disabled=[pixel_data(run/"cost-static",preset+"-"+k) for k in ("sky","no-ibl")]
        delta = np.abs(sky-disabled)
        refl[preset] = {"mean_abs_channel_levels":round(float(delta.mean()),3),
                        "p99_channel_levels":float(np.percentile(delta,99)),
                        "car_box_mean_abs_levels":round(float(delta[315:490,364:596].mean()),3)}
    return {"paint":paint,"directional":geometry,"static_reflection":refl}


if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run_root",type=Path)
    parser.add_argument("original_fuji",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    result=benchmark(args.run_root,args.output)
    result.update(images(args.run_root,args.original_fuji,args.output))
    (args.output/"measurements.json").write_text(json.dumps(result,indent=2)+"\n")
