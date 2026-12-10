"""Recipe mode of import_ai_car.py (issue #109, A86 workshop): an owner's AI concept
body -> a clean, game-ready Car Factory GLB, driven by a JSON recipe.

  .venv/bin/python tools/car_factory/blender/import_ai_car.py -- \\
      --recipe tools/car_factory/data/a86_kitsune.json [--src-dir DIR] [--out-dir DIR]

DIR defaults to $A86_WORKSHOP_ASSETS (the owner's extracted A86_WORKSHOP_INPUTS);
the source GLB is read only, its SHA-256 must match the recipe.

Pipeline (deterministic, numpy on the full-resolution source, Blender for decimation
and export):
  1. weld the glTF seam split, turn the nose to +Y;
  2. measure the four hubs on the fused tyres (ring fit on the sidewall) and scale
     UNIFORMLY so the wheelbase is the recipe's (2.400 m); no per-axis stretch;
  3. colour class per face from the AI base colour (white / grey / dark / red /
     amber / yellow / cyan / blue);
  4. cut the fused wheels out (cylinder per hub) and drop floating leftovers;
  5. logical Car Factory keys per face: colour map, underside, recipe zones (lamps
     with lamp tags, plate, badge, exhaust), glass windows (zone + colour, small
     islands filled, one-ring seal), pop-up housing skins, unknown classes take
     their neighbours' key, small logo / text islands are erased;
  6. Taubin smoothing (no shrink) against AI surface noise; windows projected onto
     a fitted quadric (one smooth pane each);
  7. collapse decimation in Blender with one UV island per (key, lamp tag, part),
     so region boundaries survive the decimation;
  8. procedural parts: arch liners, cabin interior, pop-up housings with xenon
     projectors (KITSUNE), red LED strips (KAIJU);
  9. nwcf.finalize -> NW_Paint / NW_Atlas / NW_Glass, lamp tag in UV2.y
     (VariantMask layer, x stays 0 = shared), atlas textures, hub / hinge /
     exhaust empties, GLB + build report.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
import os
import struct
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
import scipy.sparse as sp  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from scipy.sparse.csgraph import connected_components  # noqa: E402

import nwcf  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
WHEELS_V2 = os.path.join(REPO, "game", "assets", "cars", "wheels", "v2", "wheels_v2.json")
CLASSES = ["white", "grey", "dark", "red", "amber", "yellow", "cyan", "blue"]
LAMP_TAGS = {1: "main", 2: "fog", 3: "tail_brake", 4: "indicator", 5: "reverse"}
## Zone keys baked as a flat colour by default (a zone may set "flat" explicitly).
FLAT_KEYS = {"plate_blank", "black_satin", "black_gloss"}
## Lamp tag in the mask texture's blue channel: tag * TAG_STEP / 255 (decoded with nearest sampling).
TAG_STEP = 40
LOG = []


def log(*a):
    msg = " ".join(str(x) for x in a)
    LOG.append(msg)
    print(msg, flush=True)


# ------------------------------------------------------------------ source

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 22), b""):
            h.update(chunk)
    return h.hexdigest()


def base_colour_image(path):
    """The base colour texture embedded in the source GLB (material 0), as uint8 RGB."""
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    raw = open(path, "rb").read()
    jl = struct.unpack("<I", raw[12:16])[0]
    j = json.loads(raw[20:20 + jl])
    binoff = 20 + jl + 8
    tex = j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    img = j["images"][j["textures"][tex]["source"]]
    bv = j["bufferViews"][img["bufferView"]]
    data = raw[binoff + bv.get("byteOffset", 0): binoff + bv.get("byteOffset", 0) + bv["byteLength"]]
    return np.asarray(Image.open(io.BytesIO(data)).convert("RGB"), np.uint8)


def load_arrays(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    M = np.array(obj.matrix_world)
    me = obj.data
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    V = co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    tv = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get("vertices", tv)
    tl = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get("loops", tl)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    TUV = uv.reshape(-1, 2)[tl].reshape(-1, 3, 2)
    return V, tv.reshape(-1, 3), TUV


def weld(V, T, q=2e-6):
    key = np.round(V / q).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    T2 = inv[T]
    ok = (T2[:, 0] != T2[:, 1]) & (T2[:, 1] != T2[:, 2]) & (T2[:, 2] != T2[:, 0])
    return V[first], T2, ok


def face_colours(T, TUV, img):
    H, W = img.shape[:2]
    pts = [TUV.mean(1)] + [TUV.mean(1) * 0.5 + TUV[:, k] * 0.5 for k in range(3)]
    acc = np.zeros((len(T), 3))
    for p in pts:
        x = np.clip((p[:, 0] % 1.0 * W).astype(np.int64), 0, W - 1)
        y = np.clip(((1.0 - p[:, 1] % 1.0) * H).astype(np.int64), 0, H - 1)
        acc += img[y, x] / 255.0
    return acc / len(pts)


def srgb_to_linear(c):
    c = np.asarray(c, np.float64)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def colour_class(col):
    mx, mn = col.max(1), col.min(1)
    S = (mx - mn) / np.maximum(mx, 1e-6)
    r, g, b = col.T
    d = np.maximum(mx - mn, 1e-9)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    cls = np.full(len(col), CLASSES.index("grey"), np.int8)
    cls[(mx > 0.70) & (S < 0.2)] = CLASSES.index("white")
    cls[mx < 0.22] = CLASSES.index("dark")
    sat = (S > 0.45) & (mx > 0.25)
    for name, lo, hi in (("red", 335, 374), ("red", -1, 14), ("amber", 14, 42), ("yellow", 42, 75),
                         ("cyan", 150, 200), ("blue", 200, 260)):
        cls[sat & (h >= lo) & (h < hi)] = CLASSES.index(name)
    return cls


# ------------------------------------------------------------------ topology helpers

def face_adjacency(T, nv):
    nf = len(T)
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1)
    fid = np.tile(np.arange(nf), 3)
    key = e[:, 0] * nv + e[:, 1]
    o = np.argsort(key, kind="stable")
    ks = key[o]
    same = ks[1:] == ks[:-1]
    a, b = fid[o][:-1][same], fid[o][1:][same]
    A = sp.coo_matrix((np.ones(len(a), np.float32), (a, b)), shape=(nf, nf)).tocsr()
    A = ((A + A.T) > 0).astype(np.float32).tocsr()
    boundary_edges = e[o][np.r_[~same, True] & np.r_[True, ~same]]
    return A, boundary_edges


def components(mask, A):
    idx = np.where(mask)[0]
    if len(idx) == 0:
        return []
    n, lab = connected_components(A[idx][:, idx], directed=False)
    order = np.argsort(lab, kind="stable")
    cuts = np.flatnonzero(np.diff(lab[order])) + 1
    return [idx[g] for g in np.split(order, cuts)]


def box_mask(C, box, mirror=False):
    x0, x1, y0, y1, z0, z1 = box
    def inside(xs):
        return (xs >= x0) & (xs <= x1) & (C[:, 1] >= y0) & (C[:, 1] <= y1) & (C[:, 2] >= z0) & (C[:, 2] <= z1)
    m = inside(C[:, 0])
    if mirror:
        m |= inside(-C[:, 0])
    return m


def normal_mask(N, C, constraints, mirror=False):
    m = np.ones(len(N), bool)
    for nx, ny, nz, mn in constraints or []:
        if mirror and nx != 0.0:
            # x component follows the side of the face (left side = mirrored zone)
            sx = np.where(C[:, 0] < 0.0, -1.0, 1.0)
            dot = N[:, 0] * nx * sx + N[:, 1] * ny + N[:, 2] * nz
        else:
            dot = N[:, 0] * nx + N[:, 1] * ny + N[:, 2] * nz
        m &= dot > mn
    return m


def face_geometry(V, T):
    C = V[T].mean(1)
    cr = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    ar = np.linalg.norm(cr, axis=1)
    return C, cr / np.maximum(ar, 1e-15)[:, None], ar * 0.5


# ------------------------------------------------------------------ hubs

def measure_hubs(V):
    """Hub centre / tyre ring radius / tread x span per wheel (nose +Y, source units).
    Ring fit: the strongest thin ring of sidewall vertices around a grid of centres
    (lower 220 degrees only: the arch hides the top), refined by a least-squares circle."""
    lo, hi = V.min(0), V.max(0)
    L = hi[1] - lo[1]
    halfw = np.abs(V[:, 0]).max()
    unit = L / 1.11            # the hub search window scales with the source size
    out = {}
    for axle, yg in (("front", hi[1] - 0.23 * L), ("rear", hi[1] - 0.79 * L)):
        for side in (-1, 1):
            sel = (V[:, 0] * side > halfw * 0.62) & (np.abs(V[:, 1] - yg) < 0.13 * unit) & (V[:, 2] < 0.2 * unit)
            P = V[sel][:, [1, 2]]
            best = None
            for cy in np.arange(yg - 0.04 * unit, yg + 0.04 * unit, 0.0015 * unit):
                for cz in np.arange(0.07 * unit, 0.11 * unit, 0.0015 * unit):
                    dd = P - (cy, cz)
                    r = np.hypot(dd[:, 0], dd[:, 1])
                    th = np.arctan2(dd[:, 1], dd[:, 0])
                    m = (r > 0.03 * unit) & (r < 0.11 * unit) & (th < math.radians(20)) & (th > math.radians(-200))
                    h, e = np.histogram(r[m], bins=np.arange(0.03, 0.11, 0.001) * unit)
                    k = int(np.argmax(h[40:])) + 40
                    sc = h[k - 1:k + 2].sum()
                    if best is None or sc > best[0]:
                        best = (sc, cy, cz, e[k] + 0.0005 * unit)
            sc, cy, cz, R = best
            dd = P - (cy, cz)
            ring = P[np.abs(np.hypot(dd[:, 0], dd[:, 1]) - R) < 0.002 * unit]
            A = np.c_[2 * ring, np.ones(len(ring))]
            (y0, z0, c), *_ = np.linalg.lstsq(A, (ring ** 2).sum(1), rcond=None)
            R0 = math.sqrt(c + y0 * y0 + z0 * z0)
            Q = V[sel]
            rq = np.hypot(Q[:, 1] - y0, Q[:, 2] - z0)
            xs = Q[(rq > R0 * 0.9) & (rq < R0 * 1.04) & (Q[:, 2] < z0)][:, 0] * side
            out[(axle, side)] = {"y": float(y0), "z": float(z0), "R": float(R0), "votes": int(sc),
                                 "x_in": float(np.percentile(xs, 1)), "x_out": float(np.percentile(xs, 99.5))}
    return out


# ------------------------------------------------------------------ smoothing / glass

def taubin(V, T, fixed, iters, lam=0.45, mu=-0.47):
    if iters <= 0:
        return V
    nv = len(V)
    e = np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(nv, nv)).tocsr()
    A = ((A + A.T) > 0).astype(np.float64)
    deg = np.asarray(A.sum(1)).ravel()
    W = sp.diags(1.0 / np.maximum(deg, 1)) @ A
    free = (~fixed & (deg > 0))[:, None]
    X = V.copy()
    for _ in range(iters):
        for f in (lam, mu):
            X = X + f * (W @ X - X) * free
    return X


def flatten_window(V, T, faces):
    """Project the inner vertices of one window onto its fitted quadric (one smooth pane)."""
    vids = np.unique(T[faces])
    P = V[vids]
    c = P.mean(0)
    u, s, vt = np.linalg.svd(P - c, full_matrices=False)
    ax, ay, an = vt[0], vt[1], vt[2]
    a = (P - c) @ ax
    b = (P - c) @ ay
    h = (P - c) @ an
    A = np.c_[np.ones_like(a), a, b, a * a, a * b, b * b]
    coef, *_ = np.linalg.lstsq(A, h, rcond=None)
    fit = A @ coef
    rms_before = float(np.sqrt(np.mean((h - fit) ** 2)))
    return vids, c + np.outer(a, ax) + np.outer(b, ay) + np.outer(fit, an), rms_before


def quadric_frame(P):
    """Least-squares quadric height field over the principal plane of the points P."""
    c = P.mean(0)
    _, _, vt = np.linalg.svd(P - c, full_matrices=False)
    ax, ay, an = vt[0], vt[1], vt[2]
    def coords(X):
        d = X - c
        return d @ ax, d @ ay, d @ an
    a, b, h = coords(P)
    coef, *_ = np.linalg.lstsq(np.c_[np.ones_like(a), a, b, a * a, a * b, b * b], h, rcond=None)
    def surf(a, b):
        return coef[0] + coef[1] * a + coef[2] * b + coef[3] * a * a + coef[4] * a * b + coef[5] * b * b
    def normal(a, b):
        da = coef[1] + 2 * coef[3] * a + coef[4] * b
        db = coef[2] + coef[4] * a + 2 * coef[5] * b
        n = an[None, :] - da[:, None] * ax[None, :] - db[:, None] * ay[None, :]
        return n / np.linalg.norm(n, axis=1, keepdims=True)
    coords.axis = an
    return coords, surf, normal


def pane_select(g, sd, cs, C, N, V, T, A, area, locked, log):
    """Issue #109 glass v3: the pane is GEOMETRY, not colour. Reflections painted into the AI texture made
    white 'paint' strips and islands inside the window opening (a white band across the windscreen, ragged
    white bits along the frames). Seed = every large dark component of the window; one quadric fitted to it;
    pane = every face of the window box, whatever its colour or (rippled) normal, that lies on that quadric
    inside the seed's 2D hull; then grown to the frame over faces that stay on the quadric and face its way
    (the frame step stops the growth)."""
    from scipy.spatial import ConvexHull, Delaunay
    big = max(area[c].sum() for c in cs)
    seed = np.concatenate([c for c in cs if area[c].sum() >= g.get("seed_min_frac", 0.08) * big])
    coords, surf, normal = quadric_frame(V[np.unique(T[seed])])
    tol = g.get("pane_tol_m", 0.025)
    cos_max = math.cos(math.radians(g.get("pane_angle_deg", 28.0)))
    box = list(g["box"])
    if sd == -1.0:
        box[0], box[1] = -g["box"][1], -g["box"][0]
    pad = g.get("grow_m", 0.05)
    bx = [box[0] - pad, box[1] + pad, box[2] - pad, box[3] + pad, box[4] - pad, box[5] + pad]
    cand = np.where(box_mask(C, bx) & ~locked)[0]
    a, b, h = coords(C[cand])
    on = np.abs(h - surf(a, b)) < tol
    facing = np.abs((N[cand] * normal(a, b)).sum(1)) > cos_max
    sa, sb, _ = coords(C[seed])
    p2 = np.c_[sa, sb]
    hv = p2[ConvexHull(p2).vertices]
    cen = hv.mean(0)
    d = np.linalg.norm(hv - cen, axis=1, keepdims=True)
    shrunk = cen + (hv - cen) * np.maximum(d - g.get("hull_shrink_m", 0.005), 0.0) / np.maximum(d, 1e-6)
    grown = cen + (hv - cen) * (d + pad) / np.maximum(d, 1e-6)
    q = np.c_[a, b]
    inside = Delaunay(shrunk).find_simplex(q) >= 0
    near = Delaunay(grown).find_simplex(q) >= 0
    wmask = np.zeros(len(C), bool)
    wmask[seed] = True
    wmask[cand[inside & on]] = True
    n_hull = int(wmask.sum())
    grow_ok = np.zeros(len(C), bool)
    grow_ok[cand[near & on & facing]] = True
    for _ in range(int(g.get("grow_rings", 12))):
        ring = ((A @ wmask.astype(np.float32)) > 0) & ~wmask & grow_ok
        if not ring.any():
            break
        wmask |= ring
    log("  pane %s%s: seed %d faces (%d components), on-quadric hull %d, grown to the frame %d faces, %.3f m2"
        % (g["name"], "" if sd is None else ("_L" if sd < 0 else "_R"), len(seed), sum(1 for c in cs if area[c].sum() >= g.get("seed_min_frac", 0.08) * big),
           n_hull, int(wmask.sum()), float(area[wmask].sum())))
    return wmask


def sd_convex(Q, P):
    """Exact signed distance (negative inside) from 2D points P to the convex CCW polygon Q."""
    dist = np.full(len(P), np.inf)
    inside = np.ones(len(P), bool)
    for i in range(len(Q)):
        q0, e = Q[i], Q[(i + 1) % len(Q)] - Q[i]
        d = P - q0
        t = np.clip((d @ e) / max(float(e @ e), 1e-12), 0.0, 1.0)
        dist = np.minimum(dist, np.linalg.norm(d - t[:, None] * e[None, :], axis=1))
        inside &= (e[0] * d[:, 1] - e[1] * d[:, 0]) >= 0.0
    return np.where(inside, -dist, dist)


def shrink_convex(Q, delta):
    """The convex CCW polygon Q moved inwards by delta (half-plane intersection)."""
    from scipy.spatial import ConvexHull, HalfspaceIntersection
    hs = []
    for i in range(len(Q)):
        e = Q[(i + 1) % len(Q)] - Q[i]
        n = np.array([-e[1], e[0]]) / max(np.linalg.norm(e), 1e-12)     # inward (left of a CCW edge)
        hs.append([-n[0], -n[1], float(n @ Q[i]) + delta])
    pts = HalfspaceIntersection(np.array(hs), Q.mean(0)).intersections
    return pts[ConvexHull(pts).vertices]


def pane_fields(g, sd, approx, V, T, C):
    """Issue #109 glass v3: smooth fields whose zero levels are the pane edge and the outer seal edge.
    f < 0 = inside the window's rounded, slightly inset outline (in its quadric frame) AND on the quadric
    (within pane_tol_m) AND inside the padded window box. The mesh is iso-cut exactly along them."""
    from scipy.spatial import ConvexHull
    coords, surf, _ = quadric_frame(V[np.unique(T[approx])])
    a, b, _ = coords(C[approx])
    p2 = np.c_[a, b]
    Q0 = p2[ConvexHull(p2).vertices]
    r = g.get("corner_r_m", 0.03)
    Q = shrink_convex(Q0, g.get("edge_inset_m", 0.004) + r)
    box = list(g["box"])
    if sd == -1.0:
        box[0], box[1] = -g["box"][1], -g["box"][0]
    pad = g.get("grow_m", 0.05)
    lo = np.array([box[0], box[2], box[4]]) - pad
    hi = np.array([box[1], box[3], box[5]]) + pad
    def field(X, extra, tol):
        out = np.ones(len(X))
        bd = np.max(np.maximum(lo - X, X - hi), axis=1)
        m = bd < 0.05
        a, b, h = coords(X[m])
        sd2 = sd_convex(Q, np.c_[a, b]) - r
        # deep inside the outline the AI pane may bulge further off its quadric (KAIJU: a 25-45 mm bump in the
        # windscreen): the depth tolerance grows smoothly from tol at the edge to tol + inner_tol_extra_m
        deep = np.clip((-sd2 - 0.03) / 0.07, 0.0, 1.0)
        tol_eff = tol + g.get("inner_tol_extra_m", 0.035) * deep * deep * (3.0 - 2.0 * deep)
        out[m] = np.maximum.reduce([sd2 - extra, np.abs(h - surf(a, b)) - tol_eff, bd[m]])
        return out
    seal_m, tol = g.get("seal_m", 0.016), g.get("pane_tol_m", 0.025)
    a_c, b_c, h_c = coords(np.zeros((1, 3)) + np.array([0.0, 0.0, 0.7]))
    out_sign = -1.0 if (h_c - surf(a_c, b_c))[0] > 0.0 else 1.0      # +1 = away from the cabin

    def push_inside(V, movable):
        """Cabin parts (e.g. the steering wheel rim) that poke through the projected pane inside its outline are
        moved push_m behind the glass along the pane's height axis. Modifies V; returns the moved vertex count."""
        push = g.get("push_m", 0.015)
        bd = np.max(np.maximum(lo - V, V - hi), axis=1)
        idx = np.where(movable & (bd < 0.0))[0]
        a, b, h = coords(V[idx])
        rel = (h - surf(a, b)) * out_sign                  # > 0 = outside the glass
        inside = sd_convex(Q, np.c_[a, b]) - r < -(seal_m + 0.01)
        poke = inside & (rel > -push) & (rel < 0.08)
        V[idx[poke]] += np.outer((-push - rel[poke]) * out_sign, coords.axis)
        return int(poke.sum())
    return (lambda X: field(X, 0.0, tol)), (lambda X: field(X, seal_m, tol + 0.02)), push_inside, coords


