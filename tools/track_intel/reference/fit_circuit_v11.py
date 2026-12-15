#!/usr/bin/env python3
"""NITRO REFERENCE DRIFT PACK 1.1 (#164, Owner QA correction) - V1 reference track -> V1.1 circuit track.

The 1.0 tracks traced the raster road edges: per-knot widths (12-23 m), road_style "road" (no kerbs,
centre dashes), start approach / finish runout below the 18 m / 30 m production baseline, and on the
two shared-asphalt layouts (Warsaw, Mondello) two slightly different strands for one physical road.
This tool keeps the 1.0 files untouched and writes NEW V1.1 files beside them (new track ids, so no
recorded run is ever re-interpreted on other geometry):

 1. centreline: the 1.0 in-game centreline (Track DNA Catmull-Rom, 12 samples per knot span) is
    resampled every 0.5 m and fitted by penalised least squares (Whittaker smoother, third differences
    = continuous curvature). Spans whose curvature stays under 1/500 m over >= 30 m are refitted with a
    strong second-difference penalty, i.e. straights are straight. The fit never moves the road more
    than MAX_DEV_M (reported per track).
 2. shared asphalt (only where the 1.0 layout declares it): where two passes of the route run on the
    same road (< 3.5 m apart, parallel), both passes are moved onto ONE common path (their mean) with
    20 m smooth blends, and in the V1.1 track file the second pass re-uses the FIRST pass's knots
    (reversed when driven the other way). The Track DNA sampler is reversible, so both passes give the
    same samples there: one physical road, not two overlapping ones. A route end that lies on another
    pass is continued along that pass (no end barrier inside the driving area).
 3. constant cross-section: widths_m = 24 m everywhere (production circuit standard), road_style
    "circuit" (production kerbs 1.25 m + 0.42 m to the barrier, white edge lines, no centre dashes).
 4. start approach >= APPROACH_M before the official start, runout >= RUNOUT_M after the official
    finish (straight tangent extensions, or along the shared pass), production baseline 18 m / 30 m.
 5. knots every 8.0-9.0 m (DNA rule >= 8 m), so the production compiler rebuilds the fitted curve.
 6. layout: zones, marks and the reference line are mapped IN ORDER from the 1.0 route (station) to the
    V1.1 route; lateral positions keep their fraction of the half width (the official map gives sides
    and relative positions, not a road width), OZ / IZ keep the digitiser's edge-inset policy. The raw
    1.0 line is kept unchanged as raw_map_points_m; the line drawn and bound in game is a separate
    smooth fit (guide) and, inside it, the feasible vehicle-centre trajectory (static swept-body
    envelope at DRIFT_DEG); every span where the guide is closer to the wall than the body allows is
    reported as an unresolved constraint, the zones are NOT moved.

Usage: fit_circuit_v11.py <repo root> [--report <dir>]   (deterministic; numpy + Pillow only)
"""
import hashlib
import json
import math
import os
import sys

import numpy as np

H = 0.5                    # m, dense resampling step
SUB = 12                   # Track DNA SUBDIVISIONS
WIDTH_M = 24.0             # production circuit standard
HW = WIDTH_M / 2.0
MAX_DEV_M = 1.5
LAMBDA0 = 3.0e7
STRAIGHT_K = 1.0 / 500.0
STRAIGHT_MIN_M = 30.0
SHARE_D_M = 12.0          # passes closer than this AND parallel (|cos| > 0.85) drive ONE road (different lines on it)
SHARE_ATTACH_M = 16.0
BLEND_M = 20.0
APPROACH_M = 25.0
RUNOUT_M = 40.0
KNOT_TARGET_M = 8.5
KNOT_MIN_M = 8.0
MIN_RADIUS_M = max(16.0, HW + 2.0)
CAR_HALF_L = 2.30          # production BODY_HALF_LENGTH (Lada default footprint)
CAR_HALF_W = 1.05
DRIFT_DEG = 45.0
WALL_FACE_M = 0.10 - 0.05  # barrier face 0.10 m outside the edge, body skin 0.05 m
ENVELOPE_MARGIN_M = 0.30

# 1.3 (#164 Owner QA 2026-12-15): --rev 1.3 writes NEW files game/tracks/reference/v13/<name>_v13 (the
# accepted 1.1 files stay byte-identical; recorded runs keep their geometry). Two owner-approved changes:
#  a) WALL_FACES: where the digitised official wall face lies inside the 1.1 road (Warsaw IZ3: the 1.0
#     digitising ran the road along the wall, half of it behind the wall), the 1.0 path is moved
#     sideways before the fit so the road's edge (barrier face +0.10 m) is on the official wall;
#  b) --guide true: the official line keeps its TRUE map position (ordered projection of the raw map
#     points onto the new road), the road width is only the upper limit (|d| <= feasible limit);
#     --guide fraction is the 1.1 mapping (lateral fraction of the 1.0 half width x 12 m).
REV = "1.1"
GUIDE = "fraction"
WALL_FACES = {"ref05_warsaw": "tools/track_intel/reference/maps/REF05_wall_iz3.json"}
WALL_TAPER_M = 30.0
ANCHOR_RAMP_M = 15.0
LINE_BLEND_M = 45.0

TRACKS = ["ref01_ferropolis", "ref02_jarama", "ref03_vallelunga", "ref04_mondello",
          "ref05_warsaw", "ref06_ahvenisto", "ref07_bikernieki"]


# ----------------------------------------------------------------------------------------- geometry
def cr_open(knots, widths=None, sub=SUB):
    """Exact port of track_dna.gd sample_curve_open (uniform Catmull-Rom, clamped ends)."""
    p = np.asarray(knots, float)
    n = len(p)
    out, hw = [], []
    for i in range(n - 1):
        p0 = p[i - 1] if i > 0 else p[0]
        p1, p2 = p[i], p[i + 1]
        p3 = p[i + 2] if i + 2 < n else p[n - 1]
        for j in range(sub):
            t = j / sub
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
            if widths is not None:
                hw.append(0.5 * (widths[i] + (widths[i + 1] - widths[i]) * t))
    out.append(p[n - 1])
    if widths is not None:
        hw.append(0.5 * widths[n - 1])
    return np.array(out), (np.array(hw) if widths is not None else None)


def arclen(p):
    return np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]


def resample(p, step, extra=None):
    s = arclen(p)
    n = max(2, int(round(s[-1] / step)) + 1)
    t = np.linspace(0.0, s[-1], n)
    q = np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])]
    if extra is not None:
        return q, t, np.interp(t, s, extra)
    return q, t


def tangents(p):
    a = np.r_[p[:1], p[:-1]]
    b = np.r_[p[1:], p[-1:]]
    t = b - a
    return t / np.maximum(np.linalg.norm(t, axis=1), 1e-12)[:, None]


def normals(p):
    t = tangents(p)
    return np.c_[-t[:, 1], t[:, 0]]          # + = right of travel (production n = (-t.y, t.x))


def curvature(p, h):
    d1 = np.gradient(p, h, axis=0)
    d2 = np.gradient(d1, h, axis=0)
    return (d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) / np.maximum(np.linalg.norm(d1, axis=1), 1e-9) ** 3


def dna_radius(c, i):
    a, b, cc = c[i - 2], c[i], c[i + 2]
    cross = abs((b[0] - a[0]) * (cc[1] - a[1]) - (b[1] - a[1]) * (cc[0] - a[0]))
    if cross <= 1e-5:
        return math.inf
    return np.linalg.norm(b - a) * np.linalg.norm(cc - b) * np.linalg.norm(cc - a) / (2 * cross)


def project(poly, s, q, s_lo=-1e18, s_hi=1e18):
    """Nearest point of polyline poly (arc s) to q within [s_lo, s_hi]: (station, lateral, point)."""
    best = (math.inf, 0.0, 0.0, q)
    for i in range(len(poly) - 1):
        if s[i + 1] < s_lo or s[i] > s_hi:
            continue
        a, d = poly[i], poly[i + 1] - poly[i]
        L2 = max(float(d @ d), 1e-12)
        t = min(1.0, max(0.0, float((q - a) @ d) / L2))
        pt = a + d * t
        dsq = float((q - pt) @ (q - pt))
        if dsq < best[0]:
            tn = d / math.sqrt(L2)
            lat = float((q - pt) @ np.array([-tn[1], tn[0]]))
            best = (dsq, s[i] + (s[i + 1] - s[i]) * t, lat, pt)
    return best[1], best[2], best[3]


