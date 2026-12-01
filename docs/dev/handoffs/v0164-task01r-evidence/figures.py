"""Task 01R evidence figures. Usage: python3 -I figures.py RAW_DIR OUT_DIR [PARK_DIR]

Crops are 1:1 source pixels enlarged with nearest-neighbour (no resampling blur). The car
and barrier boxes are the Task 01C boxes for the 960x540 Touge chase / Golden Hour pose.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
BG = "#171b21"


def rgb(path):
    with Image.open(path) as image:
        return image.convert("RGB")


def font(size, bold=False):
    return ImageFont.truetype(BOLD if bold else FONT, size)


def car_mask(stem):
    on, off = (np.array(rgb(f"{stem}-{s}.png"), np.float32) for s in ("lit", "no-car-shadow"))
    return np.maximum(0, (off - on) @ LUMA)


def chase_edges(raw, out, metrics):
    columns = [("base", "4096 blended", "HIGH today, 32 MiB"), ("base8", "8192 blended", "ULTRA today, 128 MiB"),
               ("astra8", "8192 blended, 36 m", "01C HIGH candidate"), ("cand", "4096 unblended", "01R HIGH, 32 MiB"),
               ("cand8", "8192 unblended", "01R ULTRA, 128 MiB"), ("cand16", "16384 unblended", "reference, 512 MiB")]
    columns = [c for c in columns if (raw / f"{c[0]}-touge-chase-golden-hour-drive00-lit.png").exists()]
    width = 14 + 238 * len(columns)
    canvas = Image.new("RGB", (width, 560), BG)
    ink = ImageDraw.Draw(canvas)
    ink.text((14, 8), "Touge Circuit / Golden Hour / CHASE  -  matched 01C pose, 960 x 540, HIGH image settings, trees on", font=font(18, True), fill="white")
    ink.text((14, 36), "Mesa llvmpipe (software GL). Same atlas memory in columns 1/4 and 2/5. Numbers: Task 01C edge metric (px, lower = sharper).", font=font(14), fill="#c8ccd2")
    for i, (label, title, sub) in enumerate(columns):
        x = 14 + 238 * i
        m = metrics.get(f"{label}/touge/chase-golden-hour", {})
        ink.text((x, 66), title, font=font(15, True), fill="white")
        ink.text((x, 86), sub, font=font(13), fill="#c8ccd2")
        view = rgb(raw / f"{label}-touge-chase-golden-hour-drive00-lit.png")
        canvas.paste(view.crop((438, 293, 556, 381)).resize((228, 170), Image.Resampling.NEAREST), (x, 110))
        ink.text((x, 284), "car edge %.2f px  CV %.2f%%" % (m.get("astra_car_width_px", float("nan")), m.get("astra_car_mass_cv_pct", float("nan"))), font=font(13), fill="white")
        canvas.paste(view.crop((649, 373, 767, 442)).resize((228, 133), Image.Resampling.NEAREST), (x, 330))
        ink.text((x, 468), "barrier edge %.2f px" % m.get("astra_barrier_width_px", float("nan")), font=font(13), fill="white")
    ink.text((14, 308), "Barrier projection on the slope outside the right kerb", font=font(13), fill="#c8ccd2")
    ink.text((14, 500), "Car crop (438,293)-(556,381), barrier crop (649,373)-(767,442) of the source frame, 2x nearest-neighbour.", font=font(12), fill="#9aa0a8")
    canvas.save(out / "chase-edges.png", optimize=True)


def seam(raw, out):
    rows = []
    for shot in ("chase-golden-hour", "chase-day"):
        for label, title in (("base", "HIGH today (blended)"), ("cand", "01R HIGH (unblended)")):
            run = json.loads((raw / f"{label}-touge.json").read_text())
            info = run["seam_" + shot]
            y = int(info["normalized_screen_points"][0][1] * 540)
            crop = rgb(raw / f"{label}-touge-{shot}-lit.png").crop((380, y - 70, 960, y + 70)).resize((1160, 280), Image.Resampling.NEAREST)
            ink = ImageDraw.Draw(crop)
            for x in range(0, crop.width, 16):
                ink.line([(x, 140), (x + 7, 140)], fill=(255, 230, 0), width=1)
            ink.rectangle((0, 0, 560, 22), fill=BG)
            ink.text((6, 3), "%s  %s  first cascade ends %.1f m (dashed: flat-ground estimate)" % (shot.upper(), title, info["split_end_m"]), font=font(13), fill="white")
            rows.append(crop)
    canvas = Image.new("RGB", (1160, len(rows) * 286), BG)
    for i, row in enumerate(rows):
        canvas.paste(row, (0, i * 286))
    canvas.save(out / "seam.png", optimize=True)


def _shadow_box(stem, pad=40):
    mask = car_mask(stem) > 4.0
    ys, xs = np.nonzero(mask)
    return (int(xs.min()) - pad, int(ys.min()) - pad, int(xs.max()) + pad, int(ys.max()) + pad)


def portrait_top(raw, out, metrics):
    columns = [("pbase", "HIGH today = 01R HIGH", "4096 blended"),
               ("pcand", "rejected for top-down", "4096 unblended"),
               ("pexp50", "experiment E", "4096 unblended, camera 50 m"),
               ("pbase8", "01R ULTRA top-down", "8192 blended"),
               ("pcand8", "control", "8192 unblended"),
               ("pcand16", "reference", "16384 unblended")]
    columns = [c for c in columns if (raw / f"{c[0]}-touge-top-golden-hour-drive00-lit.png").exists()]
    if not columns:
        return
    box = _shadow_box(raw / f"{columns[0][0]}-touge-top-golden-hour-drive00", pad=30)
    box = (box[0] - 110, box[1], box[2] - 40, box[3])  # the low sun throws the shadow to the left
    scale = 2
    w, h = (box[2] - box[0]) * scale, (box[3] - box[1]) * scale
    per_row = 3
    rows = (len(columns) + per_row - 1) // per_row
    canvas = Image.new("RGB", (14 + (w + 14) * per_row, 40 + rows * (h + 70)), BG)
    ink = ImageDraw.Draw(canvas)
    ink.text((14, 8), "Owner view: portrait 1080 x 2400, TOP-DOWN, Touge / Golden Hour (1:1 source pixels, 2x nearest)", font=font(16, True), fill="white")
    for i, (label, title, sub) in enumerate(columns):
        x = 14 + (w + 14) * (i % per_row)
        y = 40 + (h + 70) * (i // per_row)
        m = metrics.get(f"{label}/touge/top-golden-hour", {})
        ink.text((x, y), "%s  (%s)" % (title, sub), font=font(13, True), fill="white")
        ink.text((x, y + 19), "edge index %.2f  crawl %.3f px  CV %.2f%%" % (m.get("car_edge_width_px", float("nan")), m.get("car_crawl_px", float("nan")), m.get("car_mass_cv_pct", float("nan"))), font=font(12), fill="#c8ccd2")
        crop = rgb(raw / f"{label}-touge-top-golden-hour-drive00-lit.png").crop(box).resize((w, h), Image.Resampling.NEAREST)
        canvas.paste(crop, (x, y + 40))
    canvas.save(out / "portrait-top.png", optimize=True)


def park(park_dir, out):
    """Park, portrait top-down, Golden Hour: Camera3D's default 4000 m far plane (practice/Park)."""
    cand = "parkc2" if (park_dir / "parkc2-park-top-golden-hour-lit.png").exists() else "parkcand"
    box = (400, 1000, 700, 1250)
    w, h = (box[2] - box[0]) * 2, (box[3] - box[1]) * 2
    canvas = Image.new("RGB", (14 + (w + 14) * 2, h + 78), BG)
    ink = ImageDraw.Draw(canvas)
    ink.text((14, 8), "Nitro Wheelz Park, portrait 1080 x 2400, TOP-DOWN, Golden Hour, HIGH (camera far 4000 m)", font=font(15, True), fill="white")
    for i, (label, title) in enumerate((("parkbase", "HIGH today: blended (2nd cascade r ~ 2 km)"), (cand, "01R HIGH: unblended by the split rule"))):
        x = 14 + (w + 14) * i
        ink.text((x, 34), title, font=font(13, True), fill="white")
        canvas.paste(rgb(park_dir / f"{label}-park-top-golden-hour-lit.png").crop(box).resize((w, h), Image.Resampling.NEAREST), (x, 58))
    canvas.save(out / "park-top.png", optimize=True)


