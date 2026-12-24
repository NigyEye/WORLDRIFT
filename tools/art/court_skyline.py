"""Two courts at opposite ends of the same gorge. The skyline closes behind both.
Geometry lives in battle coordinates, +Z faces the formation. All layers are
static and outside play. Foreground relief stops below the two bands of cards.
"""
from atmosphere_kit import Atelier,A,UP,rgb,polar,unit,quad,pi,tau,sin,cos,tesselate,towards
import random, numpy as np
rng=random.Random(434326)
u=rng.uniform
pick=rng.choice
art=Atelier("CourtSkyline")
front=A([0,0,1.])
side=A([1.,0,0])
def pipe(layer,name,knots,col,steps=6,sub=1,**kwargs):
    return art.pipe(layer,name,tesselate(knots,sub) if sub>1 else knots,col,steps,**kwargs)
def slab(layer,name,p,s,tone,**kw):
    return art.lump(layer,name,p,s,tone,rng,**kw)

# Unbroken far wall, with a second skin on each spur. Profile is tall enough
# for a narrow screen, and fades to a cold distant saddle above the fog band.
P=[];F=[];C=[]
segments=146
for i in range(segments+1):
    x=600*(i/segments-.5)
    top=149+23*sin(x*.035)+34*cos((x-20)*.048)+11*sin(x*.18)+u(-7,8)
    base=-241+57*abs(x/300)**1.4+16*sin(x*.035)+u(-12,10)
    r=u(.88,1.09)
    for j in range(9):
        t=j/8
        pos=x+u(-.74,.74)+2*sin(t*4+.02*x)
        y=-58+(top+58)*t
        z=base+u(-3.2,3.2)+sin(pi*t)*11-24*t**4
        P.append((pos,y,z))
        C.append(towards(rgb("416379"),rgb("a4bfd0"),t)*r*u(.938,1.05))
        if i and j:
            v=len(P)-1
            quad(F,v-10,v-1,v,v-9)
art.add("Range","Ice worn valley wall",P,F,C)
for j in range(54):
    x=-271+10.2*j
    z=-200+abs(x)*.39+u(-12,8)
    h=u(22,46)+8*(1+sin(x*.057))
    tone=rgb(pick(["7797a7","718c9a","698698","748a99"]))
    size=u(9.,19.)
    slab("Range","Glacial fin",(x,h*.54,z),(size,h,u(11,18)),tone,n=8,crown=u(.14,.37),strata=.258,tilt=.32)
    for b in (-1,1):
        slab("Range","Glacial foot",(x+b*size*.6,-1,z+u(6,11)),(size*.6,h*u(.36,.8),size*.6),tone*.9,n=6)

# Solstice. Built on the remnants of the water clock. Broken orbits,
# verdigris-filled chasing, pins, two suspended counterweights and wet masonry.
sun="SolDial"; stone="SolBank"; amber="SolInlay"
def widget(c,angle,r,depth=0):
    return c+side*(cos(angle)*r)+UP*(sin(angle)*r)+front*depth
def ring(c,r,a,b,width,color,depth=0,steps=20):
    curve=[[*widget(c,a+(b-a)*t/steps,r,depth),width] for t in range(steps+1)]
    pipe(sun,"Ecliptic hoop",curve,color,7)
