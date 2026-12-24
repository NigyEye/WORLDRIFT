"""Create the submerged reliquary. Coordinates in studs, Y up, audience at +Z.
Run with system python and pass --blend to also write the editable Blender file.
"""
import base64, json, math, random, struct, subprocess, sys
from pathlib import Path
from math import sin, cos, pi, tau
import numpy as np
import zstandard

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'art' / 'armory'
DATA = ROOT / 'src' / 'server'
ART.mkdir(exist_ok=True, parents=True)
rnd = random.Random(70521)
r, pick = rnd.uniform, rnd.choice
V = lambda p: np.array(p, float)
X, Y, Z = np.eye(3)
def unit(v):
    return v / max(1e-8, np.linalg.norm(v))

def color(hex_rgb, brightness=1):
    if isinstance(hex_rgb, str):
        hex_rgb = tuple(bytes.fromhex(hex_rgb))
    return np.clip(np.round(V(hex_rgb)*brightness), 0, 255).astype(int).tolist()

group = 'Masonry'
items = []
yaw, origin = 0, V((0,0,0))
def transform(points):
    mat = V([(cos(yaw),0,sin(yaw)),(0,1,0),(-sin(yaw),0,cos(yaw))])
    return np.array(points) @ mat.T + origin

def mesh(name, vs, faces, c, smooth=False):
    items.append((group,name,transform(vs),faces,color(c),smooth))

# Profile rings are viewed from the front. X cross Z points down.
def rings(name, rows, c, n=8, phase=pi/8, smooth=False, noise=0, caps=True):
    vs,fs=[],[]
    for row in rows:
        x,y,z,rx,rz = row
        for i in range(n):
            angle = tau*i/n + phase
            a = 1+r(-noise,noise) if noise else 1
            vs.append((x+cos(angle)*rx*a,y,z+sin(angle)*rz*a))
    for j in range(len(rows)-1):
        for i in range(n):
            p=j*n+i
            q=j*n+(i+1)%n
            fs.append([p,p+n,q+n,q])
    k = len(vs)-n
    if caps:
        fs.extend([list(range(n)), list(range(k+n-1,k-1,-1))])
    mesh(name,vs,fs,c,smooth)

def tube(name, path, radii, c, n=7, smooth=True):
    path = V(path)
    vs,fs=[],[]
    basis = None
    for j,p in enumerate(path):
        tangent=unit(path[min(len(path)-1,j+1)]-path[max(0,j-1)])
        if basis is None: basis = Z if abs(tangent[2]) < .91 else X
        side = unit(np.cross(tangent,basis))
        basis = unit(np.cross(side,tangent))
        for i in range(n):
            a = i*tau/n
            vs.append(p+(cos(a)*basis+sin(a)*side)*radii[j])
        if j>0:
            for i in range(n):
                b=(j-1)*n+i
                d=(j-1)*n+(i+1)%n
                fs.append([b,d,d+n,b+n])
    k=len(vs)-n
    fs += [list(range(n-1,-1,-1)),list(range(k,k+n))]
    mesh(name,vs,fs,c,smooth)

def rod(name,p,q,w,c,n=8):
    tube(name,[p,q],[w,w],c,n,False)

def panel(name,outline,z,depth,c): # XY points, any winding
    outline=list(outline)
    if sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(outline,outline[1:]+outline[:1]))<0:
        outline.reverse()
    n=len(outline)
    vs = [(x,y,z+off) for off in (-depth/2,depth/2) for x,y in outline]
    fs = [list(range(n-1,-1,-1)),list(range(n,2*n))]
    fs.extend([[i,(i+1)%n,(i+1)%n+n,i+n] for i in range(n)])
    mesh(name,vs,fs,c)

def box(name,p,sz,c,ch=0,jag=0):
    x,y,z=p
    u,v,w=V(sz)/2
    if not ch:
        panel(name,[(x-u,y-v),(x+u,y-v),(x+u,y+v),(x-u,y+v)],z,w*2,c)
        return
    ch=min(ch,u*.7,v*.55,w*.7)
    vs,fs=[],[]
    for h,cut in [(-v,ch*.5),(v-ch,0),(v,ch*.8)]:
        a=u-cut
        b=w-cut
        for dx,dz in [(-a,-b+ch),(-a+ch,-b),(a-ch,-b),(a,-b+ch),(a,b-ch),(a-ch,b),(-a+ch,b),(-a,b-ch)]:
            vs.append((x+dx+r(-jag,jag),y+h+r(-jag,jag)*.4,z+dz+r(-jag,jag)))
    for k in (0,8):
        for i in range(8):
            p=k+i
            q=k+(i+1)%8
            fs.append([p,p+8,q+8,q])
    mesh(name,vs,fs+[list(range(8)),list(range(23,15,-1))],c)

def ball(name,p,sz,c,n=9,s=6,smooth=True):
    x,y,z=p
    a,b,d=sz
    rings(name,[(x,y-sin(t)*b,z,a*cos(t),d*cos(t)) for t in np.linspace(1.48,-1.48,s)],c,n,smooth=smooth)

def ring(name,p,radius,w,c,n=12,ratio=1):
    x,y,z=p
    points=[(x+cos(t)*radius,y+sin(t)*radius*ratio,z) for t in np.linspace(0,tau,n+1)]
    tube(name,points,[w]*(n+1),c,5)

def rubble(name,p,rad,c):
    x,y,z=p
    rings(name,[(x,y-rad*.33,z,rad*.81,rad*.9),(x,y+rad*.19,z,rad,rad*.78),
                (x+rad*.11,y+rad*.64,z,rad*.57,rad*.45)],c,5,r(0,6),False,.3)

def arch(name,x,y,z,rx,h,d,wd,count,c,missing=None):
    # Two off-centre circles create the pointed intersection.
    rr=(h*h+rx*rx)/(2*rx)
    a=math.asin(min(.9999,h/rr))
    for sign in (-1,1):
        for i in range(count):
            if missing and (sign,i) in missing: continue
            def pt(t,b): return (x+sign*((rr+b)*cos(t)-rr+rx),y+(rr+b)*sin(t))
            aa,bb=i*a/count+.002,(i+1)*a/count-.002
            panel(name,[pt(aa,0),pt(bb,0),pt(bb,wd),pt(aa,wd)],z+r(-.06,.06),d,color(c,r(.75,1.12)))

stone="3f454a"
wet="37404a"
iron="404651"
steel="84949f"
pewter="abbec6"
brass="ac763e"
gold="e0ad68"
wood="473029"
leather="59372c"
coal="222530"
# Foundation and drainage along the middle aisle.
group='Floor'
box('Earth under pavers',(0,-.52,2),(25,.63,19),'141923')
for row in range(11):
    for col in range(-5,6):
        x,z=col*2.03+(row%2)*.94,-5+row*1.52
        box('Flaked slate',(x,-.15+r(-.019,.019),z),(2.009,.3,1.502),color(wet,r(.69,1.13)),.075,.026)
for x in (-5.85,5.85):
    box('Display plinth',(x,.18,-.34),(4.5,.4,2.52),'35393c',.09,.025)
    box('Upper lip',(x,.425,-.34),(4.3,.14,2.35),stone,.043)
    box('Wear line',(x,.37,.866),(4.1,.035,.02),brass)
for k in range(2):
    rings('Master dais',[(0,k*.105-.04,0,3.54-k*.31,2.66-k*.25),(0,k*.105+.075,0,3.54-k*.31,2.66-k*.25),
                        (0,k*.105+.11,0,3.48-k*.31,2.6-k*.25)],color(stone,k*.25+.8),26)
rings('Copper seam',[(0,.045,0,3.552,2.67),(0,.065,0,3.552,2.67)],brass,26)
# Reflective channels and puddles are individually inset into the joints.
group='Pool'
for j in range(44):
    x=pick([-1.9,1.7,-5.7,5.64])+r(-1,1)
    z=r(2.62,8.52)
    width=r(.14,1.05)
    rings('Scattered water',[(x,.015,z,width,.14),(x,.023,z,width*.98,.145)],color("4f5c64",r(.45,.95)),8,r(-.075,.075),noise=.32)
