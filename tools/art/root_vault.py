"""Heartwood passage. Units match the client. A six-fold bud, wet root
gallery and the stellar cambium in the ascent. Each twig stays addressable.
The pivots used for opening the bud are exported with the rig below.
"""
from atmosphere_kit import *
R=random.Random(13784)
uniform=R.uniform
choice=R.choice
art=Atelier('RootVault')
Z=A([0,0,1.])
debris=[(-1,.35),(-.21,1),(.89,.46),(1,.19)]
def ring(a):
    return A([cos(a),sin(a),0])
def tube(mat,name,points,col,n=7,steps=1,rough=.10,flatten=1):
    return art.pipe(mat,name,tesselate(points,steps) if steps>1 else points,col,n,flatten,4,rough,.16)
def chain(p,w,tip,stress=0):
    return [(*a, w+(tip-w)*i/(len(p)-1)+stress*sin(i*pi/(len(p)-1))) for i,a in enumerate(p)]

def petal(layer,name,base,ray,normal,bend,length,width,col,light='cfe2b7'):
    """Wavy margins, a keeled midrib and cleft tip."""
    P=[];C=[];F=[]
    ray=unit(ray)
    side=unit(np.cross(unit(normal),ray))
    normal=unit(np.cross(ray,side))
    for j,w in enumerate((.05,.64,1,.76,.14)):
        u=j/4
        c=base+ray*(u*length)+normal*(length*bend*(sin(pi*u)-.37*u*u))
        pigment=towards(rgb(col)*.57,rgb(light),u*.85)
        for k in (-1,0,1):
            P.append(c+side*(w*k*width)+normal*((1-abs(k))*.28*w*width+.07*k*width*sin(j*2.7)))
            C.append(pigment*(.75+.35*(k==0)))
            if k>-1 and j>0:
                a=len(P)-5
                quad(F,a,a+3,a+4,a+1)
    art.add(layer,name,P,F,C)