def glass_debug(out, cid, windows, V, T, key, glass_k, seal_k, col, log):
    """Each window drawn flat in its own quadric frame: glass cyan, seal black, the rest in the AI face colour."""
    from PIL import Image, ImageDraw
    os.makedirs(out, exist_ok=True)
    C = V[T].mean(1)
    for name, faces in windows:
        coords, _, _ = quadric_frame(V[np.unique(T[faces])])
        a0, b0, _ = coords(C[faces])
        lo = np.array([a0.min(), b0.min()]) - 0.12
        hi = np.array([a0.max(), b0.max()]) + 0.12
        sel = np.where((np.abs(coords(C)[0] - (lo[0] + hi[0]) / 2) < (hi[0] - lo[0]) / 2) &
                       (np.abs(coords(C)[1] - (lo[1] + hi[1]) / 2) < (hi[1] - lo[1]) / 2) &
                       (np.abs(coords(C)[2]) < 0.25))[0]
        sc = 1400.0 / max(hi - lo)
        W, H = int((hi[0] - lo[0]) * sc) + 1, int((hi[1] - lo[1]) * sc) + 1
        im = Image.new("RGB", (W, H), (255, 0, 255))
        dr = ImageDraw.Draw(im)
        # far faces first so the outer skin wins
        order = sel[np.argsort(coords(C[sel])[2])]
        for f in order:
            a, b, _ = coords(V[T[f]])
            pts = [((x - lo[0]) * sc, H - (y - lo[1]) * sc) for x, y in zip(a, b)]
            if key[f] == glass_k:
                c = (0, 200, 230)
            elif key[f] == seal_k:
                c = (10, 10, 10)
            else:
                c = tuple(int(255 * min(1.0, max(0.0, v))) for v in col[f][:3])
            dr.polygon(pts, fill=c)
        p = os.path.join(out, "%s_%s.png" % (cid, name))
        im.save(p)
        log("glass debug:", p)


