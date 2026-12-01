# Árvore de chamadas do VICTORY_PROFILE a partir de uma função (2026-11-28, hipótese 2).
#   python proftree.py <perfil.txt> --exe <victory.exe> --threads victory-submit --root "Host::submit" --depth 4 --min 0.4
# Para cada nó: % das amostras da(s) thread(s), e entre colchetes quanto dele tem o topo da pilha fora do victory.exe
# (espera ou sistema/driver), por módulo.
import argparse, collections, re, sys, importlib.util, os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'prof.py'), encoding='utf-8').read()
src = src[:src.rindex('\nmain()')]
ns = {}
exec(compile(src, 'prof.py', 'exec'), ns)
Symbols = ns['Symbols']

ap = argparse.ArgumentParser()
ap.add_argument('file'); ap.add_argument('--exe', required=True); ap.add_argument('--threads', default='victory-submit')
ap.add_argument('--root', default=''); ap.add_argument('--depth', type=int, default=4); ap.add_argument('--min', type=float, default=0.4)
ap.add_argument('--width', type=int, default=110)
a = ap.parse_args()
sym = Symbols(a.exe)
threads, stacks = {}, []
for line in open(a.file, encoding='utf-8', errors='replace'):
    p = line.rstrip('\n').split(' ', 5)
    if p[0] == 'thread':
        threads[p[1]] = dict(samples=int(p[4]), name=p[5] if len(p) > 5 else '', cpu=int(p[3]))
    elif p[0] == 'stack':
        q = line.rstrip('\n').split(' ', 4)
        stacks.append((q[1], int(q[3]), q[4].split(';') if len(q) > 4 else []))
ids = {i for i, t in threads.items() if t['name'].startswith(a.threads)}
total = sum(threads[i]['samples'] for i in ids)
print('threads %d, amostras %d, cpu %d ms' % (len(ids), total, sum(threads[i]['cpu'] for i in ids)))

def fn(frame):
    m = re.match(r'(.+?)\+(0x[0-9a-f]+)$', frame)
    if not m:
        return frame, False
    mod = m.group(1).lower()
    if mod.startswith('victory.exe') or mod == 'victory':
        n = sym.name(int(m.group(2), 16))
        n = re.sub(r'<.*', '', n) if len(n) > 90 else n
        return n, True
    return mod, False

class Node:
    __slots__ = ('n', 'kids', 'tops', 'self')
    def __init__(self): self.n = 0; self.kids = {}; self.tops = collections.Counter(); self.self = 0
root = Node()
for tid, n, frames in stacks:
    if tid not in ids:
        continue
    names = [fn(f) for f in frames]
    top = names[0][0] if names and not names[0][1] else ''
    ours = [nm for nm, o in reversed(names) if o]   # outermost first
    if a.root:
        k = next((i for i, nm in enumerate(ours) if a.root in nm), None)
        if k is None:
            continue
        ours = ours[k:]
    # collapse recursion-free duplicates in a row
    path = []
    for nm in ours:
        if not path or path[-1] != nm:
            path.append(nm)
    node = root; node.n += n; node.tops[top] += n
    for nm in path[:a.depth]:
        node = node.kids.setdefault(nm, Node()); node.n += n; node.tops[top] += n
    if len(path) <= a.depth:
        node.self += n

def show(node, name, depth):
    pct = 100 * node.n / total
    if pct < a.min:
        return
    tops = ', '.join('%s %.1f' % (k or 'victory', 100 * v / total) for k, v in node.tops.most_common(4))
    print('%s%5.1f%%  %s   [%s]' % ('  ' * depth, pct, name[:a.width], tops))
    for k, v in sorted(node.kids.items(), key=lambda kv: -kv[1].n):
        show(v, k, depth + 1)
show(root, a.root or '(tudo)', 0)