def motion(raw, out):
    columns = [("base", "HIGH today"), ("cand", "01R HIGH"), ("cand8", "01R ULTRA"), ("cand16", "16384 ref")]
    columns = [c for c in columns if (raw / f"{c[0]}-touge-chase-golden-hour-drive00-lit.png").exists()]
    frames = []
    box = (450, 298, 549, 378)
    for i in range(9):
        frame = Image.new("RGB", (8 + 210 * len(columns), 359), BG)
        ink = ImageDraw.Draw(frame)
        for j, (label, title) in enumerate(columns):
            x = 8 + j * 210
            stem = raw / f"{label}-touge-chase-golden-hour-drive{i:02d}"
            ink.text((x, 7), f"{title}  pose {i}", font=font(13), fill="white")
            lit = rgb(f"{stem}-lit.png").crop(box).resize((198, 160), Image.Resampling.NEAREST)
            mask = Image.fromarray(np.uint8(np.clip(car_mask(stem) * 2, 0, 255)))
            frame.paste(lit, (x, 29))
            frame.paste(mask.crop(box).resize(lit.size, Image.Resampling.NEAREST), (x, 192))
        frames.append(frame)
    frames[0].save(out / "motion.webp", save_all=True, append_images=frames[1:], lossless=True, duration=230, loop=0, method=4)


