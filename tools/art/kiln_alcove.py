"""Foundry's pouring room. Adjacent to the smith, separate from the mine.

One stud here is one exported unit, up is +Y, viewer at +Z. The form,
trunnions, cups and converter are in crucible.py. Only the set is built here.
"""
from math import cos, sin, sqrt, pi
from atmosphere_kit import A, UP, rgb, unit, quad, polar, tau
from relief_craft import Craft, X, Z, upright, plane, pinned

S,I,B,W,F = ('HearthStone','HearthIron','HearthBrass','HearthOak','HearthCinder')
MATERIALS = {S:('Slate',True,0,0), I:('Metal',True,.032,0),
             B:('Metal',True,.057,0), W:('Wood',True,0,0),
             F:('Neon',False,0,0)}
RUST='834832'
BRASS='b67c44'
GLINT='dfa45b'
CAST='423a3a'
DARK='241f24'
STONES=('363137','312e33','3d3537','4c4141','35333a','474040','3b3638')
FLAG=('4c484a','49464a','545157','48434a','3f434b','594d49')
ASH=('66534a','5d4945','594849','564342','64524e')

def _ashlar(w,name,pos,size,tone,axis=None,wear=.05):
    # Uneven chipped arrises. Dark skirts embed at mortar depth.
    x,h,z=A(size)*.5
    rx=w.u(.62,1.35)*min(.23*x,.28*z,wear)
    rz=w.u(.58,1.15)*min(.17*x,.33*z,wear)
    shape=[(x,z-rz),(x-rx,z),(-x+rx*.77,z),(-x,z-rz*1.16),(-x,-z+rz*.88),
           (-x+rx*.91,-z),(x-rx*1.22,-z),(x,-z+rz)]
    v=1-min(.13,wear*.38/(x+z))
    s=max(.28*h,h-.57*min(rx,rz))
    return w.edge(S,name,pos,shape,[(-h,.98,.46),(s,1,.79),(h,v,.98)],
                  tone,axis or (X,UP,Z),noise=.083)

def _shell(w):
    # Floor runs to the edge of the portrait crop. The front of the runner
    # stops at +2.6. Deep stones under it deliberately lack shiny trim.
    _ashlar(w,'Dark grout',(0,-.18,.54),(21,.34,12),'272429')
    for j in range(10):
        z=-3.51+j*.919
        l=-7.55-w.u(.18,.91)
        while l<7.4:
            width=w.u(1.13,2.38)
            p=A([l+width*.5,w.u(-.123,-.107),z])
            _ashlar(w,'Dressed flagstone',p,(width-.012,.311,.906),
                    w.r.choice(FLAG),wear=.104)
            l+=width
    for side in (-1,1):
        for j in range(9):
            y=.328+j*.682
            for k in range(4):
                x=side*(2.667+1.39*k-.292*(j%2))
                _ashlar(w,'Soot-blackened bond',(x,y,w.u(-3.78,-3.695)),
                        (1.375,.52,.673),w.r.choice(STONES),upright(),.09)
        _ashlar(w,'Cinder backing',(side*4.86,2.87,-4.18),(6.3,6.65,.53),DARK)
        for k in range(5):
            _ashlar(w,'Side buttress',(side*6.32,2.96,2.35*k-3.74),
                    (.83,6.65,2.34),w.r.choice(STONES),wear=.095)
        for x,z in [(1.794,-3.27),(4.78,-2.85)]:
            p=A([side*x,0,z])
            for i,(y,h,wd,sz) in enumerate([(.195,.48,.86,.96),(.54,.235,.71,.83),
                             (2.264,3.26,.548,.62),(4.03,.28,.66,.68),(4.55,.83,.525,.63)]):
                _ashlar(w,'Cut pier',p+UP*y,(wd,h,sz),w.r.choice(STONES),wear=.078)
            for k in [-1,1]:
                w.rod(S,'Rounded pilaster',p+UP*.68+Z*.263+X*k*.187,
                      p+UP*3.94+Z*.263+X*k*.187,.098,'4d4443',n=9)
            for y in (.63,1.18,3.62):
                w.block(I,'Pier band',p+UP*y,(.63,.153,.765),'59453d',ch=.22)
                for k in [-1,1]:
                    w.nail(B,p+UP*y+Z*.385+X*k*.19,Z,.039,BRASS)
    # Fragments caught in eroded joints, placed mostly outside the crucible.
    for j in range(39):
        side=w.r.choice((-1,1));x=side*w.u(2.4,4.2);z=w.u(-2.39,2.41)
        scale=w.u(.02,.076)
        w.art.lump(S,'Scale and clinkers',(x,.057,z),(scale*1.47,scale*.46,scale),
                   w.r.choice(ASH),w.r,.22,5,bands=((-1,.56),(.34,1),(1,.51)))