def shell():
    # A continuous inner surface removes skylight between the buttresses.
    P=[];C=[];F=[]
    for j in range(25):
        z=10-j*20/24
        for k in range(42):
            a=k*tau/42
            flared=abs(z/10)**3
            r=3.63+.18*sin(6*a-z*.35)+.14*sin(z*.47+11*a)+.84*flared
            P.append(ring(a)*r+Z*(z+.54*sin(3*a)*flared))
            C.append(rgb('31252a')*(1+uniform(-.27,.14)))
            if j:
                i=(j-1)*42+k;l=(j-1)*42+(k+1)%42
                quad(F,i,l,l+42,i+42)
    art.add('Earth','Recessed heartwood',P,F,C)
    for k in range(19):
        az=k*tau/19
        t=uniform(0,tau)
        amp=uniform(.84,1.12)
        path=[];high=[];side=[];veins=[]
        bark=choice(['906552','644651','694338','765042','73473a','98755a','a08065'])
        for j in range(31):
            u=j/30;z=10-20*u
            a=az+.44*sin(3.2*u-.53)+.14*sin(9*u+t)+.073*sin(15*u+t*.66)
            flare=abs(2*u-1)**5
            width=amp*(.605+.081*cos(9*u+t)+.204*flare+.054*cos(21*u+az))
            r=3.37+.20*sin(10*u+t)+.15*sin(16*u-t)+.78*flare
            axis=ring(a)
            center=axis*r+Z*(z+flare*(.41*sin(k)+.4*cos(k*4)+.74*cos(4*az)))
            path.append((*center,width))
            ridge=center-axis*(width*.94)+ring(a+pi/2)*width*.21*sin(12*u-t)
            high.append((*ridge,width*(.107+.065*cos(8*u+t))))
            side.append((*(center-ring(a+.094)*width*.74-ring(a+pi/2)*width*.55),width*(.16+.1*sin(17*u-t))))
            if .055 < u < .954:
                veins.append(ridge-axis*width*.10)
        tube('Grain','Fluted root',path,bark,10,1,.132)
        tube('Relief','Growth scar',high[2::2],rgb(bark)*1.24,5)
        tube('Relief','Split bark',side[::2],rgb(bark)*.65,5)
        for _ in range(2 if k%3 else 3):
            start=R.randint(0,len(veins)-8)
            small=veins[start:start+R.randint(4,9)]
            tube('Sap','Exposed sapwood',chain(small,.011,.008,uniform(.005,.017)),
                 choice(['ebf4ff','afc5db','918c7a','a49274']),4,2,.024)
        for _ in range(2):
            start=R.randrange(1,len(path)-7)
            seg=[]
            for i in range(6):
                u=i/5
                c=A(path[start+i][:3])
                ang=math.atan2(c[1],c[0])+.14*sin(u*3.35)+.16*u
                pt=ring(ang)*(np.linalg.norm(c[:2])-.27-.72*sin(u*pi))+Z*c[2]
                seg.append((*pt,.189-.149*u))
            tube('Grain','Looped daughter root',seg,rgb(bark)*.89,6,2)
    # Secondary lashes cross in the foreground and attach to separate ribs.
    for j in range(19):
        a=uniform(0,tau)
        z=choice([8,-8,4.7,-5.7])+uniform(-.83,.81)
        curve=[]
        for i in range(14):
            u=i/13
            p=ring(a+(u-.5)*1.65)*(3.58-1.21*sin(pi*u)+.106*sin(8*u+j))+Z*(z+2.7*(u-.5)+.28*sin(7*u))
            curve.append((*p,.08+.14*abs(2*u-1)**2+.03*sin(j+9*u)))
        tube('Relief','Coiling graft',curve,choice(['875846','b18669','51372e']),7)
        for idx in (4,8):
            c=A(curve[idx][:3]);delta=ring(a+idx*.15)
            for s in (-1,1):
                petal('Leaf','Lanceolate leaf',c,s*Z-delta*.28,-ring(a),.28,uniform(.43,.88),.17,'466f56','bfc898')
            art.lump('Sap','Clinging bead',c-ring(a)*.12,(.054,.102,.049),'dedbb3',R,n=5,bands=debris,smooth=True)
    for j in range(94):
        a=uniform(0,tau)
        vert=uniform(-9.45,9.45)
        c=ring(a)*uniform(2.48,2.95)+Z*vert
        size=uniform(.03,.095)
        art.lump('Sap','Pollen capsule',c,(size,size*uniform(.7,1.74),size*.86),choice(['c2c8e7','8b7d72','fcc8af']),R,n=5,bands=debris,smooth=True)
        if j%3==0:
            tube('Relief','Peduncle',chain([c+ring(a)*1.14,c+ring(a+.21)*.45-Z*.28,c],.067,.021),'79705e',5,2)

