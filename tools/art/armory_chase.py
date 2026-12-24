"""Hand-worked fittings for Orin, his forge and three hero displays.
python tools/art/armory_chase.py
blender -b --python tools/art/armory_chase_blender.py
All measurements are in FoundryScene local studs. No previous package is rebuilt.
"""
from pathlib import Path
import math, json, random
import numpy as np
from atmosphere_kit import Atelier, A, UP, rgb, sin, cos, pi, tau, unit
from relief_craft import Craft, upright, X, Z

art=Atelier("ArmoryChase")
c=Craft(art,283)
u=random.Random(582).uniform
line,rod,block,nail=c.line,c.rod,c.block,c.nail
bronze,gold,iron,steel,bone='956039','e2af66','242937','829bad','c9b694'
cloth='ChaseWeave'
armor='ChaseCuirass'
blades='ChaseArsenal'
mantle='ChaseMantle'
maul='ChaseMaul'
vise='ChaseBench'
materials={g:('Metal',True,.032,0) for g in [armor,blades,mantle,maul,vise]}
materials[cloth]=('Fabric',True,0,0)

def rack(first,sign):
    t=-sign*.18
    axis=A([[cos(t),0,sin(t)],[0,1,0],[-sin(t),0,cos(t)]])
    for ob in art.objects[first:]:
        ob['p']=ob['p']@axis.T+[sign*5.87,.504,-.04]

def emboss(g,label,pt,outline,tint,depth=.038,bulge=.016):
    # Convex outline clockwise starting from its highest point. Forged rim
    # and dished crown are distinct slopes, with tarnished recessed valleys.
    return c.edge(g,label,pt,[(x,-y) for x,y in outline],
        [(-depth*.72,.87,.52),(0,1,.76),(depth*.59,.91,1.31),
         (depth,.83,.88),(depth+bulge,.54,1.04)],tint,axes=upright())

def gem(g,p,w,h,tone,metal=gold):
    loop=[(0,h),(w,0),(0,-h),(-w,0)]
    emboss(g,'Claw-set collet',p,loop,metal,.018,.009)
    c.edge(g,'Cabochon',A(p)+Z*.018,[(x,-y) for x,y in loop],
           [(0,.75,.47),(.023,.8,.82),(.051,.29,1.33)],tone,axes=upright())

def cloth_strip(name,stations,tint,seam=None,phase=0):
    # Crown of folds varies down the cloth. Each section is closed, incl.
    # hem and underside, to keep cloth thickness in grazing views.
    bands=[]; colors=[]
    for i,(x,y,z,half,tilt) in enumerate(stations):
        ring=[]; tone=[]
        for j in range(9):
            a=j/4-1
            q=cos(a*7.7+phase+i*.29)
            ring.append(A((x+a*half,y+a*tilt,z+.025*q-.045*a*a)))
            tone.append(rgb(tint)*(.78+q*.17+u(-.055,.055)+.16*i/len(stations)))
        bands.append(ring+[p-Z*.031 for p in ring[::-1]])
        colors.append(tone+[q*.63 for q in tone[::-1]])
    c.skin(cloth,name,bands,colors,smooth=True)
    if seam:
        for j in (0,8):
            line(armor,'Brocade selvage',[p[j]+Z*.005 for p in bands],.012,seam,5)
    return bands

def shield(at,w,h,depth,tone,trim,stone):
    x,y,z=at
    poly=[(0,.92),(.9,.65),(.88,-.17),(.63,-.69),(0,-1.12),
          (-.63,-.69),(-.88,-.17),(-.9,.65)]
    for i,(size,metal) in enumerate([(1,trim),(.93,'301a22'),(.85,tone)]):
        emboss(armor,'Ward | recurved escutcheon',(x,y,z+depth*i*.55),
               [(w*a*size,h*b*size) for a,b in poly],metal,depth,.03)
    top=z+depth*2.15+.04
    for s in (-1,1):
        for j in range(3):
            a=y+h*(.07-j*.216)
            line(armor,'Ward | paired oak leaves',[(x,a,top),(x+s*w*.25,a+h*.109,top-.004),
                 (x+s*w*(.63-j*.11),a+h*.172,top-.012)], [.008,.024,.004],trim,6)
        for i,j in [(.74,.59),(.71,-.11),(.5,-.55)]:
            nail(armor,A((x+s*i*w,y+j*h,z+depth*1.72)),Z,.019,gold)
    rod(armor,'Ward | raised keel',(x,y-h*.79,top-.014),(x,y+h*.54,top),.013,trim,.026)
    gem(armor,(x,y+h*.29,top),w*.39,h*.293,stone,trim)