# Recesses behind the displays, arch springers and broken high wall.
group='Masonry'
for s in [-1,1]:
    box('Side gallery',(s*11.1,4,1),(1.2,12,22),'151b24')
    for row in range(14):
        yy=row*.665+.31
        for i in range(4):
            xx=s*(3.92+i*2.03+(row%2)*.54)
            box('Vault masonry',(xx,yy,-4.37),(2.014,.646,.88),color(stone,r(.48,.91)),.032,.009)
        if row<6:
            for i in range(2):
                box('Breach sill',(s*(.87+1.65*i),yy,-4.34),(1.64,.654,.96),color(stone,r(.65,.97)),.046,.01)
    x=s*6.01
    box('Display shade',(x,3.25,-2.61),(4.84,6.6,.68),'191e25')
    arch('Aisle | Voussoir',x,4.27,-1.8,2.36,3.37,1.2,.51,12,'4a505b')
    arch('Aisle | Carved inner lip',x,4.24,-1.48,2.25,3.25,.78,.101,13,'63646b')
    for xx in (s*3.47,s*8.62):
        for j in range(7):
            box('Pier shaft',(xx,.35+j*.664,-1.89),(1.27,.655,1.71),color(stone,r(.71,1)),.065,.014)
        for k in range(4):
            k1=(k%2)*.11
            box('Pier fillet',(xx,[.17,.43,4.21,4.53][k],-1.89),(1.7-k1,[.32,.19,.16,.35][k],2.08-k1),stone,.058)
        for a in (-.32,.32):
            rings('Gothic tracery',[(xx+a,.52,-1,.152,.19),(xx+a,4.21,-1,.158,.2)],'515960',7)
for i in range(9):
    x=(i-4)*.69
    box('Shattered sill',(x,3.95,-4.1),(.67,.29,1.6),color("626269",r(.67,1)),.071,.019)
arch('Breach | Arch',0,3.8,-3.84,2.98,4.97,1.68,.7,14,stone,{(1,i) for i in range(9,14)}|{(-1,i) for i in (11,12,13)})
arch('Breach | Rib',0,3.79,-3.61,2.84,4.87,1.6,.148,13,'767477',{(1,i) for i in range(8,13)}|{(-1,i) for i in range(10,13)})
group='Debris'
for i in range(77):
    x=pick([-1,1])*r(2.73,9.52)
    z=r(-3.31,2.36) if abs(x)>7.91 or abs(x)<4.03 else r(-3.5,-1.92)
    rubble('Spalled stone',(x,.04,z),r(.07,.6),color(stone,r(.6,1.1)))
for i in range(42):
    x=r(-3.4,3.4)
    rubble('Breach fall',(x,4.08+.053*x*x,-4.1+r(-.62,.75)),r(.11,.51),color(stone,r(.63,1.2)))
for s in (-1,1):
    # Non-radial roots enter the hall through the loose stones.
    for i in range(5):
        d=r(-.5,.5)
        path=[(s*(7+d),9,-.7),(s*(4.4+d),7.4,-1.1),(s*(3.4+d),6.3,-1.5),
              (s*(3.8+d),5.24,-.78),(s*(3.47+d),4.05,-.4),(s*(3.05+d),2.85,-.45),
              (s*(3.34+d),1.68,-.6),(s*(3.7+d),.55,.02),(s*(3.98+d),.12,.91),(s*(5+d),.03,1.47)]
        path=[(x+r(-.2,.2),y+r(-.15,.15),z+r(-.18,.18)) for x,y,z in path]
        tube('Elder root',path,[.52,.38,.35,.3,.2,.16,.127,.1,.057,.006],color('392b27',r(.62,1.2)),7)
    for i in range(12):
        x=s*r(.9,5.2)
        y=r(7.46,10.48)
        z=r(-3.9,-2.8)
        d=r(1.5,3.75)
        tube('Tendril',[(x,y,z),(x+d*.16,y-d*.31,z+.1),(x-.24,y-d*.74,z-.2),(x,y-d,z)],[.12,.089,.033,.005],'282923',5)
    for j in range(3):
        x=s*(3.06+j*.41)
        z=r(.4,1.06)
        for i in range(10+j*3):
            y=7.76-.205*i
            if i%2==0: ring('Hanging link',(x,y,z),.069,.018,'666160',7,1.82)
            else: rod('Link return',(x,y-.13,z),(x,y+.13,z),.025,iron,5)
# Distant sunken grove, layered by value instead of a photograph in the breach.
group='Forest'
for i in range(27):
    x=r(-9,9)
    z=r(-15,-6.5)
    b=r(-.87,.87)
    radius=r(.11,.51)
    tone=color("51616b",.48+(-z-6.5)*.064)
    tube('Snag',[(x,0,z),(x+b,6,z),(x+b*.7,9,z-.4),(x+2*b,14,z)],[radius*1.35,radius,.68*radius,.08],tone,7)
    for k in (-1,1):
        a=r(4.8,8.35)
        tube('Fork',[(x+b,a,z),(x+k*.83+b,a+.48,z),(x+k*1.65,a+2.35,z+.68)],[.175,.105,.004],tone,5)
# Hooded hearth, stone lip and tapering flue.
group='Hearth'
hx=2.16
rings('Brazier | Bowl',[(hx,.16,.13,.69,.66),(hx,.38,.13,.81,.76),(hx,1.08,.13,.71,.67),
    (hx,1.31,.13,.85,.82),(hx,1.44,.13,.85,.82)],"674a3c",14)
for i in range(12):
    a=tau*i/12
    rod('Brazier | Flute',(hx+.76*cos(a),.33,.13+.7*sin(a)),(hx+.74*cos(a),1.27,.13+.68*sin(a)),.067,iron,5)
for y,rr in [(.4,.83),(1.2,.81),(1.46,.89)]:
    rings('Bound brass',[(hx,y-.055,.13,rr,rr*.94),(hx,y+.05,.13,rr,rr*.94)],brass,16)
for j in range(34):
    a=r(0,tau)
    rr=r(.01,.65)
    rubble('Banked coals',(hx+cos(a)*rr,1.48-.2*rr+.19*(j%2),.13+sin(a)*rr),r(.074,.21),pick(['c0441b','872b14','f58127','4b211b']))
# Ornate anvil and a small sun seal for the work in progress.
for y,w,d,h,c in [(.31,2.52,1.24,.19,coal),(.47,2.24,1.17,.18,iron),(1.06,1.61,.91,1.13,coal),(1.55,2.21,1.17,.22,iron),(1.8,2.68,1.38,.35,iron),(2.01,2.79,1.42,.105,steel)]:
    box('Anvil | Die',(-.16,y,1.17),(w,h,d),c,.071)
for s in [-1,1]:
    panel('Anvil | Brace',[(-.16+s*1.02,1.66),(-.16+s*1.24,1.74),(-.16+s*1.0,1.32),(-.16+s*.62,.98),(-.16+s*.93,.37),(-.16+s*.39,.56),(-.16+s*.42,1.31)],1.26,.95,'574639')
    tube('Anvil | Gold inlay',[(-.16+s*1.16,1.81,1.87),(-.16+s*.66,1.76,1.87),(-.16+s*.22,1.44,1.86),(-.16+s*.36,1.13,1.86),(-.16+s*.58,1.33,1.86),(-.16+s*.49,1.44,1.86)],[.021,.044,.034,.027,.02,.004],brass,5)
    for i in range(4):
        ball('Rivet',(-.16+s*(.34+.237*i),1.88,1.887),(.033,.035,.027),brass,6,4)
for rr in (.145,.221):
    ring('Anvil | Sigil',(-.16,1.61,1.89),rr,.026,brass,8,1.19)
