#!/usr/bin/env python3
"""Task 01D image metrics for the frames written by game/tests/task01d_capture.gd.

usage: task01d_metrics.py RUN_DIR TRACK [--crops crops.json --evidence DIR [--only cfgA,cfgB]]

Per view and config the frame is compared with the REFERENCE: the 16 jittered frames
(2.0x supersampled, 4x MSAA) averaged in the output colour space, i.e. 256 samples per pixel.
Measures (all vs that reference, HUD corner masked):
  mae_all    mean absolute error of the grey value (0-255) over the frame
  mae_edge   the same over edge pixels (reference gradient above EDGE_T, dilated by one pixel):
             this is where anti-aliasing and resolution matter
  edge_grad  mean gradient magnitude on those pixels relative to the reference (1.0 = same
             sharpness, below 1 softer, above 1 harsher / aliased)
With motion frames (MOTION=1): over the crop sequence (camera slides a quarter pixel per frame)
  pop        share of edge pixels that jump by more than POP_T between consecutive frames
  flicker    mean second difference |F(t+1) - 2F(t) + F(t-1)| on edge pixels (0 for a perfectly smooth slide)
Needs numpy and Pillow only.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

EDGE_T = 24.0
POP_T = 48.0


def grey(img):
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    return a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)


def gradient(g):
    gx = np.zeros_like(g)
    gy = np.zeros_like(g)
    gx[:, 1:-1] = (g[:, 2:] - g[:, :-2]) * 0.5
    gy[1:-1, :] = (g[2:, :] - g[:-2, :]) * 0.5
    return np.hypot(gx, gy)


def dilate(mask):
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def reference(run, track, view):
    frames = sorted(f for f in os.listdir(run) if f.startswith(f"{track}-{view}-ref-"))
    acc = None
    for f in frames:
        a = np.asarray(Image.open(os.path.join(run, f)).convert("RGB"), dtype=np.float64)
        acc = a if acc is None else acc + a
    return (acc / len(frames)).astype(np.float32), len(frames)


def mask_hud(shape):
    h, w = shape
    m = np.ones(shape, dtype=bool)
    m[: int(h * 0.1), int(w * 0.8):] = False
    return m


def frame_metrics(img, ref_rgb):
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    g = a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    rg = ref_rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    keep = mask_hud(g.shape)
    edge = dilate(gradient(rg) > EDGE_T) & keep
    err = np.abs(g - rg)
    ge = gradient(g)
    gr = gradient(rg)
    return {
        "mae_all": float(err[keep].mean()),
        "mae_edge": float(err[edge].mean()) if edge.any() else 0.0,
        "rmse_edge": float(np.sqrt((err[edge] ** 2).mean())) if edge.any() else 0.0,
        "edge_grad": float(ge[edge].mean() / max(gr[edge].mean(), 1e-6)) if edge.any() else 1.0,
        "edge_px": int(edge.sum()),
    }


def motion_metrics(run, track, view, label, frames):
    seq = []
    for i in range(frames):
        p = os.path.join(run, f"{track}-{view}-{label}-motion-{i:02d}.png")
        if not os.path.exists(p):
            return None
        seq.append(grey(Image.open(p)))
    s = np.stack(seq)
    edge = dilate(dilate(gradient(s[0]) > EDGE_T))
    d1 = np.abs(s[1:] - s[:-1])
    d2 = np.abs(s[2:] - 2 * s[1:-1] + s[:-2])
    return {"pop": float((d1[:, edge] > POP_T).mean()), "flicker": float(d2[:, edge].mean()), "edge_px": int(edge.sum())}


def main():
    run, track = sys.argv[1], sys.argv[2]
    manifest = json.load(open(os.path.join(run, f"{track}.json")))
    result = {"track": track, "views": {}}
    for view, v in manifest["views"].items():
        ref, n = reference(run, track, view)
        rows = {}
        for label, c in v["configs"].items():
            img = Image.open(os.path.join(run, f"{track}-{view}-{label}.png"))
            r = frame_metrics(img, ref)
            if "motion" in c:
                r["motion"] = motion_metrics(run, track, view, label, c["motion"]["frames"])
            b = c["bench"]
            r["frame_ms_median"] = b["frame_ms_median"]
            r["frame_ms_p90"] = b["frame_ms_p90"]
            r["frame_ms_p95"] = b["frame_ms_p95"]
            r["video_mem_mb"] = b["video_mem_mb"]
            r["draw_calls"] = b["visible_draw_calls"]
            r["render_scale"] = c["applied"].get("render_scale")
            r["msaa_3d"] = c["applied"].get("msaa_3d")
            rows[label] = r
        result["views"][view] = {"reference_frames": n, "configs": rows}
    out = os.path.join(run, f"{track}-metrics.json")
    json.dump(result, open(out, "w"), indent=1)
    print(f"{track}: wrote {out}")
    for view, v in result["views"].items():
        print(f"\n{view}")
        print(f"{'config':12} {'mae_all':>8} {'mae_edge':>9} {'edge_grad':>9} {'med_ms':>8} {'p95_ms':>8} {'vram_MB':>8}" + ("   pop  flicker" if any('motion' in r for r in v['configs'].values()) else ""))
        for label, r in v["configs"].items():
            m = r.get("motion")
            extra = f"  {m['pop']*100:5.2f} {m['flicker']:7.2f}" if m else ""
            print(f"{label:12} {r['mae_all']:8.3f} {r['mae_edge']:9.2f} {r['edge_grad']:9.3f} {r['frame_ms_median']:8.1f} {r['frame_ms_p95']:8.1f} {r['video_mem_mb']:8.1f}{extra}")


def crops(run, track, spec_path, evidence, only=None):
    """spec: {"view": {"name": [x, y, w, h], ...}, ...}; writes 1:1 strips (+ labelled 4x nearest zoom)."""
    spec = json.load(open(spec_path))
    os.makedirs(evidence, exist_ok=True)
    manifest = json.load(open(os.path.join(run, f"{track}.json")))
    for view, regions in spec.items():
        labels = [c for c in manifest["views"][view]["configs"].keys() if only is None or c in only]
        for name, (x, y, w, h) in regions.items():
            for zoom in (1, 4):
                sheet = Image.new("RGB", (len(labels) * (w * zoom + 4), h * zoom + 14), (24, 24, 24))
                d = ImageDraw.Draw(sheet)
                for i, label in enumerate(labels + ["reference"]):
                    if label == "reference":
                        continue
                    img = Image.open(os.path.join(run, f"{track}-{view}-{label}.png")).convert("RGB").crop((x, y, x + w, y + h))
                    if zoom > 1:
                        img = img.resize((w * zoom, h * zoom), Image.NEAREST)
                    sheet.paste(img, (i * (w * zoom + 4), 14))
                    d.text((i * (w * zoom + 4) + 2, 1), label, fill=(255, 255, 255))
                path = os.path.join(evidence, f"{track}-{view}-{name}-{'1to1' if zoom == 1 else 'x4'}.png")
                sheet.save(path)


if __name__ == "__main__":
    if "--crops" in sys.argv:
        run, track = sys.argv[1], sys.argv[2]
        only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else None
        crops(run, track, sys.argv[sys.argv.index("--crops") + 1], sys.argv[sys.argv.index("--evidence") + 1], only)
    else:
        main()
