import re,sys
for p in sys.argv[1:]:
    tot=rem=calls=n=0
    for l in open(p,encoding='utf-8',errors='replace'):
        m=re.search(r'long frame \d+ at [\d.]+ s: (\d+) ms',l)
        r=re.search(r'remapping: (\d+) calls ([\d.]+) ms',l)
        if m and r: n+=1; tot+=int(m.group(1)); rem+=float(r.group(2)); calls+=int(r.group(1))
    print('%-24s long frames %4d: %4.0f s stalled, remapping %4.0f s in %7d calls = %.2f ms/call'%(p,n,tot/1e3,rem/1e3,calls,rem/max(calls,1)))