first=0
# Different cuts of a mantle and tabard for each order. The outer two
# helmets dress the side bays, leaving the central plumed guard dominant.
for i in [-1,0,1]:
    x,y,z=1.23*i,1.64 if not i else 1.24,.31 if not i else -.1
    tint=['a74126','8c2637','442a68'][i+1]
    pale=['f8953e','78dfe8','ad8fea'][i+1]
    trim=[bronze,gold,'b5acca'][i+1]
    hh=y+1.15
    for j in (-1,1):
        cloth_strip('Herald | divided skirts',[
            (x+j*.22,y+.013,z+.37,.19,j*.05),(x+j*.23,y-.275,z+.373,.206,-j*.027),
            (x+j*.275,y-.501,z+.377,.219,j*.042),
            (x+j*.278,y-.708-j*.052,z+.376,.212,j*.057),
            (x+j*.26,y-.831+j*.034,z+.381,.087,j*.079)],tint,trim,i+j)
        line(armor,'Herald | embossed leather belt',[(x,y-.011,z+.384),
              (x+j*.231,y+.007,z+.375),(x+j*.414,y+.056,z+.269),
              (x+j*.43,y+.034,z+.066)], [.06,.064,.06,.044],'473029',8)
        nail(armor,A((x+.197*j,y+.017,z+.433)),Z,.025,gold)
        # Brow visors give the voids inside the helmets a subdued reflection.
        line(armor,'Helm | inset enamel',[(x+.066*j,hh+.381,z+.394),
            (x+.132*j,hh+.405,z+.398),(x+.264*j,hh+.432,z+.385)],[.009,.024,.006],pale,5)
        for k in range(3):
            v=x+j*(.57-k*.044)
            q=y+.57+k*.176
            line(armor,'Pauldron | rolled flanges',[(v-j*.162,q-.033,z+.248),
                 (v-j*.046,q-.071,z+.343),(v+j*.114,q-.051,z+.331),
                 (v+j*.209,q+.046,z+.176),(v+j*.216,q+.074,z-.043)],
                 [.008,.021,.022,.017,.007],trim,6)
    gem(armor,(x,y,z+.426),.094,.088,pale,trim)
    c.lathe(armor,'Inlaid display base',(x,.168,z),
            [(-.06,.43,.57),(-.036,.441,.76),(-.01,.429,1.23),(.017,.385,.74),
             (.047,.376,.43),(.069,.258,.85),(.093,.155,.61),(.149,.117,.88)],trim,n=16)
    if i==-1:
        # Weathered autumn cowl and one windblown end draped off its clasp.
        for k in range(3):
            t=A([p for p in np.linspace(-1.81,1.95,12)])
            line(cloth,'Hunter | folds around gorget',[(x+.392*sin(a),y+1.07+k*.084+.065*sin(a+k),
              z+.408*cos(a)) for a in t],.084-k*.008,('7e2a1b','a64124','cb5632')[k],8,rough=.067)
        cloth_strip('Hunter | scarf tail',[(x-.24,y+1.17,z+.41,.105,.04),
            (x-.409,y+1.027,z+.438,.128,.03),(x-.444,y+.803,z+.442,.104,-.055),
            (x-.631,y+.53,z+.456,.11,-.04),(x-.729,y+.343,z+.383,.071,.09)],tint,bronze)
        line(cloth,'Hunter | cross belt',[(x+.35,y+.941,z+.292),(x+.2,y+.77,z+.42),
              (x-.144,y+.484,z+.462),(x-.369,y+.334,z+.272)],.078,'4d3025',9,flatten=.61)
        gem(armor,(x+.195,y+.761,z+.485),.095,.108,pale)
        # Bow limbs are split at the grip and rooted at the display socket.
        for s in [-1,1]:
            pts=[(x-.528,y+.29,z+.458),(x-.522,y+.29+.367*s,z+.48),
                 (x-.672,y+.29+.813*s,z+.506),(x-.707,y+.29+1.12*s,z+.521),
                 (x-.608,y+.29+1.307*s,z+.523)]
            line(armor,'Hunter | recurve',pts,[.046,.067,.053,.041,.013],'563227',9)
            line(armor,'Hunter | horn backing',[A(p)+Z*.046 for p in pts],[.009,.017,.015,.008,.003],gold,6)
        rod(armor,'Hunter | drawstring',(x-.615,y-1.017,z+.527),(x-.611,y+1.596,z+.527),.005,bone,n=5)
        for j in range(5):
            a=x-.508-j*.043
            h=y+1.876+u(0,.32)
            rod(armor,'Hunter | arrow shaft',(x-.245,.26,z-.23),(a,h,z-.22),.015,bone,n=6)
            for s in [-1,1]:
                line(cloth,'Hunter | split vane',[(a,h-.235,z-.21),(a+s*.039,h-.151,z-.219),
                     (a+s*.037,h-.046,z-.215)],[.011,.029,.009],tint,5)
    elif not i:
        shield((x+.296,y+.238,z+.612),.405,.571,.043,tint,gold,pale)
        # Curled red horsehair crest rolls over the crown towards the nape.
        for k in range(17):
            t=k/16.
            a=x+u(-.077,.077)
            line(cloth,'Guard | crest lock',[(x,hh+.74,z+.093),(a,hh+.963+.155*t,z+.192),
                 (a,hh+1.084+.181*t,z+.011),(a+.07,hh+1.045+.125*t,z-.28),
                 (a+.105,hh+.891+.13*t,z-.463),(a+.201,hh+.678+u(-.079,.126),z-.616)],
                 [.022,.062,.047,.044,.026,.004],rgb(tint)*u(.68,1.47),7)
        for j in [-1,1]:
            for k in range(3):
                line(armor,'Guard | falcon pinion',[(x+j*.282,hh+.421,z+.122),
                  (x+j*.401,hh+.551+k*.078,z+.098),
                  (x+j*(.599-.024*k),hh+.622+k*.151,z+.031)],
                  [.049,.066,.007],rgb(gold)*(.79+.12*k),6)
    else:
        # Hollow onyx diadem and two sickle-shaped vanes. Shards point
        # inwards so the silhouette clears the right-hand edge of the rack.
        for j in (-1,1):
            line(armor,'Reaper | split hood',[(x+j*.341,hh-.076,z+.188),
                 (x+j*.357,hh+.337,z+.222),(x+j*.313,hh+.634,z+.229),
                 (x+j*.157,hh+.811,z+.194),(x,hh+.896,z+.138)],
                 [.052,.107,.079,.089,.056],tint,8)
            for k in range(3):
                line(armor,'Reaper | sickle',[(x+j*.293,hh+.184,z+.116),
                   (x+j*(.486+.046*k),hh+.386+.118*k,z+.054),
                   (x+j*(.59+.047*k),hh+.614+.177*k,z+.008),
                   (x+j*(.571+.033*k),hh+.742+.211*k,z-.087)],
                   [.044,.078,.042,.005],('584377','886baa','b0a5d6')[k],6)
            cloth_strip('Reaper | diagonal stole',[(x+j*.365,y+.982,z+.343,.119,.02),
                 (x+j*.278,y+.842,z+.428,.107,-.01),(x+j*.207,y+.591,z+.465,.103,.057),
                 (x+j*.016,y+.357,z+.469,.118,.074)],tint,trim)
        gem(armor,(x,hh+.618,z+.389),.093,.204,pale,trim)
        gem(armor,(x,y+.379,z+.495),.159,.148,pale,trim)
        for k in range(4):
            q=hh+.022+k*.082
            line(armor,'Reaper | mask lames',[(x-.223,q+.086,z+.252),(x-.121,q+.039,z+.374),
                 (x,q,z+.421),(x+.121,q+.039,z+.374),(x+.223,q+.086,z+.252)],
                 [.031,.043,.049,.043,.031],rgb(tint)*(.77+k*.136),7)