panel('Anvil | Keel',[(-.16,1.79),(-.07,1.6),(-.16,1.38),(-.25,1.6)],1.89,.069,gold)
rings('Sun tablet', [(-.22,2.069,1.25,.408,.33),(-.22,2.116,1.25,.384,.31)],'ee7026',12)
# Fantasy inventory silhouettes, facing the aisle.
for s in [-1,1]:
    group='Blades' if s<0 else 'Plate'
    yaw=-s*.18
    origin=V((s*5.87,.504,-.04))
    for j in [-1,1]:
        box('Display | Heel',(1.72*j,.18,-.21),(.25,.36,1.05),wood,.047)
        box('Display | Post',(1.72*j,1.63,-.49),(.221,3.2,.29),wood,.036)
        for y in (.32,1.86,2.96,3.22):
            box('Display | Binding',(1.72*j,y,-.485),(.26,.119,.336),brass,.019)
    for y in (.33,1.9,2.97):
        box('Display | Transom',(0,y,-.48),(3.62,.186,.26),wood,.03)
        box('Display | Transom inlay',(0,y+.021,-.343),(3.35,.037,.023),brass)
    if s<0:
        for i in range(5):
            x=(i-2)*.666
            h=[2.92,3.44,3.71,3.23,2.9][i]
            w=[.164,.124,.179,.124,.157][i]
            c=pick([steel,pewter,'8094aa'])
            z=.11+.11*(i%2)
            # Faceted ceremonial relief, alternating blue and champagne facets.
            for j in (-1,1):
                vs=[(x,.23,z+.13),(x+j*w,.98,z),(x+j*w*.85,h-.41,z),(x+j*w*1.09,h-.2,z),(x,h-.21,z+.122),(x,.99,z+.147)]
                fs=[[0,1,5],[5,1,2,4],[4,2,3]]
                mesh('Votive | Half',vs,fs if j==1 else [f[::-1] for f in fs],c if j<0 else color(c,.56))
                tube('Votive | Quillon',[(x,h-.18,z),(x+j*.19,h-.177,z),(x+j*.29,h-.28,z+.04),(x+j*.319,h-.349,z+.07)],[.085,.058,.035,.009],brass,6)
            rod('Votive | Grip',(x,h-.18,z),(x,h+.35,z),.07,leather)
            for y in (h-.13,h+.18,h+.26):
                rod('Binding',(x,y,z),(x,y+.05,z),.078,brass)
            ball('Votive | Pommel',(x,h+.37,z),(.105,.135,.102),gold,7,5)
            panel('Votive | Gem',[(x,h),(x+.089,h-.19),(x,h-.4),(x-.089,h-.19)],z+.133,.058,'4a94a9')
        for s2 in (-1,1):
            x=s2*1.57
            tube('Moon | Bow',[(x-.085,.16,.24),(x+.255,.76,.16),(x+.235,1.18,.19),(x,1.88,.18),(x+.26,2.58,.11),(x+.19,3.09,.12),(x-.095,3.57,.14)],[.01,.087,.069,.061,.084,.085,.011],brass,6)
            rod('Moon | Thread',(x-.085,.16,.24),(x-.095,3.57,.14),.009,'c6cfca',4)
    else:
        for i in (-1,0,1):
            x=i*1.23
            y=1.64 if i==0 else 1.24
            z=.31 if i==0 else -.1
            base=['596173','74839a','424958'][i+1]
            trim=gold if i==0 else brass
            rings('Cuirass | Foot',[(x,.015,z,.467,.35),(x,.18,z,.412,.311)],wood,10)
            rod('Cuirass | Pedestal',(x,.18,z),(x,y+1.81,z),.085,wood)
            for j in range(3):
                rings('Cuirass | Fauld',[(x,y-.45+j*.17,z,.463-j*.037,.321),(x,y-.296+j*.17,z,.411-j*.048,.269)],color(base,.73+j*.11),9)
            rings('Cuirass | Plate',[(x,y,z,.335,.245),(x,y+.561,z,.513,.364),(x,y+.862,z,.459,.299),(x,y+1.008,z,.25,.219)],base,9)
            rings('Cuirass | Neck',[(x,y+.92,z,.26,.23),(x,y+1.113,z,.298,.285)],trim,10)
            for j in (-1,1):
                for k in range(3):
                    a=x+j*(.563-k*.04)
                    rings('Pauldron | Scale',[(a,y+.48+.181*k,z,.227,.332),(a,y+.68+.182*k,z,.205,.28),(a-j*.039,y+.766+.163*k,z,.119,.19)],color(base,.79+.131*k),8)
                tube('Cuirass | Filigree',[(x,y+.229,z+.364),(x+j*.196,y+.557,z+.385),(x+j*.34,y+.777,z+.272)],[.017,.041,.013],trim,5)
            hh=y+1.15
            rings('Helm | Shell',[(x,hh,z,.238,.272),(x,hh+.317,z,.359,.354),(x,hh+.583,z,.301,.325),(x,hh+.729,z,.148,.154),(x,hh+.784,z,.039,.037)],base,10)
            box('Helm | Shadow',(x,hh+.406,z+.34),(.57,.118,.074),'10161d',.02)
            for j in (-1,1):
                rod('Helm | Brow',(x,hh+.419,z+.4),(x+j*.331,hh+.539,z+.31),.029,trim,5)
            rod('Helm | Ridge',(x,hh+.057,z+.316),(x,hh+.512,z+.412),.041,trim,6)
            for j in range(-2,3):
                rod('Helm | Slit',(x+j*.072,hh+.071,z+.316),(x+j*.08,hh+.294,z+.341),.014,'152530',5)
    yaw,origin=0,V((0,0,0))
# Orin the tide keeper. Independent moving groups for the shoulders, hand, head.
skin="927563"
scale="725b51"
cloth="343443"
hair="9e9485"
group='Base'
for s in (-1,1):
    x=s*.61
    rings('Work boots',[(x,.21,-.37,.353,.68),(x,.39,-.37,.362,.68),(x,.64,-.51,.272,.421),(x,.86,-.61,.269,.355)],'35221c',10)
    rings('Breeches',[(x,.75,-.62,.24,.31),(x,.93,-.62,.316,.38),(x,1.18,-.56,.379,.389),(x*.71,2.19,-.75,.427,.47)],cloth,9)
    for k in range(3):
        rings('Boot wraps',[(x,.61+.125*k,-.6,.33,.396),(x,.691+.122*k,-.61,.334,.417)],color(leather,.84+k*.1),9)
    ball('Knee guards',(x,1.13,-.218),(.265,.34,.184),brass,8,6)
    for k in range(4):
        for j in (-1,1):
            rod('Boot | Lace',(x+j*.117,.483+k*.095,.228-k*.111),
                (x-j*.117,.55+k*.095,.149-k*.106),.013,'866246',5)
    box('Boot | Cap',(x,.416,.191),(.46,.101,.121),'46392e',.027)
group='Master'
rings('Smock',[(0,1.49,-.82,.886,.681),(0,2.38,-.741,.854,.7),(0,3.39,-.481,1.32,.82),
    (0,3.85,-.467,1.39,.809),(0,4.173,-.519,1.077,.624),(0,4.34,-.436,.589,.489)],cloth,14,smooth=True)
rings('Leather coat',[(0,1.21,-.698,.987,.87),(0,1.475,-.747,.959,.896),(0,2.51,-.649,.866,.831),
    (0,3.57,-.421,1.186,.929)],leather,15)
for j in range(2):
    rings('Wide belt',[(0,2.26+j*.24,-.56,.948,.847),(0,2.47+j*.24,-.56,.967,.872)],'322220',13)
box('Buckle',(0,2.47,.312),(.519,.356,.108),brass,.036)
box('Buckle shadow',(0,2.47,.386),(.373,.222,.056),leather)
for s in (-1,1):
    tube('Apron strap',[(s*.86,4.13,-.78),(s*.88,4.18,-.09),(s*.79,3.84,.261),(s*.65,3.35,.416)],[.148,.134,.127,.106],leather,6)
    ball('Apron | Stud',(s*.678,3.508,.509),(.076,.085,.05),gold,7,5)
    ball('Shoulder',(s*1.216,3.664,-.39),(.612,.611,.68),scale,10,7)
    for j in range(3):
        a=s*(1.343+j*.132)
        b=3.452+j*.181
        rings('Copper epaulet',[(a,b,-.37,.602-.09*j,.639-.071*j),(a,b+.154,-.355,.575-.119*j,.64-.077*j),(a-s*.127,b+.34,-.397,.481-.067*j,.541-.06*j)],color('856849',.77+.09*j),10)
        for k in (-1,0,1):
            ball('Rivet',(a+.225*k,b+.109,.269-.075*j),(.04,.04,.038),gold,6,4)
    if s>0:
        tube('Muscle',[(1.35,3.63,-.35),(1.6,3.3,-.03),(1.713,2.93,.287),(1.617,2.81,.5),(1.307,2.53,.877),(.94,2.32,1.09)],[.46,.44,.356,.387,.325,.213],skin,10)
        tube('Gauntlet',[(1.56,2.77,.57),(1.51,2.693,.711),(1.24,2.448,.939),(1.11,2.411,1.0)],[.408,.397,.355,.331],leather,10,False)
        for a,b in [((1.59,2.788,.577),(1.543,2.728,.623)),((1.17,2.434,.942),(1.094,2.396,1.03))]:
            rod('Copper band',a,b,.399 if a[0]>1.5 else .344,brass,10)
        ball('Palm',(.866,2.29,1.18),(.39,.202,.292),skin)
        for j in range(4):
            x=.59+j*.162
            tube('Gloved finger',[(x,2.31,1.235),(x-.046,2.262,1.367),(x-.068,2.129,1.534),(x-.079,2.069,1.512)],[.081,.089,.073,.049],skin,11)
        tube('Thumb',[(.732,2.282,1),(.48,2.17,.98),(.458,2.085,1.137)],[.112,.084,.051],skin)
    else:
        tube('Sleeve',[(-1.32,3.63,-.29),(-1.64,3.35,.01),(-1.81,3.03,.389),(-1.776,2.985,.5)],[.464,.468,.376,.337],skin,10)
        ball('Elbow',(-1.783,3.001,.456),(.362,.36,.359),skin)
