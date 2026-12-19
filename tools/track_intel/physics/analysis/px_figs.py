#!/usr/bin/env python3
"""PHYSICS EXPERIMENT 1.0 figures (static PNG, light surface). Colour follows the variant in every figure."""
import json, glob, math
import matplotlib; matplotlib.use('Agg')
import matplotlib.pyplot as plt
S = '/tmp/claude-0/s/030147162281/scratchpad'
OUT = '/home/user/Nitro-Wheelz-/docs/dev/track_intel/physics/figures'
COL = {'A': '#257de0', 'B': '#f47230', 'C': '#00b894', 'D': '#f2a600', 'J': '#6a4ce2', 'NOCAP': '#666666'}
NAME = {'A': 'A STOCK', 'B': 'B +15 %', 'C': 'C +30 %', 'D': 'D ADAPTIVE', 'J': 'J D+E2', 'NOCAP': 'no ceiling (diagnostic only)'}
TXT, TXT2, GRID = '#191919', '#666666', '#e6e6e6'
plt.rcParams.update({'font.size': 10, 'axes.edgecolor': TXT2, 'axes.labelcolor': TXT, 'xtick.color': TXT2, 'ytick.color': TXT2,
                     'axes.spines.top': False, 'axes.spines.right': False, 'axes.grid': True, 'grid.color': GRID, 'grid.linewidth': 0.8,
                     'axes.titlesize': 11, 'axes.titleweight': 'bold', 'figure.facecolor': 'white'})
def ceil_dps(v, slide=1.0, scale=1.0):
    return math.degrees(min(max((13.5 + 2.6 * slide) / max(v, 3.0), 0.29), 2.25)) * scale

# ---------- Fig 1: step steer peak yaw vs speed (the ceiling binds at every speed) ----------
man = json.load(open(f'{S}/px/man/manoeuvres_a86_kaiju.json'))['variants']
fig, ax = plt.subplots(figsize=(7.2, 4.2), dpi=150)
for v in ['NOCAP', 'C', 'B', 'A']:
    ss = man[v]['stepsteer']
    xs = [p['kmh'] for p in ss]; ys = [p['yaw_peak_dps'] for p in ss]
    ax.plot(xs, ys, color=COL[v], lw=2, ls='--' if v == 'NOCAP' else '-', marker='o', ms=6, mec='white', mew=1.5)
    ax.annotate(NAME[v], (xs[-1], ys[-1]), xytext=(8, 0), textcoords='offset points', va='center', color=TXT, fontsize=9)
xs = list(range(40, 141, 5))
ax.plot(xs, [ceil_dps(x / 3.6, slide=0.0) for x in xs], color=COL['A'], lw=1, ls=':', alpha=0.9)
ax.annotate('production ceiling, grip (slide 0)', (60, ceil_dps(60 / 3.6, 0.0)), xytext=(-10, -22), textcoords='offset points', color=TXT2, fontsize=8)
ax.set_xlim(35, 175); ax.set_ylim(0, 95)
ax.set_xlabel('speed at the step (km/h)'); ax.set_ylabel('peak yaw rate (°/s)')
ax.set_title('KAIJU step steer: peak yaw = the yaw ceiling at every speed', loc='left')
fig.text(0.01, 0.01, 'Full-lock step steer from straight running, pure drive model. D and J equal A here (no direction change). Source: manoeuvres.gd', color=TXT2, fontsize=7.5)
fig.tight_layout(rect=(0, 0.03, 1, 1)); fig.savefig(f'{OUT}/fig1_stepsteer_ceiling.png'); plt.close(fig)

