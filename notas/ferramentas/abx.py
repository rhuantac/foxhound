# Fases do VICTORY_AB com a conta da thread de envio por fase (2026-11-28, hipótese 2).
# Para cada fase "A/B phase N bits B on [...]" no mundo, junta as linhas por segundo que caem dentro dela
# (descontando os 2 primeiros segundos) e tira a mediana de cada número; depois, por combinação, a mediana
# das fases e a diferença pareada de cada número contra a fase "nenhuma" da mesma volta.
# Com vários logs (mesmos switches, na mesma ordem) as voltas de todos entram juntas.
# No fim: o efeito de cada switch sozinho usando todas as fases da volta (metade com ele, metade sem), com erro padrão.
# Uso: python abx.py <log> [<log> ...] [min_draws]
import re, statistics as st, sys
from datetime import datetime

PH = re.compile(r'^(\S+)Z .*A/B phase (\d+) bits (\d+) on \[([^\]]*)\]: (\d+) frames, mean ([\d.]+) ms, median ([\d.]+), p90 ([\d.]+), (\d+) draws a frame')
NUM = re.compile(r'-?\d+(?:\.\d+)?')
# nome -> (texto que identifica a linha, {coluna: índice do número depois do texto})
LINES = {
    'sub': ('preparing per frame, the submitting thread:', dict(
        total=0, ask=1, ask_find=2, under=3, steps=4, refresh=5, flushes=6, refreshes=7, nothing=8, wide=9, one=10,
        one_n=11, fills=12, snaps=13, card=14, send=15, lock=16, plan=17, flights=18, heaps=19, heaps_end=20, after=21)),
    'queue': ('submissions prepared by a thread of ours, per frame', dict(
        subs=0, in_line=2, worked=4, taking=5, room=6, title_at_presents=7)),
    'thin': ('list calls translated by threads of ours per frame', dict(calls=0, transl=1)),
    'clock': ("the card's clock per frame: nothing of ours queued", dict(idle=0, idle_busy=2)),
    'relay': ('the relay per frame', dict(relay_wait=4, fetch=5, landing=6)),
    'ask': ('asking about title memory per frame, all threads:', dict(askings=0, ask_mb=1, ask_ms=2, pages=3, guards_wait=12, protect=13)),
    'frame': ('fps, ', dict(ms=0, prep=1)),
    'extra': ('submit extras per frame', None),
}


def ts(s):
    return datetime.fromisoformat(s[:26])


def read(path, low):
    phases, rows = [], []
    for l in open(path, encoding='utf-8', errors='replace'):
        if l[:4] != '2026':
            continue
        m = PH.match(l)
        if m:
            phases.append(dict(t=ts(m.group(1)), n=int(m.group(2)), bits=int(m.group(3)), on=m.group(4).strip() or '(nenhuma)',
                               mean=float(m.group(6)), med=float(m.group(7)), p90=float(m.group(8)), draws=int(m.group(9)),
                               frames=int(m.group(5))))
            continue
        for name, (text, cols) in LINES.items():
            k = l.find(text)
            if k < 0:
                continue
            if name == 'frame' and 'victory_gpu::host: ' not in l:
                continue
            tail = l[k + len(text):] if name != 'frame' else l[l.find('host: ') + 6:]
            if name == 'frame':
                nums = [float(x) for x in NUM.findall(tail)][1:]
            elif name == 'extra':
                rows.append((ts(l), name, {a: float(b) for a, b in re.findall(r'([a-z_]+) (-?[\d.]+)', tail)}))
                break
            else:
                nums = [float(x) for x in NUM.findall(re.sub(r'VICTORY_[A-Z_0-9]+(=\d+)?', '', tail))]
            try:
                rows.append((ts(l), name, {c: nums[i] for c, i in cols.items()}))
            except IndexError:
                pass
            break
    prev = None
    for p in phases:
        p['vals'] = {}
        if prev is not None:
            acc = {}
            for t, name, d in rows:
                if (t - prev).total_seconds() > 2.5 and t <= p['t']:
                    for c, v in d.items():
                        acc.setdefault(name + '.' + c, []).append(v)
            p['vals'] = {c: st.median(v) for c, v in acc.items()}
            p['vals']['phase.mean'] = p['mean']
            p['vals']['phase.median'] = p['med']
            p['vals']['phase.p90'] = p['p90']
        prev = p['t']
    world = [p for p in phases if p['draws'] >= low and p['vals']]
    print('%s: %d phases, %d in the world (>= %d draws)' % (path, len(phases), len(world), low))
    return world