group='Mallet'
tube('Heavy glove',[(-1.788,3.02,.428),(-1.595,2.857,.669),(-1.339,2.707,.926),(-1.214,2.713,1.15)],[.362,.397,.283,.259],leather,9,False)
for j in range(3):
    a=V((-1.764,2.99,.51))+V((.207,-.093,.22))*j
    rod('Gilt cuff',a,a+V((.05,-.03,.047)),.404-.059*j,brass,10)
ball('Fist',(-1.22,2.661,1.183),(.31,.28,.312),skin,10,7)
rod('Mallet | Grip',(-1.931,2.642,1.21),(-.239,2.592,1.251),.089,wood,11)
for j in range(4):
    x=-1.426+.124*j
    tube('Gloved finger',[(x,2.754,1.243),(x+.012,2.7,1.385),(x,2.533,1.392),(x,2.472,1.288)],[.073,.081,.072,.054],skin)
tube('Thumb',[(-1.32,2.8,1.097),(-1.071,2.83,1.27),(-1,2.721,1.341)],[.102,.1,.062],skin)
for x in (-1.869,-.73,-.609):
    rod('Grip band',(x,2.621,1.229),(x+.063,2.621,1.229),.115,brass,9)
box('Mallet | Head',(-.282,2.579,1.25),(.573,.794,.594),'5e646c',.09)
for y in (2.189,2.899):
    box('Mallet | Band',(-.282,y,1.25),(.614,.097,.624),brass,.031)
ring('Mallet | Mark',(-.282,2.53,1.554),.155,.017,gold,6,1.15)
panel('Mallet | Moon',[(-.28,2.66),(-.215,2.547),(-.28,2.41),(-.344,2.55)],1.554,.05,'54859a')
group='Head'
rings('Cranium',[(0,3.367,.418,.334,.367),(0,3.656,.372,.604,.545),(0,4.02,.313,.719,.636),
    (0,4.48,.174,.724,.678),(0,4.774,.033,.616,.492),(0,4.941,.068,.333,.295)],skin,24,smooth=True)
for s in (-1,1):
    tube('Crown prong',[(s*.482,4.59,-.106),(s*.774,4.841,-.107),(s*.887,5.067,-.14),(s*.89,5.307,-.091),(s*.774,5.601,.097)],[.235,.201,.154,.094,.009],'c6a579',15)
    tube('Ear',[(s*.453,4.084,.146),(s*.748,4.058,.16),(s*1.042,4.29,-.048)],[.225,.158,.016],scale,7)
    ring('Earring',(s*.781,3.853,.296),.098,.023,gold,9,1.23)
    ball('Socket',(s*.278,4.125,.913),(.249,.149,.081),'271f1c')
    ball('Ember eye',(s*.28,4.122,.99),(.089,.043,.027),'ffbd61',7,5)
    tube('Ash brow',[(s*.032,4.209,.935),(s*.249,4.284,.94),(s*.487,4.356,.812),(s*.724,4.373,.669)],[.062,.137,.115,.008],hair,8)
    for i in range(5):
        d=i*.093
        tube('Lock',[(s*(.59-d*.21),4.369+.65*d,.34-d),(s*(.671+d*.23),4.005,.517-.68*d),(s*(.694+d*.31),3.637+r(-.151,.159),.484-d)],[.092,.131,.013],color(hair,r(.53,.79)),6)
    for i in range(7):
        x=s*(.036+i*.08)
        d=abs(x)
        l=r(-.103,.104)
        tube('Beard braid',[(x,3.791+d*.285,1.0-.267*d),(x*1.071,3.498,1.084-.649*d*d),(x*.963+.027,3.143+.316*d+l,1.018-.367*d),(x*.734,2.812+d*.796+l,.756-.229*d)],[.093,.116,.088,.009],color(hair,r(.62,.95)),7)
    tube('Mustache',[(0,3.852,1.032),(s*.195,3.796,1.066),(s*.382,3.742,1.058),(s*.56,3.776,.933),(s*.608,3.863,.869)],[.068,.102,.069,.04,.009],"c4b8a1",8)
ball('Nose',(0,3.99,.954),(.189,.215,.225),skin,17,11)
ball('Antique lens',(-.308,4.139,1.04),(.197,.19,.061),'4d919c',24,10)
for rr in (.181,.227):
    ring('Monocle',(-.308,4.139,1.083),rr,.027,gold,28)
rod('Temple',(-.5,4.113,1.073),(-.816,4.094,.336),.034,brass)
for k in range(5):
    ring('Monocle chain',(-.542-.047*k,4.122-.105*k,1.053-.082*k),.036,.012,gold,7,1.5)
for i in range(7):
    x=(i-3)*.131
    tube('Crown shard',[(x,4.653,.31),(x*1.21,4.988-.48*abs(x),.094),(x*1.493,5.229-.581*abs(x)+r(-.097,.058),-.174)],[.149,.104,.008],color('827468',r(.731,1.098)),7)
# Orin's working clothes, badges and worn metal. Layers are individual parts in Blender.
blueblack='2b3844'
patina='497977'
copper='a26745'
tarnish='6e4836'
edgegold='d69e58'
def stud(name,p,w,c,depth=.68):
    x,y,z=p
    ball(name,(x,y,z),(w,w,w*depth),c,6,4)
def stone(name,x,y,z,w,h,trim,gem):
    def lozenge(w,h): return [(x,y+h),(x+w,y),(x,y-h),(x-w,y)]
    panel(name+' | Plinth',lozenge(w,h),z,.046,trim)
    vs=[(a,b,z+.026) for a,b in lozenge(.77*w,.79*h)]+[(x-.16*w,y+.23*h,z+.085)]
    for j,k in enumerate([1.37,.91,.55,1.08]):
        mesh(name+' | Facet',vs,[[j,4,(j+1)%4]],color(gem,k))
def cord(name,points,w,tint,n=5):
    tube(name,points,[w]*len(points),tint,n)
