"""Separate botanical layers for the moving blackwater in the hero hall."""
import base64
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import zstandard as zstd

ROOT = Path(__file__).resolve().parents[2]
S = 3
SIZE = 96
TILE = 64
canvas = Image.new("RGBA", (TILE * 8, TILE * 4))
images = {}


def begin(name):
    global art, pen, current
    current = name
    art = Image.new("RGBA", (S * SIZE, S * SIZE))
    pen = ImageDraw.Draw(art)


def finish(soft=0.0):
    a = art.filter(ImageFilter.GaussianBlur(radius=soft*S)) if soft else art
    a = a.resize((TILE, TILE), Image.Resampling.LANCZOS)
    i = len(images)
    assert i < 32 and current not in images
    canvas.paste(a, ((i % 8) * TILE, (i // 8) * TILE))
    images[current] = i


def poly(points, ink):
    pen.polygon([tuple(np.rint(q*S).astype(int)) for q in np.asarray(points)], fill=ink)


def ellipse(x, y, w, h, color):
    pen.ellipse(((x-w)*S, (y-h)*S, (x+w)*S, (y+h)*S), color)


def cubic(*points):
    assert len(points) % 3 == 1
    p = []
    for i in range(0, len(points)-1, 3):
        a,b,c,d = np.asarray(points[i:i+4])
        t = np.linspace(0, 1, 36)[:,None]
        u = 1-t
        p.extend((u**3*a+3*u*u*t*b+3*u*t*t*c+t**3*d)[:-1])
    return np.vstack((p, points[-1]))


def normals(path):
    vel = np.gradient(path, axis=0)
    return np.stack([-vel[:,1],vel[:,0]],1) / np.maximum(np.linalg.norm(vel,axis=1)[:,None],.0001)


def stroke(path, a, b, ink, offset=0):
    n = normals(path)
    w = np.linspace(a,b,len(path))[:,None]*.5
    poly(np.vstack((path+n*(offset+w), (path+n*(offset-w))[::-1])),ink)


def branch(p, thickness, tip=.56, green=False):
    base, core, light, spec = (
        ("#102726","#326351","#78af72","#efd990") if green
        else ("#2e1919","#8b4930","#d28b4d","#f4cd89"))
    stroke(p,thickness*1.28,tip,base)
    stroke(p,thickness,tip,core)
    n = normals(p)*np.linspace(thickness,tip,len(p))[:,None]
    stroke(p-n*.27,thickness*.41,tip*.55,light)
    stroke(p-n*.39,thickness*.105,.1,spec)
    if thickness>5:
        stroke(p+n*.125,thickness*.118,.15,base)
        stroke(p+n*.32,thickness*.104,.1,light)


def leaf(a, b, w, pal=0, curl=0):
    a, b = np.array(a), np.array(b)
    v = b-a
    n = np.array([-v[1],v[0]]) / np.linalg.norm(v)
    t = np.linspace(0,1,25)[:,None]
    middle = a+t*v+n*np.sin(t*np.pi)*curl
    broad = n*w*np.sin(t*np.pi)**.8*(1-.37*t)
    dark, med, lit, vein = [
        ("#173f3b","#379479","#99ce82","#f1df99"),
        ("#56261f","#b56231","#f2ac55","#f9e3a9"),
        ("#122335","#325270","#70b6b0","#b1eff3"),
        ("#362638","#88404e","#ce796d","#f9c99a"),
    ][pal]
    poly(np.vstack([middle+broad,(middle-broad)[::-1]]),dark)
    poly(np.vstack([middle+broad,middle[::-1]]),med)
    poly(np.vstack([middle-.92*broad,(middle-.51*broad)[::-1]]),lit)
    stroke(middle, min(2, w*.28),.3,vein)
    if w>=9:
        for i in (5,9,13):
            for side in (-1,1):
                k=i+5
                stroke(np.linspace(middle[i],middle[k]+side*broad[k]*.77,9),1,.25,lit)


def loop(begin,end,r1,r2,sx=1,sy=1,cx=48,cy=48):
    theta = np.linspace(begin, end, 100)
    r = np.linspace(r1, r2, 100)
    return np.stack((cx+sx*np.cos(theta)*r,cy+sy*np.sin(theta)*r),axis=1)


begin("Clasp")
branch(cubic((2,81),(54,77),(11,15),(68,11)),16)
branch(cubic((93,21),(62,8),(89,94),(28,82)),14)
branch(cubic((12,73),(51,53),(41,91),(79,69)),8)
branch(cubic((70,22),(49,7),(27,28),(15,59)),5)
leaf((31,41),(11,21),8,1,3)
leaf((67,65),(89,70),7,1,-2)
finish()

for name, colors in [("Amber",["#57221e","#9c3216","#e36c19","#ffb33f","#ffdb76"]),
                     ("Sap",["#0c3140","#0e5969","#0b8d84","#5ad1aa","#c6eea2"])]:
    begin(name)
    for i,c in enumerate(colors):
        ellipse(48,48+3*i,37-i*5.2,38-i*5,c)
    stroke(cubic((19,53),(12,26),(47,5),(65,24)),5,1.5,"#fbc574")
    ellipse(35,30,7,5,"#fff4cd")
    ellipse(28,40,2.4,2.6,"#fff9ce")
    ellipse(60,64,5,3,"#fffacd")
    finish()

begin("Crozier")
p=cubic((6,87),(49,84),(20,38),(46,23),(74,4),(92,52),(65,55),(45,60),(50,35),(64,40))
branch(p,10,3,True)
leaf((19,83),(8,55),8,0,6)
leaf((29,77),(57,64),6,1,-3)
finish()
begin("Fronds")
for i in range(7):
    j=15+i*5
    a,b=p[j],p[j+2]
    d=b-a
    n=np.array([d[1],-d[0]])/np.linalg.norm(d)
    tip=a+(24-i*1.32)*n+(b-a)*1.6
    leaf(a,tip,6-i*.29,0,3)
for i in range(4):
    j=17+i*4
    a,b=p[j],p[j+1]
    d=b-a
    n=np.array([-d[1],d[0]])/np.linalg.norm(d)
    leaf(a,a+(18-i)*n+(b-a)*2,4.7-i*.23,0,-1.7)
finish()

begin("PodL")
leaf((53,86),(46,6),24,2,-5)
branch(cubic((43,88),(11,60),(25,32),(47,6)),9,1,True)
branch(cubic((40,72),(14,63),(35,40),(11,34)),7,1)
finish()
begin("PodR")
leaf((45,86),(50,4),22,0,6)
branch(cubic((47,88),(84,65),(62,35),(50,6)),10,1,True)
branch(cubic((55,76),(80,68),(70,29),(87,24)),7,1)
finish()

begin("Eddy")
branch(loop(-.38,8.5,42,6),10,.9)
branch(loop(2.9,8.1,43,17),4,.8,True)
leaf((24,26),(4,56),9,0,4)
leaf((66,78),(89,53),8,1,-4)
finish()
# Foliated directional marks. Gilded edges and two different stems.
begin("Crescent")
path=cubic((70,10),(58,29),(44,36),(22,49),(39,58),(51,61),(68,86))
stroke(path,10,12,"#393324")
stroke(path,7,8,"#f3c282")
stroke(path,2,2,"#fff5ce",-2)
leaf((50,64),(81,61),9,0,4)
leaf((40,36),(43,12),6,1,-4)
finish()
begin("Fork")
branch(cubic((24,83),(33,68),(62,48),(75,49)),11,9,True)
branch(cubic((20,13),(44,19),(45,45),(77,49)),9,5,True)
stroke(cubic((22,12),(45,19),(53,44),(76,49),(52,59),(34,69),(21,85)),5,7,"#ffdf9c")
leaf((44,26),(72,17),7,0,-3)
leaf((39,69),(64,81),6,1,2)
finish()

begin("Oak")
branch(cubic((24,88),(71,76),(24,49),(52,11)),14)
for a,b,c,d in [
    ((44,64),(35,55),(17,63),(9,35)),((40,54),(52,46),(71,55),(86,28)),
    ((45,45),(41,36),(26,32),(28,15)),((39,67),(56,83),(76,65),(82,64)),
    ((42,49),(61,48),(61,24),(78,16)),((42,78),(48,72),(56,87),(72,86)),
]:
    branch(cubic(a,b,c,d),6,.7)
for a,b,w,c in [((16,48),(4,24),6,0),((22,52),(16,30),7,0),((30,31),(10,22),7,1),
                ((38,36),(32,7),7,0),((46,31),(55,6),8,1),((55,47),(64,18),7,0),
                ((63,34),(81,9),8,0),((72,43),(90,23),7,1),((64,49),(91,52),7,0),
                ((56,68),(87,59),6,0),((35,66),(10,62),5,1)]:
    leaf(a,b,w,c,3)
finish()
begin("SapRise")
stroke(cubic((35,87),(64,69),(24,48),(52,13)),4,1,"#ffef9a")
stroke(cubic((43,53),(57,40),(67,52),(86,35)),3,1,"#ffce87")
stroke(cubic((42,55),(32,52),(15,56),(9,35)),3,1,"#fff4b5")
finish()

begin("Chalice")
branch(cubic((48,90),(27,70),(11,66),(14,32)),10,1)
branch(cubic((47,90),(73,69),(87,55),(84,24)),9,1,True)
branch(loop(-.44,4.65,33,32,.97,1),3,1,True)
leaf((38,83),(12,66),8,1,-2)
leaf((55,83),(84,64),7,0,4)
finish()
begin("Seedbed")
leaf((14,81),(80,10),14,0,7)
leaf((35,68),(69,49),9,1,5)
leaf((15,74),(14,30),10,0,-6)
branch(cubic((9,88),(12,72),(50,76),(90,25)),12,0)
finish()
begin("Lantern")
for k in range(38,1,-1):
    alpha=int(182*(1-k/38)**1.72)
    ellipse(48,48,k*1.18,k,(255,169,75,alpha))
finish(1.7)
begin("Lichen")
for x,y,a in ((20,38,10),(31,28,12),(43,23,11),(34,51,13),(50,54,10),(57,43,12),(59,19,6),(72,34,8)):
    ellipse(x,y,a,a*.65,"#203728")
    ellipse(x-1,y-2,a*.8,a*.46,"#739760")
    ellipse(x-1,y-3,a*.5,a*.24,"#cfcd7b")
branch(cubic((9,17),(25,45),(48,50),(87,79)),6,2)
finish()

begin("Undertow")
for n in range(5):
    stroke(loop(.5+n*.12,5.3+n*.35,39-n*4,24-n*4,.98,.78),2.6,.15,("#9ddcce" if n%2==0 else "#4798a0"))
finish(.7)
begin("Rootlet")
branch(cubic((5,77),(53,72),(53,1),(90,13)),9,1,True)
leaf((36,63),(20,21),12,0,-8)
leaf((49,45),(86,39),10,1,6)
leaf((64,23),(74,5),5,0,-2)
finish()
begin("Sprig")
branch(cubic((9,25),(29,85),(58,23),(87,75)),7,1)
leaf((20,45),(42,11),8,0,3)
leaf((34,55),(66,28),12,0,8)
leaf((54,55),(79,41),7,1,-1)
leaf((38,55),(63,81),11,3,7)
finish()
begin("Wreath")
branch(loop(-.2,4.2,39,26,1,.86),5,1,True)
branch(loop(2.94,6.6,41,21,1,.86),7,1)
leaf((19,63),(6,30),7,1,-4)
leaf((35,74),(7,61),6,1,4)
leaf((65,28),(55,6),8,0,-1)
leaf((75,49),(89,31),7,0,2)
finish()
begin("Arch")
branch(cubic((5,75),(39,50),(42,75),(87,8)),11,0,True)
branch(cubic((11,50),(32,76),(51,53),(79,83)),7,1)
leaf((36,62),(68,17),13,2,-1)
leaf((17,65),(14,26),10,0,-5)
finish()
begin("Seal")
for i in range(8):
    a=math.tau*i/8
    leaf((48,48),(48+math.cos(a)*43,48+math.sin(a)*43),12,1,7)
ellipse(48,48,13,13,"#522919")
ellipse(48,48,9,10,"#ffc867")
finish()
begin("Shallow")
for j in range(5):
    stroke(cubic((3,57-j*2),(44,36+j*3),(59,12+j*4),(92,49+j*2)),1.6,.35,"#c09353")
finish(.5)
begin("Wake")
for i in range(4):
    p=loop(1.37,4.84,42-i*7,37-i*7,.82,.96)
    k=len(p)//2
    stroke(p[:k+1],.2,3,"#a3d8c6")
    stroke(p[k:],3,.2,"#a3d8c6")
finish(.9)

encoded = base64.b64encode(zstd.ZstdCompressor(level=18).compress(canvas.tobytes())).decode()
meta = "".join(f"\t\t{k}={v},\n" for k,v in images.items())
out = ("-- Built by tools/art/heartwood_relief.py. Atlas indices start at zero.\n"
       "return {\n\tTile=64, Size=Vector2.new(512,256),\n\tMotifs={\n"
       +meta+"\t},\n"+f'\tPixels="{encoded}",\n'+"}\n")
(ROOT/"src/client/ResinData.luau").write_text(out, encoding="utf-8", newline="\n")
preview=Image.new("RGBA",canvas.size,"#0e1e28")
preview.alpha_composite(canvas)
preview.convert("RGB").save(ROOT/"qa/runtime/GroveCarvings16.png")
print(len(images),len(out))
