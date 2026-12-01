import sys,re,os
for f in sys.argv[1:]:
    p=f+'.log'
    if not os.path.exists(p): continue
    t=open(p,encoding='utf-8',errors='replace').read()
    ls=[l for l in t.split('\n') if 'trial of VICTORY' in l]
    dev=len(re.findall(r'device removed|DEVICE_HUNG|panicked',t))
    print('== %s%s dev/panic=%d'%(f,' NOISY' if os.path.exists(f+'.busy') else '',dev))
    if not ls: print('  (no trial line)'); continue
    l=ls[-1]
    for side in ['ON','OFF']:
        m=re.search(side+r': (\d+) frames, mean ([\d.]+) ms, median ([\d.]+), (\d+) draws/frame; render thread ran ([\d.]+) ms, in submit calls ([\d.]+) ms, preparing ([\d.]+) ms, copies ([\d.]+) ms',l)
        r=re.search(side+r':[^|]*?recording, all threads: ([\d.]+) ms',l)
        if m: print('  %-3s n=%s mean %s med %s draws %s | ran %s submit %s prep %s copies %s rec %s'%(side,*m.groups(),r.group(1) if r else '-'))