group='Master'
# Bronze edging faces the audience, leather gussets connect the scales to the smock.
for s in (-1,1):
    for j in range(3):
        a=s*(1.466-.038*j)
        b=3.276+.212*j
        k=1-.077*j
        t=['42434b','4a5159','515966'][j]
        rings('Pauldrons | Stepped lame',[(a,b,-.199,.654*k,.734*k),(a,b+.127,-.185,.68*k,.762*k),
            (a-s*.058,b+.284,-.206,.602*k,.719*k),(a-s*.129,b+.41,-.215,.442*k,.557*k)],t,18)
        rings('Pauldrons | Rolled lip',[(a,b+.018,-.202,.662*k,.751*k),
            (a,b+.079,-.192,.681*k,.773*k)],tarnish if j==0 else brass,18)
        for q in (-.68,0,.68):
            stud('Pauldrons | Rose pin',(a+.55*k*q,b+.126,-.17+.77*k*(1-.46*q*q)),.04,edgegold)
    # Large tapered crest and forged gold piping.
    a=1.439*s
    panel('Pauldrons | Heraldry',[(a-.296,3.966),(a-.261,3.632),(a,3.35),(a+.261,3.632),
          (a+.296,3.966),(a,4.068)],.526,.13,blueblack)
    for sign in (-1,1):
        cord('Pauldrons | Bead',[(a,4.068,.6),(a+sign*.296,3.966,.6),
             (a+sign*.261,3.632,.6),(a,3.35,.6)],.019,brass)
        tube('Crest | Frond',[(a,3.565,.612),(a+.166*sign,3.784,.619),
            (a+.204*sign,3.915,.618)],[.009,.033,.005],edgegold,5)
    stone('Crest | Sea glass',a,3.795,.617,.11,.182,edgegold,patina)
    for i in range(3):
        q=s*(1.42+.139*i)
        tube('Pauldrons | Feather',[(q,3.939,-.216),(q+s*.089,4.138-.083*i,-.277),
            (q+s*.118,4.374-.159*i,-.188)],[.115,.107,.008],color('95816c',1-.14*i),6,False)
    for j in range(2):
        x=s*(.757-.074*j)
        cord('Straps | Piping',[(x,3.853,.405),(x*.95,3.675,.497),(x*.87,3.435,.548)],.013,brass)
    cord('Bib | Edging',[(s*.771,3.511,.423),(s*.769,3.228,.405),(s*.68,2.794,.297),
           (s*.713,2.277,.241)],.029,copper)
    for j in range(5):
        h=2.851+.133*j
        q=s*(.591+j*.017)
        rod('Bib | Saddle stitch',(q,h,.351+j*.037),(q+s*.035,h+.043,.359+j*.037),.013,edgegold,4)
    for j in range(3):
        x=s*(.32+.214*j)
        z=.328-.326*x*x
        box('Belt | Loop',(x,2.513,z),(.086,.356,.109),tarnish,.018)
        stud('Belt | Rivet',(x,2.602,z+.061),.032,brass)
    box('Apron | Pocket',(s*.603,1.896,.093),(.469,.454,.19),'513229',.043)
    box('Apron | Flap',(s*.603,2.067,.209),(.492,.171,.053),copper,.018)
    stud('Apron | Pocket stud',(s*.603,2.036,.254),.049,brass)
stone('Belt | Guild seal',0,2.49,.429,.117,.148,edgegold,patina)
# Glove back plates, softened edges on each finger.
for j in range(4):
    x=.59+j*.162
    z=1.499
    rod('Hands | Glove seam',(x-.051,2.244,1.403),(x-.065,2.192,1.476),.089,'674133',7)
    box('Hands | Nail',(x-.069,2.136,1.599),(.094,.112,.037),'b6957b',.017)
    stud('Hands | Knuckle',(x,2.414,1.332),.055,brass)
for j in range(4):
    a=1.203+j*.083
    rod('Bracer | Seam',(a,2.476+.072*j,1.32-.042*j),(a+.083,2.588+.066*j,1.29-.044*j),.027,brass)
group='Mallet'
for j in range(4):
    x=-1.426+.124*j
    box('Mitts | Finger scale',(x,2.621,1.464),(.098,.127,.057),brass,.019)
    stud('Mitts | Finger nail',(x,2.63,1.498),.021,edgegold)
for j in (-1,1):
    for i in (0,1):
        x=-.282+j*(.205+i*.039)
        box('Hammer | Rim',(x,2.554,1.553),(.022,.52-.05*i,.03),brass)
    for y in (2.31,2.795):
        stud('Hammer | Boss',(-.282+j*.165,y,1.565),.03,edgegold)
ring('Hammer | Sun mark',(-.282,2.539,1.571),.109,.011,edgegold,8)
stone('Hammer | Guild mark',-.282,2.543,1.596,.058,.094,edgegold,'42828a')
group='Head'
# Three-directional beard with curling gold-bound sidelocks and a tied centre.
for s in (-1,1):
    for j in range(3):
        d=.144*j
        x=s*(.194+d)
        z=1.14-d*.59
        tube('Beard | Overlap',[(x,3.689+.48*d,z),(x-s*.048,3.51+.25*d,z+.014),
            (x-s*.116,3.303+.27*d,z-.027),(x-s*.178,3.048+.74*d,z-.134)],
            [.076,.092,.057,.006],color('ac9a7f',1-j*.126),7)
    for j in range(2):
        x=s*(.417+.103*j)
        z=1.021-.124*j
        tube('Beard | Plait',[(x,3.821,z),(x+s*.021,3.49,z+.015),
            (x-s*.067,3.23+.082*j,z-.047),(x-s*.099,2.947+.137*j,z-.139)],[.088,.094,.069,.019],'776758',7)
        a=V((x-s*.067,3.222+.082*j,z-.047))
        for k in range(2):
            c=a+V((.012*s,.067,.016))*k
            rod('Beard | Bronze sleeve',c,c+V((s*.008,.038,.009)),.096,brass,9)
    for i in range(4):
        x=s*(.048+.111*i)
        tube('Mustache | Strand',[(x,3.829-.019*i,1.158-.011*i),
            (x+s*.123,3.79-.025*i,1.165-.016*i),(x+s*.281,3.744+.016*i,1.048-.041*i)],
            [.033,.031,.003],color('cabb9d',r(.78,1.06)),6)
    for i in range(3):
        x=s*(.158+i*.119)
        tube('Brow | Thatcher',[(x-.092*s,4.214+i*.043,1.039-.04*i),(x,4.31+i*.041,1.062-.051*i),
            (x+.258*s,4.432+i*.021,.917-.063*i)],[.019,.063,.006],color(hair,1.16-.182*i),6)
    # Articulated head band rests below the horns.
    cord('Crown | Circlet',[(0,4.552,.833),(.351*s,4.567,.761),(.61*s,4.614,.537),(.704*s,4.638,.204),(.61*s,4.644,-.281)],.069,leather,7)
    for i in [-1,1]:
        h=4.552+.054*i
        cord('Crown | Circlet trim',[(0,h,.898),(.351*s,h+.019,.823),(.612*s,h+.062,.59),(.731*s,h+.087,.23)],.014,brass)
    for i in range(3):
        stud('Crown | Pearl',(s*(.189+.132*i),4.565+i*.018,.88-.059*i),.034,gold)
    stud('Nose | Nostril',(s*.093,3.895,1.125),.042,'503731')
    for j in (-1,1):
        x=.32+s*.175
        tube('Eye | Wrinkle',[(x,4.126,.989),(x+.055*s,4.102+.056*j,.962),
             (x+.108*s,4.096+.075*j,.919)],[.013,.018,.004],tarnish,5)
stone('Crown | Eye',0,4.558,.904,.161,.193,brass,'3e878e')
stone('Beard | Brooch',.003,3.106,1.067,.119,.172,edgegold,blueblack)
stud('Eye | Dark iris',(.275,4.128,1.012),.027,'371b12')
stud('Eye | Catch light',(.247,4.148,1.023),.012,'fff2b0')
for a in [.61,2.55,3.79,5.72]:
    stud('Lens | Screw',(-.308+.206*cos(a),4.139+.206*sin(a),1.102),.023,brass)
cord('Lens | Arc',[(-.444,4.16,1.105),(-.425,4.218,1.108),(-.383,4.245,1.112),(-.321,4.267,1.104)],.015,'a0dbdc',5)
stud('Lens | Glint',(-.397,4.217,1.115),.027,'d4ffff')

