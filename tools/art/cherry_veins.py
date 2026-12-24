"""Print four UV variants for the existing lobes. This does not replace the mesh silhouette."""
from pathlib import Path
import math
import base64

import numpy as np
from PIL import Image
import zstandard

ROOT=Path(__file__).resolve().parents[2]
N=192
K=3
ry,rx=np.mgrid[:N*K,:N*K]+.5
x=(rx/(N*K)-.5)/.43
y=(ry/(N*K)-.5)/.43
radius=np.hypot(x,y)
phase=np.arctan2(y,x)

def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)

def blend(pixels,target,alpha):
    pixels+=np.clip(alpha,0,1)[:,:,None]*(np.array(target)-pixels)

def image(seed):
    rng=np.random.default_rng(seed)
    a=phase+math.pi/5
    b=(a%(math.tau/5))-math.pi/5
    d=np.sin(b)*radius
    h=np.cos(b)*radius
    # Fine feathering follows the folds and pooled pigment at the base.
    fiber=np.sin(92*b+.63*np.sin(17*radius)+seed)+.43*np.sin(b*172-3*radius)
    pigment=5*np.sin(phase*5+seed)*np.cos(8*radius)+5*fiber
    t=np.clip((radius-.09)*1.6,0,1)
    col=np.full((N*K,N*K,3),255.,dtype=np.float32)
    blend(col,(219,103,145),smooth((.68+.086*np.cos(phase*5+.59)-radius)*1.88))
    col+=.67*pigment[:,:,None]*t[:,:,None]
    for i in range(-4,5):
        d0=.079*i+.009*np.sin(seed+.8*i)
        rib=d0*(h*1.35+.086*np.sin(h*7+i*.16))
        rib+=.018*h*np.cos(8*h+seed*.8+i)
        active=smooth((h-.132)*6.5)*smooth((.92+.047*np.sin(phase*5+i)-h)*5)
        strength=np.exp(-np.abs(d-rib)*97)*active
        light=np.exp(-np.abs(d-rib+.019)*128)*active
        blend(col,(155,93,123),strength*(.68 if i==0 else .44))
        blend(col,(255,255,255),light*.86)
        for k in (-1,1):
            t0=.32+.057*((seed+3*i+2*k)%6)
            fork=rib+(h-t0)*k*.23
            cap=smooth((h-t0)*32)*smooth((t0+.21-h)*13)
            blend(col,(193,97,135),np.exp(-abs(d-fork)*114)*cap*.41)
    fold=smooth((abs(b)-.4)*3.9)*smooth((.73-radius)*14)
    blend(col,(138,57,102),fold*.85)
    blend(col,(255,248,203),smooth((.216-radius)*24))
    # Every slender filament curves away from the nectary; older heads sit further out.
    for j in range(19):
        q=j*2.39996323+seed*.04
        c,s=math.cos(q),math.sin(q)
        cross=-s*x+c*y
        u=c*x+s*y
        reach=rng.uniform(.17,.395)
        curve=rng.uniform(-.37,.37)
        v=cross-curve*u*u
        line=smooth((u-.027)*27)*smooth((reach-u)*154)
        edge=(u-reach)**2/.00078+v*v/.00039
        blend(col,(121,52,68),smooth((.017-abs(v-.008))*133)*line*.78)
        blend(col,(255,243,192),smooth((.012-abs(v))*121)*line)
        blend(col,(103,40,42),smooth(2.1-edge))
        blend(col,(255,197,72),smooth((1.32-edge)*2))
        blend(col,(255,255,235),smooth((.54-edge)*2))
    blend(col,(127,73,53),smooth((.108+.019*np.sin(5*phase)-radius)*60))
    blend(col,(251,226,137),smooth((.054-radius)*88))
    # Keep a neutral sampler outside the print for bark and leaves in the same draw.
    blend(col,(255,255,255),smooth((radius-1.09)*15))
    im=Image.fromarray(np.uint8(np.clip(col,0,255))).resize((N,N),Image.Resampling.LANCZOS)
    return np.uint8(np.clip(np.round(np.array(im)/6)*6,0,255))

atlas=np.vstack([np.hstack([image(n),image(n+1)]) for n in (22,45)])
rgba=Image.fromarray(atlas).convert('RGBA')
rgba.save(ROOT/'qa/runtime/CherryVeins.png')
out=base64.b64encode(zstandard.ZstdCompressor(level=18).compress(rgba.tobytes())).decode()
assert len(out)<165000,len(out)
print(len(out),rgba.size)
(ROOT/'src/client/CherryVeinsData.luau').write_text('-- Generated with tools/art/cherry_veins.py\nreturn {Size=Vector2.new('+str(N*2)+','+str(N*2)+'), Pixels="'+out+'"}\n',encoding='utf-8')
