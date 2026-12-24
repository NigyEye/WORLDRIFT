"""An original fracture grotto. The glass, cut seams, blooms, streamlets,
reflections and host rock stay as separate editable objects in the master.
"""
from atmosphere_kit import Atelier, A, UP, rgb, tesselate, quad, unit, towards, polar
from math import sin,cos,tau,pi,sqrt
import numpy as np
import random

art=Atelier('FaultGrotto')
rng=random.Random(1930457)
rand=rng.uniform
pick=rng.choice
water=-5.43
sill=-4.2
eye=A([0,4.2,13.42])
# x, z, height, radius, asymmetric lean, tint
roots=[
    (-5.26,-1.92,7.36,1.31,-.27,.086,0),(5.27,-1.26,6.83,1.14,.29,.118,1),
    (-3.82,-4.29,4.59,.78,-.16,-.28,1),(4.1,-5.7,5.51,.91,.14,-.12,2),
    (-6.89,2.1,3.03,.82,-.4,-.085,2),(6.48,2.54,3.65,.91,.34,-.03,0),
    (-8.78,-8.07,5.36,1.21,.32,-.1,1),(9.9,-8.25,4.68,.74,-.13,-.17,1),
    (-3.61,-18.48,3.95,.824,-.32,-.125,2),(7.7,-20.4,6.6,1.19,.25,.19,1),
    (12.74,-3.3,8.52,1.65,-.18,.06,2),(-13.53,-3.53,7.3,1.52,.38,.03,2)]
tints=[('101d32','325773','a5d6e0','5cb0cb'),('191e38','3b4e6d','b1cce3','769fbc'),('201c35','434461','aeafd2','827fa8')]

def flake(layer,name,curve,width,tint,norm):
    pts=[];faces=[];cols=[]
    for i,p in enumerate(curve):
        tangent=curve[min(len(curve)-1,i+1)]-curve[max(0,i-1)]
        side=unit(np.cross(norm,tangent))
        t=i/(len(curve)-1)
        w=width*(.13+.87*sin(t*pi))
        pts.extend([p-w*side,p+w*side])
        cols.extend([rgb(tint)*(.5+.32*sin(t*pi)),rgb(tint)])
        if i:quad(faces,2*i-2,2*i-1,2*i+1,2*i)
    art.add(layer,name,pts,faces,cols,False)