rack(first,1)

# Weapons wall. A staggered arsenal occupies the recess, leaving a dark
# visual interval behind the brighter blades along the front of the rack.
first=len(art.objects)
for j in range(10):
    t=j-4.5
    x=t*.345
    z=-.82-(j%2)*.253
    h=3.413+.56*cos(t*.81)+.13*sin(t*2.9)
    rod(blades,'Arsenal | ashwood haft',(x*.706,.165,z),(x,h,z),.05,'483630',.039)
    for k in range(3):
        rod(blades,'Arsenal | band',(x,h-.126+k*.081,z),(x,h-.085+k*.081,z),.057,bronze,n=7)
    emboss(blades,'Arsenal | pike head',(x,h+.315,z),[(0,.455),(.113,-.094),
           (.074,-.298),(0,-.353),(-.074,-.298),(-.113,-.094)],steel,.047)
    if j%3!=1:
        for s in (-1,1):
            line(blades,'Arsenal | fork',[(x,h,z),(x+s*.154,h+.186,z),
                 (x+s*.187,h+.319,z),(x+s*.16,h+.491,z)],
                 [.037,.041,.027,.005],steel,6)
    else:
        for s in (-1,1):
            emboss(blades,'Arsenal | crescent axe',(x,h+.025,z),
                [(s*.214,.267),(s*.302,.104),(s*.279,-.148),
                 (s*.223,-.245),(0,-.071),(0,.112)],'5e7285',.05)
