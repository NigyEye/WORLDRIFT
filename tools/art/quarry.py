"""Carve irregular, mineralised seams into individual blocks of scanned mother rock.

Roblox local coordinates, Y up. Work in the projection of the pitched gallery
camera for the deposit composition only. Keep the actual 3D scan, including
undercuts, for rendering, shadows and the pick contact map.
"""
import json
import sys
import random
from functools import lru_cache
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates
from scipy.spatial.transform import Rotation
from atmosphere_kit import ART, ROOT, rgb, Atelier

sys.path.insert(0,str(ROOT/'qa/runtime/geom'))
import fast_simplification
from embreex.rtcore_scene import EmbreeScene
from embreex.mesh_construction import TriangleMesh

QUARRY = ROOT/'art/quarry'
V = np.float32
Z = np.array([0.,0.,1.])
CAM = np.array([0.,.222,.975])
UP = np.array([0.,.975,-.222])
X = np.array([1.,0.,0.])
rng = np.random.default_rng(744235)
GRAIN = rng.normal(0,.68,(52,52,52)).astype(V)

def unit(p):
    p=np.asarray(p)
    return p/np.maximum(np.linalg.norm(p,axis=-1,keepdims=True),1e-8)

def sat(x):return np.clip(x,0.,1.)
def ease(x):
    t=sat(x)
    return t*t*(3-2*t)
def lerp(a,b,f):return a+(b-a)*f[...,None]
def noise(p,k,seed=0):
    return map_coordinates(GRAIN,(p*np.asarray(k)).T+np.array([[.37],[1.87],[.65]])*seed,
                           order=1, mode='grid-wrap',prefilter=False).astype(float)
def normals(p,f):
    delta=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
    n=np.zeros_like(p)
    for i in range(3):np.add.at(n,f[:,i],delta)
    return unit(n)
def rays(p,f):
    scene=EmbreeScene()
    geo=TriangleMesh(scene,np.ascontiguousarray(p,V),np.ascontiguousarray(f,np.int32))
    return scene,geo
def project_visibility(p,f):
    scene,geo=rays(p,f)
    # The moving target is mounted on the front of the rock, never on a hidden face.
    d=np.ascontiguousarray(p+CAM*.0025,V)
    front=scene.run(d,np.tile(CAM,(len(d),1)).astype(V),query='DISTANCE')>4
    return front & (normals(p,f)@CAM>.08)

def trim(p,f,c):
    ids,remap=np.unique(f.ravel(),return_inverse=True)
    return p[ids],remap.reshape(-1,3),c[ids]

def simplify(p,f,c,budget):
    if len(f)<=budget:return p,f,c
    q,t=fast_simplification.simplify(p.astype(float),f.astype(np.int32),target_count=budget,agg=5.1)
    dist,ix=cKDTree(p).query(q,k=3)
    w=1/(.002+dist)
    col=(c[ix]*(w/w.sum(axis=1,keepdims=True))[:,:,None]).sum(axis=1)
    return trim(q,t.astype(int),col)

@lru_cache(maxsize=64)
def source(name,budget):
    a=np.load(QUARRY/(name+'.npz'))
    return simplify(a['p'].astype(float),a['f'].astype(int),a['c'].astype(float),budget)

def scan(i,loc,dims,angles=(0,0,0),budget=20000):
    p,f,c=source('rock'+str(i),budget)
    rot=Rotation.from_euler('xyz',angles,degrees=True).as_matrix()
    # Long axis at the heading specified by the sculptor.
    p=(p[:,(2,1,0)]*[1.,1.,-1.])@rot.T
    mx,mn=p.max(0),p.min(0)
    p=(p-(mx+mn)*.5)*dims/(mx-mn)+loc
    return p,f,c

def refine(p,f,c,eligible):
    # Shared midpoint subdivision with green triangles at the resolution seam.
    # Split an edge once even if two neighbouring triangles request a split.
    edges=np.stack((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]),axis=1)
    edges.sort(axis=-1)
    edges0,ids=np.unique(edges.reshape(-1,2),axis=0,return_inverse=True)
    use=eligible[edges0].any(axis=1)
    mid=np.full(len(edges0),-1,dtype=int)
    mid[use]=len(p)+np.arange(np.count_nonzero(use))
    m=mid[ids].reshape(-1,3)
    p=np.vstack([p,p[edges0[use]].mean(axis=1)])
    c=np.vstack([c,c[edges0[use]].mean(axis=1)])
    out=[f[(m<0).all(axis=1)]]
    all3=np.nonzero((m>=0).all(axis=1))[0]
    out.append(m[all3])
    for n in range(3):
        j,k=(n+1)%3,(n+2)%3
        out.append(np.column_stack([f[all3,n],m[all3,n],m[all3,k]]))
        one=(m[:,n]>=0)&(m[:,j]<0)&(m[:,k]<0)
        out.extend((np.column_stack([f[one,n],m[one,n],f[one,k]]),
                    np.column_stack([m[one,n],f[one,j],f[one,k]])))
        two=(m[:,n]>=0)&(m[:,j]>=0)&(m[:,k]<0)
        out.extend((np.column_stack([m[two,n],f[two,j],m[two,j]]),
                    np.column_stack([f[two,n],m[two,n],m[two,j]]),
                    np.column_stack([f[two,n],m[two,j],f[two,k]])))
    return p,np.concatenate(out),c

