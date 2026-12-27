"""Summarize paired Task 01E Godot manifests and lossless PNG captures."""
import argparse
import csv
import json
import math
from pathlib import Path
from statistics import median

import numpy as np
from PIL import Image


def write_csv(path, rows):
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def image(path):
    with Image.open(path) as frame:
        return np.asarray(frame.convert("RGB"), dtype=np.int16)


def timing(directory, label, suffix):
    record = json.loads((directory / f"{label}-{suffix}").read_text())
    result = {}
    for view, shot in record["shots"].items():
        for workload, batch in shot["bench"].items():
            samples = list(zip(*batch["samples"]))
            ordered = sorted(samples[0])
            n = len(ordered)
            result[view, workload] = {
                "median_ms": median(ordered),
                "p95_ms": ordered[math.ceil(n * 0.95) - 1],
                "p99_ms": ordered[math.ceil(n * 0.99) - 1],
                **{name: median(col) for name, col in zip(batch["columns"][1:], samples[1:])},
                "texture_bytes": batch["texture_bytes"],
                "video_bytes": batch["video_bytes"],
            }
    return record, result


def compare(base, candidate, destination, other="candidate"):
    times, pixels = [], []
    for path in sorted(candidate.glob(f"{other}-*.json")):
        suffix = path.name.removeprefix(other + "-")
        original, a = timing(base, "base", suffix)
        updated, b = timing(candidate, other, suffix)
        for key in ("track", "adapter", "engine", "window", "msaa_3d"):
            if original[key] != updated[key]:
                raise ValueError(f"Unmatched {key} in {suffix}")
        for view, workload in b:
            for key in ("cam_pos", "blend", "split_1", "car_rect", "sun_rot"):
                if original["shots"][view][key] != updated["shots"][view][key]:
                    raise ValueError(f"Unmatched {key} in {view}")
            if workload == "driving":
                for key in ("end_position", "end_heading"):
                    if original["shots"][view]["bench"][workload][key] != updated["shots"][view]["bench"][workload][key]:
                        raise ValueError(f"Unmatched trajectory in {view}")
            row = {"track": updated["track"], "view": view, "workload": workload}
            for key in b[view, workload]:
                row[f"base_{key}"] = a[view, workload][key]
                row[f"{other}_{key}"] = b[view, workload][key]
            times.append(row)
    for path in sorted(candidate.glob(f"{other}-*-lit.png")):
        stem = path.name.removeprefix(other + "-").removesuffix("-lit.png")
        a = image(base / f"base-{stem}-lit.png")
        b = image(path)
        clear_a = image(base / f"base-{stem}-clear.png")
        clear_b = image(candidate / f"{other}-{stem}-clear.png")
        # Signed mean RGB car-cast signal with all other casters still active.
        mask_a = (clear_a - a).mean(axis=2)
        mask_b = (clear_b - b).mean(axis=2)
        union = (mask_a > 8) | (mask_b > 8)
        pixels.append({
            "pose": stem,
            "clear_different_pixels": int((clear_a != clear_b).any(axis=2).sum()),
            "lit_different_pixels": int((a != b).any(axis=2).sum()),
            "lit_max_channel_delta": int(np.abs(a-b).max()),
            "base_shadow_mass": round(mask_a.sum(), 3),
            f"{other}_shadow_mass": round(mask_b.sum(), 3),
            "relative_shadow_L1": round(np.abs(mask_a-mask_b).sum()/np.abs(mask_a).sum(), 8),
            "shadow_IoU_above_8": round(((mask_a > 8) & (mask_b > 8)).sum()/union.sum(), 8),
        })
    if not times or not pixels:
        raise ValueError("No paired views")
    destination.mkdir(parents=True, exist_ok=True)
    write_csv(destination / "timings.csv", times)
    write_csv(destination / "shadows.csv", pixels)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--label", default="candidate")
    args = parser.parse_args()
    compare(args.base, args.candidate, args.out, args.label)
