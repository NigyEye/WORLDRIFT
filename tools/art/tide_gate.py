"""An original tidal gateway. Editable masonry, currents, mechanical orbits,
thin hammered details, broken stairs, and a rift behind the water column.
Rotating layers are authored around the same game-space origin.
"""
from atmosphere_kit import Atelier, A, UP, rgb, tesselate, quad, unit, towards
import numpy as np
from math import sin,cos,tau,pi,sqrt
import random

art=Atelier("TideGate")
rng=random.Random(437609)
u=rng.uniform
pick=rng.choice
FRONT=A([0,0,1.])
dark=rgb('242938')
gold=rgb('bf945e')
sun=rgb('fce0a7')
steel=rgb('778ba3')
flake=rgb('96cdce')
pearl=rgb('d8f6ff')

def ray(a,z=0):
    return A([cos(a),sin(a),z])

def path(layer,tag,ps,tone,steps=6,rough=0):
    return art.pipe(layer,tag,ps,tone,steps,rough=rough,flutes=4)

def cab(layer,name,q,radii,c,n=6,smooth=False):
    return art.lump(layer,name,q,radii,c,rng,.064,n,.49,strata=.091,smooth=smooth)

def arc(layer,name,b,e,r,z,size,color,N=16,profile=6):
    stations=[(*(r*ray(a)+FRONT*z),size) for a in np.linspace(b,e,N)]
    path(layer,name,stations,color,profile)

def block(layer,name,a,b,near,far,z0,z1,tone,wear=.02):
    # Tangential stone with a broken, double-chamfered edge.
    P=[];C=[];F=[]
    for depth,bevel,bright in ((z0,wear,.53),(z0+wear,0,.61),(z1-wear,0,.91),(z1,wear,1.254)):
        sides=[(near+bevel,a+bevel/near),(far-bevel,a+bevel/far),(far-bevel,b-bevel/far),(near+bevel,b-bevel/near)]
        for rad,theta in sides:
            P.append(ray(theta)*rad+FRONT*(depth+u(-.117,.106)*wear))
            C.append(tone*u(.914,1.097)*bright)
    for i in range(3):
        for j in range(4):
            q=4*i+j;l=4*i+(j+1)%4
            quad(F,q,l,l+4,q+4)
    quad(F,0,3,2,1);quad(F,12,13,14,15)
    art.add(layer,name,P,F,C,False)

def glyph(layer,a,r,z,n,span=1):
    # Twelve asymmetric marks of an old script, cut as angular fillets of metal.
    x=ray(a+pi/2);y=ray(a)
    q=y*r+FRONT*z
    left=-1 if n%2 else 1
    points=[(-.071*left,.051),(.028*left,.007),(-.012*left,-.126)] if n%3 else [(-.058,-.064),(.0,.052),(.056,-.069)]
    lines=[points,[(.008,.123),(.008,-.018)]]
    if n%4<2:lines.append([(-.067,-.072),(.055,-.072)])
    for line in lines:
        path(layer,'Chisel sign',[(*(q+(x*m+y*v)*span),.0123*span) for m,v in line],sun,5)

# The opening is surrounded by two fractured rings of real keystones. The
# inner stone surface catches blue bounce. The outside is desaturated schist.
for j,(count,r0,r1) in enumerate(((24,1.713,2.053),(31,2.052,2.285))):
    for i in range(count):
        a,b=tau*i/count,tau*(i+1)/count
        mid=(a+b)*.5
        if j==1 and i in (0,5,9,13,17,28):continue
        loss=(.201 if i%4==0 else .049) if j==1 else 0
        z1=.463-.22*j+u(-.058,.061)
        tone=pick([rgb('495260'),rgb('555869'),rgb('495e71'),rgb('393e50')])
        end_r=r1+u(-loss,.082)
        block('Jambs','Vault stone',a+.006,b-.005,r0+.004,end_r,
              -.328-j*.17,z1,tone,.051 if j==0 else .035)
        if j==0:
            glyph('Engraving',mid,1.879,z1+.008,i)
            block('Engraving','Vein of bronze',a+.019,b-.019,1.724,1.75,z1-.017,z1+.014,gold,.004)
        for k in range(3):
            angle=u(a+.02,b-.037)
            p=ray(angle)*(end_r-.048)+FRONT*(z1-.006)
            q=p+ray(angle+pi+u(-.68,.54))*u(.028,.103)
            path('Jambs','Stone notch',[(*(p-FRONT*.003),.011),(*q,.003)],dark*.516,4)
        if j==1 and i%2==0:
            q=ray(mid)*2.12+FRONT*z1
            cab('Engraving','Cast stud',q,(.056,.058,.056),gold,7)
