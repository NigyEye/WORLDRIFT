"""Cross section of the old yew. Tree galleries wrap the three stands.
A descending shaft opens at z=-16, y=-2, an ascending one at z=-13, y=11.
Stock stays on either side of those paths, never in front of the camera.
"""
from atmosphere_kit import Atelier,A,UP,rgb,polar,unit,quad,pi,tau,sin,cos,tesselate,towards
import random, numpy as np
rng=random.Random(741144)
u=rng.uniform
pick=rng.choice
art=Atelier("HeartGallery")
gold=rgb("d1a063");ash=rgb("6f5650");umber=rgb("453439")
front=polar(pi/2)
def pipe(layer,tag,points,tone,sides=6,sub=1,**kw):
    return art.pipe(layer,tag,tesselate(points,sub) if sub>1 else points,tone,sides,**kw)
def bark(tag,knots,tone,m=5):
    raw=tesselate(knots,3)
    # Fluting follows the growth; outer ribs converge and fork at different heights.
    shell=pipe("Cork",tag,raw,tone,12,flutes=5,rough=.196,light=.285)
    for i in range(m):
        a=(i+.5)*pi/m
        rd=u(.086,.192)
        j0=0 if i%2 else rng.randint(0,len(raw)//4)
        j1=len(raw)-1-rng.randint(0,len(raw)//3)
        pts=[]
        for j in range(j0,j1+1):
            t=(j-j0)/(j1-j0)
            p=raw[j]
            n=unit(raw[min(len(raw)-1,j+1),:3]-raw[max(0,j-1),:3])
            side=unit(np.cross(front,n))
            view=np.cross(n,side)
            d=a+.193*sin(.63*j+i)
            at=p[:3]+p[3]*(side*cos(d)+view*sin(d))*(.995+.077*cos(j*.941+i))
            pts.append((*at,p[3]*rd*(.11+.87*sin(pi*t))))
        if len(pts)>2:pipe("Cork","Exposed fibre",pts,tone*(.52 if i%3==0 else 1.24 if i%2==0 else 1.51),5,flutes=3,rough=.063)
    return shell

def leaf(p,axis,width,normal,base,tip,n,arch=0):
    d=unit(axis)
    lateral=unit(np.cross(d,normal))
    flat=np.cross(lateral,d)
    pts=[];faces=[];cols=[]
    for i,(t,w) in enumerate(((0,.025),(.214,.745),(.475,1),(.723,.57),(.951,.21),(1,.013))):
        q=p+t*axis+arch*sin(t*pi)*flat
        for sign in (-1,0,1):
            pts.append(q+w*(lateral*sign+flat*(.27 if sign==0 else -.04*t))*width)
            cols.append(towards(base,tip,t)*(.78 if sign<0 else 1.24 if sign==0 else .96))
            if i and sign>=0:
                x=len(pts)-1
                quad(faces,x-4,x-3,x,x-1)
    art.add('Ferns',n,pts,faces,cols,False)
def sprout(at,height,reach,direction):
    # Two opposed pinnae emerge at different angles from a curved stem.
    span=polar(direction);side=polar(direction+pi*.5)
    def center(t):
        return at+UP*(height*(1.567*t-1.11*t*t))+span*t*reach
    t0=np.linspace(0,1,7)
    pipe('Ferns','Fern rachis',[(*center(t),.007+.023*(1-t)) for t in t0],rgb('789167'),4)
    for i in range(7):
        t=.13+i*.129
        for hand in (-1,1):
            t+=.011
            v=side*hand*reach*(.104+.25*sin(t*pi))*(1-.44*t)
            q=center(t)
            extent=v+span*.126*reach+UP*height*(.18-.273*t)
            leaf(q,extent,.059*reach*(1-t*.58),UP+front*.34,rgb('264545'),rgb(pick(['638265','86a36e','528267'])), 'Fern pinna',.039*height)
    leaf(center(.92),span*.272*reach-UP*.054,.063*reach,UP,rgb("427255"),rgb("a4ac7d"),'Terminal bud')
def moss(at,size):
    for i in range(4):
        p=at+polar(i*2.39)*size*u(.084,.59)
        s=size*u(.28,.61)
        art.lump('Ferns','Moss cushion',p,(s,s*.55,s*.68),rgb('485c48')*u(.68,1.18),rng,.17,6,.47,smooth=True)
    for i in range(4):
        s=u(.73,1.23)*size
        p=at+polar(i*1.6)*s*.26
        leaf(p,polar(i*1.83)*s+UP*s*u(.4,1.22),s*.17,UP+front*.713,
            rgb('324839'),rgb(pick(['8e8d5c','667b58','698579'])),'Copperleaf',.117*s)
def sprig(p,r):
    # Pale flowers grow in the hollows. There is only one faint light per cluster.
    normal=unit(front+UP*.545)
    ax=polar(0)
    for i in range(6):
        a=tau*i/6
        extent=(ax*cos(a)+np.cross(normal,ax)*sin(a))*.93+normal*.39
        leaf(p,r*extent,.218*r,normal,rgb('504354'),rgb('ab8591')*u(.923,1.185),'Winter rose',-.15*r)
    art.lump('Droplets','Nectar',p+normal*.035,(.16*r,.148*r,.14*r),rgb('cca365'),rng,.071,6,.545)
# Far wall behind both shafts. Deep, uneven ribs slowly pick up reflected
# blue as they approach the opening. The centre is calmer than the verge.
P=[];C=[];F=[]
for j in range(16):
    y=-19+j*2.537
    for i in range(47):
        a=(i-23)/23
        x=39*a+.7*sin(.537*j+i*.61)
        z=-28.3+4.32*a*a+.69*cos(i+.41*j)
        P.append(A([x,y,z]))
        dim=max(.24,1-.875*a*a-abs(y-3)*.033)
        C.append(rgb('284352')*dim*u(.89,1.06))
        if i and j:
            k=len(P)-1;quad(F,k-48,k-47,k,k-1)
art.add('Interior','Night hollow',P,F,C,True)
for i in range(24):
    x=2.591*(i-11.52)
    phase=u(0,tau)
    r=u(.63,1.941)
    points=[(x+2.35*sin(.534*j+phase),-15+j*6.53,-25+u(-.35,.86),r*u(.912,1.359)) for j in range(6)]
    pipe('Heart','Distant yew',points,rgb('32414a')*u(.6,1.39),8,flutes=4,rough=.21)
for sign in (-1,1):
    for k in range(5):
        d=u(-.88,.75)
        z=-10.-k*2.873
        x=sign*(6.1+k*.45)
        knots=[(x*1.35+d,-13,z+2,2.4),(x*.95,-5.7,z+.14,1.7),
               (x*1.04+d,-.091,z-.82,1.3),(x*1.31,5.,z+1.,1.47),
               (x*1.14+d,9.12,z+.52,1.13),(x*1.07,15.1,z-.3,.63),(x*.771,20,z-1,.38)]
        bark("Buttress root",knots,towards(rgb("6e5050"),rgb("3c4f5c"),k/4),4)
    # Overgrowing arch stops short of the ascent spline.
    for j in range(3):
        side=sign
        lh=u(-1,1)
        knots=[(sign*14,-8,-2-j*1.47,2.3),(sign*(11.21+j*.987),1+lh,-2-j,1.38),
            (sign*(9.73+.71*j),5.77+lh,-3-j,.89),(sign*9.7,8.43+lh,-4.95-j,.74),
            (sign*(7.58-j*.246),10.48+lh,-6.14-j,.561),(sign*(3.92+j*.37),13.58+lh,-7-j,.18)]
        bark("Outer fold",knots,ash*u(.86,1.13),4)
    # Submerged shelves along the two sides. There is a gap under the centre.
    for k in range(3):
        z=-6.1-3.413*k
        for i in range(6):
            x=sign*(4.52+i*1.612)
            y=-3.68+.72*i-.29*k
            r=u(.91,1.52)
            art.lump('Heart','Mossy outcrop',(x,y-1.616,z),(1.54*r,1.87*r,1.46*r),rgb('48585c')*u(.82,1.18),
                     rng,.133,8,.691,smooth=True,strata=.15)
            if k<2:
                seat=A([x,y+.067,z+.061])
                moss(seat,.67)
                if i%2==1 or i==0:
                    sprout(seat,u(.783,1.53),u(.887,1.661),u(.482,2.484))
                    sprig(seat+UP*.296,.34)
    # Two rising roots, framed to either side of the player's team.
    for k in range(2):
        knots=[(sign*(3.6+k),-8.6,-4.82,.81),(sign*(5.1+1.23*k),-4.2,-4.41-k,.63-.13*k),
            (sign*(7.9+1.64*k),-1.25-1.52*k,-3.84-.68*k,.85-.18*k),(sign*(10.4+1.435*k),1.6-.41*k,-1.514-.29*k,.67-.16*k),
            (sign*(11.638+k),4.932,-1.61,.381),(sign*(13.07+1.48*k),8,-.871-1.4*k,.052)]
        bark("Gnarled knee",knots,umber*(1.25+.21*k),4)
    for i in range(3):
        p=A([sign*(9.53+i*.93),.767+i*1.267,-1.29])
        moss(p,u(.751,.96))
        sprout(p,u(1,1.772),u(1.3,1.96),1.81+sign*.748)
        sprig(p+UP*.287,.37)
    # Hanging shoots coil around the same roots. Shape and weight differ by tip.
    for j in range(10):
        x0=sign*(6.22+.447*j)
        z=-8.51 if j%2==0 else -6.68
        y0=u(9.481,11.38)
        h=u(3.38,7.77)
        phase=u(0,tau)
        reach=u(.26,.819)
        def drop(t):
            return A([x0+sin(t*5.214+phase)*reach,y0-h*t,z+sin(t*7.26+phase)*.55])
        pipe('Cork','Catkin cord',[(*drop(t),.018+.066*(1-t)) for t in np.linspace(0,1,13)],rgb('61443d'),5)
        for i in range(11):
            a=phase+i*2.444
            pos=drop(.143+i*.084)
            s=u(.28,.62)
            leaf(pos,(polar(a)-.781*UP)*s,.283*s,front+UP*.83,rgb('264841'),
                 rgb(pick(['438379','88a68a','ad8286'])),'Hanging leaf',s*.157)
        if j%3:sprig(drop(1),u(.136,.274))
    # Three moss-covered roots blend into the worn rim below the lamp posts.
    for j in range(3):
        q=A([sign*(4.4+j*.718),-1.6-.177*j,-3.3-.82*j])
        pipe('Cork','Ledge runner',[(*(q+sign*polar(0)*t*2.2+UP*.56*sin(pi*t)-front*t*.6),.21*(1.3-.83*t)) for t in np.linspace(0,1,9)],rgb("66483b"),7)
        moss(q,.534)
        sprout(q,.882,1.14,sign*.67+1.57)
# A remote curtain of slender branches. Strands meet an old knuckle high in
# the cleft and two distinct cross roots. Visible only between the larger ribs.
roots=[
    [(-12,-7.21,-21,1.818),(-7,-3.3,-22,1.4),(-2,-.4,-21,.812),(1,.046,-21.5,.638),(4,1.779,-22,.431),(7,6.34,-22,.121)],
    [(15,-7,-24,2.38),(7,-4.73,-23,1.61),(2,-1.94,-21.64,1.14),(-1,1.26,-22,.53),(-5,2.83,-23,.334),(-11,3.8,-23,.092)],
    [(-15,1,-22,1.08),(-8,2.26,-21.93,.783),(-4.76,6.51,-22.11,.454),(-4.78,11,-21,.281),(-3.52,14,-20,.096)],
    [(16,2,-23,1.104),(8,5.46,-21,.97),(7,7.713,-20,.916),(2,12,-21,.39),(-2,17,-22,.092)]]
for j,knot in enumerate(roots):
    bark('Interlocked root',knot,rgb('4c4645'),3)
    course=tesselate(knot,6)
    for i in range(9):
        x,y,z,r=course[rng.randint(3,len(course)-3)]
        ps=[(x+.264*sin(t*4+i),y-t*(1.46+.266*j),z+r*.6+.391*sin(t*4),.072-.048*t) for t in np.linspace(0,1,6)]
        pipe('Heart','Runner',ps,rgb("34605a"),4)
        for k in range(2,6):
            q=A(ps[k][:3])
            leaf(q,A([.29*(-1)**k,-.46,.133]),.162,front,rgb('495c46'),rgb('83aa83'),'Distant frond')
        if i%2==0:
            sprig(A(ps[-1][:3]),.223)
from relief_clearance import separate
separate(art,{'Cork','Ferns','Heart'},guard=.0039,limit=.061)
# Shift outer cambium off the two nearly parallel split faces at the
# left crook and the rear junction. Keep both seam ends in the bark.
for rib in art.objects:
    if rib['name'] in ('Exposed fibre.011','Exposed fibre.084'):
        rib['p'] += A([.038,-.015,.043])
        if rib['name']=='Exposed fibre.011':
            points=rib['p'].reshape(-1,5,3)
            for k,ring in enumerate(points):
                ring += A([.147,.031,.18])*sin(pi*k/(len(points)-1))
art.export({'Cork':('Wood',False,0,0),'Heart':('Slate',False,0,0),
    'Ferns':('SmoothPlastic',False,0,0),'Droplets':('Neon',False,0,0),'Interior':('Neon',False,0,0)},
    [('Gallery',(0,5.25,16.55),(0,2.7,0),48),('Curtain',(2.41,4.519,4.62),(7.93,4.21,-6.221),46),
     ('Heart',(-2.12,3.8,-5.7),(-1.026,3.76,-21.93),50),('Knee',(-7.23,1.065,2.16),(-10.226,1.46,-1.47),35)],
    [((-5.1,5.45,-4.1),(255,179,128),2.94,8),((5.1,5.77,-4.4),(255,193,119),3.49,8),
     ((0,6,-14),(92,170,205),5.87,18),((-8,6,3),(146,213,209),2.93,7),((7,6,3),(122,180,212),3.17,8)])