def prism(p,h,r,lean,tint,grade):
    # One habit per crystal. The crown grows at an oblique angle. Uneven
    # secondary fracture planes cross through the translucent body.
    dark,mid,tip,edge=map(rgb,tints[tint])
    side=unit(A([1.,-lean[0],0.]))
    pole=A([lean[0],1.,lean[1]])
    axis=unit(pole)
    binorm=np.cross(side,axis)
    n=pick((5,6,6,7))
    twist=rand(0,tau)
    az=[twist+tau*(j+rand(-.132,.132))/n for j in range(n)]
    length=[rand(.79,1.14) for j in range(n)]
    start=p-UP*.13
    rings=[];F=[];P=[];C=[]
    bend=side*r*rand(-.374,.41)
    full=grade<2
    for ring,(t,s) in enumerate(((0,.53),(.174,.821),(.641,1),(.84,.72)) if full else ((0,.58),(.69,1))):
        row=[]
        for j,a in enumerate(az):
            a+=.037*ring
            v=side*cos(a)+binorm*sin(a)
            q=t if ring==0 else t+.049*cos(a)+rand(-.05,.05)
            if ring==3:q+=.045*sin(a)
            pt=start+pole*h*q+v*r*s*(length[j]+rand(-.047,.046))+bend*q*q
            row.append(pt);P.append(pt)
            col=towards(mid,edge,.24) if ring==0 else mid
            if ring>=2:col=towards(col,dark,.72 if ring==2 else .26)
            if ring==3 and (j+1)%3==0:col=towards(col,tip,.45)
            C.append(col*rand(.66,1.16))
            if ring:
                a1=ring*n+j;b1=ring*n+(j+1)%n
                quad(F,a1-n,a1,b1,b1-n)
        rings.append(row)
    apex=start+pole*h+bend+binorm*r*rand(-.42,.51)
    P.append(apex);C.append(tip*.74)
    offset=(len(rings)-1)*n
    for j in range(n):
        F.append((j+offset,len(P)-1,(j+1)%n+offset))
    for j in range(1,n-1):F.append((0,j,j+1))
    art.add('Crystal' if full else 'Chips','Beryl prism',P,F,C,False)
    if not full:return
    # Split the upper edges into bright and shadow facets. Use the actual
    # end vertices to keep edge glints attached at all viewing distances.
    for j in range(n):
        left,right=(j+1)%n,j
        normal=unit(np.cross(rings[2][right]-rings[1][right],rings[2][left]-rings[1][right]))
        if np.dot(normal,eye-rings[2][j])<-.04:continue
        crest=rings[3][j]
        plateau=rings[3][left]
        shoulder=rings[2][j]
        floor=rings[1][j]
        lip=towards(crest,apex,rand(.29,.83))
        facet=[crest,lip,plateau,shoulder]
        art.add('Facet','Bevel return',A(facet)+normal*.009,[(0,1,2),(0,2,3)],[tip*.46,tip,mid,mid*.42],False)
        if grade==0 or j%2==1:
            run=[towards(shoulder,crest,.52),crest,towards(apex,crest,.14)]
            flake('Lustre','Wet cap',A(run)+normal*.013,.012*r+.004,tip*rand(.56,.88),normal)
        if grade==0:
            sheen=rand(.24,.76)
            flake('Lustre','Cold bevel',A([floor,towards(floor,shoulder,sheen),shoulder])+normal*.012,
                  .006+.007*r,edge*rand(.47,.87),normal)
            # Uneven chipped lens with two internal fault lines.
            a=rand(.12,.48)
            def onglass(u,v):
                return towards(towards(floor,rings[1][left],u),towards(shoulder,rings[2][left],u),v)
            field=[onglass(.02,a+.06),onglass(.61,a+.24),onglass(.41,a+.355),onglass(.77,a+.43),onglass(.95,a+.51)]
            flake('Fissure','Feather fracture',A(field)-normal*.033,.027,edge*.88,normal)
            flake('Lustre','Chipped rim',A(field[:3])+normal*.041,.014,tip*.87,normal)
            sprig=[field[1],onglass(.43,a+.1),onglass(.74,a+.045)]
            flake('Lustre','Feather return',A(sprig)+normal*.021,.012,edge*.94,normal)
            cut=[onglass(.08,.14),onglass(.52,.46),onglass(.61,.76),onglass(.23,.66)]
            art.add('Facet','Refracted face',A(cut)-normal*.051,[(0,1,2),(0,2,3)],[mid,edge,mid*.31,dark],False)
            # Keep internal growth striations in the actual triangular faces.
            # The shallow V is the plane where the two triangles meet.
            veins=random.Random(int(abs(floor[0]*19812-floor[2]*734)))
            def tri(u,v):
                if u>v:
                    return floor*(1-u)+rings[1][left]*(u-v)+rings[2][left]*v
                return floor*(1-v)+shoulder*(v-u)+rings[2][left]*u
            for line in range(7):
                x=(line+veins.uniform(.195,.714))/7
                y=veins.uniform(.071,.775)
                length=veins.uniform(.039,.192)
                pts=[tri(x+t*.035,y+length*t)+normal*.011 for t in (0,.34,.58,1)]
                flake("Inclusion","Twin lamella",A(pts),veins.uniform(.003,.011),
                      towards(mid,tip,veins.uniform(.08,.38)),normal)
            for k in range(3):
                x0=veins.uniform(.118,.394)
                y0=.054+.18*k+veins.uniform(.002,.047)
                run=[tri(x0+u*.44,y0+u*.276+.034*sin(u*8.6+k))+normal*(.016+.004*k) for u in np.linspace(0,1,7)]
                flake("Inclusion","Capillary fracture",A(run),.005+r*.002,tip*.85,normal)
                stem=towards(run[3],run[4],.03)+normal*.011
                q=tri(x0+.194,y0+.239)+normal*.043
                flake("Inclusion","Splinter",A([stem,towards(stem,q,.59)+UP*.042,q]),.008,tip,normal)
            y=veins.uniform(.12,.32)
            facet=[tri(.035,y),tri(.324,y+.06),tri(.413,y+.183),tri(.161,y+.103)]
            art.add("VeilShard","Transmitted wedge",A(facet)-normal*.019,[(0,1,2),(0,2,3)],[mid,edge,mid*.82,dark],False)
            for i in range(3):
                v=(i+1)*.243
                path=[tri(u,v+.048*(1-cos(u*2.52)))-normal*.037 for u in (.11,.26,.54,.88)]
                flake('Fissure','Glacial band',A(path),.012,edge*.67,normal)
    # A skewed luminous sliver, not a second full pyramid.
    core=[start+side*r*.26,start+pole*h*.19-side*r*.47,start+pole*h*.46+side*r*.23,
          start+pole*h*.69+side*r*.12,start+pole*h*.21+binorm*r*.38]
    art.add('Fissure','Trapped radiance',core,[(0,1,4),(1,2,4),(2,3,4)],[edge,mid,tip,mid*.49,edge],False)

