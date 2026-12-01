# Per thread of victory.exe over an interval: CPU by GetThreadTimes (tick-based) against QueryThreadCycleTime (cycle-exact).
import ctypes, sys, time, collections, subprocess
from ctypes import wintypes
k = ctypes.WinDLL('kernel32', use_last_error=True); nt = ctypes.WinDLL('ntdll')
secs = float(sys.argv[1]) if len(sys.argv) > 1 else 30
pid = int(subprocess.check_output('tasklist /FI "IMAGENAME eq victory.exe" /FO CSV /NH', shell=True).decode(errors='replace').split(',')[1].strip('"'))
class TE(ctypes.Structure):
    _fields_ = [('dwSize', wintypes.DWORD), ('cntUsage', wintypes.DWORD), ('th32ThreadID', wintypes.DWORD), ('th32OwnerProcessID', wintypes.DWORD),
                ('tpBasePri', wintypes.LONG), ('tpDeltaPri', wintypes.LONG), ('dwFlags', wintypes.DWORD)]
k.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
k.OpenThread.restype = wintypes.HANDLE
k.GetThreadDescription.argtypes = [wintypes.HANDLE, ctypes.POINTER(ctypes.c_wchar_p)]
k.QueryThreadCycleTime.argtypes = [wintypes.HANDLE, ctypes.POINTER(ctypes.c_uint64)]
k.GetThreadTimes.argtypes = [wintypes.HANDLE] + [ctypes.POINTER(wintypes.FILETIME)] * 4
def tids():
    snap = k.CreateToolhelp32Snapshot(4, 0); e = TE(); e.dwSize = ctypes.sizeof(TE); out = []
    ok = k.Thread32First(wintypes.HANDLE(snap), ctypes.byref(e))
    while ok:
        if e.th32OwnerProcessID == pid: out.append(e.th32ThreadID)
        ok = k.Thread32Next(wintypes.HANDLE(snap), ctypes.byref(e))
    k.CloseHandle(wintypes.HANDLE(snap)); return out
hs = {}
for t in tids():
    h = k.OpenThread(0x0800 | 0x0040, False, t)   # QUERY_LIMITED | QUERY_INFORMATION
    if not h: h = k.OpenThread(0x0800, False, t)
    if h: hs[t] = wintypes.HANDLE(h)
def snap():
    out = {}
    for t, h in hs.items():
        c = ctypes.c_uint64(); f = (wintypes.FILETIME * 4)()
        if k.QueryThreadCycleTime(h, ctypes.byref(c)) and k.GetThreadTimes(h, f[0], f[1], f[2], f[3]):
            ft = lambda x: (x.dwHighDateTime << 32 | x.dwLowDateTime) / 1e4
            out[t] = (c.value, ft(f[2]), ft(f[3]))
    return out
def info(t, h):
    name = ctypes.c_wchar_p(); k.GetThreadDescription(h, ctypes.byref(name)); n = name.value or ''
    start = ctypes.c_void_p(0); nt.NtQueryInformationThread(h, 9, ctypes.byref(start), 8, None)
    return n, start.value or 0
# TSC frequency: the processor's nominal MHz (a spin of our own gave 1.87 GHz on the 3.19 GHz i7-8700, with the machine busy).
import winreg
hz = winreg.QueryValueEx(winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r'HARDWARE\DESCRIPTION\System\CentralProcessor\0'), '~MHz')[0] * 1e6
a = snap(); ta = time.perf_counter(); time.sleep(secs); b = snap(); el = time.perf_counter() - ta
groups = collections.defaultdict(lambda: [0, 0.0, 0.0, 0.0]); rows = []
for t in a:
    if t not in b: continue
    cyc = (b[t][0] - a[t][0]) / hz * 1000; kern = b[t][1] - a[t][1]; user = b[t][2] - a[t][2]
    n, start = info(t, hs[t])
    g = n.rstrip('0123456789-') if n else ('jogo/outros %x' % (start >> 24))
    G = groups[g]; G[0] += 1; G[1] += cyc; G[2] += user; G[3] += kern
    rows.append((cyc, user, kern, t, n or '%x' % start))
print('pid %d, %.1f s, TSC %.2f GHz, threads %d' % (pid, el, hz / 1e9, len(rows)))
print('TOTAL: ciclos %.0f ms (%.2f núcleos); GetThreadTimes user %.0f + kernel %.0f = %.0f ms (%.2f núcleos)' % (
    sum(r[0] for r in rows), sum(r[0] for r in rows) / el / 1000, sum(r[1] for r in rows), sum(r[2] for r in rows), sum(r[1] + r[2] for r in rows), sum(r[1] + r[2] for r in rows) / el / 1000))
for g, (n, cyc, user, kern) in sorted(groups.items(), key=lambda kv: -kv[1][1])[:16]:
    print('  %-28s %3d threads: ciclos %7.0f ms (%.2f núcleos) | tempos user %7.0f kernel %6.0f = %.2f núcleos' % (g[:28], n, cyc, cyc / el / 1000, user, kern, (user + kern) / el / 1000))
print('-- maiores threads')
for cyc, user, kern, t, n in sorted(rows, reverse=True)[:16]:
    print('  %6d %-26s ciclos %6.0f ms | user %6.0f kernel %5.0f' % (t, n[:26], cyc, user, kern))