brass=rgb("d1a462");ocean=rgb("528c90");copper=rgb("9c6236")
for d in (-1,1):
    for i in range(12):
        h=u(3,14)
        x=34+i*2.15
        z=-41+u(-5,5)+(x-35)*.33
        tone=rgb(pick(["676d73","827d69","887966","676f78"]))
        slab(stone,"Slumped buttress",(x*d,h*.58,z),(u(2.42,4.2),h,u(2.7,6)),tone,n=7,crown=.48)
        for k in range(4):
            s=u(.49,2.1)
            slab(stone,"Slope debris",((x+u(-2,2))*d,u(.46,2.76),z+u(3,6.41)),(s,s*u(.62,1.59),s*.77),tone*u(.67,1),n=6)
    x=d*31.33
    z=-38.56
    c=A([x,13.18 if d==1 else 14.06,z])
    for i in range(6):
        w=1.36+(i==0)*1.44+(i==5)*.49
        pipe(stone,"Dial footing",[(x,1+i*1.52,z,w),(x,1.19+i*1.52,z,w*.94),(x,2.56+i*1.52,z,w*.9)],rgb("818279")*u(.68,1.08),8,flutes=4,rough=.14)
        if i%2==1:
            pipe(sun,"Base collar",[(x,.966+i*1.52,z,w*1.04),(x,1.168+i*1.52,z,w*1.035)],brass*.72,8)
    pipe(sun,"Crown pin",[[x,7.88,z,.61],[x,10.4,z,.39],[*c,.27],[*(c+UP*2.6),.04]],copper,8)
    ring(c,3.5,-pi*.41,pi*1.46,.24,copper,steps=46)
    ring(c,3.32,-pi*.39,pi*1.45,.071,brass,.23,steps=36)
    ring(c,2.54,.9,5.86,.11,ocean,.21,steps=31)
    ring(c,.9,0,6.18,.185,brass,.25,steps=20)
    slab(sun,"Timekeeper heart",c+front*.21,(.763,.763,.672),ocean,strata=.19,n=10,smooth=True)
    slab(amber,"Shadow stone",c+front*.811,(.312,.381,.251),rgb("e5b775"),n=6)
    for n in range(32):
        a=n*tau/32
        if n in (23,24,25,26): continue
        length=4.67 if n%8==0 else 4.12 if n%2==0 else 3.78
        if n%4==0:
            pipe(sun,"Celestial strut",[[*widget(c,a,r,b),w] for r,b,w in [(.597,.25,.056),(1.96,.29,.17),(3.48,.21,.08)]],ocean if n%8 else brass,5)
        pipe(sun,"Solstice tooth",[[*widget(c,a,r,.04),w] for r,w in ((3.42,.156),(3.66,.214),(length,.022))],brass*u(.75,1.15),5)
        slab(sun,"Hour pin",widget(c,a,3.48,.26),(.084,.083,.086),brass,n=5)
    for dx in (-2.96,2.96):
        joint=widget(c,pi if dx<0 else 0,3.46,.2)
        loc=joint-UP*u(4.,6.)
        pipe(sun,"Plumb line",[[*joint,.038],[*loc,.031]],rgb("765034"),5,caps=False)
        pipe(sun,"Gilded bob",[[*loc,.056],[*(loc-UP*.58),.257],[*(loc-UP*1.25),.025]],brass,5)
    for i in range(6):
        loc=A([d*(19.8+i*2.2),u(9.47,12.3),-41.48+u(-.8,.8)])
        base=loc-front*1.21
        pipe(stone,"Aqueduct haunch",[[*(base-UP*10),3.49],[*(base-UP*2.3),2.44],[*loc,1.35]],rgb("645c56"),6,rough=.17)
        slab(stone,"Spillway masonry",loc,(1.98,.62,1.81),rgb("776f63"),n=6)
        for k in range(3):
            p=loc+front*u(.4,1.18)+side*u(-1.3,1.3)
            slab(stone,"Broken lip",p,(.64,.52,.67),rgb("918971"),n=5)

# Lotus. Hooded branches arc above the spillways. Foliage grows in alternating
# sprays. The copper/pink new growth faces the waterfall, the back cooler.
tree="LotTrunk";leaf="LotFrond"
def blade(p,t,v,h,col):
    P=[];C=[];F=[]
    w=unit(np.cross(v,front))*.164*h
    base=unit(t*.45+v)*h
    arc=UP*u(.18,.36)*h
    for i,r in enumerate((0,.22,.52,.76,1)):
        point=p+base*r+arc*sin(pi*r)
        for k in (-1,0,1):
            P.append(point+w*k*(sin(pi*r)**.5+.03)+front*(1-abs(k))*.05*h)
            C.append(col*(.72+.294*r+.12*(k==0)))
            if i and k!=-1:
                b=len(P)-1;quad(F,b-4,b-3,b,b-1)
    art.add(leaf,"Frond pinna",P,F,C)