def groups():
    for k,(x,z,h,r,ix,iz,color) in enumerate(roots):
        y=water-.05 if k<6 else water+.24
        at=A([x,y,z])
        art.lump('WetBanks','Beryl bed',at,(r*1.52,r*.64,r*1.22),'44505f',rng,.42,8,.6)
        prism(at,h,r,(ix,iz),color,0 if k<6 else 1)
        for j in range(4 if k<6 else 3):
            a=tau*(j+.21)/4+rand(-.4,.4)
            offset=polar(a)*r*rand(.6,1.17)
            angle=polar(a)*rand(.23,.6)
            center=at+offset
            slope=ix*.82+angle[0]
            slope=min(slope,.13) if x<0 else max(slope,-.13)
            prism(center,h*rand(.32,.68),r*rand(.36,.65),(slope,angle[2]*.74),color,1)
        for j in range(18 if k<6 else 9):
            a=rand(0,tau)
            mark=at+polar(a)*r*rand(.76,1.75)-UP*(.24 if k>=6 else 0)
            prism(mark,h*rand(.057,.215),rand(.094,.277)*r,(ix+cos(a)*.38,iz+sin(a)*.51),color,2)

def outcrop():
    # A skewed, stepped headland. A quiet shelf supports the character's feet.
    # No radial trim or regular polygon. Deep overhang on the downstream end.
    contour=A([(-3.2,-1.7),(-1.4,-2.16),(-.78,-1.88),(.58,-2.61),(2.62,-2.46),(3.8,-1.4),
               (3.43,-.26),(3.53,.61),(2.9,1.31),(1.6,1.23),(.86,1.72),(.61,1.52),
               (-.81,1.75),(-1.43,2.52),(-2.01,2.7),(-2.65,2.04),(-2.81,.84),(-3.6,.6),(-3.82,-.79)])
    P=[A([0,sill,0])];C=[rgb('161f27')];F=[]
    n=len(contour)
    for k,(ratio,elev,pig) in enumerate(((.39,0,'454e58'),(.82,-.047,'444d59'),(.95,-.13,'465164'),(1.02,-.35,'323946'),(.89,-.59,'222833'),(1.06,-.66,'324255'),(1.18,-1.42,'202b36'))):
        for j,(x,z) in enumerate(contour):
            r=ratio if k==0 else ratio*rand(.967,1.041)
            y=sill if k==0 else sill+elev+rand(-.059,.024)*min(k,3)
            point=[r*x,y,r*z]
            P.append(point);C.append(rgb(pig)*rand(.7,1.19)*(.72 if k==0 else 1))
            m=1+k*n+j;o=1+k*n+(j+1)%n
            if k==0:F.append((0,o,m))
            else:quad(F,m-n,o-n,o,m)
    art.add('Footing','Shale spit',P,F,C,False)
    for j in (1,5,8,11,14,16,17):
        rim=A(P[1+n*2+j])
        a=A(P[1+n+j]);cut=towards(rim,a,.55)-UP*.027
        bank=A(P[1+n*3+j])
        s=.14*(rim-a)
        s=A([-s[2],0,s[0]])
        art.add('Footing','Split seam',[rim+s,rim-s,cut,bank],[(0,1,2),(0,3,1)],[30,39,47],False)
    for i in range(39):
        j=pick([1,3,4,6,9,13,16,18])
        r=rand(.16,.68)
        point=A(P[n*5+j])+polar(rand(0,tau))*.27+UP*rand(-.24,.14)
        art.lump('WetBanks','Abraded scarp',point,(r*1.17,r*.62,r),pick(['515b5c','42464d','40494e']),rng,.28,6,.47,[(-1,.82),(.52,1),(1,.56)],False,.29)
    for i in range(65):
        j=rng.randrange(n);r=rand(.046,.23)
        b=A(P[n+j+1]);v=A(P[1+(j+1)%n+n])
        pos=towards(b,v,rand(.061,.94))
        art.lump('Footing','Ravel',pos,(r,r*rand(.22,.53),r*.78),pick(['4a5662','555d60','212b36']),rng,.22,5,.51,[(-1,.64),(.55,1),(1,.49)],False,.24)
    # A seam of thin, directionally bedded rock links the promontory
    # to the bank behind it without obstructing the foreground water.
    for j in range(8):
        s=j/8
        center=(2.76+s*4.9,water+.19+sin(j*3.1)*.067,-1.83-s*5)
        art.lump('WetBanks','Shale neck',center,(rand(.73,1.52),rand(.27,.44),1.41),'34444e',rng,.18,7,.69,[(-1,.82),(.44,1),(1,.5)],False,.12,axis=.21)