def _firebox(w):
    center=A([0,1.735,-3.01])
    def point(a,r,d=0):
        return center+A([cos(a)*r,sin(a)*r*1.036,d])
    _ashlar(w,'Mortar and dry stack',(0,2.39,-4.186),(4.22,5.1,.51),'1c1517')
    _ashlar(w,'Closed lintel',(0,4.42,-3.724),(4.29,1.87,.52),'352d2e')
    _ashlar(w,'Coke platform',(0,.417,-3.39),(3.4,.85,1.14),'584345')
    for y,h,wd in [(.93,.22,3.71),(1.12,.148,3.42)]:
        _ashlar(w,'Fire ledge',(0,y,-3.12),(wd,h,1.16),'4d4244')
    # The cast-iron arches are segmented keystones with a second recess.
    for j in range(17):
        a,b=j*pi/17+.002,(j+1)*pi/17-.002
        mid=(a+b)*.5
        keystone=j==8
        outer,inner=(2.18,1.21) if keystone else (2.028+w.u(-.014,.016),1.39)
        bounds=[(inner,a),(inner,b),(outer,b),(outer,a)]
        local=point(mid,(outer+inner)*.5)
        # Right-handed upright basis is (X,+Z,-Y).
        loop=[(p[0]-local[0],local[1]-p[1]) for r,t in bounds for p in (point(t,r),)]
        nose=.238 if keystone else w.u(.064,.102)
        w.edge(S,'Voussoir',local,loop,[(-.64,.976,.39),(-.06,.998,.72),
               (nose,1,.93),(nose+.031,.905,1.13)],w.r.choice(ASH),upright(),noise=.076)
        if j in (0,1,15,16):continue
        p=point(mid,1.655,nose+.032)
        if keystone:
            for depth,tone,scale in [(.003,DARK,1),(.021,GLINT,.89),(.043,CAST,.69),(.062,BRASS,.44)]:
                w.edge(B,'Hallmark of the bellows',p+Z*depth,[(.136*scale,0),(0,.247*scale),
                    (-.136*scale,0),(0,-.247*scale)],[(-.01,1,.44),(.018,.83,1.24)],tone,upright())
        else:
            for side in [-1,1]:
                w.line(B,'Chiselled sunburst',[point(mid+side*.046,1.777,nose+.029),
                       point(mid,1.638,nose+.03),point(mid+side*.03,1.558,nose+.03)],
                       [.005,.018,.004],BRASS,5)
    for r,depth,width,tone in [(1.342,-.11,.079,'382d2e'),(1.37,-.056,.027,'a87348'),
            (1.949,.12,.028,'885232'),(1.996,.106,.043,'473433')]:
        path=[point(i*pi/42,r,depth) for i in range(43)]
        w.line(I if width>.04 else B,'Arch moulding',path,width,tone,6)
    # Glowing chamber lining with a radial fall-off and a light band of coals.
    p=[];t=[];f=[]
    for i in range(14):
        x=(i/13-.5)*2.77
        h=1.735+sqrt(max(.02,1.37**2-x*x))
        for j in range(7):
            y=1.21+(h-1.21)*j/6
            flame=(1-.48*abs(x/1.39))*(1-.83*(j/6)**1.39)
            warm=rgb('f86219')*flame+rgb('290d06')
            p.append((x,y,-3.72+.036*sin(x*3)))
            t.append(warm*w.u(.78,1.04))
            if i and j:
                a=i*7+j;quad(f,a-8,a-1,a,a-7)
    n=len(p)
    p+=list(A(p)-Z*.08)
    t+=list(A(t)*.32)
    f+=list((c+n,b+n,a+n) for a,b,c in f)
    rim=list(range(0,n-7,7))+list(range(n-7,n-1))+list(range(n-1,6,-7))+list(range(6,0,-1))
    for a,b in zip(rim,rim[1:]+rim[:1]):quad(f,b,a,a+n,b+n)
    w.art.add(F,'Incandescent lining',p,f,t)
    for j in range(42):
        x=w.u(-1.3,1.3);s=w.u(.081,.185);d=w.u(-3.58,-3.14)
        y=w.u(1.171,1.44)+.12*sin(2*x)
        w.art.lump(F if j%3 else S,'Anthracite',(x,y,d),(s,s*.75,s*.82),
                   w.r.choice(('ff7f1a','ffca61','df4611')) if j%3 else '481e10',w.r,n=5)
    for j in range(-6,7):
        x=j*.207
        high=1.72+sqrt(max(.08,1.396**2-x*x))*1.031
        w.rod(I,'Twisted grate',(x,1.18,-3.04),(x,high,-3.04),.054,CAST,n=7)
        w.lathe(B,'Brass grate shoulder',(x,high-.225,-3.04),
                [(-.073,.05,.79),(-.058,.084,1.17),(.011,.074,.92),(.12,.046,.64)],BRASS,7)
        if j%2==0:
            w.nail(B,A([x,1.602,-2.938]),Z,.04,GLINT)
    for y in (1.283,1.602,2.186):
        w.block(I,'Grille strap',(0,y,-3.0),(2.72,.109,.126),'533632')
    for side in (-1,1):
        for k in range(4):
            p=A([side*(2.35+.44*k),0,-3.085])
            _ashlar(w,'Footing of furnace',p+UP*.236,(.434,.446,.66),w.r.choice(STONES))

