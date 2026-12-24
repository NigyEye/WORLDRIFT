"""An ancient, three-dimensional yew for the twelve star seals.

The silvered sapwood splits at collars, sweeps in and out of the picture and
tapers under a double clutch at each moving seal. Thin ribs and leaves attach
to the same mesh space as the limb. Nothing relies on a camera-facing plane.
"""
from atmosphere_kit import A, UP, rgb, tesselate, unit, towards
from math import sin, cos, pi, tau
import numpy as np
import random

Z=A([0.,0.,1.])
ZERO=A([0.,0.,0.])


def graft(art,terrain,materials,pivots):
    rng=random.Random(61603)
    r=rng.uniform
    art.export_frames={}
    rest={}
    # The light-coloured cambium appears only at a cut or a split.
    bark=rgb('70536d')
    root=rgb('766b89')
    frost=rgb('426493')
    pearl=rgb('d8eef8')
    bronze=rgb('bc8154')
    steel=rgb('749fce')
    high=rgb('f9d796')
    pulse=rgb('93eefd')
    materials['Bough']=('SmoothPlastic',False,0,1)
    pivots['Bough']=ZERO
    limb='Bough'

    def tube(name,path,tone,sides=8,dim=1,rough=.081,flutes=3):
        q=art.pipe(limb,name,path,tone,steps=sides,flatten=dim,rough=rough,flutes=flutes,light=.23)
        # Occlude the recessed channels, enrich the broken highlights facing up.
        p=q['p'].reshape(-1,sides,3)
        normal=p-np.asarray(path)[:,None,:3]
        normal/=np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),.00001)
        ao=normal@A([-.24,.4,.79])
        g=(.83+.24*ao+.17*np.clip(ao,0,1)**4)
        q['c']=np.clip(q['c'].astype(float)*g.reshape(-1,1),0,255).astype('u1')

    def axis(P,k):
        tangent=unit(P[min(len(P)-1,k+1),:3]-P[max(0,k-1),:3])
        sideways=unit(np.cross(Z,tangent))
        return tangent,sideways,np.cross(tangent,sideways)

    def fibre(name,P,phase,turn,width,sink,tone,N=5):
        S=[]
        for i,knot in enumerate(P):
            u=i/(len(P)-1)
            _,side,normal=axis(P,i)
            twist=phase+u*turn+.175*sin(8.7*u+phase*.6)
            span=(.965+.062*sin(17*u+phase))*sink
            sep=span*min(1,.53+7.5*u,.52+6.6*(1-u))
            p=knot[:3]+knot[3]*sep*(cos(twist)*side+sin(twist)*normal)
            rad=max(.0022,width*knot[3]*(.32+.68*sin(u*pi)**.39))
            S.append([*p,rad])
        tube(name,A(S),tone,N,dim=.82,rough=.031)

    def leaf(p,vec,col,edge,phi,fold=.71):
        # A lancet of folded silver with the tip displaced out of plane.
        length=np.linalg.norm(vec)
        u=unit(vec)
        v=unit(np.cross(Z,u))
        w=unit(np.cross(u,v))
        lateral=v*cos(phi)+w*sin(phi)
        plane=-v*sin(phi)+w*cos(phi)
        thick=length*fold*.143
        mid=p+vec*.46
        tip=p+vec+plane*length*.17
        q=mid+plane*thick
        pts=[p,mid+lateral*length*.208,q,mid-lateral*length*.177,
             mid-plane*thick*.68,tip]
        faces=[]
        for start,end in ((1,2),(2,3),(3,4),(4,1)):
            faces.extend([(0,end,start),(5,start,end)])
        art.add(limb,'Folded lance',pts,faces,[col*.44,edge*.74,edge,col*.86,col*.49,edge],False)

    def spur(base,travel,rad,grain,leafTone,shine,hand):
        out=unit(np.cross(Z,travel))*hand
        reach=np.linalg.norm(travel)
        stem=A([base,base+travel*.32+out*reach*.083,
                base+travel*.737-out*reach*.088+.029*Z,base+travel-.026*Z])
        path=tesselate([(*p,rad*m) for p,m in zip(stem,(1,.648,.42,.159))],3)
        tube('Forked new shoot',path,grain,6,.86)
        for k in range(3):
            idx=[3,6,9][k]
            spread=out*(1 if k!=1 else -1)
            aim=unit(unit(travel)+spread*(.63 if k!=2 else .21)+Z*r(-.34,.23))
            tip=path[idx,:3]
            sz=min(.21,max(.084,reach*r(.31,.52)))
            leaf(tip,aim*sz,leafTone,shine,r(-.78,.78))
            if k!=0:continue
            # Fork at the thickest node. Small scale arc, with its own terminal bud.
            forkDir=unit(spread*.68+unit(travel)*.67)*sz*.93
            fork=tesselate([(*tip,rad*.48),(*(tip+forkDir*.683+out*.047),rad*.27),(*(tip+forkDir),.0042)],2)
            tube('Nodal fork',fork,grain,5,.95)
            leaf(fork[-1,:3],unit(forkDir+.03*Z)*sz*.72,leafTone,shine,.451*hand)

    # The trunk's heart passes through the star. The laterals all originate at
    # actual stations of the trunk to preserve continuity from an oblique angle.
    stem=[(-.294,-2.899,-.56,.034),(.003,-2.542,-.4,.202),
          (-.148,-2.023,-.503,.17),(-.057,-1.545,-.468,.155),
          (.086,-1.121,-.432,.139),(.126,-.72,-.534,.173),
          (.016,-.382,-.466,.157),(0,0,-.418,.184),
          (-.017,.473,-.448,.135),(.048,.801,-.476,.127),
          (.024,1.158,-.396,.118),(-.027,1.558,-.523,.083),
          (.095,2.13,-.41,.039),(.047,2.63,-.52,.012)]
    trunk=tesselate(stem,5)
    tube('Hollow heartwood',trunk,root,14,1.03,.185,5)
    for i in range(6):
        fibre('Silvered root seam',trunk,i*tau/6,4.181,.27 if i%2 else .17,1.01,
              [steel,bark,pearl,bronze,rgb('b58f91'),frost][i],7)
    for i in range(2):
        fibre('Exposed knot grain',trunk[12:59],1.22+i*1.04,-.75,.066,1.1,[high,pulse][i])
    # Root anchorage. Arch over the bottom of the tree and wind back under it.
    for sign in (-1,1):
        for j in range(3):
            a=trunk[7+j*3,:3]
            reach=.41+.273*j
            z=a[2]-.148*j
            path=tesselate([(*a,.119-j*.018),(sign*.19,a[1]-.177,z+.22,.106-j*.013),
                        (sign*(reach*.6),-2.606+j*.056,z+.147,.058),
                        (sign*(reach*.66),-2.812+j*.037,z-.033,.033),
                        (sign*reach,-2.936+j*.065,z-.075,.0058)],4)
            tube('Exposed buttress',path,root*.94 if sign==1 else bark,8,.91)
            fibre('Whorl',path,1.39,-2.1*sign,.28,1.12,steel if sign==1 else bronze,5)
    for sign in (-1,1):
        for j,idx in enumerate((55,59,61)):
            axis1=A([sign*r(.16,.29),.344-.062*j,r(.057,.234)])
            spur(trunk[idx,:3],axis1,.036-.005*j,root,steel,pulse,sign)

    # Bend around the neighbouring seals, keeping an open interval in the centre.
    # X of the knots is mirrored. Z never comes from screen coordinates.
    paths=[
        [(.28,-2.388,-.26),(.51,-2.451,-.47),(.85,-2.328,-.523),(1.061,-2.183,-.31)],
        [(.334,-1.835,-.63),(.915,-1.439,-.873),(1.526,-1.318,-.696),
         (2.079,-1.239,-.407),(2.702,-1.364,-.274),(2.968,-1.521,-.37)],
        [(.464,-.894,-.641),(1.428,-.812,-.518),(2.419,-.568,-.928),
         (3.109,-.582,-.716),(3.799,-.176,-.306),(4.43,-.068,-.434)],
        [(.41,-.526,-.312),(.776,-.389,-.282),(1.137,-.221,-.547)],
        [(.547,1.012,-.657),(1.208,1.128,-.793),(1.885,1.177,-.474),
         (2.413,1.277,-.347),(2.981,1.558,-.533)],
        [(.217,1.526,-.297),(.48,1.652,-.491),(.764,1.811,-.546)]]
    for number,way in enumerate(paths):
        for which,sign in enumerate((-1,1)):
            tag=2*number+which+1
            limb='Graft%02d'%tag
            materials[limb]=('SmoothPlastic',False,0,1)
            pivots[limb]=ZERO
            cool=sign>0
            tones=[frost,steel,pulse,rgb('6288bd')] if cool else [bark,bronze,high,rgb('d8ac9d')]
            x0=[5,10,20,25,45,50][number]
            a=trunk[x0,:3]
            goal=A([*terrain[number][which],-.239])
            length=np.linalg.norm(goal-a)
            out=unit(goal-a)
            side=unit(np.cross(Z,out))
            normal=unit(np.cross(out,side))
            art.export_frames[limb]=(a,A([out,side,normal]))
            rest[limb]=(a,length,tag)
            radius=[.082,.114,.124,.088,.101,.084][number]
            knots=[[*a,radius*1.19]]
            for j,(x,y,z) in enumerate(way):
                u=(j+1)/(len(way)+1)
                knots.append((x*sign,y+sign*.061*sin(u*tau+number*2.514),
                    z+.133*cos(2*tau*u+tag*.843),
                    radius*(1-.646*u)*r(.93,1.08)))
            knots.append((*goal,.022))
            path=tesselate(knots,5)
            tube('Gnarled limb',path,tones[0],10,dim=.987,rough=.127,flutes=4)
            # Deep helical grain with an independent, trailing tendril.
            fibre('Outer root cord',path,.57*tag,sign*4.06,.378,.99,tones[1],6)
            fibre('Dark bark ridge',path,2.1+.57*tag,sign*4.06,.287,1.021,tones[0]*1.186,6)
            fibre('Exposed sapwood',path,4.35+.57*tag+(.385 if tag==3 else -.478 if tag==6 else 0),sign*4.06,.139,1.043,tones[2],5)
            fibre('Crystal thread',path,1.36+(.27 if tag==6 else 0),-sign*1.03,.076,1.143,tones[2],5)
            # A counter-winding vine, anchored at both ends.
            stations=[]
            for j,row in enumerate(path):
                t=j/(len(path)-1)
                d,s,n=axis(path,j)
                w=radius*(.29+1.23*sin(t*pi))*sin(t*pi)
                a1=sign*(t*tau*1.266+tag*.713+(.52 if tag in (6,7) else 0))
                pos=row[:3]+(s*cos(a1)+n*sin(a1))*(w+row[3]*.54)
                stations.append([*pos,radius*(.12+.114*(1-t))])
            tube('Lacing vine',stations,tones[3],6,.77,.067)
            # The leaf spurs grow off alternating sides of the actual limb.
            qty=(2,4,6,2,4,2)[number]
            for j in range(qty):
                k=round((.157+.533*(j+r(.15,.55))/qty)*(len(path)-1))
                p=path[k,:3]
                d,s,n=axis(path,k)
                hand=1 if (tag+j)%2==0 else -1
                travel=unit(d*.68+hand*s*r(.51,1.31)+n*r(-.64,.72))*r(.234,.539)*min(1,length*.607)
                spur(p,travel,path[k,3]*.386,tones[1],tones[0]*1.087,tones[2],hand)
                # Ovoid bud with a short glint cut into its leading face.
                knot=path[k,3]
                bud=p+unit(travel)*knot*.83+Z*(.62*knot)
                art.lump(limb,'Cambium knot',bud,(knot*.625,knot*.719,knot*.574),tones[1],rng,n=6,smooth=True)
                art.lump(limb,'Moon dew',bud+Z*(.393*knot),(knot*.289,knot*.429,knot*.349),tones[2],rng,n=5)
            # Two bifurcating jaws vanish under the jewel rather than stopping
            # one radius short of it. One catches the key and one falls into shade.
            base=path[-max(4,int(.21*len(path))),:3]
            for hand in (1,-1):
                pad=base*.42+goal*.58+side*(.138*hand)+Z*.036
                hook=tesselate([(*base,.043),(*pad,.03),
                    (*(goal+side*(.068*hand)-out*.056),.016),(*goal,.006)],4)
                tube('Seal cradle',hook,tones[1] if hand==1 else tones[3],6,.76)
                fibre('Fillet',hook,1.024,.744,.32,1.05,tones[2])
    # Star seed in a wooden setting. A genuine convex lens viewed side-on.
    limb='Bough'
    for k in range(2):
        for hand in (-1,1):
            S=[]
            for j in range(22):
                t=pi*j/21
                span=.204+.114*k
                a=t+pi*.08+(.0 if hand==1 else pi)
                p=A([span*cos(a),span*1.11*sin(a),-.225+.108*sin(t*2+.045)*hand])
                S.append((*p,.009+(.036 if k==0 else .024)*sin(t)**.63))
            tube('Split halo',S,pearl if k==0 else bronze,7,dim=.793)
    for k in range(8):
        a=k*tau/8
        end=A([cos(a),sin(a),-.33])*(.385 if k%2==0 else .237)
        leaf(A([0.,0.,-.077]),end,steel,pearl,pi/8,1.664)
    art.lump(limb,'Heart of the tree',(0.,0.,-.062),(.128,.155,.135),high,rng,n=8)
    art.lump(limb,'Pearl',(0.,.024,.046),(.079,.111,.084),pearl,rng,n=7)
    return rest
