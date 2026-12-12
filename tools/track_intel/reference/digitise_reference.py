#!/usr/bin/env python3
"""NITRO REFERENCE DRIFT PACK 1.0 (#164) - official technical map -> editable reference track.

Input  : tools/track_intel/reference/maps/REFxx.json  (hand-read pixel waypoints, zones and lines of the
         official Drift Masters 2026 track-layout page, rendered at 200 dpi with poppler:
         pdftoppm -r 200 -f P -l P -png <briefing.pdf>; the PDF and the render are NOT stored in Git).
Output : game/tracks/reference/<file>.json          Node-Editor track (schema 1, open route, widths_m)
         game/tracks/reference/<file>.layout.json   reference layout (zones, reference line, accel/decel
                                                    colours, start / scoring start / finish, provenance)
         <debug dir>/<id>_overlay.png               reconstruction drawn over the official map (private)

Pipeline (all steps deterministic, documented in docs/dev/track_intel/REFERENCE_PACK_1_0.md):
 1. the hand-read reference-line waypoints are snapped to the drawn line pixels (green / orange / red
    dashes of the map) along the local normal, then smoothed;
 2. every 4 px the accel/decel colour under the line is classified (GREEN / ORANGE / RED / UNKNOWN);
 3. the road edges are found by scanning the normal on both sides for the first white edge paint
    (kerb line / track limit), median filtered; hand overrides ("road_px") replace the scan where the
    map has no readable edge;
 4. pixels -> metres with the per-map scale estimate (m_per_px, APPROXIMATE, see "scale" in the map
    file) times the race scale k (game cars are drawn at x1.15, so k = 1.15 keeps the car / road ratio);
 5. the centreline is re-sampled into Node-Editor knots (>= 8 m apart) with per-knot widths
    (clamped to the editor's 12-34 m), extended 18 m before the official start line and 30 m past the
    finish line so the game's open-route start / finish land on the official lines;
 6. zones are projected IN ORDER onto the route (ordered visits: a zone may only be matched after the
    previous one, which keeps shared asphalt such as Warsaw OZ1 / OZ7 apart).
Usage: digitise_reference.py <map json> <rendered png> <out dir game/tracks/reference> [debug dir]
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

RACE_SCALE_K = 1.15
OPEN_START_M = 18.0
OPEN_FINISH_M = 30.0
KNOT_SPACING_M = 9.0
WIDTH_MIN_M = 12.0
WIDTH_MAX_M = 34.0


def load_masks(png):
    a = np.asarray(Image.open(png).convert("RGB")).astype(np.int32)
    R, G, B = a[..., 0], a[..., 1], a[..., 2]
    green = (G > 130) & (G - R > 60) & (G - B > 40)
    red = (R > 170) & (R - G > 110) & (R - B > 90)
    orange = (R > 200) & (G > 100) & (G < 190) & (B < 90) & (R - G > 50)
    # red car icons are filled blobs: drop red pixels with a dense 7x7 neighbourhood
    pad = np.pad(red.astype(np.int32), 3)
    dens = sum(pad[dy:dy + red.shape[0], dx:dx + red.shape[1]] for dy in range(7) for dx in range(7))
    red_line = red & (dens <= 26)
    white = (R > 200) & (G > 200) & (B > 200) & ((np.maximum(np.maximum(R, G), B) - np.minimum(np.minimum(R, G), B)) < 30)
    return a, {"green": green, "orange": orange, "red": red_line, "white": white}


def resample(pts, step):
    pts = [np.array(p, float) for p in pts]
    out = [pts[0]]
    carry = 0.0
    for a, b in zip(pts[:-1], pts[1:]):
        seg = np.linalg.norm(b - a)
        if seg < 1e-9:
            continue
        t = step - carry
        while t <= seg:
            out.append(a + (b - a) * (t / seg))
            t += step
        carry = seg - (t - step)
    if np.linalg.norm(out[-1] - pts[-1]) > step * 0.3:
        out.append(pts[-1])
    return np.array(out)


def catmull(pts, sub=8):
    pts = np.array(pts, float)
    n = len(pts)
    out = []
    for i in range(n - 1):
        p0 = pts[i - 1] if i > 0 else pts[0]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < n else pts[-1]
        for j in range(sub):
            t = j / sub
            out.append(0.5 * (2 * p1 + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return np.array(out)


def normals(pts):
    t = np.gradient(pts, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    return t, np.stack([-t[:, 1], t[:, 0]], axis=1)   # normal = RIGHT of travel in image coords (y down), as the game


def smooth(arr, w):
    if w <= 1:
        return arr
    k = np.ones(w) / w
    pad = w // 2
    if arr.ndim == 1:
        e = np.pad(arr, pad, mode="edge")
        return np.convolve(e, k, mode="valid")[: len(arr)]
    return np.stack([smooth(arr[:, i], w) for i in range(arr.shape[1])], axis=1)


def median(arr, w):
    pad = w // 2
    e = np.pad(arr, pad, mode="edge")
    return np.array([np.median(e[i:i + w]) for i in range(len(arr))])


def pix(mask, p):
    x, y = int(round(p[0])), int(round(p[1]))
    if 0 <= y < mask.shape[0] and 0 <= x < mask.shape[1]:
        return bool(mask[y, x])
    return False


def snap_line(waypoints, masks, search=16, spec_smooth=9):
    line = masks["green"] | masks["orange"] | masks["red"]
    pts = resample(catmull(waypoints, 10), 4.0)
    for _ in range(2):
        _, nrm = normals(pts)
        new = pts.copy()
        for i, (p, n) in enumerate(zip(pts, nrm)):
            hits = [o for o in range(-search, search + 1) if pix(line, p + n * o)]
            if hits:
                # contiguous run closest to the current point
                best = min(hits, key=abs)
                run = [o for o in hits if abs(o - best) <= 4]
                new[i] = p + n * (sum(run) / len(run))
        pts = resample(smooth(new, int(spec_smooth)), 4.0)
    cls = []
    for p in pts:
        c = {"GREEN": 0, "ORANGE": 0, "RED": 0}
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                q = (p[0] + dx, p[1] + dy)
                c["GREEN"] += pix(masks["green"], q)
                c["ORANGE"] += pix(masks["orange"], q)
                c["RED"] += pix(masks["red"], q)
        best = max(c, key=c.get)
        cls.append(best if c[best] >= 2 else "UNKNOWN")
    # fill unknown from the nearest classified sample (<= 15 samples = 60 px), then drop short runs
    n = len(cls)
    filled = list(cls)
    for i in range(n):
        if cls[i] == "UNKNOWN":
            for d in range(1, 16):
                for j in (i - d, i + d):
                    if 0 <= j < n and cls[j] != "UNKNOWN":
                        filled[i] = cls[j]
                        break
                if filled[i] != "UNKNOWN":
                    break
    runs = []
    for i, c in enumerate(filled):
        if runs and runs[-1][2] == c:
            runs[-1][1] = i
        else:
            runs.append([i, i, c])
    changed = True
    while changed and len(runs) > 1:
        changed = False
        for k, r in enumerate(runs):
            if r[1] - r[0] + 1 < 5:
                tgt = runs[k - 1] if k > 0 else runs[k + 1]
                r[2] = tgt[2]
                changed = True
        merged = []
        for r in runs:
            if merged and merged[-1][2] == r[2]:
                merged[-1][1] = r[1]
            else:
                merged.append(r)
        runs = merged
    out = []
    for r in runs:
        out.extend([r[2]] * (r[1] - r[0] + 1))
    return pts, out


def scan_edges(line, masks, max_px, min_px=6):
    tan, nrm = normals(line)
    white = masks["white"]
    dl, dr = [], []
    for p, n in zip(line, nrm):
        res = []
        for sgn in (1, -1):    # +normal = right of travel
            found = np.nan
            for o in range(min_px, max_px):
                q1 = p + n * sgn * o
                q2 = p + n * sgn * (o + 1)
                if pix(white, q1) and pix(white, q2):
                    found = o
                    break
            res.append(found)
        dl.append(res[0])
        dr.append(res[1])
    return np.array(dl, float), np.array(dr, float)


def scan_edges_asphalt(line, masks, img, max_px, tol=34.0, stop_run=4):
    """Road edge = where the local road surface colour ends (kerb, paint, grass, wall). The local
    surface colour is the median of the pixels 6-12 px either side of the line (line and car-icon
    pixels are ignored: they are drawn over the road)."""
    _, nrm = normals(line)
    overlay = masks["green"] | masks["orange"] | masks["red"]
    H, W = overlay.shape
    def px(q):
        x, y = int(round(q[0])), int(round(q[1]))
        if 0 <= y < H and 0 <= x < W:
            return x, y
        return None
    dl, dr = [], []
    for p, n in zip(line, nrm):
        samp = []
        for o in list(range(-12, -5)) + list(range(6, 13)):
            c = px(p + n * o)
            if c and not overlay[c[1], c[0]]:
                samp.append(img[c[1], c[0]])
        if len(samp) < 4:
            dl.append(np.nan); dr.append(np.nan); continue
        ref = np.median(np.array(samp), axis=0)
        res = []
        for sgn in (1, -1):
            run = 0
            found = np.nan
            for o in range(1, max_px):
                c = px(p + n * sgn * o)
                if c is None:
                    found = o; break
                if overlay[c[1], c[0]]:
                    run = 0; continue
                if np.linalg.norm(img[c[1], c[0]] - ref) > tol:
                    run += 1
                    if run >= stop_run:
                        found = o - stop_run + 1; break
                else:
                    run = 0
            res.append(found)
        dl.append(res[0]); dr.append(res[1])
    return np.array(dl, float), np.array(dr, float)


def fill_nan(a, default):
    a = a.copy()
    idx = np.arange(len(a))
    ok = ~np.isnan(a)
    if ok.sum() == 0:
        return np.full_like(a, default)
    a[~ok] = np.interp(idx[~ok], idx[ok], a[ok])
    return a


def arclen(pts):
    d = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    return d


def project(pts, s, p, s_min=-1e9, s_max=1e9):
    best = (1e18, 0, 0.0)
    for i in range(len(pts) - 1):
        if s[i + 1] < s_min or s[i] > s_max:
            continue
        a, b = pts[i], pts[i + 1]
        ab = b - a
        t = float(np.clip(np.dot(p - a, ab) / max(np.dot(ab, ab), 1e-12), 0, 1))
        q = a + ab * t
        d2 = float(np.dot(p - q, p - q))
        if d2 < best[0]:
            best = (d2, i, t)
    d2, i, t = best
    a, b = pts[i], pts[i + 1]
    ab = b - a
    q = a + ab * t
    tn = ab / max(np.linalg.norm(ab), 1e-12)
    nl = np.array([-tn[1], tn[0]])
    lat = float(np.dot(p - q, nl))         # + = RIGHT of travel (image / game coords, y down)
    return s[i] + (s[i + 1] - s[i]) * t, lat, q


def wp_fraction(spec, idx):
    """Fraction of the hand-read line (by length along the waypoints) at waypoint idx: unambiguous on
    shared asphalt, unlike a nearest-point projection of the waypoint itself."""
    w = np.array(spec["line_px"], float)
    c = arclen(w)
    return float(c[int(idx)] / c[-1])


def main():
    mp, png, out_dir = sys.argv[1], sys.argv[2], sys.argv[3]
    dbg = sys.argv[4] if len(sys.argv) > 4 else None
    spec = json.load(open(mp))
    img, masks = load_masks(png)
    ref, colours = snap_line(spec["line_px"], masks, int(spec.get("snap_search_px", 12)), int(spec.get("line_smooth", 9)))
    if spec["scale"].get("m_per_px") is None:
        # no readable object of known size: scale from a documented road-width prior over the median
        # scanned edge-to-edge width of the asphalt (LOW confidence, stated in the layout file)
        dl0, dr0 = scan_edges(ref, masks, int(spec.get("edge_search_px", 120)))
        w0 = dl0 + dr0
        w_med = float(np.nanmedian(w0))
        spec["scale"]["m_per_px"] = round(float(spec["scale"]["width_prior_m"]) / w_med, 4)
        spec["scale"]["basis"] += " (median scanned width %.1f px)" % w_med
    mpp = float(spec["scale"]["m_per_px"])
    k = float(spec.get("race_scale_k", RACE_SCALE_K))
    f = mpp * k            # game metres per pixel
    if "road_px" in spec:
        # hand-read road centreline + width (maps without readable edge paint)
        rp = np.array(spec["road_px"], float)
        cen = resample(catmull(rp[:, :2], 10), 4.0)
        s_r = arclen(rp[:, :2])
        s_c = arclen(cen)
        w_px = np.interp(s_c / s_c[-1] * s_r[-1], s_r, rp[:, 2])
    else:
        max_px = int(spec.get("edge_search_px", 120))
        if spec.get("edge_mode") == "curvature_offset":
            # stylised maps without readable road edges (Warsaw): the line runs wall_gap_px from the
            # OUTER wall in every bend (briefing: rear bumper barely touching the wall), so the road
            # centre sits towards the inside of the bend; on straights the road is centred on the line
            nominal = float(spec["nominal_width_px"])
            gap = float(spec.get("wall_gap_px", 20))
            tan_, nrm_ = normals(smooth(ref, 25))
            dt = np.gradient(tan_, axis=0)
            curv = (tan_[:, 0] * dt[:, 1] - tan_[:, 1] * dt[:, 0]) / 4.0     # 1/px, + = turning towards +normal (right)
            radius = 1.0 / np.maximum(np.abs(curv), 1e-6)
            blend = np.clip((spec.get("straight_radius_px", 900.0) - radius) / (spec.get("straight_radius_px", 900.0) - spec.get("bend_radius_px", 400.0)), 0, 1)
            blend = smooth(smooth(blend, 61), 61)
            shift = blend * (nominal / 2.0 - gap)
            sgn = np.tanh(smooth(curv, 61) * 3000.0)
            dl = nominal / 2.0 + sgn * shift     # +normal side grows when the bend turns that way
            dr = nominal / 2.0 - sgn * shift
            dl = smooth(dl, 21); dr = smooth(dr, 21)
            _, nrm = normals(ref)
            cen = ref + nrm * ((dl - dr) / 2.0)[:, None]
            w_px = dl + dr
            cen = resample(smooth(cen, 11), 4.0)
            s_ref = arclen(ref); s_c = arclen(cen)
            w_px = np.interp(s_c / s_c[-1] * s_ref[-1], s_ref, w_px)
        else:
            if spec.get("edge_mode", "asphalt") == "asphalt":
                dl, dr = scan_edges_asphalt(ref, masks, img, max_px, float(spec.get("asphalt_tol", 34)))
            else:
                dl, dr = scan_edges(ref, masks, max_px)
            default_half = float(spec.get("default_half_px", 25))
            nominal = float(spec.get("nominal_width_px", 2 * default_half))
            # plausibility: the measured width must stay within 0.75-1.30 x the map's measured nominal
            # width and each side must leave the line inside the road; implausible samples are dropped
            # and interpolated from their neighbours (kerb dashes, labels, smoke, icons)
            wsum = dl + dr
            bad = np.isnan(wsum) | (wsum < 0.75 * nominal) | (wsum > 1.30 * nominal) | (dl < 0.12 * nominal) | (dr < 0.12 * nominal)
            dl[bad] = np.nan
            dr[bad] = np.nan
            dl = fill_nan(dl, default_half)
            dr = fill_nan(dr, default_half)
            mw = int(spec.get("edge_median", 41))
            dl = smooth(median(dl, mw), 21)
            dr = smooth(median(dr, mw), 21)
            if spec.get("edge_from_oz"):
                # Arenas whose floor beyond the walls has the road's own colour (Ferropolis): the colour
                # scan cannot see the concrete walls. The official Outer Zone box is drawn AT the wall
                # ("rear bumper close to the wall"), so inside each OZ window the edge on the zone's side
                # is put at the box (+ box_inset_m). The side is the OUTER side of the reference line's
                # bend where it is clearly curved (radius < oz_side_radius_m), else the side as read.
                # The scanned road width is kept: the band moves so its OZ-side edge sits at the box.
                s_ref = arclen(ref)
                tan_r, nrm_r = normals(ref)
                inset_px = float(spec.get("box_inset_m", 0.5)) / mpp
                r_lim_px = float(spec.get("oz_side_radius_m", 60.0)) / mpp
                for z in spec["zones"]:
                    if not z["id"].startswith("OZ"):
                        continue
                    sb, lb, _ = project(ref, s_ref, np.array(z["px"], float))
                    i0 = int(np.clip(np.searchsorted(s_ref, sb), 1, len(ref) - 2))
                    span = max(2, int(round(12.0 / mpp / 4.0)))     # +-12 m of map, 4 px samples
                    ia, ib = max(0, i0 - span), min(len(ref) - 1, i0 + span)
                    turn = float(np.arctan2(tan_r[ia][0] * tan_r[ib][1] - tan_r[ia][1] * tan_r[ib][0], np.dot(tan_r[ia], tan_r[ib])))
                    chord = float(s_ref[ib] - s_ref[ia])
                    radius_px = chord / abs(turn) if abs(turn) > 1e-6 else 1e9
                    if z.get("side") in ("RIGHT", "LEFT"):
                        side = 1.0 if z["side"] == "RIGHT" else -1.0
                        z["side_basis"] = "hand-read from the map (box at the wall)"
                    else:
                        side = (-1.0 if turn > 0 else 1.0) if radius_px < r_lim_px else (1.0 if lb >= 0 else -1.0)
                        z["side"] = "RIGHT" if side > 0 else "LEFT"
                        z["side_basis"] = ("outer side of the reference line's bend (R %.0f m)" % (radius_px * mpp)) if radius_px < r_lim_px else "as read (box vs line)"
                    e = max(lb * side, 0.0) + inset_px
                    half_len = (float(z.get("len_px", 0)) or float(spec.get("default_oz_len_m", 12.0)) / mpp) / 2.0
                    taper = float(spec.get("oz_edge_taper_m", 30.0)) / mpp
                    for i in range(len(ref)):
                        dist = abs(s_ref[i] - sb)
                        if dist > half_len + taper:
                            continue
                        wgt = 1.0 if dist <= half_len else 0.5 * (1 + np.cos(np.pi * (dist - half_len) / taper))
                        w_i = dl[i] + dr[i]          # keep the scanned width, move the band
                        if side > 0:
                            new_r = (1 - wgt) * dl[i] + wgt * e
                            dl[i], dr[i] = new_r, w_i - new_r
                        else:
                            new_l = (1 - wgt) * dr[i] + wgt * e
                            dr[i], dl[i] = new_l, w_i - new_l
            for ov in spec.get("edge_overrides", []):
                # {"from_px":[x,y],"to_px":[x,y],"left_px":..,"right_px":..}  (left/right of travel)
                s_ref = arclen(ref)
                a0, _, _ = project(ref, s_ref, np.array(ov["from_px"], float))
                b0, _, _ = project(ref, s_ref, np.array(ov["to_px"], float), a0)
                sel = (s_ref >= a0) & (s_ref <= b0)
                if "left_px" in ov:
                    dl[sel] = ov["left_px"]
                if "right_px" in ov:
                    dr[sel] = ov["right_px"]
            dl = smooth(dl, 9)
            dr = smooth(dr, 9)
            _, nrm = normals(ref)
            cen = ref + nrm * ((dl - dr) / 2.0)[:, None]
            w_px = dl + dr
            cen = smooth(cen, 11)
            cen = resample(cen, 4.0)
            s_ref = arclen(ref)
            s_c = arclen(cen)
            w_px = np.interp(s_c / s_c[-1] * s_ref[-1], s_ref, w_px)

    # official start / finish on the road centreline; route = start-18 m .. finish+30 m
    s_c = arclen(cen)
    def cen_window(h, half_px=300.0):
        if "wp" not in h:
            return -1e9, 1e9
        c = wp_fraction(spec, h["wp"]) * s_c[-1]
        return c - half_px, c + half_px
    w_lo, w_hi = cen_window(spec.get("start_hint", {}))
    s0, _, _ = project(cen, s_c, np.array(spec["start_px"], float), w_lo, w_hi)
    w_lo, w_hi = cen_window(spec.get("finish_hint", {}))
    s1, _, _ = project(cen, s_c, np.array(spec["finish_px"], float), max(s0 + 20, w_lo), w_hi)
    def at(s):
        if s <= 0:
            t = cen[1] - cen[0]
            return cen[0] + t / np.linalg.norm(t) * s
        if s >= s_c[-1]:
            t = cen[-1] - cen[-2]
            return cen[-1] + t / np.linalg.norm(t) * (s - s_c[-1])
        i = int(np.searchsorted(s_c, s) - 1)
        i = max(0, min(i, len(cen) - 2))
        t = (s - s_c[i]) / max(s_c[i + 1] - s_c[i], 1e-9)
        return cen[i] + (cen[i + 1] - cen[i]) * t

    def w_at(s):
        return float(np.interp(min(max(s, 0), s_c[-1]), s_c, w_px))

    def knots_for(fk):
        a_, b_ = s0 - OPEN_START_M / fk, s1 + OPEN_FINISH_M / fk
        n_ = max(4, int(round((b_ - a_) * fk / KNOT_SPACING_M)) + 1)
        ks = np.linspace(a_, b_, n_)
        kp = np.array([at(s) for s in ks])
        ws, cl = [], []
        for i, s in enumerate(ks):
            w = w_at(s) * fk
            wc = min(max(w, WIDTH_MIN_M), WIDTH_MAX_M)
            if abs(wc - w) > 0.05:
                cl.append({"knot": i, "read_m": round(w, 2), "used_m": round(wc, 2)})
            ws.append(round(wc, 2))
        return a_, b_, kp, ws, cl

    def dna_radius_failures(kp_m, ws):
        # same test as track_dna.gd (_validate_open): Catmull-Rom x12 through the knots, radius through
        # samples i-2, i, i+2, needs >= max(16 m, half width + 2 m). Returns the failing knot indices.
        pts = catmull(kp_m, 12)
        hw = np.interp(np.linspace(0, len(ws) - 1, len(pts)), np.arange(len(ws)), ws) / 2.0
        bad = set()
        worst = 1e9
        for i in range(2, len(pts) - 2):
            A, B, C = pts[i - 2], pts[i], pts[i + 2]
            cr = abs((B - A)[0] * (C - A)[1] - (B - A)[1] * (C - A)[0])
            if cr > 1e-5:
                r = np.linalg.norm(A - B) * np.linalg.norm(B - C) * np.linalg.norm(C - A) / (2 * cr)
                need = max(16.0, hw[i] + 2.0) * 1.03
                worst = min(worst, r / need)
                if r < need:
                    bad.add(i // 12)
        return sorted(bad), worst

    # race scale k = 1.15 (game cars are drawn x1.15). Bends tighter than the production DNA minimum
    # radius are EASED locally (knot smoothing around the failing knots only); the largest knot move
    # is reported in the layout ("tight_bend_easing") - the rest of the geometry is untouched.
    k_note = "k = %.2f (race car scale)" % k

    def min_spacing(km_):
        return float(np.min(np.linalg.norm(np.diff(km_, axis=0), axis=1)))

    def respaced(km_):
        # same number of knots, equal spacing along the eased curve (shape kept, only slides along it)
        dense = catmull(km_, 12)
        sd = arclen(dense)
        tgt = np.linspace(0.0, sd[-1], len(km_))
        return np.stack([np.interp(tgt, sd, dense[:, 0]), np.interp(tgt, sd, dense[:, 1])], axis=1)

    def eased(fk):
        a_, b_, kp, ws, cl = knots_for(fk)
        km_ = kp * fk
        orig_ = km_.copy()
        orig_dense = catmull(orig_, 12)
        it_ = 0
        for it_ in range(12):
            bad_, _ = dna_radius_failures(km_, ws)
            if not bad_ and min_spacing(km_) >= 8.05:
                break
            for kk in bad_:
                for j in range(max(1, kk - 1), min(len(km_) - 1, kk + 3)):
                    km_[j] = 0.5 * km_[j] + 0.25 * (km_[j - 1] + km_[j + 1])
            if min_spacing(km_) < 8.05:
                # production DNA needs knots >= 8 m apart (track_dna.gd); smoothing pulls knots together
                km_ = respaced(km_)
        # geometry change = how far each eased knot lies from the un-eased centreline (sliding along it
        # is not a change of the road)
        mv = np.array([float(np.min(np.linalg.norm(orig_dense - q, axis=1))) for q in km_])
        if spec.get("easing_keeps_outer_edge"):
            # easing pulls a hairpin's centre inwards; where the official line hugs the OUTER wall the
            # road is widened by twice the move so the outer edge stays where the map draws it (the
            # extra width goes into the infield; DNA widths are symmetric)
            ws = [round(min(WIDTH_MAX_M, float(w) + 2.0 * float(m_)), 2) if m_ > 0.3 else w for w, m_ in zip(ws, mv)]
        bad_, worst_ = dna_radius_failures(km_, ws)
        if min_spacing(km_) < 8.0:
            bad_ = list(bad_) + [-1]
        return a_, b_, km_, ws, cl, mv, bad_, it_

    # a hairpin that easing cannot open within MAX_EASE_M is a scale question: k is raised in 5 % steps
    # (the scale estimate itself is +/-15-25 %) until the production DNA radius rule holds
    MAX_EASE_M = float(spec.get("max_ease_m", 3.0))   # per map; documented in the layout when raised
    for _ in range(20):
        a, b, km, widths_m, clamped, moved, bad, it = eased(f)
        if os.environ.get("DIGI_DEBUG"):
            big = [(int(i), round(float(moved[i]), 1), [round(float(v), 0) for v in km[i] / f]) for i in np.argsort(-moved)[:6]]
            print("k %.3f bad %s max_move %.2f top %s" % (k, bad, float(moved.max()), big))
        if not bad and float(moved.max()) <= MAX_EASE_M:
            break
        k *= 1.05
        f = mpp * k
        k_note = "k raised to %.3f: the tightest official bend is below the production DNA minimum radius at k = 1.15" % k
    easing = {"knots_moved": int((moved > 0.05).sum()), "max_move_m": round(float(moved.max()), 2),
              "iterations": it, "dna_radius_ok": not bad, "max_allowed_m": MAX_EASE_M}
    knots_px = km / f
    origin = knots_px[0].copy()

    def to_m(p):
        return [round(float((p[0] - origin[0]) * f), 3), round(float((p[1] - origin[1]) * f), 3)]

    track = {
        "schema_version": 1,
        "id": spec["track_id"],
        "name": spec["track_name"],
        "closed": False,
        "topology": "open",
        "width_m": round(float(np.median(widths_m)), 2),
        "widths_m": widths_m,
        "control_points": [to_m(p) for p in knots_px],
        "start_index": 0,
        "theme": "night",
        "seed": int(spec.get("seed", 164)),
        "road_style": "road",
        "nti_reference": {"layout": spec["track_id"] + ".layout.json", "ref_id": spec["ref_id"],
                          "note": "Reference LAB track (#164). Official map digitised, dimensions APPROXIMATE."},
    }

    # reference line (game metres) + colour runs over its own arc length
    ref_m = np.array([to_m(p) for p in ref])
    s_ref_m = arclen(ref_m)
    runs = []
    for i, c in enumerate(colours):
        if runs and runs[-1]["colour"] == c:
            runs[-1]["to_m"] = round(float(s_ref_m[i]), 2)
        else:
            runs.append({"colour": c, "from_m": round(float(s_ref_m[i]), 2), "to_m": round(float(s_ref_m[i]), 2)})
    ref_pts = [[round(float(x), 2), round(float(y), 2)] for x, y in resample(ref_m, 2.0)]

    # route in game metres (dense) for ordered projections
    route_px = np.array([at(s) for s in np.linspace(a, b, int((b - a) / 2) + 2)])
    route_m = np.array([to_m(p) for p in route_px])
    s_route = arclen(route_m)
    hw_route = np.interp(np.linspace(0, len(widths_m) - 1, len(route_m)), np.arange(len(widths_m)), widths_m) / 2.0
    zones = []
    s_prev = -1e9
    for z in spec["zones"]:
        p = np.array(to_m(np.array(z["px"], float)))
        lo, hi = -1e9, 1e9
        if "wp" in z:
            sw = (wp_fraction(spec, z["wp"]) * s_c[-1] - a) * f
            lo, hi = sw - 60.0, sw + 60.0
        s, lat, q = project(route_m, s_route, p, max(s_prev - 2.0, lo), hi)
        if z.get("side"):
            lat = abs(lat) if z["side"] == "RIGHT" else -abs(lat)
        # Lateral policy: the map gives the zone's SIDE and station reliably, its exact offset only
        # roughly (marker boxes are drawn over the edge). OZ = band against the outer edge, IZ = clip
        # point just inside the inner edge (or the briefing's stated distance), TG = as read, clamped.
        hw = float(np.interp(s, s_route, hw_route))
        lat_read = lat
        sign = 1.0 if lat >= 0 else -1.0
        kind = z["id"][:2]
        if kind == "OZ":
            lat = sign * (hw - float(z.get("edge_inset_m", 1.0)) * k)
        elif kind == "IZ":
            lat = sign * (hw - float(z.get("edge_inset_m", 0.75)) * k)
        else:
            lat = sign * min(abs(lat), hw - 0.5)
        zone = {"id": z["id"], "kind": z["id"][:2], "order": len(zones) + 1,
                "station_m": round(s, 2), "lateral_m": round(lat, 2), "lateral_read_m": round(lat_read, 2),
                "side": "RIGHT" if lat > 0 else "LEFT",
                "side_basis": z.get("side_basis", "hand-read from the map" if z.get("side") else "as read (box position vs road centre)"),
                "position_m": [round(float(p[0]), 2), round(float(p[1]), 2)],
                "length_m": round(float(z.get("len_px", 0)) * f, 2) if z.get("len_px") else float(spec.get("default_oz_len_m", 12.0)) if z["id"].startswith("OZ") else 0.0,
                "radius_m": float(z.get("radius_m", 1.5 if z["id"].startswith("IZ") else 2.0 if z["id"].startswith("TG") else 0.0)),
                "anchor": z.get("anchor", ""), "anchor_point": z.get("anchor_point", ""),
                "length_estimated": not bool(z.get("len_px")),
                "instruction": z.get("instruction", "")}
        zones.append(zone)
        s_prev = s
    marks = {}
    s_prev = -1e9
    for key in ("start_px", "scoring_start_px", "finish_px"):
        p = np.array(to_m(np.array(spec[key], float)))
        lo, hi = s_prev, 1e9
        h = spec.get(key.replace("_px", "_hint"), {})
        if "wp" in h:
            sw = (wp_fraction(spec, h["wp"]) * s_c[-1] - a) * f
            lo, hi = max(lo, sw - 60.0), sw + 60.0
        s, lat, q = project(route_m, s_route, p, lo, hi)
        marks[key.replace("_px", "")] = {"station_m": round(s, 2), "position_m": [round(float(q[0]), 2), round(float(q[1]), 2)]}
        s_prev = s

    # an ESTIMATED zone length must not run past the official finish line (the box itself sits before it);
    # 2 m margin: the in-game finish line is the production finish sample (track spacing ~2 m)
    fin = float(marks.get("finish", {}).get("station_m", 1e9))
    for zone in zones:
        if zone["kind"] == "OZ" and zone["length_estimated"] and zone["station_m"] + zone["length_m"] / 2.0 > fin - 2.0:
            zone["length_m"] = round(max(3.0, 2.0 * (fin - 2.0 - zone["station_m"])), 2)
            zone["length_clipped_at_finish"] = True

    layout = {
        "schema": "nitro.reference_layout/1",
        "ref_id": spec["ref_id"], "track_id": spec["track_id"], "name": spec["track_name"],
        "round": spec["round"], "country": spec["country"],
        "source": spec["source"],
        "scale": {"m_per_px": mpp, "race_scale_k": round(k, 4), "race_scale_note": k_note, "game_m_per_px": round(f, 5),
                  "basis": spec["scale"]["basis"], "uncertainty": spec["scale"]["uncertainty"],
                  "status": "APPROXIMATE - estimated from the official map, not surveyed; no 1:1 claim"},
        "width_clamps": clamped,
        "tight_bend_easing": easing,
        "direction": "as drawn on the official map (start -> finish)",
        "marks": marks,
        "zone_order": [z["id"] for z in spec["zones"]],
        "zones": zones,
        "reference_line": {"points_m": ref_pts, "length_m": round(float(s_ref_m[-1]), 2),
                           "accel_decel": runs,
                           "legend": {"GREEN": "accelerate or at least maintain speed", "ORANGE": "partial throttle / minor speed adjustment, no heavy brake", "RED": "deceleration allowed (handbrake, footbrake, excess angle)", "UNKNOWN": "colour not readable on the map"}},
        "shared_asphalt": spec.get("shared_asphalt", []),
        "notes": spec.get("notes", []),
        "briefing": spec.get("briefing", {}),
        "digitiser": "tools/track_intel/reference/digitise_reference.py",
        "map_input": os.path.basename(mp),
    }
    os.makedirs(out_dir, exist_ok=True)
    base = os.path.join(out_dir, spec["file_stem"])
    json.dump(track, open(base + ".json", "w"), indent=1)
    json.dump(layout, open(base + ".layout.json", "w"), indent=1)
    print("%s knots=%d length=%.0fm ref=%.0fm zones=%d clamps=%d" % (spec["ref_id"], len(knots_px), s_route[-1], s_ref_m[-1], len(zones), len(clamped)))
    if dbg:
        os.makedirs(dbg, exist_ok=True)
        im = Image.fromarray((img * 0.55).astype(np.uint8))
        d = ImageDraw.Draw(im)
        # road edges from knots (dense)
        cen_d = catmull(knots_px, 12)
        t, nrm = normals(cen_d)
        wd = np.interp(np.linspace(0, len(widths_m) - 1, len(cen_d)), np.arange(len(widths_m)), widths_m) / f / 2
        left = cen_d + nrm * wd[:, None]
        right = cen_d - nrm * wd[:, None]
        d.line([tuple(p) for p in left], fill=(80, 160, 255), width=2)
        d.line([tuple(p) for p in right], fill=(80, 160, 255), width=2)
        d.line([tuple(p) for p in cen_d], fill=(200, 200, 200), width=1)
        colmap = {"GREEN": (0, 255, 0), "ORANGE": (255, 160, 0), "RED": (255, 40, 40), "UNKNOWN": (255, 0, 255)}
        for i in range(len(ref) - 1):
            d.line([tuple(ref[i]), tuple(ref[i + 1])], fill=colmap[colours[i]], width=3)
        for z in spec["zones"]:
            x, y = z["px"]
            d.rectangle([x - 6, y - 6, x + 6, y + 6], outline=(255, 255, 0), width=2)
            d.text((x + 8, y - 8), z["id"], fill=(255, 255, 0))
        for key, col in (("start_px", (255, 255, 255)), ("scoring_start_px", (0, 255, 255)), ("finish_px", (255, 0, 255))):
            x, y = spec[key]
            d.ellipse([x - 7, y - 7, x + 7, y + 7], outline=col, width=3)
        for p in knots_px:
            d.ellipse([p[0] - 2, p[1] - 2, p[0] + 2, p[1] + 2], fill=(255, 255, 255))
        im.save(os.path.join(dbg, spec["ref_id"] + "_overlay.png"))


if __name__ == "__main__":
    main()
