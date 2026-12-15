#!/usr/bin/env python3
"""NITRO DRIVER ACADEMY (#160, Phase C) - layout v2 (owner feedback 2026-12-15).

Owner: the exercise types are approved, the v1 placement is not ("three overlapping orange turns in one
spot"). v2 rules, all measured on the Park's real occupied footprint (park_footprint.json from
park_survey.gd), nothing lowered:
  * every exercise gets its OWN space: its corridor keeps RUNOFF_TARGET_M (10 m) from every existing
    feature (donuts + cones, eights, route, logo, start, props, barriers, access mouths) AND from the
    corridor of every other academy exercise;
  * PAD_EDGE_TARGET_M (6 m) to the painted pad edge line;
  * the whole pad is searched (the free centre included), every 10 deg of rotation, both hands
    (a hand-flipped exercise is the same exercise driven from its other end);
  * the R56 sweeper is retried after the reorganisation with the same margins.
A beam search (largest exercise first) keeps the best few partial layouts so an early greedy choice
cannot starve a later exercise. Output: academy_layout_v2.json (+ png on the real render).
Nothing here changes the Park: the exercises are a LAB overlay, one active at a time.

    python3 tools/track_intel/academy/plan_layout_v2.py <park_footprint.json> --render <park_topdown_raw.png> --out <dir>
"""
import argparse, json, math, os, sys, time
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import plan_layout as v1   # noqa: E402  (same geometry helpers, feature list and margins as v1)

RUNOFF = v1.RUNOFF_TARGET_M
PAD_EDGE = v1.PAD_EDGE_TARGET_M
ROT_STEP = 10
OFF_STEP = 2.0
BEAM = 6
PER_STATE = 6

# Same five approved exercise types as v1 (the Builder R28 corner at ROAD and TRACK width are two
# exercises of one type), plus the R56 sweeper retry.
EXERCISES = [(e[0], e[1], e[2], e[3], e[5]) for e in v1.EXERCISES]
ORDER = ["sweeper_r56_track", "s_r28_road", "tighten_r40_r16", "arc_r28_track", "hairpin_r28_road", "clip_r20_wall"]


def field_grid():
    x0, z0, x1, z1 = v1.FIELD_BOX
    X = np.arange(x0, x1 + 1e-6, v1.FIELD_STEP); Z = np.arange(z0, z1 + 1e-6, v1.FIELD_STEP)
    XX, ZZ = np.meshgrid(X, Z)
    return np.c_[XX.ravel(), ZZ.ravel()], XX.shape


def corridor_field(P, shape, c, width):
    """distance (m) from every raster point to the corridor (tube) of centreline c."""
    A, B = v1.poly_segments(c, False)
    out = np.empty(len(P))
    for i in range(0, len(P), 4000):
        out[i:i + 4000] = v1.seg_dist(P[i:i + 4000], A, B) - width / 2
    return out.reshape(shape)


def candidates(segs, width, field, fp, hand):
    """every rotation x position x hand: (clearance to everything, pad edge clearance)."""
    x0, z0 = -fp['pad_size'][0] / 2, -fp['pad_size'][1] / 2
    gx, gz = np.meshgrid(np.arange(x0, -x0 + 1e-6, OFF_STEP), np.arange(z0, -z0 + 1e-6, OFF_STEP))
    offs = np.c_[gx.ravel(), gz.ravel()]
    c0, _ = v1.build_path(segs, 1.0)
    if hand < 0:
        c0 = c0 * np.array([-1.0, 1.0])
    out = []
    for rot in range(0, 360, ROT_STEP):
        cr = v1.place(c0, (0, 0), rot)
        P = cr[None, :, :] + offs[:, None, :]
        clear = v1.lookup(field, P).min(1) - width / 2
        ok = clear >= RUNOFF
        if not ok.any():
            out.append((rot, None, float(clear.max())))
            continue
        Pk = P[ok]
        pad = -v1.pad_distance(Pk.reshape(-1, 2), fp['pad_size'], fp['pad_corner'], -2.2).reshape(Pk.shape[:2]).max(1) - width / 2
        good = pad >= PAD_EDGE
        idx = np.nonzero(ok)[0][good]
        out.append((rot, (offs[idx], clear[ok][good], pad[good]), float(clear.max())))
    return out