preserve_layout=rnd.getstate()
# Fine silhouette pass. Iris, lower lid and upper lid move about the same eye.
group="Head"
for s in (-1,1):
    for j in range(6):
        h=4.392+j*.065
        a=.655-j*.034
        tube('Temple | Gray lock',[(s*a,h,.419-.009*j),(s*(a+.028),h+.107,.407-.008*j),
            (s*(a-.026),h+.242,.271),(s*(a+.037),h+.316,.089),(s*(a+.133),h+.321,-.162)],
            [.032,.052,.059,.044,.006],hair,7)
        tube('Whisker | Silver',[(s*a,h+.016,.451),(s*(a+.051),h+.102,.426),
            (s*(a+.061),h+.255,.301),(s*(a+.148),h+.381,.061)],
            [.004,.013,.012,.002],hair,5)
    for i in range(5):
        x=s*(.218+i*.093)
        a=abs(x)
        l=3.38+r(-.185,.08)+(i==4)*.26
        for sign in (-1,1):
            z=1.145-.61*a*a+.011*sign
            tube('Whisker | Silver' if i%2 else 'Whisker | Copper',
                [(x,3.686,z-.068),(x+s*.013*sign,3.559,z+.018),(x-s*.025,l,z+.007),
                 (x-s*.094,l-.115,z-.081)],[.008,.014,.011,.0029],color('d5c6ae',r(.66,1.1)),5)
    for j in range(3):
        q=s*(.617+j*.081)
        tube('Ear | Helix',[(q,4.039,.306-.058*j),(q+.081*s,4.117,.23-.033*j),
             (q+.136*s,4.161,.195-.035*j)],[.014,.028,.007],'734535',5)
    line=V([(s*.482,4.59,-.106),(s*.774,4.841,-.107),(s*.887,5.067,-.14),(s*.89,5.307,-.091),(s*.774,5.601,.097)])
    for k,t in enumerate((.59,1.05,1.52,2.1,2.43,2.75,3.18)):
        j=int(t)
        blend=t-j
        points=[.235,.201,.154,.094,.009]
        a=line[j]+(line[j+1]-line[j])*blend
        tangent=unit(line[j+1]-line[j])
        radius=points[j]*(1-blend)+points[j+1]*blend
        h=.021 if k in (0,1,2) else .009
        rod('Horn sheath' if k<3 else 'Horn | Age ring',a-h*tangent,a+h*tangent,radius+.009,brass if k<3 else 'ad875f',15)
    stud('Temple | Copper pin',(s*.732,3.956,.318),.057,edgegold)
    # Split the ends of the hanging locks around the ears.
    for j in range(4):
        a=.568+.054*j
        tube('Whisker | Silver',[(s*a,4.07,.613-.043*j),(s*(a+.072),3.774,.603-.042*j),
              (s*(a+.019),3.522+.073*j,.551-.065*j),(s*(a+.092),3.396+.061*j,.496-.063*j)],
              [.009,.019,.012,.002],'aaa18a',5)
for k in range(3):
    h=4.41+.043*k
    tube('Facial | Forehead plane',[(-.245,h+.04,.829),(-.116,h,.862),(0,h-.008,.878),
         (.153,h+.014,.859),(.24,h+.029,.832)],[.003,.014,.017,.013,.003],skin,6)
for s in (-1,1):
    tube('Facial | Naris',[(.052*s,4.036,1.137),(.145*s,4.011,1.124),
         (.182*s,3.953,1.074),(.144*s,3.902,1.066)],[.024,.048,.045,.009],skin,7)
# Copper hinge and concentric floating focus ring inside the monocle.
for t in range(16):
    x=math.cos(t*tau/16)
    y=math.sin(t*tau/16)
    d=.222 if t%2 else .21
    rod('Lens | Calibration',(-.308+d*x,4.139+d*y,1.108),(-.308+.237*x,4.139+.237*y,1.108),.005,'6c4221',4)
ring('Lens | Inner bezel',(-.308,4.139,1.11),.152,.008,'79593d',24)
rod('Lens | Hinge',(-.566,4.076,1.069),(-.566,4.208,1.069),.043,brass,9)
for i in range(3):
    q=.162+i*.027
    tube('Facial | Cheek crease',[(q,4.013-i*.035,1.001-i*.021),(.249,3.976-i*.022,.977),
         (.411,3.991-i*.022,.91),(.492,4.021-i*.016,.836)],[.007,.019,.017,.003],skin,6)
tube('Face | Lower lid',[(.125,4.103,1.004),(.228,4.05,1.017),(.335,4.056,1.015),
     (.432,4.111,.986),(.483,4.148,.954)],[.01,.028,.029,.022,.005],skin,7)
tube('Eye | Upper rim',[(.115,4.138,.996),(.233,4.172,1.001),(.337,4.188,1.002),
     (.443,4.168,.977)],[.016,.03,.021,.006],'342321',6)
group='Lid'
# This piece is recessed beneath the brow between blinks.
tube('Face | Lashes',[(.127,4.146,1.025),(.229,4.166,1.042),(.343,4.173,1.043),
     (.453,4.164,1.016)],[.01,.012,.012,.009],'3f2a1e',6)
ball('Eye | Lid',(.285,4.23,1.006),(.172,.069,.042),'865239',13,7)
group='Head'
for i in range(12):
    a=math.pi*(i+1)/13
    x=.214*math.cos(a)
    h=2.976+.178*math.sin(a)
    tube('Beard | Fringe',[(x,h+.342,1.021),(x*.84,h+.054,.948),(x*.677,h-.109,.832),
        (x*.388,h-.228,.746)],[.034,.046,.039,.004],color(hair,.63+i*.022),5)
# Fine insets under the left and right epaulettes. Worn leather, different hardware.
group='Master'
for s in (-1,1):
    q=s*1.439
    for side in (-1,1):
        for k in range(3):
            x=q+side*(.136+.036*k)
            h=3.695+.078*k
            tube('Crest | Chased leaf',[(x,h,.624),(x+.053*side,h+.024,.642),(x+.075*side,h+.077,.622)],
                [.003,.018,.002],brass,5)
    for j in range(2):
        a=s*(1.827-j*.11)
        tube('Bracer | Hide',[(a,3.254+j*.127,.106),(a-.025*s,3.14+j*.13,.258),
            (a-.096*s,3.024+j*.156,.343)],[.112,.105,.038],leather,7)
    for j in range(5):
        x=s*(1.315+j*.1)
        h=3.299+.088*abs(j-1)
        cord('Mail | Lamella',[(x-.042,h,.539),(x,h-.121,.55),(x+.055,h,.539)],.02,'866246',5)
    for j in range(3):
        h=2.723+.122*j
        a=s*(.362-.039*j)
        tube('Apron | Fold',[(a,h,.308),(a+.079*s,h+.065,.337),(a+.185*s,h+.046,.303)],
            [.003,.014,.005],'7d4d33',6)
    for j in range(2):
        a=1.331*s
        b=3.164+j*.087
        tube('Cowl | Fabric',[(a,b,.275),(a+s*.162,b-.063,.323),(a+s*.326,b-.1,.371)],
             [.111,.108,.096],cloth,7)
# Curved lower arm guards. Their seams face the work side.
for i in range(3):
    x=1.266+i*.126
    y=2.483+.089*i
    z=.979-.112*i
    a=V((x,y,z))
    b=a+V((.098,.066,-.101))
    rod('Bracer | Blue plate',a,b,.342+i*.031,blueblack,12)
    rod('Bracer | Binding',a,a+V((.017,.012,-.018)),.355+i*.031,brass,12)
    stud('Bracer | Buckle',(x+.147,y+.038,z+.306),.039,edgegold)
for j in range(4):
    x=.59+j*.162
    for k in range(2):
        cord('Hands | Joint crease',[(x-.119,2.214+k*.021,1.498-.024*k),(x-.069,2.206+k*.024,1.54-.024*k),
            (x-.012,2.215+k*.023,1.511-.024*k)],.0067,'704331',4)
    rod('Hands | Free edge',(x-.108,2.091,1.62),(x-.035,2.091,1.62),.008,'e8cda2',4)
    tube('Hand | Pad',[(x+.026,2.367,1.14),(x,2.379,1.241),(x-.022,2.345,1.343)],
        [.079,.072,.022],skin,7)
group='Mallet'
for j in range(9):
    x=-.994+.051*j
    a=V((x,2.616,1.231))
    rod('Mallet | Leather bind',a,a+V((.027,-.001,0)),.099,'59382b',9)
for s in [-1,1]:
    for j in range(5):
        x=-.282+s*(.071+.026*j)
        h=2.537+.011*j
        for k in [-1,1]:
            tube('Hammer | Engraving',[(x,h+.144*k,1.567),(x+s*.028,h+.164*k,1.57),
                 (x+s*.027,h+.178*k,1.567)],[.003,.009,.003],edgegold,4)
    for j in range(7):
        a=j*.075
        stud('Hammer | Pin',(-.282+s*.205,2.346+a,1.573),.013,gold,1.)
    cord('Mitts | Edge',[(-1.436,2.664+s*.057,1.451),(-1.29,2.661+s*.082,1.468),
        (-1.133,2.659+s*.074,1.471),(-1.01,2.648+s*.058,1.426)],.009,leather)
for j in range(3):
    x=-1.396+.126*j
    tube('Mitts | Plate',[(x,2.802,1.275),(x,2.767,1.438),(x+.019,2.704,1.466)],
         [.074,.071,.036],blueblack,7,False)
    stud('Mitts | Stud',(x,2.749,1.512),.022,gold)

