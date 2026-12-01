import sys,re,os
from datetime import datetime
def ts(s): return datetime.fromisoformat(s[:26]).timestamp()
FR=re.compile(r'victory_gpu::host: [\d.]+ fps, ([\d.]+) ms/frame .*?, (\d+) draws/frame')
for f in sys.argv[1:]:
    p=f+'.log'
    if not os.path.exists(p): continue
    lo=-1e18; hi=1e18; rows=[]; world=None
    for l in open(p,encoding='utf-8',errors='replace'):
        if l[:4]!='2026': continue
        if 'world started' in l: world=ts(l)
        m=re.search(r'now in turn (\d+) \((on|off)\)',l)
        if m:
            t=ts(l); k=int(m.group(1)); lo=max(lo,t-20*(k+1)); hi=min(hi,t-20*k)
        m=FR.search(l)
        if m: rows.append((ts(l),float(m.group(1)),int(m.group(2))))
    if lo<-1e17 or not rows: print(f,'no data'); continue
    t0=(lo+hi)/2
    X=[];
    for t,ms,d in rows:
        if world is None or t<world+25 or d<500 or ms>400: continue
        # the line covers ~5 s ending at t: keep only lines whose whole window is in one turn, 2 s after its start
        a=(t-5.5-t0)/20; b=(t-t0)/20
        if int(a)!=int(b) or (a-int(a))*20<2: continue
        X.append((1.0 if int(b)%2==0 else 0.0,d/1000.0,ms))
    n=len(X)
    if n<12: print(f,'too few',n); continue
    # least squares ms = c0 + c1*on + c2*kdraws
    import statistics as st
    def solve(A,y):
        import itertools
        k=len(A[0]); M=[[sum(r[i]*r[j] for r in A) for j in range(k)] for i in range(k)]; v=[sum(r[i]*yy for r,yy in zip(A,y)) for i in range(k)]
        for i in range(k):
            pv=M[i][i]
            for j in range(i,k): M[i][j]/=pv
            v[i]/=pv
            for r in range(k):
                if r!=i:
                    fct=M[r][i]
                    for j in range(i,k): M[r][j]-=fct*M[i][j]
                    v[r]-=fct*v[i]
        return v
    A=[(1.0,x[0],x[1]) for x in X]; y=[x[2] for x in X]
    c=solve(A,y)
    res=[yy-sum(a*b for a,b in zip(r,c)) for r,yy in zip(A,y)]
    s2=sum(e*e for e in res)/(n-3)
    non=sum(x[0] for x in X); noff=n-non
    se=(s2*(1/non+1/noff))**0.5 if non and noff else float('nan')
    don=st.mean(x[1] for x in X if x[0]==1)*1000; doff=st.mean(x[1] for x in X if x[0]==0)*1000
    mon=st.mean(x[2] for x in X if x[0]==1); moff=st.mean(x[2] for x in X if x[0]==0)
    print('%-16s n=%3d (on %d/off %d)  raw ON %.1f ms @%d draws, OFF %.1f @%d  | per 1000 draws %+.1f ms | ON effect at equal draws: %+.1f ms (+-%.1f)'%(f,n,non,noff,mon,don,moff,doff,c[2],c[1],se))
