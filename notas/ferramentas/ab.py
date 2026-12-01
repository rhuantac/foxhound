# Resumo das fases do VICTORY_AB do build nvidia1 (linhas "A/B phase N bits B on [...]: F frames, mean, median, p90,
# D draws a frame"). Só fases no mundo (>= 1000 draws). Para cada combinação de opções: mediana das medianas e dos ms por
# 1.000 draws; e, por volta completa, a diferença de cada combinação contra a fase "nenhuma" da mesma volta (a cena muda
# pouco dentro de uma volta). Uso: python ab.py <log> [min_draws]
import re, statistics as st, sys

PH = re.compile(r'A/B phase (\d+) bits (\d+) on \[([^\]]*)\]: (\d+) frames, mean ([\d.]+) ms, median ([\d.]+), p90 ([\d.]+), (\d+) draws a frame')
path = sys.argv[1]
low = int(sys.argv[2]) if len(sys.argv) > 2 else 1000
phases = []
for l in open(path, encoding='utf-8', errors='replace'):
    m = PH.search(l)
    if m:
        phases.append(dict(n=int(m.group(1)), bits=int(m.group(2)), on=m.group(3).strip() or '(nenhuma)',
                           med=float(m.group(6)), p90=float(m.group(7)), draws=int(m.group(8))))
if not phases:
    sys.exit('no A/B phase lines')
combos = 1 + max(p['bits'] for p in phases)
names = {p['bits']: p['on'] for p in phases}
world = [p for p in phases if p['draws'] >= low]
print('%s: %d phases, %d in the world (>= %d draws), %d combinations' % (path, len(phases), len(world), low, combos))
for b in range(combos):
    x = [p for p in world if p['bits'] == b]
    if x:
        print('  %-55s %2d phases: median %5.1f ms, p90 %5.1f, draws %5d, ms/1000 draws %5.2f'
              % (names.get(b, b), len(x), st.median(p['med'] for p in x), st.median(p['p90'] for p in x),
                 st.median(p['draws'] for p in x), st.median(p['med'] / p['draws'] * 1000 for p in x)))
# Pares dentro da mesma volta: ms/1000 draws de cada combinação dividido pelo da fase 0 da volta.
rounds = {}
for p in world:
    rounds.setdefault(p['n'] // combos, {})[p['bits']] = p
for b in range(1, combos):
    r = [v[b]['med'] / v[b]['draws'] / (v[0]['med'] / v[0]['draws']) for v in rounds.values() if 0 in v and b in v]
    d = [v[b]['med'] - v[0]['med'] for v in rounds.values() if 0 in v and b in v]
    if r:
        print('  %-55s vs nenhuma na mesma volta (%d voltas): ms/1000 draws x%.3f (mediana), frame %+.1f ms (mediana)'
              % (names.get(b, b), len(r), st.median(r), st.median(d)))
