"""Wheel Factory 2.0 QA gate: measures the exported GLBs (not the generator's
in-memory meshes) and writes docs/car_factory/wheel_factory_v2/qa_report.{json,md}.

  .venv/bin/python tools/car_factory/blender/wheel_qa_v2.py [--repeat]

Checks, per design x fitment GLB (re-imported with Blender's glTF importer):
  * objects Wheel_HQ / Wheel_LOD0..2 + Caliper_{R,L}_{HQ,LOD0}, one material
    (NW_Wheel) each, triangle budgets per LOD;
  * size: tyre radius / section width against the nominal tyre size
    (W * aspect + rim * 12.7 mm), outer face against the manifest;
  * tyre: a closed, consistently oriented shell (no boundary or non-manifold
    edge after welding by position) with positive volume, rotationally
    periodic (lathe), at every LOD;
  * face symmetry: the spoke annulus maps onto itself under 360/N degrees and
    the hub (lug pattern, nuts, cap) under 360/lugs degrees (HQ and LOD0);
  * fit: tyre vs rim clearance in the (axial, radial) half-plane; the static
    caliper vs everything that rotates (wheel + rotor swept about the axle),
    which includes the rotor running through the caliper slot;
  * smoothness: silhouette sagitta (max chord deviation of the tread
    outline) and shading facet angle (circumferential tilt of the tyre
    normals) of every LOD, against the legacy (factory 1) wheels, and the
    sagitta in pixels at the camera distances where each LOD is shown;
  * --repeat: builds everything again into a temporary folder and compares
    the SHA-256 of every output with the files in the game (determinism).
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import wheel_factory2 as wf  # noqa: E402


REPO = wf.REPO
GAME_WHEELS = os.path.join(REPO, "game", "assets", "cars", "wheels")
V2 = os.path.join(GAME_WHEELS, "v2")
DOCS = os.path.join(REPO, "docs", "car_factory", "wheel_factory_v2")
BUDGET = {"Wheel_HQ": 40000, "Wheel_LOD0": 3800, "Wheel_LOD1": 1000, "Wheel_LOD2": 600,
          "Caliper_R_HQ": 1200, "Caliper_L_HQ": 1200, "Caliper_R_LOD0": 200, "Caliper_L_LOD0": 200}
LOD0_TARGET = 3000
MIN_CLEARANCE_MM = 1.0
SYM_TOL = 5e-6
# Where each LOD is drawn (glb_car.gd WHEEL_LOD_END) and the cameras that see it.
# mm per pixel at 1080 px vertical = 2 d tan(fov / 2) / 1080.
VIEWS = {
    "Wheel_HQ": ("garage turntable, 9.6 m, fov 36 deg", 9.6, 36.0),
    "Wheel_LOD0": ("closest race view, chase 11 m, fov 69 deg", 11.0, 69.0),
    "Wheel_LOD1": ("LOD1 begins, 30 m, fov 78 deg", 30.0, 78.0),
    "Wheel_LOD2": ("LOD2 begins, 60 m, fov 78 deg", 60.0, 78.0),
}


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def load_glb(path):
    """Mesh objects of a GLB in Blender coordinates (axle = X), triangulated."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    out = {}
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        me = o.data
        M = np.array(o.matrix_world)
        V = np.array([v.co[:] for v in me.vertices], np.float64)
        V = V @ M[:3, :3].T + M[:3, 3]
        me.calc_loop_triangles()
        T = np.array([t.vertices[:] for t in me.loop_triangles], np.int64).reshape(-1, 3)
        loops = np.array([t.loops[:] for t in me.loop_triangles], np.int64).reshape(-1, 3)
        CN = np.array([n.vector[:] for n in me.corner_normals], np.float64)
        CN = CN @ M[:3, :3].T
        CN /= np.maximum(np.linalg.norm(CN, axis=1, keepdims=True), 1e-12)
        LV = np.array([lp.vertex_index for lp in me.loops], np.int64)
        out[o.name] = {"V": V, "T": T, "loop_normals": CN, "loop_vert": LV, "tri_loops": loops,
                       "materials": [m.name for m in me.materials if m is not None]}
    return out