# ---------- Fig 2: swing time vs speed: ceiling lower bound + measured open-loop swings ----------
def swings(path):
    out = []
    d = json.load(open(path))
    for w in d['windows']:
        if w['a_max_pos_err_m'] > 0.05:
            continue
        for v in ['A', 'C', 'D']:
            rows = w['variants'].get(v)
            if not rows: continue
            b = [r[1] for r in rows]
            zc = next((i for i in range(1, len(b)) if b[i-1] != 0 and (b[i-1] > 0) != (b[i] > 0) and max(abs(x) for x in b[max(0, i-120):i]) >= 10), None)
            if zc is None: continue
            old = 1 if b[zc-1] > 0 else -1
            t0 = next((i for i in range(zc, -1, -1) if b[i] * old >= 20), None)
            t1 = next((i for i in range(zc, len(b)) if b[i] * (-old) >= 20), None)
            if t0 is None or t1 is None: continue
            out.append((v, rows[zc][2] * 3.6, (t1 - t0) / 120.0))
    return out
pts = []
for f in sorted(glob.glob(f'{S}/px/ol/*/open_loop_*.json')):
    pts += swings(f)
fig, ax = plt.subplots(figsize=(7.2, 4.2), dpi=150)
xs = list(range(40, 131, 2))
for v, sc, lab in [('A', 1.0, 'bound, production ceiling'), ('C', 1.3, 'bound, +30 % (C; D and J while the gate is open)')]:
    ys = [40.0 / ceil_dps(x / 3.6, 1.0, sc) for x in xs]
    ax.plot(xs, ys, color=COL[v], lw=2)
    ax.annotate(lab, (xs[-1], ys[-1]), xytext=(-4, 8 if v == 'A' else -16), textcoords='offset points', ha='right', color=TXT, fontsize=8.5)
for v, mk, sz in [('A', 'o', 46), ('C', 's', 95), ('D', 'D', 34)]:
    p = [q for q in pts if q[0] == v]
    if v == 'C':
        ax.scatter([q[1] for q in p], [q[2] for q in p], s=sz, facecolor='none', edgecolor=COL[v], marker=mk, linewidth=2, zorder=3,
                   label=f'measured, {NAME[v]} (n={len(p)})')
    else:
        ax.scatter([q[1] for q in p], [q[2] for q in p], s=sz, color=COL[v], marker=mk, edgecolor='white', linewidth=1.2, zorder=4,
                   label=f'measured, {NAME[v]} (n={len(p)})')
ax.set_xlim(40, 130); ax.set_ylim(0, 2.6)
ax.set_xlabel('speed at the drift reversal (km/h)'); ax.set_ylabel('time from +20° to −20° drift (s)')
ax.set_title('Direction change time vs speed: yaw-ceiling bound and measured swings', loc='left')
ax.legend(frameon=False, loc='upper left', fontsize=8.5)
fig.text(0.01, 0.01, 'Bound = 40° drift change / yaw ceiling (sliding, path held). Measured: identical V3 inputs, KAIJU, Ferropolis (open loop).\nC squares are hollow: D equals C in most windows (its gate opens for the whole swing).', color=TXT2, fontsize=7.2)
fig.tight_layout(rect=(0, 0.06, 1, 1)); fig.savefig(f'{OUT}/fig2_swing_time_vs_speed.png'); plt.close(fig)
json.dump(pts, open(f'{S}/px/fig2_points.json', 'w'))

# ---------- Fig 3: telemetry of one transition (OZ4 -> OZ5, PRO s1, identical inputs) ----------
d = json.load(open(f'{S}/px/ol/a86_kaiju_PRO_s1/open_loop_a86_kaiju_PRO_s1.json'))
w = min(d['windows'], key=lambda w: abs(w['s'] - 500))
fig, (a1, a2) = plt.subplots(2, 1, figsize=(7.2, 6.0), dpi=150, sharex=True)
t0 = w['variants']['A'][0][0]
for v in ['A', 'B', 'C', 'D']:
    rows = w['variants'][v]
    t = [(r[0] - t0) / 120.0 for r in rows]
    a1.plot(t, [r[1] for r in rows], color=COL[v], lw=2)
    a2.plot(t, [abs(r[3]) for r in rows], color=COL[v], lw=2)
    a1.annotate(NAME[v], (t[-1], rows[-1][1]), xytext=(6, 0), textcoords='offset points', va='center', fontsize=8.5, color=TXT)