def chrysalis():
    # The seams overlap in azimuth. Each woody sepal swings around its
    # buried outside heel. The seed pod opens before the eye crosses it.
    for i in range(6):
        a=tau*i/6
        blade='Bud'+str(i+1)
        vein='Pith'+str(i+1)
        tint=rgb(choice(['735444','8b6656','715347','754d42','655148','82594c']))
        def uv(u,v,d=0):
            r=4.37*u-.11
            angle=a+1.37*(1-u)**1.62+v*(.686+.04*sin(pi*u))
            arch=.28*sin(pi*u)**2
            # One high lip and one submerged lip at every overlap.
            z=.38*(1-u)+arch-.201*v+.041*sin(u*8+v*6+i)+.022*cos(v*17-u*12)+.037*sin(u*7+i)
            return ring(angle)*r+Z*(z+d)
        start=len(art.objects)
        P=[];C=[];F=[]
        ns,rs=22,18
        for j in range(ns+1):
            u=.031+.969*j/ns
            for k in range(rs+1):
                v=2*k/rs-1
                P.append(uv(u,v))
                C.append(tint*(.70+.14*cos(v*17-u*12)-.218*v+.15*sin(v*4+u*5)+.39*math.exp(-u*6)))
                if k and j:
                    p=len(P)-rs-3
                    quad(F,p,p+rs+1,p+rs+2,p+1)
        art.add(blade,'Sepal mantle',P,F,C)
        main=[uv(t,-.69,.048) for t in np.linspace(.035,.928,22)]
        tube(blade,'Locking root',chain(main,.038,.139,.047),tint*1.35,8,2,.078)
        for k,sp in enumerate((-.96,-.41,.03,.45,.86)):
            shape=[];light=[]
            for j in range(20):
                u=.045+.91*j/19
                v=sp+sin(11*u+sp*2+i)*.052
                center=uv(u,v,.014)
                rad=(.011+u*.077+.015*sin(pi*u)**2)*(.61 if k==1 else 1)
                shape.append((*center,rad))
                light.append(center+Z*rad*.98)
            tube(blade,'Bark flute',shape,tint*(.66 if k%2 else 1.26),6)
            if k in (0,1,3):
                line=light[1:(18 if k==1 else 12)]
                tube(vein,'Glowing stitch',chain(line,.012,.007,.012 if k==1 else .005),'ebf3f9' if k==1 else '988d84',5,1,.021)
        for j in range(5):
            u=.13+.115*j
            line=[uv(u+t*.21,.48-t*.8,.041) for t in np.linspace(0,1,9)]
            tube(blade,'Side vein',chain(line,.013,.036,.023),tint*1.23,5)
            if j%2==0:
                tube(vein,'Forked thread',chain([p+Z*.046 for p in line[2:]],.006,.013,.006),'d5b59f',4)
        for j in range(8):
            u=uniform(.17,.61)
            v=uniform(-.65,.43)
            center=uv(u,v,.079)
            r=uniform(.019,.056)
            art.lump(vein,'Condensation',center,(r,r,r*.79),'d8cbac',R,n=5,bands=debris,smooth=True)
        for j in range(3):
            c=uv(.124+j*.051,.182,.123)
            out=ring(a+1.32)
            petal(blade,'Peeling cambium',c,out,Z,.17,.247+j*.05,.068,'9b6962','efc49a')
        # A broken, deeply ridged star in the negative space.
        p=uv(.054,-.29,.237)
        petal(vein,'Stigma',p,ring(a+.884),Z,.28,.435,.081,'ffffe0','ddc8a9')
        art.lump(vein,'Seed',p,(.137,.142,.144),'fffdf9',R,n=7,smooth=True)
        # Seal up to the exact centre without a fan of zero-area faces.
        tip=A([0,0,.316])
        arc=[tip]+[uv(.056,v,-.093) for v in np.linspace(-1,1,17)]
        art.add(blade,'Locule',arc,[(0,k,k+1) for k in range(1,len(arc)-1)],tint)
        assert len(art.objects)>start+20

def outskirts():
    # Crooked octahedra anchored in the clefts. Only present in the descent.
    for j in range(48):
        a=uniform(0,tau)
        z=uniform(-9.3,9.3)
        base=ring(a)*3.25+Z*z
        tip=base-ring(a)*uniform(.66,1.43)+Z*uniform(-.89,.38)
        side=ring(a+pi/2)
        r=uniform(.092,.315)
        P=[];C=[];F=[]
        for k in range(3):
            m=(1,.72,.44)[k]*r
            for s in range(5):
                t=tau*s/5+.13*k
                P.append(towards(base,tip,(0,.56,.81)[k])+(side*cos(t)+Z*sin(t))*m)
                C.append(rgb(['2b304b','242e5e','4496bb'][k])*uniform(.66,1.23))
                if not k:continue
                q=5*(k-1)+s;l=5*(k-1)+(s+1)%5
                quad(F,q,q+5,l+5,l)
        P.append(tip); C.append(rgb('a5dcff'))
        for s in range(5):F.append((10+s,15,10+(s+1)%5))
        art.add('Flint','Ice growing in a crack',P,F,C,False)
        tube('Frozen','Refracted edge',chain([P[1],P[6],P[11],P[15]],.009,.013),'85dcff',4)
    for j in range(3):
        z=[-6.57,-1.7,6.32][j]
        for k in range(16):
            path=[]
            for i in range(6):
                a=tau*(k+i*.188)/16+j*.07
                path.append((*(ring(a)*(2.534+.11*sin(4*a))+Z*z),.257))
            tube('Forge','Blackened arch stone',path,choice(['756862','3e3940','534842','6d5f56']),6,1,.053,.89)
            if k%2==0:
                at=A(path[2][:3])
                art.lump('Forge','Keyed rosette',at+Z*.28,(.13,.14,.12),'ce9654',R,.075,n=6)
        for c in (-1,1):
            path=[(*(ring(a)*(2.48+.11*sin(4*a))+Z*(z+c*.24)),.062) for a in np.linspace(0,tau,52)]
            tube('Bronze','Bronze voussoir band',path,'cf984e',6,1,.025)
    for j in range(51):
        at=ring(uniform(0,tau))*uniform(.92,2.38)+Z*uniform(-9.8,9.25)
        s=uniform(.024,.068)
        petal('Seeds','Winged ember',at,unit(UP+Z*.41+ring(j*7.37)),Z,.139,s*2.7,s*.91,'ffe1b3','ffffff')

