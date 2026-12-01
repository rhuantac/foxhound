import csv,re,sys,statistics as st
from datetime import datetime,timedelta
name=sys.argv[1]
rows=[]
for i,l in enumerate(open(name+'-sys.csv',encoding='utf-8-sig')):
    x=l.strip().split(',')
    if i==0 or len(x)!=12: continue
    f=lambda a,b: float(a+'.'+b)
    rows.append((datetime.fromisoformat(x[0][:26]),dict(pages_in_s=float(x[1]),avail_mb=float(x[2]),commit_gb=f(x[3],x[4]),disk_pct=float(x[5]),disk_queue=float(x[6]),disk_read_mb_s=f(x[7],x[8]),pf_s=float(x[9]),ws_gb=f(x[10],x[11]))))
print('samples',len(rows))
stalls=[]
for l in open(name+'.log',encoding='utf-8',errors='replace'):
    m=re.search(r'long frame \d+ at [\d.]+ s: (\d+) ms',l)
    if m and int(m.group(1))>2000:
        stalls.append((datetime.fromisoformat(l[:26])-timedelta(hours=3),int(m.group(1))))
print('stalls >2 s:',len(stalls),'total %.0f s'%(sum(d for _,d in stalls)/1e3))
def rep(tag,vs):
    if not vs: print(tag,'no samples'); return
    f=lambda k:(st.median(v[k] for v in vs),max(v[k] for v in vs))
    print('%-14s n=%4d pages_in/s med %.0f max %.0f | avail MB min %.0f | commit GB max %.1f | disk%% med %.0f max %.0f | queue med %.1f max %.0f | read MB/s med %.1f max %.0f | pf/s med %.0f max %.0f | WS GB max %.1f'%(tag,len(vs),*f('pages_in_s'),min(v['avail_mb'] for v in vs),max(v['commit_gb'] for v in vs),*f('disk_pct'),*f('disk_queue'),*f('disk_read_mb_s'),*f('pf_s'),max(v['ws_gb'] for v in vs)))
rep('whole run',[v for _,v in rows])
ins=[v for ts,v in rows if any(t-timedelta(milliseconds=d)<=ts<=t for t,d in stalls)]
rep('inside stalls',ins)
out=[v for ts,v in rows if v['ws_gb']>8 and not any(t-timedelta(milliseconds=d+1500)<=ts<=t+timedelta(seconds=1.5) for t,d in stalls)]
rep('world, no stall',out)