for i in range(5):
    x=(i-2)*.666
    h=[2.92,3.44,3.71,3.23,2.9][i]
    z=.11+.11*(i%2)
    inset=['c6492d','6ca899','72cae3','967ec4','d59659'][i]
    trim=gold if i==2 else 'b38959'
    for s in [-1,1]:
        for k in range(i%3+1):
            line(blades,'Quillons | curved hooks',[(x+s*.041,h-.271,z+.127),
                 (x+s*.204,h-.194+.041*k,z+.114),
                 (x+s*(.271-.027*k),h-.042+.063*k,z+.099),
                 (x+s*(.237-.027*k),h+.057+.079*k,z+.069)],
                 [.028,.034,.019,.004],trim,6)
        for k in range(3):
            y=h-.848-.314*k
            line(blades,'Blade | damascene laurel',[(x,y-.171,z+.136),
                (x+s*.046,y-.084,z+.15),(x+s*.072,y,z+.118)],
                [.003,.015,.003],trim,5)
    gem(blades,(x,h+.369,z+.094),.076,.105,inset,trim)
    c.loop(blades,'Guard | pattern-welded loop',(x,h-.193,z+.165),(.139,.225),.013,trim,18,6,upright())
    for k in range(5):
        a=h-.078+k*.074
        rod(blades,'Grip | helical wrap',(x-.067,a,z+.077),(x+.065,a+.052,z+.078),.016,'392829',n=6)
    if i in (0,3):
        for j in range(3):
            q=x+.246+j*.017
            line(cloth,'Hilt | silk streamer',[(q,h-.094,z+.148),(q+.019,h-.181,z+.18),
               (q-.035,h-.341,z+.164),(q+.007,h-.551-.056*j,z+.153)],
               [.017,.032,.018,.006],inset,6)
        gem(blades,(x+.264,h-.149,z+.205),.047,.063,inset,trim)
# Carved lower rail and scabbard throats.
block(blades,'Arsenal | scabbard bench',(0,.238,.307),(3.255,.14,.278),'422d26',wear=.62)
for j in range(5):
    x=(j-2)*.666
    block(blades,'Arsenal | tip seat',(x,.21,.418),(.346,.196,.139),iron)
    gem(blades,(x,.209,.499),.072,.075,'558d99',bronze)
rack(first,-1)

# Orin. Overlapping feather-lames follow the shoulder assembly. Hammer
# collars are in the hand space, clear of the hot workpiece at contact.
for s in (-1,1):
    for k in range(4):
        x=s*(1.723+.079*k)
        y=3.716-.133*k
        for stripe,tone in [(0,'354352'),(.018,bronze)]:
            p=[(x-s*.077,y+.231,.391+stripe),(x+s*.152,y+.312,.327+stripe),
               (x+s*.301,y+.42,.177+stripe),(x+s*(.42+.032*k),y+.602,-.057+stripe),
               (x+s*(.441+.028*k),y+.784,-.268+stripe)]
            if stripe:p=[A(q)+A([s*.043,-.092,.039]) for q in p]
            line(mantle,'Orin | swept lamella',p,[.038,.052,.04,.019,.003] if stripe else
                [.096,.149,.124,.063,.008],tone,9,flatten=.66,flutes=4)
        nail(mantle,A((x+.094*s,y+.275,.473)),Z,.047,gold)
    for j in range(2):
        pts=[(s*(1.167-.052*j),3.774,.542),(s*(1.117-.077*j),3.543,.5),
             (s*.839,3.231-.082*j,.517),(s*.535,3.084-.085*j,.542),(s*.177,2.973-.094*j,.529)]
        line(mantle,'Orin | apron chain',pts,.022,bronze,7)
        for a,b in zip(pts,pts[1:]):
            for f in [0,.333,.667]:
                p=A(a)*(1-f)+A(b)*f
                nail(mantle,p+Z*.019,Z,.026,gold)
    for j in range(3):
        line(mantle,'Orin | temple frond',[(s*1.407,3.468,.629),(s*(1.62+.034*j),3.417+.088*j,.633),
             (s*(1.855+.082*j),3.539+.121*j,.541)],[.006,.052,.003],gold,6)
