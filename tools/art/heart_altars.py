"""Sawn chimera roots for the three hero positions. One Blender object per cut.
The upper planes are the rig datum. Positive Z faces the lobby camera.
Run python tools/art/heart_altars.py, then Blender atmosphere_blender.py -- HeartAltars --proof.
"""
from atmosphere_kit import Atelier, A, UP, rgb, polar, tau, sin, cos, random, pi, unit, quad, tesselate
import numpy as np
from math import exp, atan2
art=Atelier("HeartAltars")
r=random.Random(920341)
u=r.uniform
black='1d1318'
copper='c68947'
ox='478984'

def wire(layer,name,path,color,steps=6,**kw):
    return art.pipe(layer,name,path,color,steps,**kw)
def rib(layer,name,curve,color,sides=7,res=1,**kw):
    return wire(layer,name,tesselate(curve,res) if res>1 else curve,color,sides,**kw)
def blade(p,d,side,width,shade,tip,name,layer='Botany',bend=0):
    # A folded leaf, ridge aligned to the principal vein.
    P=[]; C=[]; F=[]
    axis=unit(side)
    N=unit(np.cross(unit(d),axis))
    for k,(t,w) in enumerate(((0,.075),(.32,.85),(.69,1.),(.91,.42),(1.,.017))):
        q=p+d*t+UP*bend*sin(pi*t)
        for j in (-1,0,1):
            P.append(q+axis*w*width*j+N*width*.26*(1-abs(j))*w)
            C.append((rgb(shade)*(1-t)+rgb(tip)*t)*(.76 if j<0 else 1.16 if j==0 else .96))
            if k and j>-1:
                b=len(P)-1
                quad(F,b-4,b-3,b,b-1)
    art.add(layer,name,P,F,C,False)
def bezel(center,A1,A2,radius,depth,color,layer,name,points=8,w=.94):
    normal=unit(np.cross(A1,A2))
    P=[];C=[];F=[]
    for k,(q,z,brightness) in enumerate(((.86,-.26,.27),(1,0,.56),(.92,.56,1.3),(.64,.92,.78))):
        for j in range(points):
            a=tau*j/points
            P.append(center+(A1*cos(a)*w+A2*sin(a))*q*radius+normal*depth*z)
            C.append(rgb(color)*brightness*(.94+.18*sin(a)-.11*cos(a)))
            if k:
                b=(k-1)*points+j;c=(k-1)*points+(j+1)%points
                quad(F,b,c,c+points,b+points)
    for j in range(1,points-1):
        a=3*points
        F.extend([(0,j+1,j),(a,a+j,a+j+1)])
    art.add(layer,name,P,F,C,False)