def project_all(poly, s, qs, window=None):
    """Vectorised nearest projection of many points (optionally only stations within window[k])."""
    a = poly[:-1]
    d = poly[1:] - a
    L2 = np.maximum((d * d).sum(1), 1e-12)
    out_s, out_lat, out_p = [], [], []
    for k, q in enumerate(qs):
        t = np.clip(((q - a) * d).sum(1) / L2, 0, 1)
        pt = a + d * t[:, None]
        dsq = ((q - pt) ** 2).sum(1)
        if window is not None:
            lo, hi = window[k]
            bad = (s[1:] < lo) | (s[:-1] > hi)
            dsq = np.where(bad, np.inf, dsq)
        i = int(np.argmin(dsq))
        tn = d[i] / math.sqrt(L2[i])
        out_s.append(s[i] + (s[i + 1] - s[i]) * t[i])
        out_lat.append(float((q - pt[i]) @ np.array([-tn[1], tn[0]])))
        out_p.append(pt[i])
    return np.array(out_s), np.array(out_lat), np.array(out_p)


def diff_matrix(n, k):
    m = np.eye(n)
    for _ in range(k):
        m = np.diff(m, axis=0)
    return m


def whittaker(y, lam, w=None, mu=None, order=3):
    n = len(y)
    w = np.ones(n) if w is None else w
    dk = diff_matrix(n, order)
    a = np.diag(w) + lam * dk.T @ dk
    if mu is not None:
        d2 = diff_matrix(n, 2)
        a += d2.T @ (mu[1:-1, None] * d2)
    return np.linalg.solve(a, (w[:, None] * y) if y.ndim == 2 else w * y)


