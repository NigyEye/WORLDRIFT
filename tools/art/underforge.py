"""An adit cut in tilted, foliated basalt. One object per casting, tool mark,
slab, spoke, veinlet, etc. World Y up, face +Z. Triangles are batched by
material *and* independent movement, never by distance to the camera.
"""
from atmosphere_kit import Atelier,A,UP,rgb,polar,tau,sin,cos,random,unit,tesselate
from relief_craft import Craft,X,Z,upright,plane,pinned
from math import pi,exp
import numpy as np
from pathlib import Path
art=Atelier("Underforge")
w=Craft(art,844)
r=random.Random(274)
u=r.uniform
pick=r.choice
g='Gneiss'
wood='Scaffold'
iron='Fittings'
slates=['48434b','42414c','444958','3a3f4a','55505b','4a4547','383847']
tarnish=['a67444','ba8751','9e693a','835833','aa8255']
def slab(g,name,p,s,t,tilt=0,n=9,rub=.15):
    obj=art.lump(g,name,p,s,t,r,.09,n,.71,strata=rub,
        bands=((-1,.78),(-.84,.93),(-.26,1),(.41,.96),(.83,.88),(1,.67)),smooth=False)
    pts=obj['p']; x,height,z=(pts-A(p)).T.copy()
    pts[:,1]+=tilt*x
    pts[:,0]+=.17*height
    for i,pt in enumerate(pts):
        k=sin(pt[0]*2-pt[1]*6+pt[2])*.1+sin(pt[2]*9+.4)*.06+sin(pt[1]*15)*.055
        obj['c'][i]=np.clip(obj['c'][i].astype(float)*(1+k),0,255)
    return obj

def pin(g,p,d=.045):
    w.nail(g,A(p),Z,d,pick(tarnish))

def cage(s):
    # A caged lamp, two shades and a hanging bail leave narrow slits of amber.
    p=A([s*3.58,3.55,-.86])
    w.chain(iron,p+UP*.59,9,.127,'99846a')
    w.loop(iron,'Lifting bail',p+UP*.5,(.113,.168),.022,'bc9355',16,5,upright())
    w.lathe(iron,'Peaked chimney',p,[(.22,.243,.48),(.26,.256,1),(.303,.214,1.12),(.318,.127,.71),(.422,.094,.92),(.441,.055,1)],'b27940',16,.012)
    w.lathe(iron,'Lamp fuel bowl',p,[(-.411,.063,.45),(-.359,.128,1),(-.298,.235,.73),(-.271,.241,1.2),(-.255,.208,.88),(-.211,.222,.5)],'b27a44',16)
    w.lathe('Wick','Flame glass',p,[(-.236,.127,.53),(-.175,.166,.72),(-.075,.167,1.19),(.107,.162,.91),(.253,.113,.52)],'ffae54',12)
    for i in range(8):
        d=polar((i+.15)*tau/8)
        w.line(iron,'Wrought cage',[p+d*b+UP*y for y,b in [(-.271,.172),(-.161,.202),(.136,.205),(.246,.181)]],[.023,.014,.013,.022],'855228',5)
    w.loop(iron,'Chimney collar',p+UP*.33,.117,.017,'ecb560',16,5)
    for h in [-.185,.161]:
        w.loop(iron,'Glass retaining ring',p+UP*h,.194,.013,'936233',16,5)

