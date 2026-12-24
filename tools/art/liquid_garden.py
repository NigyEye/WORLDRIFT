"""Generate the living contents of lobby glass. No external images or network IDs."""
import base64
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter
import zstandard as zstd
from PIL import Image,ImageDraw

ROOT=Path(__file__).resolve().parents[2]
rng=np.random.default_rng(81515)
out=np.zeros((320,512,4),dtype=np.uint8)
y,x=np.mgrid[-1:1:128j,-1:1:128j]
def cube(v):
    return np.expand_dims(v,2)
def ramp(a,b,t):
    return np.array(a)+cube(np.clip(t,0,1))*np.subtract(b,a)
def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)
def rgba(rgb,alpha):
    f=np.dstack((np.clip(rgb,0,255),np.clip(alpha,0,1)*255)).astype('uint8')
    f[alpha<.004,:]=0
    return f
def set_tile(i,rgb,alpha):
    img=Image.fromarray(rgba(rgb,alpha))
    X,Y=i%8*64,i//8*64
    out[Y:Y+64,X:X+64]=np.asarray(img.resize((64,64),Image.Resampling.LANCZOS))
def petal(i,leaf=False):
    # Notched sakura tips, gently curled under one side; irregular serrations on the willow.
    t=(.79-y)/1.57
    u=x+rng.uniform(-.17,.17)*np.sin(t*3.48)+rng.uniform(-.13,.13)*t
    if leaf:
        width=(.32+.076*(i%3))*np.sin(np.clip(t,0,1)*np.pi)**.93
        w=width*(1+.061*np.sin(t*74+np.sign(u)*2))
        cut=t
    else:
        cut=t+.197*np.exp(-np.abs(u)*12)-.098
        w=(.49+.055*(i%3))*np.sin(np.clip(cut,0,1)*np.pi)**.54*(.46+.76*t)
        w*=1+.043*np.cos(14*t+6*u)
    dist=w-abs(u)
    q=u/np.maximum(w,.05)
    alpha=smooth((dist+.004)*48)*smooth(t*18)*smooth((1-cut)*17)
    rib=np.exp(-np.abs(u)*38)
    edge=np.exp(-abs(dist)*27)
    side=np.sin((q+.27)*3.9)*.097+.056*np.cos(6.6*q)
    if leaf:
        veins=np.clip((np.cos(t*42-np.abs(q)*3.7)-.81)*4,0,1)
        rgb=ramp((25,60,55),(180,191,113),.22+.27*q+.36*t+side)
        rgb+=cube(veins*.5+rib+edge*.54)*np.array([104,85,32])
    else:
        veins=np.maximum(0,np.cos(q*16+1.6*t))**9*(1-smooth(t*.99))
        m=.03+.89*t+side-.15*veins+.18*rib+.16*edge
        rgb=ramp((126,34,65),(255,202,213),m)+cube(edge)*np.array([19,24,29])
    rgb+=cube(np.sin(x*77+y*28)*4)
    set_tile(i,rgb,alpha*(.68+.26*smooth(.42+t)-.22*edge))
def drop(i):
    # Concave neck, a little displaced bead and a reflected bright arc.
    k=i%4
    h=.16+.045*k
    u=x+.13*np.sin(3.2*y+.8*k)*(h-y)
    w=.35+.038*(3-k)
    r=np.hypot(u/w,(y-h)/.43)
    neck=(.025+.21*np.exp(-((y+.095)/.27)**2))*(.48+.21*k)
    side=np.maximum((1-r)*w,np.minimum(np.minimum(neck-np.abs(u),y+.51+.096*k),.2-y))
    f=np.maximum(side,0)
    edge=np.exp(-27*abs(side-.06))
    light=np.exp(-((u+.15)/.068)**2-((y-h+.18)/.12)**2)
    rgb=ramp((35,1,14),(196,18,37),.19+.57*smooth(f*3.5)+.23*np.sin(5.2*y-2.8*x))
    rgb+=cube(edge*(.57+.39*y)+light*1.65)*np.array([122,52,49])
    rgb+=cube(np.exp(-((u+.225)/.019)**2-((y-h)/.07)**2))*np.array([112,68,67])
    a=smooth(side*65)
    a=np.maximum(a,smooth(1.7-np.hypot(x-.34,y+.35)*25))
    set_tile(i,rgb,a)
