import re, sys, statistics as st
from datetime import datetime

FR = re.compile(r'^(\S+)Z\s+INFO victory_gpu::host: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?; ([\d.]+) on the GPU; ([\d.]+) copying back.*?, (\d+) draws/frame, dropped \d+ (?:without a host pipeline|draws or dispatches) \((\d+) being made\)')
# Volumes (2026-11-27): the time a frame takes hides waste that only shows as bytes. Our build re-uploaded ~43 GB of
# textures picked by index in minutes where the nvidia1 fork uploaded ~3 GB, and no summary showed it. Always print them.
VOL = re.compile(r'copies [\d.]+ ms ([\d.]+) MB, textures [\d.]+ ms ([\d.]+) MB; .*?copying back ([\d.]+) MB')
PICKED = re.compile(r'textures picked by index: (\d+) uploaded so far \((\d+) MB\), (\d+) waiting')
MEM = re.compile(r'^(\S+)Z .*memory: (\d+) MB private \((\d+) MB of it in memory; the PC has (\d+) MB free')
def ts(s):
    return datetime.fromisoformat(s[:26])

for path in sys.argv[1:]:
    t0 = None; world = None; frames = []; long_w = 0; long_max = 0.0
    dev = []; exc = []; pools = None; lib = None; noroom = 0; lastt = None; drv = 0; endline = None
    vols = []; picked = []; mems = []
    with open(path, encoding='utf-8', errors='replace') as f:
        for line in f:
            if t0 is None and line[:4] == '2026':
                t0 = ts(line)
            if line[:4] == '2026':
                lastt = line[:26]
            if 'world started' in line:
                world = ts(line)
                continue
            m = FR.match(line)
            if m:
                frames.append((ts(m.group(1)), float(m.group(3)), int(m.group(7)), int(m.group(8)), float(m.group(4)), float(m.group(5)), float(m.group(6))))
                v = VOL.search(line)
                if v:
                    vols.append((frames[-1][0], frames[-1][2], float(v.group(1)), float(v.group(2)), float(v.group(3))))
                p = PICKED.search(line)
                if p:
                    picked.append((frames[-1][0], int(p.group(1)), int(p.group(2)), int(p.group(3))))
                continue
            mm = MEM.match(line)
            if mm:
                mems.append((ts(mm.group(1)), int(mm.group(2)), int(mm.group(3)), int(mm.group(4))))
                continue
            if 'framelog: long frame ' in line and world and ts(line) > world:
                long_w += 1
                mm = re.search(r': (\d+) ms \|', line)
                if mm:
                    long_max = max(long_max, float(mm.group(1)))
            l = line.lower()
            if ('device removed' in l or 'device_removed' in l or '887a0005' in l or 'device hung' in l) and len(dev) < 3:
                dev.append(line.strip()[:220])
            if ('exception' in l or 'panicked' in l or 'access violation' in l) and 'copystat' not in l and len(exc) < 5:
                exc.append(line.strip()[:220])
            if 'pools at title frame' in line:
                pools = line.strip()[line.find('pools at'):][:200]
            if 'pipeline library saved' in line:
                lib = line.strip()[line.find('host pipeline'):][:200]
            if 'no room' in l:
                noroom += 1
            if 'drvwatch' in line:
                drv += 1
            if 'ending the title' in line or 'exited' in l:
                endline = line.strip()[:200]
    print('==', path)
    if world is None:
        sel = [x for x in frames if x[2] >= 500]
        print('  NO world-started marker; using >=500 draws/frame')
    else:
        sel = [x for x in frames if x[0] > world]
        print('  world at %.0f s after start; run lasted %.0f s' % ((world - t0).total_seconds(), (ts(lastt) - t0).total_seconds()))
    # skip the first 20 s after the world starts (loading tail)
    if world is not None:
        sel = [x for x in sel if (x[0] - world).total_seconds() > 20]
    if sel:
        ms = sorted(x[1] for x in sel); dr = [x[2] for x in sel]
        q = st.quantiles(ms, n=4)
        print('  world frame lines %d: median %.0f ms, p25 %.0f, p75 %.0f, min %.0f, max %.0f; draws median %d (max %d)'
              % (len(ms), st.median(ms), q[0], q[2], ms[0], ms[-1], st.median(dr), max(dr)))
        heavy = [x[1] for x in sel if x[2] >= 1000]
        if heavy:
            print('  lines with >=1000 draws: %d, median %.0f ms; ms per 1000 draws (median of ratio) %.0f'
                  % (len(heavy), st.median(heavy), st.median([x[1] / x[2] * 1000 for x in sel if x[2] >= 1000])))
        warm = [x for x in sel if x[2] >= 2000 and x[3] <= 20]
        if len(warm) >= 4:
            wm = sorted(x[1] for x in warm); wq = st.quantiles(wm, n=4)
            print('  WARM (>=2000 draws, <=20 pipelines being made) %d lines: median %.0f ms, p25 %.0f; draws median %d; ms/1000 draws %.0f; prep %.0f gpu %.0f back %.0f'
                  % (len(wm), st.median(wm), wq[0], st.median([x[2] for x in warm]), st.median([x[1]/x[2]*1000 for x in warm]),
                     st.median([x[4] for x in warm]), st.median([x[5] for x in warm]), st.median([x[6] for x in warm])))
        else:
            print('  WARM lines: %d (too few)' % len(warm))
        mk = [x[3] for x in sel]
        print('  pipelines being made in world: first %d, last %d; lines with >20: %d' % (mk[0], mk[-1], sum(1 for v in mk if v > 20)))
        start = sel[0][0]
        wv = [x for x in vols if x[0] >= start and x[1] >= 500]
        if wv:
            print('  VOLUMES per frame in world (median): copies %.0f MB, textures %.0f MB, copied back %.1f MB'
                  % (st.median([x[2] for x in wv]), st.median([x[3] for x in wv]), st.median([x[4] for x in wv])))
        wp = [x for x in picked if x[0] >= start]
        if len(wp) >= 2:
            mins = max((wp[-1][0] - wp[0][0]).total_seconds() / 60, 1e-6)
            print('  VOLUMES textures picked by index: %d MB uploaded by the end (%d textures, %d waiting); in world %.0f MB/min, %d textures/min'
                  % (wp[-1][2], wp[-1][1], wp[-1][3], (wp[-1][2] - wp[0][2]) / mins, (wp[-1][1] - wp[0][1]) / mins))
    if mems:
        top = max(mems, key=lambda x: x[1])
        print('  VOLUMES memory: private peak %d MB (%d MB in memory then); PC free at least %d MB; last private %d MB'
              % (top[1], top[2], min(x[3] for x in mems), mems[-1][1]))
    print('  long frames listed after world: %d (max %.0f ms)' % (long_w, long_max))
    print('  device lines:', dev or 'none')
    print('  exceptions/panics:', exc or 'none')
    print('  "no room" lines: %d, drvwatch lines: %d' % (noroom, drv))
    print('  last pools:', pools)
    print('  pipelines:', lib)
    print('  end:', endline)