def gallery():
    # The centre reads down a dark tunnel between pairs of buttresses.
    for sign in (-1,1):
        for j in range(9):
            y=j*1.03-.6
            for k in range(3):
                x=sign*(3.28+3.46*k+u(-.35,.35))
                slab(g,'Strata at the junction',(x,y,-4.24+abs(x)*.22),(u(1.7,2.4),u(.57,1.06),u(.77,1.67)),pick(slates),.26,8)
            slab(g,'Deep diminishing buttress',(sign*u(1.96,2.72),y,-6.3),(1.6,.89,1.7),pick(slates),.24)
            slab(g,'Gallery return',(sign*6.86,y,-.55),(1.8,.93,2.34),pick(slates),.22,7)
        for z,sz in [(-6.34,.69),(-2.87,.91),(.32,1)]:
            x=sign*(2.88+.46*z) if z>-1 else sign*(3.1+.244*z)
            if z>.1:x=sign*4.25
            foot=A([x,-.4,z])
            head=foot+UP*6.68-X*sign*.42
            w.billet(wood,'Resined oak post',foot,head,.46*sz,.55*sz,'6a4535')
            w.billet(wood,'Slanted knee',foot+UP*3.88-X*sign*.24,head-X*sign*1.18,.27*sz,.387*sz,'87563b')
            for h in (1,1.26,4.76,5.08):
                a=foot+(head-foot)*(h/6.68)
                w.block(iron,'Post shoe',a,(.51*sz,.173,.582*sz),'705745',wear=.51)
                pin(iron,a+Z*.291*sz,.051*sz)
            for j in range(7):
                x0=foot+UP*u(.5,4.6)+X*u(-.154,.154)*sz+Z*.277*sz
                x0-=X*(x0[1]+.4)*sign*.42/6.68
                w.line(wood,'Timber split',[x0,x0+UP*.29-X*(sign*.02+.013),x0+UP*.94-X*sign*.059],[.0017,.009,.0023],'261b17',4)
        cage(sign)
        for k in range(5):
            z=-1.85+k*.965
            w.billet(wood,'Pit sleeper',(sign*2.35,.056,z),(sign*5,.09,z+.045),.28,.22,'674a38')
        for d in (3.03,4.2):
            x=sign*d
            for dy,width,t in [(.156,.146,'493d36'),(.215,.054,'463b31'),(.28,.11,'8e8279')]:
                w.block(iron,'Worn tram rail',(x,dy,1.32),(width,.067,7.8),t,wear=.37)
        for j in range(5):
            a=A([sign*2.7,.28,2.45-j*.94])
            w.block(iron,'Rail keeper',a+X*sign*.25,(.29,.061,.123),'684c34')
            w.nail(iron,a+X*sign*.21,UP,.043,'ba8c57')
    for index in range(12):
        slab(g,'Vault keystone',(u(-4,4),6.9,-3+u(-1,1)),(2,1.42,2),pick(slates),.13)
    for j in range(12):
        z=u(-4,-2.62);x=u(-4.3,4.3)
        w.rod(g,'Downward fault needle',(x,6.84,z),(x+.11,u(3.64,5.25),z-.16),u(.11,.35),pick(slates),.014,7)
    for j in range(6):
        slab(g,'Distant seam',(0,j*1.48,-9.6),(5,1.48,1.5),'292937',.27)
    for z in (.32,-2.87,-6.34):
        w.billet(wood,'Crest beam',(-5,5.67,z),(5,5.75,z),.46,.51,'6d4730')
    # A crooked winding wheel and winch. Side of the mine, above the rock faces.
    p=A([-2.14,3.94,-1.92])
    for h in [-.1,.1]:
        w.loop(iron,'Wheel flange',p+Z*h,.59,.056,'81614b',32,7,upright())
    w.loop(wood,'Grooved wheel',p,.547,.098,'422c26',32,8,upright())
    for i in range(8):
        a=i*tau/8
        d=X*cos(a)+UP*sin(a)
        w.billet(wood,'Winch spoke',p+.07*d,p+.539*d,.097,.083,'976348')
        pin(iron,p+.498*d+Z*.05,.039)
    w.lathe(iron,'Winch spindle',p,[(-.54,.086,.36),(.01,.112,.58),(.04,.174,.82),(.16,.148,1.17),(.19,.084,.89)],'b08c68',12,axes=upright())
    w.chain(iron,p-X*.584-UP*3.4,18,.122,'796959',lean=.08)
    for h in [0,.063]:
        w.line(wood,'Pulley line',[p+X*(.555+h),p+X*(.529+h)-UP*1.38,p+X*(.634+h)-UP*2.7],.039,'b28b60',7)
    for s in (-1,1):
        xx=s*3
        w.line(wood,'Slack hauling cable',[(xx,5.91,-2.5),(.74*xx,5.36,-2.96),(.32*xx,5.19,-3.15),(0,5.12,-3.1)],.057,'483630')
    for i in range(51):
        x=u(-6,6);z=u(-5,4.56)
        slab(g,'Bedrock shelf',(x,u(-.31,-.23),z),(u(.69,2),u(.22,.37),u(.67,1.53)),pick(slates),.046,8,.13)
    for i in range(182):
        a=u(.033,.185);x=u(-5,5);z=u(-2,3.3)
        if abs(x)<1.9 and 1<z<2.8:a*=.51
        art.lump(g,'Struck shale',(x,.065,z),(a,a*u(.26,.71),a*u(.34,.98)),pick(slates+['706456','766e65']),r,.21,n=6,smooth=i%3==0)
    for x,z in [(-1.68,1.68),(1.4,1.62),(-2.75,.9),(.6,2.66),(2.65,-.81)]:
        art.lump('Wet','Groundwater',(x,.067,z),(u(.35,.8),.025,u(.19,.425)),'49737b',r,.07,n=15,smooth=True)
    for j in range(21):
        a=u(-2.5,2.5)
        slab('Bed','Bed of rubble',(a,.235,-.53),(u(.43,.88),u(.26,.44),.76),pick(slates),.12,n=7)
    for k in range(33):
        x=u(-5,5);y=u(.33,4.4);z=u(-2.87,-1.64)
        if abs(x)<1.85 and y>2.65:continue
        w.rod('Ember','Old mineral spark',(x,y,z),(x+.047,y+.047,z+.017),.016,'86cad7',.002,4)

