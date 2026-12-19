#!/usr/bin/env python3
"""Open-loop window analysis: identical recorded inputs, pure model per variant."""
import json, glob, sys, math, os
ROOT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/claude-0/s/030147162281/scratchpad/px/ol'
def swing(rows, thr=20.0):
    # rows: [tick, drift, v, yaw, stock_ceil, x, y, heading, gate]
    b = [r[1] for r in rows]
    zc = None
    for i in range(1, len(b)):
        if b[i-1] != 0 and (b[i-1] > 0) != (b[i] > 0) and max(abs(x) for x in b[max(0,i-120):i]) >= 10 :
            zc = i; break
    if zc is None:
        return None
    old = 1 if b[zc-1] > 0 else -1
    t_old = next((i for i in range(zc, -1, -1) if b[i]*old >= thr), None)
    t_new = next((i for i in range(zc, len(b)) if b[i]*(-old) >= thr), None)
    a = zc
    while a > 0 and abs(b[a]) < 10: a -= 1
    z = zc
    while z < len(b)-1 and abs(b[z]) < 10: z += 1
    w = rows[max(0, zc-120): zc+120]
    return {'swing_s': round((t_new - t_old)/120, 3) if (t_old is not None and t_new is not None) else None,
            'below10_s': round((z - a)/120, 3), 'yaw_peak': round(max(abs(r[3]) for r in w), 1),
            'above_stock_s': round(sum(1 for r in w if abs(r[3]) > r[4]*1.002+0.05)/120, 2),
            'v_min_kmh': round(min(r[2] for r in w)*3.6, 1), 'new_max_deg': round(max(r[1]*(-old) for r in rows[zc:]), 1),
            'gate': round(max(r[8] for r in rows), 2)}
res = {}
for f in sorted(glob.glob(f'{ROOT}/*/open_loop_*.json')):
    d = json.load(open(f))
    key = f"{d['profile']} s{d['seed']}"
    res[key] = {'race': d['race'], 'windows': []}
    for w in d['windows']:
        A = w['variants']['A']
        ent = {'s': w['s'], 'a_err_m': w['a_max_pos_err_m'], 'v': {}}
        for v, rows in w['variants'].items():
            sw = swing(rows)
            dev1 = math.hypot(rows[min(len(rows)-1, 264)][5]-A[min(len(A)-1,264)][5], rows[min(len(rows)-1,264)][6]-A[min(len(A)-1,264)][6])  # 1 s after crossing
            dev2 = math.hypot(rows[-1][5]-A[-1][5], rows[-1][6]-A[-1][6])
            hdg = math.degrees(abs(((rows[-1][7]-A[-1][7]) + math.pi) % (2*math.pi) - math.pi))
            ent['v'][v] = {**(sw or {}), 'dev_1s_m': round(dev1, 2), 'dev_end_m': round(dev2, 2), 'heading_dev_end_deg': round(hdg, 1)}
        res[key]['windows'].append(ent)
json.dump(res, open(f'{ROOT}/openloop_analysis.json', 'w'), indent=1)
for k, r in res.items():
    print('==', k, 'race:', {v: (x['wall_contacts'], round(x['first_contact_s'])) for v, x in r['race'].items()})
    for w in r['windows']:
        print(f"  window s={w['s']:.0f} (A err {w['a_err_m']} m)")
        for v, x in w['v'].items():
            print(f"    {v:5} swing {x.get('swing_s')} b10 {x.get('below10_s')} ypk {x.get('yaw_peak')} abv {x.get('above_stock_s')} vmin {x.get('v_min_kmh')} newmax {x.get('new_max_deg')} dev1 {x['dev_1s_m']} devE {x['dev_end_m']} hdgE {x['heading_dev_end_deg']} gate {x.get('gate')}")
