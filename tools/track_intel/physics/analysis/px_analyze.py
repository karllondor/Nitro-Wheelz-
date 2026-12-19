#!/usr/bin/env python3
"""PHYSICS EXPERIMENT 1.0 - closed-loop analysis (frozen V3 checkpoints x physics variants)."""
import json, glob, os, sys, statistics as stt
ROOT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/claude-0/s/030147162281/scratchpad/px/cl'
CAR = sys.argv[2] if len(sys.argv) > 2 else 'a86_kaiju'

def mean(a):
    a = [x for x in a if x is not None]
    return round(stt.mean(a), 3) if a else None

def rows_metrics(rows, e):
    """per-run measures from per-tick rows (cols: 0 s,2 drift,3 v,13 steer,14 gas,15 brake,16 hb,17 yaw,18 rpm,20 t,21 ceil,22 gate,23 stock ceil)"""
    out = {}
    sc = [r for r in rows if r[0] >= 221.0]  # scoring section of REF-01 (drift_from_s ~221)
    above = [r for r in sc if abs(r[17]) > r[23] * 1.002 + 0.05] if rows and len(rows[0]) > 23 else []
    out['above_stock_ceiling_s'] = round(len(above) / 120.0, 2)
    at = [r for r in sc if abs(r[17]) >= 0.98 * (r[21])]
    out['at_own_ceiling_s'] = round(len(at) / 120.0, 2)
    out['max_abs_drift'] = round(max([abs(r[2]) for r in sc] or [0]), 1)
    # yaw acceleration peak (deg/s^2) on 3-tick differences, scoring section
    acc = [abs(sc[i][17] - sc[i-3][17]) * 40.0 for i in range(3, len(sc))]
    out['yaw_acc_p95_dps2'] = round(sorted(acc)[int(0.95 * len(acc))], 0) if acc else None
    # per transition (style list): steer reversal -> opposite drift 10 deg, and yaw above stock ceiling in +-1 s
    tr_out = []
    for tr in e['style'].get('transitions', []):
        s0 = tr['s']
        idx = min(range(len(rows)), key=lambda i: abs(rows[i][0] - s0))
        d = tr['dir']  # +1 / -1 new direction (style metrics convention)
        # find the angle zero crossing near idx
        lo, hi = max(0, idx - 240), min(len(rows) - 1, idx + 240)
        zc = None
        for i in range(lo + 1, hi):
            if rows[i-1][2] != 0 and (rows[i-1][2] > 0) != (rows[i][2] > 0) and abs(i - idx) < 200:
                zc = i; break
        if zc is None:
            tr_out.append({**tr}); continue
        new_sign = 1 if rows[zc][2] > 0 else -1
        # steering reversal: last tick before zc where the steer input changed to the new steer sign (steer sign = new drift sign)
        rev = None
        for i in range(zc, max(0, zc - 360), -1):
            if (rows[i][13] * new_sign) > 0.3 and (rows[i-1][13] * new_sign) <= 0.3:
                rev = i
                break
        # first tick after zc with drift on the new side >= 10 deg
        t10 = None
        for i in range(zc, min(len(rows), zc + 360)):
            if rows[i][2] * new_sign >= 10.0:
                t10 = i; break
        w = rows[max(0, zc - 120): min(len(rows), zc + 120)]
        ab = sum(1 for r in w if len(r) > 23 and abs(r[17]) > r[23] * 1.002 + 0.05)
        gate = max([r[22] for r in w if len(r) > 22] or [0])
        tr_out.append({**{k: tr[k] for k in ('s', 'dur_s', 'below10_s', 'yaw_peak_dps', 'yaw_mean_dps', 'v_in_kmh', 'v_min_kmh', 'v_out_kmh', 'rpm_drop', 'gas_mean', 'linked', 'hand_pulls') if k in tr},
                       'rev_to_opp10_s': round((t10 - rev) / 120.0, 2) if (rev is not None and t10 is not None) else None,
                       'above_stock_ceiling_s': round(ab / 120.0, 2), 'gate_max': round(gate, 2)})
    out['transitions'] = tr_out
    # countersteer corrections in sustained drift: steer sign flips while |drift| >= 15 and away from transitions
    flips = 0
    prev = 0
    for r in sc:
        if abs(r[2]) >= 15:
            s = 1 if r[13] > 0.15 else (-1 if r[13] < -0.15 else 0)
            if s and prev and s != prev:
                flips += 1
            if s:
                prev = s
        else:
            prev = 0
    out['steer_flips_in_drift'] = flips
    return out

