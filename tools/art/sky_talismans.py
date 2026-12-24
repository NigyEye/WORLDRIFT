"""An original constellation for CombatCore. Twelve floating enamel pieces,
a filigree trunk and alternative sigils for hero-specific talents.
Each object remains separate in Blender. An animated object = one batch.
"""
from atmosphere_kit import Atelier, A, UP, rgb, tesselate, quad, unit, towards, CLIENT
from math import sin, cos, pi, tau
import numpy as np
import random

art=Atelier("AstralBough")
seed=random.Random(65279)
xy=A([0.,0.,1.])
materials={}
seats={}
pivots={}
stage="Bough"
pivot=A([0.,0.,0.])
def ray(a):
    return A([cos(a),sin(a),0])
def band(name,pts,paint,smooth=False):
    """Tapered ribbon on an arched surface with chamfer and ridge."""
    route=tesselate(pts,4) if smooth else A(pts)
    P=[]; C=[]; F=[]
    for i,(*p,w) in enumerate(route):
        side=unit(np.cross(xy,route[min(i+1,len(route)-1),:3]-route[max(i-1,0),:3]))
        for j,(s,d,tint) in enumerate(((-1,0,.32),(-.74,.22,.85),(.36,.44,1),(.85,.21,.76),(1,0,.31))):
            P.append(pivot+A(p)+side*(w*s)+xy*w*d)
            k=i/(len(route)-1)*(len(paint)-1)
            lo=min(len(paint)-2,int(k)); t=k-lo
            C.append(towards(rgb(paint[lo]),rgb(paint[lo+1]),t)*tint)
            if i and j:
                b=len(P)-1;quad(F,b-6,b-1,b,b-5)
    art.add(stage,name,P,F,C,False)
def cab(name,p,rx,ry,z,tone,sides=4,spin=0):
    """Double-cut inset, centred on its back rim."""
    P=[];C=[];F=[]
    for i in range(sides):
        v=ray(tau*i/sides+spin)*A([rx,ry,1])
        P.append(pivot+p+v)
        C.append(rgb(tone)*(.54+.29*sin(4.7*i+.87)))
        F.extend([(i,(i+1)%sides,sides),((i+1)%sides,i,sides+1)])
    P.extend((pivot+p+xy*z,pivot+p-xy*z*.56))
    C.extend((rgb(tone)*1.25,rgb(tone)*.31))
    art.add(stage,name,P,F,C,False)
