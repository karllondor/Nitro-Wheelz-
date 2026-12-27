"""Measure car-only projected shadows in matched Task C native captures.

Run with the C1 capture root, C2 capture root and a results directory.
Each root must contain fuji-blue and touge-blue. Requires NumPy, Pillow and SciPy.
"""
import argparse
import csv
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import binary_erosion, gaussian_filter, map_coordinates

LUMA = np.array([0.2126, 0.7152, 0.0722])


def rgb(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGB"), dtype=np.int16)


def down_sun_axis(case, pose):
    # Godot prints the two screen-plane camera basis axes first.
    axes = re.findall(r"\(([^)]+)\)", pose["camera"])
    camera_x, camera_y = [np.fromstring(axis, sep=",") for axis in axes[:2]]
    azimuth = np.deg2rad(case["sun_rot"][1])
    ground = -np.array([np.sin(azimuth), 0, np.cos(azimuth)])
    screen = np.array([camera_x @ ground, -camera_y @ ground])
    return screen / np.linalg.norm(screen)


def transition_width(profile, offsets):
    inside = np.median(profile[:8])
    outside = np.median(profile[-8:])
    contrast = inside - outside
    if contrast < 10 or outside > 2:
        return None
    if max(np.ptp(profile[:8]), np.ptp(profile[-8:])) > 0.18 * contrast:
        return None
    normalized = (profile - outside) / contrast
    if np.max(np.diff(normalized)) > 0.12:
        return None
    intersections = []
    for level in (0.8, 0.2):
        crossings = np.where((normalized[:-1] >= level) & (normalized[1:] < level))[0]
        if len(crossings) != 1:
            return None
        i = crossings[0]
        fraction = (normalized[i] - level) / (normalized[i] - normalized[i + 1])
        intersections.append(offsets[i] + (offsets[i + 1] - offsets[i]) * fraction)
    return intersections[1] - intersections[0]


def measure_mask(delta, axis):
    mask = delta >= 6
    y, x = np.where(mask)
    if len(x) < 20:
        raise ValueError("Insufficient visible car shadow at this heading")
    tip = np.percentile(x * axis[0] + y * axis[1], 98)

    # Measure only the down-sun portion of the silhouette. Keep profiles
    # with two stable plateaus and unique 80% and 20% crossings.
    y, x = np.where(mask & ~binary_erosion(mask))
    distance = x * axis[0] + y * axis[1]
    keep = distance >= np.percentile(distance, 70)
    y, x = y[keep], x[keep]
    gy, gx = np.gradient(gaussian_filter(mask.astype(float), 1.25))
    dy, dx = -gy[y, x], -gx[y, x]
    norm = np.hypot(dx, dy)
    valid = norm > 0.05
    y, x = y[valid], x[valid]
    dy, dx = dy[valid] / norm[valid], dx[valid] / norm[valid]
    offsets = np.arange(-4.0, 4.01, 0.125)
    profiles = map_coordinates(delta, [y[:, None] + dy[:, None] * offsets,
                                       x[:, None] + dx[:, None] * offsets], order=1)
    widths = [transition_width(p, offsets) for p in profiles]
    return tip, [width for width in widths if width is not None]


def write_table(path, headers, rows):
    with path.open("w", newline="") as file:
        writer = csv.writer(file, lineterminator="\n")
        writer.writerow(headers.split())
        writer.writerows(rows)


def compare(before, after, output, road_centre=False):
    tips, widths, day = [], [], []
    for track in ("fuji", "touge"):
        sources = [root / (track + "-blue") for root in (before, after)]
        manifests = [json.loads((src / "capture.json").read_text()) for src in sources]
        if manifests[0]["poses"] != manifests[1]["poses"]:
            raise ValueError(f"Unmatched camera or vehicle pose on {track}")
        for manifest in manifests:
            if manifest["quality"]["atlas_submitted_px"] != 4096:
                raise ValueError(f"Unexpected shadow atlas on {track}")
        cameras = () if road_centre else ("top", "chase", "chase-close")
        expected_cases = 2 if road_centre else 9
        if len(manifests[0]["cases"]) != expected_cases or len(manifests[1]["cases"]) != expected_cases:
            raise ValueError(f"Unexpected case count for {track}")
        for camera in cameras:
            frames = [rgb(s / f"{camera}-day-station.png") for s in sources]
            delta = np.abs(frames[0] - frames[1])
            day.append(dict(track=track, camera=camera, maximum_channel_delta=int(delta.max()),
                            mean_abs_channel_delta=float(delta.mean()), pixels_over_3=int((delta.max(axis=2) > 3).sum())))
        for preset in ("dawn", "golden-hour"):
            key = "top-" + preset
            axis = down_sun_axis(manifests[0]["cases"][key], manifests[0]["poses"][key + "-station"])
            per_stage = [[], []]
            for i in range(16):
                stem = f"{key}-yaw{i:02}"
                projections = []
                for stage, source in enumerate(sources):
                    delta = (rgb(source / (stem + "-control.png")) - rgb(source / (stem + ".png"))) @ LUMA
                    tip, samples = measure_mask(delta, axis)
                    projections.append(tip)
                    per_stage[stage].extend(samples)
                tips.append((track, preset, i * 22.5, round(projections[0] - projections[1], 3)))
            for phase, samples in zip(("c1", "c2"), per_stage):
                if not samples:
                    raise ValueError(f"No measurable {track} {preset} {phase} edges")
                widths.append((track, phase, preset, len(samples), *np.round(np.percentile(samples, [25, 50, 75]), 3)))
    output.mkdir(parents=True, exist_ok=True)
    write_table(output / "projected-tip.csv", "track preset yaw_deg inward_tip_shift_px", tips)
    write_table(output / "edge-width.csv", "track phase preset accepted_profiles p25_px median_px p75_px", widths)
    if day:
        (output / "day-control.json").write_text(json.dumps(day, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("before", "after", "output"):
        parser.add_argument(name, type=Path)
    parser.add_argument("--road-centre", action="store_true", help="compare the focused road-centre yaw series")
    args = parser.parse_args()
    compare(args.before, args.after, args.output, args.road_centre)
