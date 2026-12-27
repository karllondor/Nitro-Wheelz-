"""Compare two task01f_capture runs. Inputs are the original Godot PNGs and JSON."""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

TRACKS = ("fuji", "touge")
CAMERAS = ("top", "chase")
PRESETS = ("dawn", "day", "golden-hour", "night")
LUMA = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)


def pixels(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGB"))


def write_pair(before, after, dest, name, motion=False):
    stems = [f"{name}-{i:02d}" for i in range(12)] if motion else [name]
    frames = []
    for stem in stems:
        left = pixels(before / f"{stem}.png")
        right = pixels(after / f"{stem}.png")
        if left.shape != right.shape or left.shape != (540, 960, 3):
            raise ValueError(f"Unmatched viewport for {stem}")
        frames.append(Image.fromarray(np.concatenate((left, right), axis=1)))
    path = dest / f"{name}.webp"
    frames[0].save(path, lossless=True, method=3, save_all=motion,
                   append_images=frames[1:], duration=100, loop=0)
    # Keep the full-resolution RGB output of every readback recoverable.
    with Image.open(path) as packed:
        if packed.n_frames != len(frames):
            raise ValueError(f"Frame count mismatch in {path}")
        for i, frame in enumerate(frames):
            packed.seek(i)
            if packed.convert("RGB").tobytes() != frame.tobytes():
                raise ValueError(f"Lossy frame {i} in {path}")


def lamp_response(directory, stem):
    on = pixels(directory / f"{stem}.png").astype(np.float32)
    off = pixels(directory / f"{stem}-no-beams.png").astype(np.float32)
    return (on - off) @ LUMA


def write_rows(dest, rows):
    with dest.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def surface_rows(before, after):
    # Coordinates are half-open boxes on the native 960x540 race viewport.
    regions = [
        ("fuji-chase-day", "near asphalt", (30, 345, 175, 426)),
        ("touge-chase-day", "near asphalt", (34, 332, 138, 438)),
        ("fuji-top-day", "overhead asphalt", (80, 44, 245, 103)),
        ("fuji-top-day", "grass", (720, 240, 840, 330)),
    ]
    regions += [(f"fuji-top-{preset}", "inside scoring paint", (365, 380, 395, 391)) for preset in PRESETS]
    rows = []
    for stem, material, box in regions:
        crops = []
        for directory in (before, after):
            with Image.open(directory / f"{stem}.png") as image:
                crops.append(image.convert("RGB").crop(box))
        row = {"frame": stem, "surface": material, "xyxy": " ".join(map(str, box)),
               "identical_rgb": crops[0].tobytes() == crops[1].tobytes()}
        for label, crop in zip(("before", "after"), crops):
            rgb = np.asarray(crop)
            luma = rgb @ LUMA
            smooth = np.asarray(crop.filter(ImageFilter.GaussianBlur(2))) @ LUMA
            row[label + "_mean_rgb"] = " ".join(f"{v:.2f}" for v in rgb.mean(axis=(0, 1)))
            row[label + "_mean_luma"] = round(float(luma.mean()), 3)
            row[label + "_detail_mad_2px"] = round(float(np.abs(luma - smooth).mean()), 3)
        rows.append(row)
    return rows


def motion_rows(before, after):
    rows = []
    for track in TRACKS:
        for camera, box in (("top", (120, 55, 180, 94)), ("chase", (95, 335, 165, 390))):
            row = {"track": track, "camera": camera, "xyxy": " ".join(map(str, box))}
            for label, directory in (("before", before), ("after", after)):
                frames = []
                for i in range(12):
                    name = f"{track}-{camera}-golden-hour-motion-{i:02d}.png"
                    with Image.open(directory / name) as image:
                        frames.append(np.asarray(image.convert("RGB").crop(box)) @ LUMA)
                delta = np.abs(np.diff(frames, axis=0))
                for p in (95, 99):
                    row[f"{label}_abs_delta_p{p}"] = round(float(np.percentile(delta, p)), 3)
            rows.append(row)
    return rows


def compare(before, after, dest, lane):
    dest.mkdir(parents=True, exist_ok=True)
    costs = []
    lamps = []
    for track in TRACKS:
        base, candidate = [json.loads((d / f"{track}.json").read_text()) for d in (before, after)]
        for key in ("track", "station_m", "window", "engine", "api", "adapter", "rubber_pairs"):
            if base[key] != candidate[key]:
                raise ValueError(f"{track}: unmatched {key}")
        for key in ("msaa_3d", "render_scale", "filter", "atlas_submitted_px", "resolved", "tree_sun_shadows"):
            if base["quality"][key] != candidate["quality"][key]:
                raise ValueError(f"{track}: unmatched quality setting {key}")
        for camera in CAMERAS:
            for preset in ("night",) if lane else PRESETS:
                key = f"{camera}-{preset}"
                stem = f"{track}-{key}"
                a, b = base["views"][key], candidate["views"][key]
                if {k: v for k, v in a.items() if k != "bench"} != {k: v for k, v in b.items() if k != "bench"}:
                    raise ValueError(f"Pose or lighting mismatch in {stem}")
                write_pair(before, after, dest, stem)
                if not lane:
                    row = {"track": track, "view": key}
                    for counter in ("visible_draw_calls", "shadow_draw_calls", "visible_primitives", "shadow_primitives",
                                    "frame_ms_median", "frame_ms_p90", "texture_mem_mb"):
                        for label, view in (("before", a), ("after", b)):
                            row[f"{label}_{counter}"] = round(view["bench"][counter], 3)
                    costs.append(row)
                if preset == "golden-hour":
                    write_pair(before, after, dest, stem + "-motion", motion=True)
                if preset == "night":
                    if not a["light_bits"] & 1 or a["sun_shadow"]:
                        raise ValueError(f"Night light state mismatch in {stem}")
                    write_pair(before, after, dest, stem + "-no-beams")
                    old, new = [lamp_response(d, stem) for d in (before, after)]
                    mask = old >= 4.0
                    if not np.any(mask):
                        raise ValueError(f"Missing baseline beam in {stem}")
                    lamps.append({"track": track, "camera": camera, "base_pixels_delta_ge_4": int(mask.sum()),
                                  "after_pixels_delta_ge_4": int((new >= 4.0).sum()),
                                  "before_mean_delta_on_base_mask": round(float(old[mask].mean()), 3),
                                  "after_mean_delta_on_base_mask": round(float(new[mask].mean()), 3)})
    write_rows(dest / "headlights.csv", lamps)
    if costs:
        write_pair(before, after, dest, "shadow-receivers")
        write_rows(dest / "cost.csv", costs)
        write_rows(dest / "surfaces.csv", surface_rows(before, after))
        write_rows(dest / "motion.csv", motion_rows(before, after))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("before", "after", "out"):
        parser.add_argument(arg, type=Path)
    parser.add_argument("--lane", action="store_true", help="analyse the centred NIGHT beam controls")
    args = parser.parse_args()
    compare(args.before, args.after, args.out, args.lane)
