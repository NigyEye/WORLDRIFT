"""Hand-dressed lower adit for both the assay and extraction cameras.

Stud units, Y up. bolt heads, cut stone, switch rails and lift remain individual
Blender objects. Only the established static material batches are exported.
"""
from math import cos, sin, tau
import random
import numpy as np
from atmosphere_kit import A, UP, rgb, polar, unit
from relief_craft import Craft, X, Z, upright, pinned

IRON, OAK, SHALE = 'Fittings', 'Scaffold', 'Gneiss'


def _wear(art):
    # Re-cut only the rock faces that reach the close camera. Subdivide across
    # shared edges, including the hidden sides, so each slab remains watertight.
    slabs = [o for o in art.objects if o['name'].startswith('Strata at the junction.')]
    for o in slabs:
        c = o['p'].mean(axis=0)
        if abs(c[0]) > 4 or c[1] > 4.9 or c[1] < -.25:
            continue
        p = list(o['p'])
        f = []
        midpoints = {}
        def split(i, j):
            edge = tuple(sorted((i, j)))
            if edge not in midpoints:
                m = (p[i]+p[j])*.5
                x, y, z = m
                # A continuous fold runs through adjoining plates. Individual
                # cleavages shift slightly where that fold is cross-fractured.
                shift = .064*sin(4*x-12*y+5*z)+.045*sin(17*x+2*z)
                v = m+unit(m-c)*shift+UP*.044*cos(7*x+y+5*z)
                midpoints[edge] = len(p)
                p.append(v)
            return midpoints[edge]
        for i,j,k in o['f']:
            a,b,d = split(i,j),split(j,k),split(k,i)
            f.extend(((i,a,d),(a,j,b),(b,k,d),(d,a,b)))
        p = A(p)
        x,y,z = p.T
        s = 1+.17*np.sin(21*y-6*x+.67*np.cos(11*x))+.12*np.sin(8*x+7*y+19*z)
        s *= np.clip(.71+.34*(y-c[1])+.11*(z-c[2]), .32, 1.16)
        ochre = np.maximum(0,np.cos(6*x-8*y+5*z))**3
        o['p'], o['f'] = p, A(f,dtype=int)
        o['c'] = np.clip(np.round(np.outer(s,rgb('4c4a4b'))+
                        np.outer(ochre,[8,2,-4])),0,255).astype('u1')


def _surface(art, prefix, axes):
    # Intersect against exactly the fitted surface after displacement. Return
    # the front-most hit, with no world-size assumptions for nearby buttresses.
    faces = [o['p'][o['f']] for o in art.objects if o['name'].startswith(prefix)]
    if not faces:
        return lambda x,y: None
    t = np.concatenate(faces,axis=0)[:,:,list(axes)]
    a, b, d = t[:,0],t[:,1]-t[:,0],t[:,2]-t[:,0]
    h = b[:,0]*d[:,1]-b[:,1]*d[:,0]
    good = np.abs(h) > 1e-8
    a,b,d,h = a[good],b[good],d[good],h[good]
    def height(x,y):
        dx,dy = x-a[:,0], y-a[:,1]
        l,r = (dx*d[:,1]-dy*d[:,0])/h, (dy*b[:,0]-dx*b[:,1])/h
        mask = (l>=0)&(r>=0)&(l+r<=1)
        if not mask.any():
            return None
        return float(np.max((a[:,2]+l*b[:,2]+r*d[:,2])[mask]))
    return height


