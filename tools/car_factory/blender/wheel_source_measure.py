"""Nitro Wheelz Wheel Factory 2.0: measure the owner's high-poly wheel reference.

The 1.5M-triangle source (A86_WORKSHOP_INPUTS/wheel_highpoly_source.glb) is a
single fused AI mesh (tyre + rim + face, one material, 4K PBR textures). It is
NOT used as runtime geometry. This tool measures it so the parametric builder
(wheel_factory2.py) can rebuild a clean, symmetric, periodic wheel from numbers:

  * tyre vs rim separation by the metallic texture (tyre ~0, rim ~1), not by
    loose parts (the mesh is one connected component);
  * hub centre from a least-squares circle through the outer tread, midplane
    from the two sidewall halves (the AI mesh is offset ~3 mm in source units);
  * tyre cross-section: per 5-degree sector, the outer contour of the tyre
    shell in polar coordinates around the cross-section centre; sectors are
    ranked by RMS deviation from the median and only the cleanest third is
    kept (the sidewall wobbles once per revolution and has a V-shaped
    distortion near +90 degrees); the +X half (owner: front side is the
    reference, the generated rear is imperfect) is mirrored;
  * circumferential groove position / width / depth from the crown notch;
  * rim bead seat, flange top, dish depth; spoke count and phase by FFT of
    the angular occupancy of the face band; lug count and bolt-circle radius;
  * clean-spoke selection (per-spoke width / crown deviation from the median).

The source is never modified. Output: tools/car_factory/data/wheel_source_profile.json
and docs/car_factory/wheel_factory_v2/source_measurements.png.

Run (bpy 5.3.0 venv or Blender 5.3):
  .venv/bin/python tools/car_factory/blender/wheel_source_measure.py -- \
      --src "$A86_WORKSHOP_ASSETS/wheel_highpoly_source.glb"
"""
import argparse
import hashlib
import json
import math
import os
import sys

import numpy as np

