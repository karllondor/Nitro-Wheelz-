#!/usr/bin/env python3
"""Task 01D: is sharpening justified? Offline, matched-scale check on frames from task01d_capture.gd.

usage: task01d_sharpen_probe.py RUN_DIR TRACK CONFIG [CONFIG ...]

For each view, an unsharp mask (3x3 binomial blur, strength a: out = in + a * (in - blur(in))) is applied
to the already upscaled output frame (where a post-pass would run) and compared with the 256-sample
reference from task01d_metrics.py: mean absolute error over the frame and over edges, and the share of
edge pixels that overshoot the original 5x5 neighbourhood range by more than HALO_T grey levels
(halo / ringing). Sharpening is only justified if error drops at some strength WITHOUT halos growing.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import task01d_metrics as M  # noqa: E402

HALO_T = 8.0
STRENGTHS = [0.0, 0.25, 0.5, 0.75, 1.0]


def blur(a):
    k = np.array([1, 2, 1], dtype=np.float32) / 4.0
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode="edge")
    h = p[:, :-2] * k[0] + p[:, 1:-1] * k[1] + p[:, 2:] * k[2]
    return h[:-2] * k[0] + h[1:-1] * k[1] + h[2:] * k[2]


def neighbourhood_range(g, r=2):
    p = np.pad(g, r, mode="edge")
    stack = [p[dy:dy + g.shape[0], dx:dx + g.shape[1]] for dy in range(2 * r + 1) for dx in range(2 * r + 1)]
    s = np.stack(stack)
    return s.min(0), s.max(0)


def main():
    run, track, configs = sys.argv[1], sys.argv[2], sys.argv[3:]
    manifest = json.load(open(os.path.join(run, f"{track}.json")))
    out = {}
    for view in manifest["views"]:
        ref, _ = M.reference(run, track, view)
        rg = ref @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
        keep = M.mask_hud(rg.shape)
        edge = M.dilate(M.gradient(rg) > M.EDGE_T) & keep
        for config in configs:
            img = np.asarray(Image.open(os.path.join(run, f"{track}-{view}-{config}.png")).convert("RGB"), dtype=np.float32)
            g0 = img @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
            lo, hi = neighbourhood_range(g0)
            for a in STRENGTHS:
                s = np.clip(img + a * (img - blur(img)), 0, 255)
                g = s @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
                err = np.abs(g - rg)
                halo = ((g > hi + HALO_T) | (g < lo - HALO_T)) & edge
                out.setdefault(config, {}).setdefault(a, []).append((float(err[keep].mean()), float(err[edge].mean()), float(halo.sum() / edge.sum())))
    print(f"{track}: sharpening probe, mean over {len(manifest['views'])} views")
    print(f"{'config':10} {'amount':>6} {'mae_all':>8} {'mae_edge':>9} {'halo_%':>7}")
    for config, rows in out.items():
        for a, v in rows.items():
            m = np.mean(v, axis=0)
            print(f"{config:10} {a:6.2f} {m[0]:8.3f} {m[1]:9.2f} {m[2] * 100:7.2f}")


if __name__ == "__main__":
    main()
