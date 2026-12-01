import sys,re,os
for f in sys.argv[1:]:
    p=f+'.log'
    if not os.path.exists(p): continue
    t=open(p,encoding='utf-8',errors='replace').read()
    ls=[l for l in t.split('\n') if 'trial of VICTORY' in l]
    dev=len(re.findall(r'device removed|DEVICE_HUNG|panicked',t))
    print('== %s%s dev/panic=%d'%(f,' NOISY' if os.path.exists(f+'.busy') else '',dev))
    if not ls: print('  (no trial line)'); continue
    l=ls[-1]; parts=l.split(' | ')
    def kv(s): return dict(re.findall(r'(\w+)=([-+\w.()]+)',s))
    for part in parts:
        if part.startswith('ON:') or part.startswith('OFF:'):
            d=kv(part); print('  %-4s frames=%s draws=%s frame=%s ran=%s submit=%s prep=%s copies=%s rec=%s cardwait=%s'%(part[:3],d.get('frames'),d.get('draws'),d.get('frame_ms'),d.get('render_ran_ms'),d.get('submit_calls_ms'),d.get('preparing_ms'),d.get('copies_ms'),d.get('recording_ms'),d.get('card_wait_ms')))
        elif part.startswith('ON effect'):
            d=kv(part); print('  FIT  frame=%s ran=%s submit=%s prep=%s rec=%s cardwait=%s (%s)'%(d.get('frame_ms'),d.get('render_ran_ms'),d.get('submit_calls_ms'),d.get('preparing_ms'),d.get('recording_ms'),d.get('card_wait_ms'),d.get('fit')))
        elif part.startswith('adjacent'):
            d=kv(part); print('  PAIR pairs=%s frame=%s'%(d.get('pairs'),d.get('frame_ms')))
        elif part.startswith('left out'):
            print('  '+part[:110])