def views(raw, out):
    shots = [("touge", "chase-golden-hour"), ("touge", "chase-day"), ("touge", "top-golden-hour"), ("touge", "top-day"),
             ("fuji_speedway_short", "chase-golden-hour"), ("fuji_speedway_short", "chase-day"),
             ("fuji_speedway_short", "top-golden-hour"), ("fuji_speedway_short", "top-day")]
    pairs = {"touge": ("base", "c2"), "fuji_speedway_short": ("fbase", "fc2")}
    canvas = Image.new("RGB", (976, 30 + len(shots) * 298), BG)
    ink = ImageDraw.Draw(canvas)
    ink.text((8, 6), "Matched views, 960 x 540 -> 480 x 270 (overview only; judge edges in the 1:1 crops). Left: HIGH today. Right: 01R HIGH.", font=font(13), fill="white")
    for i, (track, shot) in enumerate(shots):
        y = 30 + i * 298
        for j, label in enumerate(pairs[track]):
            path = raw / f"{label}-{track}-{shot}-lit.png"
            if path.exists():
                canvas.paste(rgb(path).resize((480, 270), Image.Resampling.LANCZOS), (8 + j * 488, y + 20))
        ink.text((8, y + 2), f"{track}  {shot}", font=font(13, True), fill="white")
    canvas.save(out / "views.jpg", quality=84)


if __name__ == "__main__":
    raw, out = Path(sys.argv[1]), Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    metrics = json.loads((out / "metrics.json").read_text())["shadow"]
    chase_edges(raw, out, metrics)
    seam(raw, out)
    portrait_top(raw, out, metrics)
    motion(raw, out)
    views(raw, out)
    if len(sys.argv) > 3:
        park(Path(sys.argv[3]), out)
    print("figures written to", out)
