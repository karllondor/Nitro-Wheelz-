#!/usr/bin/env python3
"""v0.1.63 Task 01: metrics for game/tests/capture_rendering_quality.gd captures.

    python3 tools/render_quality_metrics.py OUT_DIR [--labels a,b] [--sheet before,after]

Every metric works on the sun SHADOW MASK = luminance(FLAT) - luminance(LIT) (sun
shadows off minus on, same frame otherwise), so it isolates the directional shadow
from geometry, texture and camera motion:

  shadow_px    share of frame pixels the sun shadow darkens by > 2/255
  steps_k      mask transitions > 0.06 between neighbouring pixels per 1000 shadowed
               pixels: stair-stepped (pixelated) edges and acne stripes raise it
  car_steps_k  the same inside the car + 7 m footprint rectangle
  shimmer_%    share of shadowed pixels whose mask changes > 6/255 between sub-pixel
               camera nudges (static scene: anything > 0 is temporal instability)
  crawl_cv     coefficient of variation of the car-window shadow mass while car and
               camera slide 4 cm per step (rigid motion; a stable shadow keeps its mass)
  crawl_step   largest step-to-step change of that mass / mean
  zoom_%       share of shadowed pixels changing per lens-zoom step (speed zoom)
  hidden_%     shadow mass present with 400 m / 4-cascade shadows but missing in the
               build's frame: what the max distance hides and later pops in
  *_pm         absolute versions per mille of the FRAME (not of the shadowed area), so a
               build that removes false shadow (e.g. self-shadowed walls) is not penalised:
               steps_pm (transitions), shimmer_pm (changed px per nudge), zoom_pm,
               hidden_pm (missing shadow mass beyond the chase fade start / whole top view),
               crawl_pm (std of the car-window shadow mass per window pixel)
Requires numpy + Pillow. Prints a table and writes metrics.json; --sheet A,B writes
side-by-side JPG sheets (full frame, car crop x2, mask) for every common shot.
"""
import argparse
import glob
import json
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

THRESH = 6.0 / 255.0


def lum(path):
    a = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def mask(prefix):
    lit, flat = prefix + "-lit.png", prefix + "-flat.png"
    if not (os.path.exists(lit) and os.path.exists(flat)):
        return None
    return np.clip(lum(flat) - lum(lit), 0.0, 1.0)


def steps_k(m, rect=None):
    if rect is not None:
        x0, y0, x1, y1 = rect
        m = m[y0:y1, x0:x1]
    if m.size == 0:
        return float("nan")
    t = (np.abs(np.diff(m, axis=0)) > 0.06).sum() + (np.abs(np.diff(m, axis=1)) > 0.06).sum()
    shaded = max(int((m > 2.0 / 255.0).sum()), 1)
    return 1000.0 * t / shaded


def steps_pm(m):
    t = (np.abs(np.diff(m, axis=0)) > 0.06).sum() + (np.abs(np.diff(m, axis=1)) > 0.06).sum()
    return 1000.0 * t / m.size


def scaled_rect(rect, view, shape):
    """car_rect is in root viewport units (stretch canvas_items); map to image px."""
    sx, sy = shape[1] / view[0], shape[0] / view[1]
    x0, y0, x1, y1 = rect
    return [int(x0 * sx), int(y0 * sy), int(np.ceil(x1 * sx)), int(np.ceil(y1 * sy))]


def analyse(out_dir, label, track, manifest):
    rows = {}
    view = manifest.get("viewport", [1, 1])
    for key, shot in manifest.get("shots", {}).items():
        base = os.path.join(out_dir, "%s-%s-%s" % (label, track, key))
        m = mask(base)
        if m is None:
            continue
        rect = scaled_rect(shot["car_rect"], view, m.shape)
        r = {
            "shadow_px": float((m > 2.0 / 255.0).mean()),
            "steps_k": steps_k(m),
            "steps_pm": steps_pm(m),
            "car_steps_k": steps_k(m, rect),
            "bench": shot.get("bench", {}),
            "max_distance": shot.get("max_distance"),
            "mode": shot.get("mode"),
        }
        nudges = sorted(glob.glob(base + "-nudge*-lit.png"), key=lambda p: int(re.findall(r"nudge(\d+)", p)[0]))
        if nudges:
            prev, changed, total = m, 0, 0
            for p in nudges:
                cur = mask(p[: -len("-lit.png")])
                shaded = (prev > THRESH) | (cur > THRESH)
                changed += int((np.abs(cur - prev) > THRESH)[shaded].sum())
                total += max(int(shaded.sum()), 1)
                prev = cur
            r["shimmer_%"] = 100.0 * changed / max(total, 1)
            r["shimmer_pm"] = 1000.0 * changed / (len(nudges) * m.size)
        motions = sorted(glob.glob(base + "-motion*-lit.png"), key=lambda p: int(re.findall(r"motion(\d+)", p)[0]))
        if motions:
            x0, y0, x1, y1 = rect
            mass = np.array([mask(p[: -len("-lit.png")])[y0:y1, x0:x1].sum() for p in motions])
            mean = max(mass.mean(), 1e-6)
            r["crawl_cv"] = float(mass.std() / mean)
            r["crawl_step"] = float(np.abs(np.diff(mass)).max() / mean)
            r["crawl_pm"] = 1000.0 * float(mass.std()) / max((x1 - x0) * (y1 - y0), 1)
        zooms = sorted(glob.glob(base + "-zoom*-lit.png"), key=lambda p: int(re.findall(r"zoom(\d+)", p)[0]))
        if len(zooms) > 1:
            prev, changed, total = None, 0, 0
            for p in zooms:
                cur = mask(p[: -len("-lit.png")])
                if prev is not None:
                    shaded = (prev > THRESH) | (cur > THRESH)
                    changed += int((np.abs(cur - prev) > THRESH)[shaded].sum())
                    total += max(int(shaded.sum()), 1)
                prev = cur
            r["zoom_%"] = 100.0 * changed / max(total, 1)
            r["zoom_pm"] = 1000.0 * changed / ((len(zooms) - 1) * m.size)
        far = base + "-far-lit.png"
        if os.path.exists(far):
            ref = np.clip(lum(base + "-flat.png") - lum(far), 0.0, 1.0)
            r["hidden_%"] = 100.0 * float(np.clip(ref - m, 0, 1).sum() / max(ref.sum(), 1e-6))
            miss = np.clip(ref - m, 0, 1)
            fy = shot.get("fade_from_screen_y")
            if fy is not None and not shot.get("ortho"):
                miss = miss[: max(int(fy * m.shape[0]), 0), :]
            r["hidden_pm"] = 1000.0 * float(miss.sum()) / m.size
        rows[key] = r
    return rows


