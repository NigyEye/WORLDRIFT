"""Moonlit banks on the opening screen. Keep the two depths independently editable."""
from pathlib import Path
import math, io, random, base64
import resvg_py, zstandard
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
rng=random.Random(631)
u=rng.uniform
def export(key,body):
    source=f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="576" viewBox="0 0 1024 576">\n'+ '\n'.join(body) + '\n</svg>'
    (ROOT/f"assets/ui/{key}.svg").write_text(source,encoding='utf-8')
    plate=Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=source))).convert('RGBA')
    encoded=base64.b64encode(zstandard.ZstdCompressor(level=18).compress(plate.tobytes())).decode()
    print(key,len(encoded))
    assert len(encoded)<185000
    (ROOT/f"src/client/{key}Data.luau").write_text(f'-- tools/art/gloaming.py\nreturn {{size=Vector2.new({plate.width},{plate.height}),pixels="{encoded}"}}\n',encoding='utf-8')
    plate.save(ROOT/f"qa/runtime/{key}.png")

def path(d,color,opacity=1):
    return f'<path d="{d}" fill="{color}" opacity="{opacity:.2f}"/>'
def line(d,ink,w,op=1):
    return f'<path d="{d}" fill="none" stroke="{ink}" stroke-width="{w:.2f}" opacity="{op:.2f}"/>'
def cone(x,y,h,tint):
    parts=[f'<g transform="translate({x:.1f} {y:.1f}) scale({h/90:.3f})">']
    parts+=[path('M-2 2L0 -92 1 4Z',tint)]
    for i in range(13):
        f=i/12
        for sign in (-1,1):
            k=(f*15+2)*sign*u(.68,1.15)
            j=-90+f*72
            parts+=[path(f'M0 {j:.1f} l{k*.27:.1f} 6 {k*.7:.1f} 5 l{-k*.36:.1f} -1 {k*.45:.1f} 4 {-k:.1f} -4Z',tint)]
    return ''.join(parts+['</g>'])

# Broken reliquary overlooking the pass with a distant secondary line of spires.
ridge=[]
for x,y,k in [(196,339,.77),(74,304,.37),(839,369,.56),(872,318,.81),(928,363,.42)]:
    ridge.append(f'<g transform="translate({x} {y}) scale({k})">')
    ridge.append(path('M-57 105L-60 1 -52 -12 -51 -60 -46 -64 -44 -92 -39 -64 -34 -62 -31 -7 -28 -15 -10 -27 0 -41 7 -36 32 -14 36 -56 41 -64 45 -123 49 -65 54 -63 58 2 72 102Z','#111329'))
    ridge.append(path('M-26 20V-4 Q-20 -17 0 -30 Q20 -17 26 -4 V28Z','#2e2847'))
    for i in (-44,45):
        ridge.append(path(f'M{i-6} 0v-47l3 -13 3 12V0Z','#24203b'))
        ridge.append(line(f'M{i-3} -39v12M{i+2} -39v12','#ce8a88',1.8,.73))
        for yy in (-58,-54,-20,-16,-7,4,11):
            ridge.append(path(f'M{i-13} {yy}l1 3 h23 l2 -3Z','#24213a'))
    ridge.append(line('M-22 15V0Q-16 -15 0 -22Q19 -14 22 0V15','#6e5967',1.5,.51))
    ridge.append(path('M0 -21L2 -12 0 -5 -2 -12Z','#ce8a88'))
    ridge.append('</g>')
for k in range(2):
    tint=['#101328','#0a0d21'][k]
    points=[]
    for x in range(-10,1045,8):
        d=abs(x-512)/512
        y=478+27*k-d**1.25*(228+4*k)+d*15*math.sin(x*.053+2*k)+u(-7,6)
        points.append(f'{x},{y:.1f}')
        if d>.27 and k==0 or d>.47:
            h=u(32,111)*d**1.2
            ridge.append(cone(x,y+15,h,tint))
    ridge.append(path('M-10 590L'+' '.join(points)+'V590Z',tint))
export("PassRuins",ridge)
# Old sakura in front, forked twigs with blossoms only where they are backlit.
near=[]
def sprig(x,y,a,h,r,level,side):
    bend=u(-.31,.31)
    ax=math.cos(a)*h
    ay=math.sin(a)*h
    tx=math.cos(a+bend)*h*.53
    ty=math.sin(a+bend)*h*.53
    nx=-math.sin(a)*r
    ny=math.cos(a)*r
    def point(dx,dy,n):
        return f'{x+dx+n*nx:.2f},{y+dy+n*ny:.2f}'
    near.append(path('M'+point(0,0,1)+'Q'+point(tx,ty,1)+' '+point(ax,ay,.54)+'L'+point(ax,ay,-.63)+'Q'+point(tx,ty,-.93)+' '+point(0,0,-1.1)+'Z','#060817'))
    if r>2:
        near.append(line('M'+point(0,0,side*.96)+'Q'+point(tx,ty,side*.87)+' '+point(ax,ay,side*.51),'#423049',.76,.66))
        near.append(line('M'+point(0,0,side*.55)+'Q'+point(tx,ty,side*.7)+' '+point(ax,ay,side*.12),'#181426',.85))
    if level:
        for i in range(2):
            angle=a+bend+(-1 if i else 1)*u(.14,.66)
            sprig(x+ax,y+ay,angle,h*u(.58,.78),r*(.55 if i else .657),level-1,side)
        if level>3:
            sprig(x+tx,y+ty,a+u(-.82,.8),h*.6,r*.47,level-2,side)
    else:
        for i in range(rng.randint(2,5)):
            col=rng.choice(['#2c2137','#0e101d','#1b1529','#47253e','#66334c'])
            near.append(f'<g transform="translate({x+ax+u(-9,9):.1f} {y+ay+u(-10,10):.1f}) rotate({u(0,360):.1f}) scale({u(.3,1.2):.2f})">'+path('M0 5C-3 2 -7 -2 -2 -5L0 -3 1 -5Q7 -3 0 5Z',col,.84)+'</g>')
for side in [-1,1]:
    sprig(551+side*546,26 if side<0 else -35,.49 if side<0 else 2.45,154,15,5,side)
    sprig(512+side*547,279 if side<0 else 294,-1.03 if side<0 else -2,130,21,5,side)
    for i in range(31):
        x=512+side*u(290,535)
        y=542-u(2,34)-.0007*(x-512)**2
        near.append(cone(x,y,u(52,151)*((x-512)/512)**2,'#060817'))
near.append(path('M0 274Q76 381 138 392 L155 410 192 425 271 478 Q412 532 516 541 Q749 493 869 416 L935 377 973 337 1030 258 V587H-9Z','#050816'))
export('PassGrove',near)
