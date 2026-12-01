# Tempo de frame por janela de 3 min no mundo, com RAM livre e VRAM acima do orçamento, para comparar rodadas longas
# (2026-11-28). Uso: python fases.py <log> [<log> ...]
import os, re, sys
from datetime import datetime

FR = re.compile(r'^(\S+)Z\s+INFO victory_gpu::host: [\d.]+ fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?, (\d+) draws/frame')
MEM = re.compile(r'^(\S+)Z .*memory: (\d+) MB private \((\d+) MB of it in memory; the PC has (\d+) MB free')
CARD = re.compile(r'^(\S+)Z .*video memory as the system counts it.*?budget (\d+) MB, in use (\d+) MB')

def ts(s):
    return datetime.fromisoformat(s[:26])

for f in sys.argv[1:]:
    fr = []; mem = []; card = []; stalls = 0
    for l in open(f, encoding='utf-8', errors='replace'):
        m = FR.match(l)
        if m and int(m.group(4)) >= 1000:
            fr.append((ts(m.group(1)), float(m.group(2)), int(m.group(4)))); continue
        m = MEM.match(l)
        if m:
            mem.append((ts(m.group(1)), int(m.group(4)))); continue
        m = CARD.match(l)
        if m:
            card.append((ts(m.group(1)), int(m.group(3)), int(m.group(2)))); continue
        if 'framelog: long frame ' in l:
            stalls += 1
    if not fr:
        print(f, 'no world frames'); continue
    w0 = fr[0][0]; end = (fr[-1][0] - w0).total_seconds()
    print('== %s  world %.0f s, long-frame lines %d' % (os.path.basename(f), end, stalls))
    for a in range(0, int(end) + 1, 180):
        x = [(v, d) for t, v, d in fr if a <= (t - w0).total_seconds() < a + 180]
        if not x:
            continue
        ms = sorted(v for v, d in x); r = sorted(v / d * 1000 for v, d in x)
        fm = [v for t, v in mem if a <= (t - w0).total_seconds() < a + 180]
        cu = [u - b for t, u, b in card if a <= (t - w0).total_seconds() < a + 180]
        print('  %4d-%4ds: %3d lines, median %4.0f ms, p90 %4.0f, draws %5d, ms/1000 draws %4.1f | PC free min %s | VRAM vs budget max %s MB'
              % (a, a + 180, len(x), ms[len(ms) // 2], ms[int(len(ms) * .9)], sorted(d for v, d in x)[len(x) // 2],
                 r[len(r) // 2], min(fm) if fm else '-', ('%+d' % max(cu)) if cu else '-'))
