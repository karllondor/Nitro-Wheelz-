"""Check raw Task 02B capture directories. Requires Pillow.

Example: python check_captures.py --before /tmp/base --after /tmp/candidate \
             --audit /tmp/high-touge --audit /tmp/high-ojcow
Both revisions have {touge,ojcow}-{probe,motion} subdirectories. Each audit
argument identifies one AUDIT=1 output directory.
"""

import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageStat


def load_rgb(path):
    with Image.open(path) as frame:
        return frame.convert("RGB")


def check_matching_poses(before, after, site, mode):
    folder = f"{site}-{mode}"
    base = json.loads((before / folder / "capture.json").read_text())
    current = json.loads((after / folder / "capture.json").read_text())
    for field in ("arc_m", "index", "poses", "resolution"):
        if base[field] != current[field]:
            raise ValueError(f"{folder}: unmatched {field}")
    for run in (base, current):
        quality = run["quality"]
        if (quality["atlas_requested_px"], quality["atlas_submitted_px"]) != (4096, 4096):
            raise ValueError(f"{folder}: expected fixed HIGH 4096")
    if mode == "probe":
        for directory in (before, after):
            stock = load_rgb(directory / folder / "lower-stock.png")
            restored = load_rgb(directory / folder / "lower-repeat.png")
            if ImageChops.difference(stock, restored).getbbox():
                raise ValueError(f"{directory / folder}: caster restore changed the frame")


def check_surface_regions(before, after):
    view = Path("touge-probe/top-down-day.png")
    base, current = (load_rgb(directory / view) for directory in (before, after))
    if base.size != (540, 900) or current.size != base.size:
        raise ValueError("The fixed pixel regions require native 540 x 900 frames")
    for label, region in [("roof", (253, 382, 284, 443)), ("asphalt", (273, 262, 327, 307))]:
        if ImageChops.difference(base.crop(region), current.crop(region)).getbbox():
            raise ValueError(f"Touge DAY: unexpected change in the {label} control")
    terrain = (70, 388, 125, 450)
    brightness = [ImageStat.Stat(frame.crop(terrain).convert("L")).mean[0] for frame in (base, current)]
    if brightness[0] - brightness[1] < 20:
        raise ValueError("Touge DAY: classified deck did not shade the ground witness")


def check_projection(directory):
    for name in ("bridge", "venue"):
        for preset in ("day", "dawn", "golden-hour", "night"):
            prefix = directory / f"{name}-{preset}"
            on, off, repeat = (load_rgb(f"{prefix}-{state}.png") for state in ("on", "off", "repeat"))
            if ImageChops.difference(on, repeat).getbbox():
                raise ValueError(f"{prefix}: repeat differs")
            red, green, blue = ImageChops.difference(on, off).split()
            peak_delta = ImageChops.lighter(red, ImageChops.lighter(green, blue))
            changed_pixels = sum(peak_delta.histogram()[10:])
            if preset == "night" and changed_pixels:
                raise ValueError(f"{prefix}: inactive directional sun changed the frame")
            if preset != "night" and changed_pixels < 6:
                raise ValueError(f"{prefix}: missing directional projection")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", required=True, type=Path)
    parser.add_argument("--after", required=True, type=Path)
    parser.add_argument("--audit", action="append", type=Path, default=[])
    args = parser.parse_args()
    for site in ("touge", "ojcow"):
        for mode in ("probe", "motion"):
            check_matching_poses(args.before, args.after, site, mode)
    check_surface_regions(args.before, args.after)
    for directory in args.audit:
        check_projection(directory)
    print("PASS: matched poses, restored frames, asphalt, roof and lower-terrain controls")
