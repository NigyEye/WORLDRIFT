"""The drowned foundry. Sculpted ladle, draft bed, assay pans and melt.

Y-up. The wheel turns only Molten and Slag about (0, 1.87, 0). The fixed
lip and runner terminate at SPOUT; CAST is the ingot's free surface.
"""
from math import atan2, exp, sqrt
import numpy as np
from atmosphere_kit import A, UP, rgb, unit, polar, tau, sin, cos, quad, tesselate
from relief_craft import Craft, X, Z, pinned, upright

SPOUT = (0., 1.77, 2.095)
CAST = (0., .65, 2.29)
MATERIALS = {
    'KilnStone': ('Slate', True, 0, 0),
    'Kiln': ('Basalt', True, 0, 0),
    'KilnIron': ('Metal', True, .027, 0),
    'KilnBronze': ('Metal', True, .045, 0),
    'KilnEmber': ('Neon', False, 0, 0),
    'Molten': ('Neon', False, 0, 0),
    'Slag': ('Slate', False, .022, 0),
}
IRON, COPPER, STONE, FIRE = 'KilnIron', 'KilnBronze', 'KilnStone', 'KilnEmber'
GILT, RUST, STEEL = 'edb576', 'a55837', '5c5151'


def _band(w, group, name, profile, tone, n=64, rough=0, notch=False):
    """Sweep a *closed* section, with a lowered channel under the pouring lip."""
    p, c, f = [], [], []
    m = len(profile)
    for i in range(n):
        t = i*tau/n
        d = polar(t)
        weather = .37*sin(7*t)+.21*cos(21*t+.3)+.36*sin(13*t)
        scorch = max(0, sin(t*9+.1))**6
        throat = max(0, min(1., (d[2]-.989)*171)) if notch else 0
        chip = w.u(0, .05) if w.r.random()<.083 else 0.
        for j,(y,r,k) in enumerate(profile):
            rr = r + rough*(weather + w.u(-.12,.12))
            h = y + rough*(.34*weather+w.u(-.19,.15))
            h -= max(0,y-1.785)*throat*.77
            if y>1.92:
                h -= chip*(1-throat)
            p.append(d*rr+UP*h)
            c.append(rgb(tone)*k*(1+.09*weather-.16*scorch+w.u(-.045,.047)))
            a,b = i*m,(i+1)%n*m
            l = (j+1)%m
            quad(f,a+j,a+l,b+l,b+j)
    return w.art.add(group,name,p,f,c,True)


def _hearth(w):
    # The radial hearth blocks leave real slots for the light from the embers.
    w.lathe(STONE,'Vault foundation',(0,0,0),[(.023,1.81,.51),(.065,1.94,.69),
        (.175,1.96,.89),(.248,1.88,1.02),(.26,1.63,.65)],'423638',64,.015)
    _band(w,IRON,'Lower draft hoop',[(.08,1.94,.45),(.098,1.972,.91),
        (.14,1.973,1.2),(.158,1.952,1.47),(.154,1.89,.8)],STEEL)
    _band(w,FIRE,'Anthracite fire bed',[(.2,1.73,.46),(.35,1.79,.92),
        (.477,1.72,1.18),(.51,1.12,.86),(.2,1.13,.56)],'ff6417',48,.024)
    for i in range(18):
        t = i*tau/18+tau/4
        d = polar(t)
        p = d*1.615+UP*w.u(.397,.44)
        w.block(STONE,'Chipped firebrick',p,(.64,w.u(.35,.438),w.u(.394,.479)),
                w.r.choice(['59443e','524040','463c3b','64504b']),t,.23,.84)
        if i%3==0:
            w.block(IRON,'Vent fetter',p+UP*.009,(.69,.448,.13),'56473e',t,.3,.28)
            w.nail(COPPER,p+d*.35,d,.048,GILT)
        for k in range(5):
            phi=t+.174+w.u(-.061,.061)
            b=polar(phi)*w.u(1.43,1.83)+UP*w.u(.4,.551)
            heat=k==1 or (k==3 and i%2==0)
            o=w.art.lump(FIRE if heat else STONE,'Burning coke' if heat else 'Charcoal',
                b,(w.u(.057,.133),w.u(.047,.094),w.u(.071,.14)),
                w.r.choice(['ff8428','ec450f','cc331a']) if heat else '392622',
                w.r,n=5,bands=((-1,.62),(.1,1.),(1,.53)))
            if not heat:
                o['c'][::5]=rgb('a9431a')
    # Loose flakes on top; the gaps below are not filled with a solid disc.
    for i in range(30):
        t=w.u(-.4,3.54)
        p=polar(t)*w.u(1.58,1.83)+UP*w.u(.61,.65)
        w.art.lump(STONE,'Cinder crust',p,(.065,.047,.044),'59413c',w.r,n=5,
            bands=((-1,.7),(.1,1.),(1,.47)))