def ascent():
    # Coordinates are local to the plinths. The same knots author the
    # camera in HeartwoodData. Transport the side axes up the curved stem.
    knots=[(2.95,9.12,-2.5),(.87,10,-10),(-.6,12,-16),(-1,22,-22),(0,32,-28),(.6,40,-35),(0,45,-43),(.1,46,-55)]
    path=tesselate(knots,5)
    def frame(j):
        c=path[j]
        vz=unit(path[min(len(path)-1,j+1)]-path[max(0,j-1)])
        vx=unit(np.cross(vz,UP))
        vy=unit(np.cross(vx,vz))
        return c,vx,vy,vz
    for j in range(13):
        a=tau*j/13
        phase=uniform(0,tau)
        points=[];filament=[];scar=[]
        for i in range(len(path)):
            p,x,y,z=frame(i)
            u=i/(len(path)-1)
            h=a+1.27*u+.33*sin(8*u+phase)+.085*sin(17*u+phase)
            fan=abs(2*u-1)**2
            r=5.1+4*fan+1.18*cos(u*12+a)+.21*cos(18*u+phase)+max(0,u-.84)*36
            n=x*cos(h)+y*sin(h)
            w=uniform(.94,1.04)*(.74+.29*sin(u*13+phase)+.12*sin(30*u+phase))
            c=p+n*r
            if u<.25:
                c[1]+=2.84*(1-u*4)**1.35
                if i<4 and abs(c[0])<5 and c[1]<9:c[2]-=5.9
            points.append((*c,w))
            d=c-n*(w*.97)+(-x*sin(h)+y*cos(h))*.15*cos(u*13+phase)
            filament.append((*d,w*.115))
            scar.append((*(d-n*.093),.026+.014*sin(u*8+phase)))
        bark=choice(['473240','52415f','322830','493c46','423448','684849'])
        tube('Arbor','Astral cambium',points,bark,9)
        tube('Arbor','Tendon',filament,rgb(bark)*1.58,5)
        for start,end in ((4,13),(15,26),(28,34)):
            tube('Firefly','Filament of the crown',scar[start:end],choice(['607caa','94b9d1','84afd3']),4,2,.017)
        for initial in (R.randrange(6,13),R.randrange(17,26)):
            twig=[]
            for i in range(9):
                k=initial+i
                p,x,y,z=frame(k)
                c=A(points[k][:3]);side=unit(np.cross(c-p,z))
                u=i/8
                tip=c+(unit(p-c)*1.53+side*2.15)*sin(u*pi)+side*u*.52
                twig.append((*tip,.285-.15*u))
                if i in (3,4,5,6):
                    for s in (-1,1):
                        ray=side*s-.392*z+unit(p-c)*.3
                        petal('CanopyPetal','Budding leaf',tip,ray,unit(p-c),.215,uniform(.45,1.07),uniform(.105,.219),
                            choice(['476c6f','50629c','8660a0']),choice(['a6bec5','b7c8f7','c3a9d8']))
                        rad=uniform(.034,.118)
                        art.lump('Firefly','Flower stamen',tip+unit(p-c)*.17+s*side*.19,
                            (rad,rad*1.6,rad),'bed3f5',R,n=5,bands=debris,smooth=True)
            tube('Arbor','Forked bough',twig,rgb(bark)*1.27,6,2)
    for k in range(124):
        p,x,y,z=frame(R.randrange(5,len(path)-2))
        a=uniform(0,tau)
        loc=p+(x*cos(a)+y*sin(a))*uniform(1.9,5.1)+uniform(-.89,.89)*z
        s=uniform(.018,.056)
        petal('Firefly','Star carrier',loc,z,unit(p-loc),.33,s*2.28,s,choice(['fef4ef','b9d7fa']),'6aa8db')

