"""Выпуклая жидкая поверхность. Форма для Luau и карта света используют одно поле."""
from pathlib import Path
import base64
import numpy as np
import zstandard

root = Path(__file__).resolve().parents[1]
# направление, ширина, высота. Наплывы расходятся от трёх главных устьев.
lobes = [
    (-.70,.20,.63,.36,.176), (-.33,.68,.67,.29,.102),
    (.29,.66,.68,.40,.138), (.86,.26,.41,.26,.118),
    (.48,-.25,.78,.39,.17), (-.22,-.58,.81,.39,.19),
    (-.76,-.55,.29,.23,.089), (.21,-.91,.37,.27,.11),
    (-.13,.14,1,.29,.092), (-.99,-.11,.07,.29,.094),
    (.87,-.56,.04,.32,.13), (-.11,.99,-.07,.23,.076),
    (-.44,-.16,-.87,.36,.145), (.34,.66,-.81,.32,.116),
    (.41,-.41,-.93,.35,.105), (-.71,.56,-.56,.31,.16),
    (-.48,.46,.74,.18,.072), (.27,.17,.94,.20,.108),
    (-.54,-.17,.82,.16,.069), (.056,-.28,.97,.19,.076),
    (.63,.49,.59,.22,.076), (-.75,.65,.32,.24,.091),
    (.64,-.78,.10,.26,.097), (-.48,-.82,.35,.23,.087),
    (-.06,.88,.44,.19,.103), (.96,-.11,.25,.22,.079),
    (-.77,-.32,-.53,.21,.091), (.27,.91,-.33,.2,.08),
]
size = 322
q = (np.arange(size)+.5-size*.5)/(.462*size)
u,v = np.meshgrid(q,-q)
r = np.maximum(.00001,np.hypot(u,v))
theta = np.minimum(r,1)*np.pi*.5
x,y,z = np.sin(theta)*u/r, np.sin(theta)*v/r, np.cos(theta)
pi = np.pi
cos,sin = np.cos,np.sin
n = np.stack((x,y,z))
def unit(a):
    return a / np.maximum(1e-8,np.sqrt(np.sum(a*a,axis=0)))
def dot(a,b):
    return (a*b).sum(axis=0)
def shade(x,y,z):
    # Рельеф большой формы дополняют мелкие складки вязкой плёнки.
    h = np.full_like(x,.946)
    for a,b,c,w,l in lobes:
        d = (a*x+b*y+c*z)/np.sqrt(a*a+b*b+c*c)
        h += l*np.exp((d-1)*2.1/(w*w))
    sx = x + .19*sin(4*y+1.6*x+2*z)+.045*sin(10*y+4*z+2.7*x)
    sy = y + .14*cos(4*x-1.6*y-3*z)+.043*sin(8*x-5*z+2*y)
    f = 13*sy+6*sx+3*cos(4*sx-3*z)+sin(7*x+y*6)
    g = 21*sx-10*sy+5*sin(5*sy+z)+.7*sin(13*sx-4*sy)
    h += .010*sin(f) + .0036*sin(g) + .0013*sin(f*3+cos(g))
    h += .0011*sin(36*sy+15*sx+3*cos(g*.84)+sin(27*x-33*z))
    h += .00034*sin(80*sy-21*sx+4*sin(18*sx+8*sy)+sin(63*y))
    h += .0013*cos(29*sy+18*sx+3*sin(g*.71)) + .00019*sin(77*sx+52*sy+4*cos(f))
    return h, f, g
h,f,g=shade(x,y,z)
grad=[]
for a in np.eye(3):
    ax=a[:,None,None]*.001
    grad.append((shade(*(n+ax))[0]-shade(*(n-ax))[0])*500)
grad=np.stack(grad)
normal=unit(n-(grad-dot(n,grad)*n)/h)
nx,ny,nz=normal
def lobe(d,exp):
    a=unit(np.array(d)[:,None,None])
    return np.maximum(0,dot(normal,a))**exp
def spot(d,exp):
    return np.maximum(0,dot(n,unit(np.array(d)[:,None,None])))**exp
rim=(1-abs(nz))**3
fill=.10+.22*lobe((-.49,.67,.6),3)+.19*lobe((.7,-.5,.4),5)
pool=spot((-.51,-.83,.21),5)+spot((.83,.51,.46),6)
rivulet=(.5+.5*cos(f+1.22*sin(g*.3)))**6
swirl=.50+.5*sin(f*.53-1.4*cos(g*.24))
# Два широких отражения и тонкая рваная кромка под источником света.
hot=.23*rim+.25*lobe((.62,.75,.19),17)+.18*lobe((-.4,-.79,.16),13)
red=fill+.35*pool+.14*swirl+.17*rivulet+.054*cos(g)+.22*rim+hot
spec=.54*lobe((-.45,.62,.66),115)+.72*lobe((-.41,.58,.67),378)
spec+=.11*lobe((-.4,.61,.66),24)+.26*lobe((.64,.12,.76),176)
spec+=.27*lobe((.58,-.72,.27),63)+.25*lobe((-.84,-.51,.19),166)
spec+=.07*rim*rivulet
# Прожилки и капиллярные блики на мокрой плёнке.
vein=(.5+.5*cos(f*1.35+.3*sin(g)+1.4*sin(y*31+cos(x*29))))**16
sheen=(.5+.5*sin(g*.71+sin(f)*.41+.34*sin(43*x-12*y)))**15
spec+=.25*vein*(.12+.88*swirl**2)+.18*sheen*swirl
spec+=.26*lobe((-.07,.42,.93),170)+.36*lobe((.56,-.52,.68),115)
red=red*.87+(.18*sheen+.15*vein+.09)*(.31+.69*swirl)
# Малые блики на неоднородной поверхности у края лужиц.
rng=np.random.default_rng(140)
for _ in range(175):
    a,b=rng.uniform(-.92,.92,2)
    if a*a+b*b>.95: continue
    w=rng.uniform(.005,.024)
    p,q=(u-a)/w,(v-b)/w
    arc=np.exp(-((p+.28)**2*2+(q-.48)**2*6))
    spec+=arc*(.26+.54*rng.random())
    red+=.19*arc-.18*np.exp(-2*(p*p+q*q))
rgb=np.dstack((red*1.09+spec, .013+.049*red**2+.80*spec+.093*hot,
               .037+.063*red**2+.77*spec+.017*rim))
# Чистый угловой участок служит выборкой без фактуры на общей сетке струй.
rgb[r>1.045]=1
pix=np.round(np.clip(rgb,0,1)*255).astype(np.uint8)
pix[:,:,1:]=(np.round(pix[:,:,1:]/2)*2).clip(0,255).astype(np.uint8)
rgba=np.concatenate((pix,np.full((size,size,1),255,dtype=np.uint8)),axis=2)
raw=rgba.tobytes()
packed=base64.b64encode(zstandard.ZstdCompressor(level=17).compress(raw)).decode()
lines=["-- Генератор tools/build_orb_material.py","return {","\tsize="+str(size)+",","\tlobes={"]
for a,b,c,w,l in lobes:
    lines.append(f"\t\t{{Vector3.new({a},{b},{c}).Unit,{2.1/w**2:.8f},{l}}},")
lines += ["\t},",f'\tmap="{packed}",',"}"]
out = root / "src/client/OrbMaterialData.luau"
out.write_text("\n".join(lines)+"\n",encoding="utf-8",newline="\n")
print(out.name,out.stat().st_size,"bytes")