def _bowl(w):
    # Thick refractory vessel with a continuous inner wall, not a capped cone.
    _band(w,'Kiln','Hand-turned graphite',[
        (.245,1.16,.5),(.34,1.217,.64),(.59,1.271,.86),(.75,1.34,.9),
        (.883,1.397,.66),(.936,1.401,.45),(1.035,1.435,.89),(1.327,1.51,1.11),
        (1.541,1.564,.86),(1.584,1.603,.47),(1.681,1.612,.82),(1.817,1.646,.65),
        (1.854,1.71,.91),(1.96,1.698,1.),(1.999,1.664,1.36),(2.009,1.57,1.04),
        (1.987,1.529,.96),(1.946,1.503,.69),(1.786,1.475,.86),(1.68,1.443,.58),
        (.75,1.151,.41),(.31,1.09,.5)],'594747',112,.011,True)
    _band(w,'Kiln','Scorched inner lip',[(1.914,1.507,.31),(1.91,1.55,.49),
        (1.977,1.535,.61),(1.981,1.519,.89),(1.944,1.49,1.16),
        (1.824,1.463,.96),(1.825,1.479,.61)],'a3492b',96,.004,True)
    for y,r,h in ((.749,1.36,.097),(.916,1.412,.052),(1.574,1.582,.071),(1.769,1.633,.04)):
        _band(w,IRON,'Grooved forged jacket',[(y-h,r-.045,.42),(y-h,r+.025,.66),
            (y-h*.76,r+.06,1.04),(y+h*.61,r+.06,.84),(y+h*.93,r+.047,1.42),
            (y+h,r-.042,.91)],'645047',56,.003)
        _band(w,COPPER,'Burnished raised edge',[(y-h*.27,r+.053,.62),
            (y-h*.26,r+.071,.82),(y+h*.12,r+.072,1.06),
            (y+h*.27,r+.065,1.44),(y+h*.24,r+.052,.79)],'c67e47',48,.002)
    _band(w,COPPER,'Split throat binding',[(1.875,1.672,.69),(1.874,1.71,.79),
            (1.895,1.73,1.07),(1.922,1.726,1.4),(1.936,1.688,1.)],'b06c48',96,.001,True)
    # Bronze bosses and inset dies, set into the slope of the vessel itself.
    for i in range(14):
        t=tau/4+tau*i/14
        d,side=polar(t),polar(t-tau/4)
        along=unit(UP+.259*d)
        normal=unit(d-.259*UP)
        p=d*1.478+UP*1.237
        axes=side,normal,-along
        die=[(-.24,0),(-.113,-.165),(0,-.262),(.113,-.165),(.24,0),(.098,.145),(0,.247),(-.098,.145)]
        w.edge(COPPER,'Embossed tide seal',p,die,[(-.037,.95,.49),(.033,1.,.84),
            (.055,.913,1.29),(.061,.825,.81)],'bd7644',axes)
        w.edge(IRON,'Recessed niello field',p,die,[(.055,.758,.55),(.069,.74,.92)],'33282b',axes)
        # Each of seven tide sigils has a distinct head and return.
        a=p+.079*normal
        contour=[(0,-.144),(-.082,-.018),(0,.118),(.082,-.018)]
        if i%3==0: contour.append((0,-.144))
        if i%3==1: contour=[(-.094,.036),(-.015,.119),(.077,-.055),(0,-.113),(-.051,-.017)]
        if i%3==2: contour=[(-.104,-.041),(0,.076),(.102,-.041)]
        w.line(COPPER,'Tidal cipher',[a+side*x+along*y for x,y in contour],.014,GILT,5)
        w.nail(COPPER,a+along*(-.077 if i%3==2 else .006),normal,.032,'e59748')
        for s in (-1,1):
            line=[p+side*(s*x)+along*y+.008*normal for x,y in
                  ((.055,.24),(.161,.191),(.225,.11),(.306,.0),(.246,-.127),(.136,-.221))]
            w.line(COPPER,'Returning wave',line,[.012,.025,.02,.03,.021,.009],'bd7948',5)
        for h,r in ((.747,1.432),(1.58,1.661)):
            w.nail(COPPER,d*r+h*UP,d,.038,GILT)