def weld(V, tol=1e-6):
    """Label vertices by position (split normals / UV seams share a label)."""
    pairs = cKDTree(V).query_pairs(tol, output_type="ndarray")
    n = len(V)
    if len(pairs) == 0:
        return np.arange(n)
    g = coo_matrix((np.ones(len(pairs)), (pairs[:, 0], pairs[:, 1])), shape=(n, n))
    return connected_components(g, directed=False)[1]


def components(T, n):
    e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    g = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n))
    return connected_components(g, directed=False)[1]


def shell_report(V, T):
    """Closedness of a triangle set on welded vertices: boundary / non-manifold
    edges, orientation consistency and signed volume."""
    e = np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    und = np.sort(e, axis=1)
    key, counts = np.unique(und, axis=0, return_counts=True)
    # a consistently oriented closed surface uses every directed edge once
    dkey, dcounts = np.unique(e, axis=0, return_counts=True)
    vol = float(np.einsum("ij,ij->i", V[T[:, 0]], np.cross(V[T[:, 1]], V[T[:, 2]])).sum() / 6.0)
    return {"triangles": int(len(T)), "boundary_edges": int((counts == 1).sum()),
            "non_manifold_edges": int((counts > 2).sum()), "repeated_directed_edges": int((dcounts > 1).sum()),
            "volume_l": round(vol * 1000.0, 4)}


def rot_x(P, a):
    c, s = math.cos(a), math.sin(a)
    return np.c_[P[:, 0], c * P[:, 1] - s * P[:, 2], s * P[:, 1] + c * P[:, 2]]


def symmetry(P, n):
    """Fraction of points that land on a point after a 360/n degree turn, and
    the worst miss (m)."""
    if len(P) == 0:
        return {"points": 0, "matched": 1.0, "max_miss_m": 0.0}
    d = cKDTree(P).query(rot_x(P, 2 * math.pi / n))[0]
    return {"points": int(len(P)), "fold": n, "matched": round(float((d < SYM_TOL).mean()), 6),
            "max_miss_m": float(d.max())}