def _rack(w):
    # A mobile rack for the two-handed ladle, tongs, poker and slag skimmer.
    x,z=-3.48,-1.16
    for side in (-1,1):
        p=A([x+side*.832,0,z])
        _ashlar(w,'Rack socket',p+UP*.19,(.395,.35,.72),'564b46')
        w.block(W,'Scorched rack upright',p+UP*1.592,(.171,2.77,.23),'65402b')
        for y in (.383,1.832,2.598):
            w.block(I,'Stave collar',p+UP*y,(.212,.139,.283),'654838')
            w.nail(B,p+UP*y+Z*.137,Z,.038,GLINT)
    for y in (.559,1.86,2.67):
        w.block(W,'Rack rail',(x,y,z-.087),(1.72,.143,.174),'583321')
    for j in range(5):
        h=[2.666,1.876,2.666,1.876,2.666][j]
        xx=x+(j-2)*.318
        p=A([xx,h,z+.152])
        w.rod(B,'Ladle hook',p-Z*.183,p+Z*.104,.038,'ae7346',.026,7)
        w.loop(I,'Suspension eye',p-UP*.072,(.065,.098),.019,'99908a',14,5,upright())
        q=p-UP*.145
        d=A([.044*cos(j*3),-1,.073])
        length=h-(.866 if j%2==0 else .531)
        a=q+d*length
        w.rod(I,'Tool handle',q,a,.037,'827976',.028,9)
        w.rod(W,'Handle sleeve',q+d*.105,q+d*.465,.053,'915739',n=9)
        for t in (.072,.46):
            w.rod(B,'Ferrule',q+d*t,q+d*(t+.056),.061,'dfa667',n=9)
        if j==0 or j==3:
            # Rolled lips and blackened hollow cups swept along the tool axis.
            n=unit(A([-.16,.52,1]))
            rad=.149 if j==0 else .124
            a-=UP*.064
            w.lathe(I,'Dross ladle',a,[(-.097,.058,.7),(-.019,rad*.92,.84),
                    (.074,rad,1.22),(.077,rad*.91,1.33),(.04,rad*.85,.76),
                    (-.023,rad*.66,.55),(-.056,.035,.43)],'826862',14,axes=pinned(n))
        elif j==1:
            w.line(I,'Hooked fire iron',[a+.09*UP,a,a-UP*.17+X*.021,a-UP*.177+X*.089,
                    a-UP*.116+X*.112],[.032,.034,.046,.023,.005],'94877b',7)
        elif j==2:
            for k in (-1,1):
                w.line(I,'Tong jaws',[q+d*.54,a+UP*.48+k*X*.061,a+UP*.36+k*X*.062,a+UP*.108,
                       a+k*X*.094,a-.183*UP+k*X*.076],[.025,.022,.023,.034,.039,.028],'887a71',7)
            w.nail(B,a+UP*.11+Z*.024,Z,.046,GLINT)
        else:
            w.edge(I,'Chisel',a,[(.112,.02),(-.112,.02),(-.112,-.02),(.112,-.02)],
                   [(-.241,1,.96),(-.206,.96,1.27),(-.109,.75,.93),(.037,.21,.78)],'a6a4ab')
    # A pair of reserved anchor chains tucked behind the tools.
    for i,xx in enumerate((-2.56,-4.29)):
        p=A([xx,2.945,-1.506])
        w.chain(I,p,10,.123,'835f42',lean=.08)
        w.loop(B,'Chain ring',p-UP*.092,.122,.025,'bd874f',14,5,upright())
        w.rod(I,'Chain bolt',p-UP*.173-Z*1.97,p-UP*.173+Z*.085,.042,CAST,n=7)

