"""Plant roots against the same barycentric surface used by RiparianValley."""
from atmosphere_kit import Atelier, A, CLIENT, rgb, tesselate, quad, unit, towards, UP, polar
from collections import defaultdict
from math import floor,cos,sin,pi,tau,sqrt
import numpy as np
import struct,base64,zstandard,random,re

class Bank:
    def __init__(self):
        self.map=defaultdict(list)
        base=CLIENT/'RiparianValley/Data'
        for name in ('WestShore','EastShore','WestSoil','EastSoil','RiverBed','SakuraSoil'):
            files=sorted(base.glob(name+"Geometry*.luau"))
            pieces=[s for p in files for s in re.findall('[A-Za-z0-9+/=]{40,}',p.read_text())]
            raw=zstandard.ZstdDecompressor().decompress(base64.b64decode(''.join(pieces)))
            n,k,*center=struct.unpack_from('<HHfff',raw)
            V=np.ndarray((n,8),'<f4',buffer=raw,offset=16)[:,:3].astype(float)+center
            F=np.frombuffer(raw,'<u2',offset=16+n*32).reshape(-1,3)
            assert len(F)==k
            for tri in V[F]:
                x,y,z=tri[0]
                b,c=tri[1]-tri[0],tri[2]-tri[0]
                normal=np.cross(c,b)
                det=normal[1]
                if abs(det)<.00001:continue
                args=(x,y,z,c[2]/det,-c[0]/det,-b[2]/det,b[0]/det,b[1],c[1],unit(normal)*np.sign(det))
                left,deep=np.floor(tri.min(0)[::2]/5).astype(int)
                right,front=np.floor(tri.max(0)[::2]/5).astype(int)
                for i in range(left,right+1):
                    for j in range(deep,front+1): self.map[i,j].append(args)
    def surface(self,x,z):
        top=-1e4; result=None
        for ox,oy,oz,bx,bz,cx,cz,by,cy,n in self.map[floor(x/5),floor(z/5)]:
            dx=x-ox; dz=z-oz; b=dx*bx+dz*bz; c=dx*cx+dz*cz
            if b< -1e-6 or c< -1e-6 or b+c>1.000001:continue
            y=oy+b*by+c*cy
            if y>top:
                top=y;result=n
        if result is None:raise ValueError((x,z))
        return top,result
    def point(self,x,z,h=0):
        return A((x,self.surface(x,z)[0]+h,z))

ground=Bank()
at=ground.point
rng=random.Random(741695)
rand=rng.uniform
pick=rng.choice
art=Atelier('DeepGrove')

def path_point(x,z):
    # Nine existing steps run out of the hollow at -0.39 radians.
    rx,rz=x-19,z+17
    side=rx*cos(.39)+rz*sin(.39)
    depth=-rx*sin(.39)+rz*cos(.39)
    return abs(side-9.6)<4.2 and 0<depth<16.2