# Bronze ribs follow the weathered rim. Each is incomplete by design.
for i in range(8):
    a=tau*i/8
    for j in range(2):
        arc('Engraving','Cladding seam',a+.017,a+pi/4-.045,2.08+j*.042,.27-j*.052,.023 if j==0 else .011,gold if j==0 else sun)
    q=ray(a)
    cx=ray(a+pi/2)
    if i!=6:
        path('Engraving','Gothic finial',[(q[0]*2.01,q[1]*2.01,.327,.055),
             (q[0]*2.231,q[1]*2.231,.314,.121),
             (q[0]*2.524,q[1]*2.524,.221,.008)],gold,5)
    for hand in (-1,1):
        ps=[(*(q*r+cx*x*hand+FRONT*z),w) for r,x,z,w in ((2.166,.021,.327,.056),
             (2.281,.141,.373,.046),(2.368,.193,.279,.016))]
        path('Engraving','Scored wing',ps,steel,5)
# Pointed central cap and carved water channels leading through it.
for sign in (-1,1):
    path('Engraving','High split',tesselate([(sign*.48,2.067,.32,.067),
        (sign*.206,2.429,.278,.148),(sign*.126,2.653,.16,.076),(sign*.021,2.748,.113,.016)],5),gold,8,.112)
    path('Engraving','Inlay',tesselate([(sign*.37,2.102,.409,.022),
        (sign*.191,2.394,.435,.047),(sign*.143,2.578,.306,.009)],5),sun,6)
    for j in range(5):
        h=-.44-j*.347
        p=A([sign*(1.964+j*.07),h,-.103])
        cab('Jambs','Buttress',p,(.316+.054*j,.289,.534),steel*(.526-.017*j),8)
        cab('Jambs','Cap moulding',p+UP*.203+FRONT*(.044+.01*j),(.332+.058*j,.079,.557),steel*.726,8)
    for j in range(3):
        x=sign*(2.112+j*.167)
        y=.293-j*.452
        h=1.179-j*.121
        path('Jambs','Eroded spire',[(x,-1.676-.103*j,.077*j,.165),(x,y,.037-.084*j,.152),
          (x,y+h*.63,-.173,.071),(x+sign*.063,y+h,-.11,.009)],steel*.623,7,.073)
        path('Engraving','Spire crest',[(x,y+.01,.185,.054),(x+.012,y+h*.672,-.082,.012)],gold,5)
for j in range(5):
    py=-1.613-j*.168
    front=.36+j*.277
    for i in range(-2,3):
        cab('Jambs','Worn stair',A([i*.694*(1+.1*j),py,front]),(.453+.038*j,.131,.339),steel*u(.6,.81),8)
    for i in range(2):
        a=1 if i else -1
        cab('Engraving','Step boss',A([a*(1.26+j*.137),py+.093,front+.23]),(.076,.043,.082),gold)
for sign in (-1,1):
    for i in range(31):
        p=A([sign*u(1.74,2.488),u(-2.10,-1.918),u(.136,.51)])
        s=u(.032,.184)
        cab('Jambs','Rock chip',p,(s,s*u(.44,1.18),s),steel*u(.36,.86))
# Watery throat, running inwards under the near rim. Its curved profile,
# distinct depths, and streaks keep it readable when the eye shifts sideways.
def throat(d,a):
    return ray(a)*d+FRONT*(.107-1.855*(1-d/1.82)**1.39+.061*sin(3*a-d*5.61))
P=[];C=[];F=[];N=74
for j in range(24):
    radius=.012+j/23*1.79
    for i in range(N):
        a=tau*i/N
        p=throat(radius,a)
        P.append(p)
        curve=sin(a*5-radius*7+.4*sin(11*a))
        scatter=1+.192*curve+.147*sin(a*12-radius*4)+u(-.071,.11)
        rim=max(0,(radius-1.465)*3)
        tone=towards(rgb('251641'),rgb('144068'),radius*.58)
        C.append(tone*scatter+rgb('387693')*rim**2)
        if j:
            x=(j-1)*N+i;y=(j-1)*N+(i+1)%N
            quad(F,x,x+N,y+N,y)
