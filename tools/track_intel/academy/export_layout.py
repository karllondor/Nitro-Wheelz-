#!/usr/bin/env python3
"""#160 Phase C / REF LAB 1.4 - export the approved Academy layout (v2) into the game.

Input : docs/dev/track_intel/academy/academy_layout_v2.json (plan_layout_v2.py output)
Output: game/scripts/track_intel/academy/academy_layout.json (read by nti_academy_session.gd)

Only exercises with status FITS are exported. Each centreline is resampled to 0.5 m (the step the
boundary's windowed projection assumes). The VIRTUAL WALL CLIP exercise gets its virtual wall on the
OUTER edge of its turn (+1 = right of travel, -1 = left). Nothing here is physical: the game draws it
as a LAB overlay with no collision. Deterministic: same input -> byte-identical output.
"""
import json, math, sys, os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(ROOT, "docs/dev/track_intel/academy/academy_layout_v2.json")
DST = os.path.join(ROOT, "game/scripts/track_intel/academy/academy_layout.json")
STEP = 0.5

KIND = {"sweeper_r56_track": ("FAST SWEEPER", "hold one long drift on a big radius at speed"),
        "s_r28_road": ("S TRANSITION", "left into right: swing the car through the change of direction"),
        "tighten_r40_r16": ("DECREASING RADIUS", "keep the angle while the corner tightens R40 -> R28 -> R16"),
        "hairpin_r28_road": ("HAIRPIN", "180 deg on the Builder corner radius (R28) at road width"),
        "clip_r20_wall": ("VIRTUAL WALL CLIP", "bring the car's outer edge 0.25-1.0 m from the virtual wall, never over it"),
        "arc_r28_track": ("CONSTANT ARC", "R28 at track width")}
ORDER = ["sweeper_r56_track", "s_r28_road", "tighten_r40_r16", "hairpin_r28_road", "clip_r20_wall", "arc_r28_track"]


def resample(pts, step):
    out = [pts[0]]
    carry = 0.0
    for a, b in zip(pts[:-1], pts[1:]):
        seg = math.dist(a, b)
        t = step - carry
        while t <= seg + 1e-9:
            f = t / seg
            out.append([a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f])
            t += step
        carry = seg - (t - step)
    if math.dist(out[-1], pts[-1]) > 0.05:
        out.append(list(pts[-1]))
    return [[round(p[0], 3), round(p[1], 3)] for p in out]


def turn_sign(c):
    tot = 0.0
    for a, b, d in zip(c[:-2], c[1:-1], c[2:]):
        tot += (b[0] - a[0]) * (d[1] - b[1]) - (b[1] - a[1]) * (d[0] - b[0])
    return -1 if tot < 0 else 1   # x east / z south: cross < 0 = LEFT turn


def main():
    src = json.load(open(SRC))
    out = {"schema": "nitro-academy-layout-game/1", "issue": 160, "revision": "REF LAB 1.4",
           "source": "docs/dev/track_intel/academy/academy_layout_v2.json",
           "frame": src["frame"], "runoff_target_m": src["runoff_target_m"], "pad_edge_target_m": src["pad_edge_target_m"],
           "note": "LAB overlay only: no collision, nothing painted in the Park, one exercise active at a time.",
           "not_placed": [], "exercises": []}
    rows = {r["id"]: r for r in src["exercises"]}
    for ex in ORDER:
        r = rows.get(ex)
        if r is None:
            continue
        if r["status"] != "FITS":
            out["not_placed"].append({"id": ex, "label": r["label"], "status": r["status"]})
            continue
        c = resample(r["centreline"], STEP)
        turn = turn_sign(c)
        wall = 0
        if ex == "clip_r20_wall":
            wall = 1 if turn < 0 else -1   # outer edge: right of travel on a left turn
        length = sum(math.dist(a, b) for a, b in zip(c[:-1], c[1:]))
        h = math.atan2(c[1][0] - c[0][0], -(c[1][1] - c[0][1]))
        out["exercises"].append({"id": ex, "title": KIND[ex][0], "label": r["label"], "goal": KIND[ex][1],
            "width_m": r["width_m"], "length_m": round(length, 2), "min_radius_m": r["min_radius_m"],
            "turn": "left" if turn < 0 else "right", "virtual_wall_side": wall,
            "clip_window_m": [0.25, 1.0] if wall else [],
            "min_clearance_m": r["min_clearance_m"], "pad_edge_line_clearance_m": r["pad_edge_line_clearance_m"],
            "start": c[0], "start_heading_deg": round(math.degrees(h) % 360.0, 2), "centreline": c})
    s = json.dumps(out, indent=1, sort_keys=False) + "\n"
    open(DST, "w").write(s)
    print("wrote", os.path.relpath(DST, ROOT), len(out["exercises"]), "exercises;", "not placed:", [n["id"] for n in out["not_placed"]])


if __name__ == "__main__":
    sys.exit(main())
