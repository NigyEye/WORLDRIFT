"""Heartwood pendant, origin at the centre of its light. Each part is
editable. The world uses this one glass, frame and fringe at three sizes."""
from atmosphere_kit import Atelier,A,UP,rgb,polar,unit,quad,pi,tau,sin,cos,tesselate
import random
import numpy as np
rng=random.Random(9203)
u=rng.uniform
art=Atelier("SilkLamp")
brass=rgb("ce8b45")
brown=rgb("43221b")
black=rgb("2c2223")
jade=rgb("518979")
amber=rgb("e18f3f")
cream=rgb("ffd69a")
def turn(tag,rows,n=12,layer="Case",twist=0,rough=0):
    P=[];C=[];F=[]
    for j,(y,r,tone) in enumerate(rows):
        for i in range(n):
            a=tau*(i+.5)/n+twist*j
            p=UP*y+polar(a)*r*(1+rough*sin(4*a-.6*j))
            P.append(p)
            C.append(tone*(.929+u(-.039,.044)+.096*sin(3*a+.26)))
            if j:
                x=(j-1)*n+i;l=(j-1)*n+(i+1)%n
                quad(F,x,x+n,l+n,l)
    k=(len(rows)-1)*n
    for i in range(1,n-1): F.extend([(0,i,i+1),(k,k+i+1,k+i)])
    art.add(layer,tag,P,F,C,False)
def pipe(tag,points,tone,sides=5,sub=1,layer="Case"):
    return art.pipe(layer,tag,tesselate(points,sub) if sub>1 else points,tone,sides)
# Each pane has a shallow convex belly and varying colour across its paper fibres.
for i in range(8):
    a=tau*(i+.5)/8
    out=polar(a);side=polar(a+pi/2)
    P=[];C=[];F=[]
    for j,(y,r,v) in enumerate([(-.624,.405,.42),(-.535,.453,.69),(-.32,.481,.92),
            (-.17,.493,1),(.26,.497,.97),(.523,.468,.79),(.62,.421,.53)]):
        for k in range(7):
            x=k/3-1
            q=(out*(1+.033*(1-x*x))+side*.412*x)*r+UP*y
            P.append(q)
            C.append((cream*(1-abs(x)) +amber*abs(x))*v*u(.93,1.05)*.81)
            if j and k:
                z=len(P)-1;quad(F,z-8,z-1,z,z-7)
    art.add('RicePaper','Vellum fold',P,F,C,False)
    spine=polar(tau*i/8)
    path=[(*(spine*x+UP*y),w) for y,x,w in [(-.695,.44,.049),(-.55,.493,.033),(-.12,.541,.026),(.25,.544,.033),(.574,.511,.041),(.709,.44,.048)]]
    pipe("Bent reed",path,brown,6)
    for sign in (-1,1):
        ps=[(*(out*r+side*x+UP*y*sign),w) for r,x,y,w in [
            (.481,-.18,.419,.016),(.523,-.089,.535,.019),(.516,0,.423,.023),
            (.515,.089,.535,.019),(.481,.18,.419,.016)]]
        pipe("Crown lace",ps,black,4)
        ps=[(*(out*r+side*x+UP*y*sign),w) for r,x,y,w in [
             (.513,-.021,.535,.019),(.55,.009,.434,.023),(.549,0,.344,.006)]]
        pipe("Etched lance",ps,brass,4)
        pipe("Rivet",[(*(spine*.466+UP*.621*sign),.035),(*(spine*.552+UP*.621*sign),.022)],brass,6)
    if i%2==1:
        ps=[(*(out*(.5+.119*x)+UP*(.625+y*.161)),w) for x,y,w in [(0,0,.054),(1,.27,.042),(1.38,.833,.009)]]
        pipe("Cap spur",ps,brass)
for sign in (-1,1):
    for k in range(2):
        y=sign*(.483+.063*k)
        r=.521-.017*k
        turn('Binding',[(y-.013,r-.003,black),(y,r,brass),(y+.012,r-.004,brown)],8)
turn("Bottom flange",[(-.831,.152,black),(-.757,.387,brown),(-.731,.519,brass),
    (-.67,.565,brown),(-.623,.54,black),(-.603,.533,brass),(-.565,.444,brown)],8)
turn("Peaked cap",[(.559,.452,black),(.578,.554,brass),(.63,.556,brown),(.672,.61,brown),
    (.716,.608,brass),(.749,.491,brown),(.862,.366,black),(.957,.137,brass)],8)
turn("Brass collar",[(.941,.058,black),(.984,.16,brown),(1.036,.189,brass),(1.078,.124,brass),(1.123,.067,black)],12)
for i in range(8):
    d=polar(i*pi/4)
    pipe('Chased seam',[(*(d*r+UP*y),t) for r,y,t in [(.561,.723,.026),(.38,.852,.034),(.156,.94,.021)]],brass,4)
for m in (-1,1):
    pp=[(m*r,y,0,w) for r,y,w in [(.282,.825,.033),(.317,1.109,.035),(.179,1.293,.034),(0,1.351,.026)]]
    pipe('Harp',pp,brass,6,3)
turn('Swivel',[(1.293,.037,brown),(1.345,.077,jade),(1.411,.026,brass)],8)
turn('Tassel bead',[(-1.106,.054,brass),(-1.024,.12,jade),(-.944,.101,jade),(-.923,.066,brass),
    (-.85,.095,brown),(-.811,.063,brass)],8,layer='Fringe')
for i in range(21):
    a=tau*(i/14 if i<14 else (i-14+.36)/7)
    d=polar(a)
    s=u(.122,.146) if i<14 else u(.052,.073)
    h=u(.387,.611)
    pipe('Woven thread',[(*(d*r-UP*(1.07+h*t)),w) for r,t,w in [(s*.516,0,.009),(s*.85,.4,.012),(s,1,.006)]],
        rgb('9d372b')*u(.68,1.13) if i%7 else brass,4,layer='Fringe')
from relief_clearance import separate
separate(art,{'Case','Fringe'},.00168,.011)
art.export({'Case':('Metal',False,.026,0),'RicePaper':('Neon',False,0,0),'Fringe':('Fabric',False,0,0)},
    [('Pendant',(1.7,.139,4.27),(0,-.071,0),40),('Crown',(.36,1.763,2.127),(-.011,.68,0),38),
    ('Braid',(-.911,-1.23,1.88),(0,-1.008,0),39),('Front',(0,.82,4.38),(0,0,0),46)],
    [((1,2.9,1.2),(255,202,151),3.7,3),((-2,.71,2.714),(152,190,228),1.81,3),((.323,-1.26,.59),(211,106,82),1.17,2)])
