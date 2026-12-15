#!/usr/bin/env python3
"""NITRO DRIVER ACADEMY (#160, Phase C) - placement PROPOSAL for the existing Drift Park pad.

Reads the Park's actual occupied footprint exported from the game (park_footprint.json, written by
game/tests/track_intel/nti_academy_park_survey.gd), builds the proposed virtual exercises in world metres
(x east, z south; the drive model's planar frame), measures every clearance and writes:
  academy_layout_proposal.json  - exercise centrelines/corridors + measured clearances (machine-readable)
  academy_layout_proposal.png   - annotated top-down overlay on the real in-game render (if given)
Nothing here changes the Park. Paint/placement waits for owner approval (Phase C gate).
"""
import argparse, json, math
import numpy as np

# Builder sizes read from the game, not invented: tile corner radius = CELL_M / 2 (track_grid.gd, CELL_M 56)
# and the TRACK (24 m) / ROAD (12 m) width presets (track_grid.gd WIDTH_M 24; track_dna.gd min width 12).
BUILDER_CORNER_R = 56.0 / 2.0
TRACK_W, ROAD_W = 24.0, 12.0
RUNOFF_TARGET_M = 10.0   # wanted free asphalt between an exercise corridor and any existing feature
PAD_EDGE_TARGET_M = 6.0  # wanted margin to the painted pad edge line (the paving ends 2.2 m further out)

def build_path(segs, step=0.5):
    """segs: ('S', length) | ('A', radius, degrees, +1 left / -1 right). Starts at (0,0) heading north (-z)."""
    p = np.array([0.0, 0.0]); h = 0.0  # heading 0 = north; forward = (sin h, -cos h)
    pts = [p.copy()]; curv = [0.0]
    for s in segs:
        if s[0] == 'S':
            n = max(1, int(math.ceil(s[1] / step)))
            for _ in range(n):
                p = p + np.array([math.sin(h), -math.cos(h)]) * (s[1] / n); pts.append(p.copy()); curv.append(0.0)
        else:
            _, r, deg, turn = s
            n = max(2, int(math.ceil(r * math.radians(deg) / step)))
            dh = math.radians(deg) / n * (-turn)   # left turn = heading decreases (x east, z south, h clockwise)
            for _ in range(n):
                h += dh * 0.5
                p = p + np.array([math.sin(h), -math.cos(h)]) * (r * abs(dh)); h += dh * 0.5
                pts.append(p.copy()); curv.append(turn / r)
    return np.array(pts), np.array(curv)

def place(pts, at, rot_deg):
    a = math.radians(rot_deg); R = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])
    return pts @ R.T + np.array(at)