def _bench(w):
    # Dovetailed casting bench. Each plate has a slightly different pack of
    # sand, spare blanks, and the smith’s gauge.
    p=A([3.44,0,-.726])
    for s in (-1,1):
        for d in (-1,1):
            q=p+X*(s*.881)+Z*d*.431
            w.block(W,'Table leg',q+UP*.56,(.205,1.058,.214),'653728')
            for h in (.137,.866):
                w.block(I,'Iron foot',q+UP*h,(.236,.139,.255),'504445')
                w.nail(B,q+UP*h+Z*.123,Z,.033,BRASS)
        w.block(W,'Table brace',p+Z*s*.434+UP*.787,(1.86,.132,.136),'8a5836')
    _ashlar(w,'Millstone worktop',p+UP*1.056,(2.21,.244,1.24),'675452',wear=.128)
    for s in (-1,1):
        w.block(B,'Clamp',p+X*s*.956+UP*1.068,(.085,.25,1.275),'7f482d')
        w.nail(B,p+X*s*.956+UP*1.081+Z*.635,Z,.031,GLINT)
    for k in range(3):
        for j in range(3-k):
            q=p+X*(-.717+.238*j+.119*k)+UP*(1.274+.184*k)+Z*.13
            loop=[(-.119,-.265),(.119,-.265),(.119,.265),(-.119,.265)]
            w.edge(B,'Refined billet',q,loop,[(-.096,.915,.52),(-.066,.987,.88),(.066,.84,1.08),(.092,.71,1.3)],
                   w.r.choice(['b0643d','9f502c','ba7044','965737','b97956']),plane(.09))
            w.nail(B,q+Z*.238,Z,.032,'db9461')
    # Different shaped sand moulds with recessed channels.
    for i in range(2):
        q=p+X*(.219+i*.387)+UP*1.218
        w.block(I,'Casting tray',q,(.344,.097,.832),'423534')
        for side in (-1,1):
            w.block(I,'Mould cheek',q+X*.144*side+UP*.064,(.054,.116,.823),'887875')
            w.block(I,'Mould foot',q+Z*.39*side+UP*.063,(.252,.113,.054),'80503d')
        w.rod(B,'Gauge',q+UP*.049+Z*.326,q+UP*.049-Z*.31,.018,'815030',n=6)
    # Bellows and the copper tuyere behind the casting bench.
    q=A([3.377,2.127,-2.36])
    shape=[(-.71,-.205),(-.382,-.496),(.31,-.571),(.634,-.38),(.839,-.191),(.877,.133),
            (.484,.457),(.16,.565),(-.57,.412),(-1.04,.133),(-1.04,-.083)]
    for h in (-.351,.351):
        w.edge(W,'Carved bellows plate',q+UP*h,shape,[(-.081,.94,.6),(-.042,1,.9),(.048,1,.97),(.079,.93,1.17)],'845338')
        w.block(W,'Handle',q+UP*h+X*.965,(.937,.137,.129),'a67349')
        w.rod(B,'Leather grip',q+UP*h+X*1.174,q+UP*h+X*1.427,.093,'664a39',n=10)
        for s in (-.052,.052):
            w.rod(B,'Grip collar',q+UP*h+X*(1.305+s),q+UP*h+X*(1.325+s),.096,'b6824d')
    for j in range(4):
        h=-.229+j*.151
        w.edge(I,'Bellows leather fold',q+UP*h,shape,[(-.091,.867,.45),(-.014,1,.87),(.011,1,.93),(.093,.879,.63)],
               w.r.choice(['47201b','622f23','4f2524']),smooth=True)
    for d in [-.31,.46]:
        xoff=.43 if d<0 else .45
        w.block(B,'Bellows tie',q+X*d+Z*xoff,(.076,.906,.104),'a57846')
        for k in [-1,1]:
            w.nail(B,q+X*d+UP*k*.354+Z*(xoff+.055),Z,.031,GLINT)
    w.line(B,'Tuyere',[q-X*.815,q-X*1.19,q-X*1.376-Z*.089,
             A([1.727,1.844,-2.729]),A([1.392,1.645,-3.008])],
           [.168,.152,.126,.089,.059],'905333',12)
    for d in (-.49,.47):
        w.block(I,'Bellows mounting',q+UP*(-.46)+X*d+Z*(-.55),(.12,.19,1.928),'544341')