def _runner(w):
    # Convex-heeled U section. The bottom of the trough ends at SPOUT, so a
    # moving stream has real shoulders around it at both oblique angles.
    sections=[(1.43,1.875,.171,.108),(1.54,1.856,.213,.169),(1.73,1.846,.228,.226),
              (1.914,1.827,.177,.153),(2.065,1.788,.126,.112),(SPOUT[2],SPOUT[1],.11,.092)]
    contour=[(0,-.8),(.55,-.7),(.92,-.31),(1.,.51),(.96,.91),(.8,1.),
             (.642,.84),(.55,.265),(.387,.085),(0,0),(-.387,.085),(-.55,.265),
             (-.642,.84),(-.8,1.),(-.96,.91),(-1.,.51),(-.92,-.31),(-.55,-.7)]
    p,c,f=[],[],[]
    n=len(contour)
    for i,(z,y,r,h) in enumerate(sections):
        for j,(sx,sy) in enumerate(contour):
            p.append((r*sx,y+h*sy,z))
            c.append(rgb('79544a')*(.85+.3*sy) if j not in range(7,12) else rgb('a44726'))
            if i:
                a,b=(i-1)*n+j,(i-1)*n+(j+1)%n
                quad(f,a,b,b+n,a+n)
    # Split the ends into strips; triangle fans would bridge the hollow.
    last=(len(sections)-1)*n
    for i in range(8):
        a,b,d,e=i,i+1,9-i,8-i
        if i>=4:
            h = i-4
            a,b,d,e=17-h,(-h)%18,10+h,9+h
        quad(f,last+a,last+b,last+e,last+d)
        quad(f,a,d,e,b)
    # End faces are symmetric around vertex 0 and the bottom of the trough.
    w.art.add('Kiln','Carved pouring lip',p,f,c,True)
    for s in (-1,1):
        w.line(COPPER,'Edge of the runner',[A([s*r*.827,y+h,z]) for z,y,r,h in sections],
               [.014,.026,.031,.023,.019,.012],'cd8c52',7)
        w.line(IRON,'Runner arm',[A([s*x,y,z]) for x,y,z in
            ((.31,1.544,1.59),(.29,1.63,1.67),(.19,1.694,1.811),(.107,1.743,2.025))],
            [.063,.061,.042,.024],'725448',7)
    w.line(FIRE,'Hot pour residue',[A([0,y+.004,z]) for z,y,r,h in sections],
           [.047,.054,.041,.039,.025,.014],'e8531c',7,flatten=.21)
    # Receiving mould. Its mouth is open down to a dark concave lining.
    pos=A(CAST)
    w.block(STONE,'Mould footing',pos-UP*.468,(1.17,.332,.84),'493b3b',ch=.18,wear=.64)
    w.block(IRON,'Cast bed',pos-UP*.26,(1.045,.179,.722),'554844',ch=.22,wear=.43)
    outline=[(.514,.2),(.423,.333),(-.423,.333),(-.514,.2),
             (-.514,-.2),(-.423,-.333),(.423,-.333),(.514,-.2)]
    w.edge(IRON,'Open ingot flask',pos,outline,[(-.234,.853,.54),(-.11,.956,.94),
            (-.051,.956,.74),(-.032,1.,.86),(.025,1.,1.24),(.054,.94,1.44),
            (.054,.754,.78),(.031,.706,.65),(-.108,.57,.45)],'73574b')
    w.edge('Kiln','Glazed ingot cavity',pos,outline,[(-.115,.55,.58),(-.098,.572,.82)],'341715')
    for s in (-1,1):
        p=pos+s*X*.472-UP*.082
        w.block(COPPER,'Flask ear',p,(.17,.129,.367),RUST,ch=.3)
        w.nail(IRON,p+.077*UP,UP,.054,STEEL)
        w.loop(IRON,'Flask lift eye',p+s*.14*X,(.113,.133),.025,'977159',14,6)
    for j in range(5):
        w.nail(COPPER,pos+X*(j-2)*.14-UP*.114+Z*.313,Z,.027,GILT)


