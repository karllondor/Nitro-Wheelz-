#!/usr/bin/env python3
"""Manoeuvre summary (Academy-type tests, pure model) for all variants."""
import json, statistics as st
S='/tmp/claude-0/s/030147162281/scratchpad'
a=json.load(open(f'{S}/px/man/manoeuvres_a86_kaiju.json'))['variants']
b=json.load(open(f'{S}/px/manJ/manoeuvres_a86_kaiju.json'))['variants']
same = json.dumps(a['A'], sort_keys=True).replace(str(a['A']['ms']),'') == json.dumps(b['A'], sort_keys=True).replace(str(b['A']['ms']),'')
def strip(d): return {k:v for k,v in d.items() if k!='ms'}
print('determinism A (two runs):', strip(a['A'])==strip(b['A']), ' D:', strip(a['D'])==strip(b['D']), ' E2:', strip(a['E2'])==strip(b['E2']))
allv = dict(a); allv['J'] = b['J']
order=['A','B','C','D','E1','E2','F1','F2','G1','G2','G3','G4','H1','H2','H3','I1','I2','I3','J','NOCAP']
out={}
hdr='var  | eight swing s (R19 S/P/C, R9 S/P/C)            | eight b10 mean | eight vmin | sbend swing R12/20/32/48 | sb b10 | sb latmax | circ sd | hairpin s | rec settle/ovs | spins'
print(hdr)
for v in order:
    if v not in allv: continue
    r=allv[v]
    e=r['eights']; sb=r['sbends']
    es=[e[k].get('swing_s') for k in ['R19_SAFE','R19_PRO','R19_CONTENT','R9_SAFE','R9_PRO','R9_CONTENT']]
    eb=st.mean([e[k]['below10_s'] for k in e if e[k]['below10_s'] is not None]); ev=min(e[k]['v_min_kmh'] for k in e)
    ss=[sb[k].get('swing_s') for k in ['R12','R20','R32','R48'] if k in sb]
    sbb=st.mean([sb[k]['below10_s'] for k in sb if sb[k]['below10_s'] is not None] or [0]); sbl=max(sb[k]['max_lateral_m'] for k in sb)
    spins=sum(1 for k in e if e[k]['spin'])+sum(1 for k in sb if sb[k]['spin'])+int(r['circle']['spin'])+int(r['hairpin']['spin'])+int(r['recovery']['spin'])
    rec=r['recovery']
    fmt=lambda xs:'/'.join('-' if x is None else f'{x:.2f}' for x in xs)
    print(f"{v:5}| {fmt(es):45} | {eb:5.2f} | {ev:5.1f} | {fmt(ss):24} | {sbb:4.2f} | {sbl:5.1f} | {r['circle']['beta_sd_deg']:4.1f} | {r['hairpin']['time_s'] if r['hairpin']['completed'] else 'DNF':>5} | {rec['settle_s']}/{rec['overshoot_deg']} | {spins}")
    out[v]={'eight_swing':es,'eight_b10':round(eb,3),'eight_vmin':ev,'sbend_swing':ss,'sbend_b10':round(sbb,3),'sbend_latmax':sbl,'circle_sd':r['circle']['beta_sd_deg'],
            'hairpin_s':r['hairpin']['time_s'],'hairpin_done':r['hairpin']['completed'],'recovery':rec,'spins':spins,'stepsteer':r['stepsteer']}
json.dump(out, open(f'{S}/px/man_summary.json','w'), indent=1)