# ------------------------------------------------------------------ Blender mesh I/O

def mesh_object(name, V, T, cid):
    """Triangles -> Blender object; UVMap holds one point per class id (decimation seams)."""
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(V))
    me.vertices.foreach_set("co", V.astype(np.float32).ravel())
    me.loops.add(len(T) * 3)
    me.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
    me.polygons.add(len(T))
    me.polygons.foreach_set("loop_start", (np.arange(len(T)) * 3).astype(np.int32))
    me.update(calc_edges=True)
    uv = me.uv_layers.new(name="UVMap")
    u = np.repeat((cid.astype(np.float64) + 0.5) / 1024.0, 3)
    uv.data.foreach_set("uv", np.c_[u, np.full_like(u, 0.5)].astype(np.float32).ravel())
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def read_object(obj):
    me = obj.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", co)
    nt = len(me.loop_triangles)
    tv = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get("vertices", tv)
    tl = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get("loops", tl)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers["UVMap"].data.foreach_get("uv", uv)
    u = uv.reshape(-1, 2)[tl.reshape(-1, 3)[:, 0], 0]
    return co.reshape(-1, 3), tv.reshape(-1, 3), np.floor(u * 1024.0).astype(np.int64)


def keyed_object(name, V, T, keys, tags, origin=(0.0, 0.0, 0.0)):
    """Final object: L_<key> material slots, UVMap (filled by finalize), VariantMask = (0, lamp tag)."""
    ukeys = sorted(set(keys))
    me = bpy.data.meshes.new(name)
    Vl = V - np.asarray(origin)
    me.vertices.add(len(Vl))
    me.vertices.foreach_set("co", Vl.astype(np.float32).ravel())
    me.loops.add(len(T) * 3)
    me.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
    me.polygons.add(len(T))
    me.polygons.foreach_set("loop_start", (np.arange(len(T)) * 3).astype(np.int32))
    me.update(calc_edges=True)
    for k in ukeys:
        me.materials.append(nwcf.logical_material(k))
    me.polygons.foreach_set("material_index", np.array([ukeys.index(k) for k in keys], np.int32))
    me.uv_layers.new(name="UVMap")
    vm = me.uv_layers.new(name=nwcf.VARIANT_LAYER)
    t = np.repeat(np.asarray(tags, np.float64), 3)
    vm.data.foreach_set("uv", np.c_[np.zeros_like(t), t].astype(np.float32).ravel())
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def part_object(part, tag=0):
    obj = part.to_object()
    me = obj.data
    if "UVMap" not in me.uv_layers:
        me.uv_layers.new(name="UVMap")
    vm = me.uv_layers.get(nwcf.VARIANT_LAYER) or me.uv_layers.new(name=nwcf.VARIANT_LAYER)
    for d in vm.data:
        d.uv = (0.0, float(tag))
    return obj


def tag_faces(obj, key_tags):
    """Lamp tags per logical key on a procedural object (key -> tag)."""
    me = obj.data
    keys = [m.name[2:] for m in me.materials]
    vm = me.uv_layers[nwcf.VARIANT_LAYER]
    for p in me.polygons:
        t = key_tags.get(keys[p.material_index], 0)
        for li in p.loop_indices:
            vm.data[li].uv = (0.0, float(t))


def decimate(obj, target, border=None, factor=0.0):
    """Collapse decimation; `border` (bool per vertex) is protected by a vertex group
    so thin stripes and region borders keep their resolution."""
    n0 = len(obj.data.polygons)
    if target >= n0:
        return n0
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = target / n0
    mod.use_collapse_triangulate = True
    if border is not None and factor > 0.0:
        # Blender: the group weight says how freely a vertex may collapse (1 = fully);
        # borders get a lower weight so they keep more of their resolution.
        vg = obj.vertex_groups.new(name="border")
        vg.add([int(i) for i in np.where(~border)[0]], 1.0, "REPLACE")
        vg.add([int(i) for i in np.where(border)[0]], factor, "REPLACE")
        mod.vertex_group = "border"
        mod.vertex_group_factor = 1.0
    nwcf.apply_modifiers(obj)
    return len(obj.data.polygons)


def iso_cut_fast(V, T, TUV, f):
    """Split every triangle crossing f == 0 (f per vertex); new edge points are shared,
    per-corner UVs are interpolated. Returns V, T, TUV and the parent face of each triangle."""
    s = f[T] > 0.0
    cnt = s.sum(1)
    mixed = (cnt == 1) | (cnt == 2)
    keep_T, keep_UV = T[~mixed], TUV[~mixed]
    parent_keep = np.where(~mixed)[0]
    mi = np.where(mixed)[0]
    sm = s[mi]
    lone = np.where(cnt[mi] == 1, sm.argmax(1), (~sm).argmax(1))
    order = (lone[:, None] + np.arange(3)[None, :]) % 3
    tri = np.take_along_axis(T[mi], order, 1)
    uvs = np.take_along_axis(TUV[mi], order[:, :, None], 1)
    a, b, c = tri[:, 0], tri[:, 1], tri[:, 2]
    def edge_points(p, q):
        t = np.clip(f[p] / (f[p] - f[q]), 0.01, 0.99)
        return t
    tab = np.clip(f[a] / (f[a] - f[b]), 0.01, 0.99)
    tac = np.clip(f[a] / (f[a] - f[c]), 0.01, 0.99)
    keys = np.r_[np.sort(np.c_[a, b], 1), np.sort(np.c_[a, c], 1)]
    pts = np.r_[V[a] + (V[b] - V[a]) * tab[:, None], V[a] + (V[c] - V[a]) * tac[:, None]]
    uk, first, inv = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    inv = inv.ravel()
    new_ids = len(V) + np.arange(len(uk))
    V2 = np.r_[V, pts[first]]
    ab, ac = new_ids[inv[:len(mi)]], new_ids[inv[len(mi):]]
    uab = uvs[:, 0] + (uvs[:, 1] - uvs[:, 0]) * tab[:, None]
    uac = uvs[:, 0] + (uvs[:, 2] - uvs[:, 0]) * tac[:, None]
    t1 = np.c_[a, ab, ac]; u1 = np.stack([uvs[:, 0], uab, uac], 1)
    t2 = np.c_[ab, b, c]; u2 = np.stack([uab, uvs[:, 1], uvs[:, 2]], 1)
    t3 = np.c_[ab, c, ac]; u3 = np.stack([uab, uvs[:, 2], uac], 1)
    T2 = np.r_[keep_T, t1, t2, t3]
    UV2 = np.r_[keep_UV, u1, u2, u3]
    parent = np.r_[parent_keep, mi, mi, mi]
    return V2, T2, UV2, parent


def fv_extend(f, V):
    """Field of the cut mesh: new (cut) vertices lie on the zero level."""
    out = np.zeros(len(V))
    out[:len(f)] = f
    return out


def fv_face(f, T):
    return f[T].mean(1)


def iso_cut(V, T, f, thr=0.5):
    """Split triangles along f == thr (linear on each edge); edge points are shared."""
    side = f >= thr
    V = [tuple(v) for v in V]
    cache = {}
    def mid(a, b):
        k = (a, b) if a < b else (b, a)
        if k not in cache:
            t = (thr - f[a]) / (f[b] - f[a])
            t = min(max(t, 0.02), 0.98)
            pa, pb = np.asarray(V[a]), np.asarray(V[b])
            V.append(tuple(pa + (pb - pa) * t))
            cache[k] = len(V) - 1
        return cache[k]
    out = []
    for a, b, c in T:
        sa, sb, sc = side[a], side[b], side[c]
        if sa == sb == sc:
            out.append((a, b, c))
            continue
        # rotate so that `a` is the lone vertex
        if sb != sa and sb != sc:
            a, b, c = b, c, a
        elif sc != sa and sc != sb:
            a, b, c = c, a, b
        ab, ac = mid(a, b), mid(a, c)
        out += [(a, ab, ac), (ab, b, c), (ab, c, ac)]
    return np.asarray(V), np.asarray(out, np.int64)


# ------------------------------------------------------------------ procedural parts

def arch_liner(hub, R, x_inner, x_outer, side, skin=None):
    """Dark wheel-well liner: an arc band over the wheel + the inner wall disc.

    The band stays BEHIND the body skin: it only covers the arch from 15 to 165 degrees (nothing
    below the hub line, where there is no fender) and its outer edge follows the skin's lip per
    angle (`skin` = the decimated body vertices), minus 4 mm, so no black strip pokes out past
    the body outline however much the wheels are pushed out or cambered."""
    part = nwcf.Part("liner")
    y0, z0 = hub
    angs = np.radians(np.linspace(15.0, 165.0, 31))
    outer = []
    for a in angs:
        xo = abs(x_outer)
        if skin is not None:
            d = np.hypot(skin[:, 1] - y0, skin[:, 2] - z0)
            ang = np.arctan2(skin[:, 2] - z0, skin[:, 1] - y0)
            sel = (d > R - 0.01) & (d < R + 0.025) & (np.abs(ang - a) < math.radians(4.0)) & (skin[:, 0] * side > 0.0)
            if sel.any():
                ax_ = np.abs(skin[sel, 0])
                if os.environ.get("A86_LINER_DEBUG") and side < 0 and y0 > 0 and int(math.degrees(a)) % 30 == 0:
                    log("liner dbg ang %.0f: x_out-0.012 = %.3f, skin |x| min %.3f p25 %.3f med %.3f max %.3f (n=%d)"
                        % (math.degrees(a), xo, ax_.min(), np.percentile(ax_, 25), np.median(ax_), ax_.max(), len(ax_)))
                xo = min(xo, float(np.min(ax_)) - 0.004)
        outer.append(max(xo, abs(x_inner) + 0.05))
    rows = [[(x_inner * side, y0 + R * math.cos(a), max(0.02, z0 + R * math.sin(a))) for a in angs],
            [(outer[k] * side, y0 + R * math.cos(a), max(0.02, z0 + R * math.sin(a))) for k, a in enumerate(angs)]]
    _, faces = part.grid(rows, "well", orient=None)
    for f in faces:
        f.normal_update()
        c = f.calc_center_median()
        if f.normal.dot(Vector((0.0, y0 - c.y, z0 - c.z))) < 0.0:
            f.normal_flip()
    ring = [part.bm.verts.new(Vector((x_inner * side, y0 + R * math.cos(a), max(0.02, z0 + R * math.sin(a)))))
            for a in np.radians(np.linspace(0.0, 360.0, 40, endpoint=False))]
    cv = part.bm.verts.new(Vector((x_inner * side, y0, z0)))
    for k in range(len(ring)):
        f = part.face([cv, ring[k], ring[(k + 1) % len(ring)]], "well", smooth=False)
        if f is not None:
            f.normal_update()
            if f.normal.x * side < 0.0:
                f.normal_flip()
    return part_object(part)