def garden():
    """The first nine stone steps are fixed. Their tops are the datum for
    the foot of the arch, with a second skin tying the portal into the tree."""
    # Lower jambs sit below the soil and spring apart toward the steps.
    for sign in (-1,1):
        for j in range(6):
            w=1.28-j*.097
            arch=[
                (sign*uniform(.02,1.5),12-j*.73,-5+j*.7,.19),
                (sign*(1.9+j*.17),7.42-j*.45,-3+j*1.65,w*.79),
                (sign*(2.33+j*.14),4.99-j*.23,2.77+j*1.49,w*.97),
                (sign*(4.25+.46*sin(j)),2.67-j*.26,5.7+j*.99,w*1.26),
                (sign*(4.73+1.32*sin(j)),.36-j*.37,7.5+j*.74,w*1.23),
                (sign*(5.1+j*.31),-3.1,8.48+j*.99,w*1.05),
                (sign*(5.86+j*.54),-4.9,10+j*.91,w*.72),
                (sign*uniform(3.9,8.1),-5.19,15+j*.63,.132)]
            tone=choice(['765344','5c4235','7b5341','5c3732','654041'])
            branch=tube('Portico','Jamb buttress',arch,tone,11,4,.219,.922)
            section=branch['p'].reshape(-1,11,3)
            for k in (0,1,3):
                face=section[:,:,2].mean(0).argmax()
                ridge=section[:,(face+k)%11,:]
                tube('Portico','Scar of an old root',chain(ridge,.016,.03,.067),rgb(tone)*(.84+k*.14),5)
        for j in range(4):
            q=sign*(j+1)
            pts=[
                (q*.15,8.2-j*.76,.5+j*1.3,.51),
                (q*.7,6.42-j*.29,5.4+j*.81,.82),
                (q*1.07,4.78-j*.31,8.92+j*.48,.74),
                (q*1.28,3.98-j*.35,9.81+j*.59,.54),
                (q*1.42+sign*2,2.84-j*.42,9.42+j*.58,.141)]
            tube('Portico','Tangled lintel',pts,choice(['71513f','78523d','593934','62463b']),9,4,.219)
        for k in range(12):
            r=uniform(.31,1.27)
            x=sign*uniform(2.26,5.65)
            m=A([x,uniform(-4.69,-3.6),uniform(10.43,14.95)])
            art.lump('Footing','Displaced stone',m,(r*1.4,r*1.36,r*1.7),choice(['625b4b','484748','514541']),R,.41,7,.54)
            art.lump('Hepatica','Velvet moss',m+UP*1.09*r,(r*1.16,r*.47,r*1.42),choice(['54623b','3f5233','4b6038']),R,.285,7,.33,smooth=True)
        for j in range(30):
            a=uniform(-.75,1.57)
            r=uniform(3.61,4.44)
            center=A([sign*r*cos(a),r*sin(a),uniform(10.04,11.31)])
            side=A([sign*cos(a),sin(a),0])
            art.lump('Hepatica','Lichen trim',center,(.38,.26,.38),choice(['4b542c','476041','505e39']),R,.1,n=6,smooth=True)
            for k in (-1,0,1):
                ray=ring(a+2.01+k*.74)*A([sign,1,1])+Z*.47-UP*.86
                petal('Hepatica','Hanging laurel',center,ray,Z,.146,uniform(.286,.786),uniform(.117,.194),'333f29',choice(['a5bb5c','a6c381','83ad74']))
            if j%4:continue
            w=uniform(.95,1.73)
            pos=[center+Z*.24-UP*t*w+ring(t*3)*.17 for t in np.linspace(0,1,9)]
            tube('Portico','Draping stem',chain(pos,.039,.013),'504734',4)
            for i in range(1,len(pos),2):
                vec=A([.74 if i%4==1 else -.74,-.62,.36])
                petal('Hepatica','Lunate leaf',pos[i],vec,Z,.191,.484,.154,'405234','73934f')
                q=pos[i]+Z*.037
                for a in range(5):
                    petal('Hepatica','Cherry spray',q,ring(tau*a/5)+Z*.47,Z,-.17,.142,.065,'aa616c','d8a4ab')
    art.lump('Footing','Founding boulder',(0,-5.24,9.4),(5.5,2.56,4.06),'625b57',R,.01,11,.74,smooth=True)
    for i in range(4):
        art.lump('Footing','Worn approach slab',(.14*sin(i),-2.95-.282*i,9.63+i*1.33),
            (3.022-.09*i,.376,1.62),choice(['7c7163','867967','695e53']),R,.13,9,.72,axis=.21)
    # A thin raised lip makes the room read as a hollow in the live trunk.
    rim=[]
    for i in range(26):
        a=-.679+(i/25)*(pi+1.36)
        rim.append((*(ring(a)*(3.22+.13*sin(8*a))+Z*(10.61-.28*sin(5*a))),.19+.078*sin(3*a)))
    tube('Portico','Inrolled edge',rim,'71402f',9,2,.19)
    for j in range(18):
        x=uniform(-2.87,2.87)
        at=A([x,3.66-.18*x*x,10.36])
        if j%3==0:
            s=uniform(.125,.295)
            art.lump('Portico','Shelf fungus',at+Z*.98,(s,s*.45,s*1.62),'b67450',R,n=8)
        ang=math.atan2(at[1],x)
        cur=[at+ring(ang)*1.3-Z*2,at+Z*.34,at-UP*uniform(.2,.48)+Z*.79,at+ring(ang+.24)*.246+Z*1.91]
        tube('Portico','Bramble',chain(cur,.176,.025),'533731',6,3)

