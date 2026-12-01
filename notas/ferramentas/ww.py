# GetWriteWatch(RESET): does its cost go with the range asked or with the pages found written?
import ctypes, time
from ctypes import wintypes
k = ctypes.WinDLL('kernel32', use_last_error=True)
k.VirtualAlloc.restype = ctypes.c_void_p
k.VirtualAlloc.argtypes = [ctypes.c_void_p, ctypes.c_size_t, wintypes.DWORD, wintypes.DWORD]
k.GetWriteWatch.argtypes = [wintypes.DWORD, ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.POINTER(ctypes.c_size_t), ctypes.POINTER(wintypes.DWORD)]
SIZE = 174 << 20
base = k.VirtualAlloc(None, SIZE, 0x1000 | 0x2000 | 0x200000, 4)
assert base
buf = (ctypes.c_char * SIZE).from_address(base)
ctypes.memset(base, 1, SIZE)
pages = SIZE // 4096
out = (ctypes.c_void_p * pages)()
def ask(start, length):
    n = ctypes.c_size_t(pages); g = wintypes.DWORD(0)
    t = time.perf_counter()
    r = k.GetWriteWatch(1, base + start, length, out, ctypes.byref(n), ctypes.byref(g))
    return (time.perf_counter() - t) * 1e6, n.value, r
ask(0, SIZE)
for rng_mb in (1, 16, 100, 174):
    for written in (0, 16, 120, 1000):
        L = rng_mb << 20
        best = []
        for rep in range(7):
            step = max(1, (L // 4096) // max(written, 1))
            for i in range(written):
                p = (i * step) * 4096
                if p < L: buf[p] = b'x'
            us, n, r = ask(0, L)
            best.append(us)
        best.sort()
        print('range %4d MB, %5d pages written: %8.1f us median (found %d, rc %d)' % (rng_mb, written, best[len(best)//2], n, r))
