# Lê o arquivo do VICTORY_PROFILE (victory-loader/src/profile.rs) e resume por função, com nomes do PDB.
#   python prof.py <perfil.txt> [--threads victory-list] [--exe C:\dev\VIctory-NVIDIA\target\diag\victory.exe] [--top 40]
# Saída: por grupo de threads, amostras por função "própria" (o quadro mais interno do victory.exe; os quadros
# de sistema acima dele dizem se esperava) e "inclusiva" (a função aparece em qualquer ponto da pilha).
import argparse, collections, ctypes, re, sys
from ctypes import wintypes

DBGHELP = r"C:\Program Files (x86)\Windows Kits\10\Debuggers\x64\dbghelp.dll"


class SYMBOL_INFO(ctypes.Structure):
    _fields_ = [("SizeOfStruct", wintypes.ULONG), ("TypeIndex", wintypes.ULONG), ("Reserved", ctypes.c_uint64 * 2),
                ("Index", wintypes.ULONG), ("Size", wintypes.ULONG), ("ModBase", ctypes.c_uint64),
                ("Flags", wintypes.ULONG), ("Value", ctypes.c_uint64), ("Address", ctypes.c_uint64),
                ("Register", wintypes.ULONG), ("Scope", wintypes.ULONG), ("Tag", wintypes.ULONG),
                ("NameLen", wintypes.ULONG), ("MaxNameLen", wintypes.ULONG), ("Name", ctypes.c_char * 1024)]