def prism(layer,name,jagged,depth,tint,z=.0,bias=0):
    """Thickness, small chamfer along the front edge and catching light."""
    cen=np.mean(jagged,axis=0)
    P=[];C=[];F=[]
    n=len(jagged)
    for k,(w,h,light) in enumerate(((1,-depth,.38),(1,0,.92),(.96,.025,1.31))):
        for i,xy in enumerate(jagged):
            x,y=towards(cen,A(xy),w)
            P.append((x,y,z+h+bias*x))
            C.append(rgb(tint)*(light+.12*cos(3*y)+.037*cos(x*14)))
            if k:
                a=(k-1)*n+i;b=(k-1)*n+(i+1)%n
                quad(F,a,b,b+n,a+n)
    middle=len(P)
    P.append((*cen,z+.036+bias*cen[0]))
    C.append(rgb(tint))
    for j in range(n):F.append((2*n+j,2*n+(j+1)%n,middle))
    return art.add(layer,name,P,F,C,False)
def foundry():
    # Two hinged furnace doors with a split anti-spark shield, tin seams,
    # hot rivets and a raised central anvil device.
    for sign,side in [(-1,'Left'),(1,'Right')]:
        layer='Iron'+side
        seams='Fire'+side
        def slab(name,x,y,w,h,tint,front=.27,d=.12):
            x*=sign
            a=min(.112,w*.28,h*.28)
            pts=[(x-w+a,y-h),(x+w-a,y-h),(x+w,y-h+a),(x+w,y+h-a),(x+w-a,y+h),(x-w+a,y+h),(x-w,y+h-a),(x-w,y-h+a)]
            return prism(layer,name,pts,d,tint,front)
        slab('Smoke seal',2,0,2.056,4.01,'28232a',-.06 if sign<0 else -.10,.26)
        for j in range(6):
            x=.315+j*.635
            slab('Oxidised stave',x,0,.308,3.89,choice(['56463b','443c3a','4d4743','554944']),.043,.18)
            for i in range(5):
                m=[(sign*(x+uniform(-.217,.217)),-3.35+q*1.38,.067) for q in range(6)]
                tube(layer,'Hammer line',chain(m,.004,.006,.003),'79624c' if i%2 else '2b2528',4)
        for h in (-2.443,-1.43,1.43,2.443):
            slab('Hot rolled strap',2,h,1.913,.128,'8e6e52',.128,.128)
            for k in range(7):
                x=sign*(.31+k*.43)
                art.lump(layer,'Riveted collar',(x,h,.161),(.068,.063,.071),'a7895e',R,.02,6)
        for k,(r,w,tint) in enumerate(((2.48,.129,'77533c'),(2.26,.072,'b2845b'),(1.65,.094,'825d44'),(1.45,.063,'c39b61'),(1.033,.147,'867051'))):
            curve=[(sign*r*cos(a),r*sin(a),.24,w) for a in np.linspace(-1.538,1.538,49)]
            tube(layer,'Split cast band',curve,tint,8,1,.041)
            if k%2:
                line=[(x,y,z+w,w*.239) for x,y,z,w in curve]
                tube(seams,'Chased inlay',line,'ec994e',5)
        for j in range(12):
            a=(j+.5)*pi/12-pi/2
            def tile(t,r):return (sign*cos(t)*r,sin(t)*r)
            pts=[tile(a-.092,1.964),tile(a,1.742),tile(a+.092,1.964),tile(a,2.19)]
            if sign<0:pts.reverse()
            prism(layer,'Hammered escutcheon',pts,.13,'a57445',.213)
            art.lump(seams,'Coals behind the vents',(*tile(a,1.962),.28),(.043,.061,.041),'ffad51',R,n=5)
        for x,tint in ((.09,'936842'),(.22,'60433a')):
            slab('Inner seam',x,0,.065,3.97,tint,.329,.28)
        seam=[(sign*(.036+.009*cos(t*6)),t,.34,.026+.008*cos(t*10)) for t in np.linspace(-3.7,3.7,41)]
        tube(seams,'Furnace crack',seam,'ffb355',7)
        # Hammered silhouette has three convex sections.
        for band in [((.01,-.8),(.67,-.8),(.64,-.63),(.342,-.44),(.01,-.44)),
                     ((.01,-.44),(.342,-.44),(.30,-.04),(.43,.15),(.01,.15)),
                     ((.01,.11),(.43,.11),(.89,.22),(1.19,.483),(.01,.483)),
                     ((.01,.49),(.769,.49),(.735,.65),(.01,.65))]:
            prism(layer,'Anvil of the ember guild',[(sign*x,y) for x,y in band][::sign],.194,'b58853',.387)
        tube(seams,'Shoulder engraving',[(sign*x,y,.433,.026) for x,y in ((.04,.55),(.68,.55),(.69,.46),(.88,.4),(.77,.32),(.44,.232))],'f59d43',6)
        prism(seams,'Inlaid coal shard',[(sign*x,y) for x,y in ((.01,-.32),(.247,-.14),(.01,.311))][::sign],.044,'fac777',.442)