def smoothstep5(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * x * (x * (6 * x - 15) + 10)


def runs(mask):
    out, i, n = [], 0, len(mask)
    while i < n:
        if mask[i]:
            j = i
            while j + 1 < n and mask[j + 1]:
                j += 1
            out.append((i, j))
            i = j + 1
        else:
            i += 1
    return out


# ------------------------------------------------------------------------------------ shared asphalt
def find_shared(p, s, exact=False):
    """Pairs of route stretches on the same road: list of dicts {a0,a1, b0,b1 (indices), dir}."""
    n = len(p)
    t = tangents(p)
    best_j = np.full(n, -1)
    best_d = np.full(n, np.inf)
    for i in range(n):
        far = np.abs(s - s[i]) > 60.0
        far &= s > s[i]
        if not far.any():
            continue
        d = np.linalg.norm(p - p[i], axis=1)
        d[~far] = np.inf
        j = int(np.argmin(d))
        best_j[i], best_d[i] = j, d[j]
    pairs = []
    par = np.array([abs(float(t[i] @ t[best_j[i]])) > (0.9 if exact else 0.85) if best_j[i] >= 0 else False for i in range(n)])
    if exact:
        # exact coincidence: distance to the other pass's polyline (not its samples) below 1 cm
        cand = np.where(best_d < 0.6)[0]
        for i in cand:
            j = best_j[i]
            lo, hi = s[max(0, j - 4)], s[min(n - 1, j + 4)]
            _, lat, pt = project_all(p, s, [p[i]], [(lo, hi)])
            best_d[i] = float(np.linalg.norm(pt[0] - p[i]))
    for a0, a1 in runs((best_d < (0.01 if exact else SHARE_D_M)) & par):
        if s[a1] - s[a0] < 15.0:
            continue
        js = best_j[a0:a1 + 1]
        direction = 1 if js[-1] > js[0] else -1
        pairs.append({"a0": a0, "a1": a1, "b0": int(min(js[0], js[-1])), "b1": int(max(js[0], js[-1])), "dir": direction})
    return pairs, best_j, best_d


COUPLE_G = 1.0e9
COUPLE_TAPER_M = 35.0


def couplings_for(p, s, pairs):
    """Coupling terms x_i - ((1 - t) x_j + t x_j+1) = 0 between the earlier pass (sample i) and its
    matched point on the later pass, weight COUPLE_G tapered (quintic) over COUPLE_TAPER_M at the core
    ends that are not a route end. Returns (terms, hold) - hold: data weights that keep the later pass
    in place beside the route's start stub (the stub joins the pass, the pass is not bent)."""
    n = len(p)
    terms = []
    hold = np.ones(n)
    nt = COUPLE_TAPER_M / H
    for pr in pairs:
        a0, a1, b0, b1 = pr["a0"], pr["a1"], pr["b0"], pr["b1"]
        ia = np.arange(a0, a1 + 1)
        sts, _, _ = project_all(p, s, p[ia], [(s[b0] - 10.0, s[b1] + 10.0)] * len(ia))
        for i, st in zip(ia, sts):
            j = int(np.clip(np.searchsorted(s, st) - 1, 0, n - 2))
            t = float((st - s[j]) / max(s[j + 1] - s[j], 1e-9))
            g = COUPLE_G
            if a0 > 0:
                g *= smoothstep5((i - a0) / nt)
            if a1 < n - 1:
                g *= smoothstep5((a1 - i) / nt)
            terms.append((i, j, t, g))
        if "stub_lo" in pr:
            k, _ = pr["stub_lo"]
            # the later-pass samples beside the stub keep their place
            st_k, _, _ = project_all(p, s, p[a0:k + 1], [(s[b0] - 10.0, s[b1] + 10.0)] * (k + 1 - a0))
            for st in st_k:
                j = int(np.clip(np.searchsorted(s, st), 0, n - 1))
                hold[max(0, j - 2):j + 3] = 1.0e8
    return terms, hold


def joint_fit(p, lam, mu, terms, hold):
    """One penalised least-squares fit of the whole route (x and y together): data + lam x third
    differences (continuous curvature) + mu x second differences on straights + a LATERAL coupling of
    passes that share a road (the later pass lies on the earlier one; along the road each pass keeps
    its own sample spacing)."""
    n = len(p)
    d3 = diff_matrix(n, 3)
    blk = np.diag(hold) + lam * d3.T @ d3
    if mu is not None:
        d2 = diff_matrix(n, 2)
        blk += d2.T @ (mu[1:-1, None] * d2)
    a = np.zeros((2 * n, 2 * n))
    a[:n, :n] = blk
    a[n:, n:] = blk
    nr = normals(p)
    for i, j, t, g in terms:
        nx, ny = nr[j]          # normal of the pass it lies on: the coupling is the distance to that line
        idx = [i, j, j + 1, n + i, n + j, n + j + 1]
        v = [nx, -(1.0 - t) * nx, -t * nx, ny, -(1.0 - t) * ny, -t * ny]
        for r_, vr in zip(idx, v):
            for c_, vc in zip(idx, v):
                a[r_, c_] += g * vr * vc
    rhs = np.r_[hold * p[:, 0], hold * p[:, 1]]
    z = np.linalg.solve(a, rhs)
    return np.c_[z[:n], z[n:]]


def attach_stubs(p, s, pairs):
    """Route ends within 25 m of a shared core: extend the pair to the route end (stub joins the pass)."""
    n = len(p)
    for pr in pairs:
        if 0 < pr["a0"] and s[pr["a0"]] <= 25.0:
            # the route's START stub lies beside the later pass B: A joins B (w = 1)
            k = pr["a0"]
            lo, hi = s[pr["b0"]] - 40.0, s[pr["b1"]] + 40.0
            st, _, _ = project_all(p, s, [p[0]], [(lo, hi)])
            jb = int(np.clip(np.searchsorted(s, float(st[0])), 0, n - 1))
            pr["a0"] = 0
            if pr["dir"] > 0:
                pr["b0"] = min(pr["b0"], jb + 1)
            else:
                pr["b1"] = max(pr["b1"], jb - 1)
            pr["stub_lo"] = (k, 1.0)
        if pr["b1"] < n - 1 and s[-1] - s[pr["b1"]] <= 25.0 and pr["dir"] > 0:
            # END stub of the later pass beside A, same direction: B joins A (w = 0)
            ext = n - 1 - pr["b1"]
            core_hi = pr["a1"] - pr["a0"]
            pr["b1"] = n - 1
            pr["a1"] = min(pr["b0"] - 1, pr["a1"] + ext + 10)
            pr["stub_hi"] = (core_hi, 0.0)
        if pr["b1"] < n - 1 and s[-1] - s[pr["b1"]] <= 25.0 and pr["dir"] < 0:
            # END stub of the later pass beside A, opposite direction: B joins A below a0 (w = 0)
            ext = n - 1 - pr["b1"]
            core_lo = ext + 10
            pr["b1"] = n - 1
            pr["a0"] = max(0, pr["a0"] - ext - 10)
            pr["stub_lo"] = (min(core_lo, pr["a1"] - pr["a0"]), 0.0)
    return pairs


# ---------------------------------------------------------------------------------------------- fit
def fit_centreline(p):
    """Whittaker fit with straight reinforcement; largest lambda whose max deviation <= MAX_DEV_M."""
    lam = LAMBDA0
    while True:
        q = whittaker(p, lam)
        k = curvature(q, H)
        mask = np.abs(k) < STRAIGHT_K
        mu = np.zeros(len(p))
        straights = []
        for a, b in runs(mask):
            if (b - a) * H >= STRAIGHT_MIN_M:
                e = int(3.0 / H)
                mu[a + e:b - e + 1] = 1.0e7
                straights.append((a, b))
        q = whittaker(p, lam, mu=mu)
        dev = np.linalg.norm(q - p, axis=1)
        if dev.max() <= MAX_DEV_M or lam < 1e4:
            return q, mu, {"lambda": lam, "max_dev_m": round(float(dev.max()), 3),
                       "rms_dev_m": round(float(np.sqrt((dev ** 2).mean())), 3),
                       "straights": len(straights),
                       "straight_m": round(float(sum((b - a) * H for a, b in straights)), 1)}
        lam /= 2.0


def extend(p, s_needed_before, s_needed_after, head_path=None, tail_path=None):
    """Prepend / append points: along the given path (shared pass) or the end tangent."""
    out = p
    if s_needed_before > 0:
        if head_path is not None:
            ext = head_path
        else:
            t = out[1] - out[0]
            t /= np.linalg.norm(t)
            n = int(math.ceil(s_needed_before / H))
            ext = np.array([out[0] - t * H * k for k in range(n, 0, -1)])
        out = np.r_[ext, out]
    if s_needed_after > 0:
        if tail_path is not None:
            ext = tail_path
        else:
            t = out[-1] - out[-2]
            t /= np.linalg.norm(t)
            n = int(math.ceil(s_needed_after / H))
            ext = np.array([out[-1] + t * H * k for k in range(1, n + 1)])
        out = np.r_[out, ext]
    return out


def wall_correction(root, rel, p, sp):
    """Move the dense 1.0 path sideways where the official wall face lies inside the 24 m road, so the
    road edge (barrier face 0.10 m outside it) is on the wall; smooth shift, WALL_TAPER_M ramps."""
    wf = json.load(open(os.path.join(root, rel)))
    side = float(wf["side"])
    w = np.array(wf["world_m"], float)
    lo0, hi0 = None, None
    # ordered window: the visit whose centreline is nearest to the wall's middle
    mid = w[len(w) // 2]
    st_mid, _, _ = project(p, sp, mid)
    st, lat, _ = project_all(p, sp, w, [(st_mid - 90.0, st_mid + 90.0)] * len(w))
    order = np.argsort(st)
    st, lat = st[order], lat[order]
    want = side * (lat * side - 0.10 - HW)          # shift (signed lateral) that puts the edge on the wall
    want = np.where(side * want < 0.0, want, 0.0)    # only where the wall lies inside the road
    a, b = float(st[0]), float(st[-1])
    delta = np.zeros(len(sp))
    inside = (sp >= a) & (sp <= b)
    delta[inside] = np.interp(sp[inside], st, want)
    # ramps from the end values to 0 over WALL_TAPER_M
    for edge, val, sgn in ((a, float(want[0]), -1.0), (b, float(want[-1]), 1.0)):
        ramp = (sp - edge) * sgn
        m = (ramp > 0) & (ramp < WALL_TAPER_M)
        delta[m] = val * (1.0 - smoothstep5(ramp[m] / WALL_TAPER_M))
    delta = whittaker(delta, 2.0e4)
    q = p + normals(p) * delta[:, None]
    info = {"file": rel, "station_v1_m": [round(a, 1), round(b, 1)], "taper_m": WALL_TAPER_M, "window_v1_m": (a, b),
            "max_shift_m": round(float(np.abs(delta).max()), 2),
            "at_station_v1_m": round(float(sp[int(np.argmax(np.abs(delta)))]), 1),
            "rule": "road edge (barrier face +0.10 m) on the digitised official wall face where the 1.1 road ran behind it"}
    return q, info, delta


def place_knots(r, s_r, cores):
    """Knots every 8.0-9.0 m. cores: list of (a-range, b-range, dir) index ranges on r that are the SAME
    road: knots are placed on the a-range and copied (reversed if dir < 0) into the b-range."""
    anchors = []       # (route station, point, group)
    for g, (a0, a1, b0, b1, d) in enumerate(cores):
        sa0, sa1 = s_r[a0], s_r[a1]
        m = max(1, int(round((sa1 - sa0) / KNOT_TARGET_M)))
        ka = [sa0 + (sa1 - sa0) * k / m for k in range(m + 1)]
        pts = [np.array([np.interp(x, s_r, r[:, 0]), np.interp(x, s_r, r[:, 1])]) for x in ka]
        win = (s_r[b0] - 3.0, s_r[b1] + 3.0)
        sb, _, _ = project_all(r, s_r, pts, [win] * len(pts))
        for x, pt, xb in zip(ka, pts, sb):
            anchors.append((x, pt, g))
            anchors.append((float(xb), pt, g))
    anchors.sort(key=lambda a: a[0])
    fixed = [(0.0, r[0], -1)] + anchors + [(s_r[-1], r[-1], -1)]
    # drop fixed points closer than KNOT_MIN_M to the previous one (keep core anchors over ends)
    clean = [fixed[0]]
    for a in fixed[1:]:
        if a[0] - clean[-1][0] < KNOT_MIN_M:
            if clean[-1][2] == -1 and len(clean) > 1:
                clean[-1] = a
            elif a[2] == -1 and a is fixed[-1]:
                clean[-1] = (a[0], a[1], -1) if clean[-1][2] == -1 else clean[-1]
            continue
        clean.append(a)
    if clean[-1][0] < s_r[-1] - 1e-6:
        if s_r[-1] - clean[-1][0] < KNOT_MIN_M:
            clean[-1] = (s_r[-1], r[-1], -1) if clean[-1][2] == -1 else clean[-1]
        else:
            clean.append((s_r[-1], r[-1], -1))
    knots = [clean[0][1]]
    for prev, nxt in zip(clean[:-1], clean[1:]):
        gap = nxt[0] - prev[0]
        m = max(1, int(round(gap / KNOT_TARGET_M)))
        while m > 1 and gap / m < KNOT_MIN_M:
            m -= 1
        for k in range(1, m):
            x = prev[0] + gap * k / m
            knots.append(np.array([np.interp(x, s_r, r[:, 0]), np.interp(x, s_r, r[:, 1])]))
        knots.append(nxt[1])
    return np.array(knots)


# ------------------------------------------------------------------------------------------- layout
def station_map(c1, s1, c2, s2):
    """Monotone map 1.0 station -> V1.1 station by ordered projection of the 1.0 centreline."""
    q = c1[::4]
    sq = s1[::4]
    win = []
    prev = 0.0
    out = []
    for k in range(len(q)):
        lo = max(0.0, prev - 3.0)
        st, _, _ = project_all(c2, s2, q[k:k + 1], [(lo, prev + 40.0 if k else 80.0)])
        prev = max(prev, float(st[0]))
        out.append(prev)
    return sq, np.array(out)


def lateral_policy(kind, sign, hw, inset_k):
    return sign * (hw - inset_k)


def smooth_lateral(sv, dv, lam, lim=None, iters=30, anchor=None):
    """Whittaker fit of lateral d(s) on a uniform 0.5 m grid; optional |d| <= lim by reweighting;
    optional anchor(grid) -> (target, weight) overriding the data where weight > 0."""
    grid = np.arange(sv[0], sv[-1] + 1e-9, H)
    d = np.interp(grid, sv, dv)
    w = np.ones(len(grid))
    if anchor is not None:
        at, aw = anchor(grid)
        d = np.where(aw > 0, at, d)
        w = np.where(aw > 0, aw, w)
    w_base = w.copy()
    y = d.copy()
    f = whittaker(y, lam, w=w)
    active = np.zeros(len(grid), bool)
    if lim is not None:
        for _ in range(iters):
            over = np.abs(f) > lim(grid)
            if not over.any():
                break
            active |= over
            y = np.where(active, np.sign(d) * np.minimum(np.abs(d), lim(grid) - 0.05), d)
            w = np.where(active, 1.0e3, w_base)
            f = whittaker(y, lam, w=w)
        f = np.clip(f, -lim(grid), lim(grid))
    return grid, f, active


def frame(c, s, st):
    i = int(np.clip(np.searchsorted(s, st) - 1, 0, len(s) - 2))
    seg = max(s[i + 1] - s[i], 1e-9)
    t = (st - s[i]) / seg
    tan = (c[i + 1] - c[i]) / np.linalg.norm(c[i + 1] - c[i])
    return c[i] + (c[i + 1] - c[i]) * t, tan, np.array([-tan[1], tan[0]])


def frames(c, s, sts):
    return [frame(c, s, x) for x in sts]


# --------------------------------------------------------------------------------------------- main
def sha(path):
    return hashlib.sha256(open(path, "rb").read()).hexdigest()


def fit_track(root, name, report):
    tdir = os.path.join(root, "game/tracks/reference")
    v1_path = os.path.join(tdir, name + ".json")
    lay_path = os.path.join(tdir, name + ".layout.json")
    v1 = json.load(open(v1_path))
    lay = json.load(open(lay_path))
    spec = json.load(open(os.path.join(root, "tools/track_intel/reference/maps", lay["ref_id"].replace("-", "") + ".json")))
    k_scale = float(lay["scale"]["race_scale_k"])
    shared = bool(lay.get("shared_asphalt"))

    c1, hw1 = cr_open(v1["control_points"], v1["widths_m"])
    s1 = arclen(c1)
    p, sp = resample(c1, H)
    marks1 = lay["marks"]
    wall_fix = None
    c1g = c1                      # 1.0 frame the official line is measured in (moved with the road)
    if REV == "1.3" and name in WALL_FACES:
        p, wall_fix, wall_delta = wall_correction(root, WALL_FACES[name], p, sp)
        c1g = c1 + normals(c1) * np.interp(s1, sp, wall_delta)[:, None]

    pairs = []
    terms = []
    hold = np.ones(len(p))
    q, mu, fit = fit_centreline(p)
    if shared:
        pairs, best_j, best_d = find_shared(p, sp)
        pairs = attach_stubs(p, sp, pairs)
        terms, hold = couplings_for(p, sp, pairs)
        q = joint_fit(p, fit["lambda"], mu, terms, hold)
        # radius guard: where the joint fit bends tighter than the DNA minimum (+1 m margin), relax the
        # data weight locally (+-15 m) and refit, so the road is smoothed there, never kinked
        relaxed = 0
        for _ in range(8):
            kq = np.abs(curvature(q, H))
            # curvature on the (nearly uniform) samples; ignore the outermost samples
            hot = np.where(kq[4:-4] > 1.0 / (MIN_RADIUS_M + 1.0))[0] + 4
            if len(hot) == 0:
                break
            for i in hot:
                lo_i, hi_i = max(0, i - 30), min(len(p), i + 31)
                hold[lo_i:hi_i] = np.minimum(hold[lo_i:hi_i], 0.02)
            relaxed += len(hot)
            q = joint_fit(p, fit["lambda"], mu, terms, hold)
        fit["radius_guard_samples"] = int(relaxed)
        # the coupling leaves millimetres: put every later-pass sample of a core exactly on the earlier pass
        for pr in pairs:
            ib = np.arange(pr["b0"], pr["b1"] + 1)
            win = (sp[max(0, pr["a0"] - 40)], sp[min(len(p) - 1, pr["a1"] + 40)])
            _, lat, pa = project_all(q, sp, q[ib], [win] * len(ib))
            close = np.abs(lat) < 0.05
            q[ib[close]] = pa[close]
        dev = np.linalg.norm(q - p, axis=1)
        stub = np.zeros(len(p), bool)
        for pr in pairs:
            if "stub_lo" in pr:
                stub[:pr["stub_lo"][0]] = True
        fit["max_dev_m"] = round(float(dev[~stub].max()), 3)
        fit["rms_dev_m"] = round(float(np.sqrt((dev[~stub] ** 2).mean())), 3)
        fit["start_stub_join_max_m"] = round(float(dev[stub].max()), 2) if stub.any() else 0.0
        fit["shared_note"] = "passes on one road fitted jointly onto one path (coupling %.0e, %.0f m tapers); the 1.0 start stub beside a later pass joins that pass" % (COUPLE_G, COUPLE_TAPER_M)
    def stage(q):
        sq = arclen(q)

        # ordered stations of the official marks on the fitted path
        def mark_station(m, after, poly, sp_):
            pos = np.array(m["position_m"], float)
            g = float(m["station_m"])
            win = 40.0 + 0.04 * g
            st, _, _ = project_all(poly, sp_, [pos], [(max(after, g - win), g + win)])
            return float(st[0])

        st0 = mark_station(marks1["start"], -1e9, q, sq)
        fi0 = mark_station(marks1["finish"], st0 + 100.0, q, sq)
        need_before = max(0.0, APPROACH_M - st0)
        need_after = max(0.0, RUNOUT_M + 2.0 - (sq[-1] - fi0))
        head = tail = None
        attach = {"start": None, "end": None}
        for pr in pairs:
            for side, other in (("a", "b"), ("b", "a")):
                if pr[side + "0"] == 0 and need_before > 0:
                    # continue backwards along the other pass
                    o0, o1 = pr[other + "0"], pr[other + "1"]
                    st_o, _, _ = project_all(q, sq, [q[0]], [(sq[o0] - 5, sq[o1] + 5)])
                    path = []
                    x = float(st_o[0])
                    step = -H if pr["dir"] > 0 else H
                    for kk in range(1, int(math.ceil(need_before / H)) + 1):
                        xx = x + step * kk
                        path.append([np.interp(xx, sq, q[:, 0]), np.interp(xx, sq, q[:, 1])])
                    head = np.array(path[::-1])
                    attach["start"] = {"along_pass_station_m": round(x, 2), "dir": pr["dir"]}
                if pr[side + "1"] == len(p) - 1 and need_after > 0:
                    o0, o1 = pr[other + "0"], pr[other + "1"]
                    st_o, _, _ = project_all(q, sq, [q[-1]], [(sq[o0] - 5, sq[o1] + 5)])
                    path = []
                    x = float(st_o[0])
                    step = H if pr["dir"] > 0 else -H
                    for kk in range(1, int(math.ceil(need_after / H)) + 1):
                        xx = x + step * kk
                        path.append([np.interp(xx, sq, q[:, 0]), np.interp(xx, sq, q[:, 1])])
                    tail = np.array(path)
                    attach["end"] = {"along_pass_station_m": round(x, 2), "dir": pr["dir"]}
        r = extend(q, need_before, need_after, head, tail)
        off = len(r) - len(q) - (len(tail) if tail is not None else (int(math.ceil(need_after / H)) if need_after > 0 else 0))
        s_r = arclen(r)

        # shared cores on the final dense path (exact common path after the edit + smoothing)
        cores = []
        if shared:
            pr2, bj, bd = find_shared(r, s_r, exact=True)
            for pr in pr2:
                cores.append((pr["a0"], pr["a1"], pr["b0"], pr["b1"], pr["dir"]))
        knots = place_knots(r, s_r, cores)
        # snap the copied core knots: every knot of a later pass that lies within 1 cm of an earlier knot IS
        # that knot (exact same coordinates)
        for i in range(len(knots)):
            for j in range(i - 4):
                if np.linalg.norm(knots[i] - knots[j]) < 0.01:
                    knots[i] = knots[j]
                    break
        sp_k = np.linalg.norm(np.diff(knots, axis=0), axis=1)

        c2, _ = cr_open(knots)
        s2 = arclen(c2)
        # DNA radius rule on the samples (same test as track_dna / nti_reference_track)
        radii = [dna_radius(c2, i) for i in range(2, len(c2) - 2)]
        min_r = float(min(radii))
        k2 = np.array([1.0 / x if x < 1e9 else 0.0 for x in radii])
        k1 = np.array([1.0 / x if x < 1e9 else 0.0 for x in (dna_radius(c1, i) for i in range(2, len(c1) - 2))])
        dev_c2, _, _ = project_all(r, s_r, c2[::3])
        _, lat_c2, _ = project_all(r, s_r, c2[::3])

        # shared-road coincidence in the game samples
        coincide = []
        if shared:
            for (a0, a1, b0, b1, d) in cores:
                ia = [i for i in range(len(c2)) if s_r[a0] + 10 <= s2[i] <= s_r[a1] - 10]
                ib = [i for i in range(len(c2)) if s_r[b0] + 10 <= s2[i] <= s_r[b1] - 10]
                if ia and ib:
                    dmin = [float(np.min(np.linalg.norm(c2[ib] - c2[i], axis=1))) for i in ia]
                    coincide.append({"pass_a_m": [round(s_r[a0], 1), round(s_r[a1], 1)],
                                     "pass_b_m": [round(s_r[b0], 1), round(s_r[b1], 1)],
                                     "direction": "same" if d > 0 else "opposite",
                                     "max_sample_gap_m": round(max(dmin), 4)})
        return {"q": q, "sq": sq, "st0": st0, "fi0": fi0, "r": r, "s_r": s_r, "knots": knots, "c2": c2, "s2": s2, "radii": radii, "min_r": min_r, "k2": k2, "k1": k1, "lat_c2": lat_c2, "coincide": coincide, "cores": cores, "attach": attach, "sp_k": sp_k}

    guard = []
    for it in range(30):
        st_ = stage(q)
        hot = [st_["s2"][i + 2] for i, rr in enumerate(st_["radii"]) if rr < MIN_RADIUS_M + 0.5]
        if not hot:
            break
        # final-knot radius guard: relax the data weight +-15 m around every hot spot and refit (the road
        # is smoothed there; the Catmull-Rom knots every 8+ m cannot follow a bend tighter than ~19 m)
        hold_g = hold if shared else np.ones(len(p))
        pts = [st_["c2"][int(np.argmin(np.abs(st_["s2"] - x)))] for x in hot]
        sti, _, _ = project_all(p, sp, pts)
        hot_i = []
        for x in sti:
            i = int(round(x / H))
            hot_i.append(i)
            hold_g[max(0, i - 30):min(len(p), i + 31)] *= 0.1
        if shared and terms:
            # and let the two passes part a little earlier there (coupling tapered locally)
            nt = []
            for (i, j, t, g) in terms:
                if any(abs(i - h) <= 40 or abs(j - h) <= 40 for h in hot_i):
                    g *= 0.3
                nt.append((i, j, t, g))
            terms = nt
        hold = hold_g
        guard.append(len(hot))
        q = joint_fit(p, fit["lambda"], mu, terms if shared else [], hold)
        if shared:
            for pr in pairs:
                ib = np.arange(pr["b0"], pr["b1"] + 1)
                win = (sp[max(0, pr["a0"] - 40)], sp[min(len(p) - 1, pr["a1"] + 40)])
                _, lat, pa = project_all(q, sp, q[ib], [win] * len(ib))
                close = np.abs(lat) < 0.05
                q[ib[close]] = pa[close]
    fit["knot_radius_guard"] = guard
    dev = np.linalg.norm(q - p, axis=1)
    if not shared:
        fit["max_dev_m"] = round(float(dev.max()), 3)
        fit["rms_dev_m"] = round(float(np.sqrt((dev ** 2).mean())), 3)
    q, sq, st0, fi0, r, s_r, knots, c2, s2, radii, min_r, k2, k1, lat_c2, coincide, cores, attach, sp_k = (st_[n] for n in ['q', 'sq', 'st0', 'fi0', 'r', 's_r', 'knots', 'c2', 's2', 'radii', 'min_r', 'k2', 'k1', 'lat_c2', 'coincide', 'cores', 'attach', 'sp_k'])

    # -------- layout mapping (ordered) --------------------------------------------------------------
    smap1, smap2 = station_map(c1, s1, c2, s2)

    def s1_to_s2(x):
        return float(np.interp(x, smap1, smap2))

    def map_mark(m, after):
        st_guess = s1_to_s2(float(m["station_m"]))
        pos1 = np.array(m["position_m"], float)
        st, _, _ = project_all(c2, s2, [pos1], [(max(after, st_guess - 12.0), st_guess + 12.0)])
        st = float(st[0])
        pt, tan, nn = frame(c2, s2, st)
        return st, pt

    marks2 = {}
    prev = -1e9
    for key in ("start", "scoring_start"):
        st, pt = map_mark(marks1[key], prev)
        marks2[key] = {"station_m": round(st, 2), "position_m": [round(float(pt[0]), 2), round(float(pt[1]), 2)],
                       "position_v1_m": marks1[key]["position_m"], "station_v1_m": marks1[key]["station_m"]}
        prev = st
    zones2 = []
    for z in lay["zones"]:
        st = s1_to_s2(float(z["station_m"]))
        pos1 = np.array(z["position_m"], float)
        st_p, _, _ = project_all(c2, s2, [pos1], [(max(prev - 2.0, st - 12.0), st + 12.0)])
        st = float(st_p[0])
        prev = st
        hw_v1 = float(np.interp(float(z["station_m"]), s1, hw1))
        sign = 1.0 if float(z["lateral_m"]) >= 0 else -1.0
        kind = z["kind"]
        inset = None
        for zz in spec.get("zones", []):
            if zz.get("id") == z["id"] and "edge_inset_m" in zz:
                inset = float(zz["edge_inset_m"])
        if kind == "OZ":
            lat = lateral_policy(kind, sign, HW, (inset if inset is not None else 1.0) * k_scale)
        elif kind == "IZ":
            lat = lateral_policy(kind, sign, HW, (inset if inset is not None else 0.75) * k_scale)
        else:
            lat = sign * min(abs(float(z["lateral_m"])) / hw_v1 * HW, HW - 0.5)
        pt, tan, nn = frame(c2, s2, st)
        wp = pt + nn * lat
        z2 = dict(z)
        z2.update({"station_m": round(st, 2), "lateral_m": round(lat, 2),
                   "lateral_read_m": round(float(z["lateral_read_m"]) / hw_v1 * HW, 2),
                   "position_m": [round(float(pt[0]), 2), round(float(pt[1]), 2)],
                   "zone_point_m": [round(float(wp[0]), 2), round(float(wp[1]), 2)],
                   "station_v1_m": z["station_m"], "lateral_v1_m": z["lateral_m"],
                   "lateral_read_v1_m": z["lateral_read_m"], "position_v1_m": z["position_m"],
                   "lateral_basis": "1.1: digitiser edge-inset policy on the 24 m road (OZ 1.0 m x k, IZ 0.75 m x k from the edge); side and order as 1.0"})
        zones2.append(z2)
    st_f, pt_f = map_mark(marks1["finish"], prev)
    marks2["finish"] = {"station_m": round(st_f, 2), "position_m": [round(float(pt_f[0]), 2), round(float(pt_f[1]), 2)],
                        "position_v1_m": marks1["finish"]["position_m"], "station_v1_m": marks1["finish"]["station_m"]}
    # estimated OZ length must not run past the finish (2 m margin), as in 1.0
    for z in zones2:
        if z["kind"] == "OZ" and z.get("length_estimated") and z["station_m"] + z["length_m"] / 2.0 > st_f - 2.0:
            z["length_m"] = round(max(3.0, 2.0 * (st_f - 2.0 - z["station_m"])), 2)
            z["length_clipped_at_finish"] = True

    # -------- reference line: raw (immutable) -> guide (smooth) -> feasible vehicle-centre trajectory -----
    rl = lay["reference_line"]
    raw_pts = np.array(rl["points_m"], float)
    raw_arc = arclen(raw_pts)
    # ordered projection of the raw line on the 1.0 route
    prev1 = max(0.0, float(marks1["start"]["station_m"]) - 30.0)
    rs1, rd1 = [], []
    for pt in raw_pts:
        st, lat, _ = project(c1g, s1, pt, prev1 - 3.0, prev1 + 25.0)
        prev1 = st
        rs1.append(st)
        rd1.append(lat)
    rs1, rd1 = np.array(rs1), np.array(rd1)
    frac = rd1 / np.interp(rs1, s1, hw1)
    rs2 = np.array([s1_to_s2(x) for x in rs1])
    rd2 = frac * HW
    anchor = None
    if wall_fix is not None:
        # where the road was moved onto the official wall, the road is registered to the map there: the
        # official line keeps its TRUE position (ordered projection onto the new road) inside the moved
        # stretch, blended with the mapped line over the wall taper on both sides
        wa, wb = (s1_to_s2(x) for x in wall_fix.pop("window_v1_m"))
        st_t, d_t, _ = project_all(c2, s2, raw_pts, [(x - 15.0, x + 15.0) for x in rs2])
        st_t = np.maximum.accumulate(st_t)
        kt = np.r_[True, np.diff(st_t) > 0.05]
        d_true_at = np.interp(rs2, st_t[kt], d_t[kt])
        dist = np.maximum(np.maximum(wa - rs2, rs2 - wb), 0.0)
        bl = 1.0 - smoothstep5(np.clip(dist / LINE_BLEND_M, 0.0, 1.0))
        rd2 = rd2 * (1.0 - bl) + d_true_at * bl
        wall_fix["line_true_scale_m"] = [round(wa, 1), round(wb, 1)]
        wall_fix["line_blend_m"] = LINE_BLEND_M
    if GUIDE in ("true", "anchored"):
        # true map position: ordered projection of the raw official points onto the new road
        rs2t, rd2t, _ = project_all(c2, s2, raw_pts, [(x - 15.0, x + 15.0) for x in rs2])
        rs2t = np.maximum.accumulate(rs2t)
        keep_f = np.r_[True, np.diff(rs2) > 0.05]
        sv_f, dv_f = rs2[keep_f], rd2[keep_f]
        rs2, rd2 = rs2t, rd2t
        if GUIDE == "anchored":
            # ... except over each zone (+-max(3 m, half its length), 15 m smooth weight ramps): there the
            # line is the 1.1 mapped line (it reaches the zones exactly as 1.1), true scale in between
            def anchor(g):
                at = np.interp(g, sv_f, dv_f)
                aw = np.zeros(len(g))
                for z in zones2:
                    half = max(3.0, 0.5 * float(z.get("length_m", 6.0)))
                    dist = np.maximum(np.abs(g - float(z["station_m"])) - half, 0.0)
                    aw = np.maximum(aw, np.where(dist < ANCHOR_RAMP_M, 1.0 + 199.0 * (1.0 - smoothstep5(dist / ANCHOR_RAMP_M)), 0.0))
                at = np.where(aw > 0, at * np.clip((aw - 1.0) / 199.0, 0, 1) + np.interp(g, sv, dv) * (1.0 - np.clip((aw - 1.0) / 199.0, 0, 1)), at)
                return at, aw
    # strictly increasing stations for the fit
    keep = np.r_[True, np.diff(rs2) > 0.05]
    sv, dv = rs2[keep], rd2[keep]
    lam_g = 4.0e4
    grid, guide, _ = smooth_lateral(sv, dv, lam_g, anchor=anchor)
    envelope = CAR_HALF_L * math.sin(math.radians(DRIFT_DEG)) + CAR_HALF_W * math.cos(math.radians(DRIFT_DEG))
    lim_val = HW + WALL_FACE_M - envelope - ENVELOPE_MARGIN_M
    grid_f, feas, active = smooth_lateral(sv, dv, lam_g, lim=lambda g: np.full(len(g), lim_val), anchor=anchor)
    raw_on_grid = np.interp(grid, sv, dv)
    dev_guide = guide - raw_on_grid
    unresolved = []
    for a, b in runs(np.abs(raw_on_grid) > lim_val + 0.01):
        if (b - a) * H >= 1.0:
            unresolved.append({"from_s": round(float(grid[a]), 1), "to_s": round(float(grid[b]), 1),
                               "max_wanted_m": round(float(np.abs(raw_on_grid[a:b + 1]).max()), 2),
                               "limit_m": round(lim_val, 2)})
    # world points of the feasible trajectory every 1 m (the line bound and drawn in game)
    step = 2
    fr = frames(c2, s2, grid_f[::step])
    feas_pts = np.array([f[0] + f[2] * d for f, d in zip(fr, feas[::step])])
    frg = frames(c2, s2, grid[::step])
    guide_pts = np.array([f[0] + f[2] * d for f, d in zip(frg, guide[::step])])
    feas_arc = arclen(feas_pts)

    def raw_m_to_feas_m(m):
        i = int(np.clip(np.searchsorted(raw_arc, m), 0, len(raw_arc) - 1))
        st = rs2[i]
        j = int(np.clip(np.searchsorted(grid_f[::step], st), 0, len(feas_arc) - 1))
        return float(feas_arc[j])

    accel = []
    for run_ in rl["accel_decel"]:
        a = raw_m_to_feas_m(float(run_["from_m"]))
        b = raw_m_to_feas_m(float(run_["to_m"]))
        if b > a:
            accel.append({"colour": run_["colour"], "from_m": round(a, 2), "to_m": round(b, 2),
                          "raw_from_m": run_["from_m"], "raw_to_m": run_["to_m"]})
    # smoothness of the drawn line (curvature of the world polyline)
    kf = curvature(resample(feas_pts, H)[0], H)
    kr = curvature(resample(raw_pts, H)[0], H)

    sfx = "_v13" if REV == "1.3" else "_v11"
    new_id = name + sfx
    out_dir = os.path.join(tdir, "v13" if REV == "1.3" else "v11")
    os.makedirs(out_dir, exist_ok=True)
    track = {
        "schema_version": 1, "id": new_id, "name": v1["name"].replace("REFERENCE", "REFERENCE 1.1") if "REFERENCE" in v1["name"] else v1["name"] + " 1.1",
        "closed": False, "topology": "open", "width_m": WIDTH_M, "widths_m": [WIDTH_M] * len(knots),
        "control_points": [[round(float(x), 3), round(float(y), 3)] for x, y in knots],
        "start_index": 0, "theme": v1.get("theme", "night"), "seed": int(v1.get("seed", 164)),
        "road_style": "circuit",
        "nti_reference": {"layout": new_id + ".layout.json", "ref_id": lay["ref_id"], "version": "1.1",
                          **({"revision": "1.3", "v11_track": "res://tracks/reference/v11/%s_v11.json" % name,
                              "v11_track_sha256": sha(os.path.join(tdir, "v11", name + "_v11.json")),
                              "v11_layout_sha256": sha(os.path.join(tdir, "v11", name + "_v11.layout.json"))} if REV == "1.3" else {}),
                          "v1_track": "res://tracks/reference/%s.json" % name,
                          "v1_track_sha256": sha(v1_path), "v1_layout_sha256": sha(lay_path),
                          "physical_union": shared,
                          "note": "Reference LAB track 1.1 (#164 Owner QA correction): smooth fitted centreline, constant 24 m circuit cross-section, production kerbs. Official map digitised, dimensions APPROXIMATE."}}
    # the rounding of knots must keep the shared-knot identity: round once, compare rounded values
    lay2 = {k: v for k, v in lay.items() if k not in ("zones", "marks", "reference_line", "track_id", "name", "width_clamps", "tight_bend_easing")}
    lay2.update({
        "track_id": new_id, "name": lay["name"].replace("REFERENCE", "REFERENCE 1.1"),
        "layout_version": "1.1", "v1_layout": name + ".layout.json",
        **({"revision": "1.3", "v11_layout": "v11/%s_v11.layout.json" % name, "wall_correction": wall_fix} if REV == "1.3" else {}),
        "geometry": {"width_m": WIDTH_M, "road_style": "circuit", "kerb_m": 1.25, "kerb_to_barrier_m": 0.42,
                     "legal_note": "main asphalt = 24 m between the painted edge lines' outer faces; legal drivable = asphalt incl. kerbs up to the edge (12 m each side of the centre); hard = barrier face 0.10 m outside the edge",
                     "fit": fit, "approach_m": None, "runout_m": None},
        "marks": marks2, "zones": zones2,
        "reference_line": {"points_m": [[round(float(x), 2), round(float(y), 2)] for x, y in feas_pts],
                           "length_m": round(float(feas_arc[-1]), 2), "accel_decel": accel, "legend": rl["legend"],
                           "kind": "feasible vehicle-centre trajectory (1.1)",
                           "guide_points_m": [[round(float(x), 2), round(float(y), 2)] for x, y in guide_pts],
                           "raw_map_points_m": rl["points_m"], "raw_length_m": rl["length_m"], "raw_accel_decel": rl["accel_decel"],
                           "mapping": (("raw 1.0 line -> ordered (station, lateral fraction of the 1.0 half width) -> V1.1 station, fraction x 12 m" if GUIDE == "fraction" else
                                        "raw official map line at its TRUE position (ordered projection of the raw map points onto the road; the road width only limits it)" +
                                        ("; over each zone (+-max(3 m, half its length), %.0f m weight ramps) the 1.1 mapped line, so the zones are reached as in 1.1" % ANCHOR_RAMP_M if GUIDE == "anchored" else "")) +
                                       " -> Whittaker fit (guide) -> |d| <= %.2f m (feasible centre: %.0f deg drift static body envelope %.2f m, wall face +0.05 m, margin %.2f m)" % (lim_val, DRIFT_DEG, envelope, ENVELOPE_MARGIN_M)),
                           "unresolved_constraints": unresolved},
    })
    if shared:
        lay2["notes"] = ["1.1: one physical road union - asphalt, edges, kerbs, barriers, collision and probes all come from the union of the route's corridors; passes that share a road use the same knots (one road, not two).",
                         "Gates are ordered visits along the route, never nearest-XY; another legal strand never makes a phantom wall, a skipped gate stays a miss."]
    # write, then re-read the rounded knots to measure the final geometry exactly as the game will
    tpath = os.path.join(out_dir, new_id + ".json")
    lpath = os.path.join(out_dir, new_id + ".layout.json")
    with open(tpath, "w") as fh:
        json.dump(track, fh, indent=1)
        fh.write("\n")
    knots_r = np.array(track["control_points"], float)
    c3, _ = cr_open(knots_r)
    s3 = arclen(c3)
    st_s = marks2["start"]["station_m"]
    st_e = marks2["finish"]["station_m"]
    lay2["geometry"]["approach_m"] = round(st_s, 2)
    lay2["geometry"]["runout_m"] = round(float(s3[-1] - st_e), 2)
    with open(lpath, "w") as fh:
        json.dump(lay2, fh, indent=1)
        fh.write("\n")

    # ordered lateral deviation of the V1.1 game centreline from the 1.0 game centreline (every 2 m)
    dv = []
    for x in np.arange(0.0, s1[-1], 2.0):
        i = int(np.clip(np.searchsorted(s1, x), 0, len(c1) - 1))
        g = s1_to_s2(x)
        _, lat_, _ = project_all(c3, s3, [c1[i]], [(g - 15.0, g + 15.0)])
        dv.append((x, abs(float(lat_[0]))))
    dv = np.array(dv)
    big = []
    for a_, b_ in runs(dv[:, 1] > 2.0):
        big.append({"from_v1_m": round(float(dv[a_, 0]), 0), "to_v1_m": round(float(dv[b_, 0]), 0),
                    "max_m": round(float(dv[a_:b_ + 1, 1].max()), 2)})
    deviation = {"max_m": round(float(dv[:, 1].max()), 2), "p95_m": round(float(np.percentile(dv[:, 1], 95)), 2),
                 "rms_m": round(float(np.sqrt((dv[:, 1] ** 2).mean())), 2), "spans_over_2m": big,
                 "basis": "ordered lateral distance of the 1.0 in-game centreline (every 2 m) from the V1.1 in-game centreline"}
    lay2["geometry"]["deviation_from_v1"] = deviation
    with open(lpath, "w") as fh:
        json.dump(lay2, fh, indent=1)
        fh.write("\n")
    rep = {"track": new_id, "deviation_from_v1": deviation, "v1": name, "length_v1_m": round(float(s1[-1]), 1), "length_m": round(float(s3[-1]), 1),
           "knots": len(knots_r), "knot_spacing_m": [round(float(sp_k.min()), 2), round(float(sp_k.max()), 2)],
           "width_v1_m": [round(float(min(v1["widths_m"])), 2), round(float(max(v1["widths_m"])), 2)],
           "width_m": [WIDTH_M, WIDTH_M], "fit": fit, "min_radius_m": round(min_r, 1), "dna_min_radius_m": MIN_RADIUS_M,
           "curvature_jump_max_v1": round(float(np.abs(np.diff(k1)).max()), 5),
           "curvature_jump_max": round(float(np.abs(np.diff(k2)).max()), 5),
           "curvature_jump_p99_v1": round(float(np.percentile(np.abs(np.diff(k1)), 99)), 5),
           "curvature_jump_p99": round(float(np.percentile(np.abs(np.diff(k2)), 99)), 5),
           "game_vs_fit_max_m": round(float(np.abs(lat_c2).max()), 3),
           "approach_m": lay2["geometry"]["approach_m"], "runout_m": lay2["geometry"]["runout_m"],
           "approach_v1_m": marks1["start"]["station_m"], "runout_v1_m": round(float(s1[-1] - marks1["finish"]["station_m"]), 2),
           "shared_pairs": coincide, "attach": attach,
           "zones": [{"id": z["id"], "s_v1": z["station_v1_m"], "s": z["station_m"], "lat_v1": z["lateral_v1_m"], "lat": z["lateral_m"], "side": z["side"]} for z in zones2],
           "line": {"raw_vs_guide_max_m": round(float(np.abs(dev_guide).max()), 2), "raw_vs_guide_rms_m": round(float(np.sqrt((dev_guide ** 2).mean())), 2),
                    "feasible_limit_m": round(lim_val, 2), "constrained_m": round(float(active.sum() * H), 1),
                    "unresolved": len(unresolved),
                    "curv_rough_raw": round(float(np.std(np.diff(kr))), 5), "curv_rough_line": round(float(np.std(np.diff(kf))), 5),
                    **line_metrics(grid_f, feas, kf, zones2, lim_val)},
           "files": {"track": os.path.relpath(tpath, root), "layout": os.path.relpath(lpath, root),
                     "track_sha256": sha(tpath), "layout_sha256": sha(lpath)}}
    report[new_id] = rep
    plots = {"c1": c1, "hw1": hw1, "c3": c3, "s3": s3, "k1": k1, "k2": k2, "raw": raw_pts, "guide": guide_pts,
             "feas": feas_pts, "grid": grid, "raw_d": raw_on_grid, "guide_d": guide, "feas_d": feas, "lim": lim_val,
             "zones": zones2, "marks": marks2}
    return rep, plots


def line_metrics(grid, feas, kf, zones, lim):
    """Driving-quality numbers of the bound line (1.3 guide-mapping test)."""
    w = int(round(10.0 / H))
    sweep = np.abs(feas[w:] - feas[:-w]) / 10.0           # lateral metres per metre over 10 m
    w30 = int(round(30.0 / H))
    sweep30 = np.abs(feas[w30:] - feas[:-w30])
    zone_gap = []
    for z in zones:
        d = float(np.interp(z["station_m"], grid, feas))
        zone_gap.append({"id": z["id"], "line_m": round(d, 2), "zone_m": z["lateral_m"], "gap_m": round(abs(d - z["lateral_m"]), 2)})
    return {"sweep_max_per_m_10m": round(float(sweep.max()), 3), "lateral_max_over_30m_m": round(float(sweep30.max()), 2),
            "line_curv_max": round(float(np.abs(kf[4:-4]).max()), 4), "line_radius_min_m": round(1.0 / max(float(np.abs(kf[4:-4]).max()), 1e-6), 1),
            "at_limit_m": round(float((np.abs(feas) >= lim - 0.01).sum() * H), 1), "zone_gap": zone_gap,
            "zone_gap_mean_m": round(float(np.mean([z["gap_m"] for z in zone_gap])), 2)}


def draw_plots(name, pl, out_dir):
    from PIL import Image, ImageDraw
    os.makedirs(out_dir, exist_ok=True)
    c1, hw1, c3 = pl["c1"], pl["hw1"], pl["c3"]
    n1 = normals(c1)
    n3 = normals(c3)
    allp = np.r_[c1 + n1 * hw1[:, None], c1 - n1 * hw1[:, None], c3 + n3 * HW, c3 - n3 * HW]
    lo, hi = allp.min(0) - 8, allp.max(0) + 8
    size = 900
    sc = (size - 20) / max(hi - lo)
    W, Hh = int((hi[0] - lo[0]) * sc) + 20, int((hi[1] - lo[1]) * sc) + 20
    im = Image.new("RGB", (W, Hh), (18, 20, 26))
    dr = ImageDraw.Draw(im)

    def P(p):
        return [(10 + (x - lo[0]) * sc, 10 + (y - lo[1]) * sc) for x, y in p]
    # V1.1 asphalt (filled quads), V1 edges (orange), V1.1 edges (white), centrelines
    L3, R3 = c3 - n3 * HW, c3 + n3 * HW
    for i in range(len(c3) - 1):
        dr.polygon(P([L3[i], L3[i + 1], R3[i + 1], R3[i]]), fill=(58, 62, 74))
    L1, R1 = c1 - n1 * hw1[:, None], c1 + n1 * hw1[:, None]
    dr.line(P(L1), fill=(255, 140, 40), width=2)
    dr.line(P(R1), fill=(255, 140, 40), width=2)
    dr.line(P(L3), fill=(235, 235, 235), width=2)
    dr.line(P(R3), fill=(235, 235, 235), width=2)
    dr.line(P(pl["raw"]), fill=(200, 60, 200), width=1)
    dr.line(P(pl["feas"]), fill=(60, 220, 120), width=2)
    for z in pl["zones"]:
        x, y = P([z["zone_point_m"]])[0]
        dr.ellipse([x - 5, y - 5, x + 5, y + 5], outline=(255, 220, 0), width=2)
        dr.text((x + 7, y - 6), z["id"], fill=(255, 220, 0))
    for key, col in (("start", (80, 160, 255)), ("scoring_start", (255, 255, 255)), ("finish", (255, 60, 60))):
        x, y = P([pl["marks"][key]["position_m"]])[0]
        dr.rectangle([x - 4, y - 4, x + 4, y + 4], fill=col)
    dr.text((12, 12), "%s  orange: 1.0 edges  white: 1.1 edges (24 m)  magenta: raw map line  green: 1.1 line" % name, fill=(230, 230, 230))
    im.save(os.path.join(out_dir, name + "_topdown.png"), optimize=True)
    # curvature + lateral plots
    w, h = 900, 420
    im = Image.new("RGB", (w, h), (18, 20, 26))
    dr = ImageDraw.Draw(im)
    k1, k2 = pl["k1"], pl["k2"]
    kmax = max(np.abs(k1).max(), np.abs(k2).max(), 0.02)

    def plot(vals, y0, hh, vmax, col, xs=None):
        xs = np.linspace(0, 1, len(vals)) if xs is None else xs
        pts = [(20 + x * (w - 40), y0 + hh / 2 - v / vmax * hh / 2) for x, v in zip(xs, vals)]
        dr.line(pts, fill=col, width=1)
    dr.text((22, 4), "curvature 1/m (orange 1.0, white 1.1)", fill=(230, 230, 230))
    plot(k1, 18, 180, kmax, (255, 140, 40))
    plot(k2, 18, 180, kmax, (235, 235, 235))
    g = pl["grid"]
    xs = (g - g[0]) / max(g[-1] - g[0], 1)
    dr.text((22, 212), "reference line lateral d(s) m: magenta raw (fraction x 12 m), cyan guide, green feasible, red = +-limit", fill=(230, 230, 230))
    plot(pl["raw_d"], 226, 180, HW, (200, 60, 200), xs)
    plot(pl["guide_d"], 226, 180, HW, (60, 200, 255), xs)
    plot(pl["feas_d"], 226, 180, HW, (60, 220, 120), xs)
    for sgn in (-1, 1):
        y = 226 + 90 - sgn * pl["lim"] / HW * 90
        dr.line([(20, y), (w - 20, y)], fill=(160, 40, 40), width=1)
    im.save(os.path.join(out_dir, name + "_curvature_line.png"), optimize=True)


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    rep_dir = None
    if "--report" in sys.argv:
        rep_dir = sys.argv[sys.argv.index("--report") + 1]
    only = [a for a in sys.argv[2:] if a.startswith("ref0")]
    global REV, GUIDE
    if "--rev" in sys.argv:
        REV = sys.argv[sys.argv.index("--rev") + 1]
    if "--guide" in sys.argv:
        GUIDE = sys.argv[sys.argv.index("--guide") + 1]
    if REV == "1.1" and GUIDE != "fraction":
        sys.exit("1.1 output is fixed (accepted files): --guide applies to --rev 1.3 only")
    report = {}
    for name in TRACKS:
        if only and name not in only:
            continue
        if REV == "1.3" and GUIDE == "fraction" and name not in WALL_FACES:
            # 1.3 changes only the tracks with a wall correction; the others keep their accepted 1.1 files
            # (the true-scale line test, --guide true, is written only when asked for)
            continue
        rep, pl = fit_track(root, name, report)
        print("%s L=%.0f knots=%d dev=%.2f/p95 %.2f minR=%.1f dk_max %.4f->%.4f approach %.1f runout %.1f line constrained %.0f m unresolved %d shared %s" % (
            rep["track"], rep["length_m"], rep["knots"], rep["deviation_from_v1"]["max_m"], rep["deviation_from_v1"]["p95_m"], rep["min_radius_m"],
            rep["curvature_jump_max_v1"], rep["curvature_jump_max"], rep["approach_m"], rep["runout_m"],
            rep["line"]["constrained_m"], rep["line"]["unresolved"], rep["shared_pairs"]))
        if rep_dir:
            draw_plots(rep["track"], pl, rep_dir)
    if rep_dir:
        with open(os.path.join(rep_dir, "fit_report.json"), "w") as fh:
            json.dump(report, fh, indent=1)
            fh.write("\n")


if __name__ == "__main__":
    main()
