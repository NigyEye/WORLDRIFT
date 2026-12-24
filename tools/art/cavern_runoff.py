"""Hand-shaped water table for the fault cave. All positions are in studs.
Standing waves follow the rock, falling filaments leave the lip ballistically.
The same control points drive the runtime moving droplets.
"""
from atmosphere_kit import A, UP, rgb, tesselate, quad, unit, towards, polar, ROOT, CLIENT
from math import sin,cos,tau,pi,sqrt,exp
import numpy as np
import random

r=random.Random(582541)
rand=r.uniform
water=-5.43
# Points along the tongue from the spring to the edge of the rock. The last
# two coordinates for each mouth are the launch velocity and gravity.
channels=[
    ([(-2.41,-4.218,1.05,.08),(-2.23,-4.196,1.49,.157),(-2.00,-4.199,1.68,.243),
      (-1.72,-4.207,1.77,.223),(-1.68,-4.223,2.13,.331),(-1.71,-4.237,2.54,.352),
      (-1.64,-4.280,2.83,.394),(-1.57,-4.37,3.015,.34)],(.27,-.55,1.8),11.54),
    ([(2.8,-4.227,-.46,.076),(2.65,-4.237,.06,.133),(2.39,-4.229,.39,.162),
      (2.19,-4.251,.66,.125),(2.27,-4.288,1.034,.151),(2.33,-4.321,1.441,.214),
      (2.56,-4.465,1.7,.193)],(1.34,-.92,1.53),14.7),
    ([(6.29,-3.765,-4.514,.067),(6.182,-3.795,-4.19,.189),(5.926,-3.816,-4.016,.246),
      (5.8,-3.914,-3.583,.315),(5.57,-3.975,-3.219,.258),(5.218,-4.08,-2.943,.246)],
     (-1.51,-.47,1.006),11.41),
]
def surface(art,key,name,curve,width,col,normal,axis=None,edge=.42):
    path=A(curve)
    pts=[];faces=[];colors=[]
    for j,p in enumerate(path):
        u=j/(len(path)-1)
        tangent=curve[min(len(path)-1,j+1)]-curve[max(0,j-1)]
        side=unit(np.cross(normal,tangent)) if axis is None else axis
        w=width*(.079+(sin(pi*u))**.81)
        for i,k in enumerate((-1,0,1)):
            pts.append(p+side*(w*k)+normal*w*(.28 if i==1 else 0))
            colors.append(rgb(col)*(edge if i!=1 else 1)*(.51+.49*sin(pi*u)))
            if i and j:
                a=j*3+i
                quad(faces,a-4,a-1,a,a-3)
    art.add(key,name,pts,faces,colors)

def wet_fractures(art):
    # Mineral tide lines along the face of the flattened shale. Inset the
    # centre of each stripe, leaving only tiny highlights on the exposed edge.
    for obj in [g for g in art.objects if g['name'].startswith(('Ravel','Abraded scarp','Flooded shale','Runout stratum','Water table gravel','Beryl bed'))]:
        pts=obj['p'];high=pts[:,1].max()
        if high<=water:continue
        pos=pts.mean(axis=0)
        if pos[2]<-5:continue
        # Damp contact darkens crevices immediately above the waterline.
        for j,p in enumerate(pts):
            height=p[1]-water
            obj['c'][j]=np.minimum(255,obj['c'][j]*(.47+.58*min(1,max(0,height/.43)))+A([2,10,12])*exp(-height**2/.021))
        if high<water+.061:continue
        for face in r.sample(list(obj['f']),min(6,len(obj['f']))):
            a,b,c=pts[face]
            n=unit(np.cross(b-a,c-a))
            if n[1]<.14 or max(a[1],b[1],c[1])<water+.025:continue
            u=rand(.05,.52)
            lo=towards(towards(a,b,u),c,.12)
            hi=towards(towards(a,b,u+.136),c,.65)
            if np.linalg.norm(lo-hi)<.042:continue
            freckle=A([lo,(lo+hi)*.5,hi])+n*.008
            surface(art,'WetCut','Runnel on flint',freckle,rand(.011,.026),r.choice(['557b8b','648198','53768f']),n)
    for k in range(72):
        # Caustics branch away from the crown of the little falls.
        x,z=r.choice([(-1.5,3.64),(2.87,2.21),(4.14,.35),(-4.3,1.7),(1,3.74)])
        x+=rand(-1.122,1.13)
        z+=rand(-.48,.89)
        tip=rand(.17,.62)
        wav=rand(0,tau)
        points=[A([x+t*tip,water+.024+.003*sin(t*4+wav),z+.029*sin(7*t+wav)+.032*t]) for t in np.linspace(0,1,7)]
        surface(art,'Spindrift','Surface eddy',points,rand(.005,.017),r.choice(['78aac1','92d4dd','7aadd1']),UP)