def pickaxe():
    # Tool-space origin is the point of contact. The socket and the counterweight
    # are forged from one tapered octagonal cross section.
    p='Pick';h='Haft'
    rings=[];tones=[]
    for x,y,a,b in [(0,0,.009,.012),(.053,.056,.031,.034),(.25,.189,.057,.07),(.53,.283,.093,.104),(.66,.302,.13,.14),(.71,.3,.169,.158),(.99,.31,.169,.158),(1.07,.3,.121,.113),(1.32,.224,.098,.107),(1.48,.128,.088,.173),(1.59,.01,.036,.235),(1.62,-.058,.009,.225)]:
        pts=[];cols=[]
        for j,t in enumerate([.17,.77,1.22,1.85,2.37,2.93,3.35,3.92,4.35,5.04,5.48,6.12]):
            # y axis of this lathe points along X, local x is -Y
            pts.append([x,y-a*cos(t),b*sin(t)])
            cols.append(rgb('becbda')*(.93-.29*cos(t)+.15*sin(3*t) if j not in (0,11) else 1.33))
        rings.append(pts);tones.append(cols)
    w.skin(p,'Tempered double bit',rings,tones)
    for s in [-1,1]:
        w.line(p,'Ground bevel',[(.004,0,.006*s),(.049,.04,.027*s),(.22,.122,.052*s),(.523,.215,.081*s),(.713,.189,.107*s)],
           [.004,.011,.014,.017,.024],'fcf6d4',6)
        for j in range(5):
            x=.315+.061*j
            w.line(p,'Nicked edge',[(x,.187+.013*j,.077*s),(x+.035,.214+.014*j,.097*s),(x+.046,.241+.013*j,.095*s)],[.003,.009,.002],'333e44',5)
        for j in range(3):
            y=.148-j*.056
            w.line(p,'Forged chevron',[(1.121,.274+y*.6-j*.012,.113*s),(1.24,.217+y*.6,.103*s),(1.42,.155+y*.63,.131*s)],.009,'c99746',6)
    # chased inlay, split borders, pins and an eye cut into the casting
    for side in (-1,1):
        for j in range(13):
            t=j/12; x=.29+.355*t; y=.22+.092*t; z=side*(.071+t*.074)
            w.line(p,'Damascene chisel',[(x-.009,y-.024,z),(x+.014,y,z+side*.004),(x+.007,y+.028,z)], [.002,.006,.003], 'e8c585' if j%2 else '72522e',5)
        for j in range(12):
            a=tau*j/12
            at=A([.85+.163*cos(a),.3+.163*sin(a),.209*side])
            w.nail(p,at,Z*side,.012,'dfb672')
        for s in (-1,1):
            w.line(h,'Shank fillet',[(.85+.043*s,y,side*z) for y,z in [(-1.23,.093),(-1.09,.088),(-.98,.088),(-.49,.082),(-.22,.097)]],[.015,.009,.006,.009,.014],'d59a50',6)
        for j in range(15):
            y=-2.244+.067*j
            w.line(h,'Cross stitching',[(.786,y-.028,.12*side),(.801,y,.133*side),(.822,y+.027,.138*side)],.006,'b99866',5)
    w.block(p,'Eye housing',(.85,.289,0),(.396,.418,.42),'6a4e36',ch=.27)
    for s in [-1,1]:
        for a,b,col in [(.185,.025,'f4c27a'),(.151,.042,'444254'),(.122,.073,'c99353'),(.088,.09,'88dada')]:
            loop=[(a*cos(j*tau/6),a*sin(j*tau/6)) for j in range(6)]
            w.edge(p,'Socket enamel',(.85,.3,s*(.19+b)),loop,[(-.018,.79,.53),(0,1,.85),(.027,.84,1.15),(.041,.47,1.36)],col,pinned(Z*s))
    w.lathe(h,'Oiled ash',(.85,0,0),[(-2.39,.102,.62),(-2.34,.126,.84),(-1.75,.096,.79),(-1.27,.101,.98),(-.54,.088,1),(.08,.121,1.13),(.51,.122,.88),(.551,.093,.62)],'995730',14,.044)
    for j in range(10):
        a=tau*j/10
        w.line(h,'Heartwood',[(.85+.097*cos(a+.06*sin(j+k)),-1.56+k*.139,.094*sin(a+.06*sin(j+k))) for k in range(11)],.005,'552d20',4)
    for j in range(16):
        y=-2.285+.067*j
        w.line(h,'Stitched leather',[(.85+.104*cos(a),y+.066*a/tau,.104*sin(a)) for a in np.linspace(0,tau*1.14,15)],.036,
            pick(['482a25','694337','38232a','4c3030']),6,flatten=.66)
        w.nail(h,A([.874,y+.022,.124]),Z,.011,'b69a60')
    for y,scale in [(-2.354,1.06),(-2.215,.95),(-1.26,.96),(-1.19,.88),(-.334,.8),(-.21,.86),(-.075,.92),(.056,1),(.51,1.02)]:
        w.lathe(h,'Bronze ferrule',(.85,y,0),[(a,b*scale,c) for a,b,c in [(-.042,.127,.6),(-.033,.143,1),(-.026,.146,1.26),(.012,.137,.77),(.031,.143,1.14),(.042,.117,.75)]],'d59958',16)
    w.loop(h,'Pommel lanyard',(.85,-2.46,0),(.066,.099),.016,'a27d45',20,7,upright())
    for i in range(6):
        x=.404+i*.21
        y=.29-.42*(x-.85)**2
        z=.118 if abs(x-.85)>.205 else .26
        w.line('Wear','Stress fissure',[(x-.062,y-.094,z),(x+.02,y-.023,z+.015),(x-.018,y+.028,z+.011),(x+.029,y+.085,z-.017)],[.004,.016,.009,.003],'2c1718',5)