def ribs():
    # Receding banks and overhead faults. The central line behind the face
    # stays dark. Silhouettes step down to the distant throat of the cave.
    for side in (-1,1):
        for j in range(22):
            d=j/21
            x=side*(11.2+sin(8*d+.87*side)*1.48+4.4*d)
            z=4.5-2*j
            p=A([x,water+rand(-.65,.03),z])
            art.lump('WetBanks','Waterline basalt',p,(rand(2.1,3.8),rand(1.45,3.9),rand(2.31,4.7)),
                     pick(['283a44','243339','263338','303c4a']),rng,.69,9,.36,strata=.27)
            for h in range(2):
                at=p + A([side*rand(1.6,4.5),4.8+h*6.3,rand(-.9,.9)])
                art.lump('Gneiss','Inclined stratum',at,(rand(4.5,6.6),rand(5.5,8.82),rand(3.57,5.46)),
                          pick(['1f3038','27383f','243339','192537','1a2531']),rng,.49,9,.44,strata=.36,axis=-.57*side)
            for k in range(6):
                s=rand(.31,1.72)
                at=p+A([-side*rand(1.16,4.7),rand(.06,.68),rand(-1.32,1.24)])
                art.lump('WetBanks','Foreshore blocks',at,(s*1.32,s*.82,s),
                          pick(['354958','273c44','3d4951','344555']),rng,.41,7,.63,[(-1,.72),(.41,1),(1,.46)],False,.32)
        for k in range(18):
            r=rand(.29,1.21)
            x=side*rand(5.3,10.96)
            p=(x,water-.11,rand(-2.51,6.35))
            art.lump('WetBanks','Forewater scree',p,(r*1.14,r*.83,r),'374454',rng,.43,7,.43)
    # A natural arch far up-stream with a single ragged opening.
    for i in range(18):
        x=i*1.76-14.74
        rise=9.6*max(0,1-((x-1.6)/13.56)**2)**.71
        at=(x,water+rise+2.48,-17+sin(i*.46)*.84)
        art.lump('Gneiss','Rock bridge',at,(rand(2.13,3.64),rand(1.89,3.42),rand(2.17,4.51)),
                  pick(['202f3b','2c424a','273842']),rng,.41,8,.61,strata=.37)
    for i in range(24):
        x=rand(-15,15); z=rand(-22,-7.2)
        y=rand(7.7,11.31)
        art.lump('Gneiss','Vault',(x,y,z),(rand(3.4,6.7),rand(2.35,4.24),rand(3.45,8.12)),'1f2c39',rng,.32,9,.53,strata=.42)
    for i in range(165):
        x=rand(-13,15);z=rand(-20,-8.4)
        h=rand(.4,3.16)
        p=A((x,rand(6.6,7.56),z))
        r=rand(.061,.32)*h
        to=p-A([rand(-.23,.23),h+1.12,.154*sin(4.5*i)])
        art.pipe('Teeth','Dripstone',[[*(p+UP*2.35),r*1.34],[*p,r*1.28],[*towards(p,to,.42),r*.85],[*towards(p,to,.87),r*.19],[*to,r*.033]],
                 pick(['2c4451','243847','1c2b39']),5,rough=.121,flutes=2)
    for j in range(16):
        x=-19.5+j*2.6
        art.lump('Abyss','Cave throat',(x,1.8,-36),(5.27,11.3,4.58),'192834',rng,.39,8,.51)
    for i in range(38):
        x=rand(-11.48,12.6); z=rand(-33,-23)
        if abs(x-.7)<1.9:continue
        h=rand(.7,3.8);r=rand(.36,1.44)
        point=A([x,water-.23-.0115*i,z])
        art.pipe('Teeth','Far spindle',[[*point,r],[*(point+UP*h*.47),r*.48],[*(point+UP*h),r*.08]],'344758',6,rough=.184,flutes=3)