def load(root, car):
    runs = []
    for d in sorted(glob.glob(f'{root}/*_{car}_*')):
        base = os.path.basename(d)
        v, prof = base.split('_')[0], base.split('_')[-1]
        hp = f'{d}/history_REF-01_{car}.jsonl'
        if not os.path.exists(hp):
            continue
        for line in open(hp):
            if not line.strip():
                continue
            e = json.loads(line)
            rp = f"{d}/rows_REF-01_{car}_{prof}_s{e['seed']}.json"
            rows = json.load(open(rp)) if os.path.exists(rp) else []
            if isinstance(rows, dict):
                rows = rows.get('rows', [])
            st = e['style']
            zones = [z for z in e['zones'] if z['id'].startswith('OZ')]
            rw = [z.get('rear_wall_m') for z in zones if z.get('rear_wall_m') is not None]
            r = {'variant': v, 'profile': prof, 'seed': e['seed'], 'finished': e['finished'], 'spin': e['spin'],
                 'wall_contacts': e['wall_contacts'], 'judge_contacts': e['judge_contacts'],
                 'clean': e['finished'] and not e['spin'] and e['wall_contacts'] == 0 and e['judge_contacts'] == 0,
                 'contact_s': [round(ev[0], 1) for ev in e.get('events', []) if isinstance(ev, list) and ev[1] == 'contact'][:8],
                 'min_clearance_m': e['min_clearance_m'], 'min_clearance_s': e['min_clearance_s'], 'rear_wall_min_m': min(rw) if rw else None,
                 'score': e['score'], 'fitness': e['fitness'], 'oz_angle': e['oz_angle_mean_deg'], 'max_angle': e['max_abs_angle_deg'],
                 'continuity': e['continuity'], 'angle_rate_rms': e['angle_rate_rms'], 'mean_kmh': e['mean_speed_kmh'],
                 'oz_in_kmh': e['oz_entry_kmh_mean'], 'oz_out_kmh': e['oz_exit_kmh_mean'], 'sim_s': e['sim_s'],
                 'trans_linked': st.get('trans_linked'), 'trans_count': st.get('trans_count'), 'trans_dur_s': st.get('trans_dur_s_mean'),
                 'trans_below10_s': st.get('trans_below10_s_mean'), 'trans_yaw_peak': st.get('trans_yaw_peak_dps_mean'),
                 'trans_yaw_mean': st.get('trans_yaw_mean_dps_mean'), 'trans_rpm_drop': st.get('trans_rpm_drop_mean'),
                 'straight_s': st.get('straight_s'), 'gas_mean': st.get('gas_mean'), 'on_throttle': st.get('on_throttle_share'),
                 'coast': st.get('coast_share'), 'brake_share': st.get('brake_share'), 'first_init_m': st.get('first_init_m'),
                 'init_m_mean': mean([o.get('init_m') for o in st.get('oz_init', [])]), 'hand_pulls': st.get('hand_pulls'), 'hand_s': st.get('hand_s'),
                 'continuity_drift': st.get('continuity_drift'), 'steer_rev_per_min': st.get('steer_rev_per_min'), 'rpm_min': st.get('rpm_min'),
                 'yaw_peak_dps': st.get('yaw_peak_dps'), 'reinit': st.get('reinitiations'), 'zones': zones,
                 'physics_lab': e.get('physics_lab', {}), 'hash': e['hash']}
            if rows:
                r.update(rows_metrics(rows, e))
            runs.append(r)
    return runs

