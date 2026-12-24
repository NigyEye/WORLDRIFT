import json, base64, numpy as np
from pathlib import Path
here=Path(__file__).resolve().parent
a=json.loads((here.parent/'art/atmosphere/Underforge/objects.json').read_text())
batches={}
for o in a['objects']:
    name=o['layer']
    if name.startswith(('Cut','Wear','Hearth','Kiln','Slag','Molten','Spall')):continue
    v,c,f=batches.setdefault(name,([],[],[]))
    n=len(v)
    p=np.asarray(o['p']); tone=np.asarray(o['c']); t=np.asarray(o['f'])
    if not o['smooth']:
        p=p[t.ravel()]
        tone=tone[t.ravel()]
        t=np.arange(len(p)).reshape(-1,3)
    v.extend(p);c.extend(tone);f.extend(t+n)
def code(a,d):
    return base64.b64encode(np.array(a,dtype=d).tobytes()).decode()
out={}
for name,(v,c,f) in batches.items():out[name]=[code(v,'<f4'),code(c,'u1'),code(f,'<u4')]
(here/'scene.json').write_text(json.dumps(dict(batches=out,views=a['views'],lights=a['lights'])))