def mineral():
    # Paired surfaces share an exact edge. Different facets catch the same
    # fissure as the cold colours of the crystal chamber come into reach.
    edge=[(-.71,-4.4),(.02,-3.62),(-.28,-2.61),(.27,-1.7),(-.13,-1.19),(.17,-.573),
          (-.052,-.026),(.362,.385),(.136,.884),(.49,1.42),(.18,1.903),(-.207,2.904),(-.085,3.54),(.41,4.52)]
    for s,side in ((-1,'Left'),(1,'Right')):
        material='Ice'+side
        ray='Crack'+side
        P=[];C=[];F=[]
        n=8
        for k,(x,y) in enumerate(edge):
            for j in range(n):
                xx=x+s*(j*.68-.096)
                yy=y
                z=.26
                if j:
                    xx+=uniform(-.141,.138)
                    yy+=uniform(-.29,.29)
                    z=uniform(-.41,.148)
                P.append((xx,yy,z))
                col=rgb(choice(['1a2848','1d3473','214570','294572','172643','16294c','2f4c72']))
                light=rgb('88d6eb') if j==0 else rgb('346781')
                C.append(light if j==0 else col*(1 if j<4 else .61))
                if j and k:
                    a=k*n+j
                    ix=[a-n-1,a-n,a,a-1]
                    if s<0:ix.reverse()
                    quad(F,*ix)
        art.add(material,'Broken surface',P,F,C,False)
        freeze=[(x+s*.023,y,.31,.033+.018*cos(12*y)) for x,y in edge]
        tube(ray,'Light emerging through ice',freeze,'72cdf8',6)
        for k in range(1,len(edge)-1):
            x,y=edge[k]
            line=[(x+s*.016,y,.325,.025)]
            for j in range(1,5):
                x+=s*uniform(.15,.43)
                y+=uniform(-.19,.47)
                line.append((x,y,.318-j*.038,.021-j*.003))
            tube(ray,'Crazing',line,choice(['5198be','b1efff','6fb3ed']),4)
            if k%2==1:
                x,y,z,_=line[2]
                tube(ray,'Capillary crack',[(x,y,z,.012),(x+s*.13,y-.314,z+.04,.01),(x+s*.28,y-.365,z,.004)],'5089b8',4)
        for j in range(19):
            x=s*uniform(.93,3.27)
            y=uniform(-3.29,2.8)
            h=uniform(.47,2.34)
            offset=uniform(-.18,.24)
            r=uniform(.154,.456)
            points=[];face=[];tint=[]
            angle=uniform(.11,1.88)
            for k,(height,w) in enumerate(((0,.53),(.47,1),(.829,.75))):
                for i in range(5):
                    a=tau*i/5+angle
                    points.append((x+cos(a)*r*w+height*offset,y+height*h-.5,sin(a)*r*w+.028+height*.479))
                    tint.append(rgb(['162245','345390','4d7bb4'][k])*(uniform(.59,1.285)+.119*sin(a)))
                    if k:
                        a=(k-1)*5+i;b=(k-1)*5+(i+1)%5
                        quad(face,a,a+5,b+5,b)
            points.append((x+offset,y+h-.5,.78))
            tint.append(rgb('93d0ff'))
            for i in range(5):face.append((10+i,15,10+(i+1)%5))
            art.add(material,'Tilted quartz',points,face,tint,False)
            rim=max(range(5),key=lambda p:points[p+10][2])
            tube(ray,'Cold rim',chain([points[5+rim],points[10+rim],points[15]],.009,.013),'5d94bc',5)
        for j in range(36):
            x=s*uniform(.41,3.04)
            y=uniform(-2.95,2.87)
            scale=uniform(.012,.036)
            art.lump(ray,'Trapped air',(x,y,.325),(scale,scale,scale),'7fcaf4',R,n=5,bands=debris,smooth=True)