def _trunnions(w):
    for s in (-1,1):
        d=s*X
        at=d*1.448+UP*1.283
        axes=pinned(d,Z)
        w.lathe(IRON,'Trunnion bracket',at,[(-.103,.291,.65),(.032,.323,.86),
          (.113,.331,1.),(.165,.291,1.16),(.179,.23,.78),(.21,.17,.81),(.406,.169,1.25)],
          '564648',24,.008,axes=axes)
        for t,r in ((.126,.31),(.256,.169),(.377,.171)):
            w.loop(COPPER,'Brass pivot race',at+d*t,r,.027,'ce884d',22,6,axes)
        for i in range(8):
            axis=UP*cos(i*tau/8)+Z*sin(i*tau/8)
            w.nail(COPPER,at+axis*.251+d*.166,d,.032,GILT)
        w.block(IRON,'Pivot shoe',at+.451*d,(.198,.25,1.023),'473b37',ch=.32,wear=.41)
        for q in (-1,1):
            p=at+d*.448+Z*.424*q
            w.lathe(COPPER,'Pinned bail mount',p,[(-.145,.108,.54),(-.096,.146,.75),
                (.107,.144,1.),(.147,.104,1.21)],'b57844',14,.012)
            w.nail(IRON,p+UP*.148,UP,.064,'433539')
        path=tesselate([at+d*x+UP*y+Z*z for x,y,z in
             ((.438,.033,-.423),(.739,.049,-.475),(.885,.117,-.401),
              (.901,.148,-.247),(.896,.148,.247),(.885,.117,.401),(.739,.049,.475),
              (.438,.033,.423))],3)
        w.line(IRON,'Wrought loop handle',path,.073,'796054',10,rough=.037,flutes=5)
        for j in range(9):
            b=at+.898*d+.147*UP+Z*.077*(j-4)
            w.rod(COPPER if j%4==0 else IRON,'Wrapped leather bail',b-.035*Z,b+.035*Z,
                .092 if j%4==0 else .088,'bd8246' if j%4==0 else '492e27',n=10)
        w.chain(IRON,at+d*.418+Z*.478-UP*.393,4,.075,'a06e46')


def _cups(w):
    # Two distinct assay bowls with small sorted ore samples.
    for s,(z,col) in enumerate(((1.61,'649da0'),(1.357,'be6943'))):
        k=1 if s==0 else -1
        pos=A([k*2.091,.025,z])
        w.lathe(IRON,'Assay pan',pos,[(0,.288,.53),(.068,.33,.79),(.126,.295,.67),
           (.228,.365,.81),(.444,.469,1.),(.493,.47,1.29),(.506,.418,1.18),
           (.477,.396,.82),(.277,.291,.44),(.196,.213,.37)],'705243',32,.012)
        for y,r in ((.448,.471),(.121,.313)):
            w.loop(COPPER,'Turned brass on pan',pos+UP*y,r,.021,'d9954e',24,6)
        for j in range(6):
            axis=polar(tau*j/6)
            w.nail(COPPER,pos+axis*.424+UP*.359,axis,.032,GILT)
        for j in range(18):
            axis=polar(tau*(j+.16)/11)
            r=w.u(.12,.29) if j<12 else w.u(.01,.14)
            p=pos+axis*r+UP*(w.u(.511,.596)-r*.485)
            w.art.lump(STONE,'Ore sample',p,(.109,.099,.111),
                w.r.choice([col,'61433b',col,'80644e']),w.r,n=5)
        for j in range(6):
            p=pos+polar(w.u(0,2.5))*.54+UP*.028
            w.art.lump(STONE,'Assay chip',p,(.054,.046,.039),col,w.r,n=5)


# The same shallow standing wave supports the slag, meniscus and bubbles.
def _wave(x,z):
    return 1.87 + .0052*sin(9*x+2*z)*cos(8*z-1.6*x) + .0042*sin(6.6*z-4.1*x)


def _pigment(x,z):
    # Three displaced convection centres bend the isotherms into knotted
    # loops. Thin filaments stay attached to the hotter side of the front.
    r=sqrt(x*x+z*z)
    u,v=x,z
    for cx,cz,strength,spread in [(-.51,.44,2.4,.51),(.36,-.46,-2.62,.65),(.67,.61,1.58,.22)]:
        dx,dz=u-cx,v-cz
        phase=strength*exp(-(dx*dx+dz*dz)/spread)
        u,v=cx+dx*cos(phase)-dz*sin(phase),cz+dx*sin(phase)+dz*cos(phase)
    a=1.44*sin(3.91*u+1.97*v)+1.15*cos(5.2*v-1.2*u)
    b=.57*sin(9.1*u+4.4*v+a)+.37*cos(12.1*v-1.9*u)+.12*sin(21*u-16*v)
    edge=max(0,(r-1.188)/.309)
    warmth=.59+.137*a+.198*b+.071*sin(14.4*v+3.*a)-.49*edge**2
    warmth+=.24*exp(-((a+1.79*b+.17)*2.8)**2)
    palette=('400d13','92201b','cd3216','f35a10','ff8c1f','ffc347','ffe385')
    t=min(len(palette)-1.001,max(0,warmth*(len(palette)-1)))
    i=int(t)
    return rgb(palette[i])*(i+1-t)+rgb(palette[i+1])*(t-i)