EXPECTED_SHA256 = "4908bfc586e945e3043779e7ca1518841f1241b0b7d0bf386ea66948227d7089"
REPO = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for block in iter(lambda: fh.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def load_glb_arrays(path):
    """World-space vertices, triangles, per-corner UVs and the three textures
    (via Blender's glTF importer, which applies the node rotation)."""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    obj = next(o for o in bpy.context.scene.objects if o.type == 'MESH')
    me = obj.data
    n = len(me.vertices)
    co = np.zeros(n * 3)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    W = np.array(obj.matrix_world)
    V = co @ W[:3, :3].T + W[:3, 3]
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    tv = np.zeros(nt * 3, np.int64)
    me.loop_triangles.foreach_get("vertices", tv)
    tl = np.zeros(nt * 3, np.int64)
    me.loop_triangles.foreach_get("loops", tl)
    uv = np.zeros(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    imgs = {}
    for img in bpy.data.images:
        if img.size[0] == 0:
            continue
        w, h = img.size
        px = np.zeros(w * h * 4, np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(h, w, 4)[::-1]       # Blender pixels start bottom-left
        name = img.name.lower()
        key = "normal" if "normal" in name else ("mr" if "metallic" in name or "rough" in name else "albedo")
        imgs[key] = px
    return V, tv.reshape(-1, 3), uv[tl].reshape(-1, 3, 2), imgs, {"vertices": n, "triangles": nt}


def sample(img, uv):
    h, w = img.shape[:2]
    px = np.clip((uv[:, 0] * w).astype(int), 0, w - 1)
    py = np.clip(((1.0 - uv[:, 1]) * h).astype(int), 0, h - 1)
    return img[py, px]


def circle_fit(y, z):
    A = np.c_[2 * y, 2 * z, np.ones(len(y))]
    b = y ** 2 + z ** 2
    c, *_ = np.linalg.lstsq(A, b, rcond=None)
    return c[0], c[1], math.sqrt(c[2] + c[0] ** 2 + c[1] ** 2)


def douglas_peucker(pts, eps):
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    ab = b - a
    L = max(float(np.hypot(*ab)), 1e-12)
    q = pts - a
    d = np.abs(ab[0] * q[:, 1] - ab[1] * q[:, 0]) / L
    i = int(np.argmax(d))
    if d[i] > eps:
        return np.vstack([douglas_peucker(pts[:i + 1], eps)[:-1], douglas_peucker(pts[i:], eps)])
    return np.vstack([a, b])


def measure(src):
    V, T, TUV, imgs, counts = load_glb_arrays(src)
    out = {"source_counts": counts}
    C = V[T].mean(1)
    tuv = TUV.mean(1)
    metal = sample(imgs["mr"], tuv)[:, 2]
    rough = sample(imgs["mr"], tuv)[:, 1]
    alb = sample(imgs["albedo"], tuv)[:, :3]
    rim_t = metal > 0.5
    tyre_t = metal < 0.3
    out["separation"] = {"method": "metallic texture: tyre < 0.3, rim > 0.5",
                         "tyre_triangles": int(tyre_t.sum()), "rim_triangles": int(rim_t.sum()),
                         "tyre_roughness_median": float(np.median(rough[tyre_t])),
                         "rim_roughness_median": float(np.median(rough[rim_t]))}
    # --- axle and centre: axle = the thin bounding-box axis (X after import)
    ext = V.max(0) - V.min(0)
    out["bounds_source_units"] = {"min": V.min(0).round(5).tolist(), "max": V.max(0).round(5).tolist()}
    y, z = V[:, 1], V[:, 2]
    cy0, cz0 = (y.max() + y.min()) / 2, (z.max() + z.min()) / 2
    r0 = np.hypot(y - cy0, z - cz0)
    sel = r0 > np.percentile(r0, 97)
    cy, cz, R_fit = circle_fit(y[sel], z[sel])
    r = np.hypot(y - cy, z - cz)
    th = np.degrees(np.arctan2(z - cz, y - cy))
    nb = 360
    bins = ((th + 180) / 360 * nb).astype(int) % nb
    rmax = np.zeros(nb)
    np.maximum.at(rmax, bins, r)
    out["centre"] = {"axle_axis": "X (thin bounding-box axis, %.4f vs %.4f / %.4f)" % tuple(ext),
                     "y": float(cy), "z": float(cz), "outer_circle_fit_radius": float(R_fit),
                     "outer_radius_per_degree": {"min": float(rmax.min()), "max": float(rmax.max()),
                                                 "std": float(rmax.std())}}
    # --- tyre contour per angular sector
    tv = np.unique(T[tyre_t].ravel())
    P = V[tv]
    px_ = P[:, 0]
    pr = np.hypot(P[:, 1] - cy, P[:, 2] - cz)
    pth = np.degrees(np.arctan2(P[:, 2] - cz, P[:, 1] - cy))
    # midplane from the two sidewalls (max |x| per side among the upper sidewall)
    upper = pr > 0.50 * R_fit / 0.584 * 0.584
    x_pos, x_neg = float(px_[upper].max()), float(px_[upper].min())
    mid = (x_pos + x_neg) / 2
    out["midplane_x"] = mid
    xs = px_ - mid
    r_c = 0.88 * R_fit
    phi = np.degrees(np.arctan2(pr - r_c, xs))
    rho = np.hypot(xs, pr - r_c)
    nsec, nphi = 72, 720
    isec = ((pth + 180) / 360 * nsec).astype(int) % nsec
    iphi = ((phi + 180) / 360 * nphi).astype(int) % nphi
    tmp = np.full(nsec * nphi, np.nan)
    order = np.argsort(rho)
    tmp[(isec * nphi + iphi)[order]] = rho[order]
    cont = tmp.reshape(nsec, nphi)
    with np.errstate(all="ignore"):
        med = np.nanmedian(cont, 0)
        dev = np.sqrt(np.nanmean((cont - med) ** 2, 1))
    keep = np.argsort(dev)[: nsec // 3]
    with np.errstate(all="ignore"):
        prof = np.nanmedian(cont[keep], 0)
    phis = (np.arange(nphi) + 0.5) / nphi * 360 - 180
    cx = prof * np.cos(np.radians(phis))
    cr = r_c + prof * np.sin(np.radians(phis))
    ok = ~np.isnan(cx) & (phis > -89) & (phis <= 90)
    half = np.c_[cx[ok], cr[ok]]
    half = half[np.argsort(phis[ok])]          # bead (low phi) -> crown centre (phi = 90)
    out["tyre_sectors"] = {"count": nsec, "kept": sorted(int(k) * 5 - 180 for k in keep),
                           "rms_deviation_source_units": [round(float(d), 5) for d in dev]}
    # --- crown and circumferential groove
    crown = half[half[:, 1] > half[:, 1].max() - 0.02]
    r_crown = float(np.median(crown[crown[:, 0] < 0.03][:, 1]))
    top = pr > r_crown - 0.03
    nxb, ntb = 160, 1024
    ixb = np.clip(((xs[top] + 0.16) / 0.32 * nxb).astype(int), 0, nxb - 1)
    itb = ((pth[top] + 180) / 360 * ntb).astype(int) % ntb
    cm = np.full(nxb * ntb, np.nan)
    o2 = np.argsort(pr[top])
    cm[(ixb * ntb + itb)[o2]] = pr[top][o2]
    with np.errstate(all="ignore"):
        crown_x = np.nanmedian(cm.reshape(nxb, ntb), 1)
    xb = (np.arange(nxb) + 0.5) / nxb * 0.32 - 0.16
    r_crown = float(np.nanmedian(crown_x[np.abs(xb) < 0.05]))
    g_depths, g_edges = [], []
    for sgn in (1, -1):
        sl = (sgn * xb > 0.03) & (sgn * xb < 0.14) & ~np.isnan(crown_x)
        xx, rr2 = sgn * xb[sl], crown_x[sl]
        dip = rr2 < r_crown - 0.004
        g_depths.append(float(r_crown - rr2.min()))
        g_edges.append((float(xx[dip].min()), float(xx[dip].max())))
    g_depth = float(np.mean(g_depths))
    g_x = float(np.mean([(a + b) / 2 for a, b in g_edges]))
    g_w = float(np.mean([b - a for a, b in g_edges])) + 0.32 / nxb
    out["crown_median_radius_by_x"] = [[round(float(a), 4), round(float(b), 5)] for a, b in zip(xb, crown_x)
                                       if not math.isnan(b)]
    # drop the notch from the base profile (the builder adds clean grooves)
    base = half[~((half[:, 0] > g_x - g_w) & (half[:, 0] < g_x + g_w * 1.4) & (half[:, 1] < r_crown - 0.002))]
    # --- rim: bead seat, flange top, outer lip and dish
    rv = np.unique(T[rim_t].ravel())
    Q = V[rv]
    qx = Q[:, 0] - mid
    qr = np.hypot(Q[:, 1] - cy, Q[:, 2] - cz)
    qth = np.degrees(np.arctan2(Q[:, 2] - cz, Q[:, 1] - cy))
    flange_x = float(np.percentile(np.abs(qx), 99.9))
    seat_zone = (np.abs(qx) > 0.75 * flange_x) & (np.abs(qx) < 0.93 * flange_x)
    r_seat = float(np.percentile(qr[seat_zone], 98))
    flange_zone = np.abs(qx) > 0.95 * flange_x
    r_flange_top = float(np.percentile(qr[flange_zone], 99.5))
    # tyre / flange contact: bottom of the tyre contour
    bead = base[np.argmin(base[:, 1])]
    # sidewall bulge (max x above the rim protector) and protector
    side = base[base[:, 1] > r_flange_top + 0.035]
    x_bulge = float(side[:, 0].max())
    x_prot = float(base[:, 0].max())
    out["tyre_profile_source_units"] = {
        "half_profile_xr": [[round(float(a), 5), round(float(b), 5)] for a, b in douglas_peucker(base, 0.0006)],
        "crown_radius": r_crown, "sidewall_bulge_half_width": x_bulge, "protector_half_width": x_prot,
        "bead_contact": [float(bead[0]), float(bead[1])],
        "groove": {"centre_x": g_x, "width": g_w, "depth": g_depth},
    }
    out["rim_source_units"] = {"bead_seat_radius": r_seat, "flange_top_radius": r_flange_top,
                               "flange_outer_half_width": flange_x}
    # --- face: spoke count / phase, lug circle
    face = rim_t & (C[:, 0] - mid > -0.02)
    fr = np.hypot(C[face, 1] - cy, C[face, 2] - cz)
    fth = np.arctan2(C[face, 2] - cz, C[face, 1] - cy)
    spokes = {}
    for rr in (0.55, 0.62, 0.70):           # fractions of the bead seat radius
        m = np.abs(fr - rr * r_seat) < 0.004
        hst, _ = np.histogram(fth[m], bins=720, range=(-math.pi, math.pi))
        occ = (hst > 0).astype(float)
        F = np.abs(np.fft.rfft(occ - occ.mean()))
        spokes["%.2f" % rr] = int(np.argmax(F[1:40]) + 1)
    n_spokes = max(set(spokes.values()), key=list(spokes.values()).count)
    m = np.abs(fr - 0.62 * r_seat) < 0.004
    hst, edges = np.histogram(fth[m], bins=720, range=(-math.pi, math.pi))
    centres = (edges[:-1] + edges[1:]) / 2
    # phase from explicit bin angles (bins start at -pi; a plain FFT would shift it by half a period)
    F = np.sum((hst > 0) * np.exp(-1j * n_spokes * centres))
    phase = math.degrees(-np.angle(F) / n_spokes) % (360.0 / n_spokes)
    # lug pockets: low-x pits in the hub band
    qy, qz = Q[:, 1] - cy, Q[:, 2] - cz
    lug = (qr > 0.24 * r_seat) & (qr < 0.40 * r_seat) & (qx > -0.015) & (qx < 0.015)
    lth = np.arctan2(qz[lug], qy[lug])
    hst, edges = np.histogram(lth, bins=360, range=(-math.pi, math.pi))
    centres = (edges[:-1] + edges[1:]) / 2
    Fl = [abs(np.sum((hst - hst.mean()) * np.exp(-1j * k * centres))) for k in range(3, 9)]
    n_lugs = int(np.argmax(Fl) + 3)
    lug_phase = math.degrees(-np.angle(np.sum(hst * np.exp(-1j * n_lugs * centres))) / n_lugs) % (360.0 / n_lugs)
    # each lug: centroid of the hole-wall points within +-25 degrees of its angle
    lug_rs = []
    for k in range(n_lugs):
        a0 = math.radians(lug_phase + 360.0 / n_lugs * k)
        dth = np.angle(np.exp(1j * (lth - a0)))
        mk = np.abs(dth) < math.radians(25)
        if mk.sum() > 20:
            lug_rs.append(float(np.hypot(qy[lug][mk].mean(), qz[lug][mk].mean())))
    lug_r = float(np.median(lug_rs)) if lug_rs else float("nan")
    # per-spoke cleanliness (width + crown deviation from the median spoke)
    nr, nt = 160, 1440
    fx = C[face, 0] - mid
    ir = np.clip((fr / r_seat * nr).astype(int), 0, nr - 1)
    it = ((np.degrees(fth) + 180) / 360 * nt).astype(int) % nt
    hmap = np.full(nr * nt, np.nan)
    o = np.argsort(fx)
    hmap[(ir * nt + it)[o]] = fx[o]
    hmap = hmap.reshape(nr, nt)
    tdeg = (np.arange(nt) + 0.5) / nt * 360 - 180
    rs = (np.arange(nr) + 0.5) / nr * r_seat
    widths, crowns = [], []
    for k in range(n_spokes):
        c = phase + 360.0 / n_spokes * k
        rel = ((tdeg - c + 180) % 360) - 180
        win = np.abs(rel) < 180.0 / n_spokes
        wk, ck = [], []
        for i in range(nr):
            hh = hmap[i, win]
            okk = ~np.isnan(hh) & (hh > 0.0)
            if okk.sum() == 0:
                wk.append(np.nan)
                ck.append(np.nan)
                continue
            rr_ = rel[win][okk]
            wk.append(math.radians(rr_.max() - rr_.min()) * rs[i])
            ck.append(float(np.nanmax(hh)))
        widths.append(wk)
        crowns.append(ck)
    Wd, Cr = np.array(widths), np.array(crowns)
    band = (rs > 0.45 * r_seat) & (rs < 0.80 * r_seat)
    with np.errstate(all="ignore"):
        mw, mc = np.nanmedian(Wd, 0), np.nanmedian(Cr, 0)
        sdev = [float(np.sqrt(np.nanmean((Wd[k, band] - mw[band]) ** 2)) +
                      np.sqrt(np.nanmean((Cr[k, band] - mc[band]) ** 2))) for k in range(n_spokes)]
    best = int(np.argmin(sdev))
    out["face_source_units"] = {
        "spoke_count_fft": spokes, "spoke_count": n_spokes, "spoke_phase_deg": phase,
        "spoke_deviation": [round(s, 5) for s in sdev], "cleanest_spoke": best,
        "cleanest_spoke_width_by_radius": [[round(float(rs[i]), 4), round(float(Wd[best, i]), 4)]
                                           for i in range(0, nr, 8) if not math.isnan(Wd[best, i])],
        "face_crown_x_median": float(np.nanmedian(Cr[best, band])),
        "lug_count": n_lugs, "lug_circle_radius": lug_r, "lug_phase_deg": lug_phase,
        "lug_radii": [round(v, 4) for v in lug_rs],
        "bore_radius": float(np.percentile(qr[(qr < 0.3 * r_seat) & (np.abs(qx) < 0.03)], 2)),
    }
    # --- tread: angular period of the slant grooves (diagonal slashes)
    tread = (pr > r_crown - 0.012) & (np.abs(xs) < g_x - g_w)
    tr = pr[tread]
    tt = np.radians(pth[tread])
    nb2 = 4096
    tb = ((tt + math.pi) / (2 * math.pi) * nb2).astype(int) % nb2
    low = np.zeros(nb2)
    np.add.at(low, tb, (tr < r_crown - 0.004).astype(float))
    Ft = np.abs(np.fft.rfft(low - low.mean()))
    out["tread_source"] = {"slant_groove_dominant_harmonic": int(np.argmax(Ft[8:120]) + 8),
                           "note": "slant grooves are irregular / partly broken in the source: "
                                   "rebuilt as a periodic pattern, not copied"}
    # --- physical interpretation (documented assumption, not a measurement)
    scale16 = 8 * 0.0254 / r_seat
    out["physical_estimate_if_16in"] = {
        "metres_per_source_unit": scale16,
        "section_width_mm": round(2 * x_bulge * scale16 * 1000, 1),
        "sidewall_height_mm": round((r_crown - r_seat) * scale16 * 1000, 1),
        "aspect_ratio": round((r_crown - r_seat) / (2 * x_bulge), 3),
        "overall_diameter_mm": round(2 * r_crown * scale16 * 1000, 1),
        "rim_width_in_between_flanges": round(2 * (bead[0]) * scale16 / 0.0254, 2),
        "flange_height_mm": round((r_flange_top - r_seat) * scale16 * 1000, 1),
        "lug_circle_diameter_mm": round(2 * lug_r * scale16 * 1000, 1),
    }
    # --- normalised profile for the builder: u = x / sidewall bulge half width,
    # v = (r - bead seat) / (crown - bead seat)
    H = r_crown - r_seat
    norm = [[round(float(a) / x_bulge, 5), round((float(b) - r_seat) / H, 5)]
            for a, b in douglas_peucker(base, 0.0006)]
    out["tyre_profile_normalised"] = {
        "u_is": "x / sidewall bulge half width", "v_is": "(r - bead seat radius) / (crown radius - bead seat radius)",
        "half_profile_uv_bead_to_crown": norm,
        "groove_u": g_x / x_bulge, "groove_width_u": g_w / x_bulge, "groove_depth_v": g_depth / H,
        "protector_u": x_prot / x_bulge,
    }
    return out, (half, base, cont, keep, phis, r_c, hmap, rs)


def diagnostic_png(path, meas, extra):
    from PIL import Image, ImageDraw
    half, base, cont, keep, phis, r_c, hmap, rs = extra
    W, H = 1500, 700
    img = Image.new("RGB", (W, H), (22, 22, 26))
    d = ImageDraw.Draw(img)

    def tx(x, r):
        return 40 + (x + 0.26) / 0.52 * 860, H - 60 - (r - 0.40) / 0.20 * 560
    for s in range(cont.shape[0]):
        col = (60, 150, 80) if s in keep else (140, 50, 50)
        c = cont[s]
        pts = [tx(c[i] * math.cos(math.radians(phis[i])), r_c + c[i] * math.sin(math.radians(phis[i])))
               for i in range(len(phis)) if not math.isnan(c[i])]
        for p in pts[::3]:
            d.point(p, fill=col)
    pl = meas["tyre_profile_source_units"]["half_profile_xr"]
    for sgn in (1, -1):
        pts = [tx(sgn * a, b) for a, b in pl]
        d.line(pts, fill=(255, 255, 255), width=2)
    d.text((40, 20), "Tyre cross-section: green = kept sectors, red = rejected, white = rebuilt symmetric profile "
                     "(+X half mirrored, groove removed)", fill=(230, 230, 230))
    # face height map
    hm = np.nan_to_num(hmap, nan=-0.05)
    hm = np.clip((hm + 0.03) / 0.10, 0, 1)
    im2 = Image.fromarray((hm[::-1] * 255).astype(np.uint8)).resize((520, 520))
    img.paste(im2.convert("RGB"), (950, 120))
    d.text((950, 90), "Face front height map h(r, theta) (r up, theta across)", fill=(230, 230, 230))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=os.path.join(os.environ.get("A86_WORKSHOP_ASSETS", ""), "wheel_highpoly_source.glb"))
    ap.add_argument("--out", default=os.path.join(REPO, "tools", "car_factory", "data", "wheel_source_profile.json"))
    ap.add_argument("--png", default=os.path.join(REPO, "docs", "car_factory", "wheel_factory_v2", "source_measurements.png"))
    args, _ = ap.parse_known_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])
    digest = sha256(args.src)
    if digest != EXPECTED_SHA256:
        raise SystemExit("SHA-256 mismatch for %s: %s (expected %s)" % (args.src, digest, EXPECTED_SHA256))
    meas, extra = measure(args.src)
    meas["source"] = {"file": os.path.basename(args.src), "sha256": digest, "bytes": os.path.getsize(args.src),
                      "note": "owner-provided AI reference (A86_WORKSHOP_INPUTS); not committed, not runtime geometry"}
    import bpy
    meas["tool"] = {"blender": bpy.app.version_string, "numpy": np.__version__}
    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as fh:
        json.dump(meas, fh, indent=1, sort_keys=True)
        fh.write("\n")
    diagnostic_png(args.png, meas, extra)
    print(json.dumps({k: meas[k] for k in ("centre", "midplane_x", "rim_source_units", "physical_estimate_if_16in")},
                     indent=1))
    f = meas["face_source_units"]
    print("spokes", f["spoke_count"], "phase %.2f" % f["spoke_phase_deg"], "cleanest", f["cleanest_spoke"],
          "dev", f["spoke_deviation"], "lugs", f["lug_count"], "lug r %.4f" % f["lug_circle_radius"])
    print("groove", meas["tyre_profile_source_units"]["groove"], "tread", meas["tread_source"])
    print("WROTE", args.out, args.png)


if __name__ == "__main__":
    main()
