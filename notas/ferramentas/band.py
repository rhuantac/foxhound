import re,sys,statistics as st
FR=re.compile(r'victory_gpu::host: [\d.]+ fps, ([\d.]+) ms/frame .*?, (\d+) draws/frame')
for p in sys.argv[1:]:
    world=False; a=[]; b=[]
    for l in open(p,encoding='utf-8',errors='replace'):
        if 'world started' in l: world=True
        m=FR.search(l)
        if m and world:
            ms,d=float(m.group(1)),int(m.group(2))
            if 2200<=d<=2500: a.append(ms)
            if 4400<=d<=5600: b.append(ms)
    f=lambda v:'n=%d median %.0f p25 %.0f'%(len(v),st.median(v),st.quantiles(v,n=4)[0]) if len(v)>=4 else 'n=%d'%len(v)
    print('%-14s 2200-2500 draws: %-28s | 4400-5600 draws: %s'%(p,f(a),f(b)))
