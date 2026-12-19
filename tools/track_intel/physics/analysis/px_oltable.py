import json, statistics as st
S='/tmp/claude-0/s/030147162281/scratchpad'
a=json.load(open(f'{S}/px/ol/openloop_analysis.json'))
b=json.load(open(f'{S}/px/olJ/openloop_analysis.json'))
order=['A','B','C','D','E1','E2','F1','F2','G1','G2','G3','G4','H1','H2','H3','I1','I2','I3','J']
def windows(src, keys):
    for k in keys:
        for w in src[k]['windows']:
            if w['a_err_m'] <= 0.05:
                yield k, w
rows=[]
# s1 windows (all variants ran on s1 recordings); J from olJ on the same recordings
s1=['PRO s1','SAFE s1','CONTENT s1']
for v in order:
    src = b if v=='J' else a
    sw=[];b10=[];ypk=[];newm=[];hdg=[];pair=[]
    for k,w in windows(src, s1):
        e=w['v'].get(v); A=w['v'].get('A')
        if not e or e.get('swing_s') is None or not A or A.get('swing_s') is None: continue
        sw.append(e['swing_s']); b10.append(e['below10_s']); ypk.append(e['yaw_peak']); newm.append(e['new_max_deg']-A['new_max_deg']); hdg.append(e['heading_dev_end_deg'])
        pair.append(e['swing_s']/A['swing_s'])
    races=[]
    for k in s1:
        r=src[k]['race'].get(v)
        races.append(r)
    m=lambda xs,d=2: round(st.mean(xs),d) if xs else None
    rows.append((v,len(sw),m(sw),m([100*(p-1) for p in pair],1),m(b10),m(ypk,1),m(newm,1),m(hdg,1),races))
print('| var | windows | swing +20°→−20° s | vs A % | below 10° s | peak yaw °/s | extra new-side angle vs A ° | heading off A at window end ° | race replay contacts (PRO/SAFE/CONTENT s1: count @ first s) |')
print('|---|---|---|---|---|---|---|---|---|')
for v,n,sw,pc,b10,ypk,nm,hd,races in rows:
    rc=' / '.join('–' if r is None else ('0' if r['wall_contacts']==0 else f"{r['wall_contacts']} @ {r['first_contact_s']:.0f}") for r in races)
    print(f'| {v} | {n} | {sw} | {pc:+.1f} | {b10} | {ypk} | {nm:+.1f} | {hd} | {rc} |')
# all seeds A-D
print()
keys=list(a.keys())
for v in ['A','B','C','D']:
    pair=[];n=0
    for k,w in windows(a, keys):
        e=w['v'].get(v); A=w['v'].get('A')
        if e and A and e.get('swing_s') and A.get('swing_s'):
            pair.append(e['swing_s']/A['swing_s']); n+=1
    print(v, 'all 9 recordings windows', n, 'swing vs A %', round(100*(st.mean(pair)-1),1), 'min', round(100*(min(pair)-1),1), 'max', round(100*(max(pair)-1),1))