# Crossbedded country rock. Centre and toe are staggered so the remaining
# silhouettes still indicate three distinct deposits without the UI labels.
BLOCKS=[
 (1,(-2.119,.875,.016),(2.75,2.105,1.936),(24.,17.,5.),(-2.12,1.027,.827)),
 (4,(-.055,1.335,-.142),(2.88,2.91,2.612),(84.,21.,3.),(-.087,1.68,.948)),
 (6,(2.126,1.016,.005),(2.536,2.301,2.014),(174.,11.,-2.),(2.107,1.136,.92)),
]
# Each centreline is a separate fault. Width at a knot is a half-width, in studs.
# Pods pinch out and migrate into splay fractures. No repeated zig-zag ribbons.
VEINS=[
 [
  [(-.98,-.22,.004),(-.74,-.20,.04),(-.62,-.13,.072),(-.41,-.162,.116),(-.274,-.14,.084),(-.13,-.04,.163),(.011,.026,.097),(.19,.012,.12),(.32,.118,.049),(.55,.245,.072),(.717,.28,.053),(.92,.44,.009)],
  [(-.62,-.13,.03),(-.41,.016,.027),(-.27,.17,.073),(-.14,.19,.02),(.02,.412,.006)],
  [(-.293,-.127,.03),(-.143,-.23,.066),(.085,-.37,.032),(.271,-.383,.003)],
  [(.23,.044,.078),(.285,.211,.071),(.459,.425,.012),(.574,.503,.004)],
  [(.415,.164,.035),(.715,.074,.009),(.858,.095,.002)]],
 [
  [(-.861,.53,.003),(-.686,.325,.061),(-.544,.288,.027),(-.421,.141,.129),(-.188,.152,.091),(-.063,.052,.149),(.118,-.055,.124),(.17,-.178,.082),(.311,-.253,.134),(.483,-.32,.04),(.784,-.31,.04),(.953,-.378,.004)],
  [(-.434,.13,.115),(-.408,-.04,.046),(-.265,-.258,.066),(-.21,-.343,.029),(.009,-.61,.011)],
  [(-.05,.05,.083),(.048,.25,.079),(.163,.35,.052),(.146,.461,.026),(.285,.662,.004)],
  [(.253,-.206,.059),(.428,-.07,.064),(.601,-.056,.023),(.831,.08,.008)],
  [(-.628,.312,.019),(-.39,.42,.056),(-.16,.442,.011)],
  [(.446,-.315,.026),(.57,-.564,.039),(.55,-.702,.002)]],
 [
  [(-.69,-.545,.007),(-.567,-.382,.056),(-.38,-.287,.033),(-.268,-.1,.101),(-.092,.014,.136),(.103,.061,.116),(.184,.19,.123),(.292,.29,.041),(.472,.302,.099),(.668,.472,.004)],
  [(-.229,-.058,.064),(-.347,.027,.063),(-.375,.212,.049),(-.553,.40,.005)],
  [(.074,.042,.08),(.081,-.152,.113),(.235,-.36,.031),(.29,-.561,.005)],
  [(.19,.18,.075),(.061,.34,.034),(.104,.573,.005)],
  [(.077,-.13,.048),(.279,-.08,.019),(.521,.062,.007)]]]

def fault(p,i):
    # Signed, warped vein field with independent grades of quartz and metal.
    centre=BLOCKS[i][-1]
    uv=(p-centre)@np.column_stack([X,UP])
    q=uv.copy()
    for freq,amp in [(4.8,.047),(14.,.030),(36.,.017)]:
        q+=amp*np.stack([noise(p,freq,42),noise(p,freq,18)],axis=1)
    field=np.full(len(p),5.)
    for line in VEINS[i]:
        for aa,bb in zip(line,line[1:]):
            a,b=np.array(aa),np.array(bb)
            e=(b-a)[:2]
            t=sat(((q-a[:2])@e)/(e@e))
            sep=np.linalg.norm(q-a[:2]-t[:,None]*e,axis=1)
            field=np.minimum(field,sep-a[2]-t*(b[2]-a[2]))
    field+=.046*noise(p,16.,8)+.018*noise(p,43.,29)
    return uv,field

