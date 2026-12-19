#!/usr/bin/env python3
"""Per-phase and per-run tables (markdown) from the closed-loop analyses."""
import json, statistics as st, sys
S = '/tmp/claude-0/s/030147162281/scratchpad'
def mean(xs):
    xs = [x for x in xs if x is not None]
    return round(st.mean(xs), 2) if xs else None
def f(x, d=1):
    return '–' if x is None else (f'{x:.{d}f}' if isinstance(x, (int, float)) else str(x))
out = []
for car, path, vs in [('KAIJU', f'{S}/px/cl/analysis_a86_kaiju.json', ['A','B','C','D','E1','E2','F1','F2','G1','G2','G3','G4','H1','H2','H3','I1','I2','I3','J']),
                      ('KITSUNE', f'{S}/px/clxall/analysis_a86_kitsune.json', ['A','C','D','J']),
                      ('LADA', f'{S}/px/clxall/analysis_red.json', ['A','C','D','J'])]:
    runs = json.load(open(path))['runs']
    out.append(f'\n#### {car}: per phase (mean over runs; transitions = linked drift-to-drift changes)\n')
    out.append('| var | runs | clean | APPROACH zone entry km/h | INITIATION m before zone (mean) | first zone m | DIRECTION CHANGE s | below 10° s | peak yaw °/s | min km/h | RPM drop | yaw above stock ceiling s/run | SUSTAINED zone angle ° | drift continuity | steer flips | rear < 0.3 m zones/run | EXIT zone exit km/h | straightening s |')
    out.append('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|')
    for v in vs:
        rr = [r for r in runs if r['variant'] == v]
        if not rr: continue
        tr = [t for r in rr for t in r.get('transitions', []) if t.get('linked')]
        zin = mean([z['in_kmh'] for r in rr for z in r['zones']]); zout = mean([z['out_kmh'] for r in rr for z in r['zones']])
        rw = [z['rear_wall_m'] for r in rr for z in r['zones'] if z.get('rear_wall_m') is not None]
        out.append(f"| {v} | {len(rr)} | {sum(1 for r in rr if r['clean'])} | {f(zin)} | {f(mean([r['init_m_mean'] for r in rr]))} | {f(mean([r['first_init_m'] for r in rr]))} | "
                   f"{f(mean([t.get('dur_s') for t in tr]),2)} | {f(mean([t.get('below10_s') for t in tr]),2)} | {f(mean([t.get('yaw_peak_dps') for t in tr]))} | {f(mean([t.get('v_min_kmh') for t in tr]))} | {f(mean([t.get('rpm_drop') for t in tr]),0)} | "
                   f"{f(mean([r['above_stock_ceiling_s'] for r in rr]),2)} | {f(mean([r['oz_angle'] for r in rr]))} | {f(mean([r['continuity_drift'] for r in rr]),2)} | {f(mean([r['steer_flips_in_drift'] for r in rr]),1)} | {f(sum(1 for x in rw if x < 0.3)/len(rr),1)} | {f(zout)} | {f(mean([r['straight_s'] for r in rr]),2)} |")
    out.append(f'\n#### {car}: every run (no averaging)\n')
    out.append('| var | profile | seed | finished | clean | contacts (s m) | spin | score | linked transitions: s, min km/h, gate | straightening s | min clearance m |')
    out.append('|---|---|---|---|---|---|---|---|---|---|---|')
    for v in vs:
        for r in sorted([r for r in runs if r['variant'] == v], key=lambda r: (r['profile'], r['seed'])):
            tr = [t for r2 in [r] for t in r2.get('transitions', []) if t.get('linked')]
            ts = '; '.join(f"{t.get('dur_s')} s, {t.get('v_min_kmh')}, {t.get('gate_max', 0):.1f}" for t in tr) or '–'
            cs = ', '.join(f'{c:.0f}' for c in r['contact_s'][:6]) + (' …' if len(r['contact_s']) > 6 else '') if r['contact_s'] else '–'
            out.append(f"| {v} | {r['profile']} | {r['seed']} | {'yes' if r['finished'] else 'NO'} | {'yes' if r['clean'] else 'no'} | {cs} | {'YES' if r['spin'] else 'no'} | {f(r['score'],1)} | {ts} | {f(r['straight_s'],2)} | {f(r['min_clearance_m'],2)} |")
open(f'{S}/px/phase_tables.md', 'w').write('\n'.join(out) + '\n')
print('\n'.join(out[:30]))
