"""An original volume of foil stars and three guiding lights for the hollow.
The two banks are quiet behind the interface at the final camera position.
Exported topology uses exactly the same studs/Y-up axes as the hero canopy.
"""
from atmosphere_kit import Atelier, A, UP, rgb, unit
from math import sin,cos,tau,pi,sqrt
import random

art=Atelier("DuskOrchard")
rng=random.Random(50812)
rand=rng.uniform
pick=rng.choice
eye=A([0.,44.2,-61.])
tau0=-3*pi/180
forward=A([0.,sin(tau0),-cos(tau0)])
side=A([1.,0.,0.])
up=A([0.,cos(tau0),sin(tau0)])
def at(u,v,depth):
    return eye+forward*depth+side*u*depth+up*v*depth

def star(layer,name,center,radius,tint,flare=0):
    # The star has a raised centre and a very short shadow side. Long
    # rays on a few winter stars contrast with the denser, soft dust belt.
    offset=rand(-.26,.26)
    arms=8 if flare else 4
    p=[center-forward*radius*.11]; c=[rgb(tint)]
    f=[]
    for i in range(arms):
        a=i*tau/arms+offset
        w=radius
        if flare:w*=.33 if i%2 else (1.66 if i%4==0 else 2.45)
        d=side*cos(a)+up*sin(a)
        p.append(center+d*w)
        c.append(rgb(tint)*(.125 if flare and i%2==0 else .79))
        f.append((0,i+1,1+(i+1)%arms))
    art.add(layer,name,p,f,c,False)

for layer,name,near,far,count,lo,hi in (
        ('DeepField','Ancient sun',94,179,898,.00055,.0017),
        ('HalfLight','Foil motes',36,76,365,.00087,.00206),
        ('Dew','Glowing pollen',19.2,34,170,.00102,.00251)):
    for i in range(count):
        d=rand(near,far)
        x=rand(-.92,.92)
        y=rand(-.59,.78)
        if i%5==1:y=.222+sin(x*4.4)*.12+rng.gauss(0,.084)
        if i%6==4:y=rand(.48,1.67)
        elif i%8==5:y=-.38+.11*cos(5.413*x)+rng.gauss(0,.039)
        r=rand(lo,hi)
        lit=rand(.55,1.21)
        accent=rand(0,1)<.114
        if abs(x)<.385 and abs(y)<.297:
            accent=False;lit*=.42
        tone=pick(('9bc5ff','b6b3ec','92a8d1','fff0d6','69b2d8','d3cdff','a3d8e6'))
        star(layer,name,at(x,y,d),d*r,rgb(tone)*lit,accent)
# A constellation of three glints above the diagram. Each has a separate
# branch. Threads thin out at the tips just inside the leading branches.
nodes=[at(x,y,24.5) for x,y in ((-.718,.267),(-.658,.303),(-.576,.276))]
for i,p in enumerate(nodes):
    star('FirstThree','Lead star',p,.114 if i==1 else .072,'d0e6ff' if i==1 else 'a2c2e0',True)
    if i==0: continue
    for s in (-1,1):
        segment=[]
        for j in range(9):
            u=j/8
            pt=(1-u)*nodes[i-1]+u*p+UP*(sin(u*pi)*(.1*s-.06))
            segment.append([*pt,.009+.003*cos(u*tau)])
        art.pipe('FirstThree','Gossamer branch',segment,'507ca2' if s==1 else '37546e',4)
from ringed_sky import horizon
planet=horizon(art,eye,forward,side,up)
for item in art.objects:
    if item["layer"]=="Dew":
        assert ((item['p']-eye)@forward).min()>19, 'a grain crosses the camera'
art.export({k:('Neon',False,0,0) for k in ('DeepField','HalfLight','Dew','FirstThree','Orrery')},
    [('Crown',tuple(eye),tuple(eye+forward*10),48),('Ascent',(0,26,-25),(0,56,-61),58),
     ('First stars',tuple(eye),tuple(nodes[1]),22),
     ('Shepherd',tuple(planet-forward*16),tuple(planet),39)],[])