def normals(c):
    t = np.gradient(c, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
    return np.c_[-t[:, 1], t[:, 0]]

EXERCISES = [
    # id, label, segments, width, slot, notes
    ("hairpin_r28_road", "HAIRPIN  R28 · ROAD 12 m", [('S', 30), ('A', BUILDER_CORNER_R, 180, 1), ('S', 30)], ROAD_W, "NE",
     "Builder U-turn: two corner tiles side by side (R = CELL_M/2 = 28 m) at the ROAD width"),
    ("arc_r28_track", "CONSTANT ARC  R28 · TRACK 24 m", [('S', 25), ('A', BUILDER_CORNER_R, 180, 1), ('S', 25)], TRACK_W, "NE",
     "same Builder corner at the TRACK width; shares the NE slot with the hairpin (one active at a time)"),
    ("clip_r20_wall", "VIRTUAL WALL CLIP  R20", [('S', 25), ('A', 20.0, 120, 1), ('S', 20)], 10.0, "NE",
     "outer edge is a VIRTUAL wall: bumper clip window 0.25-1.0 m, a breach invalidates the run; shares the NE slot"),
    ("s_r28_road", "S TRANSITION  R28 / R28 · ROAD 12 m", [('S', 20), ('A', BUILDER_CORNER_R, 90, 1), ('A', BUILDER_CORNER_R, 90, -1), ('S', 20)], ROAD_W, "CW",
     "Builder chicane: left corner tile then right corner tile"),
    ("tighten_r40_r16", "DECREASING RADIUS  R40 → R16 · ROAD 12 m", [('S', 25), ('A', 40.0, 50, -1), ('A', 28.0, 50, -1), ('A', 16.0, 50, -1), ('S', 15)], ROAD_W, "CE",
     "tightening right-hander: 50° each at R40, R28 (Builder corner), R16"),
    ("sweeper_r56_track", "FAST SWEEPER  R56 · TRACK 24 m", [('S', 30), ('A', 56.0, 90, 1), ('S', 30)], TRACK_W, "NW",
     "two-tile radius at the TRACK width; only kept if the runoff target is met"),
]

def exercise_geometry(segs, width, at, rot):
    c, k = build_path(segs)
    c = place(c, at, rot)
    n = normals(c)
    return c, k, c + n * width / 2, c - n * width / 2

def seg_dist(P, A, B):
    """min distance from each point in P to polyline A->B segments (arrays of segment ends)."""
    AB = B - A; L2 = np.maximum((AB ** 2).sum(1), 1e-12)
    t = np.clip(((P[:, None, :] - A[None]) * AB[None]).sum(2) / L2[None], 0, 1)
    Q = A[None] + t[..., None] * AB[None]
    return np.sqrt(((P[:, None, :] - Q) ** 2).sum(2)).min(1)

def poly_segments(poly, closed):
    poly = np.asarray(poly, float)
    if closed: poly = np.vstack([poly, poly[:1]])
    return poly[:-1], poly[1:]

def corridor_mask(P, c, width):
    A, B = poly_segments(c, False)
    return seg_dist(P, A, B) <= width / 2

def features(fp):
    F = []
    for e in fp['exercises']:
        if e['kind'] == 'donut':
            F.append((e['id'], 'disc', np.array(e['centre']), e['radius'] + 3.5 + 0.2))   # outer cones at R+3.5
        elif e['kind'] == 'eight':
            F.append((e['id'], 'line', np.array(e['path']), 0.6))
        else:
            F.append((e['id'] + ' (7 m corridor)', 'line', np.array(e['path']), e['width'] / 2 + 0.2))
    for c in fp['cones']:
        if c['group'] == 'route': continue   # inside the route corridor feature already
        F.append(('cone ' + c['group'], 'disc', np.array(c['pos']), 0.4))
    x, z, w, h = fp['logo']; F.append(('NITRO WHEELZ logo', 'rect', np.array([x, z, x + w, z + h]), 0.0))
    F.append(('player start', 'disc', np.array(fp['start']), 5.0))
    # Access mouths where cars enter/leave the pad (from park_site.gd lanes and the painted arrows).
    for name, p in [("circuit IN lane", fp['lanes']['ENTRY_LANE'][0]), ("circuit OUT lane", fp['lanes']['EXIT_LANE'][-1]),
                    ("parking access (W)", [-170.0, -17.0]), ("service access (E)", [170.0, -31.0]), ("cargo access (E)", [170.0, 52.5])]:
        F.append((name + ' keep-clear', 'disc', np.array(p, float), 18.0))
    for r in fp['solids']:
        x, z, w, h = r
        if -200 < x < 200 and -160 < z < 160: F.append(('solid prop', 'rect', np.array([x, z, x + w, z + h]), 0.0))
    for wl in fp['walls']:
        P = np.array(wl['poly'])
        if (np.abs(P[:, 0]) < 200).all() and (np.abs(P[:, 1]) < 160).all(): F.append(('barrier', 'poly', P, 0.0))
    return F

def feature_dist(P, f):
    name, kind, g, r = f
    if kind == 'disc': return np.linalg.norm(P - g, axis=1) - r
    if kind == 'line':
        A, B = poly_segments(g, True); return seg_dist(P, A, B) - r
    if kind == 'rect':
        dx = np.maximum(np.maximum(g[0] - P[:, 0], P[:, 0] - g[2]), 0); dz = np.maximum(np.maximum(g[1] - P[:, 1], P[:, 1] - g[3]), 0)
        inside = (P[:, 0] >= g[0]) & (P[:, 0] <= g[2]) & (P[:, 1] >= g[1]) & (P[:, 1] <= g[3])
        return np.where(inside, -1.0, np.hypot(dx, dz))
    A, B = poly_segments(g, True); return seg_dist(P, A, B)

def pad_distance(P, size, corner, grow=0.0):
    half = np.array(size) / 2 + grow; r = corner + grow
    q = np.abs(P) - (half - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(np.maximum(q[:, 0], q[:, 1]), 0) - r

def corridor_samples(c, width, step=1.0):
    n = normals(c); out = [c + n * width / 2, c - n * width / 2]
    # end caps
    for i in (0, -1):
        for t in np.linspace(-width / 2, width / 2, 9): out.append((c[i] + n[i] * t)[None])
    return np.vstack(out)

def measure(c, width, F, fp):
    S = corridor_samples(c, width)
    rows = []
    for f in F:
        d = feature_dist(S, f)
        # a feature lying INSIDE the corridor (e.g. a cone) is an overlap
        if f[1] in ('disc',):
            inside = corridor_mask(f[2][None], c, width)[0]
            if inside: d = np.array([-1.0])
        rows.append((f[0], float(d.min())))
    pad = float(-(pad_distance(S, fp['pad_size'], fp['pad_corner'], -2.2)).max())
    rows.sort(key=lambda r: r[1])
    return pad, rows

FIELD_STEP = 0.5
FIELD_BOX = (-200.0, -160.0, 200.0, 160.0)

def distance_field(F, extra=()):
    """min clearance to every existing feature (and to already placed exercises) on a 0.5 m raster."""
    x0, z0, x1, z1 = FIELD_BOX
    X = np.arange(x0, x1 + 1e-6, FIELD_STEP); Z = np.arange(z0, z1 + 1e-6, FIELD_STEP)
    XX, ZZ = np.meshgrid(X, Z); P = np.c_[XX.ravel(), ZZ.ravel()]
    D = np.full(len(P), 1e9)
    for i in range(0, len(P), 20000):
        Q = P[i:i + 20000]; d = D[i:i + 20000]
        for f in F: d = np.minimum(d, feature_dist(Q, f))
        for c, w in extra: d = np.minimum(d, seg_dist(Q, *poly_segments(c, False)) - w / 2)
        D[i:i + 20000] = d
    return D.reshape(ZZ.shape)

def lookup(field, P):
    x0, z0, _, _ = FIELD_BOX
    ix = np.clip(np.round((P[..., 0] - x0) / FIELD_STEP).astype(int), 0, field.shape[1] - 1)
    iz = np.clip(np.round((P[..., 1] - z0) / FIELD_STEP).astype(int), 0, field.shape[0] - 1)
    return field[iz, ix]

def search(segs, width, field, fp, slot_box, rots=range(0, 360, 15), step=1.0):
    best = None
    x0, z0, x1, z1 = slot_box
    gx, gz = np.meshgrid(np.arange(x0, x1 + 1e-6, step), np.arange(z0, z1 + 1e-6, step))
    offs = np.c_[gx.ravel(), gz.ravel()]
    c0, _ = build_path(segs, 1.0)
    for rot in rots:
        S0 = corridor_samples(place(c0, (0, 0), rot), width)
        P = S0[None, :, :] + offs[:, None, :]
        m = lookup(field, P).min(1)
        pad = -pad_distance(P.reshape(-1, 2), fp['pad_size'], fp['pad_corner'], -2.2).reshape(P.shape[:2]).max(1)
        score = np.minimum(m, RUNOFF_TARGET_M * 2) + 0.3 * np.minimum(pad, 20)
        score[pad < PAD_EDGE_TARGET_M] = -1e9
        i = int(np.argmax(score))
        if score[i] > -1e8 and (best is None or score[i] > best[0]):
            best = (float(score[i]), (float(offs[i, 0]), float(offs[i, 1])), rot, float(m[i]), float(pad[i]))
    return best

SLOTS = {"NE": (60, -110, 160, -20), "NW": (-160, -110, -60, -20), "CW": (-95, -60, -20, 55), "CE": (20, -60, 95, 60)}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('footprint'); ap.add_argument('--render'); ap.add_argument('--out', default='.')
    ap.add_argument('--render-m-per-px', type=float, default=380.0 / 1900.0)
    a = ap.parse_args()
    fp = json.load(open(a.footprint)); F = features(fp)
    placed = []; slot_shapes = {}; result = []
    base = distance_field(F); fields = {}
    for ex_id, label, segs, width, slot, note in EXERCISES:
        if slot not in fields:   # exercises in OTHER slots must keep the runoff; the same slot may overlap
            others = [(oc, ow) for s2, shapes in slot_shapes.items() if s2 != slot for (oc, ow, _) in shapes]
            fields[slot] = np.minimum(base, distance_field([], others)) if others else base
        b = search(segs, width, fields[slot], fp, SLOTS[slot])
        if b is None:
            result.append({"id": ex_id, "label": label, "slot": slot, "status": "DOES NOT FIT", "note": note}); continue
        _, at, rot, m, pad = b
        c, k, L, R = exercise_geometry(segs, width, at, rot)
        padm, rows = measure(c, width, F, fp)
        cross = []
        for s, shapes in slot_shapes.items():
            if s == slot: continue
            for (oc, ow, oid) in shapes:
                d = float(seg_dist(corridor_samples(c, width), *poly_segments(oc, False)).min() - ow / 2)
                cross.append((oid, d))
        slot_shapes.setdefault(slot, []).append((c, width, ex_id))
        nearest = rows[0]
        minr = min([nearest[1]] + [d for _, d in cross])
        status = "FITS" if minr >= RUNOFF_TARGET_M and padm >= PAD_EDGE_TARGET_M else ("TIGHT" if minr >= 5.0 else "DOES NOT FIT SAFELY")
        length = float(np.linalg.norm(np.diff(c, axis=0), axis=1).sum())
        result.append({"id": ex_id, "label": label, "slot": slot, "status": status, "note": note,
            "width_m": width, "length_m": round(length, 1), "origin": [round(at[0], 1), round(at[1], 1)], "rotation_deg": rot,
            "min_radius_m": round(float(1 / np.abs(k[k != 0]).max()), 1) if (k != 0).any() else None,
            "pad_edge_line_clearance_m": round(padm, 1),
            "nearest_existing": [{"feature": r[0], "clearance_m": round(r[1], 1)} for r in rows[:4]],
            "nearest_other_slot": [{"exercise": i, "clearance_m": round(d, 1)} for i, d in sorted(cross, key=lambda t: t[1])[:2]],
            "centreline": [[round(p[0], 2), round(p[1], 2)] for p in c[::4]]})
        placed.append((ex_id, label, c, L, R, width, status, slot))
    out = {"note": "PROPOSAL ONLY - nothing painted or placed. Owner approval required (Phase C gate).",
           "frame": "world metres, x east, z south (drive model planar frame); heading 0 = north",
           "runoff_target_m": RUNOFF_TARGET_M, "pad_edge_target_m": PAD_EDGE_TARGET_M,
           "builder_corner_radius_m": BUILDER_CORNER_R, "widths": {"TRACK": TRACK_W, "ROAD": ROAD_W},
           "slots": SLOTS, "exercises": result}
    json.dump(out, open(f"{a.out}/academy_layout_proposal.json", "w"), indent=1)
    for r in result: print(r['id'], r['status'], r.get('origin'), r.get('rotation_deg'), r.get('pad_edge_line_clearance_m'), r.get('nearest_existing', [{}])[:1], r.get('nearest_other_slot'))
    if a.render: draw(a, fp, placed, result)

def draw(a, fp, placed, result):
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    from PIL import Image
    im = np.asarray(Image.open(a.render).convert('RGB'))
    H, W = im.shape[:2]; m = a.render_m_per_px
    ext = [-W * m / 2, W * m / 2, H * m / 2, -H * m / 2]
    fig, ax = plt.subplots(figsize=(19, 13.6), dpi=100)
    ax.imshow(im, extent=ext, alpha=0.85)
    col = {"NE": "#f5a623", "NW": "#4fc3f7", "CW": "#7ed957", "CE": "#ff6fb5"}
    for ex_id, label, c, L, R, width, status, slot in placed:
        cc = col[slot]
        ls = '-' if status == 'FITS' else '--'
        ax.plot(L[:, 0], L[:, 1], ls, color=cc, lw=1.6); ax.plot(R[:, 0], R[:, 1], ls, color=cc, lw=1.6)
        ax.plot(c[:, 0], c[:, 1], ':', color=cc, lw=1.0)
        ax.annotate('', xy=c[6], xytext=c[0], arrowprops=dict(arrowstyle='->', color=cc, lw=2))
    # existing features labels
    for e in fp['exercises']:
        ax.text(e['centre'][0], e['centre'][1] - (e['radius'] + 6 if e['kind'] != 'route' else 26), e['id'].replace('_', ' ').upper() + ' (existing)',
                color='white', fontsize=8, ha='center', bbox=dict(fc='black', alpha=0.55, ec='none'))
    for name, p in [("CIRCUIT IN", fp['lanes']['ENTRY_LANE'][0]), ("CIRCUIT OUT", fp['lanes']['EXIT_LANE'][-1]),
                    ("PARKING", [-170.0, -17.0]), ("SERVICE", [170.0, -31.0]), ("CARGO", [170.0, 52.5])]:
        ax.add_patch(plt.Circle(p, 18, fc='none', ec='#e53935', lw=1.2, ls='--'))
        ax.text(p[0], p[1], name + '\nkeep clear', color='#ffcdd2', fontsize=7, ha='center', va='center')
    # legend table
    lines = []
    for r in result:
        if 'origin' not in r: lines.append(f"{r['label']}: {r['status']}"); continue
        n = r['nearest_existing'][0]; o = r['nearest_other_slot'][0] if r['nearest_other_slot'] else None
        lines.append(f"[{r['slot']}] {r['label']}  {r['length_m']} m  → {r['status']}: nearest {n['feature']} {n['clearance_m']} m"
                     + (f", other slot {o['clearance_m']} m" if o else "") + f", pad edge line {r['pad_edge_line_clearance_m']} m")
    ax.set_title("NITRO DRIVER ACADEMY - PROPOSED virtual exercises on the existing Drift Park pad (nothing painted yet)\n"
                 "background = in-game top-down render; solid = meets the 10 m runoff target, dashed = misses it (not proposed); one exercise active at a time; same-colour slot = overlapping, selectable",
                 fontsize=11)
    ax.text(0.01, 0.01, "\n".join(lines), transform=ax.transAxes, fontsize=8.5, color='white', va='bottom',
            bbox=dict(fc='black', alpha=0.7, ec='none'), family='monospace')
    ax.set_xlim(ext[0], ext[1]); ax.set_ylim(ext[2], ext[3]); ax.set_xlabel('x east (m)'); ax.set_ylabel('z south (m)')
    fig.tight_layout(); fig.savefig(f"{a.out}/academy_layout_proposal.png")

if __name__ == '__main__':
    main()