def _seams(w, r):
    # Long split courses, darker undersides and embedded iron oxide on the two
    # rock flanks. No mirrored fault pattern or cards suspended above the rock.
    front = _surface(w.art, 'Strata at the junction.', (0,1,2))
    floor = _surface(w.art, 'Bedrock shelf.', (0,2,1))
    u = r.uniform
    for side in (-1,1):
        for j in range(13):
            x0 = side*u(1.7,3.8)
            y0 = u(.4,4.14)
            length = u(.44,1.29)
            shade = r.choice(('645b51','363438','4c5158','6b6159','716054','4f494a'))
            for k in range(4):
                x = x0+side*length*(k-1.42)*.24
                y = y0+(x-x0)*.26+u(-.039,.039)
                z = front(x,y)
                if z is None or z < -3.4:
                    continue
                broad = u(.134,.32)
                thick = u(.042,.119)*(1-.13*k)
                piece = w.art.lump(SHALE,'Ferruginous shale lens',(x,y,z-.042),
                    (broad,thick,u(.095,.186)),shade,r,.18,n=5,crown=.66,strata=.22)
                piece['p'][:,1] += .26*(piece['p'][:,0]-x)
            path = []
            for k in range(9):
                x = x0+side*(k-4)*length*.095
                y = y0+.26*(x-x0)-.083+u(-.02,.019)
                z = front(x,y)
                if z is None or z < -3.4 or (path and abs(path[-1][2]-z)>.18):
                    break
                path.append((x,y,z+.003))
            if len(path)>2:
                w.line(SHALE,'Bedding plane seam',path,[.004]+[.014]*(len(path)-2)+[.004],
                       '221f23',4)
        # Banked, crushed ballast. Clusters hug the sleepers and spill into the
        # channel between rails, leaving the foundry mould clear in front.
        groups = [(u(2.42,3.85),u(-.84,2.38)) for _ in range(8)]
        groups += [(u(.54,2.29),u(1.36,2.62)) for _ in range(4)]
        for x0,z0 in groups:
            for k in range(7):
                x,z = x0+u(-.24,.24),z0+u(-.19,.19)
                if abs(x-3.03)<.093 or abs(x-4.2)<.1 or (x>2.43 and any(
                        abs(z+1.85-.965*j)<.184 for j in range(5))):
                    continue
                y = floor(x*side,z)
                if y is None:
                    continue
                a = u(.026,.096)*(1.26-.093*k)
                color = r.choice(('544e47','37353a','665345','7e7469','44352e','483431'))
                w.art.lump(SHALE,'Coal fines and iron scale',(x*side,y,z),(a,a*.48,a*.74),
                           color,r,.2,5,.65,bands=((-1,.59),(.19,1),(1,.49)),strata=.33)


def _lift(w):
    # Cage behind the transfer wheel, suspended over a dark, timbered incline.
    # A lamp behind the bars gives the viewer a second, deeper pool of light.
    front = -3.82
    for s in (-1,1):
        x = s*1.038
        w.block(OAK,'Lift guide',(x,2.8,front-.16),(.171,5.92,.292),'432f25',wear=.58)
        w.block(IRON,'Polished guide shoe',(x-s*.083,2.8,front),(.056,5.92,.077),'665549')
        for z in (front,front-.95):
            w.block(IRON,'Riveted cage upright',(.824*s,2.47,z),(.102,2.42,.091),'493d35')
        for y in (1.55,3.51):
            w.block(IRON,'Roller carriage',(x-.129*s,y,front+.028),(.255,.125,.139),'4c433c')
            w.nail(IRON,A([x-.107*s,y,front+.095]),Z,.052,'ab8755')
        w.billet(IRON,'Sling',(.71*s,3.65,front-.455),(0,4.27,front-.455),.079,.078,'705a40')
        w.rod(IRON,'Return cable',(.23*s,3.68,front-.46),(.23*s,6.4,front-.46),.018,'74583d',n=5)
        for j in range(5):
            y = 1.42+j*.202
            w.block(OAK,'Split kickboard',(s*.389,y,front),(.754,.192,.088),'674231',wear=.72)
        for x2 in (s*.764,s*.044):
            w.block(IRON,'Door stile',(x2,2.46,front+.043),(.073,2.201,.079),'57463a')
            for h in (1.42,2.26,3.491):
                w.nail(IRON,A([x2,h,front+.09]),Z,.032,'b58a54')
        w.billet(IRON,'Gate cross strap',(.07*s,1.41,front+.075),(.742*s,2.268,front+.075),
                 .05,.081,'654a36')
        for j in range(1,5):
            x2 = s*(.046+j*.142)
            w.rod(IRON,'Cage grille',(x2,2.22,front),(x2,3.58,front),.018,'645040',n=6)
        for j in range(3):
            y = 1.5+j*.83
            w.block(OAK,'Side slat',(s*.821,y,front-.48),(.09,.11,.99),'483227')
    for y in (1.298,3.636):
        w.block(OAK,'Oak landing plate',(0,y,front-.47),(1.786,.14,1.115),'583d2e',wear=.55)
    for y in (1.33,2.299,3.546):
        w.block(IRON,'Cage belt',(0,y,front+.076),(1.69,.084,.057),'8c6a43')
    w.loop(IRON,'Lift eye',(0,4.258,front-.455),.097,.026,'997341',12,5,upright())
    w.rod(IRON,'Lift cable',(0,4.31,front-.455),(0,6.4,front-.455),.043,'765940',n=7)
    w.block(IRON,'Sliding bolt',(0,2.22,front+.108),(.398,.069,.076),'93714c')
    for j in range(7):
        x = .231*(j-3)
        w.block(OAK,'Back of cage',(x,2.45,front-.99),(.218,2.38,.074),'36271f')
    p = A([-.236,2.783,front-.69])
    w.rod(IRON,'Lamp stem',p+UP*.159,p+UP*.83,.018,'89603d',n=5)
    w.lathe('Wick','Signal lamp',p,[(-.208,.058,.34),(-.116,.132,.7),(.119,.112,.92),
             (.205,.064,.34)],'f18336',10)
    for s in (-1,1):
        w.rod(IRON,'Signal shade',p+UP*s*.231,p+UP*s*.154,.062,'815234',.168,10)

