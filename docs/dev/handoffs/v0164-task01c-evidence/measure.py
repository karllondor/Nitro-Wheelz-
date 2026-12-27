"""Summarize the fixed 960x540 Task 01C captures. See the handoff for run labels."""
import argparse
import csv
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PRIMARY = "chase-golden-hour"
LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)
SIZES = {"base": 4096, "atlas8": 8192, "atlas16": 16384, "repeat4096": 4096,
         "repeat8192": 8192, "repeat16384": 16384, "near26": 4096, "near36": 4096,
         "near36a8": 8192, "trial8": 8192, "measured": 4096}


def rgb(path):
    with Image.open(path) as image:
        return image.convert("RGB")


def caster_mask(stem, control):
    on, off = (np.array(rgb(f"{stem}-{suffix}.png"), np.float32) for suffix in ("lit", control))
    return np.maximum(0, (off - on) @ LUMA)


def edge(line):
    # Scan from full shadow to light. Normalize by the local full-shadow signal.
    level = line / line[:7].mean()

    def crossing(fraction):
        i = np.flatnonzero((level[:-1] >= fraction) & (level[1:] < fraction))[0]
        return i + (level[i] - fraction) / (level[i] - level[i + 1])

    return [crossing(0.1) - crossing(0.9), crossing(0.5)]


def analyze_edges(stem):
    car = np.stack([caster_mask(f"{stem}-drive{i:02d}", "no-car-shadow") for i in range(9)])
    # Twelve unoccluded vertical transects across the white kerb beside the car.
    traces = np.array([[edge(line) for line in pose[349:375, 506:518].T] for pose in car])
    barrier = caster_mask(stem, "no-barrier-shadow")
    # Thirteen horizontal transects through the barrier projection on the slope.
    wall = np.array([edge(line) for line in barrier[394:407, 670:742]])
    mass = car.sum(axis=(1, 2))
    return dict(car_width_px=float(np.median(traces[0, :, 0])),
                barrier_width_px=float(np.median(wall[:, 0])),
                car_edge_step_px=float(np.abs(np.diff(traces[:, :, 1], axis=0)).mean()),
                car_mass_cv_pct=float(100 * mass.std() / mass.mean()))


