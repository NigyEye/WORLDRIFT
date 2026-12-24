"""Separate material sheets for mist, ripples, kingwood, starlight, petals and a portal."""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter
import zstandard,base64

root=Path(__file__).resolve().parents[2]
rng=np.random.default_rng(2418)
atlas=Image.new("RGBA",(512,320))
y,x=np.mgrid[-1:1:128j,-1:1:512j]
def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)
def tile(n,c0,c1,f,q=None):
    if q is None: q=f
    a=smooth((1-abs(x))*4)*smooth((1-abs(y))*4)
    a=np.clip(f*a,0,1)
    rgb=np.array(c0)+(np.array(c1)-c0)*np.clip(q,0,1)[:,:,None]
    rgba=np.dstack((rgb,a*255)).astype('uint8')
    rgba[a<.004,:]=0
    im=Image.fromarray(rgba).resize((256,64),Image.Resampling.LANCZOS)
    atlas.paste(im,((n%2)*256,n//2*64))
def field(H,W):
    z=gaussian_filter(rng.normal(size=x.shape),(H,W))
    return z/np.std(z)
# Weather fog. Overlapping stratified banks, no discrete particle texture.
for i in range(2):
    v=y+.16*field(23,51)+.07*field(8,28)+.028*field(2,7)
    f=np.zeros_like(x)
    for k in range(5):
        h=.22*np.sin(x*(k+1)+i*2.35)+.12*k-.29
        f+=np.exp(-((v-h)*rng.uniform(2.4,8.5))**2)*rng.uniform(.14,.28)
    f=f*(.91+.14*field(7,28)+.09*field(4,5))
    tile(i,(67,84,108),(181,191,205),f*1.27)
# Underwater caustics, a looping crest, with branches meeting at the glints.
wave=y+.14*np.sin(7*x)+.095*field(18,55)
q=np.sin(5.9*x+wave)*np.cos(8*wave-x)+.42*np.sin(5*x-2*wave)
tile(2,(24,37,57),(143,184,215),.21+.72*np.exp(-abs(q)*11))
d=np.hypot((x+.45)*2.65,y-.24)
tile(3,(83,99,130),(156,180,210),np.exp(-20*abs(np.sin(d*9+.38*np.sin(6*x))))*1.28*np.exp(-d*.34))
# Aurora and portal lens with a rotating multi-arm disc.
v=y+.32*np.sin(3*x+.12)+.081*field(23,27)
curtain=(np.maximum(.085,1+.28*field(19,5))*np.exp(-np.abs(v)*3))
tile(4,(62,42,99),(140,167,229),curtain,.5+x*.43)
v=y+.03*np.sin(4*x)
d=np.hypot((x-.27)*2.91,v)
theta=np.arctan2(v,(x-.27)*2.91)
t=np.sin(3*theta+11*d+1.3*np.sin(d*3))
tile(5,(48,33,90),(187,149,232),(.88*np.exp(-abs(t)*5)+.19)*np.exp(-.6*d),.42+.59*np.cos(5*d))
# A grain pattern from a knot, quite distinct from the original gold hairlines.
k=np.hypot((x+.5)*3.56,y-.03)
q=(y+np.exp(-k*k*.45)*np.sin(k*3.1)*.84+.11*field(18,23))*17
tile(6,(57,42,25),(168,115,58),(.64+.46*np.cos(q))*.68,.5+.48*np.sin(q+1.15))
# Pressed vellum bearing an arc of bespoke diagonal runes.
im=Image.new("RGBA",(1024,256))
d=ImageDraw.Draw(im)
for i in range(16):
    x0=103+i*54
    y0=130+22*np.sin(i*.68)
    d.line([(x0-23,y0+40),(x0+22,y0+36)],(197,152,91,154),3)
    pts=[(x0-12,y0+23),(x0+3,y0-31),(x0+16,y0+13),(x0-13,y0-7),(x0+12,y0-18)]
    d.line([pts[int(j)] for j in ('03124','034','23014','1402','02413')[i%5]],(204,166,107,208),5)
atlas.paste(im.resize((256,64),Image.Resampling.LANCZOS),(256,192))
# Bottom band: an asymmetric cherry blossom, a split seed, portal and crescent.
Y,X=np.mgrid[-1:1:160j,-1:1:160j]
rad=np.hypot(X,Y)
phi=np.arctan2(Y,X)
for i in range(8):
    if i<2:
        t=.5+.5*np.cos(phi*5+.098*np.sin(phi*4)+i)
        dist=.24+.57*t**.32-.103*t**28
        a=smooth((dist-rad)*83)
        heat=.16+.64*rad+.24*t+.054*np.sin(phi*25)
        stamen=(np.exp(-np.abs(np.sin(8*phi))*8)*np.exp(-((rad-.13)*12)**2)+np.exp(-((rad-.22)*37)**2)*smooth(.3+np.cos(16*phi)))
        rgb=np.array([102,18,53])+heat[:,:,None]*np.array([151,173,165])+stamen[:,:,None]*np.array([143,125,55])
    elif i<4:
        r=rad+.057*np.sin(3*phi+11*rad+i)
        s=np.cos(4*phi+18*r)
        a=np.exp(-np.abs(r-.54)*12)+np.exp(-abs(s)*8)*smooth((.88-r)*5)
        rgb=np.array([98,74,128])+a[:,:,None]*np.array([114,104,144])
    elif i<6:
        r2=np.hypot(X-.24,Y+.23)
        a=smooth((.74-rad)*50)*smooth((r2-.64)*38)+np.exp(-abs(rad-.81)*60)*.52
        rgb=np.array([34,39,94])+a[:,:,None]*np.array([132,155,134])
    else:
        f=1/(.4+16*rad**2)+np.exp(-np.abs(np.sin(phi*4))*6)*np.exp(-rad*2.1)
        a=f*smooth((.91-rad)*3)
        rgb=np.array([89,120,190])+a[:,:,None]*np.array([155,143,108])
    tileIm=np.clip(np.dstack((rgb,a*255)),0,255).astype('uint8')
    tileIm[a<.004,:]=0
    atlas.paste(Image.fromarray(tileIm).resize((64,64),Image.Resampling.LANCZOS),(64*i,256))
# Quantise spectral values, leaving alpha continuous. Fits one Luau module.
raw=np.asarray(atlas).copy()
raw[:,:,:3] &= 248
raw[:,:,3] &= 252
data=base64.b64encode(zstandard.ZstdCompressor(level=17).compress(raw.tobytes())).decode()
assert len(data)<190000, len(data)
(root/"src/client/LiquidCurrentData.luau").write_text('-- Generated with tools/art/liquid_current.py\nreturn "'+data+'"\n',encoding="utf-8")
path=root/"qa/runtime"
path.mkdir(parents=True,exist_ok=True)
base=Image.new("RGBA",atlas.size,(13,17,28,255))
base.alpha_composite(atlas)
base.convert('RGB').save(path/"NightCurrent.png")
print(len(data))