def prism(part, bottom, top, key, inward=False, skip_top=False):
    """Closed prism between two 4-point rings (same order); normals out (or in)."""
    vb = [part.bm.verts.new(Vector(p)) for p in bottom]
    vt = [part.bm.verts.new(Vector(p)) for p in top]
    faces = [part.face(list(reversed(vb)), key, smooth=False)]
    if not skip_top:
        faces.append(part.face(vt, key, smooth=False))
    for k in range(4):
        k2 = (k + 1) % 4
        faces.append(part.face([vb[k], vb[k2], vt[k2], vt[k]], key, smooth=False))
    faces = [f for f in faces if f is not None]
    c = sum((Vector(p) for p in bottom + top), Vector()) / 8.0
    for f in faces:
        f.normal_update()
        out = (f.calc_center_median() - c).dot(f.normal) > 0.0
        if out == inward:
            f.normal_flip()
    return faces


def interior(cab):
    """Dark cabin (seen through the tinted glass): an inward-facing shell, dash and two seats."""
    part = nwcf.Part("interior")
    b, t = cab["bottom"], cab["top"]          # [x half, y rear, y front, z]
    ring = lambda hx, yr, yf, z: [(-hx, yr, z), (hx, yr, z), (hx, yf, z), (-hx, yf, z)]
    prism(part, ring(*b), ring(*t), "interior", inward=True)
    d = cab["dash"]                            # [x half, y rear, y front, z low, z high]
    prism(part, ring(d[0], d[1], d[2], d[3]), ring(d[0], d[1], d[2], d[4]), "interior")
    for sx in (-1.0, 1.0):
        s = cab["seat"]                        # [x centre, half width, y back, y front, z base, z cushion, z top]
        xc, hw = s[0] * sx, s[1]
        cushion_b = [(xc - hw, s[2], s[4]), (xc + hw, s[2], s[4]), (xc + hw, s[3], s[4]), (xc - hw, s[3], s[4])]
        cushion_t = [(p[0], p[1], s[5]) for p in cushion_b]
        prism(part, cushion_b, cushion_t, "seat")
        back_b = [(xc - hw, s[2] - 0.11, s[5]), (xc + hw, s[2] - 0.11, s[5]), (xc + hw, s[2], s[5]), (xc - hw, s[2], s[5])]
        back_t = [(xc - hw * 0.8, s[2] - 0.20, s[6]), (xc + hw * 0.8, s[2] - 0.20, s[6]),
                  (xc + hw * 0.8, s[2] - 0.11, s[6]), (xc - hw * 0.8, s[2] - 0.11, s[6])]
        prism(part, back_b, back_t, "seat")
    return part_object(part)


def disc(part, centre, normal, radius, key, segments=20, ring_key=None, ring_w=0.0):
    n = Vector(normal).normalized()
    a = n.cross(Vector((1.0, 0.0, 0.0)))
    if a.length < 1e-3:
        a = n.cross(Vector((0.0, 0.0, 1.0)))
    a.normalize()
    b = n.cross(a)
    c = Vector(centre)
    pts = [c + (a * math.cos(t) + b * math.sin(t)) * radius for t in np.linspace(0, math.tau, segments, endpoint=False)]
    vs = [part.bm.verts.new(p) for p in pts]
    cv = part.bm.verts.new(c + n * 0.002)
    for k in range(segments):
        f = part.face([cv, vs[k], vs[(k + 1) % segments]], key)
        if f is not None:
            f.normal_update()
            if f.normal.dot(n) < 0:
                f.normal_flip()
    if ring_key:
        outer = [part.bm.verts.new(c - n * 0.004 + (a * math.cos(t) + b * math.sin(t)) * (radius + ring_w))
                 for t in np.linspace(0, math.tau, segments, endpoint=False)]
        for k in range(segments):
            k2 = (k + 1) % segments
            f = part.face([vs[k], outer[k], outer[k2], vs[k2]], ring_key, smooth=False)
            if f is not None:
                f.normal_update()
                if f.normal.dot(n) < 0:
                    f.normal_flip()


def popup_parts(skin_V, hinge, rc):
    """Housing under one pop-up skin (local to the hinge) + the body's bucket (world).
    The housing rotates about the hinge (+X axis) by open_deg; its lamp face points
    forward-down by open_deg when closed so it points straight forward when open."""
    th = math.radians(rc["open_deg"])
    depth = rc["depth_m"]
    lo, hi = np.percentile(skin_V, 2, axis=0), np.percentile(skin_V, 98, axis=0)
    x0, x1 = lo[0] + 0.006, hi[0] - 0.006
    yr, yf = hinge[1] + 0.006, hi[1] - 0.016
    zt = np.percentile(skin_V[:, 2], 30) - 0.008
    # the lid's front lip wraps down: the housing's front face stays behind its lowest part
    lip = skin_V[skin_V[:, 2] < zt]
    if len(lip) > 8:
        yf = min(yf, float(np.percentile(lip[:, 1], 5)) - 0.010)
    rise = math.tan(math.pi / 2 - th)          # lamp face slope (rises towards the front)
    zr, zf = zt - depth, zt - depth + rise * (yf - yr)
    h = Vector(hinge)
    loc = lambda p: Vector(p) - h
    part = nwcf.Part("popup_housing")
    bottom = [loc((x0, yr, zr)), loc((x1, yr, zr)), loc((x1, yf, zf)), loc((x0, yf, zf))]
    top = [loc((x0, yr, zt)), loc((x1, yr, zt)), loc((x1, yf, zt)), loc((x0, yf, zt))]
    prism(part, bottom, top, "lamp_housing")
    n = Vector((0.0, -rise, -1.0)).normalized()     # lamp face normal (closed)
    w = x1 - x0
    r = min(rc["lens_radius_m"], w * 0.2, (yf - yr) * 0.38)
    for fx in (0.28, 0.72):
        cx = x0 + w * fx
        cy = (yr + yf) * 0.5
        cz = zr + rise * (cy - yr)
        disc(part, loc((cx, cy, cz)) + n * 0.003, n, r, "xenon_lens", ring_key="chrome", ring_w=0.008)
    housing = part_object(part)
    tag_faces(housing, {"xenon_lens": 1})
    # bucket in the body (open top), slightly larger and deeper than the housing
    bpart = nwcf.Part("popup_bucket")
    bx0, bx1 = lo[0] - 0.002, hi[0] + 0.002
    # the bucket stays under the lid everywhere: its front wall sits behind the lid's front lip
    # and ends below the lip's lowest edge (the lid rounds down over the nose)
    by0, by1 = hinge[1] - 0.004, yf + 0.008
    lip_z = float(np.percentile(skin_V[:, 2], 2))
    zb, ztop = min(zt - depth - 0.03, lip_z - 0.03), zt + 0.004
    ztf = min(ztop, lip_z - 0.004)
    prism(bpart, [(bx0, by0, zb), (bx1, by0, zb), (bx1, by1, zb), (bx0, by1, zb)],
          [(bx0, by0, ztop), (bx1, by0, ztop), (bx1, by1, ztf), (bx0, by1, ztf)], "well", inward=True, skip_top=True)
    bucket = part_object(bpart)
    # where the beams start when open (lens centre rotated about the hinge), Blender coords
    c_local = loc((x0 + w * 0.5, (yr + yf) * 0.5, zr + rise * ((yr + yf) * 0.5 - yr)))
    open_c = Matrix.Rotation(th, 4, "X") @ c_local + h
    return housing, bucket, open_c


def led_strips(body, rc):
    """Thin red LED bars laid on the rear lamp panel surface (ray cast from behind)."""
    from mathutils.bvhtree import BVHTree
    deps = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(body, deps)
    part = nwcf.Part("led")
    x_a, x_b = rc["x"]
    hh = rc["height_m"] * 0.5
    for side in (-1.0, 1.0):
        for zc in rc["z"]:
            rows = []
            for zz in (zc - hh, zc + hh):
                row = []
                for x in np.linspace(x_a, x_b, 14):
                    hit = tree.ray_cast(Vector((x * side, -4.0, zz)), Vector((0.0, 1.0, 0.0)))
                    if hit[0] is None:
                        raise RuntimeError("LED strip ray missed the rear panel at x=%.3f z=%.3f" % (x, zz))
                    row.append(hit[0] + hit[1].normalized() * rc["proud_m"])
                rows.append(row)
            _, faces = part.grid(rows, rc["key"])
            for f in faces:
                f.normal_update()
                if f.normal.y > 0.0:
                    f.normal_flip()
            # end caps / lower lip so the bar reads as a raised strip
            for row in (rows[0],):
                pass
    strips = part_object(part)
    tag_faces(strips, {rc["key"]: int(rc["lamp"])})
    return strips