def se(x):
    return st.stdev(x) / len(x) ** 0.5 if len(x) > 1 else float('nan')


def main():
    args = sys.argv[1:]
    low = 2000
    if args and args[-1].isdigit():
        low = int(args.pop())
    world, rounds = [], {}
    for path in args:
        w = read(path, low)
        if not w:
            continue
        combos = 1 + max(p['bits'] for p in w)
        for p in w:
            rounds.setdefault((path, p['n'] // combos), {})[p['bits']] = p
        world += w
    if not world:
        sys.exit('no A/B phase lines in the world')
    combos = 1 + max(p['bits'] for p in world)
    names = {p['bits']: p['on'] for p in world}
    cols = sorted({c for p in world for c in p['vals']})
    for b in range(combos):
        x = [p for p in world if p['bits'] == b]
        if not x:
            continue
        print('\n== %s: %d fases; frame mediana %.1f ms, draws %d, ms/1000 draws %.2f' % (
            names.get(b, b), len(x), st.median(p['med'] for p in x), st.median(p['draws'] for p in x),
            st.median(p['med'] / p['draws'] * 1000 for p in x)))
        pairs = [(v[b], v[0]) for v in rounds.values() if 0 in v and b in v] if b else []
        if pairs:
            dm = [p['med'] - q['med'] for p, q in pairs]
            da = [p['mean'] - q['mean'] for p, q in pairs]
            print('   pareado contra nenhuma (%d voltas): mediana do frame %+.2f ms (média das voltas %+.2f ± %.2f); média do frame %+.2f ms (média das voltas %+.2f ± %.2f); ms/1000 draws x%.3f' % (
                len(pairs), st.median(dm), st.mean(dm), se(dm), st.median(da), st.mean(da), se(da),
                st.median(p['med'] / p['draws'] / (q['med'] / q['draws']) for p, q in pairs)))
        out = []
        for c in cols:
            v = [p['vals'][c] for p in x if c in p['vals']]
            if not v:
                continue
            s = '%s %.1f' % (c, st.median(v))
            d = [p['vals'][c] - q['vals'][c] for p, q in pairs if c in p['vals'] and c in q['vals']]
            if d:
                s += ' (%+.1f)' % st.median(d)
            out.append(s)
        for i in range(0, len(out), 6):
            print('   ' + '; '.join(out[i:i + 6]))
    # Efeito de cada switch com todas as fases de cada volta completa.
    full = [v for v in rounds.values() if len(v) == combos]
    switches = max(1, combos.bit_length() - 1)
    if combos > 2 and full:
        print('\n== efeito de cada switch, voltas completas (%d): média das fases com ele menos a das fases sem, por volta; média ± erro padrão' % len(full))
        for k in range(switches):
            label = next((names[b] for b in names if b == 1 << k), 'bit %d' % k)
            for key in ('phase.median', 'phase.mean', 'phase.p90', 'frame.ms', 'sub.total', 'queue.worked', 'thin.transl', 'extra.sweep'):
                d = []
                for v in full:
                    on = [v[b]['vals'].get(key) for b in v if b >> k & 1]
                    off = [v[b]['vals'].get(key) for b in v if not b >> k & 1]
                    if None in on or None in off:
                        continue
                    d.append(st.mean(on) - st.mean(off))
                if d:
                    print('   %-28s %-14s %+6.2f ± %.2f (mediana %+.2f)' % (label, key, st.mean(d), se(d), st.median(d)))


main()