def birth(art):
    data=[]
    for k,(mouth,launch,g) in enumerate(channels):
        course=tesselate(mouth,7)
        lip=A(mouth[-1][:3]);vel=A(launch)
        secs=(vel[1]+sqrt(vel[1]**2+2*g*(lip[1]-water)))/g
        landing=lip+vel*secs-UP*g*.5*secs**2
        data.append((lip,vel,g,secs,landing))
        # Two mineral banks, with a lowered channel and eroded edges at
        # the brink. Build a dark stone trough underneath the water.
        bed=[];bf=[];bc=[]
        sheet=[];sf=[];sc=[]
        tracks=[[] for _ in range(9)]
        for j,(x,y,z,w) in enumerate(course):
            p=A([x,y,z])
            tangent=unit(course[min(j+1,len(course)-1),:3]-course[max(0,j-1),:3])
            side=unit(np.cross(tangent,UP))
            top=unit(np.cross(side,tangent))
            t=j/(len(course)-1)
            for i,s in enumerate((-1.58,-1.05,-.76,0,.79,1.075,1.62)):
                offset=(.074+.014*sin(j*1.6)+rand(-.014,.016)) if i in (0,1,5,6) else -.116
                q=p+side*w*s+UP*(offset-.14*t**12)
                if i in (0,6):q-=UP*(.256 if k!=2 else 1.32)
                bed.append(q);bc.append(rgb('394553')*rand(.52,1.04))
                if i and j:
                    v=7*j+i
                    quad(bf,v-8,v-1,v,v-7)
            if not j%5 and j<len(course)-3:
                for s in (-1,1):
                    q=p+side*w*s*rand(1.132,1.345)
                    width=rand(.09,.192) if k!=2 else rand(.25,.5)
                    art.lump('Footing','Stream pebble',q-UP*width*.17,(width*.92,width*.57,width*1.22),
                             r.choice(['26394a','384456','263738','3d4d61']),r,.26,6,.45,bands=((-1,.24),(.22,.96),(1,.57)))
            for i,s in enumerate(np.linspace(-1.08,1.08,9)):
                q=p+side*w*(s+.022*sin(j*1.12+i*.345))+top*(.012+.009*sin(j*.914+i*.36))
                sheet.append(q)
                sc.append(rgb('467d91')*(.77+.124*sin(i*1.348+3.455*j)+.36*(1-s*s)))
                tracks[i].append(q+top*.009)
                if i and j:
                    v=j*9+i
                    quad(sf,v-10,v-1,v,v-9)
        art.add('Footing','Undercut channel',bed,bf,bc,False)
        art.add('Seep','Spring over stone',sheet,sf,sc)
        for j in range(18):
            track=tracks[(j*5)%9]
            start=r.randrange(1,len(track)//2-9)+(len(track)//2 if j>=9 else 0)
            surface(art,'Spindrift','Water curl',A(track[start:start+r.randrange(5,10)]),rand(.006,.019),'98cfe0',UP)
        # A continuous thin fan at the lip narrows into separate tongues.
        side=unit(np.cross(vel,UP))
        scale=mouth[-1][3]
        pieces=9 if k==0 else 6
        for j in range(pieces):
            P=[];C=[];F=[];gloss=[]
            s=(j+.5)/pieces*2-1
            arc=vel*(1+rand(-.142,.092))
            shift=rand(-.06,.049)
            for n,t in enumerate(np.linspace(-.035,1.08,23)):
                t0=t*secs
                center=lip+arc*t0-UP*.5*g*t0*t0+side*(scale*s+shift*t+.021*sin(t*5+j*.87))
                tangent=unit(arc-UP*g*t0)
                normal=unit(np.cross(side,tangent))
                w=scale/pieces*(1.32-.55*t+.087*sin(t*13+j))
                for i,x in enumerate((-1.,-.28,.411,1.)):
                    pt=center+side*w*x+normal*(.013*cos(6*t+x*2+j)+.009*sin(t*31+j))
                    P.append(pt)
                    C.append(rgb('729cb2')*(.79+.14*sin(x+4*j+2.7*t)+.21*cos(6*t+j)+.06*cos(22*t+x)))
                    if i==1:gloss.append(pt+normal*.01)
                    if i and n:
                        a=n*4+i
                        quad(F,a-5,a-1,a,a-4)
            art.add("Veil","Falling tongue",P,F,C)
            for a,b in ((0,6),(8,16),(15,21)):
                surface(art,'Spindrift','Silk thread',A(gloss[a:b]),rand(.004,.012),
                        r.choice(['72a8c9','8bcadb','6894b2','bbebf8']),unit(A([0,.52,.76])),side)
        for j in range(29):
            rad=.054+.061*(j%7)+rand(.001,.017)
            a=tau*(j//7)/5+rand(-.14,.085)
            curve=[landing+polar(a+t*.068)*rad+UP*(.032+.007*cos(3*t+a)) for t in range(r.randint(5,14))]
            surface(art,'Spindrift','Underflow curl',A(curve),rand(.006,.027),'9dbac8',UP)
    return data

def samples(art):
    # A reusable ripple and water bead. Local bases are hidden by the
    # importer. Their runtime copies are driven by the measured impact time.
    for j in range(6):
        a=tau*j/6
        arc=rand(.76,1.07)
        curve=[polar(a+arc*t)*(.498+.014*sin(4*t+2*a))+UP*.008*sin(12*t) for t in np.linspace(0,1,15)]
        surface(art,'Ripple','Arc at waterline',curve,.012,'8dc7d7',UP)
    P=[];F=[];C=[]
    for j,(h,rad) in enumerate(((-.59,.05),(-.32,.42),(-.15,.496),(.13,.41),(.49,.117),(.61,.018))):
        for i in range(9):
            a=tau*i/9
            P.append(polar(a)*rad+UP*h)
            C.append(rgb('90d4ed')*(.69+.38*cos(a+5*j)+.23*sin(a+1.6)))
            if j:
                b=(j-1)*9+i;c=(j-1)*9+(i+1)%9
                quad(F,b,b+9,c+9,c)
    for j in range(1,8):F.extend([(0,j,j+1),(45,46+j,45+j)])
    art.add("Pearl","Water pearl",P,F,C)
def spectrum():
    """Seamless, directional ripples. Store two independent slope fields,
    not stills. In-game the eddies travel against the deeper current."""
    import base64,zstandard
    gen=np.random.default_rng(349041)
    n=128
    y,x=np.indices((n,n))*tau/n
    result=[]
    for phase,strength,lateral in ((.1,7.8,-.35),(1.6,4.7,.58)):
        # Integer angular modes close on each edge. Warp the short fronts
        # along the banks and leave the middle smooth enough to catch light.
        u=x+.167*np.cos(2*y+phase+np.cos(x))+.081*np.sin(x-3*y)
        v=y+.056*np.sin(4*x-2*y+phase)+.084*np.cos(3*x+y)+.037*np.cos(5*x+y)
        height=np.zeros_like(u)
        for _ in range(63):
            b=gen.integers(3,27)
            a=round(b*gen.normal(lateral,.31))
            height+=np.cos(u*a+v*b+gen.uniform(0,tau))*b**-1.42
        slope=np.stack([(np.roll(height,1,k)-np.roll(height,-1,k)) for k in (1,0)],axis=-1)
        result.append(np.clip(np.rint(64+strength*slope/np.std(slope[:,:,1])),12,116).astype('u1'))
    packed=base64.b64encode(zstandard.ZstdCompressor(level=14).compress(np.array(result).tobytes())).decode()
    (CLIENT/'RillSpectrumData.luau').write_text('-- Generated from the two travelling slope fields in cavern_runoff.py\nreturn {Size=%d,Slopes="%s"}\n'%(n,packed),encoding="ascii")

def add(art):
    spectrum()
    data=birth(art)
    wet_fractures(art)
    samples(art)
    lines=['-- Fall origins, launch velocities and water level come directly from the Blender guide.','local v=Vector3.new','return {']
    for p,v,g,sec,q in data:
        fmt=lambda a:'v('+','.join('%.5f'%x for x in a)+')'
        lines.append(('    {lip=%s,velocity=%s,gravity=%.5f,seconds=%.6f,impact=%s},')%(fmt(p),fmt(v),g,sec,fmt(q)))
    (CLIENT/'RillPathsData.luau').write_text('\n'.join(lines+['}'])+'\n',encoding='utf-8')