def pick(cands, n, hand, prefer_hand):
    """n diverse feasible placements: tight packing (low clearance above target, near an obstacle or
    the pad edge) scores highest so the free space stays in one piece for the exercises still to come."""
    pool = []
    for rot, data, _ in cands:
        if data is None:
            continue
        offs, clear, pad = data
        score = -np.minimum(clear - RUNOFF, 8.0) - 0.5 * np.minimum(pad - PAD_EDGE, 8.0) + (0.5 if hand == prefer_hand else 0.0)
        for i in np.argsort(-score)[:40]:
            pool.append((float(score[i]), rot, (float(offs[i, 0]), float(offs[i, 1])), float(clear[i]), float(pad[i]), hand))
    pool.sort(key=lambda t: -t[0])
    chosen = []
    for p in pool:
        if all(math.dist(p[2], q[2]) > 18.0 or abs(((p[1] - q[1] + 180) % 360) - 180) > 40 or p[5] != q[5] for q in chosen):
            chosen.append(p)
        if len(chosen) >= n:
            break
    return chosen


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('footprint'); ap.add_argument('--render'); ap.add_argument('--out', default='.')
    ap.add_argument('--render-m-per-px', type=float, default=380.0 / 1900.0)
    ap.add_argument('--order', default=",".join(ORDER), help="placement order (largest first by default)")
    ap.add_argument('--redraw', help="re-report and re-draw a saved academy_layout_v2.json (no search)")
    ap.add_argument('--note', action='append', default=[], help="extra search-log note (repeatable)")
    a = ap.parse_args()
    if a.redraw:
        return redraw(a)
    t0 = time.time()
    order = a.order.split(",")
    fp = json.load(open(a.footprint)); F = v1.features(fp)
    base = v1.distance_field(F)
    P, shape = field_grid()
    spec = {e[0]: e for e in EXERCISES}
    beam = [(0.0, [], base)]
    tested = 0
    log = []
    for ex_id in order:
        _, label, segs, width, note = spec[ex_id]
        prefer = 1
        nxt = []
        for score0, placed, field in beam:
            opts = []
            for hand in (1, -1):
                cands = candidates(segs, width, field, fp, hand)
                tested += len(cands) * int(((fp['pad_size'][0] / OFF_STEP) + 1) * ((fp['pad_size'][1] / OFF_STEP) + 1))
                opts += pick(cands, PER_STATE, hand, prefer)
            opts.sort(key=lambda t: -t[0])
            for o in opts[:PER_STATE]:
                nxt.append((score0 + o[0], placed + [(ex_id, o)], field))
        if not nxt:
            log.append({"exercise": ex_id, "result": "NO PLACE with %g m to everything and %g m to the pad edge" % (RUNOFF, PAD_EDGE)})
            print(ex_id, "does not fit", flush=True)
            continue   # keep the beam: the remaining exercises are still placed
        nxt.sort(key=lambda t: -t[0])
        beam = []
        for s, placed, field in nxt[:BEAM]:
            ex, o = placed[-1]
            c, _, _, _ = geometry(spec[ex], o)
            beam.append((s, placed, np.minimum(field, corridor_field(P, shape, c, spec[ex][3]))))
        log.append({"exercise": ex_id, "result": "placed", "beam_states": len(beam)})
        print(ex_id, "placed; beam", len(beam), "%.0fs" % (time.time() - t0), flush=True)
    score, placed, _ = beam[0]
    result = report(placed, spec, F, fp)
    for e in EXERCISES:
        if e[0] not in [p[0] for p in placed]:
            result.append({"id": e[0], "label": e[1], "status": "DOES NOT FIT", "note": e[4]})
    out = {"schema": "nitro-academy-layout/2", "issue": 160,
           "note": "LAB overlay layout v2 (owner feedback 2026-12-15): every exercise in its own space; nothing painted or placed in the Park.",
           "frame": "world metres, x east, z south (drive model planar frame); heading 0 = north",
           "runoff_target_m": RUNOFF, "pad_edge_target_m": PAD_EDGE, "rotation_step_deg": ROT_STEP, "position_step_m": OFF_STEP,
           "hands": "both (a hand-flipped exercise is the same exercise driven from its other end)",
           "beam_width": BEAM, "placements_tested": tested, "placements_tested_note": "rotations x hands x pad positions evaluated (beam states included)", "order": order, "search_log": log, "exercises": result,
           "runtime_s": round(time.time() - t0, 1)}
    os.makedirs(a.out, exist_ok=True)
    json.dump(out, open(os.path.join(a.out, "academy_layout_v2.json"), "w"), indent=1)
    for r in result:
        print(r['id'], r['status'], r.get('origin'), r.get('rotation_deg'), r.get('hand'), r.get('min_clearance_m'), r.get('pad_edge_line_clearance_m'))
    if a.render:
        draw(a, fp, placed, spec, result)