def buttresses():
    channels=[
        [(30.7,-16.5,10,.21),(28.6,-16.2,7.56,1.1),(27.5,-16,5.75,1.61),(25.8,-16,3.8,2.05),(24,-15,2.24,1.94),(21,-12,.89,1.67),(19,-10,.54,1.54),(17,-9,.82,1.04),(16,-6,.43,.83),(14,-4,.32,.6),(13.6,-1,.21,.45),(11,1,.08,.28),(9,2,-.18,.06)],
        [(31,-17.2,12.4,.15),(28.4,-18,7.2,1.55),(25,-18,2.05,2.04),(22.4,-19,.72,1.66),(19.8,-18,.9,1.17),(15,-17,.3,1.09),(13,-14,.16,.71),(10,-13,.33,.41),(7,-11,-.18,.095)],
        [(30,-17.5,11.3,.19),(30.64,-15.7,8.42,.84),(31.67,-14.5,6.14,1.38),(32.2,-13,3.8,1.96),(33.5,-11,1.25,2.1),(32.2,-8,1.26,1.64),(31.6,-5,.72,1.32),(32,-.4,.37,.98),(30,1,.52,.73),(29,4,.27,.54),(25,7,.13,.41),(23.9,10,-.1,.07)],
        [(30.5,-17,9.3,.21),(31.9,-15.87,5.4,1.28),(32.5,-15,2.8,1.72),(36,-15,1.1,1.63),(39,-13,.6,1.26),(40,-10,.5,.72),(43,-8,.37,.67),(43,-6,-.16,.19)],
        [(30.5,-17.2,9.8,.14),(28,-19,5.8,1.4),(28,-20,2.6,2.13),(26,-23,.85,1.61),(24,-26,.64,1.35),(24.5,-29,.35,.87),(20,-31,.05,.46),(18,-34,-.16,.095)],
        [(31.1,-16.4,9.1,.24),(30,-19,4.62,1.96),(33,-20,2.4,1.72),(36,-23,.72,1.57),(37,-26,.3,.92),(41,-29,.28,.61),(47,-30,-.13,.14)],
        [(25,-15.6,2.18,.13),(23,-13,1.27,1.02),(20,-12,.9,.95),(20,-9,.52,.78),(18,-6,.39,.62),(19,-4,.2,.39),(17,-1,.25,.23),(16,.4,-.14,.055)],
        [(32.1,-9.6,1.06,.21),(32.6,-8,1.25,.84),(31,-5,.69,.66),(29.2,-3,.32,.62),(29,-1,.28,.44),(27,1,.32,.33),(26,4,.08,.21),(23,5,-.06,.08)],
        [(18,-9,.4,.14),(17,-8,.46,.69),(15,-8,.39,.56),(13,-6,.25,.38),(10,-6,.15,.25),(9.5,-3,-.25,.04)],
        [(35,-15,.64,.14),(36,-15,1.02,.92),(37.7,-10,.53,.78),(36,-7,.36,.53),(38,-3,.22,.46),(36,1,-.24,.08)]
    ]
    for ix,c in enumerate(channels):
        p=tesselate(c,4 if ix<6 else 3)
        column=np.vstack([[*at(x,z,h),r] for x,z,h,r in p])
        color=rgb(pick(['614239','543b32','634838','523a32','644a3f']))
        loops=14 if ix<6 else 8
        root=art.pipe('Buttress','Fluted root',column,color,loops,.87,5,.177,.3)
        vertices=root['p'].reshape((len(column),loops,3))
        for k in range(5 if ix<4 else 3):
            # Draw the bark braid along the upper ridges of the live root.
            cord=[]
            idx=k*2%loops
            n=len(column)
            for i,(x,y,z,r) in enumerate(column):
                a=(k+.88)*.17+i*.27
                point=towards(vertices[i,idx],vertices[i,(idx+1)%loops],.38+.35*sin(a))
                thickness=.084 if k%2 else .132
                if i in (0,n-1):point=towards(point,column[i,:3],.19)
                if i==n-2:point=towards(point,column[i,:3],.065)
                spread=max(.011,r*thickness*(.18+.82*abs(sin(pi*i/(n-1)))**.6))
                cord.append([*point,spread])
            art.pipe('Bark','Raised suber',cord,'6a4532' if k%2 else '442923',5,.53,light=.26)
        if ix in (0,2):
            for i in range(9,15,2):
                front=vertices[i,:]-column[i,:3]
                shelf=vertices[i,np.argmax(front@A([-.72,.08,1.]))]
                w=.53-i*.013
                art.lump('Bark','Shelf fungus',shelf,(w,.092,w*.84),'8f654b',random.Random(22+i),.19,7,.6,[(-1,.51),(.32,1),(1,.57)],True,.27)
        for i in range(2 if ix<7 else 1):
            x,y,z,r=column[int(len(column)*rand(.4,.8))]
            tip=[[x,y,z,r*.42]]
            a=rand(0,tau)
            for j in range(4):
                x+=cos(a)*1.1;z+=sin(a)*1.1
                if path_point(x,z):break
                tip.append([*at(x,z,r*.26*(1-j/4)-(.17 if j==3 else 0)),.34*r*(1-j/3.3)])
                a+=rand(-.8,.8)
            if len(tip)>=3:art.pipe('Buttress','Feeder',tesselate(tip,3),'4b3225',6)
        for k in range(3):
            idx=rng.randint(max(2,len(column)//3),len(column)-4)
            x,y,z,r=column[idx]
            if r>.29:
                art.lump('Moss','Crown moss',(x,y+r*.72,z),(r*.88,.23*r,r*.75),
                    pick(['536835','687041','637238']),rng,.08,6,.58,[(-1,.62),(.13,1),(1,.51)],True,.2)

def turf():
    # Build rims above the continuous soil plane. The dark middle sits below
    # every rim and follows the height of the scanned terrain at the toe.
    for ix,(x,z,a,b) in enumerate(((15,.55,3.7,2.56),(28.4,5.4,2.89,3.48),(34,-9.6,5.38,4.4),(22,-23,4.9,3.8),(10,-9,4.12,3.6),(16.4,8.52,3.43,2.35),(33.3,1.1,4.12,4.8),(9,5.3,3.44,2.48))):
        P=[at(x,z,.028)];F=[];C=[rgb('3b3028')]; n=24
        wet=[]
        for j in range(n):
            angle=tau*j/n
            r=.87+.137*cos(3*angle+ix)+.085*sin(7*angle-ix)
            wet.append(A([a*r*cos(angle),0.,b*r*sin(angle)]))
        for ring,(d,h,c) in enumerate(((.38,.038,'42362c'),(.54,.109,'594836'),(.7,.282,'787041'),(.88,.138,'5b5e36'),(1.11,-.122,'38331f'))):
            for j,w in enumerate(wet):
                u,v=w[0]*d,w[2]*d
                q=1+.64*sin(3*j+ix)+rand(-.17,.23)
                P.append(at(x+u,z+v,max(.026,h*q) if h>0 else h))
                C.append(rgb(c)*rand(.72,1.12))
                a1=1+ring*n+j;b1=1+ring*n+(j+1)%n
                if ring==0:F.append((0,b1,a1))
                else:quad(F,a1-n,b1-n,b1,a1)
        art.add('Moss','Rain hollow',P,F,C)
        if ix in (0,1,5,7):
            water=[at(x,z,.058)]
            for w in wet:
                u,v=w[0]*.39,w[2]*.39
                water.append(at(x+u,z+v,.059))
            art.add('Puddles','Seep',water,[(0,1+(i+1)%n,i+1) for i in range(n)],[rgb('475155')]+[rgb('585753')*rand(.55,1.2) for _ in wet])
        for i in range(8):
            w=pick(wet)*rand(.59,.9)
            local=at(x+w[0],z+w[2],.109)
            s=rand(.141,.527)
            art.lump('Shale','Hollow gravel',local,(s,s*rand(.47,.78),s*rand(.39,.91)),pick(['616364','554941','474743','625749']),rng,rand(.05,.4),5,.51,[(-1,.62),(.17,1),(1,.39)])

def rock_gardens():
    # A stone is embedded in the bank. Upturned faces retain moss, and its
    # lee holds the small chips, stems, leaf litter and exposed root ends.
    for x,z,s in [(13,-9,2.42),(15,-12,1.9),(16,-6,1.44),(17,-5,1.1),(12,4,1.17),(7,1,1.3),(25,9,1.11),(32,3,2.36),(33,-5,1.52),(34,-8,1.3),(39,-4,2.5),(40,-10,2.1),(28,-27,3.06),(35,-25,2.51),(41,-19,2.7),(12,9,1.07)]:
        for i in range(5):
            p=polar(rand(0,tau))*s*rand(.77,1.62) if i else np.zeros(3)
            u,v=x+p[0],z+p[2]
            if path_point(u,v):continue
            w=s*rand(.15,.43) if i else s
            h=w*rand(.49,.87)
            atp=at(u,v,h*.21)
            art.lump('Shale','Split wet slate',atp,(w,h,w*rand(.7,1.27)),pick(['706c64','545a57','696963','4a504e']),rng,rand(.04,.48),7 if i else 9,.48)
            if i>=2:continue
            for j in range(3):
                lobe=atp+polar(j*2.7)*w*rand(.15,.57)+UP*h*.84
                art.lump('Moss','Lichen pillow',lobe,(w*.41,h*.21,w*.42),
                    pick(['536235','798045','596938','66713d']),rng,.1,6,.42,[(-1,.69),(.2,1),(1,.56)],True)

def fern(x,z,r,dusky=False):
    base=at(x,z,-.038)
    crown=rand(0,tau)
    for k in range(5 if dusky else 7):
        a=crown+k*2.39+rand(-.18,.18)
        reach=r*rand(.63,1.15)
        extent=reach*(.52 if k==1 else 1)
        lift=r*rand(.71,1.07)*(1.23 if k==1 else .75)
        axis=polar(a);b=polar(a+pi/2)
        tint=rgb(pick(['45693e','69914c','517946','709147','849146']))*rand(.85,1.05)*(.73 if dusky else 1)
        def stalk(v):
            return base + b*(.112*reach*sin(v*4.3)) + axis*extent*v + UP*(lift*(1.9*v-1.42*v*v))
        P=[];C=[];F=[]
        # Separate leaflets widening from the rachis. The last pinna curls
        # back and the two halves have different normals and greens.
        for j in range(8):
            v=j/7;root=stalk(v)
            P.extend([root-b*reach*(.013-.011*v),root+b*reach*(.013-.011*v)])
            C.extend([tint*(.56+.61*v)]*2)
            if j:quad(F,2*j-2,2*j-1,2*j+1,2*j)
        for side in (-1,1):
            for j in range(5 if dusky else 7):
                t=.23+(j+.1*side)*(.131 if dusky else .096)
                n=len(P)
                start=stalk(t)
                flare=sin(t*pi)**.69
                blade=b*side*(.21*reach*flare)+axis*(.12*reach*rand(.72,1.2))+UP*(reach*.1*(1-t))
                fold=unit(np.cross(blade,UP))
                line=towards(stalk(t),stalk(min(1,t+.09)),.38)
                P.extend([start,line+.5*blade+fold*reach*.045,line+.51*blade+UP*.034*reach,
                          start+blade-UP*(.046*reach),line+.56*blade-fold*reach*.044])
                C.extend([tint*(.41+t*.31),tint*.76,tint*(.92+.19*t),tint*1.24,tint*.94])
                F.extend([(n,n+2,n+1),(n+1,n+2,n+3),(n,n+4,n+2),(n+2,n+4,n+3)])
        art.add('Fronds','Water fern',P,F,C)

def blades(x,z,r,dark=False):
    for k in range(9 if not dark else 5):
        d=rand(0,tau);front=polar(d);side=polar(d+pi/2)
        p=at(x,z,-.062)
        n=6 if not dark else 4
        reach=r*rand(.61,1.19);width=r*rand(.06,.17);lift=r*rand(.5,1.21)
        col=rgb(pick(['708344','829547','516635','614f31','5e7134']))*rand(.86,1.17)
        if dark:col*=.75
        P=[];C=[];F=[]
        for i in range(n):
            t=i/(n-1)
            ht=lift*(t+sin(pi*t)*.46)
            spine=p+front*reach*(.24*t+.8*t*t)+UP*ht+side*r*.076*sin(3*t)
            wh=width*(.125+.89*sin(t*pi)**.61)
            P.extend([spine-side*wh,spine+UP*(wh*.42),spine+side*wh*(.62 if i==n-2 else 1)])
            c=col*(.46+.63*t)
            C.extend([c*.75,c*1.22,c])
            idx=3*i
            if i:
                for j in range(2):quad(F,idx+j-3,idx+j-2,idx+j+1,idx+j)
        art.add('Fronds','Folded sedge',P,F,C)

def petals(x,z,n,s):
    for i in range(n):
        rad=s*sqrt(rng.random())
        u,v=(polar(rand(0,tau))*rad)[::2]+A([x,z])
        y,normal=ground.surface(u,v)
        if path_point(u,v): continue
        p=A((u,y+.028,v))
        length=rand(.113,.319)
        if i%7==0:length*=1.28
        axis=unit(np.cross(normal,polar(rand(0,tau))))*length
        side=np.cross(axis,normal)*.59
        tint=rgb(pick(['e899a7','eaacbc','c78579','fce5e9','c47776','dd8c94']))*rand(.72,1.22)
        pts=[p-axis*.42,p+side*.79,p+axis*.343+side*.92+UP*.027,
             p+axis*.54+UP*.043,p+axis*.48-side*.72,p-side*.86,p+axis*.08+UP*.018]
        art.add('Petals','Fallen cherry',pts,[(6,k,(k+1)%6) for k in range(6)],
                [tint*.52,tint*.88,tint*1.12,tint*1.23,tint,tint*.82,tint*.93])
    # Thin, broken branch heads half buried among the petals.
    p=at(x,z,.075); a=rand(0,tau); stations=[]
    for i in range(6):
        pt=p+polar(a)*i*.67
        stations.append([*at(pt[0],pt[2],.067+sin(.83*i)*.031),.103-i*.014])
        a+=rand(-.17,.17)
    art.pipe('Buttress','Dead twig',stations,'6a4830',5,.89)
    t=A(stations[3][:3])
    art.pipe('Buttress','Twig spur',[[*t,.056],[*(t+polar(a+.76)*.8+UP*.06),.033],[*(t+polar(a+.87)*1.13+UP*.17),.014]],'533929',4)

def vegetate():
    for x,z,r in [(11,-5.7,1.81),(14,-13.1,1.87),(17.8,-2.16,1.98),(8.56,-8.2,2.4),(28.54,2.36,2.03),(30.29,-4.72,2.18),(33,-1.7,2.64),(12,4.9,1.73),(32,-19,1.9),(23.16,-21,1.7)]:
        fern(x,z,r)
    for x,z,r in [(19,-6,1.57),(13,1.48,1.19),(17,4.5,1.1),(8,1,1.51),(16,-11,2.05),(11,-9,1.86),(26,7,1.56),(32,-6,2.31),(38,0,1.24),(32,5,1.78),(19,-24,2.24),(34,-17,2.12),(31,-9,1.95),(12,7,1.15),(16,10,.88),(7,6,1.32)]:
        blades(x,z,r)
    for x,z,n,s in [(19.1,-3,19,2.6),(10,1,28,2.63),(11,6.18,30,3.54),(16,4.74,36,3.8),(15,10.5,22,3.2),(24,8,21,3.15),(27.5,4.24,29,3.2),(29.62,-2,31,2.61),(31.01,1.53,30,2.63),(22,-15,14,2.55),(8,-5.92,30,3.82),(6.44,11.3,29,4.9)]:
        petals(x,z,n,s)

def fir(x,z,h,far):
    p=at(x,z,-.49)
    tilt=polar(rand(0,tau))*h*.038
    tree=[[*p,h*.047],[*(p+UP*h*.28+tilt*.3),h*.026],[*(p+UP*h*.63+tilt*.78),h*.017],[*(p+UP*h+tilt),h*.004]]
    wood='49443d' if far else '4e4033'
    type='Evergreens' if far else 'Cedars'
    art.pipe(type,'Cedar stem',tree,wood,5)
    phase=rand(0,tau)
    base=rgb(pick(['294d3f','324b39','354635','31463a','31423a']))
    if far:base=base*.63+rgb('485164')*.45
    for i in range(5 if far else 7):
        t=i/float(5 if far else 7)
        y=.25+t*.63
        center=p+UP*h*y+tilt*y
        radius=h*(.234-.162*t)*rand(.91,1.08)
        P=[center+UP*h*.21];F=[];C=[base*(1.16+.2*t)]
        branch=9 if far else 13
        for j in range(branch):
            a=phase+tau*j/branch
            outward=polar(a)
            length=radius*rand(.66,1.15)
            k=1+2*j; b=1+2*((j+1)%branch)
            P.extend([center+outward*length*.57+UP*h*rand(.033,.092),
                      center+outward*length+UP*h*rand(-.113,.036)])
            C.extend([base*(.87+.28*t)*rand(.76,1.23),base*(.71+.42*t)*rand(.72,1.03)])
            F.extend([(0,b,k),(k,b,k+1),(b,b+1,k+1)])
        art.add(type,'Cedar fan',P,F,C,False)
        phase+=.48

def underwood():
    for x,z,h in [(40,-41,18),(48,-35,31),(53,-29,24),(41,-53,28),(24,-53,23),(26,-69,25),(64,-28,18),(56,-46,24),(49,-52,33),(15,-61,27),(2,-83,23)]:
        fir(x,z,h,False)
    for i in range(25):
        x=rand(-6,88) if i<18 else rand(66,93)
        z=rand(-125,-82) if i<18 else rand(-53,2)
        fir(x,z,rand(18,54),True)
    # A broken, low second line of scrub, leaving the gate lanterns clear.
    for i in range(37):
        x=rand(21,62);z=rand(-60,-32)
        h=rand(1.63,6.6)
        center=at(x,z,h*.32)
        art.lump('Scrub','Fern bank',center,(h*1.35,h,h),pick(['394833','41532d','364732','4a5231']),rng,.26,7,.54,[(-1,.52),(.18,1),(1,.57)],True,.33)
        if i%4==0:blades(x-1,z+2,rand(2,4.7),True)
    for i in range(10):
        x=rand(40,56);z=rand(-22,0)
        h=rand(1.84,5.17)
        art.lump('Scrub','Near thicket',at(x,z,h*.6),(h,h,h*1.43),pick(['394833','41532d','364732','4a5231']),rng,.21,8,.35,smooth=True,strata=.27)

def crags():
    # Up-river, the east bank folds into a diagonal shelf. Erosion cuts
    # staggered, smaller slabs out of the lip, and gravity fills the toe.
    for ix,(x,z,height,radius) in enumerate([(-9,-113,8,7.63),(-17,-125,14,9.3),(-7,-138,15,12),(-18,-144,19.5,9),(-30,-151,15,11),(-26,-137,10,7),(-35,-146,11,8),(-34,-159,15.7,7.2),(-2,-155,22.4,11.8)]):
        p=at(x,z)
        forward=unit(A([-.71,0,.92]))
        t=0
        for j in range(4):
            h=(.38,.29,.27,.15)[j]*height
            core=p+UP*(t+h*.38)-forward*radius*t/height*.17
            r=radius*(1-.058*j)
            art.lump('Headwall','Fault bed',core,(r,h*.87,r*1.13),pick(['515458','636467','514f4f','44454a','41464e']),rng,(-.63+.27*((ix*3)%5)),9,.52,[(-1,.79),(-.19,.97),(.47,1),(1,.57)],False,.49,axis=ix*.73)
            if j<3:
                for k in range(3):
                    a=2.74-.53*k
                    atp=core+polar(a)*r*.83
                    art.lump('Headwall','Broken ledge',atp,(r*rand(.38,.57),h*.82,r*.36),pick(['54534f','535556','4b4746','595954']),rng,.46,7,.63,[(-1,.82),(.16,1),(.98,.7)],False,.41,axis=.43+j*.55)
                    if k==1 or (j+k+ix)%3==0:
                        art.lump('Scrub','Overhang moss',atp+UP*h*.7,(r*.52,h*.23,r*.47),'51583c',rng,.21,6,.47,[(-1,.5),(.1,1),(1,.44)],True)
            t+=h*.86
        # Exposed ribs crossing two or three lines of bedding.
        for k in range(3):
            off=polar(2.94-.7*k)
            a=p+off*radius*.94+UP*height*.25
            art.lump('Headwall','Fault rib',a,(radius*rand(.29,.54),height*rand(.47,.67),radius*.44),
                     pick(['595c64','4a514f','636264','56585a']),rng,.26,6,.47,
                     [(-1,.62),(-.22,1),(.4,.91),(.81,.8),(1,.55)],False,.26,axis=ix*.83)
        for k in range(13):
            point=p+polar(rand(1.15,3.54))*rand(.74,1.4)*radius
            u,v=point[0],point[2]
            if ground.surface(u,v)[0]<-11.4:continue
            s=rand(.55,2.4)
            art.lump('Scree','Talus block',at(u,v,s*.37),(s,s*rand(.54,1.19),s*.87),
                     pick(['575756','74706a','676456','514f48']),rng,.43,6,.47,[(-1,.64),(.17,1),(1,.55)],False,.28)
    for x,z,h in [(-8,-105,10),(-13,-112,17),(-15,-102,11.6),(-25,-145,27),(-33,-161,22),(-19,-121,17),(-37,-142,14)]:
        t=ground.surface(x,z)[0]
        if t>-11: fir(x,z,h,True)

def east_slope():
    # The camera travels past the shrine on the east approach. Long shadows
    # here slope towards the water; no boulders or trees in the walkable notch.
    for j in range(13):
        x=rand(78,98)
        z=-54+j*7.9
        high=rand(10.3,25.9)
        for k in range(3):
            r=rand(5.5,13.8)
            p=at(x-k*6.38,z+rand(-4.6,4.71),high*(.21-.11*k))
            art.lump('Headwall','Reverse ridge',p,(r*1.1,high*(1-k*.19),r*1.24),
                     pick(['3f464e','4a504e','4f514a','484648']),rng,.4,8,.47,
                     [(-1,.8),(-.17,1),(.48,.91),(.86,.64),(1,.42)],False,.3,axis=-.48)
    first=len(art.objects)
    for x,z,h in [(69,21,21),(62,3,18),(73,13,27),(67,32,28),(58,17,13),(72,-14,22),(61,-8,24),(75,6,31),(49,13,13.8),(54,5,21.5),(63,26,22.7)]:
        fir(x,z,h,True)
    # Fallen alder across a seam, with a snapped fork and shelf fungi.
    for ix,(x,z,a,length,r) in enumerate([(39.2,1.3,1.23,9.4,.51),(31.6,7.13,-.42,5.4,.29),(23.1,15,.44,5.77,.27)]):
        stations=[];ends=[]
        for j in range(8):
            u=j/7
            p=A([x,0,z])+polar(a)*length*u+polar(a+pi/2)*r*sin(u*7)
            w=r*(1-u*.61)
            root=at(p[0],p[2],w*.42+r*(.29+sin(u*8)*.21))
            stations.append([*root,w])
            ends.append(root)
        art.pipe('ShaleWood','Wet alder',stations,'493427',8,1,.05,.03)
        for k in range(4):
            path=[]
            for j in range(1,7):
                t=ends[j]+(UP*cos(k*.56)+polar(a+pi/2)*sin(k*.56))*stations[j][3]*.96
                path.append([*t,r*.12])
            art.pipe('ShaleWood','Alder bark tongue',path,pick(['383326','69503b','544439','65533e']),4,.83)
        for n in (1,4,6):
            axis=polar(a+pick([-1.0,1.3]))
            line=ends[n]+axis*r*2.7+UP*r*.92
            art.pipe('ShaleWood','Snapped fork',[[*ends[n],r*.49],[*line,r*.34],[*(line+r*axis*1.47+UP*r*1.31),r*.23]],'574634',6)
        for j in range(11):
            a1=pick(ends[1:6])+UP*rand(.26,.64)*r+polar(a+pi/2)*r*rand(.47,.89)
            size=r*rand(.135,.57)
            art.lump('Moss','Alder fungus',a1,(size,size*.26,size*.85),pick(['91674a','987852','9e764e','775140']),
                     rng,.22,6,.47,[(-1,.66),(.5,1),(1,.66)],True,.12)
    # Overlapping plateaus of different lengths meet a bank of sedge. The
    # ground height under every root is sampled in the source surface.
    for x,z,w in [(48,-4,4.6),(57,-9,4.35),(55,4,5.8),(46,8,4.15),(56,15,4.8),(64,22,6.12),(44,12,2.61),
                  (39,6,2.73),(30,14,2.2),(27,11,1.41),(33,9.1,1.42),(25,16.3,1.84),(49,18,3.98),(40,23,3.22)]:
        for i in range(6):
            r=w*(1 if i==0 else rand(.32,.68))
            q=polar(rand(0,tau))*w*(0 if i==0 else rand(.74,1.32))
            u,v=x+q[0],z+q[2]
            if path_point(u,v):continue
            h=r*rand(.48,1.14)
            whole=at(u,v,h*.26)
            art.lump('Shale','East outcrop',whole,(r*1.33,h,r*.91),pick(['44444a','4f5055','595950','63605b','51483e']),
                rng,.27,7,.54,[(-1,.6),(.07,1),(.68,.87),(1,.56)],False,.34,axis=.52)
            if i>=3:continue
            art.lump('Scrub','Friable duff',whole+UP*.88*h,(r*.86,h*.31,r*.65),pick(['414e2e','4c5937','586033','5f6031']),
                rng,.23,7,.57,[(-1,.69),(.2,1),(1,.43)],True,.18,axis=.5)
        for j in range(4):
            q=polar(rand(1.37,3.74))*w*rand(1.25,1.97)
            u,v=x+q[0],z+q[2]
            if path_point(u,v):continue
            r=w*rand(.17,.58)
            art.lump('Scrub','Honeysuckle',at(u,v,r*.53),(r*1.42,r,r),pick(['3d4829','3c5028','2c452a','525a2f']),
                rng,.31,6,.49,[(-1,.63),(.15,1),(1,.53)],True,.29)
    for j,(x,z,r) in enumerate([(28,10,2.51),(35,2.6,2.12),(31,12,1.53),(37,6,2.41),(28,5,1.63),(29,10.6,1.74),(44,-2,3.94),(41,10,2.4),
                        (23,12,2.8),(18,15,1.9),(32,5,1.72),(28,17,1.77),(38,13,2.68),(38,-3,1.92),(32,14,2.6),(47,7,3.93)]):
        if j%3==0:fern(x,z,r,True)
        for _ in range(3):
            q=polar(rand(0,tau))*rand(.5,1.41)*r
            if not path_point(x+q[0],z+q[2]):blades(x+q[0],z+q[2],r*rand(.36,1.02),True)
        if j%2==0:petals(x,z,rng.randint(13,27),r*1.34)
    for obj in art.objects[first:]:
        if obj['layer']=='Fronds':obj['layer']='Brake'

def main():
    buttresses()
    turf()
    rock_gardens()
    vegetate()
    crags()
    underwood()
    east_slope()
    art.export({
        'Buttress':('Wood',True,0,0),'Bark':('Wood',False,0,0),'Moss':('Grass',False,0,0),'Shale':('Slate',True,.043,0),
        'Fronds':('SmoothPlastic',False,0,0),'Petals':('Fabric',False,0,0),
        'Puddles':('SmoothPlastic',False,.18,.21),'Evergreens':('Grass',False,0,0),
        'Cedars':('Grass',True,0,0),'Headwall':('Rock',True,0,0),'Scrub':('Ground',True,0,0),
        'Scree':('Slate',True,0,0),'Brake':('SmoothPlastic',False,0,0),'ShaleWood':('Wood',True,.019,0)
    },[('Grove',(6,6,16),(21,-2,-11),51),('Bank',(-34,4,-72),(-22,2,-140),49),('Mantle',(16,13,10),(28,-1,-17),50)],
      [((9,3,-4),(148,185,220),1.58,31),((29,0,-12),(244,165,87),1.23,17),((31,3,-41),(142,163,208),1.66,30)])
if __name__=='__main__':main()