def _stores(w):
    # Oak tub of discarded sprues, dark sand and a skimming rake. All of the
    # stave, hoop and clinch geometry remains separate from the contents.
    p=A([-3.39,.003,.823])
    w.lathe(W,'Quench tub',p,[(.043,.386,.34),(.18,.482,.48),
            (.68,.51,.51),(.873,.468,.58),(.884,.413,.59),(.69,.379,.32)],'6c4938',20,.022)
    for j in range(18):
        t=tau*j/18
        side=polar(t)
        h=w.u(.881,.931)
        q=p+side*.497
        w.edge(W,'Soot-stained stave',q,[(-.037,-.085),(.037,-.085),(.037,.085),(-.037,.085)],
               [(.062,.735,.46),(.15,.927,.65),(.427,1,.87),(.75,.959,.84),(h,.866,1.14)],
               w.r.choice(['7c4731','986445','5e3d2c','6d4934']),plane(t))
        w.nail(I,q+UP*.713+side*.058,side,.024,'b18b6c')
    for y in (.22,.716):
        w.lathe(I,'Riveted quench hoop',p,[(y-.062,.537,.62),(y-.048,.55,1.04),
                (y+.039,.55,.88),(y+.059,.533,1.29)],'5b5150',22)
    w.lathe(S,'Casting sand',p,[(.718,.393,.47),(.85,.441,.78),(.896,.212,.89)],'8e7359',18,.023)
    for j in range(12):
        t=tau*j/12
        q=p+UP*.811+polar(t)*w.u(.06,.388)
        d=unit(UP+polar(t)*w.u(.1,.55))
        w.rod(B if j%3==0 else I,'Punched slug',q,q+d*w.u(.124,.294),
              w.u(.024,.068),w.r.choice(['7b5036','4b3932','a57950','312e31']),n=7)
    handle=p+UP*.867-X*.161
    d=unit(UP-.27*X-.2*Z)
    w.rod(W,'Skimmer handle',handle-.16*d,handle+d*1.105,.043,'946b46',n=9)
    for t in (0,.051,.741,.974):
        w.rod(B,'Handle binding',handle+t*d,handle+(t+.034)*d,.052,BRASS)
    w.loop(I,'Skimmer hanger',handle+d*1.17,(.067,.089),.015,'87746b',16,5,upright(.29))
    # A bronze coil wound around the smith's drift. Two lifting loops make it
    # legible across the room, whilst the hollow centre deliberately stays dark.
    q=A([3.316,.062,1.124])
    for j in range(4):
        w.loop(B,'Annealed stock',q+UP*(j*.086+.047),(w.u(.388,.415),w.u(.327,.357)),
               .053,w.r.choice(['bd723e','73432d','a56641','835039']),24,6)
    for side in (-1,1):
        w.block(I,'Bundle strap',q+UP*.171+X*side*.391,(.175,.406,.127),'524137')
        w.nail(B,q+UP*.393+X*side*.385,UP,.036,'c69557')
    for j in range(2):
        a=q+X*.38+UP*.129
        w.rod(I,'Fired swage',a+X*(.15*j)-Z*.115,a+X*(.15*j)+UP*.538-Z*.29,
              .07,'695956',.035,n=9)
    # Poured runnels caught in cracks. Smooth but muted so the bath stays
    # the brightest form in both bright and reduced-light viewing modes.
    for j in range(43):
        side=w.r.choice((-1,1))
        x=w.u(1.81,3.8)*side
        z=w.u(-.06,2.351)
        if abs(x)>2.94 and z<1.6:continue
        s=w.u(.012,.077)
        w.art.lump(I,'Cooled scale',(x,.052,z),(s,.023,s*w.u(.42,1.7)),
            w.r.choice(['634838','8e7958','40353a','2c2d35']),w.r,.047,6,smooth=True)