def write_tables(raw, out):
    runs, matrix, edges = [], [], {}
    references = {track: json.loads((raw / f"base-{track}.json").read_text())
                  for track in ("touge", "fuji_speedway_short")}
    for path in sorted(raw.glob("*.json")):
        run = json.loads(path.read_text())
        label = run.get("label")
        if label not in SIZES:
            continue
        track = run["track"]
        settings = {k: run[k] for k in ("label", "track", "kerb_arc_m", "engine", "adapter", "api",
                    "window", "viewport", "msaa_3d", "scaling_3d_scale", "tree_shadows", "quality")}
        baseline = references[track]
        for field in ("kerb_arc_m", "engine", "adapter", "api", "window", "viewport", "msaa_3d",
                      "scaling_3d_scale", "tree_shadows"):
            if baseline[field] != run[field]:
                raise ValueError(f"unmatched {field} in {label}/{track}")
        for field in ("filter", "atlas_16_bits"):
            if run["quality"][field] != baseline["quality"][field]:
                raise ValueError(f"unmatched {field} in {label}/{track}")
        settings["atlas_override"] = run.get("atlas_override")
        settings["shots"] = {}
        for shot, info in run["shots"].items():
            reference = baseline["shots"][shot]
            for field in ("cam_pos", "camera", "ortho", "fov", "size", "near", "far", "sun_rot", "mode",
                          "max_distance", "fade_start", "blend", "pancake", "bias", "normal_bias", "blur"):
                if reference[field] != info[field]:
                    raise ValueError(f"unmatched {field} in {label}/{track}/{shot}")
            if label in ("atlas8", "atlas16", "repeat4096", "repeat8192", "repeat16384", "measured"):
                if reference["split_1"] != info["split_1"]:
                    raise ValueError(f"unexpected split change in {label}/{track}/{shot}")
            stem = raw / f"{label}-{track}-{shot}"
            flat = rgb(f"{stem}-flat.png").tobytes()
            base_flat = rgb(raw / f"base-{track}-{shot}-flat.png").tobytes()
            if flat != base_flat:
                raise ValueError(f"unshadowed control differs: {stem}")
            bench = info["bench"]
            settings["shots"][shot] = {**info, "flat_rgb_sha256": hashlib.sha256(flat).hexdigest(),
                "lit_rgb_sha256": hashlib.sha256(rgb(f"{stem}-lit.png").tobytes()).hexdigest()}
            matrix.append(dict(run=label, track=track, view=shot, atlas_px=SIZES[label],
                frame_median_ms=bench["frame_ms_median"], p90_ms=bench["frame_ms_p90"],
                p95_ms=bench["frame_ms_p95"], visible_draws=bench["visible_draw_calls"],
                shadow_draws=bench["shadow_draw_calls"], visible_primitives=bench["visible_primitives"],
                shadow_primitives=bench["shadow_primitives"], video_bytes=bench["video_mem_bytes"],
                texture_bytes=bench["texture_mem_bytes"], identical_flat=True))
            if Path(f"{stem}-no-barrier-shadow.png").exists():
                edges[label] = analyze_edges(stem)
        runs.append(settings)
    with (out / "matrix.csv").open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(matrix[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(matrix)
    (out / "runs.json").write_text(json.dumps(runs, separators=(",", ":")) + "\n")
    (out / "edges.json").write_text(json.dumps(edges, indent=2) + "\n")
    return edges


def figure(raw, out, edges):
    columns = [("repeat4096", "4096", "01B baseline"), ("repeat8192", "8192", "Atlas only"),
               ("trial8", "8192", "HIGH candidate"), ("repeat16384", "16384", "Atlas only")]
    stems = [raw / f"{label}-touge-{PRIMARY}" for label, _, _ in columns]
    canvas = Image.new("RGB", (1024, 558), "#171b21")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.truetype("DejaVuSans.ttf", 16)
    title = ImageFont.truetype("DejaVuSans-Bold.ttf", 21)
    small = ImageFont.truetype("DejaVuSans.ttf", 13)
    draw.text((14, 8), "Touge Circuit   /   Golden Hour   /   CHASE", font=title)
    draw.text((14, 38), "960 × 540  ·  scale 1  ·  MSAA 2× requested (4 samples on Mesa)  ·  PCF13  ·  D16  ·  trees on", font=font)
    draw.text((14, 74), "Car projection across the right kerb", font=font)
    for i, (stem, (label, size, desc)) in enumerate(zip(stems, columns)):
        x = 14 + 254 * i
        draw.text((x, 104), size + "   " + desc, font=font)
        view = rgb(f"{stem}-lit.png")
        canvas.paste(view.crop((438, 293, 556, 381)).resize((236, 176), Image.Resampling.NEAREST), (x, 132))
        draw.text((x, 314), "Edge width  %.2f px" % edges[label]["car_width_px"], font=small)
        canvas.paste(view.crop((649, 373, 767, 442)).resize((236, 138), Image.Resampling.NEAREST), (x, 376))
        draw.text((x, 520), "Edge width  %.2f px" % edges[label]["barrier_width_px"], font=small)
    draw.text((14, 348), "Barrier projection on the slope outside the right kerb", font=font)
    canvas.save(out / "shadow-edges.png")
    gallery = Image.new("RGB", (852, 4 * 260 + 38), "#171b21")
    ink = ImageDraw.Draw(gallery)
    for j, (track, name) in enumerate([("touge", "Touge Circuit"), ("fuji_speedway_short", "Fuji Speedway Short")]):
        x = j * 426 + 5
        ink.text((x, 6), name, font=title)
        for i, shot in enumerate(["chase-day", PRIMARY, "top-day", "top-golden-hour"]):
            y = 38 + i * 260
            ink.text((x, y), shot.replace("-", " ").upper(), font=small)
            gallery.paste(rgb(raw / f"trial8-{track}-{shot}-lit.png").resize((416, 234), Image.Resampling.LANCZOS), (x, y+19))
    gallery.save(out / "circuits.jpg", quality=83)
    # Nine synchronized discrete poses, lit above and car-only shadow signal below.
    frames = []
    for i in range(9):
        frame = Image.new("RGB", (848, 359), "#171b21")
        ink = ImageDraw.Draw(frame)
        for j, (stem, (_, size, desc)) in enumerate(zip(stems, columns)):
            x = 8 + j * 210
            prefix = f"{stem}-drive{i:02d}"
            ink.text((x, 7), f"{size}  {desc}", font=small)
            box = (450, 298, 549, 378)
            lit = rgb(prefix + "-lit.png").crop(box).resize((198, 160), Image.Resampling.NEAREST)
            mask = Image.fromarray(np.uint8(np.clip(caster_mask(prefix, "no-car-shadow") * 2, 0, 255)))
            frame.paste(lit, (x, 29))
            frame.paste(mask.crop(box).resize(lit.size, Image.Resampling.NEAREST), (x, 192))
        frames.append(frame)
    frames[0].save(out / "motion.webp", save_all=True, append_images=frames[1:], lossless=True,
                   duration=230, loop=0, method=4)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    edges = write_tables(args.raw, args.out)
    figure(args.raw, args.out, edges)
    for metric in ("car_width_px", "barrier_width_px", "car_mass_cv_pct"):
        if not edges["repeat16384"][metric] < edges["repeat8192"][metric] < edges["repeat4096"][metric]:
            raise ValueError(f"atlas-only progression failed for {metric}")
        if edges["trial8"][metric] >= edges["repeat8192"][metric]:
            raise ValueError(f"the 8192 fit failed to improve {metric}")
    if edges["trial8"]["car_edge_step_px"] >= edges["repeat8192"]["car_edge_step_px"]:
        raise ValueError("the revised 8192 fit increased local contour motion")
    print("PASS: matched controls, two measured shadow edges and nine-pose motion regression")