def _wheel(w, r):
    # A running rope over the groove and a dead-end strap on the other side.
    # The spindle here is co-axial with the forged wheel in underforge.gallery.
    hub = A([-2.14,3.94,-1.92])
    w.block(OAK,'Bearing timber',hub-Z*.409,(1.59,.289,.315),'543828',wear=.48)
    w.block(IRON,'Axle mounting plate',hub-Z*.225,(.54,.427,.094),'584a3d')
    for s in (-1,1):
        w.billet(IRON,'Cantilever stay',hub+A([s*.63,-.03,-.31]),
                 hub+A([s*.88,-.85,-.68]),.102,.128,'66503b')
    w.loop(IRON,'Bright rubbed rim',hub+Z*.137,.593,.018,'ba8c52',32,5,upright())
    w.loop(IRON,'Brass hub inlay',hub+Z*.142,.132,.013,'bf945c',18,5,upright())
    w.lathe(IRON,'Axle lock nut',hub,[(.166,.074,.45),(.208,.083,1.18),(.247,.062,.77)],
            '8a6341',6,axes=upright())
    for i in range(8):
        t = i*tau/8
        d = X*cos(t)+UP*sin(t)
        w.nail(IRON,hub+d*.582+Z*.146,Z,.031,'876749')
        w.rod(IRON,'Spoke brace',hub+d*.181,hub+d*.254,.069,'664324',.055,7)
        w.nail(IRON,hub+d*.29+Z*.043,Z,.023,'cc9253')
        # Intermittent wear on the face of the flange.
        a = t+r.uniform(.1,.31)
        pts = [hub+.563*(X*cos(a+q)+UP*sin(a+q))+Z*.146 for q in (0,.081,.171)]
        w.line(IRON,'Rim contact wear',pts,[.003,.009,.004],'d7af72',4)
    for j in range(2):
        pts = []
        for k in range(25):
            a = k*tau/48
            pts.append(hub+(X*cos(a)+UP*sin(a))*(.625+.01*cos(k*2.7+j*3.14))+Z*(.029-j*.058))
        w.line(OAK,'Double purchase',pts,.029,('8c653c','604632')[j],6)
    # The left descent connects to the last link rather than ending in air.
    w.line(IRON,'Chain hitch',[hub-X*.623,hub-X*.606-UP*.13,hub-X*.585-UP*.25],
           [.029,.038,.033],'664933',7)
    foot = hub-X*.584-UP*3.4
    w.rod(IRON,'Counterpoise rod',foot-UP*.365,foot+UP*1.21,.04,'49332a',n=8)
    for j in range(6):
        w.block(IRON,'Pig iron counterweight',foot+UP*(j*.127-.165),(.413,.122,.322),
                ('705b4e','635148','514239')[j%3],ch=.42,wear=.64)
    for s in (-1,1):
        w.block(IRON,'Welded tie',foot+A([s*.131,.15,.163]),(.051,.76,.047),'62442e')
        for h in (-.16,.464):
            w.nail(IRON,foot+A([s*.131,h,.187]),Z,.028,'b8854b')
    for y in (.60,.71,1.13):
        w.rod(IRON,'Stop collar',foot+UP*y,foot+UP*(y+.047),.111,'916945',.097,10)
    # A smaller travelling block on the paired lines, below the winding drum.
    axle = hub+A([.658,-2.723,0])
    w.loop(IRON,'Travelling pulley',axle,.179,.034,'6e4937',16,6,upright())
    for s in (-1,1):
        w.line(IRON,'Cheek of travelling block',
               [axle+Z*s*.056+UP*.116,axle+Z*s*.07,axle+Z*s*.056-UP*.222],
               [.057,.078,.044],'805839',7)
    w.rod(IRON,'Pulley pin',axle-Z*.137,axle+Z*.148,.042,'bb8b4e',n=7)
    w.line(IRON,'Hoist hook',[axle+UP*y+X*x for x,y in (
        (0,-.191),(.003,-.302),(-.118,-.42),(-.121,-.516),(-.076,-.561),
        (.057,-.569),(.125,-.509),(.119,-.405))],
        [.041,.045,.051,.05,.05,.039,.025,.004],'776552',7)