gallery()
import stratigraphy
stratigraphy.build(art)
import gallery_relief
gallery_relief.build(art)
pickaxe()
slab('Spall','Impact chip',(0,0,0),(.09,.056,.072),'bfbaba',-.44,n=6)
materials={}
for o in art.objects:
    l=o['layer']
    mat='Slate'
    if l in ('Haft','Scaffold'):mat='Wood'
    if l in ('Fittings','Pick','Wet','Spall') or l.startswith('Ore'):mat='Metal'
    if l in ('Wick','Ember'):mat='Neon'
    materials[l]=(mat,not (mat=='Neon' or l in ('Spall','Wet','Wear')),.085 if mat=='Metal' else 0,0)
import crucible
materials.update(crucible.build(art))
import kiln_alcove
materials.update(kiln_alcove.build(art))
# A shaped incandescent stream issuing from the lip, then shrinking as the
# casting cools. Its footprint remains inside the bounding box of the mould.
stream=[]
for j in range(25):
    t=j/24
    stream.append((.007*sin(13*t),1.775-1.177*t,2.095+.213*t**.58,.048+.014*cos(4*t)+.031*t**12))
art.pipe('KilnCascade','Alloy thread',stream,'ffb453',14,rough=.049,flutes=6)
outline=[(.318,.124),(.258,.206),(-.258,.206),(-.318,.124),(-.318,-.124),(-.258,-.206),(.258,-.206),(.318,-.124)]
w.edge('KilnCast','Cooling ingot',crucible.CAST,outline,[(-.095,.82,.41),(-.015,.95,.94),(.015,1,1.19),(.018,.85,.98),(.015,.66,.91)],'ffebbd',noise=.045)
materials['KilnCascade']=('Neon',False,0,0)
materials['KilnCast']=('Metal',False,.03,0)
art.export(materials,[('Mine',(0,3.25,7.35),(0,1.53,0),44),('Smelting',(0,5.06,6.63),(0,1.53,0),44),
    ('Tool',(.3,.4,4.5),(.815,-.85,0),42),('Vein',(-.4,2.8,3.47),(0,1.74,.81),47)],
    [((-1,5,3),(177,203,226),1.26,13),((-3.59,3.54,-.58),(255,154,66),2,8),((3.59,3.54,-.58),(255,154,66),2,8)])