rnd.setstate(preserve_layout)
# Sunken gallery. Each of the three orders has a separate crest, edge and finish.
for s in [-1,1]:
    group='Blades' if s<0 else 'Plate'
    yaw=-s*.18
    origin=V((s*5.87,.504,-.04))
    for j in [-1,1]:
        a=1.72*j
        for y in (.32,1.86,2.96,3.22):
            stud('Display | Tack',(a,y,-.301),.032,edgegold)
        panel('Display | Finial',[(a-.129,3.24),(a,3.61),(a+.129,3.24)],-.483,.248,wood)
        stone('Display | Tidal crest',a,3.344,-.335,.051,.129,brass,patina)
        cord('Display | Brace',[(a,.3,.083),(a-j*.02,.42,-.01),(a,.866,-.315)],.061,brass)
    if s<0:
        for i in range(5):
            x=(i-2)*.666
            h=[2.92,3.44,3.71,3.23,2.9][i]
            z=.11+.11*(i%2)
            tag=['9c5950','65a899','65c5dc','a38bd1','d59659'][i]
            accent=gold if i==2 else brass
            # Engraved heraldic drops sit just over the bevel.
            stone('Votive | Eye',x,h-.196,z+.171,.121,.232,accent,tag)
            for k in range(i%3+2):
                stone('Votive | Tear',x,h-.551-.15*k,z+.139,.04,.063,accent,blueblack)
            for j in (-1,1):
                tube('Votive | Rune',[(x,h-1.09,z+.151),(x+j*.054,h-1.243,z+.11),
                     (x+j*.04,1.03,z+.128),(x,.544,z+.145)],[.006,.013,.008,.002],accent,4)
                tube('Votive | Wing',[(x,h-.332,z+.124),(x+j*.156,h-.273,z+.081),
                    (x+j*.281,h-.126,z+.04),(x+j*.299,h+.019,z+.04)],[.012,.042,.026,.004],accent,5,False)
            stud('Votive | Jewel',(x,h+.381,z+.098),.046,tag)
            for k in range(4):
                rod('Votive | Cord',(x-.071,h+.073*k-.072,z+.061),(x+.071,h+.073*k-.017,z+.062),.016,accent,4)
        for q in (-1,1):
            x=q*1.57
            stone('Moon | Pendant',x,1.881,.26,.081,.224,brass,patina)
            for j in range(3):
                x1=x+.172+.024*j
                stud('Moon | Feathers',(x1,.665+j*.17,.225),.044,gold)
    else:
        for i in [-1,0,1]:
            x=i*1.23
            y=1.64 if i==0 else 1.24
            z=.31 if i==0 else -.1
            base=['596173','74839a','424958'][i+1]
            trim=gold if i==0 else brass
            tag=['893942','4590a8','63978d'][i+1]
            hh=y+1.15
            rings('Cuirass | Sash',[(x,y-.074,z,.417,.33),(x,y+.065,z,.393,.302)],leather,10)
            stone('Cuirass | Clasp',x,y,z+.335,.097,.083,trim,tag)
            stone('Cuirass | Tidal heart',x,y+.689,z+.389,.138,.212,trim,tag)
            for j in (-1,1):
                for k in range(3):
                    a=x+j*(.563-k*.04)
                    b=y+.54+k*.181
                    cord('Pauldron | Plate edge',[(a-j*.178,b+.048,z+.234),(a,b-.053,z+.34),
                        (a+j*.167,b+.013,z+.261),(a+j*.195,b+.076,z+.106)],.016,trim)
                    stud('Pauldron | Stud',(a,b+.016,z+.32),.03,trim)
                    a=x+j*(.378-.051*k)
                    cord('Fauld | Trim',[(x,y-.453+.171*k,z+.33),(a,y-.416+.171*k,z+.18),
                        (a+j*.051,y-.383+.171*k,z+.091)],.014,trim)
                cord('Helm | Eye rim',[(x,hh+.319,z+.402),(x+j*.298,hh+.364,z+.333),
                     (x+j*.356,hh+.399,z+.187)],.019,trim)
                tube('Helm | Raised cheek',[(x+j*.236,hh+.034,z+.207),(x+j*.249,hh+.252,z+.278),
                     (x+j*.286,hh+.34,z+.299)],[.046,.072,.036],color(base,.78),6,False)
                cord('Helm | Crown ridge',[(x,hh+.764,z+.089),(x+j*.164,hh+.626,z+.294),
                     (x+j*.3,hh+.528,z+.291)],.018,trim)
                for k in range(2):
                    a=x+j*(.237+k*.097)
                    tube('Cuirass | Ripple',[(x,y+.53+.089*k,z+.389),(a,y+.777+.068*k,z+.285),
                         (a+j*.065,y+.826+.081*k,z+.221)],[.011,.023,.004],trim,5)
                if i==0:
                    tube('Helm | Wing',[(x+j*.29,hh+.397,z+.03),(x+j*.411,hh+.667,z-.017),
                         (x+j*.55,hh+.959,z-.049)],[.076,.12,.007],trim,6,False)
            if i==0:
                for a in range(5):
                    tube('Helm | Plume',[(x,hh+.7,z),(x+.031*a,hh+.965-.03*a,z-.206),
                         (x+.035*a,hh+.974-.049*a,z-.441),(x+.032*a,hh+.819-.08*a,z-.609)],
                         [.039,.067,.039,.005],color(tag,1-.112*a),6)
            elif i==-1:
                rings('Helm | Scarf',[(x,y+.966,z,.36,.33),(x,y+1.079,z,.347,.31),(x,y+1.154,z,.313,.29)],tag,9)
            else:
                tube('Helm | Spike',[(x,hh+.743,z),(x,hh+.86,z),(x,hh+1.05,z-.074)],[.123,.067,.004],trim,7)
            stone('Helm | Visor seal',x,hh+.503,z+.414,.064,.109,trim,tag)
    yaw,origin=0,V((0,0,0))
group='Hearth'
for j in (-1,1):
    for k in range(3):
        x=j*(.424+k*.227)
        stud('Anvil | Sun pin',(x,1.642,1.732),.031,brass)

# Carved board. Cut the letters out of the plank and recess an independent brass inlay.
# The vector contains only our editable contours. No decal, texture map or GUI plane is used.
sys.path.insert(0,str(ROOT/'qa/runtime/mesh_tools'))
import mapbox_earcut
import xml.etree.ElementTree as ET
import re
signroot=ET.parse(ART/'ARMORY.svg').getroot()
def contours(d):
    result=[]
    path=[]
    for op,numbers in re.findall(r'([MLQZ])([^MLQZ]*)',d):
        args=[float(s) for s in numbers.split()]
        if op in 'ML': path.append(args)
        elif op=='Q':
            a,b,end=V(path[-1]),V(args[0:2]),V(args[2:])
            for t in (1/6,2/6,.5,4/6,5/6,1): path.append(((1-t)**2*a+2*t*(1-t)*b+t*t*end).tolist())
        elif op=='Z':
            if path[0]==path[-1]: path.pop()
            result.append(V(path))
            path=[]
    return result
def board_xy(pts): return [(p[0]*.01-2.15,.94-p[1]*.01) for p in pts]
outline=board_xy(contours(signroot.find(".//*[@id='sign']").get('d'))[0])
textpath=signroot.find(".//*[@id='word']").get('d')
glyphs=[]
for i,path in enumerate(contours(textpath)):
    xoffset=0
    if i==4: # shorten the left serif of the M where the stem meets the R
        path[path[:,0]<=107,0]+=5
    if i==9: path[path[:,0]<=280,0]+=4
    glyphs.append(board_xy(path*V([.732,.9])+V([52,68])))
assert len(glyphs)==10
letters=[[0,1],[2,3],[4],[5,6],[7,8],[9]]
def face2D(name,boundary,holes,z,c,flip=False):
    paths=[boundary]+holes
    pts=V([p for ring in paths for p in ring])
    offsets=np.cumsum([len(path) for path in paths],dtype=np.uint32)
    faces=mapbox_earcut.triangulate_float64(pts,offsets).reshape(-1,3)
    fs=[]
    for f in faces.tolist():
        a,b,d=pts[f]
        signed=(b[0]-a[0])*(d[1]-a[1])-(d[0]-a[0])*(b[1]-a[1])
        if abs(signed)>1e-8: fs.append(f[::-1] if (signed<0)!=flip else f)
    mesh(name,[(x,y,z) for x,y in pts],fs,c)
def sidewalls(name,path,z0,z1,tint):
    k=len(path)
    vs=[(x,y,z) for z in [z0,z1] for x,y in path]
    mesh(name,vs,[[i,(i+1)%k,(i+1)%k+k,i+k] for i in range(k)],tint)