def _ladder(w, r):
    # Worn side access runs up the right wall. Keep the rungs behind the
    # camera-facing ore and the light source clear of the vertical stiles.
    def foot(s,y):
        return A([2.247+s*.354-y*.04,y,-1.212-y*.127])
    for s in (-1,1):
        w.billet(OAK,'Ladder rail',foot(s,-.18),foot(s,5.75),.133,.128,'69422c')
        for h in (.28,1.846,3.79,4.89):
            p = foot(s,h)
            w.block(IRON,'Rung tie',p,(.148,.137,.157),'483936',ch=.21)
            w.nail(IRON,p+.078*Z,Z,.034,'967246')
            w.billet(IRON,'Anchor bolt',p,p-Z*1.538,.038,.063,'4a3b2e',ref=X)
    for j in range(12):
        h = .327+.436*j
        p,q = foot(-1,h),foot(1,h)
        # One split, foreshortened rung keeps the silhouette asymmetrical.
        if j==5:
            w.rod(OAK,'Broken rung',p,p+X*.193,.052,'78543a',.024,7)
            w.rod(OAK,'Split rung',q,q-X*.35,.05,'5c402c',.033,7)
            w.rod(OAK,'Wood splinter',q-X*.326,q-X*.418-UP*.03,.016,'986d42',.002,4)
        else:
            w.rod(OAK,'Foot worn rung',p,q,.056,'765238',.052,8)
            w.rod(OAK,'Worn tread',p+.132*X+.048*UP,q-.18*X+.05*UP,.009,'b48250',.004,4)
        for v in (p,q):
            w.nail(IRON,v+Z*.059,Z,.026,r.choice(('876646','705440','916443')))
    w.chain(IRON,foot(1,2.38)+X*.117+Z*.028,12,.113,'71533b')
    for h in (2.462,4.233):
        p = foot(1,h)
        w.rod(IRON,'Jamb cleat',p,p+X*.187,.031,'906c42',n=6)
    # A low loop of wire hangs between two forged wall pegs.
    a,b = foot(1,3.5),A([3.44,3.07,-1.64])
    w.rod(IRON,'Hanger stud',b-Z*.87,b+Z*.102,.032,'704935',n=7)
    for j in range(3):
        path = []
        for k in range(13):
            t = k/12
            path.append(a*(1-t)+b*t-UP*(.486+.158*j)*sin(t*tau*.5)+Z*(.107*sin(t*tau*.5)+j*.03))
        w.line(OAK,'Hanging coil',path,.024,('56422c','796244','453428')[j],5)


