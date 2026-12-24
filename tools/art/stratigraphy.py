"""Pigmented, weathered fault surface with recessed seams. Y up, Z forward."""
from math import sin, cos, pi, floor, exp
from atmosphere_kit import A,UP,unit,rgb,quad
from relief_craft import X,Z,pinned,Craft
import numpy as np
import random

def norm(t):return max(0,min(1,t))
def sat(t):
    t=norm(t)
    return t*t*(3-2*t)
def gauss(t):return exp(-t*t)
def relief(x,y):
    # Three independent tectonic scales. Rock-forming strata continue across
    # boundaries, including the crest and the reverse faces of the outcrop.
    a=y-.27*x+.075*sin(3*x+y)+.03*cos(7*y-2*x)
    b=.63*x+.57*y+.082*cos(x+3*y)
    f=sin(9*a)+.53*cos(19*a+.1*sin(6*x))+.31*sin(37*a+3*x)
    g=sin(5*b-1.6*y)+.35*sin(14*b+.7*y)
    n=sin(34*x+13*y)*sin(21*y-8*x)+.59*cos(59*a+20*b)+.24*cos(84*b-17*a)
    weather=.63+.12*cos(3*y+4*x)+.25*sin(2*b-4*a)
    undercut=max(0,cos(14*a-3*b)-.64)
    cleft=gauss((.72*sin(4*b+1.5*a)+.12*sin(9*a))/.105)
    return .094*f+.106*g+.021*n-.23*undercut-.061*cleft, (.9+.094*f+.047*g+.112*n+.11*weather-.88*undercut-.32*cleft)
def crown(x):
    h=np.interp(x,[-3.39,-3.15,-2.86,-2.31,-2.08,-1.7,-1.54,-1.22,-1.02,-.52,-.1,.35,.64,1.05,1.23,1.63,1.87,2.4,2.67,2.9,3.34],
        [1.32,1.68,1.84,2.17,2.08,2.31,2.18,1.98,2.66,2.83,3.32,3.23,3.1,2.38,2.24,2.51,2.3,2.37,2.12,1.7,1.35])
    return h+.062*sin(x*17)+.038*sin(x*26)+.028*cos(55*x)