class Symbols:
    BASE = 0x140000000

    def __init__(self, exe):
        self.d = ctypes.WinDLL(DBGHELP, use_last_error=True)
        self.h = wintypes.HANDLE(0x1234)
        self.d.SymSetOptions(0x2 | 0x80000000)  # UNDNAME | DEBUG
        import os
        self.d.SymInitialize.argtypes = [wintypes.HANDLE, ctypes.c_char_p, wintypes.BOOL]
        self.d.SymInitialize(self.h, os.path.dirname(exe).encode(), False)
        self.d.SymLoadModuleEx.restype = ctypes.c_uint64
        self.d.SymLoadModuleEx.argtypes = [wintypes.HANDLE, wintypes.HANDLE, ctypes.c_char_p, ctypes.c_char_p,
                                            ctypes.c_uint64, wintypes.DWORD, ctypes.c_void_p, wintypes.DWORD]
        if not self.d.SymLoadModuleEx(self.h, None, exe.encode(), None, self.BASE, os.path.getsize(exe), None, 0):
            sys.exit(f"não carregou os símbolos de {exe}: erro {ctypes.GetLastError()}")
        self.d.SymFromAddr.argtypes = [wintypes.HANDLE, ctypes.c_uint64, ctypes.POINTER(ctypes.c_uint64),
                                       ctypes.POINTER(SYMBOL_INFO)]
        self.memo = {}

    def name(self, rva):
        if rva not in self.memo:
            s = SYMBOL_INFO()
            s.SizeOfStruct = ctypes.sizeof(SYMBOL_INFO) - 1024
            s.MaxNameLen = 1000
            disp = ctypes.c_uint64()
            ok = self.d.SymFromAddr(self.h, self.BASE + rva, ctypes.byref(disp), ctypes.byref(s))
            n = s.Name.decode(errors="replace") if ok else f"victory+{rva:#x}(err {ctypes.get_last_error()})"
            n = re.sub(r"::h[0-9a-f]{16}$", "", n)
            self.memo[rva] = n
        return self.memo[rva]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("file")
    ap.add_argument("--threads", default="victory-list", help="prefixo do nome das threads; 'all' = todas; vírgulas separam grupos")
    ap.add_argument("--exe", default=r"C:\dev\VIctory-NVIDIA\target\diag\victory.exe")
    ap.add_argument("--top", type=int, default=40)
    ap.add_argument("--seconds", type=float, default=0, help="duração do perfil, para converter em ms de thread por segundo")
    ap.add_argument("--callers", default="", help="para pilhas cuja função própria contém este texto: as 3 funções seguintes do victory.exe")
    ap.add_argument("--drop", default="", help="descarta pilhas cuja função própria contém este texto (ex.: a espera ociosa)")
    a = ap.parse_args()
    sym = Symbols(a.exe)
    threads, stacks, rounds = {}, [], 0
    for line in open(a.file, encoding="utf-8", errors="replace"):
        p = line.rstrip("\n").split(" ", 5)
        if p[0] == "rounds":
            rounds = int(p[1])
        elif p[0] == "thread":
            threads[p[1]] = dict(start=p[2], cpu=int(p[3]), samples=int(p[4]), name=p[5] if len(p) > 5 else "")
        elif p[0] == "stack":
            q = line.rstrip("\n").split(" ", 4)
            stacks.append((q[1], int(q[3]), q[4].split(";") if len(q) > 4 else []))
    print(f"rodadas={rounds} threads={len(threads)} pilhas={len(stacks)}")
    by_name = collections.Counter()
    for t in threads.values():
        by_name[re.sub(r"[-\d]+$", "", t["name"]) or t["start"]] += t["cpu"]
    print("CPU por grupo de threads (ms no perfil):", ", ".join(f"{n}={c}" for n, c in by_name.most_common(25)))

    def fn(frame):
        m = re.match(r"(.+?)\+(0x[0-9a-f]+)$", frame)
        if not m:
            return frame, False
        mod = m.group(1).lower()
        if mod.startswith("victory.exe") or mod == "victory":
            return sym.name(int(m.group(2), 16)), True
        return (mod if "image" not in mod else "JOGO") , False

    for group in a.threads.split(","):
        ids = {i for i, t in threads.items() if group == "all" or t["name"].startswith(group) or (not t["name"] and group in t["start"])}
        total = sum(threads[i]["samples"] for i in ids)
        if not total:
            print(f"\n== {group}: nenhuma thread"); continue
        cpu = sum(threads[i]["cpu"] for i in ids)
        own, incl, waits = collections.Counter(), collections.Counter(), collections.Counter()
        seen = dropped = 0
        chain = collections.Counter()
        for tid, n, frames in stacks:
            if tid not in ids:
                continue
            names = [fn(f) for f in frames]
            first = next((nm for nm, ours in names if ours), None)
            if a.drop and first and a.drop in first:
                dropped += n
                continue
            seen += n
            top = names[0][0] if names else "?"
            top_sys = bool(names) and not names[0][1]
            key = first or top
            own[(key, top if top_sys else "")] += n
            waits["espera/sistema (topo fora do victory.exe): " + top if top_sys else "rodando no victory.exe"] += n
            if a.callers and first and a.callers in first:
                ours_only = [nm for nm, ours in names if ours]
                chain[" < ".join(x[:60] for x in ours_only[1:4])] += n
            for nm in {nm for nm, ours in names if ours}:
                incl[nm] += n
        print(f"\n== {group}: {len(ids)} threads, {total} amostras ({seen} com pilha), {cpu} ms de CPU")
        if a.drop:
            print(f"   descartadas por --drop: {dropped} amostras; percentuais abaixo são das {seen} restantes")
        print("-- topo da pilha")
        for k, n in waits.most_common(12):
            print(f"  {100*n/seen:5.1f}%  {k}")
        print("-- própria (função mais interna do victory.exe | quadro de sistema no topo)")
        for (k, top), n in own.most_common(a.top):
            print(f"  {100*n/seen:5.1f}%  {k[:150]}" + (f"   | {top}" if top else ""))
        if a.callers:
            print(f"-- quem chama {a.callers}")
            for k, n in chain.most_common(25):
                print(f"  {100*n/seen:5.1f}%  {k}")
        print("-- inclusiva")
        for k, n in incl.most_common(a.top):
            print(f"  {100*n/seen:5.1f}%  {k[:150]}")


main()