rows = w['variants']['A']
t = [(r[0] - t0) / 120.0 for r in rows]
a2.plot(t, [r[4] for r in rows], color=TXT2, lw=1.2, ls='--')
a2.annotate('production yaw ceiling', (t[30], rows[30][4]), xytext=(0, 8), textcoords='offset points', fontsize=8, color=TXT2)
g = [r[8] for r in w['variants']['D']]
on = [i for i, x in enumerate(g) if x > 0.01]
if on:
    for a in (a1, a2):
        a.axvspan(t[on[0]], t[on[-1]], color=COL['D'], alpha=0.10, lw=0)
    a1.annotate('D gate open', (t[on[0]], 44), fontsize=8, color=TXT2)
a1.axhline(0, color=TXT2, lw=0.8)
a1.set_ylabel('drift angle (°)'); a2.set_ylabel('|yaw rate| (°/s)'); a2.set_xlabel('time (s), identical recorded inputs')
a1.set_title(f'KAIJU PRO, Ferropolis OZ4 → OZ5 (s = {w["s"]:.0f} m): one transition, four variants', loc='left')
a1.set_xlim(0, t[-1] + 0.6)
fig.text(0.01, 0.01, 'Open loop: the frozen V3 driver\'s inputs recorded under STOCK, replayed unchanged. A replays the record within 0.0007 m.', color=TXT2, fontsize=7.5)
fig.tight_layout(rect=(0, 0.03, 1, 1)); fig.savefig(f'{OUT}/fig3_transition_telemetry.png'); plt.close(fig)

# ---------- Fig 4: controllability in the Academy (S-bend lateral error, recovery overshoot) ----------
ms = json.load(open(f'{S}/px/man_summary.json'))
order = ['A', 'B', 'C', 'D', 'E1', 'E2', 'F1', 'F2', 'G1', 'G2', 'G3', 'G4', 'H1', 'H2', 'H3', 'I1', 'I2', 'I3', 'J', 'NOCAP']
fig, (a1, a2) = plt.subplots(1, 2, figsize=(7.6, 5.6), dpi=150, sharey=True)
ys = list(range(len(order)))[::-1]
for ax, key, lab in [(a1, 'sbend_latmax', 'S-bends: max lateral error (m)'), (a2, 'overshoot', 'recovery: heading overshoot (°)')]:
    vals = [ms[v][key] if key in ms[v] else ms[v]['recovery']['overshoot_deg'] for v in order]
    base = vals[0]
    ax.axvline(base, color=COL['A'], lw=1, ls=':')
    for y, v, x in zip(ys, order, vals):
        c = COL.get(v, '#9a9a9a')
        ax.hlines(y, 0, x, color=GRID, lw=2)
        ax.scatter([x], [y], s=50, color=c, edgecolor='white', linewidth=1.5, zorder=3)
        ax.annotate(f'{x:.1f}', (x, y), xytext=(6, 0), textcoords='offset points', va='center', fontsize=7.5, color=TXT)
    ax.set_xlabel(lab); ax.grid(axis='y', visible=False); ax.set_xlim(0, max(vals) * 1.18)
a1.set_yticks(ys); a1.set_yticklabels(order)
a1.set_title('Controllability (Academy manoeuvres, KAIJU)', loc='left')
fig.text(0.01, 0.01, 'Same Academy controller and gains for every variant. Dotted line = A STOCK. Lower = more controllable. NOCAP = diagnostic only, not offered.', color=TXT2, fontsize=7.2)
fig.tight_layout(rect=(0, 0.03, 1, 1)); fig.savefig(f'{OUT}/fig4_controllability.png'); plt.close(fig)
print('figures written', len(pts), 'swing points')