def redraw(a):
    old = json.load(open(a.redraw))
    fp = json.load(open(a.footprint)); F = v1.features(fp)
    spec = {e[0]: e for e in EXERCISES}
    placed = [(r['id'], (0.0, r['rotation_deg'], tuple(r['origin']), None, None, 1 if r['hand'] == 'as designed' else -1))
              for r in old['exercises'] if r.get('origin') is not None]
    result = report(placed, spec, F, fp)
    for e in EXERCISES:
        if e[0] not in [p[0] for p in placed]:
            result.append({"id": e[0], "label": e[1], "status": "DOES NOT FIT", "note": e[4]})
    old['exercises'] = result
    old['search_log'] = old.get('search_log', []) + [{"note": n} for n in a.note]
    os.makedirs(a.out, exist_ok=True)
    json.dump(old, open(os.path.join(a.out, "academy_layout_v2.json"), "w"), indent=1)
    if a.render:
        draw(a, fp, placed, spec, result)
    for r in result:
        print(r['id'], r['status'], r.get('min_clearance_m'), r.get('pad_edge_line_clearance_m'))


def geometry(e, o):
    _, _, segs, width, _ = e
    _, rot, at, _, _, hand = o
    c, k = v1.build_path(segs)
    if hand < 0:
        c = c * np.array([-1.0, 1.0]); k = -k
    c = v1.place(c, at, rot)
    n = v1.normals(c)
    return c, k, c + n * width / 2, c - n * width / 2


def report(placed, spec, F, fp):
    rows = []
    shapes = {ex: geometry(spec[ex], o) for ex, o in placed}
    for ex, o in placed:
        e = spec[ex]
        c, k, L, R = shapes[ex]
        width = e[3]
        padm, near = v1.measure(c, width, F, fp)
        others = []
        for ex2, _ in placed:
            if ex2 == ex:
                continue
            c2 = shapes[ex2][0]
            d = float(v1.seg_dist(c, *v1.poly_segments(c2, False)).min() - width / 2 - spec[ex2][3] / 2)
            others.append((ex2, d))
        others.sort(key=lambda t: t[1])
        minc = min([near[0][1]] + [d for _, d in others])
        status = "FITS" if minc >= RUNOFF - 0.05 and padm >= PAD_EDGE - 0.05 else "DOES NOT FIT SAFELY"
        rows.append({"id": ex, "label": e[1], "status": status, "note": e[4], "width_m": width,
                     "length_m": round(float(np.linalg.norm(np.diff(c, axis=0), axis=1).sum()), 1),
                     "origin": [round(o[2][0], 1), round(o[2][1], 1)], "rotation_deg": o[1], "hand": "as designed" if o[5] > 0 else "mirrored",
                     "min_radius_m": round(float(1 / np.abs(k[k != 0]).max()), 1),
                     "min_clearance_m": round(minc, 1), "pad_edge_line_clearance_m": round(padm, 1),
                     "nearest_existing": [{"feature": r[0], "clearance_m": round(r[1], 1)} for r in near[:3]],
                     "nearest_exercise": [{"exercise": i, "clearance_m": round(d, 1)} for i, d in others[:2]],
                     "centreline": [[round(p[0], 2), round(p[1], 2)] for p in c[::2]],
                     "start": [round(c[0][0], 2), round(c[0][1], 2)],
                     "start_heading_deg": round(math.degrees(math.atan2(c[1][0] - c[0][0], -(c[1][1] - c[0][1]))) % 360, 1)})
    return rows


