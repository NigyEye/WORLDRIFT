"""Eight small sculpted seals for the account, shop and quest list.
The Blender scene keeps the plaques apart. Each set exports in local space.
"""
from atmosphere_kit import Atelier,A,UP,rgb,polar,quad,pi,tau,sin,cos,tesselate,towards
import random,numpy as np
rng=random.Random(8261)
art=Atelier("RiverSeals")
art.export_frames={}
names=["Doubloon","Essence","Vessel","Visor","Laurel","Journal","Flare","Guard"]
origins={tag:A([((i%4)-1.5)*2.59,(.5-i//4)*2.62,0]) for i,tag in enumerate(names)}
for tag,o in origins.items(): art.export_frames[tag]=(o,np.eye(3))
gold=rgb("e9ab53");rim=rgb("ffe6a1");bronze=rgb("a46137");navy=rgb("263550")
pearls=rgb("f0f8ff");moon=rgb("9cd8ff");sea=rgb("598ba1");jade=rgb("44dbc7")
red=rgb("ff6771");violet=rgb("a88ee7");rose=rgb("f7a7ca");ink=rgb("251f3c")
front=A([0,0,1.]);side=A([1.,0,0])
def wire(name,pts,col,s=5,m=1,**kw):
    return art.pipe(layer,name,tesselate(pts,m) if m>1 else pts,col,s,**kw)
def bead(name,c,s,tone,n=7,smooth=False):
    return art.lump(layer,name,c,s,tone,rng,n=n,smooth=smooth,strata=.028,tilt=.03)
def face(name,pts,z,d,tone,bevel=.13):
    p=A(pts);cent=p.mean(axis=0)
    if sum(a[0]*b[1]-a[1]*b[0] for a,b in zip(p,np.roll(p,-1,axis=0)))<0: p=p[::-1]
    n=len(p);F=[];V=[];C=[]
    for j,(scale,h,b) in enumerate(((.86,z-d,.55),(1,z-d*.39,.82),(1-bevel,z,1.24))):
        for k,pos in enumerate(p):
            x,y=towards(cent,pos,scale)
            V.append([x,y,h])
            C.append(tone*b*(.9+.2*y))
            if j:
                a=(j-1)*n+k;v=(j-1)*n+(k+1)%n
                quad(F,a,v,v+n,a+n)
    for k in range(n):
        F.append((3*n,(k+1)%n,k))
        F.append((3*n+1,k+n*2,(k+1)%n+n*2))
    V.extend([[*cent,z-d],[*cent,z+d*.14]]);C.extend([tone*.46,tone])
    return art.add(layer,name,V,F,C,False)
def gem(x,y,z,w,h,color):
    return face("Rose cut",[(x,y+h),(x-w,y),(x,y-h),(x+w,y)],z,.087,color,.31)
def at(a,r,z): return A([cos(a)*r,sin(a)*r,z])
def loop(r,z,w,c,span=(0,tau),count=32):
    return wire("Engraved band",[[*at(span[0]+(span[1]-span[0])*i/count,r,z),w] for i in range(count+1)],c,6,caps=False)
def dust(N,r,z,tone,w):
    for i in range(N):
        pt=at(tau*i/N,r,z)
        bead("Pearl stud",pt,(w,w,w),tone,n=5)
def finish():
    for obj in art.objects:
        if obj["layer"]==layer: obj["p"]+=origins[layer]

layer="Doubloon"
wire("Rolled coin",[(0,0,-.17,.77),(0,0,-.098,.91),(0,0,.104,.91),(0,0,.147,.798)],bronze,32)
for r,z,w,c in [(.837,.138,.059,gold),(.67,.14,.037,rim),(.593,.144,.029,gold)]:loop(r,z,w,c)
dust(24,.757,.16,rim,.032)
for i in range(8):
    a=pi*i/4
    tip=at(a,.614 if i%2==0 else .45,.17)
    near=at(a,.21,.17)
    face("Mint ray",[tip[:2],at(a+.4,.304,.17)[:2],near[:2],at(a-.4,.304,.17)[:2]],.205,.07,gold if i%2 else rim)
gem(0,0,.234,.198,.257,jade)
finish()
layer="Essence"
wire("Ampoule",[(0,-.787,0,.285),(0,-.608,0,.532),(0,-.153,0,.665),(0,.164,0,.604),(0,.453,0,.22),(0,.71,0,.22)],sea,13,light=.36)
wire("Stopper",[(0,.481,0,.242),(0,.59,0,.339),(0,.72,0,.308),(0,.76,0,.201),(0,.912,0,.154)],gold,10)
for x in (-1,1):
    wire("Neck basket",[(0,.564,.258,.025),(.37*x,.329,.33,.039),(.566*x,.09,.287,.042),(.51*x,-.5,.246,.056),(0,-.818,.133,.067)],rim,m=3)
    wire("Foam slip",[(x*.27,.243,.375,.069),(.417*x,.04,.45,.071),(.367*x,-.38,.46,.046),(0,-.658,.455,.02)],jade,m=3)
gem(0,-.16,.692,.283,.423,jade)
gem(0,-.119,.754,.128,.256,pearls)
for i in range(5): bead("Ampoule bead",(.345*cos(i*1.72),-.44+.137*i,.567),(.042,.057,.037),moon,n=5)
finish()
layer="Vessel"
for sign in (1,-1):
    wire("Crystal end",[(0,sign*.066,0,.721),(0,sign*.51,0,.51),(0,sign*.933,0,.115)],violet,8,flutes=4,rough=.09)
    wire("Lip",[(0,sign*.13,0,.738),(0,sign*.255,0,.689)],gold,8)
    for i in range(8):
        v=polar(tau*i/8)
        wire("Crystal cage",[[*(v*.694+UP*sign*.14),.054],[*(v*.546+UP*sign*.427),.043],[*(v*.166+UP*sign*.914),.043]],rose if i%2==0 else gold,5)
    bead("Spindle",(0,sign*.918,0),(.16,.11,.178),rim,n=6)
wire("Seam",[(0,-.148,0,.713),(0,.154,0,.716)],ink,12)
gem(0,0,.777,.319,.399,rim)
gem(0,0,.841,.225,.327,red)
finish()
layer="Visor"
bead("Mask",(0,-.049,0),(.724,.783,.43),navy,n=12)
for d in (-1,1):
    face("Upper plate",[(.012*d,.271),(.04*d,.867),(.672*d,.487),(.724*d,.063)],.376,.28,moon)
    face("Lamella",[(.552*d,-.494),(.715*d,-.12),(.448*d,-.16),(.241*d,-.803)],.395,.2,sea)
    wire("Raised brow",[(.021*d,.146,.436,.118),(.477*d,.299,.456,.08),(.926*d,.711,.189,.023)],gold,6,m=3)
    wire("Eye gleam",[(.123*d,-.063,.45,.083),(.427*d,.04,.418,.061),(.579*d,.065,.406,.022)],jade)
    for n in range(3):
        x=.067+n*.094
        wire("Flute",[(x*d,-.219,.401,.032),(x*.71*d,-.641,.308,.023)],moon)
gem(0,.35,.486,.15,.379,bronze)
gem(0,.346,.546,.086,.211,violet)
finish()
layer="Laurel"
for d in (-1,1):
    wire("Laurel wreath",[(d*-.24,-.864,.019+d*.07,.054),(d*.433,-.58,.04*d,.074),(d*.71,.051,.041,.045),(d*.625,.476,.066,.025)],gold,6,3)
    for i in range(7):
        a=-1.24+i*.312
        p=at(a,.672,.041)
        p[0]*=d
        p[1]-=.033
        v=A([-d*sin(a),cos(a),0])
        n=A([d*cos(a),sin(a),0])
        for j in (1,-1):
            t=n*j*.189+v*.266
            w=np.cross(t,front)*.279
            face("Gilded leaf",[q[:2] for q in (p,p+.57*t+w,p+t,p+.37*t-w)],.084+.031*j+.019*(i%2)+.007*d,.129,gold if j>0 else rim)
    wire("Laurel tail",[(0,-.7,.063,.078),(d*.306,-.877,.086,.081),(d*.56,-.88,.107,.026)],jade,5,3)
face("Coronet",[(0,1.017),(.33,.171),(0,-.265),(-.33,.171)],.186,.23,rim,.26)
for d in (-1,1):
    face("Coronet wing",[(d*.62,.761),(d*.33,-.073),(0,-.406),(d*.12,.016)],.146,.149,gold)
gem(0,.223,.255,.157,.341,red)
gem(0,-.66,.196,.181,.198,rose)
finish()
layer="Journal"
face("Deed",[(-.68,.74),(.63,.61),(.642,-.624),(-.649,-.762)],.1,.16,rim)
for d in (-1,1):
    wire("Roller",[(-.889,.706*d,0,.051),(-.69,.713*d,0,.175),(.632,.652*d,0,.135),(.843,.661*d,0,.058)],bronze,10)
    wire("Scroll edge",[(-.628,.704*d,0,.182),(.619,.655*d,0,.154)],gold,11)
for i in range(4):
    y=.374-i*.182
    wire("Inscription",[(-.444,y, .123,.025),(.295-.084*i,y+.006,.12,.023)],bronze)
for d in (-1,1):
    wire("Binding",[(.278+d*.24,-.94,.212,.031),(.265+d*.13,-.669,.178,.117),(.308,-.295,.187,.076)],red,m=3)
bead("Wax seal",(.315,-.303,.193),(.364,.354,.169),red,n=11)
gem(.315,-.282,.364,.16,.212,rim)
finish()
layer="Flare"
loop(.656,0,.056,bronze)
loop(.751,-.039,.028,rim)
dust(16,.736,0,gold,.04)
for i in range(12):
    a=pi*i/6
    r=1.09 if i%3==0 else .798
    face("Solar tooth",[at(a+da,rad,0)[:2] for da,rad in [(-.39,.335),(0,r),(.39,.335),(0,.164)]],.094+.026*(i%2),.177,red if i%3==0 else gold)
gem(0,0,.215,.413,.63,rose)
gem(0,0,.28,.214,.495,rim)
finish()
layer="Guard"
def outline(s):return [(x*s,y*s) for x,y in [(0,1),(.829,.554),(.703,-.375),(0,-.99),(-.703,-.375),(-.829,.554)]]
face("Kite shield",outline(1),.101,.27,gold)
face("Cobalt enamel",outline(.873),.173,.179,sea)
for d in (-1,1):
    face("White chevron",[(0,.15),(d*.666,.505),(d*.647,.221),(0,-.179)],.216,.1,pearls)
    wire("Boss wing",[(d*.207,-.11,.225,.053),(d*.496,.014,.196,.036),(d*.664,.138,.212,.044)],gold)
    for y,x in [(.515,.742),(-.339,.624),(.778,.199),(-.702,.172)]:
        bead("Rivet",(d*x,y,.105),(.042,.056,.046),rim,n=6)
gem(0,-.064,.29,.253,.738,gold)
gem(0,.107,.361,.153,.342,jade)
finish()
art.export({n:("SmoothPlastic",False,0,0) for n in names},
    [("Study",(0,.14,9.3),(0,0,0),37.6),("Tincture",(-.94,1.493,4.387),(-1.3,1.31,0),33.21)],
    [((-2.29,3.54,4.7),(252,229,197),2.1,8.2),((4.28,.6,3.5),(143,192,246),1.81,5.9)])