# ------------------------------------------------------------------ main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--recipe", required=True)
    ap.add_argument("--src-dir", default=os.environ.get("A86_WORKSHOP_ASSETS", ""))
    ap.add_argument("--out-dir", default=os.path.join(REPO, "game", "assets", "cars", "a86"))
    ap.add_argument("--report-dir", default=os.path.join(REPO, "docs", "car_factory", "a86"))
    ap.add_argument("--glass-debug", default="", help="write per-window classification images here and stop before the bake")
    args, _ = ap.parse_known_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    t_start = time.time()
    rc = json.load(open(args.recipe))
    cid_name = rc["id"]
    src = os.path.join(args.src_dir, rc["source"]["file"])
    digest = sha256(src)
    if digest != rc["source"]["sha256"]:
        raise SystemExit("SHA-256 mismatch for %s: %s" % (src, digest))
    log("source", rc["source"]["file"], "sha256 OK")
    img = base_colour_image(src)
    V, T, TUV = load_arrays(src)
    n_src = len(T)
    col = face_colours(T, TUV, img)
    V, T, ok = weld(V, T)
    T, col, TUV = T[ok], col[ok], TUV[ok]
    log("source triangles %d, welded vertices %d, degenerate dropped %d" % (n_src, len(V), int((~ok).sum())))
    if rc.get("nose", "-y") == "-y":
        V = V * np.array([-1.0, -1.0, 1.0])
    hubs = measure_hubs(V)
    yf = np.mean([hubs[("front", s)]["y"] for s in (-1, 1)])
    yr = np.mean([hubs[("rear", s)]["y"] for s in (-1, 1)])
    s = rc["wheelbase_m"] / (yf - yr)
    V = V * s
    for h in hubs.values():
        for k in ("y", "z", "R", "x_in", "x_out"):
            h[k] *= s
    xc = np.mean([(h["x_in"] + h["x_out"]) * 0.5 * side for (ax, side), h in hubs.items()])
    V[:, 0] -= xc
    for (ax, side), h in hubs.items():
        h["x_in"] -= xc * side
        h["x_out"] -= xc * side
    ymid = (V[:, 1].min() + V[:, 1].max()) * 0.5
    V[:, 1] -= ymid
    for h in hubs.values():
        h["y"] -= ymid
    log("uniform scale %.5f (wheelbase %.4f source units -> %.3f m); x centred by %.4f m, y by %.4f m"
        % (s, (yf - yr), rc["wheelbase_m"], xc, ymid))
    for (ax, side), h in sorted(hubs.items()):
        log("  hub %-5s %+d: y %.4f z %.4f AI tyre R %.4f tread x %.3f..%.3f (ring votes %d)"
            % (ax, side, h["y"], h["z"], h["R"], h["x_in"], h["x_out"], h["votes"]))
    cls = colour_class(col)
    C, N, area = face_geometry(V, T)

    # ---- wheels out
    # The cut follows the larger of the AI tyre and the spec tyre (+ the arch gap), the spec tyre
    # centred where it will stand (its radius above the ground under the AI hub height): a spec
    # tyre larger than the AI's trims the arch lip instead of clipping through it.
    wheels_v2 = json.load(open(WHEELS_V2))["wheels"]
    fit = {ax: wheels_v2[rc["fitment"][ax]["design"]]["fitments"][rc["fitment"][ax]["fitment"]] for ax in ("front", "rear")}
    gap = float(rc.get("arch_gap_m", 0.010))
    # Signed "inside the wheel volume" field per vertex (> 0 inside); the mesh is cut exactly
    # along its zero level (clean round arch edges), then everything inside is dropped.
    fv = np.full(len(V), -1.0)
    for (ax, side), h in hubs.items():
        xs = V[:, 0] * side
        r_s, w_s = fit[ax]["tyre_radius_m"], fit[ax]["tyre_width_m"]
        # both cylinders around the AI hub: the spec tyre takes the AI wheel's place in the body
        r = np.hypot(V[:, 1] - h["y"], V[:, 2] - h["z"])
        r2 = r
        x_lo = min(h["x_in"], h["x_out"] - w_s) - 0.05
        g_ai = np.minimum.reduce([h["R"] + 0.015 - r, xs - (h["x_in"] - 0.05), (h["x_out"] + 0.03) - xs])
        g_sp = np.minimum.reduce([r_s + gap - r2, xs - x_lo, (h["x_out"] + 0.03) - xs])
        h["trimmed"] = int(((g_sp > 0) & (g_ai <= 0)).sum())
        fv = np.maximum(fv, np.maximum(g_ai, g_sp))
    n_before = len(T)
    V, T, TUV, parent = iso_cut_fast(V, T, TUV, fv)
    cls, col = cls[parent], col[parent]
    C, N, area = face_geometry(V, T)
    keep = fv_face(fv_extend(fv, V), T) <= 0.0
    gone = ~keep
    log("wheel cut: iso-cut %d -> %d triangles along the wheel cylinders" % (n_before, len(T)))
    T, cls, C, N, area, col, TUV = T[keep], cls[keep], C[keep], N[keep], area[keep], col[keep], TUV[keep]
    A, _ = face_adjacency(T, len(V))
    comps = components(np.ones(len(T), bool), A)
    big = max(comps, key=len)
    small = np.concatenate([c for c in comps if len(c) < 300] or [np.zeros(0, np.int64)])
    keep = np.ones(len(T), bool)
    keep[small] = False
    log("wheel cut: %d faces removed, %d floating pieces (%d faces) dropped, main body %d faces; arch trimmed for the spec tyre: %s"
        % (int(gone.sum()), sum(1 for c in comps if len(c) < 300), len(small), len(big),
           ", ".join("%s%+d %d faces" % (ax, sd, h["trimmed"]) for (ax, sd), h in sorted(hubs.items()))))
    T, cls, C, N, area, col, TUV = T[keep], cls[keep], C[keep], N[keep], area[keep], col[keep], TUV[keep]
    # what is left around each wheel (relative to the AI hub, the outer 0.30 m of the track): the
    # ride-height step fits the spec tyre into it
    for (ax, side), h in hubs.items():
        r = np.hypot(C[:, 1] - h["y"], C[:, 2] - h["z"])
        xs = C[:, 0] * side
        sel = (xs > h["x_out"] - 0.30) & (xs < h["x_out"] + 0.005) & (r < h["R"] + 0.3)
        h["near"] = np.c_[C[sel, 1] - h["y"], C[sel, 2] - h["z"], xs[sel]]
    used = np.unique(T)
    remap = -np.ones(len(V), np.int64)
    remap[used] = np.arange(len(used))
    V, T = V[used], remap[T]
    A, bedges = face_adjacency(T, len(V))
    nf = len(T)

    # ---- logical keys
    keys_tab = []                              # key names; face key = index
    def kid(name):
        if name not in keys_tab:
            keys_tab.append(name)
        return keys_tab.index(name)
    PROP = -1
    key = np.full(nf, PROP, np.int64)
    for cname, kname in rc["colour_keys"].items():
        if kname != "propagate":
            key[cls == CLASSES.index(cname)] = kid(kname)
    tag = np.zeros(nf, np.int64)
    group = np.zeros(nf, np.int64)            # 0 body, 1 pop-up left, 2 pop-up right
    locked = np.zeros(nf, bool)
    # Texture bake: faces whose AI texture is replaced by a flat colour (cleaned: logos / text,
    # plate, badge, recoloured lamp panels); every other face keeps the AI texture.
    use_flat = np.zeros(nf, bool)
    flat_rgb = np.zeros((nf, 3))
    un = rc.get("under", {})
    under = (N[:, 2] < un.get("nz_max", -0.6)) & (C[:, 2] < un.get("z_max", 0.3))
    key[under] = kid("under")
    zone_report = {}
    for z in rc.get("zones", []):
        m = box_mask(C, z["box"], z.get("mirror", False)) & normal_mask(N, C, z.get("normal"), z.get("mirror", False)) & ~locked
        if "cls" in z:
            m &= np.isin(cls, [CLASSES.index(c) for c in z["cls"]])
        key[m] = kid(z["key"])
        tag[m] = int(z.get("lamp", 0))
        locked |= m
        zone_report[z["name"]] = {"faces": int(m.sum()), "area_m2": round(float(area[m].sum()), 4)}
    # unknown classes take their neighbours' key (majority, iterated)
    for it in range(60):
        unk = key == PROP
        if not unk.any():
            break
        known = np.where(~unk)[0]
        K = len(keys_tab)
        onehot = sp.csr_matrix((np.ones(len(known), np.float32), (known, key[known])), shape=(nf, K))
        votes = (A[unk] @ onehot).toarray()
        has = votes.sum(1) > 0
        idx = np.where(unk)[0][has]
        key[idx] = votes[has].argmax(1)
    key[key == PROP] = kid("black_satin")
    # glass windows
    glass_k = kid("glass")
    seal_k = kid("black_satin")
    windows = []
    panes = {}
    for g in rc.get("glass", []):
        sides = [1.0, -1.0] if g.get("mirror") else [None]
        for sd in sides:
            box = list(g["box"])
            if sd == -1.0:
                box[0], box[1] = -g["box"][1], -g["box"][0]
            region = box_mask(C, box) & normal_mask(N, C, g.get("normal"), g.get("mirror", False)) & ~locked
            if "max_abs_nx" in g:                    # e.g. a hatch between side-facing pillars
                region &= np.abs(N[:, 0]) < g["max_abs_nx"]
            cand = region & np.isin(cls, [CLASSES.index(c) for c in g["cls"]])
            cs = components(cand, A)
            if not cs:
                log("  WARNING glass window %s side %s: no candidate faces" % (g["name"], sd))
                continue
            win = max(cs, key=lambda c: area[c].sum())
            wmask = np.zeros(nf, bool)
            wmask[win] = True
            if g.get("pane"):
                approx = pane_select(g, sd, cs, C, N, V, T, A, area, locked, log)
                f_glass, f_seal, push_inside, _ = pane_fields(g, sd, np.where(approx)[0], V, T, C)
                n0 = len(T)
                for fld in (f_glass, f_seal):
                    V, T, TUV, parent = iso_cut_fast(V, T, TUV, fld(V))
                    key, tag, group, locked, use_flat, flat_rgb, cls, col = (
                        x[parent] for x in (key, tag, group, locked, use_flat, flat_rgb, cls, col))
                    windows = [(wn, np.where(np.isin(parent, wf))[0]) for wn, wf in windows]
                C, N, area = face_geometry(V, T)
                A, bedges = face_adjacency(T, len(V))
                nf = len(T)
                wmask = (f_glass(C) < 0.0) & ~locked
                seal = (f_seal(C) < 0.0) & ~wmask & ~locked
                log("  pane %s: cut along the rounded outline (+%d triangles): glass %d faces %.3f m2, seal %d faces %.3f m2"
                    % (g["name"], len(T) - n0, int(wmask.sum()), float(area[wmask].sum()), int(seal.sum()), float(area[seal].sum())))
                key[seal] = seal_k
                key[wmask] = glass_k
                locked |= wmask | seal
                movable = np.ones(len(V), bool)
                movable[np.unique(T[wmask | seal | (key == glass_k) | (key == seal_k)])] = False
                moved = push_inside(V, movable)
                if moved:
                    C, N, area = face_geometry(V, T)
                log("  pane %s: %d cabin vertices poking through the pane moved behind it" % (g["name"], moved))
                windows.append((g["name"] + ("" if sd is None else ("_L" if sd < 0 else "_R")), np.where(wmask)[0]))
                panes[windows[-1][0]] = True
                continue
            elif g.get("hull"):
                # the window is convex: every region face inside the (slightly shrunk) convex hull
                # of the glass faces is glass (reflections painted into the AI texture break it up)
                from scipy.spatial import ConvexHull, Delaunay
                cw = C[win]
                mu = cw.mean(0)
                _, _, vt = np.linalg.svd(cw - mu, full_matrices=False)
                to2 = lambda X: (X - mu) @ vt[:2].T
                p2 = to2(cw)
                hv = p2[ConvexHull(p2).vertices]
                cen = hv.mean(0)
                d = np.linalg.norm(hv - cen, axis=1, keepdims=True)
                hv = cen + (hv - cen) * np.maximum(d - g.get("hull_shrink_m", 0.012), 0.0) / np.maximum(d, 1e-6)
                ri = np.where(region)[0]
                inside = Delaunay(hv).find_simplex(to2(C[ri])) >= 0
                added = int((~wmask[ri] & inside).sum())
                wmask[ri[inside]] = True
                log("  window %s: convex hull fill +%d faces" % (g["name"], added))
            # fill islands inside the window (reflection streaks, sticker text): small ones fully
            # enclosed by glass, and any whose border is mostly glass (fill_frac) up to fill_m2
            for _ in range(3):
                for hole in components(region & ~wmask, A):
                    nb = np.unique(A[hole].indices)
                    nb = nb[~np.isin(nb, hole)]
                    if not len(nb):
                        continue
                    frac = float(wmask[nb].mean())
                    if area[hole].sum() < g.get("fill_m2", 0.02) and frac >= g.get("fill_frac", 1.0) - 1e-9:
                        wmask[hole] = True
            # one-ring seal: faces touching the frame stay black
            outside = (~wmask).astype(np.float32)
            touch = (A @ outside) > 0
            seal = wmask & touch
            wmask &= ~touch
            key[seal] = seal_k
            key[wmask] = glass_k
            locked |= wmask | seal
            windows.append((g["name"] + ("" if sd is None else ("_L" if sd < 0 else "_R")), np.where(wmask)[0]))
            panes[windows[-1][0]] = bool(g.get("pane"))
    # pop-up skins
    pop = rc.get("popups")
    if pop:
        for gi, sd in ((1, -1.0), (2, 1.0)):
            box = list(pop["box"])
            if sd < 0:
                box[0], box[1] = -pop["box"][1], -pop["box"][0]
            m = box_mask(C, box) & np.isin(cls, [CLASSES.index(c) for c in pop["cls"]]) & ~locked
            cs = components(m, A)
            skin = max(cs, key=lambda c: area[c].sum())
            group[skin] = gi
            key[skin] = kid("paint")
            locked[skin] = True
            log("pop-up skin %s: %d faces, %.3f m2" % ("L" if sd < 0 else "R", len(skin), area[skin].sum()))
    # logo / text islands
    removed = 0
    for kname in ("paint", "black_satin", "red_part", "amber_lens", "yellow_lens"):
        if kname not in keys_tab:
            continue
        k = keys_tab.index(kname)
        for comp in components((key == k) & ~locked, A):
            if area[comp].sum() >= rc.get("logo_island_m2", 0.004):
                continue
            nb = np.unique(A[comp].indices)
            nb = nb[~np.isin(nb, comp)]
            if len(nb) == 0:
                continue
            nk = np.unique(key[nb])
            if len(nk) == 1 and keys_tab[nk[0]] in ("paint", "black_satin", "black_gloss", "under") and not locked[nb].any():
                key[comp] = nk[0]
                use_flat[comp] = True
                flat_rgb[comp] = srgb_to_linear(np.median(col[nb], axis=0))
                removed += 1
    log("logo / text islands erased: %d" % removed)

    # ---- smoothing and glass
    bverts = np.zeros(len(V), bool)
    bverts[bedges.ravel()] = True
    t0 = time.time()
    V = taubin(V, T, bverts, rc.get("smooth_iterations", 6))
    log("Taubin smoothing x%d in %.1f s" % (rc.get("smooth_iterations", 6), time.time() - t0))
    glass_report = {}
    for name, faces in windows:
        inner = np.ones(len(V), bool)
        nonglass = np.where(key != glass_k)[0]
        inner[np.unique(T[nonglass])] = False
        vids, proj, rms = flatten_window(V, T, faces)
        sel = inner[vids] | panes.get(name, False)   # "pane" windows: the whole pane, its rim included
        V[vids[sel]] = proj[sel]
        glass_report[name] = {"faces": int(len(faces)), "area_m2": round(float(area[faces].sum()), 4),
                              "rms_off_quadric_mm": round(rms * 1000, 2)}
        log("  window %-14s %6d faces %.3f m2, AI surface rms %.1f mm off its quadric -> projected"
            % (name, len(faces), area[faces].sum(), rms * 1000))

    if args.glass_debug:
        glass_debug(args.glass_debug, rc["id"], windows, V, T, key, glass_k, seal_k, col, log)
        raise SystemExit(0)

    # ---- ride height: spec tyres on the ground, the body keeps the AI tyre/arch relation (front)
    # Per axle: the hub keeps its AI position in the body unless the spec tyre (+ gap) does not
    # fit under the arch the AI tyre left; then the body rides higher over that axle. Each axle's
    # spec tyre stands on the ground; between / beyond the axles the offset is linear in y (rake).
    drops, need = {}, {}
    for ax in ("front", "rear"):
        r_s = fit[ax]["tyre_radius_m"]
        drops[ax] = float(np.mean([hubs[(ax, sd)]["z"] for sd in (-1, 1)])) - r_s
        # the wheel cut already made room for the spec tyre (+ gap) around the AI hub; verify it
        need[ax] = 0.0
        for sd in (-1, 1):
            h = hubs[(ax, sd)]
            nr = h["near"]
            nr = nr[nr[:, 2] > h["x_out"] - fit[ax]["tyre_width_m"]]
            if nr.size:
                need[ax] = max(need[ax], float(r_s + gap - np.hypot(nr[:, 0], nr[:, 1]).min()))
    yf = float(np.mean([hubs[("front", sd)]["y"] for sd in (-1, 1)]))
    yr = float(np.mean([hubs[("rear", sd)]["y"] for sd in (-1, 1)]))
    dz_f, dz_r = drops["front"], drops["rear"]       # hub of the AI wheel -> spec tyre radius above the ground

    def dz_at(y):
        return dz_f + (dz_r - dz_f) * (np.asarray(y) - yf) / (yr - yf)
    V[:, 2] -= dz_at(V[:, 1])
    for h in hubs.values():
        h["z"] -= float(dz_at(h["y"]))
    dz = {"front": round(dz_f, 4), "rear": round(dz_r, 4), "rake_deg": round(math.degrees(math.atan2(dz_f - dz_r, yf - yr)), 3)}
    log("ride height: body lowered front %.4f m, rear %.4f m (rake %.2f deg); AI hub - spec tyre radius front %.4f / rear %.4f, "
        "spec tyre vs. the cut arch (+%.0f mm gap; <= 0 = fits) front %.4f / rear %.4f"
        % (dz_f, dz_r, dz["rake_deg"], drops["front"], drops["rear"], gap * 1000, need["front"], need["rear"]))

    # ---- texture bake source: the cleaned full-resolution body with the AI texture
    paint_k = keys_tab.index("paint")
    is_glass = key == glass_k
    # glass + frame seals bake as flat black (no window reflections leak onto the frames)
    use_flat[is_glass | (key == seal_k)] = True
    flat_rgb[is_glass | (key == seal_k)] = nwcf.SWATCH["black_satin"][0]
    # zones / lamp tags are applied per TEXEL after the bake (texel_zones), not per face
    mask_rgb = np.c_[(key == paint_k).astype(np.float64), np.ones(nf), np.zeros(nf)]
    src_img = base_colour_image(src)
    hp = bake_source(V, T, TUV, src_img, use_flat, flat_rgb, mask_rgb)
    del src_img
    from scipy.spatial import cKDTree
    Cf = V[T].mean(1)
    tree = cKDTree(Cf)
    Af = 0.5 * np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1)
    lods = rc.get("lods", {"race": {"body_faces": 28000, "texture": 2048},
                           "hq": {"body_faces": 130000, "texture": 4096}})
    os.makedirs(args.out_dir, exist_ok=True)
    import tempfile
    tmp = tempfile.mkdtemp(prefix="nw_a86_")
    atlas_png = os.path.join(tmp, "a86_atlas.png")   # embedded in the GLB
    nwcf.write_atlas_images(atlas_png)
    mats = nwcf.make_runtime_materials(atlas_png, tuple(rc["paint_rgb"]))
    rep = None
    for lod_name in [n for n in ("race", "hq") if n in os.environ.get("A86_LODS", "race,hq").split(",")]:
        lod = lods[lod_name]
        t0 = time.time()
        Vd, Td, fglass, fgrp = lowpoly(V, T, is_glass, group, int(lod["body_faces"]), tree, Cf, Af,
                                       rc.get("border_sigma_m", 0.012))
        log("[%s] decimated %d -> %d triangles (glass / pop-up borders cut on the full-resolution classification) in %.1f s"
            % (lod_name, nf, len(Td), time.time() - t0))
        lp = plain_object("A86_Body", Vd, Td[~fglass], fgrp[~fglass])
        t0 = time.time()
        smart_unwrap(lp)
        size = int(lod["texture"])
        alb, raw, pos, nrm = bake_pair(hp, lp, size, tmp, lod_name)
        alb, tags, zlock, zrep = texel_zones(alb, pos * 8.0 - 4.0, nrm * 2.0 - 1.0, raw, rc, dz_at)
        mask = mask_texture(alb, raw, tags, zlock, size, rc)
        log("[%s] texel zones: %s" % (lod_name, ", ".join("%s %d" % kv for kv in zrep.items())))
        stem = os.path.join(tmp, "%s_%s" % (rc["id"], lod_name))
        from PIL import Image
        Image.fromarray(alb).save(stem + "_albedo.jpg", quality=int(rc.get("jpeg_quality", 92)), subsampling=0)
        Image.fromarray(mask).save(stem + "_mask.png", optimize=True)
        log("[%s] UV unwrap + %d px albedo / mask bake in %.1f s; paint texels %.1f %%"
            % (lod_name, size, time.time() - t0, 100.0 * float((mask[..., 0] > 127).mean())))
        body_mat = body_material("NW_Body", stem + "_albedo.jpg", stem + "_mask.png")
        set_body_material(lp, body_mat)
        glass_obj = keyed_object("glass", Vd, Td[fglass], ["glass"] * int(fglass.sum()), np.zeros(int(fglass.sum())))
        nwcf.finalize(glass_obj, mats)
        # pop-up lids (KITSUNE): split from the baked body, hinged
        hinges, lamp_open, extras = [], {}, []
        body = lp
        if pop:
            for gi, sname in ((1, "L"), (2, "R")):
                skin = split_group(body, gi, "Popup_%s_skin" % sname)
                sv = np.array([v.co[:] for v in skin.data.vertices])
                ymin = sv[:, 1].min()
                near_ = sv[sv[:, 1] < ymin + 0.02]
                hinge = (float(sv[:, 0].mean()), float(ymin), float(near_[:, 2].max()))
                skin.data.transform(Matrix.Translation(-Vector(hinge)))
                pivot = nwcf.empty("Popup_%s_hinge" % sname, hinge, {"open_deg": pop["open_deg"], "side": sname})
                housing, bucket, open_c = popup_parts(sv, hinge, pop)
                housing.name = "Popup_%s_housing" % sname
                nwcf.finalize(housing, mats)
                for o in (skin, housing):
                    o.parent = pivot
                    o.location = (0.0, 0.0, 0.0)
                extras.append(bucket)
                hinges.append((pivot, [skin, housing]))
                lamp_open[sname] = [round(float(c), 4) for c in open_c]
                log("[%s] pop-up %s: hinge (%.3f, %.3f, %.3f), open lamp centre %s" % (lod_name, sname, *hinge, lamp_open[sname]))
        # arch liners (front: inner wall clears the steering sweep), cabin, LED strips
        lock = math.radians(float(rc.get("steer_lock_deg", 40.0)))
        for (ax, side), h in hubs.items():
            f = fit[ax]
            sweep = f["tyre_width_m"] * 0.5 * (math.cos(lock) - 1.0) + f["tyre_radius_m"] * math.sin(lock) if ax == "front" else 0.0
            R_l = max(h["R"] + 0.025, f["tyre_radius_m"] + gap + 0.012)
            x_lo = min(h["x_in"], h["x_out"] - f["tyre_width_m"])
            extras.append(arch_liner((h["y"], h["z"]), R_l, x_lo - 0.04 - sweep, h["x_out"] - 0.012, side, skin=np.asarray(Vd)))
        extras.append(interior(rc["interior"]))
        if rc.get("led_strips"):
            extras.append(led_strips(body, rc["led_strips"]))
        ex_obj = nwcf.join(extras, "extras")
        nwcf.finalize(ex_obj, mats)
        body = nwcf.join([body, glass_obj, ex_obj], "A86_Body")
        # ---- empties
        empties = []
        hub_out = {}
        for ax, yname in (("front", "F"), ("rear", "R")):
            f = fit[ax]
            y = float(np.mean([hubs[(ax, sd)]["y"] for sd in (-1, 1)]))
            x_out = float(np.mean([hubs[(ax, sd)]["x_out"] for sd in (-1, 1)]))
            x = x_out - f["tyre_width_m"] * 0.5
            z = f["tyre_radius_m"]
            hub_out[ax] = {"x": round(x, 4), "y": round(y, 4), "z": round(z, 4), "fitment": rc["fitment"][ax],
                           "ai_tread_outer_x": round(x_out, 4), "ai_tyre_radius": round(float(np.mean([hubs[(ax, sd)]["R"] for sd in (-1, 1)])), 4)}
            for sd, sn in ((-1, "L"), (1, "R")):
                empties.append(nwcf.empty("wheel_%s%s" % (yname, sn), (x * sd, y, z), {"axle": ax, "side": sd}))
        ex = rc["exhaust"]
        empties.append(nwcf.empty("Exhaust_%s" % ("L" if ex["side"] == "left" else "R"),
                                  tuple(np.array(ex["tip"]) - [0, 0, float(dz_at(ex["tip"][1]))])))
        out_glb = os.path.join(args.out_dir, rc["id"] + ("" if lod_name == "race" else "_" + lod_name) + ".glb")
        objs = [body] + empties + [p for p, _ in hinges] + [o for _, os_ in hinges for o in os_]
        nwcf.export_glb(out_glb, objs)
        log("[%s] EXPORTED %s (%d bytes)" % (lod_name, out_glb, os.path.getsize(out_glb)))
        r = report(rc, body, hinges, hubs, hub_out, fit, s, dz, {}, zone_report, glass_report, lamp_open, digest, n_src, out_glb)
        if rep is None:
            rep = r
            rep["lods"] = {}
        rep["lods"][lod_name] = {"glb": r["glb"], "triangles": r["triangles"], "texture_px": size,
                                 "triangles_body_per_material": r["triangles_body_per_material"]}
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
    rep["build_seconds"] = round(time.time() - t_start, 1)
    rep["flat_colour_faces"] = int(use_flat.sum())
    os.makedirs(args.report_dir, exist_ok=True)
    nwcf.write_json(os.path.join(args.report_dir, rc["id"] + "_build.json"), rep)
    with open(os.path.join(args.report_dir, rc["id"] + "_build.log"), "w") as fh:
        fh.write("\n".join(LOG) + "\n")
    log("DONE %s in %.0f s" % (rc["id"], time.time() - t_start))