def _pool(w):
    # A watertight rotating lens whose inner rings follow the circulation.
    n=99
    p,c,f=[(0,_wave(0,0),0)],[_pigment(0,0)],[]
    for k in range(1,24):
        r=1.492*k/23
        for j in range(n):
            t=tau*(j+.21*sin(k*.51+j*tau*5/n))/n
            x,z=cos(t)*r,sin(t)*r
            p.append((x,_wave(x,z),z))
            c.append(_pigment(x,z))
            a,b=1+(k-1)*n+j,1+(k-1)*n+(j+1)%n
            if k==1: f.append((0,b,a))
            else: quad(f,a-n,b-n,b,a)
    m=len(p)
    for j in range(n):
        x,y,z=p[m-n+j]
        p.append((x,1.768,z)); c.append(rgb('5b1516'))
        a,b=m+j,m+(j+1)%n
        quad(f,a-n,b-n,b,a)
    p.append((0,1.768,0)); c.append(rgb('531718'))
    for j in range(n):
        f.append((m+n,m+j,m+(j+1)%n))
    w.art.add('Molten','Convective alloy bath',p,f,c)
    # Hot tears shear along the convection cells. Each has a tapered head
    # and a shorter counter-current; not a repeated spiral of round pipes.
    for cx,cz,rx,rz,a,b,phase in [
        (-.47,.513,.472,.294,-.75,2.94,.37),(.285,-.449,.53,.317,1.2,5.13,-.58),
        (.694,.547,.343,.215,-2.14,.957,-.398),(-.694,-.453,.322,.22,.21,2.46,.63)]:
        for i in range(3):
            pts,width=[],[]
            for j in range(19):
                v=j/18
                t=a+(b-a)*v+.32*i
                h=.94+.146*i+.147*sin(t*1.72+i*.5)+.024*cos(t*4.15)
                dx,dz=cos(t)*h*rx,sin(t)*h*rz
                x=cx+dx*cos(phase)-dz*sin(phase)
                z=cz+dx*sin(phase)+dz*cos(phase)
                pts.append((x,_wave(x,z)+.004,z))
                width.append(.0043+(.019 if i==1 else .009)*sin(v*tau*.5)**1.37)
            w.line('Molten','Superheated filament',pts,width,
                   ('ff9915','ffe989','ffc843')[i],5,flatten=.45)
    # Capillary beads, crusted islands and the frozen outer skin.
    for i in range(42):
        t=tau*(i+w.u(-.34,.34))/42
        r=w.u(1.34,1.425) if i%4!=3 else w.u(.31,1.175)
        p=polar(t)*r
        size=w.u(.059,.127) if i%4!=3 else w.u(.042,.083)
        center=p+UP*(_wave(p[0],p[2])+.009)
        o=w.art.lump('Slag','Vitreous slag',center,(size,.035,size*.8),
            '682822',w.r,n=7,crown=.44)
        o['c'][7:14]=rgb('a33318')
        for q in range(2):
            b=center+size*polar(w.u(0,tau))*w.u(.76,1.39)
            w.art.lump('Slag','Oxide scale',b,(.031,.02,.036),
                '9a391e' if q else '411918',w.r,n=5,bands=((-1,.5),(.1,1.),(1,.48)))
    for i in range(18):
        t,r=w.u(0,tau),w.u(.134,1.264)
        x,z=cos(t)*r,sin(t)*r
        p=A([x,_wave(x,z),z])
        s=w.u(.022,.056)
        w.lathe('Molten','Trapped gas',p,[(-.007,s,.51),(.005,s,1.17),
            (.55*s,.865*s,.86),(.82*s,.47*s,1.32)],'ffa935',9,.001)


def build(art):
    w=Craft(art,59717)
    _hearth(w)
    _bowl(w)
    _runner(w)
    _trunnions(w)
    _cups(w)
    _pool(w)
    return MATERIALS.copy()