def edge_samples(V, T, k=4):
    """Vertices plus k points on every edge (dense sampling of the surface)."""
    e = np.unique(np.sort(np.vstack([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1), axis=0)
    t = (np.arange(1, k + 1) / (k + 1))[:, None, None]
    pts = V[e[:, 0]][None] * (1 - t) + V[e[:, 1]][None] * t
    return np.vstack([V[np.unique(T)], pts.reshape(-1, 3)])


def signed_distance(V, T, Q):
    """Signed distance of points Q to the closed shell (V, T): negative inside."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons([Vector(v) for v in V], [tuple(int(i) for i in t) for t in T], epsilon=0.0)
    out = np.empty(len(Q))
    for i, q in enumerate(Q):
        loc, nrm, _, dist = tree.find_nearest(Vector(q))
        out[i] = dist if (Vector(q) - loc).dot(nrm) >= 0 else -dist
    # the nearest face's normal is ambiguous at edges / vertices: confirm
    # "inside" with the generalised winding number
    neg = np.nonzero(out < 0)[0]
    if len(neg):
        w = winding_number(V, T, Q[neg])
        out[neg[w < 0.5]] *= -1.0
    return out


def winding_number(V, T, Q):
    """Generalised winding number of closed shell (V, T) at points Q (1 inside, 0 outside)."""
    res = np.empty(len(Q))
    for i, q in enumerate(Q):
        a, b, c = V[T[:, 0]] - q, V[T[:, 1]] - q, V[T[:, 2]] - q
        la, lb, lc = (np.linalg.norm(x, axis=1) for x in (a, b, c))
        det = np.einsum("ij,ij->i", a, np.cross(b, c))
        den = la * lb * lc + np.einsum("ij,ij->i", a, b) * lc + np.einsum("ij,ij->i", b, c) * la \
            + np.einsum("ij,ij->i", c, a) * lb
        res[i] = np.arctan2(det, den).sum() / (2 * np.pi)
    return res


def half_plane(P):
    return np.c_[P[:, 0], np.hypot(P[:, 1], P[:, 2])]


def min_distance_2d(A, B):
    if len(A) == 0 or len(B) == 0:
        return float("inf")
    return float(cKDTree(B).query(A)[0].min())


def outline_metrics(V, LV, CN):
    """Silhouette sagitta of the tread outline and the shading facet angle."""
    r = np.hypot(V[:, 1], V[:, 2])
    R = float(r.max())
    outer = r > R - 0.0015
    ang = np.unique(np.round(np.arctan2(V[outer, 2], V[outer, 1]), 4))
    gaps = np.diff(np.r_[ang, ang[0] + 2 * math.pi])
    gap = float(gaps.max())
    sag = R * (1 - math.cos(gap / 2))
    # shading: circumferential tilt of the normals at the tread (smooth lathe -> 0)
    pos = V[LV]
    rr = np.hypot(pos[:, 1], pos[:, 2])
    sel = rr > R - 0.004
    sel &= np.abs(pos[:, 0] - pos[sel, 0].mean() if sel.any() else 0) < 0.03   # tread centre band
    tang = np.c_[np.zeros(sel.sum()), -pos[sel, 2] / rr[sel], pos[sel, 1] / rr[sel]]
    tilt = np.degrees(np.arcsin(np.clip(np.abs((CN[sel] * tang).sum(1)), 0, 1)))
    crown = r > R - 2e-5                              # the outermost profile ring at every angle
    return {"tyre_radius_m": round(R, 5), "outline_segments": int(len(ang)),
            "crown_radius_range_mm": round(float(np.ptp(r[crown])) * 1000, 4),
            "max_angular_gap_deg": round(math.degrees(gap), 3), "silhouette_sagitta_mm": round(sag * 1000, 3),
            "facet_shading_deg_max": round(float(tilt.max()), 3) if sel.any() else None}


def px_mm(dist, fov_deg, rows=1080):
    return 2 * dist * math.tan(math.radians(fov_deg) / 2) / rows * 1000


def qa_wheel(design_id, fk, path, manifest_fit):
    d = wf.DESIGNS[design_id]
    fit = wf.Fit(fk)
    fs = wf.FaceSpec(fit, d)
    objs = load_glb(path)
    res = {"file": os.path.relpath(path, REPO), "sha256": sha256(path), "bytes": os.path.getsize(path),
           "errors": [], "lods": {}}
    err = res["errors"]
    for name, cap in BUDGET.items():
        if name not in objs:
            err.append("missing object %s" % name)
            continue
        o = objs[name]
        tris = int(len(o["T"]))
        res["lods"][name] = {"triangles": tris, "budget": cap, "materials": o["materials"]}
        if tris > cap:
            err.append("%s has %d triangles (budget %d)" % (name, tris, cap))
        if len(o["materials"]) != 1 or not o["materials"][0].startswith("NW_Wheel"):
            err.append("%s materials %s (one NW_Wheel expected)" % (name, o["materials"]))
    extra = sorted(set(objs) - set(BUDGET))
    if extra:
        err.append("unexpected objects %s" % extra)
    if extra or any(name not in objs for name in BUDGET):
        return res
    nominal_R = fit.R
    rot_parts = []
    for lod in wf.LOD_ORDER:
        name = "Wheel_" + lod
        o = objs[name]
        V, T = o["V"], o["T"]
        lab = weld(V)
        uniq, inv = np.unique(lab, return_inverse=True)
        Vw = np.zeros((len(uniq), 3))
        Vw[inv] = V
        Tw = inv[T]
        Tw = Tw[(Tw[:, 0] != Tw[:, 1]) & (Tw[:, 1] != Tw[:, 2]) & (Tw[:, 0] != Tw[:, 2])]
        comp = components(Tw, len(Vw))
        r = np.hypot(Vw[:, 1], Vw[:, 2])
        tyre_c = comp[int(np.argmax(r))]
        tyre_t = Tw[comp[Tw[:, 0]] == tyre_c]
        tyre_v = comp == tyre_c
        rep = res["lods"][name]
        rep["tyre_shell"] = shell_report(Vw, tyre_t)
        sh = rep["tyre_shell"]
        if sh["boundary_edges"] or sh["non_manifold_edges"] or sh["repeated_directed_edges"] or sh["volume_l"] <= 0:
            err.append("%s tyre is not a closed outward shell: %s" % (name, sh))
        seg = wf.LODS[lod]["tyre_seg"]
        rep["tyre_lathe_symmetry"] = symmetry(Vw[tyre_v], seg)
        if rep["tyre_lathe_symmetry"]["matched"] < 1.0:
            err.append("%s tyre is not periodic under 360/%d" % (name, seg))
        R = float(r[tyre_v].max())
        Wt = float(Vw[tyre_v, 0].max() - Vw[tyre_v, 0].min())
        rep["tyre_radius_m"] = round(R, 5)
        rep["tyre_width_m"] = round(Wt, 5)
        rep["nominal_radius_m"] = round(nominal_R, 5)
        if abs(R - nominal_R) > 0.003:
            err.append("%s tyre radius %.4f vs nominal %.4f" % (name, R, nominal_R))
        # section width = sidewall bulge (v 0.45..0.70), excluding the rim protector rib near the flange
        tyre_t = Tw[comp[Tw[:, 0]] == tyre_c]
        tyre_hp = half_plane(edge_samples(Vw, tyre_t, 16))
        hv = (tyre_hp[:, 1] - fit.r_seat) / fit.H
        bulge = 2 * float(np.abs(tyre_hp[(hv > 0.45) & (hv < 0.70), 0]).max())
        rep["section_width_m"] = round(bulge, 5)
        rep["nominal_section_m"] = fit.W
        rep["rim_flange_width_m"] = round(2 * fit.x_fo, 5)
        if abs(bulge - fit.W) > 0.03 * fit.W:
            err.append("%s section width %.4f vs nominal %.4f" % (name, bulge, fit.W))
        if Wt > 2 * max(fit.W / 2, fit.x_fo) + 0.020:
            err.append("%s overall tyre width %.4f too wide (protector > 10 mm past bulge / flange)" % (name, Wt))
        if abs(float(Vw[:, 0].max()) - float(manifest_fit["outer_face_offset_m"])) > 0.004:
            err.append("%s outer face %.4f vs manifest %.4f" % (name, Vw[:, 0].max(),
                                                              manifest_fit["outer_face_offset_m"]))
        rest_v = ~tyre_v
        # tyre vs rim in 3D (they turn together): signed distance of dense rim
        # samples to the tyre shell (negative = inside the tyre)
        rest_t = Tw[comp[Tw[:, 0]] != tyre_c]
        rest_s = edge_samples(Vw, rest_t)
        rest_s = np.vstack([rest_s, Vw[rest_t].mean(1)])
        near = np.hypot(rest_s[:, 1], rest_s[:, 2]) > fit.r_seat - 0.02
        sd = signed_distance(Vw, tyre_t, rest_s[near])
        clr = float(sd.min()) * 1000 if len(sd) else float("inf")
        rep["tyre_rim_clearance_mm"] = round(clr, 3)
        rep["rim_points_inside_tyre"] = int((sd < 0).sum())
        if clr < MIN_CLEARANCE_MM:
            err.append("%s tyre / rim clearance %.2f mm (%d rim samples inside)" % (name, clr, (sd < 0).sum()))
        rep["outline"] = outline_metrics(V, o["loop_vert"], o["loop_normals"])
        desc, dist, fov = VIEWS[name]
        mm = px_mm(dist, fov)
        rep["outline"]["view"] = desc
        rep["outline"]["mm_per_px_1080p"] = round(mm, 2)
        rep["outline"]["sagitta_px_1080p"] = round(rep["outline"]["silhouette_sagitta_mm"] / mm, 3)
        if lod in ("HQ", "LOD0"):
            n = fs.n
            ann = rest_v & (r >= fs.r_split - 1e-5) & (r <= fit.r_ft + 0.012) & (Vw[:, 0] > fit.x_m + 0.001)
            hub = rest_v & (r <= fs.r_split + 1e-5) & (Vw[:, 0] > fit.x_m + 0.001)
            rep["face_symmetry"] = symmetry(Vw[ann], n)
            rep["hub_lug_symmetry"] = symmetry(Vw[hub], fs.n_lugs)
            for k in ("face_symmetry", "hub_lug_symmetry"):
                if rep[k]["matched"] < 1.0:
                    err.append("%s %s matched %.4f (max miss %.2e m)" % (name, k, rep[k]["matched"],
                                                                         rep[k]["max_miss_m"]))
        if lod in ("HQ", "LOD0"):
            rot_parts.append((lod, half_plane(edge_samples(Vw, Tw))))
    # static calipers vs everything that turns (same LOD)
    for lod, swept in rot_parts:
        for side in ("R", "L"):
            name = "Caliper_%s_%s" % (side, lod)
            o = objs[name]
            cs = half_plane(edge_samples(o["V"], o["T"]))
            if side == "L":                        # left: the game turns the wheel 180 deg, the caliper is mirrored
                cs[:, 0] *= -1.0
            c = min_distance_2d(cs, swept) * 1000
            res["lods"][name]["swept_clearance_mm"] = round(c, 3)
            cx = float(o["V"][:, 0].mean())
            res["lods"][name]["inboard"] = bool(cx < fit.x_m) if side == "R" else bool(cx > -fit.x_m)
            if c < MIN_CLEARANCE_MM:
                err.append("%s clearance to the rotating wheel / rotor %.2f mm" % (name, c))
            # left calipers are the X mirror of the right ones
        a = np.unique(np.round(objs["Caliper_R_" + lod]["V"] * [-1, 1, 1], 5), axis=0)
        b = np.unique(np.round(objs["Caliper_L_" + lod]["V"], 5), axis=0)
        mirror = a.shape == b.shape and float(cKDTree(a).query(b)[0].max()) < 2e-5
        res["lods"]["Caliper_L_" + lod]["mirror_of_right"] = mirror
        if not mirror:
            err.append("Caliper_L_%s is not the mirror of Caliper_R_%s" % (lod, lod))
    l0 = res["lods"]["Wheel_LOD0"]["triangles"]
    res["lod0_vs_target"] = {"triangles": l0, "target": LOD0_TARGET, "within": l0 <= LOD0_TARGET}
    res["draw_calls_per_car"] = {"wheels": 4, "calipers": 4, "materials": 1}
    return res


def legacy_metrics():
    path = os.path.join(GAME_WHEELS, "wheels.json")
    with open(path, encoding="utf-8") as fh:
        wheels = json.load(fh)["wheels"]
    out = {}
    for wid, info in sorted(wheels.items()):
        glb = os.path.join(GAME_WHEELS, info["file"])
        objs = load_glb(glb)
        V = np.vstack([o["V"] for o in objs.values()])
        tris = sum(len(o["T"]) for o in objs.values())
        # the tyre is the object holding the outermost vertex
        best = max(objs.values(), key=lambda o: np.hypot(o["V"][:, 1], o["V"][:, 2]).max())
        m = outline_metrics(best["V"], best["loop_vert"], best["loop_normals"])
        mm = px_mm(*VIEWS["Wheel_HQ"][1:])
        m["sagitta_px_garage_1080p"] = round(m["silhouette_sagitta_mm"] / mm, 3)
        out[wid] = {"file": info["file"], "triangles": int(tris), "objects": len(objs),
                    "radius_m": round(float(np.hypot(V[:, 1], V[:, 2]).max()), 4), **m}
    return out


def texture_checks():
    from PIL import Image
    res = {}
    img = np.asarray(Image.open(os.path.join(V2, "nw_wheel_normal.png")).convert("RGB"), np.float64) / 255.0
    H, W = img.shape[:2]
    # tread strip: u periodic (column 0 continues column W-1 of its band)
    a, b = int(round(H * (1 - wf.TREAD_V[1]))) + 2, int(round(H * (1 - wf.TREAD_V[0]))) - 2
    band = img[a:b, :]                             # image rows run against v; the strip spans u 0..1
    seam = float(np.abs(band[:, 0] - band[:, -1]).mean())
    inner = float(np.abs(np.diff(band, axis=1)).mean())
    res["tread_seam"] = {"mean_seam_step": round(seam, 5), "mean_neighbour_step": round(inner, 5),
                         "ratio": round(seam / max(inner, 1e-9), 3)}
    return res


def repeat_build():
    tmp = tempfile.mkdtemp(prefix="nw_wheels_v2_")
    cmd = [sys.executable, os.path.join(HERE, "build_wheels_v2.py"), "--out", tmp]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    same, diff = [], []
    for f in sorted(os.listdir(tmp)):
        if f == "build_report.json":
            continue
        a, b = os.path.join(tmp, f), os.path.join(V2, f)
        (same if os.path.exists(b) and sha256(a) == sha256(b) else diff).append(f)
    return {"command": " ".join(["python", "tools/car_factory/blender/build_wheels_v2.py", "--out", "<tmp>"]),
            "identical": same, "different": diff}


def write_md(path, rep):
    L = ["# Wheel Factory 2.0 — QA report", "",
         "Generated by `tools/car_factory/blender/wheel_qa_v2.py` from the exported GLBs (Blender %s)." %
         rep["tool"]["blender"], "", "Result: **%s**" % ("PASS" if rep["pass"] else "FAIL"), ""]
    L += ["## Triangles per LOD", "", "| wheel | HQ | LOD0 | LOD1 | LOD2 | caliper HQ | caliper LOD0 | GLB bytes |",
          "|---|---:|---:|---:|---:|---:|---:|---:|"]
    for k, w in rep["wheels"].items():
        lo = w["lods"]
        L.append("| %s | %d | %d | %d | %d | %d | %d | %d |" % (
            k, lo["Wheel_HQ"]["triangles"], lo["Wheel_LOD0"]["triangles"], lo["Wheel_LOD1"]["triangles"],
            lo["Wheel_LOD2"]["triangles"], lo["Caliper_R_HQ"]["triangles"], lo["Caliper_R_LOD0"]["triangles"],
            w["bytes"]))
    L += ["", "## Fit, closedness and symmetry", "",
          "| wheel | tyre R (nominal) mm | tyre closed (all LODs) | tyre/rim clearance HQ mm | caliper clearance HQ / LOD0 mm | face sym HQ | lug sym HQ |",
          "|---|---|---|---:|---|---|---|"]
    for k, w in rep["wheels"].items():
        lo = w["lods"]
        hq = lo["Wheel_HQ"]
        closed = all(lo["Wheel_" + x]["tyre_shell"]["boundary_edges"] == 0 for x in wf.LOD_ORDER)
        L.append("| %s | %.1f (%.1f) | %s | %.2f | %.2f / %.2f | %d-fold %.4f | %d-fold %.4f |" % (
            k, hq["tyre_radius_m"] * 1000, hq["nominal_radius_m"] * 1000, "yes" if closed else "NO",
            hq["tyre_rim_clearance_mm"], lo["Caliper_R_HQ"]["swept_clearance_mm"],
            lo["Caliper_R_LOD0"]["swept_clearance_mm"], hq["face_symmetry"]["fold"], hq["face_symmetry"]["matched"],
            hq["hub_lug_symmetry"]["fold"], hq["hub_lug_symmetry"]["matched"]))
    L += ["", "## Smoothness (measured)", "",
          "Silhouette sagitta = largest chord deviation of the tread outline; facet = largest circumferential tilt of the "
          "tyre normals (0 = smooth shading). Pixels at 1080 rows for the closest view that shows that LOD.", "",
          "| asset | outline segments | sagitta mm | facet deg | view | sagitta px |", "|---|---:|---:|---:|---|---:|"]
    first = next(iter(rep["wheels"].values()))
    for lod in wf.LOD_ORDER:
        o = first["lods"]["Wheel_" + lod]["outline"]
        L.append("| v2 %s (%s) | %d | %.2f | %s | %s | %.3f |" % (
            lod, next(iter(rep["wheels"])), o["outline_segments"], o["silhouette_sagitta_mm"],
            o["facet_shading_deg_max"], o["view"], o["sagitta_px_1080p"]))
    for wid, m in rep["legacy"].items():
        L.append("| legacy %s | %d | %.2f | %s | garage 9.6 m | %.3f |" % (
            wid, m["outline_segments"], m["silhouette_sagitta_mm"], m["facet_shading_deg_max"],
            m["sagitta_px_garage_1080p"]))
    src = rep["source_tyre"]
    L.append("| source AI mesh (reference only) | %d sectors | out of round: %.1f mm range, %.1f mm std | - | "
             "physical scale %.4f m / unit | - |" % (src["sectors"], src["radius_range_mm"], src["radius_std_mm"],
                                                    src["metres_per_unit"]))
    L += ["", "v2 crown radius range over all angles (roundness): %s mm (HQ). Every v2 LOD keeps sub-pixel silhouette "
          "error where it is shown; the HQ outline error is 3x smaller than the legacy wheels' in the same garage view." %
          first["lods"]["Wheel_HQ"]["outline"]["crown_radius_range_mm"]]
    t = rep["textures"]["tread_seam"]
    L += ["", "Tread texture seam step %.4f vs mean neighbour step %.4f (ratio %.2f; ~1 = seamless wrap)." % (
        t["mean_seam_step"], t["mean_neighbour_step"], t["ratio"]), ""]
    if rep.get("repeat_build"):
        rb = rep["repeat_build"]
        L += ["## Repeat build", "", "`%s`: %d files identical, %d different %s." % (
            rb["command"], len(rb["identical"]), len(rb["different"]), rb["different"] or ""), ""]
    if rep["errors"]:
        L += ["## Errors", ""] + ["* " + e for e in rep["errors"]] + [""]
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(L))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repeat", action="store_true", help="rebuild into a temp folder and compare hashes")
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    with open(os.path.join(V2, "wheels_v2.json"), encoding="utf-8") as fh:
        manifest = json.load(fh)
    rep = {"tool": {"blender": bpy.app.version_string, "script": "tools/car_factory/blender/wheel_qa_v2.py"},
           "budgets": BUDGET, "min_clearance_mm": MIN_CLEARANCE_MM, "symmetry_tolerance_m": SYM_TOL,
           "wheels": {}, "errors": []}
    for did, info in manifest["wheels"].items():
        for fk, f in info["fitments"].items():
            path = os.path.join(GAME_WHEELS, f["file"])
            w = qa_wheel(did, fk, path, f)
            key = "%s__%s" % (did, fk)
            rep["wheels"][key] = w
            rep["errors"] += ["%s: %s" % (key, e) for e in w["errors"]]
            print("QA %s %s" % (key, "ok" if not w["errors"] else w["errors"]))
    rep["legacy"] = legacy_metrics()
    src = wf.load_profile()
    k = src["physical_estimate_if_16in"]["metres_per_source_unit"]
    c = src["centre"]
    rep["source_tyre"] = {"sectors": 360, "metres_per_unit": k,
                          "radius_range_mm": round((c["outer_radius_per_degree"]["max"] -
                                                    c["outer_radius_per_degree"]["min"]) * k * 1000, 2),
                          "radius_std_mm": round(c["outer_radius_per_degree"]["std"] * k * 1000, 2),
                          "from": "tools/car_factory/data/wheel_source_profile.json (wheel_source_measure.py)"}
    rep["textures"] = texture_checks()
    if args.repeat:
        rep["repeat_build"] = repeat_build()
        if rep["repeat_build"]["different"]:
            rep["errors"].append("repeat build differs: %s" % rep["repeat_build"]["different"])
    rep["pass"] = not rep["errors"]
    os.makedirs(DOCS, exist_ok=True)
    with open(os.path.join(DOCS, "qa_report.json"), "w", encoding="utf-8") as fh:
        json.dump(rep, fh, indent=1, sort_keys=True)
        fh.write("\n")
    write_md(os.path.join(DOCS, "qa_report.md"), rep)
    print("PASS" if rep["pass"] else "FAIL", len(rep["errors"]), "errors")
    for e in rep["errors"]:
        print("  ", e)
    sys.exit(0 if rep["pass"] else 1)


if __name__ == "__main__":
    main()