gem(mantle,(0,2.956,.564),.216,.256,'49929b',bronze)
for s in [-1,1]:
    p=-.282+s*.293
    for j in range(3):
        q=2.402+.177*j
        block(maul,'Orin | hammer lug',(p,q,1.52),(.093,.136,.183),'665445',ch=.28)
        nail(maul,A((p,q,1.622)),Z,.03,gold)
    line(maul,'Orin | hammer crown',[(-.282+s*.064,2.943,1.271),(-.282+s*.194,3.06,1.278),
         (-.282+s*.303,3.116,1.272),(-.282+s*.343,3.202,1.211)],[.073,.089,.056,.005],bronze,8)
    block(maul,'Orin | striking chamfer',(-.282,2.576+s*.324,1.25),(.672,.093,.691),steel,ch=.281)
gem(maul,(-.282,2.939,1.55),.098,.088,'6cb9cb')

# Swaged horn on the anvil, tapered in both dimensions.
for i in range(4):
    x=-1.52-.173*i
    c.lathe(vise,'Anvil | swaged horn',(x,1.789+i*.026,1.161),
            [(-.117,.305-.055*i,.69),(-.04,.302-.057*i,.89),
             (.111,.251-.058*i,1.04)],'535967',n=14,axes=(UP,-X,Z))
for s in [-1,1]:
    for k in range(4):
        x=-.16+s*(.762-.135*k)
        line(vise,'Anvil | webbing',[(x+s*.275,1.542,1.746),
              (x,1.157,1.682),(x-.039*s,.884,1.632),(x+.161*s,.46,1.754)],
              [.089,.043,.039,.096],('695343','493b35')[k%2],8)
        nail(vise,A((x+.179*s,.479,1.832)),Z,.041,bronze)
    c.loop(vise,'Anvil | lifting shackle',(-.16+s*1.093,1.506,1.863),(.139,.181),.033,bronze,19,7,upright())
    nail(vise,A((-.16+s*1.093,1.699,1.898)),Z,.074,steel)
    c.chain(vise,(-.16+s*1.09,.427,1.874),9,.073,'79614d')
for j in range(8):
    a=j*tau/8
    nail(vise,A((-.16+.183*cos(a),1.613+.215*sin(a),1.93)),Z,.017,gold)
gem(vise,(-.16,1.615,1.943),.071,.124,'b84923',gold)

views=[('Plate',(4.09,3.3,7.45),(7.06,2.33,0),41),
       ('Blades',(-4.81,3.25,7.37),(-4.54,2.34,0),41),
       ('Master',(-1.85,3.87,8.52),(1.47,2.95,.23),39),
       ('Main',(0,4.35,14.4),(0,3.04,0),39)]
lights=[((s*5.58,5.8,1.66),(177,208,235),3.54,7.7) for s in (-1,1)]+[
         ((0,6.1,2.75),(175,208,254),1.54,7.7),
         ((2,1.83,1.12),(255,132,71),2.61,5.3),
         ((-2,3.25,1.44),(255,175,79),1.05,3.9)]
art.export(materials,views,lights)

# Read the existing generator through the end of the rack layout only.
# Its sign triangulation and export sections must never run in this path.
# Flatten reference props by group and keep them OUT of the game batches.
if '--proof' in __import__('sys').argv:
    src=Path(__file__).with_name('armory.py')
    prefix,marker,_=src.read_text(encoding="utf-8").partition('# Carved board.')
    if not marker: raise RuntimeError("Reference generator has changed")
    old={"__file__":str(src)}
    exec(compile(prefix,str(src),'exec'),old)
    refs={}
    for group,name,points,faces,color,smooth in old["items"]:
        if group not in ('Master','Mallet','Plate','Hearth','Blades','Base','Head','Lid','Masonry','Floor'):continue
        row=refs.setdefault(group,dict(p=[],f=[],c=[]))
        base=len(row['p'])
        row['p']+=np.round(points,5).tolist()
        row['f']+=[[int(i)+base for i in loop] for loop in faces]
        row['c']+=[color]*len(points)
    Path(__file__).with_name("armory_chase_refs.json").write_text(json.dumps(refs,separators=(',',':')))