COLORS = ["#ff8a00", "#00b3ff", "#7ed957", "#ff4fa0", "#ffe14d", "#b388ff"]


def draw(a, fp, placed, spec, result):
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    from PIL import Image
    im = np.asarray(Image.open(a.render).convert('RGB'))
    H, W = im.shape[:2]; m = a.render_m_per_px
    ext = [-W * m / 2, W * m / 2, H * m / 2, -H * m / 2]
    fig = plt.figure(figsize=(19, 16.2), dpi=100)
    ax = fig.add_axes([0.05, 0.2, 0.93, 0.74]); lax = fig.add_axes([0.05, 0.01, 0.93, 0.15]); lax.axis('off')
    ax.imshow(im, extent=ext, alpha=0.9)
    lines = []
    for i, (ex, o) in enumerate(placed):
        c, k, L, R = geometry(spec[ex], o)
        col = COLORS[i % len(COLORS)]
        r = [x for x in result if x['id'] == ex][0]
        ls = '-' if r['status'] == 'FITS' else '--'
        ax.fill(np.r_[L[:, 0], R[::-1, 0]], np.r_[L[:, 1], R[::-1, 1]], color=col, alpha=0.18, lw=0)
        ax.plot(L[:, 0], L[:, 1], ls, color=col, lw=1.8); ax.plot(R[:, 0], R[:, 1], ls, color=col, lw=1.8)
        ax.annotate('', xy=c[8], xytext=c[0], arrowprops=dict(arrowstyle='->', color=col, lw=2.2))
        mid = c[len(c) // 2]
        ax.text(mid[0], mid[1], f"{i + 1}", color='black', fontsize=12, fontweight='bold', ha='center', va='center',
                bbox=dict(boxstyle='circle', fc=col, ec='black'))
        lines.append(f"{i + 1} {r['label']:<40} {r['status']:<5} min clearance {r['min_clearance_m']:>5} m · pad edge {r['pad_edge_line_clearance_m']:>5} m · {r['hand']}")
    for e in fp['exercises']:
        ax.text(e['centre'][0], e['centre'][1] - (e['radius'] + 6 if e['kind'] != 'route' else 26), e['id'].replace('_', ' ').upper() + ' (existing)',
                color='white', fontsize=8, ha='center', bbox=dict(fc='black', alpha=0.55, ec='none'))
    for name, p in [("CIRCUIT IN", fp['lanes']['ENTRY_LANE'][0]), ("CIRCUIT OUT", fp['lanes']['EXIT_LANE'][-1]),
                    ("PARKING", [-170.0, -17.0]), ("SERVICE", [170.0, -31.0]), ("CARGO", [170.0, 52.5])]:
        ax.add_patch(plt.Circle(p, 18, fc='none', ec='#e53935', lw=1.2, ls='--'))
        ax.text(p[0], p[1], name + '\nkeep clear', color='#ffcdd2', fontsize=7, ha='center', va='center')
    for r in result:
        if r['status'] == 'DOES NOT FIT':
            lines.append(f"- {r['label']:<40} DOES NOT FIT with the approved margins (see json)")
    ax.set_title("NITRO DRIVER ACADEMY - layout v2: every exercise in its own space (LAB overlay, one active at a time, nothing painted)\n"
                 f"background = in-game top-down render; filled band = exercise corridor; >= {RUNOFF:g} m to every existing feature and every other exercise, >= {PAD_EDGE:g} m to the pad edge line",
                 fontsize=11)
    lax.text(0.0, 1.0, "\n".join(lines), transform=lax.transAxes, fontsize=11, color='black', va='top', family='monospace')
    ax.set_xlim(ext[0], ext[1]); ax.set_ylim(ext[2], ext[3]); ax.set_xlabel('x east (m)'); ax.set_ylabel('z south (m)')
    fig.savefig(os.path.join(a.out, "academy_layout_v2.png"))


if __name__ == '__main__':
    main()
