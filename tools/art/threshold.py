"""Author the eclipse passage from translucent branching streamlines.
No screenshots, background plates or Roblox particle textures are sampled.
"""
from pathlib import Path
import base64,zstandard,numpy as np
from math import sin,cos,tau
ROOT=Path(__file__).resolve().parents[2]
rng=np.random.default_rng(12419)

def plate(name,a):
    h,w=a.shape
    p=np.full((h,w,4),255,dtype='uint8')
    p[:,:,3]=np.clip(a*255+.5,0,255).astype('uint8')
    data=base64.b64encode(zstandard.ZstdCompressor(level=18).compress(p.tobytes())).decode()
    assert len(data)<175000
    print(name,len(data))
    (ROOT/'src/client'/(name+'Data.luau')).write_text('-- Generated with tools/art/threshold.py\nreturn {size=Vector2.new(%d,%d),pixels="%s"}\n'%(w,h,data),encoding='ascii')

# Relative coordinates keep the radial shine on the join, even at phone scale.
y,x=np.mgrid[-1:1:272j,-1:1:480j]
v=y-.19*np.sin(x*3.4+.22)+.078*np.sin(x*6.37)
r=np.hypot(x*.78,v)
t=np.arctan2(v,x*.78)+1.85*r
mass=.0
for j in range(10):
    k=int(rng.integers(2,7))
    travel=k*t+rng.uniform(-4,7)*r+rng.uniform(-3,3)
    mass+=np.sin(travel+rng.uniform(-2,2)*np.sin(travel*2+r*.7)+r*j*.89)*.065
dip=.78*np.exp(-r*r*5)*(1+mass)*.56
for j in range(40):
    height=rng.uniform(-1.56,1.56)
    center=height*(x*x+.121)+rng.uniform(-.12,.12)+.09*np.sin(x*rng.uniform(3.2,9.3)+rng.uniform(-1,1))
    fade=np.exp(-np.power((x-rng.uniform(-.41,.63))/rng.uniform(.23,.77),2))
    thickness=rng.uniform(.016,.145)
    uv=v-center
    dip+=np.exp(-(uv/thickness)**2)*fade*rng.uniform(.028,.127)
    if j%3==2:
        dip+=np.exp(-np.power((uv+thickness*.82)/.006,2))*fade*.36
for j in range(192):
    u,w=rng.uniform(-.94,.97),rng.uniform(-.71,.76)
    intensity=rng.uniform(.015,.39)
    d=(x-u)**2*.81+(v-w)**2
    dip+=np.exp(-d/rng.uniform(.000018,.0002))*intensity
plate('WakeVeil',dip*np.clip((1-np.abs(x))/.28,0,1)*np.clip((1-np.abs(y))/.24,0,1))
y,x=np.mgrid[-1:1:96j,-1:1:96j]
r=np.hypot(x,y)
star=.44*np.exp(-r*4.8)+np.exp(-(r*11)**2)+.61*np.exp(-np.abs(x)*44-np.abs(y)*3)+.78*np.exp(-np.abs(y)*55-np.abs(x)*4)
plate('WakeStar',star*np.maximum(0,1-r**3))