def cave_water():
    # Physical width changes around banks and crossing. Depth colour is
    # calculated at the vertices, overlaid with a small moving normal atlas.
    P=[];C=[];F=[]
    n=72; m=38
    for j in range(n):
        t=j/(n-1)
        z=-38+46*t
        center=sin(9*t)*1.48+cos(6.7*t)*.92
        r=9.6+1.24*sin(19*t+.91)+.97*cos(4.5*t)
        for i in range(m):
            u=i/(m-1)
            x=center+r*(2*u-1)+rand(-.066,.066)
            q=z+rand(-.117,.117)
            y=water+sin(x*2.7+q*.5)*.009+rand(-.008,.008)
            c=rgb('102b31')*.83
            c+=rgb('244651')*max(0,(abs(2*u-1)-.49)*1.74)
            for x1,z1,height,w,ix,iz,color in roots:
                d=((x-x1)**2+(q-z1)**2)/w**2
                c+=rgb(tints[color][1])*.242*np.exp(-d*.36)
            P.append([x,y,q]);C.append(c*rand(.94,1.06))
            if i and j:
                v=m*j+i
                quad(F,v-m-1,v-1,v,v-m)
    art.add('Pool','Cold meander',P,F,C)
    # Fine, oblique wavelets break up each reflected core. Thin interruptions
    # rather than stylized diamonds. An adjacent lower lobe softens the penumbra.
    gl=random.Random(434386)
    for i,(x,z,h,r,ix,iz,col) in enumerate(roots):
        c=rgb(tints[col][2])
        for k in range(53 if i<6 else 14):
            u=gl.uniform(.04,1.)
            virtual=A([x+ix*u*h,water-u*h,z+iz*u*h])
            point=towards(eye,virtual,(eye[1]-water)/(eye[1]-virtual[1]))
            point[1]=water+gl.uniform(.024,.037)
            point[0]+=gl.uniform(-.635,.631)*r
            length=gl.uniform(.059,.397)*r*(1.12-.43*u)
            axis=polar(gl.uniform(-.18,.27))
            tone=c*gl.uniform(.46,.867)*(1-.32*u)
            a=gl.uniform(-pi,pi)
            curve=[point+axis*length*t+A([0,.0036*cos(3*t+a),.016*sin(4*t+a)]) for t in np.linspace(-1,1,6)]
            flake('Refraction','Broken reflection',A(curve),gl.uniform(.006,.021),tone,UP)
    # Reserve the same portion of the random sequence for the distant banks.
    for i in range(len(roots)):
        for _ in range((42 if i<6 else 19)*7):rand(0,1)
    # Channels are irregular between rock lips. Narrow strips of foam
    # follow their own curved path into the lower pool.
    for k,raw in enumerate([
        [(-10.04,-.77,-9.6,.68),(-9.45,-1.23,-8.32,.74),(-8.97,-2.16,-7.42,.51),(-8.63,-3.78,-7.14,.36),(-8,-3.98,-6.8,.47),(-7.3,-4.21,-6.81,.5),(-6.77,-5.43,-6.28,.56)],
        [(12.1,.46,-12,.77),(10.1,.11,-11,.59),(9.82,-2.77,-10,.43),(9.32,-3.03,-9.62,.76),(8.44,-3.25,-8.44,.58),(7.63,-4.85,-7.21,.34),(6.44,-5.43,-6.43,.67)],
        [(1.49,-1.74,-20,1.09),(.99,-2.11,-19,1.4),(.38,-4.76,-18,.9),(-.56,-4.93,-16,1.33),(-.2,-5.43,-14,1.85)],
        [(-3.33,-4.68,-1.82,.17),(-3.13,-4.76,-1.27,.246),(-3.43,-5.02,-.46,.21),(-3.74,-5.4,.15,.23),(-3.87,-5.43,.67,.26)]
    ]):
        for x,y,z,r in raw[:-1]:
            depth=max(.31,(y-water)*.62)
            art.lump('WetBanks','Rill bed',(x,y-.97*depth-.14,z),(r*2.26,depth,r*2.61),'344153',rng,.12,7,.6)
        course=tesselate(raw,6)
        P=[];C=[];F=[];tracks=[[],[],[]]
        for j,(x,y,z,w) in enumerate(course):
            p=A([x,y,z])
            direction=unit(course[min(j+1,len(course)-1),:3]-course[max(0,j-1),:3])
            side=unit(np.cross(direction,UP))
            top=unit(np.cross(side,direction))
            for i,a in enumerate((-.92,-.38,.05,.46,.91)):
                point=p+side*(w*a*(1+sin(j*.8)*.16))+top*rand(.002,.021)
                P.append(point)
                C.append(rgb('5c96b7')*rand(.43,1.21))
                v=5*j+i
                if i and j:quad(F,v-6,v-1,v,v-5)
                if i in (1,2,3):tracks[i-1].append(point+top*.02)
        art.add('Seep','Falling brook',P,F,C)
        for i,tr in enumerate(tracks):
            for ix in range(0,len(tr)-6,8):
                # Width varies along the fall; pin to the sheet.
                flake('Refraction','Foam streak',A(tr[ix:ix+7]),rand(.019,.046),rgb('88c2e6')*rand(.6,1.21),A([0,.66,.68]))
        base=course[-1,:3]
        for j in range(7):
            a=rand(0,tau)
            points=[base+UP*.04+polar(a+t*.117)*(.138+j*.12) for t in range(8)]
            flake('Refraction','Pocket eddy',A(points),.016,'43788e',UP)