def sheet(out_dir, a, b, track, key, manifest_a):
    pa = os.path.join(out_dir, "%s-%s-%s" % (a, track, key))
    pb = os.path.join(out_dir, "%s-%s-%s" % (b, track, key))
    if not (os.path.exists(pa + "-lit.png") and os.path.exists(pb + "-lit.png")):
        return None
    ia, ib = Image.open(pa + "-lit.png").convert("RGB"), Image.open(pb + "-lit.png").convert("RGB")
    w, h = ia.size
    rect = scaled_rect(manifest_a["shots"][key]["car_rect"], manifest_a["viewport"], (h, w))
    x0, y0, x1, y1 = rect
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    cw, ch = w // 4, h // 4
    box = (max(cx - cw, 0), max(cy - ch, 0), min(cx + cw, w), min(cy + ch, h))
    tiles = []
    for p, im in ((pa, ia), (pb, ib)):
        m = mask(p)
        mv = Image.fromarray((np.clip(m * 4.0, 0, 1) * 255).astype(np.uint8)).convert("RGB")
        crop = im.crop(box).resize((w // 2 * 2 // 2, h // 2), Image.NEAREST)
        mcrop = mv.crop(box).resize((w // 2, h // 2), Image.NEAREST)
        tiles.append((im.resize((w // 2, h // 2), Image.LANCZOS), crop.resize((w // 2, h // 2), Image.NEAREST), mcrop))
    out = Image.new("RGB", (w, 3 * (h // 2) + 24), (20, 20, 20))
    d = ImageDraw.Draw(out)
    for col, (label, t) in enumerate(((a, tiles[0]), (b, tiles[1]))):
        for row, tile in enumerate(t):
            out.paste(tile, (col * (w // 2), 24 + row * (h // 2)))
        d.text((col * (w // 2) + 6, 6), "%s  %s  %s  (frame / car crop x2 / shadow mask x4 crop)" % (label, track, key), fill=(255, 255, 255))
    path = os.path.join(out_dir, "sheet-%s-vs-%s-%s-%s.jpg" % (a, b, track, key))
    out.save(path, quality=88)
    return path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out_dir")
    ap.add_argument("--labels", default="")
    ap.add_argument("--sheet", default="")
    args = ap.parse_args()
    manifests = {}
    for path in sorted(glob.glob(os.path.join(args.out_dir, "*.json"))):
        if os.path.basename(path) == "metrics.json":
            continue
        with open(path) as f:
            m = json.load(f)
        if "shots" in m:
            manifests[(m["label"], m["track"])] = m
    wanted = [x for x in args.labels.split(",") if x]
    result = {}
    cols = ["shadow_px", "steps_k", "steps_pm", "car_steps_k", "shimmer_%", "shimmer_pm", "crawl_cv", "crawl_pm",
            "zoom_%", "zoom_pm", "hidden_%", "hidden_pm"]
    print("%-8s %-6s %-18s " % ("label", "track", "shot") + " ".join("%10s" % c for c in cols) + "  frame_ms shadow_prims vis_prims")
    for (label, track), man in manifests.items():
        if wanted and label not in wanted:
            continue
        rows = analyse(args.out_dir, label, track, man)
        result["%s/%s" % (label, track)] = rows
        for key, r in rows.items():
            vals = []
            for c in cols:
                v = r.get(c)
                vals.append("%10s" % ("-" if v is None else ("%.4f" % v if c in ("shadow_px", "crawl_cv", "crawl_step") else "%.2f" % v)))
            b = r["bench"]
            print("%-8s %-6s %-18s " % (label, track, key) + " ".join(vals) + "  %8.1f %12d %9d" % (
                b.get("frame_ms_median", 0), b.get("shadow_primitives", 0), b.get("visible_primitives", 0)))
    with open(os.path.join(args.out_dir, "metrics.json"), "w") as f:
        json.dump(result, f, indent=1, default=float)
    if args.sheet:
        a, b = args.sheet.split(",")
        for (label, track), man in manifests.items():
            if label != a:
                continue
            for key in man["shots"]:
                p = sheet(args.out_dir, a, b, track, key, man)
                if p:
                    print("SHEET", p)
    return 0


if __name__ == "__main__":
    sys.exit(main())