marks=[
    # Resonance I: the arrowhead and a tempered shield.
    ("Edge",[
        [(0,-.349,.063),(0,-.083,.113),(0,.212,.064),(0,.365,.002)],
        [(-.284,.03,.004),(-.126,.196,.058),(0,.405,.008),(.132,.185,.054),(.291,.03,.006)],
        [(-.237,-.096,.006),(0,-.218,.056),(.238,-.096,.008)]]),
    ("Ward",[
        [(0,-.373,.008),(-.238,-.126,.063),(-.291,.173,.043),(0,.328,.017),(.293,.178,.043),(.225,-.139,.061),(0,-.373,.008)],
        [(0,-.219,.004),(0,.062,.105),(0,.239,.01)]]),
    ("Pulse",[
        [(-.309,-.041,.006),(-.127,.211,.085),(.141,.293,.018)],
        [(-.194,-.209,.011),(.033,.061,.095),(.304,.13,.007)],
        [(-.032,-.363,.009),(.168,-.16,.071),(.313,-.1,.008)]]),
    ("Well",[
        [(-.372,-.015,.009),(-.221,-.241,.064),(0,-.32,.031),(.225,-.242,.064),(.372,-.015,.009)],
        [(-.03,-.21,.008),(-.197,.077,.064),(0,.392,.012),(.191,.06,.062),(-.03,-.21,.008)],
        [(0,-.114,.011),(0,.041,.068),(0,.207,.007)]]),
    ("Thirst",[
        [(.036,.4,.005),(-.119,.174,.064),(-.263,-.08,.062),(-.18,-.279,.049),(.036,-.34,.009)],
        [(.063,.266,.008),(.246,-.059,.063),(.164,-.28,.062),(.036,-.34,.008)],
        [(.006,.176,.01),(-.083,-.081,.061),(.07,-.2,.055),(.090,.017,.01)]]),
    ("Spirit",[
        [(0,.383,.01),(-.274,.027,.077),(0,-.361,.01),(.274,.027,.077),(0,.383,.01)],
        [(-.367,.06,.01),(0,-.106,.054),(.367,.059,.009)],
        [(0,-.03,.026),(0,.135,.077),(0,.227,.005)]]),
    ("Cadence",[
        [(-.273,.312,.007),(0,.27,.055),(.287,.312,.007)],
        [(-.27,-.314,.007),(0,-.267,.055),(.287,-.314,.007)],
        [(-.215,.264,.039),(.007,.009,.071),(.221,-.255,.008)],
        [(.212,.267,.042),(.038,.088,.034)],
        [(-.221,-.267,.016),(-.061,-.054,.05)]]),
    ("Sever",[
        [(-.233,-.317,.009),(.072,.009,.076),(.31,.345,.015)],
        [(-.314,-.095,.019),(-.123,.192,.069),(.163,.358,.006)],
        [(.32,.058,.019),(.139,-.201,.067),(-.121,-.36,.006)]]),
    ("Mirror",[
        [(-.018,.371,.008),(-.25,.182,.026),(-.277,-.032,.073),(-.174,-.237,.036),(-.02,-.331,.007)],
        [(.014,.371,.008),(.248,.18,.026),(.277,-.03,.073),(.18,-.236,.036),(.024,-.332,.007)],
        [(0,.259,.006),(0,.017,.087),(0,-.264,.006)]]),
    ("Tempest",[
        [(.12,.401,.008),(-.163,-.001,.1),(.091,.027,.063),(-.115,-.38,.009)],
        [(-.319,-.079,.004),(-.247,.15,.051),(-.073,.293,.012)],
        [(.303,.1,.009),(.237,-.143,.053),(.046,-.307,.009)]]),
    ("Sovereign",[
        [(-.382,.159,.008),(-.25,-.183,.074),(0,-.111,.048),(.25,-.183,.074),(.379,.16,.01)],
        [(-.353,.15,.01),(-.103,.048,.045),(0,.378,.009),(.107,.048,.045),(.351,.151,.009)],
        [(-.24,-.284,.01),(0,-.232,.057),(.241,-.284,.009)]]),
    ("Sanctum",[
        [(-.337,.011,.013),(-.13,.098,.06),(0,.4,.011),(.122,.101,.059),(.337,.011,.01)],
        [(-.361,.251,.008),(-.254,-.069,.044),(-.144,-.259,.064),(0,-.38,.01),(.148,-.255,.064),(.256,-.069,.044),(.363,.252,.008)],
        [(0,.151,.004),(0,-.017,.097),(0,-.192,.004)]]),
    # Unique innate signs. These live on the lower bench in the source.
    ("Wheel",[
        [(0,.36,.065),(-.33,.047,.046),(-.12,-.264,.035),(.179,-.215,.041),(.216,.052,.059),(.059,.129,.054),(-.077,.009,.009)],
        [(.355,.27,.012),(.328,.008,.062),(.22,-.315,.008)]]),
    ("Memory",[
        [(-.294,.014,.017),(0,.251,.079),(.321,.01,.015),(0,-.187,.08),(-.294,.014,.017)],
        [(0,.379,.008),(0,.035,.063),(0,-.38,.008)]]),
    ("Counter",[
        [(-.31,-.27,.011),(-.023,-.01,.066),(-.313,.291,.007)],
        [(.296,.282,.008),(.084,-.016,.071),(.302,-.287,.008)],
        [(-.327,-.02,.022),(.018,-.015,.038),(.333,-.011,.019)]]),
    ("Awaken",[
        [(0,.38,.01),(-.258,.002,.071),(0,-.38,.01),(.252,.001,.071),(0,.38,.01)],
        [(-.346,.279,.01),(-.1,.147,.05),(.002,-.09,.043),(.118,.139,.049),(.348,.273,.008)]]),
    ("Astral",[
        [(.076,.398,.006),(-.246,.173,.061),(-.267,-.111,.086),(-.037,-.312,.064),(.327,-.163,.006)],
        [(.095,.297,.008),(.086,.048,.087),(.12,-.113,.009)],
        [(-.095,.067,.008),(.06,.046,.057),(.292,.086,.009)]]),
    ("Stronghold",[
        [(-.386,.184,.01),(-.175,.124,.092),(0,-.338,.014),(.17,.124,.092),(.386,.185,.01)],
        [(0,-.057,.011),(0,.206,.081),(0,.38,.012)]]),
    ("Guard",[
        [(-.265,.215,.01),(-.309,-.064,.084),(-.112,-.311,.018),(.148,-.26,.069),(.291,-.089,.01)],
        [(.255,-.15,.011),(.309,.114,.064),(.062,.296,.045),(-.236,.177,.012)],
        [(0,.191,.009),(0,.005,.064),(0,-.152,.008)]]),
    ("Skin",[
        [(-.279,.142,.017),(0,.346,.067),(.288,.142,.017)],
        [(-.329,.005,.009),(0,.103,.057),(.33,.004,.009)],
        [(-.287,-.129,.009),(0,-.294,.074),(.287,-.129,.009)]])
]
# Identical coordinates in the atelier and the client. A single uniform scale
# preserves each engraving while the bough and its roots span the aspect ratio.
terrain=[
    ((-1.42,-2.16),(1.21,-2.18)),
    ((-3.63,-1.59),(3.45,-1.62)),
    ((-5.06,.105),(5.09,.203)),
    ((-1.62,-.04),(1.71,.011)),
    ((-3.62,1.63),(3.74,1.72)),
    ((-1.1,2.126),(1.21,2.273)),
]
tiers=[1,1,2,2,3,3,4,4,5,5,6,6,2,2,4,4,2,2,2,4]
def mount(k,tag,strokes):
    global pivot,stage
    stage=tag
    alt=k>=12
    t=tiers[k]
    pos=terrain[k//2][k%2] if not alt else (-6.7+1.904*(k-12),-6.)
    pivot=A([pos[0],pos[1],0.])
    materials[tag]=("Neon",False,0,1)
    pivots[tag]=pivot
    if not alt:seats[tag]=pivot
    cool=k%2==1
    fire='ffc380' if not cool else '81eaff'
    silver='ffe8bc' if not cool else 'c3efff'
    seam='dba05c' if not cool else '8eb5dc'
    dusk='642c31' if not cool else '323158'
    steel='684448' if not cool else '255378'
    jewel='80425d' if not cool else '293e92'
    deep='1c0c25' if not cool else '0e112d'
    # Layered silhouette. A convex opal backing held by stepped metal leaves.
    N=32
    P=[];C=[];F=[]
    for j,(r,z,hue) in enumerate(((.13,-.199,dusk),(.478,-.142,steel),(.54,-.061,deep),
                 (.558,-.026,seam),(.566,-.006,'523b52'),(.553,.016,silver),(.531,.042,seam),
                 (.521,.064,steel),(.493,.077,'31233f'),(.481,.068,jewel),
                 (.426,.097,deep),(.319,.127,'171431'),(.124,.139,deep))):
        for i in range(N):
            a=tau*i/N
            lobes=1+(.031+.007*t)*cos(4*a+.015*t)+.019*sin(8*a+.316*t)
            radius=lobes*r
            q=pivot+ray(a)*radius*A([1,1.016,1])+xy*(z+.006*sin(6*a-k))
            s=(.46+.33*sin(2*a+.162*t)+.236*cos(a*5+.59*t)) if j in (3,5,6,7) else .77+.12*cos(3*a+1.59*k)
            P.append(q);C.append(rgb(hue)*max(.23,s))
            if j:
                b=N*j+i;c=N*j+(i+1)%N
                quad(F,b-N,c-N,c,b)
    for i in range(1,N-1):
        a=len(P)-N
        F.extend([(0,i+1,i),(a,a+i,a+i+1)])
    art.add(stage,'Star enamel',P,F,C,False)
    # Tilt each fillet so it catches the light at a different angle.
    for sign in (-1,1):
        for ix in range(2):
            a0=(-pi*.328 if ix==0 else -.24)+.037*t
            a1=(.198 if ix==0 else pi*.361)+.012*t
            pts=[]
            for j in range(15):
                f=j/14
                a=a0+(a1-a0)*f
                q=ray(a)*A([sign,1,1])*(.604+ix*.028+.041*cos(5.1*a+t))+xy*(.026+.066*cos(6*a+t*1.14))
                pts.append([*q,.004+.027*sin(f*pi)**.7])
            band('Broken halo',pts,[steel,fire,steel,deep] if ix else [dusk,silver,steel])
        # Tapered carved wing. Short arrow and longer barb have different roots.
        for j in range(1+int(t>=3)):
            lift=.22-.043*t+j*.165
            path=[(.478,-.223,.012,.014),(.526,-.126,.04,.046),(.615,.021+.108*j,.067,.056-.017*j),
                  (.763-.074*j,lift,.09,.003)]
            band('Aurora pin',[(x*sign,y,z+j*.036,w) for x,y,z,w in path],[deep,seam,silver,steel],True)
        col=fire if sign<0 else silver
        end=.711+.032*t
        cab('Beryl finial',A([0,sign*.59,.055]),.107,end-.51,.107,col,4)
        cab('Barb',A([.041*sign,sign*.593,.127]),.026,.082,.043,'f5ffff',4)
        for j in range(5):
            angle=sign*(.483+j*.162)+pi*(k%2)
            loc=ray(angle)*(.545+.043*cos(4*angle))+.064*xy
            cab("Beaded azimuth",loc,.0118,.0118,.016,silver,5)
    # On a narrow display the motif still occupies about half the silhouette.
    for i,path in enumerate(strokes):
        band('Intaglio',[(x*1.042,y*1.042,.157+i*.012,w*1.12) for x,y,w in path],
            [fire,'ffffff','fffded',silver])
    # Small north and south prongs on the final pair.
    if t>=5:
        for i in (-1,1):
            band('Crown prong',[(i*.357,.414,.061,.021),(i*.249,.619,.11,.041),
                (i*.148,.677,.13,.027),(i*.104,.781,.142,.004)],[steel,silver,fire],True)
for k,(tag,strokes) in enumerate(marks):mount(k,tag,strokes)

from stellar_bark import graft
rest=graft(art,terrain,materials,pivots)
from relief_clearance import separate
separate(art,set(rest)|{'Bough'},guard=.00175,limit=.0135)
art.export(materials,[
    ('Sky',(.0,0,9.3),(0,0,0),47),
    ('Whorl',(-.717,.313,2.36),(.056,.2,-.26),49),
    ('Carving',(3.773,.63,1.45),(2.85,-.563,-.554),39),
    ('Angle',(5.14,1.168,1.13),(-.74,-.08,-.637),48),
    ('Arrow',(-1.29,-1.91,2.52),(-1.42,-2.16,0),42),
    ('Astral',(1.06,-6.14,2.54),(.916,-6,0),42),
    ('Gleam',(1.87,2.43,2.42),(1.21,2.273,0),43)],
    [((-2,5,6),(163,224,255),3.12,8),((4,-3,3),(225,196,156),1.69,7)])
lines=['-- Pivots in the Blender source and the actual pairs. See tools/art/sky_talismans.py',
       'local v=Vector3.new','return {','    Origins={']
for name,p in pivots.items():lines.append('        %s=v(%.4f,%.4f,%.4f),'%(name,*p))
lines+=['    },','    Grafts={']
for name,(p,length,index) in rest.items():
    lines.append('        %s={base=v(%.6f,%.6f,%.6f),length=%.7f,id=%d},'%(name,*p,length,index))
lines+=['    },','    Branches={']
ids=list(seats.keys())
for i in range(0,len(ids),2):lines.append('        {"%s","%s"},'%(ids[i],ids[i+1]))
lines.extend(['    },','}'])
(CLIENT/'GlyphSeatsData.luau').write_text('\n'.join(lines)+'\n',encoding='utf-8')