def _doorwork(w):
    for side in (-1,1):
        p=A([side*1.793,2.416,-2.897])
        # Each pier carries an openwork bronze tongue recessed between ribs.
        for j in (-1,1):
            w.line(B,'Gothic fillet',[p+Y*UP+j*X*b for Y,b in
                    [(-1.095,0),(-.77,.091),(-.33,.092),(0,.037),(.37,.121),(.77,.096),(1.073,0)]],
                    [.021,.015,.017,.024,.016,.018,.02],BRASS,6)
        for t in (-.72,0,.72):
            w.nail(B,p+UP*t,Z,.036,'d6974e')
        for d in (-1,1):
            w.line(B,'Cast scroll',[p+UP*.795,p+X*d*.148+UP*.682,p+X*d*.182+UP*.504,
                    p+X*d*.149+UP*.394,p+X*d*.092+UP*.457],
                   [.008,.022,.021,.015,.007],BRASS,6)
        # Withdrawable latch on either side of the wrought grate.
        q=A([side*1.213,1.854,-2.888])
        w.rod(I,'Latch bolt',q-X*.316,q+X*.316,.058,'71635d',n=10)
        for j in (-1,1):
            w.block(B,'Bolt mounting',q+X*.171*j,(.095,.24,.209),'905e39')
        w.loop(B,'Latch handle',q-UP*.109+Z*.102,(.086,.146),.019,'ba8c59',20,6,upright())
        w.rod(I,'Pull pin',q,q+Z*.144,.042,'6d625a')
        # Sliding tapered pressure conduits, fixed behind the side work areas.
        x=side*4.366
        for off in (0,.146):
            t=x+off*side
            w.line(I,'Retired vent piping',[(t,.31,-2.803),(t,1.267,-2.803),
                    (t,2.646,-2.803),(t,2.9,-2.896),(t,3.107,-3.15),(t,3.502,-3.23),
                    (t,4.866,-3.231)],.059,'665352',8)
            for y in (1.405,2.445):
                w.lathe(B,'Pressure seal',(t,y,-2.803),
                        [(-.048,.062,.64),(-.035,.092,.89),(.032,.092,1.09),(.052,.065,.71)],BRASS,9)

def build(art):
    w=Craft(art,79913)
    _shell(w)
    _firebox(w)
    _rack(w)
    _bench(w)
    _stores(w)
    _doorwork(w)
    return MATERIALS.copy()

