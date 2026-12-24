"""An original tidal planet with tilted rings and broken outlying satellites."""
from math import sin, cos, tau, pi, asin
from atmosphere_kit import A, unit, rgb, quad
import numpy as np
import random


def horizon(art,eye,forward,side,up):
    r=random.Random(2431193)
    distance=77.
    pos=eye+distance*(forward+.445*side+.321*up)
    radius=3.155
    tilt=.214
    axis=unit(side*.235+up-.206*forward)
    horizontal=unit(np.cross(forward,axis))
    near=unit(np.cross(horizontal,axis))
    sun=unit(-.57*horizontal+.62*axis+.27*near)
    basetone=rgb('493d82')
    day=rgb('beace6')
    dark=rgb('1b1a3e')
    lit=rgb('bab0fa')
    rings=[(1.233,1.289,.38),(1.301,1.465,.58),(1.469,1.52,.41),
        (1.535,1.587,.78),(1.60,1.762,.95),(1.763,1.804,.425),(1.887,1.976,.77),
        (1.985,2.035,.85),(2.071,2.094,.61),(2.16,2.222,.259)]
    # Latitude bands cut through a long storm, with light extinct in the
    # shadow cast by the ring. It remains a closed sphere seen from the side.
    P=[];C=[];F=[]
    n,H=52,31
    for j in range(1,H):
        lat=-pi*.5+pi*j/H
        for k in range(n):
            a=tau*k/n
            normal=(horizontal*cos(a)+near*sin(a))*cos(lat)+axis*sin(lat)
            p=pos+radius*normal
            P.append(p)
            stage=lat+.017*sin(6*a+lat)+.03*sin(5*lat-2*a)
            wave=.24*sin(19*stage)+.09*sin(49*stage)+.045*sin(65*stage+2*a)
            edge=(1-abs(normal@near))**3.8
            fall=np.clip((normal@sun+.13)*1.21,0,1)**.79
            t=-(normal@axis)/(sun@axis)
            ground=np.linalg.norm(normal+t*sun)
            if t>0 and 1.21<ground<2.1:fall*=.63
            shade=dark*(.73+.24*wave)+fall*(day+wave*basetone*1.23)
            C.append(shade+edge*(.47+.58*fall)*lit)
            if j>1:
                b=(j-2)*n+k; c=(j-2)*n+(k+1)%n
                quad(F,b,b+n,c+n,c)
    south=len(P);P.extend([pos-axis*radius,pos+axis*radius]);C.extend([dark,day])
    for k in range(n):
        i=(k+1)%n
        F.extend([(south,k,i),(south+1,(H-2)*n+i,(H-2)*n+k)])
    art.add('Orrery','Shepherd globe',P,F,C)
    for u,v,brightness in rings:
        P=[];C=[];F=[]
        n=104
        for k in range(n):
            a=tau*k/n
            vec=horizontal*cos(a)+near*sin(a)
            x=vec*radius*(u+v)*.5
            shadow=1
            if x@sun<0:
                shadow=.22+.78*np.clip((np.linalg.norm(x-sun*(x@sun))/radius-.936)*6,0,1)
            for s in (u,v):
                P.append(pos+radius*s*vec)
                C.append(lit*(.71+.1*sin(6*a)+r.uniform(-.05,.133))*brightness*shadow*(1.12 if s==u else .84))
            i=k*2;t=((k+1)%n)*2
            quad(F,i,t,t+1,i+1)
        art.add('Orrery','Stratified ring',P,F,C)
    # Two orphan moons and a stream of actual rocks in the largest gap.
    for i in range(65):
        a=r.uniform(.65,3.8)
        d=radius*r.uniform(1.804,1.88)
        q=(horizontal*cos(a)+near*sin(a))*d
        s=r.uniform(.013,.052)
        if i<2:
            q=[(-2.057*horizontal+.447*axis-.343*near), (1.73*horizontal-.59*axis+1.26*near)][i]*radius
            s=[.287,.193][i]
        c=pos+q+axis*r.uniform(-.083,.083)
        art.lump('Orrery','Satellite' if i<2 else 'Ice moonlet',c,(s,s*.93,s*.942),
                 day*.67 if i<2 else lit*.79,r,n=10 if i<2 else 4,smooth=i<2)
    return pos