# ------------------------------------------------------------------ texture bake

def bake_source(V, T, TUV, img, use_flat, flat_rgb, mask_rgb):
    """The full-resolution cleaned body as the bake source: the AI texture on its own UVs,
    flat colours where the recipe cleaned the surface, and the mask channels as attributes."""
    me = bpy.data.meshes.new("bake_src")
    me.vertices.add(len(V))
    me.vertices.foreach_set("co", V.astype(np.float32).ravel())
    me.loops.add(len(T) * 3)
    me.loops.foreach_set("vertex_index", T.astype(np.int32).ravel())
    me.polygons.add(len(T))
    me.polygons.foreach_set("loop_start", (np.arange(len(T)) * 3).astype(np.int32))
    me.update(calc_edges=True)
    uv = me.uv_layers.new(name="src")
    uv.data.foreach_set("uv", TUV.astype(np.float32).ravel())
    a = me.attributes.new("use_flat", "FLOAT", "FACE")
    a.data.foreach_set("value", use_flat.astype(np.float32))
    for name, arr in (("flat_rgb", flat_rgb), ("mask_rgb", mask_rgb)):
        c = me.attributes.new(name, "FLOAT_COLOR", "FACE")
        c.data.foreach_set("color", np.c_[arr, np.ones(len(arr))].astype(np.float32).ravel())
    H, W = img.shape[:2]
    bimg = bpy.data.images.new("ai_source", W, H, alpha=False)
    px = np.ones((H, W, 4), np.float32)
    px[..., :3] = img[::-1] / 255.0
    bimg.pixels.foreach_set(px.ravel())
    mat = bpy.data.materials.new("bake_src")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bimg
    tex.interpolation = "Linear"
    uvn = nt.nodes.new("ShaderNodeUVMap")
    uvn.uv_map = "src"
    nt.links.new(uvn.outputs["UV"], tex.inputs["Vector"])
    fl = nt.nodes.new("ShaderNodeAttribute")
    fl.attribute_name = "flat_rgb"
    uf = nt.nodes.new("ShaderNodeAttribute")
    uf.attribute_name = "use_flat"
    mk = nt.nodes.new("ShaderNodeAttribute")
    mk.attribute_name = "mask_rgb"
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    penc = nt.nodes.new("ShaderNodeVectorMath")       # (P + 4) / 8
    penc.operation = "MULTIPLY_ADD"
    penc.inputs[1].default_value = (0.125, 0.125, 0.125)
    penc.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(geo.outputs["Position"], penc.inputs[0])
    nenc = nt.nodes.new("ShaderNodeVectorMath")       # N / 2 + 0.5
    nenc.operation = "MULTIPLY_ADD"
    nenc.inputs[1].default_value = (0.5, 0.5, 0.5)
    nenc.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(geo.outputs["True Normal"], nenc.inputs[0])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    nt.links.new(uf.outputs["Fac"], mix.inputs[0])
    nt.links.new(tex.outputs["Color"], mix.inputs[6])
    nt.links.new(fl.outputs["Color"], mix.inputs[7])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    mat["albedo_socket"] = 0
    me.materials.append(mat)
    obj = bpy.data.objects.new("bake_src", me)
    bpy.context.scene.collection.objects.link(obj)
    obj["_links"] = 1
    _bake_links[obj.name] = (nt, mix, mk, emit, penc, nenc)
    return obj