def host_color(p,c,phase=0):
    # Preserve the scanned dark/light variation while removing moss green in
    # a zone with no daylight. Rust concentrates along foliation, not on top.
    t=c@np.array([.30,.58,.12])
    n=noise(p,3.8,9+phase)
    m=noise(p,13.,2+phase)
    s=p@np.array([-.31,.92,.16])
    stripe=s*17.+n*1.25+.46*m
    streak=np.abs(np.sin(stripe))
    graphite=np.stack([.032*t+72,.105*t+73,.158*t+76],axis=1)
    graphite*=np.clip(.73+.0039*t+.138*n+.095*m+.12*noise(p,24,16),.52,1.4)[:,None]
    graphite*=1-.20*np.exp(-streak[:,None]*11)
    oxidised=ease(.17+.85*noise(p,2.4,14+phase)+.35*m+.11*streak)
    return lerp(graphite,graphite*np.array([1.54,1.13,.77]),oxidised)

def split_skin(f):
    pair=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]],axis=0)
    _,ix,count=np.unique(np.sort(pair,axis=1),axis=0,return_index=True,return_counts=True)
    return pair[ix[count==1]]

def small_surface(art,layer,name,p,f,c,smooth=True):
    assert len(f)>0,name
    p,f,c=trim(p,f,c)
    return art.add(layer,name,p,f,c,smooth=smooth)

def cleave(art,i):
    k,loc,size,angles,focus=BLOCKS[i]
    p,f,c=scan(k,loc,size,angles)
    for margin in (.25,.059):
        _,val=fault(p,i)
        p,f,c=refine(p,f,c,project_visibility(p,f)&(val<margin))
    normal=normals(p,f)
    # Subtle anisotropic displacement in a second bedding direction.
    r=p@np.array([-.36,.91,.10])
    bed=r*37.+noise(p,6,9)*2
    flake=(noise(p,13,16)*.013+noise(p,30,27)*.006+
           np.tanh(np.sin(bed)*2)*.0042+noise(p,4.2,21)*.017)
    p+=normal*flake[:,None]
    uv,d=fault(p,i)
    front=project_visibility(p,f)
    grade=noise(p,22,32)
    quartz=noise(p,10,75)
    d=np.where(front & (p[:,2]>.01),d,.7)
    centre=d[f].mean(axis=1)
    deposit=(centre<0.) & (front[f].all(axis=1)) & (p[f,2].min(axis=1)>.036)
    # Keep a rim of host rock at open edges of a scanned block.
    ids=np.unique(split_skin(f))
    if len(ids):deposit &= ~np.isin(f,ids).any(axis=1)
    ore_faces=f[deposit]
    edge=split_skin(ore_faces)
    n=str(i+1)
    core=ease((.026-d)/.085)
    margin=np.exp(-np.abs(d+.006)*19.)
    stain=ease((.232-d+quartz*.099)/.254)
    mother=host_color(p,c,i)
    # Ferruginous alteration around the fissure and sporadic quartz cement.
    mother=lerp(mother,mother*[1.37,1.015,.76],stain)
    spar=ease(.53+grade*.41+quartz*.67+noise(p,39.,12)*.31)
    silica=ease((.064-d+quartz*.053)/.067)*spar
    mother=lerp(mother,np.array([180.,166.,139.]),silica*.77)
    mother*=1.-.26*margin[:,None]
    seat=p-CAM*(.0075*stain+.024*margin+.009*core)[:,None]
    small_surface(art,'Body'+n,'Fractured host '+n,seat,f[~deposit],mother)

    # Every ore boundary shares the exact upper edge with the rock. The other
    # edge is pushed into the stone. No transparent sheet or intersecting ribbon.
    depth=np.clip(.034+.067*core+.018*grade+.019*quartz,.024,.145)
    bottom=seat-depth[:,None]*CAM
    floor=(np.array([81.,77.,81.])+23.*grade[:,None]+quartz[:,None]*[13.,7.,6.])
    floor*=.71+.28*margin[:,None]
    small_surface(art,'Cut'+n,'Excavated base '+n,bottom,ore_faces,floor)
    a,b=edge.T
    walls=np.vstack([np.column_stack([a,b,b+len(p)]),np.column_stack([a,b+len(p),a+len(p)])])
    small_surface(art,'Body'+n,'Broken country wall '+n,np.vstack([seat,bottom]),walls,
                  np.vstack([mother*.84,floor]),False)

    # Top and root mass of the three separately strikeable portions. Growth
    # follows sulphide islands inside the seam. Sidewalls stay solid when a
    # neighbour disappears. All three portions can share identical boundary data.
    skin=seat+CAM*((.012+grade*.015+quartz*.011+noise(p,35.,37)*.009)*core)[:,None]
    skin[edge]=seat[edge]
    flake=noise(p,35.,29)
    lustre=ease(.54+.76*grade+.39*quartz+.51*flake)
    albedo=np.clip(86.+152*lustre+27*flake+13*noise(p,55,15),59,254)
    color=albedo[:,None]*[1.024,.995,.934]
    color*=1-.13*margin[:,None]
    u,v=uv.T
    flow=[u-.1*v,u-.45*v,v+.58*u][i]+.043*grade
    split=flow[ore_faces].mean(axis=1)
    limit=min(-.136,np.quantile(split,.269))
    hi=max(.14,np.quantile(split,.714))
    left=split<limit
    right=split>hi
    groups=[('Ore',~(left|right)),('Seam',left),('Spar',right)]
    parts=[]
    for layer,mask in groups:
        q=ore_faces[mask]
        parts.append((layer+n,q))
        obj=small_surface(art,layer+n,'Exposed matrix '+layer+n,skin,q,color,True)
        # Keep facets on the break between portions, not along the country rock.
        e=split_skin(q)
        e=e[~np.isin(np.sort(e,axis=1)[:,0]*len(p)+np.sort(e,axis=1)[:,1],
                     np.sort(edge,axis=1)[:,0]*len(p)+np.sort(edge,axis=1)[:,1])]
        if len(e):
            a,b=e.T
            w=np.vstack([np.column_stack([b,a,a+len(p)]),np.column_stack([b,a+len(p),b+len(p)])])
            small_surface(art,layer+n,'Fracture flank '+layer+n,np.vstack([skin,bottom]),w,
                          np.vstack([color*.78,floor]),False)
    crystallites(art,parts,skin,normal,i)
    print('Deposit',n,'host',len(f),'mineral',len(ore_faces),'perimeter',len(edge),'bounds',
          np.round(skin[ore_faces].min((0,1)),2),np.round(skin[ore_faces].max((0,1)),2))