def _lamps(w):
    # The fine double wire runs just outside the original protective bars.
    for s in (-1,1):
        p = A([s*3.58,3.55,-.86])
        for h,rad,t in ((-.281,.234,'392a23'),(.253,.248,'493025'),(.306,.186,'986441')):
            w.loop(IRON,'Soot and brass lip',p+UP*h,rad,.012,t,20,5)
        for j in range(8):
            t = (j+.15)*tau/8
            d = polar(t)
            q = polar(t+tau/4)
            w.nail(IRON,p+d*.229-UP*.279,d,.017,'bf884e')
            w.nail(IRON,p+d*.236+UP*.255,d,.017,'c38b51')
            a = p+UP*.344+.104*d
            w.line(IRON,'Chimney vent',[a-q*.016,a+UP*.042-d*.013,a+q*.016],
                   [.009,.014,.009],'382926',4)
            if d[2]>0:
                w.line(IRON,'Protective lattice',
                       [p+UP*(k*.0525-.16)+polar(t+tau/8*k/6)*.19 for k in range(7)],
                       .007,'60402c',4)
        w.rod(IRON,'Tap screw',p+A([s*.164,-.296,.036]),p+A([s*.313,-.296,.036]),.024,
              '7b4a2d',.02,6)
        w.loop(IRON,'Wick wheel',p+A([s*.305,-.296,.036]),.052,.012,'b18047',10,5,pinned(X,Z))


def _track(w,r):
    for side in (-1,1):
        for d in (3.03,4.2):
            x = side*d
            for j in (1,2,3,4):
                z = -1.85+j*.965+.045*(d-2.35)/2.65
                # A baseplate on the sleeper, and paired, hooked dog spikes.
                w.block(IRON,'Cast rail chair',(x,.147,z),(.394,.049,.213),'4f3830',wear=.67)
                for s in (-1,1):
                    p = A([x+s*.131,.163,z+s*.038])
                    w.line(IRON,'Dog spike',[p-.08*UP,p+.054*UP,p+.065*UP-X*s*.058],
                           [.021,.032,.019],r.choice(('674330','87573a','574338')),5)
                for k in range(2):
                    a,b = x+side*.19,x+side*r.uniform(.34,.522)
                    p = z+r.uniform(-.054,.054)
                    w.line(OAK,'End grain check',[(a,.215,p),((a+b)*.5,.219,p+.01),
                            (b,.222,p-.013)],[.005,.009,.002],'35241e',4)
            for k in range(7):
                z = r.uniform(-.828,2.442)
                dx = x+r.uniform(-.046,.046)
                length = r.uniform(.108,.376)
                w.line(IRON,'Rail head scuff',[(dx,.312,z),(dx+.004,.313,z+.5*length),
                    (dx,.312,z+length)],[.003,.008,.003],r.choice(('b49473','614734','b59d85')),4)
            for k in (0,1):
                # Fishplates bridge a joint on both sides of the web.
                p = A([x+.046*(k*2-1),.213,1.462])
                w.block(IRON,'Joint bar',p,(.047,.096,.399),'624736')
                for t in (-1,1):
                    w.nail(IRON,p+Z*.11*t+X*(k*2-1)*.019,X*(k*2-1),.031,'986a41')


def build(art):
    r = random.Random(801523)
    w = Craft(art,8439)
    _wear(art)
    _seams(w,r)
    _lift(w)
    _wheel(w,r)
    _ladder(w,r)
    _lamps(w)
    _track(w,r)