def build(art):
    w=Craft(art,9404)
    r=random.Random(2222)
    choose=r.choice
    u=r.uniform
    def flank(x,y):
        h=crown(x)
        d=relief(x,y)[0]
        footing=.156*gauss((y-.24)/.28)
        cap=.79*sat((y/h-.74)/.26)
        lane=.13*cos(3*x-y)+.054*sin(7*x+y*1.2)
        return .929+d+footing-cap+lane-.46*sat((abs(x)-2.51)/.82)
    # Continuous wall behind all excavations. Its high ribs extend behind the
    # stepped face. Each closure has a back to avoid black gaps during camera moves.
    def tile(g,name,rings,colors):
        rows=len(rings); cols=len(rings[0]);f=[]
        for j in range(rows-1):
            for k in range(cols-1):
                a=j*cols+k
                if (j+k)%2: quad(f,a,a+1,a+1+cols,a+cols)
                else: quad(f,a+1,a+1+cols,a+cols,a)
        p=np.vstack(rings); t=np.vstack(colors)
        edge=list(range(cols-1))+[i*cols+cols-1 for i in range(rows-1)]+list(range(rows*cols-1,(rows-1)*cols,-1))+[i*cols for i in range(rows-1,0,-1)]
        back=p[edge].copy(); back[:,2]=-1.37+.037*np.sin(back[:,0]*13+back[:,1]*3)
        N=len(p)
        for k,b in enumerate(edge):
            j=(k+1)%len(edge)
            quad(f,edge[j],b,N+k,N+j)
        # The back is stitched onto an identical XY grid, so steep notches
        # on the upper edge cannot create concave fan triangles.
        floorp=p.copy()
        floorp[:,2]=-1.37+.037*np.sin(floorp[:,0]*13+floorp[:,1]*3)
        interior=np.ones(N,dtype=bool);interior[edge]=False
        indices=np.empty(N,dtype=int);indices[edge]=N+np.arange(len(edge))
        indices[interior]=N+len(edge)+np.arange(interior.sum())
        for a,b,c in f[:2*(rows-1)*(cols-1)]:f.append((indices[c],indices[b],indices[a]))
        art.add(g,name,np.vstack((p,back,floorp[interior])),f,np.vstack((t,t[edge]*.58,t[interior]*.43)),True)

    for i in (1,2,3):
        cx=(i-2)*2.14
        cy=(1.12,1.78,1.14)[i-1]
        host='Body'+str(i); ore='Ore'+str(i)
        def band(t):
            if i==1:return cy+.52*t+.094*sin(6*t)+.06*cos(12*t)
            if i==2:return cy-.71*t+.12*sin(3*t)+.073*cos(10*t)
            return cy+.41*t+.31*sin(2.6*t)+.06*cos(9*t)
        def halfwidth(t):
            return .014+(.154+.061*sin(t*9+2*i)+.037*cos(t*18-1))*max(.01,1-abs(t)**3)**.48
        def rake(t):
            return .038*sin(27*t+i)+.021*cos(42*t+2*i)+.019*sin(65*t-1)
        def wall(t,y):
            x=cx+t
            v=abs(y-band(t)-rake(t)*.49)
            valley=sat((1.13-abs(t))/.41)*gauss(v/(halfwidth(t)*1.13+.045))
            return flank(x,y)-.157*valley
        rings=[];tones=[]
        # Uniform stitches at ±1.07. Concentrate sample density on the
        # material interfaces, irregularly stagger interior columns.
        ext=[(-1.22,1.07),(-1.07,1.07),(-1.07,1.22)][i-1]
        for j in range(52):
            pts=[];col=[]
            for k in range(53):
                t=ext[0]+(ext[1]-ext[0])*(k+(u(-.16,.16) if k not in (0,52) else 0))/52
                x=cx+t
                y=-.13+(crown(x)+.13)*(j+(u(-.14,.14) if k not in (0,52) and j not in (0,51) else 0))/51
                z=wall(t,y)
                d,tone=relief(x,y)
                bias=norm(.5+.41*cos(4*x-2*y)+.23*sin(5*y-17*x))
                tint=rgb('555360')*(1-bias)+rgb('686258')*bias
                crack=gauss((y-band(t))/(halfwidth(t)*1.22+.042))*sat((1.07-abs(t))/.32)
                ao=(.35+.65*sat((y+.05)/.55))*(1-.59*crack)
                pts.append([x,y,z]);col.append(tint*ao*tone*(1+.064*sin(34*y+21*x)))
            rings.append(pts);tones.append(col)
        tile(host,'Fault face | excavated shale',rings,tones)
        # Rock blades grow in overlapping, inclined strata. The back is buried
        # into the main face, with baked occlusion underneath the overhang.
        for j in range(93):
            t=u(ext[0]+.064,ext[1]-.064); x=cx+t
            y=u(.083,crown(x)-.038)
            if abs(y-band(t))<halfwidth(t)+.031:continue
            large=j<17
            r1=u(.12,.34) if large else u(.037,.184)
            r2=r1*u(.16,.42)
            angle=.24+.37*cos(x+2*y)+u(-.38,.29)
            axis=pinned([u(-.24,.24),.32,1],X*cos(angle)+UP*sin(angle))
            p=A([x,y,wall(t,y)-.069])
            loop=[(r1*cos(a)*u(.84,1.18),r2*sin(a)*u(.74,1.19)) for a in np.linspace(0,2*pi,8,endpoint=False)]
            l=r1*.21+.063
            w.edge(host,'Laminated outcrop',p,loop,[(-.23,.86,.27),(-.012,1,.59),(.031,1.01,.78),(.061,.94,1.05),(l,.84,.89)],
                choose(['625d59','666774','484d58','676572','5c6061','565462']),axes=axis,noise=.09,smooth=False)
        # A trail of broken flakes spread away from each toe. The exposed
        # material lies on its broad face, sinking into the floor at the rear.
        for j in range(93):
            x=cx+u(-1.09,1.09)
            length=(.035+.19*r.random()**3)*(.64+.6*abs(cos(2*x)))
            dz=.66+u(.01,.58)+r.random()**3*.83
            if dz>1.55:length*=.52
            thickness=length*u(.22,.62)
            p=A([x,.061+thickness*.24,dz])
            axis=pinned([u(-.32,.39),1,u(-.31,.27)],X+Z*u(-1.9,1.9))
            loop=[(length*cos(a)*u(.75,1.21),length*sin(a)*u(.43,.88)) for a in np.linspace(0,2*pi,7,endpoint=False)]
            col=choose(['514741','575462','6c6357','5f6361','413c3d','3b3e4c'])
            w.edge(host,'Fractured scree',p,loop,[(-thickness*2,.72,.44),(0,1,.76),(.73*thickness,.88,1.16),(thickness,.5,1.1)],col,axis,noise=.094,smooth=j%3==0)
        # Fine bedding faults follow contours. When the wall curves behind
        # a ridge the crack disappears into it instead of hovering in air.
        for j in range(33):
            t=u(-.92,.52); y=u(.32,crown(cx+t)-.25)
            path=[]
            for n in range(12):
                a=t+n*.034
                x=cx+a
                h=y+.109*n/11+.019*sin(x*11+y)+u(-.011,.011)
                if h>crown(x)-.038 or abs(h-band(a))<.085:break
                path.append([x,h,wall(a,h)+.008])
            if len(path)>3:
                w.line(host,'Hairline silicate',path,[.002+.008*sin(pi*k/(len(path)-1)) for k in range(len(path))],choose(['282732','383338','a99673','3b3744']),4)
        def sheet(start,end,join,height,width,n,distance=0):
            # Two jagged banks shape a fissure. Distinct attached mineral
            # terraces taper towards both ends, with discontinuous glints.
            pts=[];colors=[]
            for j in range(n):
                f=j/(n-1)
                t=start+(end-start)*f
                y0=band(t)+rake(t)+height*f**.8*(1+.08*sin(t*16+i))+join
                breadth=max(.0075,(halfwidth(t) if not width else width)*(.065+.935*sin(f*pi)**.39))
                profile=[];cmap=[]
                for k,s in enumerate([-1,-.82,-.51,-.14,.18,.51,.84,1]):
                    y=y0+s*breadth*(1+.098*sin(42*t+1.1*k)+u(-.032,.032))
                    z=wall(t,y)+(.013+.053*(1-abs(s))+.014*sin(33*t+k*.65))*min(1,.32+14*breadth)+distance
                    x=cx+t
                    tone=(.46 if abs(s)>.84 else .79 if abs(s)>.56 else 1.01)*u(.71,1.24)
                    profile.append([x,y,z])
                    cmap.append(rgb(choose(['eddebb','dbd2bd','fff5cf','ecdcb8','d3c3a9']))*tone)
                pts.append(profile);colors.append(cmap)
            # closed back shell, shares edge positions but sits inside the rock
            top=np.vstack(pts);t=np.vstack(colors);h=len(top);f=[]
            for j in range(n-1):
                for k in range(7):
                    a=j*8+k
                    quad(f,a,a+8,a+9,a+1)
            if end<start:f=[(a,c,b) for a,b,c in f]
            loop=list(range(0,h-8,8))+list(range(h-8,h-1))+list(range(h-1,7,-8))+list(range(7,0,-1))
            if end<start:loop.reverse()
            f=f+[(c+h,b+h,a+h) for a,b,c in f]
            for a,b in zip(loop,loop[1:]+loop[:1]):quad(f,b,a,a+h,b+h)
            art.add(ore,'Vein | native metal',np.vstack((top,top-Z*.153)),f,np.vstack((t,t*.37)),True)
        sheet(-.968,.96,0,0,None,71,.013)
        for j in range(6):
            t=u(-.74,.65)
            height=(1 if j%2 else -1)*u(.22,.48)
            end=t+u(.24,.57) if t<0 else t-u(.26,.64)
            if band(end)+height>crown(cx+end)-.12:height=-height
            sheet(t,end,0,height,u(.012,.036),16)
        for j in range(119):
            t=u(-.919,.914);x=cx+t
            y=band(t)+rake(t)+u(-1.24,1.24)*halfwidth(t)
            p=A([x,y,wall(t,y)+u(.007,.062)])
            sx=u(.019,.087);sy=sx*u(.22,.69)
            axis=pinned([u(-.34,.4),u(.06,.49),1],X+UP*u(-.73,.65))
            loop=[(sx*cos(a)*u(.78,1.2),sy*sin(a)*u(.88,1.3)) for a in np.linspace(0,2*pi,5,endpoint=False)]
            w.edge(ore,'Matrix | cleavage plane',p,loop,[(-.084,.85,.41),(0,1,.68),(.019,.81,1.18),(.028,.63,1.03)],
                   choose(['e2c29f','f5f4e3','dbc999','9393a2','b2b399']),axis,noise=.07)
        for j in range(9):
            angle=j*2*pi/9
            curve=[]
            for k in range(11):
                t=cos(angle)*k*.064+u(-.022,.022)
                y=cy+sin(angle)*k*.061+u(-.036,.036)
                curve.append((cx+t,y,wall(t,y)+.095*(1-k/11)+.017))
            w.line('Cut'+str(i),'Impact | fracture',curve,[.023-.0019*j for j in range(11)],'1b1418',5)