for slot in range(3):
    lead=slot==1
    R=2.875 if lead else 2.325
    anchor=A([(slot-1)*6.25,0 if lead else -.45,0 if lead else -1.65])
    phase=u(-pi,pi)
    # Knots and cracks distort the edge and annual rings in the same places.
    knots=[(u(0,tau),u(.6,.94),u(.045,.127)) for _ in range(4)]
    damage=[(.42+j*.539+u(-.154,.154),u(.095,.47),u(.024,.049)) for j in range(5)]
    def shape(a):
        return 1+.031*sin(4*a+phase)+.014*cos(9*a+phase)+.008*sin(19*a+.76)+.012*sin(3*a)
    def radial(a):
        return polar(a)
    def circular(a):
        return polar(a+pi/2)
    def point(a,q,h=0):
        wobble=sin(9*a+q*7+phase)*.016+cos(a*3+phase)*.044
        for knot,b,amp in knots:
            wobble-=amp*exp(-((q-b)/.143)**2-49*(1-cos(a-knot)))
        p=radial(a)*(R*q*shape(a)+wobble*q*(1-q)*4)
        return anchor+p+A([.23*cos(phase),0,.14*sin(phase)])*(1-q)+UP*h
    def top(a,q):
        return -.004-.019*(sin(a*16+phase)*.5+.5)*max(0,(q-.82)/.18)
    # Closed beveled cross section with a variegated sapwood collar.
    segments=84
    P=[point(0,0,-.004)]
    C=[rgb('71472e')];F=[]
    rings=[(.083,-.004,'653628'),(.19,-.004,'814d33'),(.26,-.004,'70412d'),
        (.43,-.004,'814c33'),(.67,-.004,'75402b'),(.85,-.004,'915236'),(.926,-.004,'965c3e'),
        (.953,-.01,'b77d49'),(.982,-.026,'71412f'),(1,-.078,'66342a'),
        (1,-.158,'3d2527'),(.979,-.186,'2e1919'),(.961,-.37,'1e1719'),(.8,-.52,'201719')]
    for j,(radius,height,tint) in enumerate(rings):
        for i in range(segments):
            a=tau*i/segments
            p=point(a,radius,top(a,radius)+height+.004)
            if j>6:p+=UP*.012*sin(13*a+phase)
            P.append(p)
            C.append(rgb(tint)*(.8+.1*sin(17*a+radius)+.13*u(.3,1.1))*([.85,1,.88][slot]))
            z=1+j*segments+i; n=1+j*segments+(i+1)%segments
            if j:quad(F,z-segments,n-segments,n,z)
            else:F.append((0,n,z))
    art.add("Sapwood","Weathered crosscut",P,F,C)
    def strip(name,a0,a1,rate,width,height,layer,tone,n,perturb,fade=False):
        pts=[];faces=[];colors=[]
        for j in range(n+1):
            a=a0+(a1-a0)*j/n
            q=rate+(sin(a*8+phase+rate*16)+cos(15*a+rate*35)*.72)*perturb
            w=width*(.96+.16*cos(a*7)+.09*sin(a*22))*(.132+.868*max(0,sin(pi*j/n))**.54 if fade else 1)
            for s in (-1,1):
                pts.append(point(a,q+w*s,top(a,q)+height))
                colors.append(rgb(tone)*(.85+.16*s+.06*sin(a*9)))
            if j: quad(faces,j*2-2,j*2,j*2+1,j*2-1)
        if abs(a1-a0-tau)<1e-6:
            # Weld the seam instead of leaving two coincident vertices.
            pts=pts[:-2];colors=colors[:-2]
            faces=[tuple(index%len(pts) for index in f) for f in faces]
        art.add(layer,name,pts,faces,colors)
    for j in range(20):
        q=.044+j*.046+u(-.011,.011)
        strip("Endgrain",0,tau,q,u(.002,.006),.008,"Sapwood",r.choice(['472325','a56745','573023','704532']),int(38+q*66),.0027)
    for j in range(33):
        a=.03+(j//11)*1.02+u(.08,.38)
        strip("Split latewood",a,a+u(.19,.612),.672+.024*(j%11)+u(-.002,.002),u(.0013,.0036),.013,"Sapwood",r.choice(['543329','be8059','744230']),13,.003,True)
    for a,d,w in damage:
        points=[];faces=[];colors=[]
        for j in range(7):
            t=j/6
            ang=a+.017*sin(11*t)+.014*sin(4*t+phase)
            for side in (-1,1):
                q=.982-d*t
                points.append(point(ang+side*w*(1.039-t)*.29,q,top(ang,q)+.017))
                colors.append(rgb('42251e' if side<0 else '180f15'))
            if j:quad(faces,2*j-2,2*j-1,2*j+1,2*j)
        art.add("Sapwood","Checking",points,faces,colors)
    for a,q,amp in knots:
        for j in range(3):
            strip("Knot cleft",a-.16,a+.16,q-.019*j,.003,.021,"Sapwood",'442625',19,.004,True)
    # Penumbra at the foot of the figure, machined reveal below the lip.
    for q,w in ((.885,.007),(.902,.0028)):
        strip("Brass annulus",0,tau,q,w,.024,"OldGold",'bc8348',114,.0022)
    # Below the welt the stump opens into fluted, tapering roots.
    layers=[(-.25,.913),(-.535,.968),(-1.32,.93),(-2.39,.96),(-4.3,1.07),(-7.93,1.12)]
    P=[];F=[];C=[]
    def sidewall(a,depth):
        return a+depth*.034+.077*sin(depth*1.6+a*4+phase)
    for j,(y,q) in enumerate(layers):
        for i in range(segments):
            a=i*tau/segments
            P.append(point(sidewall(a,-y),q+.034*cos(a*12+phase),y))
            C.append(rgb('412329')*(.71+.17*cos(a*17)+.18*sin(a*35))*max(.36,1+y*.11))
            if j:
                b=(j-1)*segments+i;c=(j-1)*segments+(i+1)%segments
                quad(F,b,c,c+segments,b+segments)
    art.add("Cork","Undercut heartwood",P,F,C,False)
    # Individually silhouetted bark plates, cambium scars and forked buttresses.
    for j in range(17):
        a=tau*(j+u(-.14,.14))/17
        front=sin(a)>-.16
        spread=u(.105,.235)
        mass=u(.18,.37)
        y0=u(-.68,-.325)
        spine=[]
        for k,(d,q) in enumerate(((y0,.921),(-.83,.947),(-1.39,.936),(-2.31,.985),(-3.69,1.065),(-5.3,1.14),(-6.68,1.24))):
            h=d+u(-.065,.017)
            theta=sidewall(a,-h)+spread*sin(k*1.14+phase)*.34
            dist=q+.039*cos(k*1.17+j)
            center=point(theta,dist,h)
            spine.append((center,theta,mass*(.64 if k==0 else .89+k*.11)))
        P=[];C=[];F=[]
        col=rgb(r.choice(['633932','704238','4b3030','603735','795141']))
        count=9 if front else 6
        for k,(p,t,rad) in enumerate(spine):
            shade=max(.39,1.-k*.118)
            for i in range(count):
                theta=tau*i/count
                relief=rad*cos(theta)*(.84+.17*cos(3*theta+k*.77))
                P.append(p+radial(t)*relief+circular(t)*sin(theta)*rad*1.49)
                C.append(col*(.64+.23*cos(theta)+.19*cos(4*theta+.18*k))*shade)
                if k:
                    b=(k-1)*count+i;c=(k-1)*count+(i+1)%count
                    quad(F,b,c,c+count,b+count)
        for k in range(1,count-1):F.append((0,k+1,k))
        art.add("Cork","Scalloped bark plate",P,F,C,False)
        if not front:continue
        for scar in [-.54,.12,.58]:
            path=[]
            for k,(p,t,rad) in enumerate(spine[:5]):
                q=p+radial(t)*rad*(.92-.29*abs(scar))+circular(t)*(scar+.09*sin(k*2))*rad*1.4
                path.append((*q,u(.021,.044)*(1 if k!=4 else .18)))
            rib("Cork","Cambium",path,r.choice(["3b1d1b","96634b","bc7754","4f3027"]),4,2)
        if j%2==0:
            start=spine[1][0]
            rad=mass*.6
            run=[(*start,rad),(*point(a+.06,.984,-1.48),rad*1.06),(*point(a+.22,1.05,-2.14),rad*.8),
                (*point(a+.36,1.18,-2.63),rad*.58),(*point(a+.41,1.27,-3.85),rad*.12)]
            rib("Cork","Reaching buttress root",run,'664033',7,3,rough=.14,flutes=3)
    # Bronze reliquary binding the sawcut. Flutter the line around a broken edge.
    for k,(h,w,tone) in enumerate(((-.154,.039,'ae7443'),(-.25,.027,'7c4530'),(-.34,.017,'d19b54'))):
        path=[]
        for i in range(97):
            a=tau*i/96
            path.append((*(point(a,.999,h+.018*cos(7*a+phase))),w))
        wire("OldGold","Rolled collar",path,tone,6,caps=False)
    for k in (0,1):
        path=[]
        for j in range(97):
            a=tau*j/96
            fade=sin(a*5+pi*k+phase)
            pt=point(a,1.019+.039*fade,-.607+.128*cos(5*a+pi*k+phase)+.032*sin(a*8))
            path.append((*pt,.096+.027*sin(a*7+k)))
        rib("Cork","Living withe",path,'866042' if k else '542922',7,1,flutes=3,rough=.132,caps=False)
    # Rosette, inlaid pale jade, tapering chased leaves and rivets. Angle each
    # side fitting toward the portrait lens. Fixed coordinates for accent lights.
    front=pi/2+(slot-1)*.321
    X=-circular(front);N=radial(front);Y=UP
    jewel=point(front,1.,-.51)+N*.17
    scale=1 if lead else .79
    def at(x,y,z):
        return jewel+(X*x+Y*y+N*z)*scale
    accent=['50848c','ffa74d','73929b'][slot]
    for k,(x,y,z,rad,depth,hue,mat,sides,w) in enumerate((
        (0,0,-.116,.507,.123,'462829','OldGold',4,1.09),
        (0,0,-.042,.456,.086,'be8243','OldGold',4,1.08),
        (0,0,.026,.376,.069,'262a2d','OldGold',4,1.05),
        (0,0,.062,.313,.079,'9b733b','OldGold',8,.896),
        (0,0,.103,.267,.063,'302229','OldGold',8,.86),
        (0,.007,.155,.224,.098,accent,'Sap' if lead else 'Lacquer',4,.75),
        (0,.01,.234,.118,.035,'ffe6aa' if lead else '95b9a2','Sap' if lead else 'Lacquer',4,.71))):
        bezel(at(x,y,z),X,Y,rad*scale,depth*scale,hue,mat,"Seal",sides,w)
    for s in (-1,1):
        for j in range(3):
            off=.254+j*.156
            tip=at(s*(off+.366),.165+j*.065,-.015-.07*j)
            foot=at(s*off,-.154+.082*j,.069-.082*j)
            blade(foot,tip-foot,unit(X*(-s*.54)+UP+N*(j-1)*.142),.093*scale,'65402b','f1bd76',"Gilded sepal","OldGold",-.032)
            rib("OldGold","Engraved vein",[(*foot,.013),(*(foot*.44+tip*.56-UP*.034+N*.016*j),.015),(*tip,.004)],'cf9753',5)
        for j in range(5):
            q=at(s*(.29+j*.107),-.1+.019*j*j,-.015*j)
            bezel(q,X,Y,.026*scale,.033,"f1c97e","OldGold","Pinhead",6)
        for j in range(2):
            path=[(*at(s*x,y,z),rr*scale) for x,y,z,rr in (
                (.12,-.22,.04,.054),(.5,-.245,-.065,.046),(.754,-.166,-.122,.039),
                (1.004,-.05,-.319,.024),(1.21,.17,-.389,.009))]
            if j:
                for k,pt in enumerate(path):path[k]=(pt[0],pt[1]-.06,pt[2],pt[3]*.28)
            rib("OldGold","Drawn filigree",path,'a66d3a' if not j else 'b7884d',6,3)
        for j in range(4):
            t=front+s*(.48+j*.32)
            p=point(t,1.014,-.23+.01*sin(4*t))
            bezel(p,-circular(t),UP,.096,.073,"bb8c51","OldGold","Pyramid stud",4,1.12)
            bezel(p+.065*polar(t),-circular(t),UP,.037,.021,"382323","OldGold","Pin",6)
        for a in (front+s*.66,front+s*1.28):
            for j in range(3):
                t=a+j*.024
                path=[(*point(t+x,q,y),.018) for x,q,y in [
                    (-.01,.966,-.206),(0,1.04,-.26),(.008,1.065,-.411),
                    (.012,1.068,-.57),(.015,1.033,-.68),(.019,.982,-.724)]]
                rib("OldGold","Hand lashing",path,'855432' if j==1 else 'cf9158',5,2)
    for j in range(8):
        t=tau*j/8
        bezel(at(.22*cos(t),.27*sin(t),.116),X,UP,.024,.027,'ecbb77',"OldGold","Seed stud",5)
    lower=at(0,-.485,.002)
    for k in range(3):
        q=lower-UP*k*.101
        rib("OldGold","Charm jump ring",[(*(q+(X if k%2==0 else N)*cos(pi*i/5)*.043+UP*.066*sin(pi*i/5)),.014) for i in range(11)],"cc9b58",5,caps=False)
    bezel(lower-UP*.35,X,UP,.137,.064,'8f6633','OldGold','Amber drop socket',4,.49)
    bezel(lower-UP*.35+N*.054,X,UP,.089,.056,accent,'Sap' if lead else 'Lacquer','Lower crystal',4,.53)
    # Crevices collect moss, flat bracket fungi, dew and fallen cherry petals.
    for s in (-1,1):
        for j in range(3):
            t=front+s*(.39+j*.374+u(-.12,.06))
            h=u(-.82,-.375)
            for k in range(6):
                a=t+u(-.105,.105)
                loc=point(a,u(.972,1.015),h+u(-.061,.12))
                art.lump("Botany","Mossy seam",loc,(u(.13,.27),u(.049,.13),.154),r.choice(['375538','414f34','465435','61723c']),r,.14,5,bands=((-1,.22),(0,1),(.85,.51)))
            for k in range(8):
                a=t-.126+.036*k+u(-.009,.009)
                loc=point(a,.972,h+.022+.026*(k%4))
                d=(polar(a)*u(.21,.42)+UP*u(-.36,.42)+circular(t)*u(-.31,.31))
                blade(loc,d,circular(a),u(.035,.087),'26392c',r.choice(['86a956','719474','9db45d']),"Folded fernlet",bend=.088)
            for k in range(2):
                a=t+(-.048 if k==0 else .048)+u(-.019,.019)
                loc=point(a,1.012,h-.064)
                bezel(loc,unit(UP+polar(a)*.09),circular(a),u(.022,.044),.036,'a0b4b1','Lacquer','Dewdrop',6,.87)
            if j%2==slot%2:
                for m in range(3):
                    a=t+u(-.032,.04)
                    p=point(a,.992,h-.19-m*.107)
                    art.lump("Botany","Conk",p,(.18-m*.021,.055,.16-m*.014),'b3825f',r,.12,7,bands=((-1,.26),(-.14,1),(.1,1),(.61,.71)))
        for j in range(4):
            t=front+s*u(.55,2.1)
            q=u(.667,.919)
            p=point(t,q,top(t,q)+.008)
            for k in range(r.randint(1,4)):
                a=t+1.944*k+u(-.49,.49)
                v=p+polar(a)*u(.019,.087)+UP*(.006*k)
                blade(v,polar(a)*u(.114,.205)+UP*.021,circular(a),u(.043,.067),'9b4456','f4b298','Loose blossom','Botany',u(.008,.04))
from relief_clearance import separate
separate(art,{'Botany'},guard=.002,limit=.012)
materials={
    "Sapwood":("Wood",True,.0,0),
    "Cork":("Wood",True,0,0),
    "OldGold":("Metal",False,.073,0),
    "Lacquer":("SmoothPlastic",False,.124,0),
    "Sap":("Neon",False,0,0),
    "Botany":("SmoothPlastic",False,.01,0)}
views=[
    ("Chamber",(0,5.25,16.55),(0,1.25,0),35),
    ("Reliquary",(1.62,1.2,6.45),(.3,-.48,2.55),31),
    ("Endgrain",(-1.39,7.44,4),(0,0,0),41),
    ("Verge",(-2.9,1.04,3.8),(-6.2,-.77,.13),38)]
lights=[((0,5.8,4.2),(255,202,154),1,10),((-6,3,2),(177,212,255),1.23,7),
    ((5,2,2),(146,202,233),1.4,8),((0,.3,4.8),(255,143,72),.7,3),((4,4,-3),(251,159,99),3,9)]
art.export(materials,views,lights)