def garden():
    for k in range(15):
        p=A([rand(-8.5,8.5),water-.17,rand(-9,5)])
        if abs(p[0])<3.86: continue
        r=rand(.44,1.15)
        art.lump('WetBanks','Mineral island',p,(r,r*.71,r*.68),'44525d',rng,.24,7,.39)
        for j in range(7):
            at=p+polar(rand(0,tau))*r*.26+UP*r*.56
            height=rand(.09,.39); w=rand(.014,.028)
            q=at+polar(rand(0,tau))*height*.37+UP*height
            art.pipe('Teeth','Stone fern',[[*at,w*1.36],[*q,w]],'366366',4)
            art.lump('Lustre','Silicified dew',q,(w*1.53,w*2.45,w*1.32),'57929e',rng,.08,4,.51,[(-1,.52),(.18,1),(1,.42)])

def spillway():
    # Bed rock continues under the near bank. A seam between the strata
    # carries seepage towards a short cascade. Keep the footing dry.
    for j in range(13):
        x=-2.85+j*.477
        z=1.69+.66*np.exp(-((x+1.54)/.87)**2)-.35*(x>1.45)
        for k in range(2):
            h=rand(.38,.57)
            center=A([x,water+.12+k*.27+.028*cos(j*2.35)-.031*(k==0 and j%2),z-.42+.11*(1-k)])
            art.lump('Footing','Runout stratum',center,(rand(.58,1.12),h,rand(.66,.88)),
                pick(['233240','1b2b35','2b3c4d','1a2a3a']),rng,.26,7,.64,
                [(-1,.8),(.46,1),(.89,.81),(1,.57)],False,.18,axis=-.05)
    for i in range(28):
        x=rand(-3.13,3.8)
        z=rand(1.38,1.85)+.68*np.exp(-((x+1.58)/.96)**2)
        r=rand(.083,.358)
        art.lump('Footing','Water table gravel',(x,water-.25*r,z+.25),(r*1.41,r*.72,r*.91),
                 pick(['3d5167','26343e','273d4c']),rng,.37,6,.56)
    # The new flows continue above and below the rim. Keep the centre
    # of each impact pool open, so the water reaches the lower surface.
    # Wet flint and splinters caught at the edge where water slows down.
    for i in range(23):
        center=pick([(-3.16,2.23),(2.42,1.68),(-4.3,1.04),(3.25,.66),(-1.74,2.73)])
        p=A((center[0]+rand(-.43,.44),water+rand(-.01,.026),center[1]+rand(-.115,.35)))
        radius=rand(.09,.34)
        if abs(p[0]+1.49)<.65 and p[2]>2.64:continue
        if abs(p[0]-2.98)<.64 and p[2]>1.51:continue
        for j in range(rng.randint(2,5)):
            a=rand(0,tau)
            at=p+polar(a)*radius*.42
            art.lump('Footing','Flooded shale',at,(radius*.84,radius*.79,radius),pick(['2d4652','394f5a','3c5664']),
                     rng,.49,5,.43,[(-1,.9),(.53,1),(1,.62)],False,.29)
            radius*=rand(.72,.93)