mid=len(P);P.append(A([0,0,-1.85]));C.append(dark)
for j in range(N):F.append((mid,j,(j+1)%N))
art.add('Current','Undertow',P,F,C)
for j in range(59):
    b=tau*(j+u(-.16,.16))/59
    reach=u(.4,1.352)
    far=u(1.235,1.751)
    width=u(.009,.029)
    ps=[]
    for i in range(16):
        t=i/15
        d=far-min(reach,far-.193)*(1-t)
        p=throat(d,b+d*1.316+.052*sin(t*7))+FRONT*(.03+.014*(j%4))
        ps.append((*p,width*(.19+.78*sin(t*pi))))
    path('Current','Spun silver',ps,pick([rgb('55b9bd'),rgb('5184a4'),rgb('6e7cbd'),rgb('366692')]),5)

for ring in range(2):
    layer=('Rotor','Astrolabe')[ring]
    R=1.647-ring*.235
    z=.289-ring*.346
    for i in range(6):
        a=i*tau/6
        arc(layer,'Moving collar',a+.019,a+pi/3-.055,R,z,.047-ring*.015,steel if ring else gold,N=22,profile=7)
        arc(layer,'Luminous edge',a+.057,a+pi/3-.072,R-.054,z+.021,.0098,pearl if ring else flake,N=20)
        cab(layer,'Orbit garnet',ray(a)*R+FRONT*z,(.071,.082,.07),sun if ring else pearl)
        for j in range(6):
            b=a+j*.139+.082
            p=ray(b)
            path(layer,'Tooth',[(*(p*(R-.018)+FRONT*z),.024),
               (*(p*(R-(.184 if j==2 else .101))+FRONT*(z-.076)),.006)],gold if j==2 else steel,5)
    for i in range(32):
        a=u(.02,tau)
        p=ray(a)*u(.91,1.32)+FRONT*u(-.26,.621)
        v=ray(a+pi*.263)+FRONT*u(-.61,.64)
        radius=u(.008,.028)
        path(layer,'Ice in orbit',[(*p,radius*.14),(*(p+v*radius*1.45),radius),(*(p+v*radius*4),radius*.18)],pearl if i%3==0 else flake,5)

# A narrow fracture, dark at both edges and liquid-bright at the middle.
knots=[(-.113,-1.209,-.435),(.107,-.672,-.214),(-.203,-.211,-.186),(.098,.186,-.177),
       (-.056,.497,-.294),(.123,1.16,-.398)]
for hand in (-1,1):
    for j in range(3):
        path0=[]
        for i,knot in enumerate(knots):
            t=i/(len(knots)-1)
            w=.074*sin(t*pi)+.013
            q=A(knot)+A([hand*w*(1.381+1.233*j),.104*sin(i+j),-.123*j])
            path0.append((*q,w*(1.18-.08*j)))
        path('Iris','Cracked core',tesselate(path0,2),[rgb('57b2c7'),rgb('354273'),rgb('352752')][j],5)
    for j in range(11):
        t=u(.08,.947)
        a=hand*(.43+.389*sin(t*pi))
        p=A([a+u(-.17,.23),2*t-1,u(-.519,.25)])
        s=u(.026,.078)
        cab('Iris','Broken mirror',p,(s,s*u(1.134,2.4),s*.71),pick([gold,steel,pearl]),5)
ps=[]
for i,p in enumerate(knots):
    ps.append((p[0],p[1],p[2]+.082,.011+.091*sin(pi*i/(len(knots)-1))))
path('Iris','World scar',tesselate(ps,2),rgb('c5f9ff'),7)
for i in range(9):
    t=i/8
    a=tau*t*.5-.63
    p=ray(a)*2.192+FRONT*.411
    if i==3 or i==6:
        cab('Engraving','Crest glass',p,(.091,.139,.108),flake,n=6)
materials={
    "Jambs":('Slate',False,0,1),"Engraving":('Metal',False,.03,1),
    "Current":('SmoothPlastic',False,0,1),"Rotor":('Metal',False,.05,1),
    "Astrolabe":('SmoothPlastic',False,.015,1),"Iris":('SmoothPlastic',False,0,1),
}
from relief_clearance import separate
separate(art,set(materials),guard=.00278,limit=.0172)
art.export(materials,[
    ('Passage',(0,.76,9.12),(0,0,0),37),
    ('Vault',(3.742,1.251,7.44),(0,0,0),42),
    ('Crest',(.154,3.187,2.18),(.072,2.127,.37),38),
    ('Spiral',(-.42,.84,3.72),(0,.1,-.28),37)],
    [((-2,4,4),(191,214,255),4.4,6),((3,-2,4),(251,205,172),2.6,4),
     ((0,.22,.93),(107,208,223),1.18,3)])
