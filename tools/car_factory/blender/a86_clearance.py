"""Static wheel clearance of a built A86 GLB (issue #109): the front tyres swept through the
game's steering lock, the rear tyres at rest, against the body surface (BVH closest point).

  .venv/bin/python tools/car_factory/blender/a86_clearance.py -- --car a86_kitsune [--out docs/car_factory/a86]

Tyre = the Wheel Factory 2.0 fitment of each axle (tyre_radius_m, tyre_width_m) as a closed
cylinder mesh on the hub empty of the GLB (the wheel GLB origin is the tyre centre); lock =
handling.steer_lock_rest_deg of the game profile (the largest lock the drive model uses).
Per steering angle: body faces intersecting the tyre (BVH overlap, exact), the deepest body
vertex inside the tyre volume, and the smallest gap from the tyre surface to the body when
nothing intersects. Writes <car>_clearance.json. Static only: no suspension travel (the game
has none), no tyre deflection.
"""
from __future__ import annotations

import argparse
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))


def tyre_points(r, w, n_ang=72, n_w=7, n_r=4):
    pts = []
    for i in range(n_ang):
        a = 2 * math.pi * i / n_ang
        for j in range(n_w):
            x = -w / 2 + w * j / (n_w - 1)
            pts.append(Vector((x, r * math.cos(a), r * math.sin(a))))
        for k in range(1, n_r + 1):
            rr = r * (0.55 + 0.45 * k / n_r)
            for x in (-w / 2, w / 2):
                pts.append(Vector((x, rr * math.cos(a), rr * math.sin(a))))
    return pts


def cylinder(r, w, n=48):
    v, f = [], []
    for i in range(n):
        a = 2 * math.pi * i / n
        for x in (-w / 2, w / 2):
            v.append(Vector((x, r * math.cos(a), r * math.sin(a))))
    for i in range(n):
        j = (i + 1) % n
        f += [[2 * i, 2 * j, 2 * j + 1], [2 * i, 2 * j + 1, 2 * i + 1]]
    c0, c1 = len(v), len(v) + 1
    v += [Vector((-w / 2, 0, 0)), Vector((w / 2, 0, 0))]
    for i in range(n):
        j = (i + 1) % n
        f += [[c0, 2 * j, 2 * i], [c1, 2 * i + 1, 2 * j + 1]]
    return v, f


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--car", required=True)
    ap.add_argument("--glb", default="")
    ap.add_argument("--out", default=os.path.join(REPO, "docs", "car_factory", "a86"))
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    recipe = json.load(open(os.path.join(REPO, "tools", "car_factory", "data", args.car + ".json")))
    game = json.load(open(os.path.join(REPO, "game", "cars", args.car + ".json")))
    wheels = json.load(open(os.path.join(REPO, "game", "assets", "cars", "wheels", "v2", "wheels_v2.json")))["wheels"]
    lock = float(game["handling"]["steer_lock_rest_deg"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=args.glb or os.path.join(REPO, "game", "assets", "cars", "a86", args.car + ".glb"))
    dg = bpy.context.evaluated_depsgraph_get()
    verts, polys = [], []
    for o in bpy.data.objects:
        if o.type != "MESH" or o.name.startswith("Popup_"):
            continue
        m = o.evaluated_get(dg).to_mesh()
        base = len(verts)
        verts += [o.matrix_world @ v.co for v in m.vertices]
        polys += [[base + i for i in p.vertices] for p in m.polygons]
    bvh = BVHTree.FromPolygons(verts, polys)
    out = {"car": args.car, "steer_lock_deg": lock, "method": " ".join(new_l.strip() for new_l in __doc__.strip().splitlines()[5:12]), "wheels": {}}
    for o in bpy.data.objects:
        if o.type != "EMPTY" or not o.name.startswith("wheel_"):
            continue
        name = o.name.split(".")[0]
        front = name[6] == "F"
        f = recipe["fitment"]["front" if front else "rear"]
        fit = wheels[f["design"]]["fitments"][f["fitment"]]
        r, w = float(fit["tyre_radius_m"]), float(fit["tyre_width_m"])
        hub = o.matrix_world.translation.copy()
        # wheel centre plane: the GLB hub empty sits at the tyre centre (the recipe's x = outer tread - width / 2)
        pts = tyre_points(r, w)
        angles = [-lock, -lock / 2, 0.0, lock / 2, lock] if front else [0.0]
        rows = []
        near = [v for v in verts if (v - hub).length < r + w]
        for ang in angles:
            rot = Matrix.Rotation(math.radians(ang), 3, "Z")
            tv, tf = cylinder(r, w)
            tyre = BVHTree.FromPolygons([hub + rot @ v for v in tv], tf)
            hits = {a for a, _ in bvh.overlap(tyre)}
            inv = rot.transposed()
            depth = 0.0
            for v in near:
                q = inv @ (v - hub)
                rho = math.hypot(q.y, q.z)
                if rho < r and abs(q.x) < w / 2:
                    depth = max(depth, min(r - rho, w / 2 - abs(q.x)))
            gap = min((hub + rot @ p - bvh.find_nearest(hub + rot @ p)[0]).length for p in pts)
            rows.append({"steer_deg": ang, "body_faces_intersecting": len(hits), "max_penetration_m": round(depth, 4),
                         "min_gap_m": round(gap, 4) if not hits else 0.0})
        out["wheels"][name] = {"fitment": f, "tyre_radius_m": r, "tyre_width_m": w,
                               "hub": [round(hub.x, 4), round(hub.y, 4), round(hub.z, 4)], "sweep": rows}
        print(name, json.dumps(rows))
    os.makedirs(args.out, exist_ok=True)
    with open(os.path.join(args.out, args.car + "_clearance.json"), "w") as fh:
        json.dump(out, fh, indent=1)
    print("WROTE", os.path.join(args.out, args.car + "_clearance.json"))


if __name__ == "__main__":
    main()