for d in (-1,1):
    # Each bough has a buried foot. Place the outer forks in different
    # planes rather than repeating the same arch on both banks.
    for j in range(3):
        trunk=rgb(pick(["303f42","433d40","392e35"]))*u(.74,.97)
        x=46-j*2.7+u(-1.28,1.9)
        z=-34.+u(-1.9,.4)+j*2.18
        p0=A([d*x,-2.14,z])
        p1=A([d*(38-j*2.1+u(-2,2)),19+j*3,-33+j*2.8])
        p2=A([d*(16+j*4+u(-2.31,1.89)),17+j*4+u(-2.4,1.58),-34+j*2.9])
        Pmid=towards(p0,p1,.41)+side*d*u(-1.73,2.1)+front*u(.43,1.98)
        knots=tesselate([(*p0,2.05),(*towards(p0,Pmid,.55)+side*u(-.56,.64),1.38),(*Pmid,1.21),
             (*towards(Pmid,p1,.5)+side*d*u(-1.87,.78)+front*u(-1.2,.72),.97),(*p1,.74),
             (*towards(p1,p2,.59)+UP*u(.68,2.11),.368),(*p2,.061)],3)
        pipe(tree,"River myrtle",knots,trunk,10,flutes=5,rough=.29,light=.26)
        for n in range(5):
            facing=polar(pi*(.071+.205*n))
            a=towards(p0,Pmid,.67)
            path=[(*a,u(.46,.79)),(*(p0+facing*2.+UP*4.6),.54),(*(p0+facing*4.6+UP*3.1),.273),(*(p0+facing*6.),.1)]
            pipe(tree,"Flood root",path,trunk,5,sub=2,rough=.19)
            p=p0+facing*u(2,4.29)+UP*3
            slab("LotSill","Mossy block",p,(u(1.48,2.81),u(1.64,2.36),u(1.86,3.98)),rgb("445651")*u(.79,1.09),n=7)
            for _ in range(3):
                blade(p+UP*1.65,front,side*u(-1,1)+UP*u(.43,1.),u(1.34,2.8),rgb(pick(["336664","365551","476c67"])))
        for k in (6,9,12):
            start=knots[k,:3]
            q=start+side*d*u(-1,4.64)+UP*u(2.94,4.44)+front*u(.86,2.38)
            pipe(tree,"Frost spur",[[*start,.64],[*q,.27],[*(q+UP*u(1.98,3.31)+side*d*2.8),.05]],trunk,6,sub=2,rough=.23)
            for f in range(8):
                leafdir=side*cos(tau*f/8)+UP*sin(tau*f/8)+front*u(.12,1.1)
                blade(q,front,leafdir,u(.83,2.57),rgb(pick(["46736e","416769","488087","375c68"])))
        for n in range(4):
            path=[]
            for l,pt in enumerate(knots[:-1]):
                offset=(front*cos(n+.1*l)+side*sin(n+.1*l))*pt[3]
                path.append([*(pt[:3]+offset),.14*pt[3]])
            pipe(tree,"Stranded bark",path,trunk*u(1.03,1.47),5)
        for i,k in enumerate(knots[8::2]):
            point=k[:3]
            tip=point+A([-d*u(2,5),u(-3.29,1.89),u(.5,2.7)])
            bend=towards(point,tip,.61)+UP*u(.11,1)
            pipe(tree,"Waterside twig",[[*point,.29],[*bend,.165],[*tip,.041]],trunk,6,sub=3)
            for m in range(6):
                a=tau*m/6+u(-.42,.42)
                v=side*cos(a)+UP*sin(a)+front*u(.02,1.01)
                h=u(.87,2.74)
                blade(tip,tip-bend,v,h,rgb(pick(["60908d","497e83","588e8c","52817f","537681","375368"])))
            if i%2==0:
                x=u(-.91,.56)
                drops=[[*tip,.068],[*(tip-UP*2+side*x),.048],[*(tip-UP*u(3.13,5.7)-side*.14),.026]]
                path=tesselate(drops,5)
                pipe(tree,"Pendant spur",path,rgb("7b5651"),5)
                for n,q in enumerate(path[1:]):
                    j0=-1 if n%2 else 1
                    h=u(.21,.57)
                    p=q[:3]
                    blade(p,front,side*j0-UP*1.14,h,rgb(pick(["966287","cf9a9f","b5768d","d7b4ab"])))
                    if n%3==0:
                        slab(leaf,"Flower bud",p+UP*.04,(.179,.26,.186),rgb("ce8b90"),n=5)
    for count in range(12):
        p=A([d*u(29.6,40.5),u(.87,1.49),u(-32.8,-28.3)])
        for k in range(6):
            v=unit(A([u(-1,1),u(.18,1.04),u(.14,.66)]))
            blade(p,UP,v,u(.7,2.48),rgb(pick(["7c986a","3c7c75","598d82"])))
art.export({"Range":("Slate",False,0,0),stone:("Basalt",True,0,0),
            sun:("Metal",True,.11,0),amber:("Neon",False,0,.1),
            "LotSill":("Slate",True,0,0),tree:("Wood",True,0,0),leaf:("SmoothPlastic",False,0,0)},
           [("Solstice",(0,30,67),(0,7,0),43),("Lotus",(0,30,67),(0,7,0),43),
            ("Sundial",(25,14,-19),(31,12,-38),37),("Blossom",(-25,22,-9),(-32,19,-33),37)],
           [((0,35,3),(195,218,240),1.6,90),((31,7,-29),(251,166,75),1.7,13),((-28,13,-24),(255,186,95),1.9,17),
            ((0,71,-113),(131,171,226),2.6,135)])