def main():
    outcrop();ribs();groups();cave_water();garden();spillway()
    import cavern_runoff
    cavern_runoff.add(art)
    from relief_clearance import separate
    separate(art,{'WetCut','Refraction','Spindrift','Lustre','Fissure','Inclusion','Facet','VeilShard'})
    art.export({
        'Inclusion':('Neon',False,0,.42),'VeilShard':('SmoothPlastic',False,.12,.43),
        'Veil':('SmoothPlastic',False,.055,.406),'Spindrift':('Neon',False,0,.42),
        'Ripple':('Neon',False,0,1),'Pearl':('Neon',False,0,1),
        'WetCut':('SmoothPlastic',False,.16,.12),
        'Footing':('Slate',True,.043,0),'WetBanks':('Rock',True,.072,0),
        'Gneiss':('Slate',True,.037,0),'Teeth':('Rock',False,.04,0),'Abyss':('Rock',False,0,0),
        'Crystal':('SmoothPlastic',False,.083,.189),'Chips':('SmoothPlastic',False,.049,0),
        'Facet':('SmoothPlastic',False,.21,.23),'Lustre':('Neon',False,0,.24),'Fissure':('Neon',False,0,.38),
        'Refraction':('Neon',False,0,.48),'Pool':('SmoothPlastic',False,.032,0),'Seep':('SmoothPlastic',False,.063,.193),
    },[('Chamber',tuple(eye),(2.65,-1.6,0),47),('Glacial cut',(-1.5,-.05,3.98),(-5.4,-1.55,-1.5),48),
       ('Rock lip',(4.01,-1.4,5.2),(1.2,-4.52,.05),43),
       ('Brook',(-.35,-2.14,6.65),(-1.61,-4.75,2.38),42)],
      [((-4.34,-2.57,-1.1),(87,174,255),3.49,10.4),((4.1,-2.3,-.56),(115,131,246),3.23,9.7),
       ((-4.75,.71,-10.51),(105,144,177),2.77,14.2),((-.54,1.52,3.54),(203,210,231),.87,9.3),
       ((8.81,-3.9,-21.4),(113,164,203),2.53,18)])
if __name__=='__main__':main()