"""Eight small currents of fractured ice, with independent facets.
Blender stores separate pieces. The game places small groups in a 3D viewport
inside the moving glass. Coordinates also define the tenfold proof views.
"""
from atmosphere_kit import Atelier, A, UP, rgb, quad, unit, towards
import random, numpy as np
from math import cos,sin,pi,tau
art=Atelier("Frazil")
rng=random.Random(741551)
r=rng.uniform
def flake(layer,p,length,radius,tilt,habit):
    axis=unit(A([cos(tilt),sin(tilt),r(-.31,.27)]))
    side=unit(np.cross(A([0.,0.,1.]),axis))
    face=unit(np.cross(side,axis))
    n=rng.choice([4,5,5,6])
    start=r(0,tau)
    whole=r(.3,.84)
    lip=r(-.29,.29)
    P=[];C=[];F=[]
    # Uneven fracture. A pointed keel below a broad sheared split face.
    for i,(t,w) in enumerate(((-.46,.103),(-.21,.84),(.208,1),(.418,.54))):
        for j in range(n):
            angle=start+(j+.024*i)*tau/n
            k=cos(angle)
            z=sin(angle)
            t1=t+.082*k+r(-.054,.054)
            rw=w*radius*r(.81,1.08)
            if habit==1 and k>0:rw*=.72
            P.append(p+length*t1*axis+side*(k*rw+lip*radius*t1)+face*(z*rw*whole))
            tone=('294666','729bc5','d7edff','ffffff')[i]
            if j%3==0:tone=('88aec6','dbf1ff','94c7ee','eafcff')[i]
            C.append(rgb(tone)*r(.62,1.07))
            if i:
                a=(i-1)*n+j;b=(i-1)*n+(j+1)%n
                quad(F,a,a+n,b+n,b)
    for i in range(1,n-1):F.extend([(0,i,i+1),(3*n,3*n+i+1,3*n+i)])
    art.add(layer,'Cleft shard',P,F,C,False)
    if length>2.8:
        # A separate bevel, clipped at both ends of a break line.
        a,b=P[n],P[n*2]
        rim=unit(np.cross(b-a,P[n*2+1]-a))
        line=[towards(a,b,.12),towards(a,b,.5)-axis*.023,towards(a,b,.81)]
        points=A([line[0],line[1]+side*radius*.072,line[2],line[1]+face*.083])+rim*.017
        art.add(layer,'Slant of light',points,[(0,1,3),(3,1,2)],[rgb('ecfaff'),rgb('badbff'),rgb('c5f9ff'),rgb('ffffff')],False)

materials={}
for index in range(8):
    layer='Grain'+str(index+1)
    materials[layer]=('SmoothPlastic',False,0,1)
    at=A([((index%4)-1.5)*21,6.51-index//4*13,0.])
    # Stagger the groups. No equal spacing and no hail of square pixels.
    for j in range(13):
        x=(j%5-2)*3.79+(j//5-1)*.84+r(-.71,.71)
        p=at+A([x,(j//5-1)*3.31+r(-.61,.64)+.51*sin(x*.52+index*.8),r(-1.83,1.73)])
        size=r(2.45,3.98) if j==6 or (index%2==0 and j==2) else (r(.94,2.14) if j%3 else r(.43,1.066))
        width=r(.183,.325)*size
        flake(layer,p,size,width,r(-1.41,1.37),index%3)
    for j in range(12):
        # Opaque grains scatter with the larger prisms. These are tiny
        # tetrahedra with a cold lower plane and one sliver of reflected light.
        p=at+A([r(-9.1,9.1),r(-4.33,4.35),r(-1.43,1.46)])
        radius=r(.15,.487)
        P=p+A([(-.58,.81,-.194),(.417,-.26,.526),(.781,.39,-.327),(-.317,-.66,-.226)])*radius
        art.add(layer,'Ground ice',P,[(0,1,2),(1,0,3),(2,1,3),(0,2,3)],
                list(map(rgb,['91bbc7','a9e3ff','c8f6ff','3d5874'])),False)
art.export(materials,[
    ('Drift',(0,.12,56),(0,0,0),45),
    ('Knife edge',(-10.4,6.75,16),(-10.5,6.51,0),47),
    ('Blue ice',(11.86,-4.17,10.64),(10.58,-6.59,.18),39),
    ('Silence',(-30,13.04,18.6),(-31.5,6.51,.1),40)],
    [((-22,31,25),(220,245,255),4.12,53),((34,-26,15),(140,193,241),3.12,51)])