def main():
    shell()
    chrysalis()
    outskirts()
    ascent()
    garden()
    foundry()
    mineral()
    materials={
        'Portico':('Wood',False,0,0),'Footing':('Slate',True,.01,0),'Hepatica':('SmoothPlastic',False,0,0),
        'Earth':('Wood',False,0,0),'Grain':('Wood',False,0,0),'Relief':('Wood',False,.012,0),
        'Leaf':('SmoothPlastic',False,0,0),'Sap':('Neon',False,0,.08),
        'Forge':('Slate',False,.026,0),'Bronze':('Metal',False,.023,0),
        'Flint':('Glass',False,.074,.13),'Frozen':('Neon',False,0,.14),
        'Seeds':('Neon',False,0,.13),'Firefly':('Neon',False,0,.12),
        'Arbor':('Wood',False,.015,0),'CanopyPetal':('SmoothPlastic',False,0,0)
    }
    for s in ('Left','Right'):
        materials['Iron'+s]=('Metal',False,.021,0)
        materials['Ice'+s]=('Slate',False,.082,0)
        for name in ('Crack','Fire'):materials[name+s]=('Neon',False,0,.12)
    for i in range(1,7):
        materials['Bud'+str(i)]=('Wood',False,.019,0)
        materials['Pith'+str(i)]=('Neon',False,0,.031)
    art.export(materials,[
        ('RootGarden',(-5.4,1.8,28.46),(-.08,.67,6.1),46),
        ('Furnace',(.41,0,6.07),(0,0,.32),46),
        ('Glacier',(.4,.1,6.1),(0,0,.3),46),
        ('Throat',(-.34,.3,13.69),(.2,0,.62),49),
        ('Lock',(.08,.02,5.81),(0,0,.51),46),
        ('Ascent',(-.6,12,-16),(-.3,25,-25),48)
    ],[
        ((-.91,1.43,16.3),(255,196,140),1.43,12),((3.1,5.2,12.41),(115,147,245),1.25,8),
        ((1.38,1.42,3.8),(255,167,90),1,7),((-.92,.21,1.6),(185,145,112),.75,4),
        ((-1.6,.41,8),(131,171,221),1.18,7),((-.8,21,-21),(115,157,255),1.72,12),
        ((.8,31,-26),(222,157,255),1.27,12)
    ])
if __name__=='__main__':main()