_bake_links = {}


def lowpoly(V, T, is_glass, group, target, tree, Cf, Af, sigma):
    """Shape-preserving collapse decimation of the cleaned body; the glass and pop-up lid
    borders are re-cut along the 0.5 iso-line of the full-resolution classification."""
    cid = is_glass.astype(np.int64) * 4 + group
    obj = mesh_object("lp_src", V, T, cid)
    decimate(obj, target)
    Vd, Td, _ = read_object(obj)
    bpy.data.objects.remove(obj, do_unlink=True)
    fields = [is_glass] + [group == g for g in (1, 2) if (group == g).any()]
    for fld in fields:
        dist, nn = tree.query(Vd, k=48)
        w = Af[nn] * np.exp(-(dist / sigma) ** 2) + 1e-12
        Vd, Td = iso_cut(Vd, Td, (fld[nn] * w).sum(1) / w.sum(1))
    Cd = Vd[Td].mean(1)
    _, nn = tree.query(Cd, k=9)
    fglass = is_glass[nn].mean(1) >= 0.5
    g = group[nn]
    fgrp = np.where((g == 1).sum(1) > 4, 1, np.where((g == 2).sum(1) > 4, 2, 0))
    fgrp[fglass] = 0
    return np.asarray(Vd, np.float64), Td, fglass, fgrp


def plain_object(name, V, T, grp):
    used = np.unique(T)
    remap = -np.ones(len(V), np.int64)
    remap[used] = np.arange(len(used))
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(used))
    me.vertices.foreach_set("co", V[used].astype(np.float32).ravel())
    Tl = remap[T]
    me.loops.add(len(Tl) * 3)
    me.loops.foreach_set("vertex_index", Tl.astype(np.int32).ravel())
    me.polygons.add(len(Tl))
    me.polygons.foreach_set("loop_start", (np.arange(len(Tl)) * 3).astype(np.int32))
    me.update(calc_edges=True)
    a = me.attributes.new("grp", "INT", "FACE")
    a.data.foreach_set("value", grp.astype(np.int32))
    me.uv_layers.new(name="UVMap")
    me.uv_layers.new(name=nwcf.VARIANT_LAYER)
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    sharp_by_angle(obj)
    return obj


def sharp_by_angle(obj, deg=38.0):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0.0) < math.radians(deg)
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(obj.data)
    bm.free()