AGG_KEYS = ['score', 'oz_angle', 'continuity', 'mean_kmh', 'oz_in_kmh', 'oz_out_kmh', 'trans_dur_s', 'trans_below10_s', 'trans_yaw_peak',
            'trans_yaw_mean', 'trans_rpm_drop', 'straight_s', 'gas_mean', 'brake_share', 'first_init_m', 'init_m_mean', 'hand_pulls',
            'angle_rate_rms', 'steer_flips_in_drift', 'above_stock_ceiling_s', 'yaw_acc_p95_dps2', 'max_abs_drift', 'min_clearance_m', 'rear_wall_min_m']

def aggregate(runs):
    by = {}
    for r in runs:
        by.setdefault(r['variant'], []).append(r)
    agg = {}
    for v, rs in by.items():
        a = {'n': len(rs), 'clean': sum(r['clean'] for r in rs), 'finished': sum(r['finished'] for r in rs), 'spins': sum(r['spin'] for r in rs),
             'wall_contacts': sum(r['wall_contacts'] for r in rs), 'judge_contacts': sum(r['judge_contacts'] for r in rs),
             'runs_with_contact': sum(1 for r in rs if r['wall_contacts'] or r['judge_contacts'])}
        for k in AGG_KEYS:
            a[k] = mean([r.get(k) for r in rs])
        trs = [t for r in rs for t in r.get('transitions', []) if t.get('linked')]
        a['linked_transitions'] = len(trs)
        a['all_transitions'] = sum(len(r.get('transitions', [])) for r in rs)
        for k in ('dur_s', 'below10_s', 'yaw_peak_dps', 'v_min_kmh', 'rev_to_opp10_s', 'above_stock_ceiling_s', 'rpm_drop'):
            a['tr_' + k] = mean([t.get(k) for t in trs])
        a['per_profile'] = {}
        for p in ('SAFE', 'PRO', 'CONTENT'):
            ps = [r for r in rs if r['profile'] == p]
            a['per_profile'][p] = {'clean': sum(r['clean'] for r in ps), 'n': len(ps), 'score': mean([r['score'] for r in ps]),
                                   'trans_dur_s': mean([r['trans_dur_s'] for r in ps]), 'below10': mean([r['trans_below10_s'] for r in ps])}
        a['failures'] = [f"{r['profile']} s{r['seed']}: " + ('SPIN ' if r['spin'] else '') + ('DNF ' if not r['finished'] else '') +
                         f"wall {r['wall_contacts']} judge {r['judge_contacts']} contacts at s={r['contact_s']} min clear {r['min_clearance_m']} m"
                         for r in rs if not r['clean']]
        agg[v] = a
    return agg

if __name__ == '__main__':
    runs = load(ROOT, CAR)
    agg = aggregate(runs)
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, f'analysis_{CAR}.json')
    json.dump({'runs': runs, 'agg': agg}, open(out, 'w'), indent=1, default=str)
    order = ['A', 'B', 'C', 'D', 'E1', 'E2', 'F1', 'F2', 'G1', 'G2', 'G3', 'G4', 'H1', 'H2', 'H3', 'I1', 'I2', 'I3', 'J']
    print(f"{'var':4} {'n':>2} {'clean':>5} {'cont':>4} {'spin':>4} {'score':>6} {'OZang':>5} {'tdur':>5} {'b10':>5} {'rev10':>5} {'ypk':>5} {'vmin':>5} {'abvC':>5} {'strt':>5} {'init':>6} {'gas':>5} {'brk':>5} {'rpmdr':>6} {'flips':>5}")
    for v in order:
        if v not in agg: continue
        a = agg[v]
        f = lambda k: '-' if a.get(k) is None else (f"{a[k]:.2f}" if abs(a[k]) < 100 else f"{a[k]:.0f}")
        print(f"{v:4} {a['n']:>2} {a['clean']:>5} {a['runs_with_contact']:>4} {a['spins']:>4} {f('score'):>6} {f('oz_angle'):>5} {f('tr_dur_s'):>5} {f('tr_below10_s'):>5} {f('tr_rev_to_opp10_s'):>5} {f('tr_yaw_peak_dps'):>5} {f('tr_v_min_kmh'):>5} {f('above_stock_ceiling_s'):>5} {f('straight_s'):>5} {f('init_m_mean'):>6} {f('gas_mean'):>5} {f('brake_share'):>5} {f('tr_rpm_drop'):>6} {f('steer_flips_in_drift'):>5}")