group='Sign'
face2D('Carved oak',[*outline],[glyphs[i[0]] for i in letters],.17,'69412c')
face2D('Back',outline,[],-.155,'3a251d',True)
sidewalls('Thickness',outline,-.155,.17,'38261e')
for n,(a,b) in enumerate(zip(outline,outline[1:]+outline[:1])):
    rod('Chamfer',(*a,.161),(*b,.161),.026,'a7774b' if b[0]>a[0] else '563424',5)
for j,ids in enumerate(letters):
    for k,i in enumerate(ids):
        sidewalls('Cut '+str(j),glyphs[i],.122,.17,'251510')
        if k>0: face2D('Oak counter',glyphs[i],[],.17,'68432e')
for j in range(25):
    y=pick([r(-.419,-.297),r(.3,.448)])
    x=r(-1.705,.58)
    tube('Growth line',[(x,y,.17),(x+.25,y+.014,.17),(min(x+.843,.827),y+r(-.027,.023),.17)],[.001,.009,.001],pick(['845536','42271a']),4)
for x in (-1.79,.891):
    box('Iron clasp',(x,-.01,0),(.143,1.055,.389),brass,.021)
    for y in [-.342,.337]: ball('Forged pin',(x,y,.206),(.061,.061,.041),gold,8,4)
for x in (-1.444,.65):
    ball('Eyelet',(x,.44,.065),(.106,.092,.102),brass,8,5)
    for j in range(6):
        height=.545+j*.16
        if not j%2: ring('Vertical link',(x,height,.03),.053,.017,'ab8553',8,1.94)
        else:
            t=np.linspace(0,tau,9)
            tube('Cross link',[(x+.012*cos(a),height+.103*sin(a),.03+.048*cos(a)) for a in t],[.016]*9,brass,5)
group='Inlay'
for letter,ids in zip('ARMORY',letters):
    face2D('Inlay | '+letter,glyphs[ids[0]],[glyphs[i] for i in ids[1:]],.124,'ffd597')
for s in [-1,1]:
    face2D('Arrowhead',[(1.063,s*.354),(1.619,0),(1.33,0)],[],.181,'e4aa63' if s<0 else 'ffe8aa')
group='Bracket'
box('Carved bracket',(.14,1.46,0),(3.923,.18,.249),wood,.03)
for x in (-1.444,.65,1.792):
    box('Clasp',(x,1.46,0),(.123,.243,.312),brass,.027)
    ball('Stud',(x,1.46,.163),(.034,.043,.031),gold,6,4)
tube('Wall beam',[(1.92,1.46,0),(2.361,1.446,-.25),(2.884,1.472,-1.34),(3.71,1.57,-3.22)],[.12,.15,.208,.269],wood,7)
tube('Knee',[(.886,1.483,0),(1.68,1.361,-.22),(2.332,1.05,-1.05),(3.43,.97,-2.9)],[.069,.104,.121,.189],brass,6)
# Bake each moving group in its own local frame. Roblox's vertex attributes are per corner.
from tidekeeper_materials import finish,metric_uv,PALETTE,N
import collections
def export(group, pieces, joint, surface):
    positions=np.concatenate([p[2] for p in pieces])
    center=(positions.max(axis=0)+positions.min(axis=0))/2
    scale=max(abs(positions-center).max()/3.78,.24)
    vert={}
    triangles=[]
    densities=[]
    zero=0
    for _,name,vs,fs,c,smooth,uv in pieces:
        sums = np.zeros_like(vs)
        flat=[]
        for fi,f in enumerate(fs):
            poly=None
            for j in range(1,len(f)-1):
                ids=[f[0],f[j],f[j+1]]
                a,b,d=vs[ids]
                normal=unit(np.cross(b-a,d-a))
                if np.linalg.norm(normal)<.9: continue
                if poly is None: poly=normal
                normal=poly
                sums[ids]+=normal
                flat.append((ids,normal,[uv[fi][k] for k in (0,j,j+1)] if uv else None))
        for ids,normal,coords in flat:
            face=[]
            for j,index in enumerate(ids):
                p=vs[index]
                pos=np.rint((p-center)*8192/scale).astype(int).tolist()
                vn=unit(sums[index]) if smooth and np.linalg.norm(sums[index])>.01 else normal
                n=np.rint(vn*127).astype(int).tolist()
                bright=.78+.15*vn[1]+.08*vn[2]
                if joint in ('Blades','Plate','Master','Head','Lid','Mallet','Hearth','Base'):
                    bright+=.23
                if joint in ('Masonry','Debris','Floor'):
                    bright*=.87+.081*sin(p[0]*9+p[2]*4.1)+.112*cos(p[1]*9-p[2])
                key=tuple(pos+n+color(c,bright))
                if coords:
                    # Signed fixed point UVs. One repeat per stud, 32 subtexels per texel.
                    u,v=coords[j]
                    key+=round(8192*(u-math.floor(coords[0][0]))),round(-8192*(v-math.floor(coords[0][1])))
                if key not in vert: vert[key]=len(vert)
                face.append(vert[key])
            if len(set(face))==3:
                triangles.append(face)
                if coords:
                    a,b,d=vs[ids]
                    area=np.linalg.norm(np.cross(b-a,d-a))
                    u,q,v=V(coords)
                    projected=abs(np.linalg.det([q-u,v-u]))
                    densities.append(N*math.sqrt(projected/max(area,1e-14)))
                    if projected<1e-11:zero+=1
    assert len(vert)<65536 and len(triangles)<20000
    raw=bytearray(struct.pack('<HH',len(vert),len(triangles)))
    for v in vert: raw+=struct.pack('<hhhbbbBBBhh' if surface else '<hhhbbbBBB',*v)
    for t in triangles: raw+=struct.pack('<HHH',*t)
    data=base64.b64encode(zstandard.ZstdCompressor(level=14).compress(raw)).decode()
    if len(data)>184000:
        mid=len(pieces)//2
        return export(group+'A',pieces[:mid],joint,surface)+export(group+'B',pieces[mid:],joint,surface)
    mod='Foundry'+group+'Data'
    (DATA/(mod+'.luau')).write_text('-- Generated by tools/art/armory.py\nreturn "'+data+'"\n',encoding='utf-8')
    print(group,len(pieces),len(vert),len(triangles),len(data),flush=True)
    stats=dict(name=group,center=center.tolist(),scale=scale,parts=len(pieces),vertices=len(vert),triangles=len(triangles),
               joint=joint,finish=surface)
    if densities:
        stats['px_per_stud']=np.round(np.percentile(densities,[1,50,99]),3).tolist()
        stats['collapsed_uv']=zero
    return [stats]

summary=[]
prepared=[]
batches=collections.defaultdict(list)
for i,p in enumerate(items):
    g,n,vs,fs,c,sm=p
    finishName=finish(g,n)
    coords=metric_uv(vs,fs,i) if finishName else []
    prepared.append((*p,finishName,coords))
    batches[(g,finishName)].append((*p,coords))
for group in dict.fromkeys(['Sign','Inlay','Bracket']+[p[0] for p in items]):
    for finishName in ('',*PALETTE):
        elements=batches.get((group,finishName))
        if elements:
            summary.extend(export(group+finishName,elements,group,finishName))
(ART/'manifest.json').write_text(json.dumps(summary,indent=2),encoding='utf8')
with (DATA/'FoundryLayoutData.luau').open('w',encoding='utf8',newline='\n') as f:
    f.write('-- Generated from art/armory by tools/art/armory.py\nreturn {\n')
    for s in summary:
        extras=''
        if s['joint'] in ('Master','Mallet','Head','Lid'):extras+=', Joint="'+s['joint']+'"'
        if s['finish']:extras+=', Finish="'+s['finish']+'"'
        f.write('\t{ Name="%s", Center=Vector3.new(%.6f,%.6f,%.6f), Scale=%.7f%s },\n'%(s['name'],*s['center'],s['scale'],extras))
    f.write('}\n')

if '--blend' in sys.argv:
    (ART/'editable.json').write_text(json.dumps(prepared,default=lambda a:a.tolist(),separators=(',',':')),encoding='utf8')
    subprocess.run([r'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe','--background','--factory-startup','--python-exit-code','1','--python',str(ROOT/'tools/art/armory_blender.py')],check=True)