def smart_unwrap(obj):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    obj.data.uv_layers.active = obj.data.uv_layers["UVMap"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60.0), island_margin=0.0015, area_weight=0.0,
                             correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(rotate=True, margin=0.0015)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_pair(hp, lp, size, tmp, tag):
    """EMIT bake (selected to active) of the AI albedo and of the raw mask attributes."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 4
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.02
    sc.render.bake.max_ray_distance = 0.05
    sc.render.bake.margin = max(4, size // 256)
    sc.render.bake.margin_type = "EXTEND"
    tmpmat = bpy.data.materials.new("bake_target_" + tag)
    tmpmat.use_nodes = True
    node = tmpmat.node_tree.nodes.new("ShaderNodeTexImage")
    lp.data.materials.clear()
    lp.data.materials.append(tmpmat)
    nt, mix, mk, emit, penc, nenc = _bake_links[hp.name]
    out = []
    for kind, src_socket, cs in (("albedo", mix.outputs[2], "sRGB"), ("mask", mk.outputs["Color"], "Non-Color"),
                                 ("pos", penc.outputs[0], "Non-Color"), ("nrm", nenc.outputs[0], "Non-Color")):
        img = bpy.data.images.new("%s_%s" % (tag, kind), size, size, alpha=False, float_buffer=kind in ("pos", "nrm"))
        img.colorspace_settings.name = cs
        node.image = img
        tmpmat.node_tree.nodes.active = node
        for l in list(emit.inputs["Color"].links):
            nt.links.remove(l)
        nt.links.new(src_socket, emit.inputs["Color"])
        for o in sc.objects:
            o.select_set(o in (hp, lp))
        bpy.context.view_layer.objects.active = lp
        bpy.ops.object.bake(type="EMIT")
        px = np.empty(size * size * 4, np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(size, size, 4)[::-1, :, :3]
        out.append(px.copy() if kind in ("pos", "nrm") else (np.clip(px, 0, 1) * 255 + 0.5).astype(np.uint8))
        bpy.data.images.remove(img)
    return out


def texel_zones(alb, P, Nrm, raw, rc, dz_at):
    """The recipe zones applied per TEXEL of the baked texture (its 3D position / normal from
    the position and normal bakes, its own colour): flat colours (plate, badge, recoloured
    lamp panels) and lamp tags get straight box edges and the texture's own colour edges."""
    H, W = alb.shape[:2]
    covered = raw[..., 1] > 127
    idx = np.where(covered.ravel())[0]
    Pc = P.reshape(-1, 3)[idx].astype(np.float64)
    Pc[:, 2] += dz_at(Pc[:, 1])                       # back to the recipe frame (before the ride height)
    Nc = Nrm.reshape(-1, 3)[idx].astype(np.float64)
    Nc /= np.maximum(np.linalg.norm(Nc, axis=1, keepdims=True), 1e-6)
    colf = alb.reshape(-1, 3)[idx] / 255.0
    cls = colour_class(colf)
    out = alb.reshape(-1, 3).copy()
    tags = np.zeros(H * W, np.int32)
    zl = np.zeros(H * W, bool)
    locked = np.zeros(len(idx), bool)
    rep = {}
    for z in rc.get("zones", []):
        m = box_mask(Pc, z["box"], z.get("mirror", False)) & normal_mask(Nc, Pc, z.get("normal"), z.get("mirror", False)) & ~locked
        if "cls" in z:
            m &= np.isin(cls, [CLASSES.index(c) for c in z["cls"]])
        locked |= m
        rep[z["name"]] = int(m.sum())
        if z.get("flat", z["key"] in FLAT_KEYS):
            out[idx[m]] = (np.asarray(nwcf.SWATCH[z["key"]][0]) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)
            zl[idx[m]] = True
        if int(z.get("lamp", 0)):
            tags[idx[m]] = int(z["lamp"])
            zl[idx[m]] = True
    # small speckles inside a flat zone (text strokes) take the zone colour: closing per colour
    from scipy import ndimage
    flat = zl.reshape(H, W) & (tags.reshape(H, W) == 0)
    closed = ndimage.binary_closing(flat, iterations=2) & ~flat & covered
    if closed.any():
        o3 = out.reshape(H, W, 3)
        for ch in range(3):
            o3[..., ch] = np.where(closed, ndimage.grey_dilation(np.where(flat, o3[..., ch], 0), size=5), o3[..., ch])
    return out.reshape(H, W, 3), tags.reshape(H, W), zl.reshape(H, W), rep


def mask_texture(alb, raw, tags_px, zlock, size, rc):
    """RGBA mask for nitro_car_body.gdshader: R paint (the recipe's paint faces, refined to the
    AI texture's own colour edge), G paint detail (luma over its local mean: panel gaps, vents,
    no large baked lighting), B lamp tag * TAG_STEP, A = baked texel (1) / empty (0)."""
    from scipy import ndimage
    f = alb.astype(np.float32) / 255.0
    L = f @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    mx, mn = f.max(2), f.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-3)
    region = raw[..., 0] > 127
    covered = raw[..., 1] > 127
    tag = tags_px
    core = region & (tag == 0) & ~zlock
    ref = float(np.median(L[core])) if core.any() else 0.8
    t = ref * float(rc.get("paint_luma_split", 0.55))
    m = np.clip((L - (t - 0.05)) / 0.10, 0.0, 1.0) * np.clip((0.40 - sat) / 0.15, 0.0, 1.0)
    grow = max(2, size // 1365)
    near = ndimage.binary_dilation(region, iterations=grow) & (tag == 0) & ~zlock
    m = m * near
    # clean the per-texel threshold (reflections in the AI texture): drop paint specks and fill
    # holes below ~4 cm^2-scale islands, then a soft anti-aliased edge (no texel staircase)
    b = m > 0.5
    lab, n = ndimage.label(b)
    if n:
        sz = ndimage.sum(np.ones_like(m), lab, np.arange(1, n + 1))
        b &= np.isin(lab, 1 + np.where(sz >= size * size * 2.5e-5)[0])
    lab, n = ndimage.label(~b & covered)
    if n:
        sz = ndimage.sum(np.ones_like(m), lab, np.arange(1, n + 1))
        holes = np.isin(lab, 1 + np.where(sz < size * size * 1.2e-5)[0])
        b |= holes & near
    b = ndimage.binary_opening(b, iterations=1) | (b & core)
    m = np.clip(ndimage.gaussian_filter(b.astype(np.float32), max(0.8, size / 2560.0)) * 1.15 - 0.075, 0.0, 1.0) * near
    sig = size / 256.0
    w = ndimage.gaussian_filter(m, sig) + 1e-4
    Lb = ndimage.gaussian_filter(L * m, sig) / w
    detail = np.where(m > 0.01, L / np.maximum(Lb, 0.02), 1.0)
    out = np.zeros((size, size, 4), np.uint8)
    out[..., 0] = np.clip(m * 255 + 0.5, 0, 255).astype(np.uint8)
    out[..., 1] = np.clip(detail * 0.5 * 255 + 0.5, 0, 255).astype(np.uint8)
    out[..., 2] = np.clip(tag * TAG_STEP, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(covered, 255, 0).astype(np.uint8)
    return out


def body_material(name, albedo_path, mask_path):
    """glTF: base colour = the baked albedo, emissive texture = the mask (read by glb_car.gd)."""
    mat = bpy.data.materials.new(name)
    nt, bsdf = nwcf._tree(mat)
    a = nt.nodes.new("ShaderNodeTexImage")
    a.image = bpy.data.images.load(albedo_path)
    m = nt.nodes.new("ShaderNodeTexImage")
    m.image = bpy.data.images.load(mask_path)
    m.image.colorspace_settings.name = "Non-Color"
    nt.links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(m.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.45
    return mat


def set_body_material(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    vm = obj.data.uv_layers[nwcf.VARIANT_LAYER]
    vm.data.foreach_set("uv", np.zeros(len(vm.data) * 2, np.float32))


def split_group(obj, gi, name):
    """Faces of pop-up group `gi` -> a new object (UVs / material kept), removed from `obj`."""
    me = obj.data
    grp = np.empty(len(me.polygons), np.int32)
    me.attributes["grp"].data.foreach_get("value", grp)
    new = obj.copy()
    new.data = me.copy()
    new.name = new.data.name = name
    bpy.context.scene.collection.objects.link(new)
    for o, keep in ((new, grp == gi), (obj, grp != gi)):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep[f.index]], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
    return new


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def report(rc, body, hinges, hubs, hub_out, fit, s, dz, stats, zone_report, glass_report, lamp_open, digest, n_src, out_glb):
    me = body.data
    co = np.array([v.co[:] for v in me.vertices])
    lo, hi = co.min(0), co.max(0)
    tris = {"A86_Body": tri_count(body)}
    for pivot, objs in hinges:
        for o in objs:
            tris[o.name] = tri_count(o)
    per_mat = nwcf.mesh_report(body)["triangles_per_material"]
    for _, objs in hinges:
        for o in objs:
            for k, v in nwcf.mesh_report(o)["triangles_per_material"].items():
                per_mat[k] = per_mat.get(k, 0) + v
    wheel_lod0 = {}
    wheels = json.load(open(WHEELS_V2))
    for ax in ("front", "rear"):
        wheel_lod0[ax] = rc["fitment"][ax]
    # body envelope without the mirrors and the wing (collision footprint)
    mid = (co[:, 2] > 0.25) & (co[:, 2] < 0.85)
    body_w = float(np.abs(co[mid][:, 0]).max() * 2)
    dims = {
        "length_m": round(float(hi[1] - lo[1]), 3), "width_overall_m": round(float(hi[0] - lo[0]), 3),
        "width_body_m": round(body_w, 3), "height_m": round(float(hi[2]), 3),
        "front_overhang_m": round(float(hi[1] - hub_out["front"]["y"]), 3),
        "rear_overhang_m": round(float(hub_out["rear"]["y"] - lo[1]), 3),
        "wheelbase_m": round(hub_out["front"]["y"] - hub_out["rear"]["y"], 4),
        "track_front_m": round(2 * hub_out["front"]["x"], 3), "track_rear_m": round(2 * hub_out["rear"]["x"], 3),
        "hub_height_front_m": hub_out["front"]["z"], "hub_height_rear_m": hub_out["rear"]["z"],
        "roof_height_m": round(float(co[np.abs(co[:, 1]) < 0.4][:, 2].max()), 3),
        "lowest_body_point_m": round(float(co[(np.abs(co[:, 0]) < 0.6)][:, 2].min()), 3),
    }
    return {
        "id": rc["id"], "name": rc["name"], "source": rc["source"]["file"], "source_sha256": digest,
        "source_triangles": n_src, "orientation": "Blender +Y nose / +Z up / +X right (glTF -> Godot -Z nose)",
        "uniform_scale": round(s, 6), "body_lowered_m": dz, "dimensions": dims,
        "hubs": hub_out, "ai_hubs": {"%s_%+d" % k: {kk: round(float(vv), 4) for kk, vv in v.items() if np.isscalar(vv)} for k, v in hubs.items()},
        "triangles": tris, "triangles_body_per_material": per_mat, "faces_per_logical_key": stats,
        "zones": zone_report, "glass": glass_report, "popup_open_lamp_centres": lamp_open,
        "wheels": wheel_lod0, "glb": os.path.relpath(out_glb, REPO),
    }