def prism(i):
    # Bevelled frost shard.
    u=x+.161*y
    r=np.maximum(np.abs(u)/(.31+.055*(i%3))+np.abs(y+.066)*.5,np.abs(y)*1.13+np.abs(u)*.83)
    a=smooth((1-r)*38)
    f=np.where(u<0,.45+.25*y,.82-.23*y)
    f=np.where(.76*y-u>.36,.32-y*.16,f)
    f=np.where(-y+u*.36>.41,.5+.51*abs(y),f)
    sharp=(np.exp(-np.abs(1-r)*17)+np.exp(-np.abs(u)*43)+np.exp(-abs(y+u-.54)*40))
    rgb=ramp((16,41,97),(151,214,254),f)+cube(sharp)*np.array([136,151,121])
    set_tile(i,rgb,a)
def stars(i):
    f=np.zeros_like(x)
    w=Image.new("L",(128,128))
    d=ImageDraw.Draw(w)
    last=None
    for px in (-.81,-.44,-.06,.3,.74):
        py=rng.uniform(-.47,.42)
        point=((px+1)*64,(py+1)*64)
        if last: d.line([last,point],163,3)
        last=point
        u,v=abs(x-px),abs(y-py)
        t=rng.uniform(.86,1.77)
        f+=.83*np.exp(-((u+v)*10/t)**2)+.41*np.exp(-(u*u+v*v)*56/t)
        f+=np.exp(-(u*39+v*5)/t)+np.exp(-(v*39+u*5)/t)
    a=np.clip(f+gaussian_filter(np.asarray(w)*.0027,.81),0,1)
    rgb=ramp((100,129,244),(221,251,255),f*.74)
    set_tile(i,rgb,a)
def strand(i):
    v,u=np.mgrid[-1:1:64j,-1:1:256j]
    f=np.zeros_like(u)
    for k in range(13):
        y0=rng.uniform(-.47,.47)
        a=rng.uniform(0,5)
        dy=v-y0+.12*np.sin(u*5+a)+.093*np.cos(7*u)+.07*np.cos(11*u+1.9*y0)
        if i<2:
            f+=np.exp(-abs(dy)*rng.uniform(25,60))*rng.uniform(.43,.88)
        else:
            f+=np.exp(-abs(dy)*rng.uniform(16,54))*rng.uniform(.42,.89)
    alpha=smooth((1-abs(u))*3)*smooth((1-abs(v))*5)*np.minimum(f,1)
    rgb=ramp((83,68,40),(227,188,113),f) if i<2 else ramp((57,0,17),(178,9,24),f)
    x0=i%2*256
    y0=i//2*64+192
    out[y0:y0+64,x0:x0+256]=rgba(rgb,alpha)

for i in range(4):
    petal(i)
    petal(i+4,True)
    drop(i+8)
    prism(i+12)
    stars(i+16)
    strand(i)
    # Partly submerged red beads, including a tight cluster.
    h=.39+.058*i
    r=np.hypot(x,y)
    a=smooth((h-r)*40)
    rim=np.exp(-abs(r-h+.047)*25)
    spec=np.exp(-((x+.22)/.09)**2-((y+.23)/.092)**2)
    rgb=ramp((48,1,14),(185,10,26),.42+.41*y+.23*x+.39*rim)
    rgb+=cube(spec+rim*.27)*np.array([137,81,73])
    set_tile(i+20,rgb,a)
z=zstd.ZstdCompressor(level=17).compress(out.tobytes())
s=base64.b64encode(z).decode()
(ROOT/"src/client/LiquidGardenData.luau").write_text('-- Generated with tools/art/liquid_garden.py\nreturn "'+s+'"\n',encoding="utf-8")
path=ROOT/"qa/runtime"
path.mkdir(parents=True,exist_ok=True)
base=Image.new('RGBA',(512,320),(13,20,30,255))
base.alpha_composite(Image.fromarray(out))
base.convert("RGB").save(path/"GardenAtlas.png")
print(len(s))