def crystallites(art,parts,p,n,i):
    # Intergrown dull pyrite cubes, mica cleavage and minute rhombohedral grains.
    # Each is seated below a real surface triangle. Bias toward small inclusions.
    gen=np.random.default_rng(41389+i)
    chosen=[]
    for layer,q in parts:
        face=p[q]
        normal=unit(np.cross(face[:,1]-face[:,0],face[:,2]-face[:,0]))
        seeds=np.nonzero((normal@CAM)>.48)[0]
        if len(seeds)==0: continue
        for num in gen.choice(seeds,min(len(seeds),75),replace=False):
            z=unit(normal[num]+n[q[num]].mean(0))
            size=gen.uniform(.014,.064)
            center=face[num].mean(0)
            if chosen and min(np.linalg.norm(center-t) for t in chosen)<size*.98:continue
            if len(chosen)>108:break
            chosen.append(center)
            x=unit(np.cross(z,[.01,1.,.04]))
            y=np.cross(z,x)
            angle=gen.normal(i*.34,.40)
            ax=np.cos(angle)*x+np.sin(angle)*y
            ay=np.cross(z,ax)
            # Clip two corners of each cleavage face, leaving a broad real plane.
            outline=np.array([[-.59,-.34],[-.37,-.51],[.53,-.42],[.61,.12],
                              [.34,.43],[-.51,.49]])*gen.uniform(.75,1.16,(6,2))
            aspect=gen.uniform(.42,1.09)
            band=gen.uniform(.64,1.19)
            pp=[]; cc=[]; ff=[]
            for j,(scale,h,l) in enumerate([(1.07,-.57,.48),(.99,.16,.82),(.78,.32,1.)]):
                for k,(a,b) in enumerate(outline):
                    height=h+.1*a-.08*b
                    pp.append(center+size*(scale*(a*ax+b*ay*aspect)+z*height))
                    cc.append(np.array([240,238,222])*band*gen.uniform(.90,1.08)*l)
                    if j:
                        a0=(j-1)*6+k
                        b0=(j-1)*6+(k+1)%6
                        ff.extend([(a0,b0,b0+6),(a0,b0+6,a0+6)])
            for j in range(1,5):
                ff.extend([(12,j+12,j+13),(0,j+1,j)])
            art.add(layer,'Cubic inclusion '+str(i+1),pp,ff,cc,False)
