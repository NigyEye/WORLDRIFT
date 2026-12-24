"""Environment source with discrete editable objects, plus quantised runtime batches.

Coordinates match the client (Y up, one unit = one stud). A layer's origin
is local to its set. None of the author tree, soil or river data is changed.
"""
from pathlib import Path
from collections import defaultdict, Counter
import base64, json, struct, random, math
from math import sin,cos,pi,sqrt,tau
import numpy as np
import zstandard

ROOT=Path(__file__).resolve().parents[2]
CLIENT=ROOT/'src/client'
ART=ROOT/'art/atmosphere'
ART.mkdir(exist_ok=True,parents=True)
UP=np.array([0.,1.,0.])
A=np.array
def unit(p):
    return p/max(np.linalg.norm(p),1e-10)
def rgb(p):
    if isinstance(p,str): return A(list(bytes.fromhex(p)),float)
    return A(p,float)
def polar(t):
    return A([cos(t),0.,sin(t)])
def towards(p,q,t):
    return (1-t)*p+t*q
def quad(f,a,b,c,d):
    f.extend([(a,b,c),(a,c,d)])
def tesselate(points,levels,teeth=1):
    """Catmull-Rom, duplicate end knots. Optional fourth component for radius."""
    p=np.asarray(points,float)
    path=np.vstack((p[0],p,p[-1]))
    result=[]
    for i in range(len(p)-1):
        a,b,c,d=path[i:i+4]
        for j in range(levels):
            t=j/levels
            result.append(.5*(2*b + (-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3))
    return np.vstack((*result,p[-1]))

class Atelier:
    def __init__(self,id):
        self.id,self.objects=id,[]
        self.count=Counter()

    def add(self,layer,name,points,faces,colors,smooth=True):
        p=np.asarray(points,dtype=float)
        f=np.asarray(faces,dtype=int)
        c=rgb(colors)
        if c.ndim==1: c=np.tile(c,(len(p),1))
        assert p.shape==c.shape and min(f.ravel())>=0 and max(f.ravel())<len(p),name
        assert np.isfinite(p).all() and np.isfinite(c).all()
        self.count[name]+=1
        self.objects.append(dict(layer=layer,name='%s.%03d'%(name,self.count[name]),p=p,f=f,
            c=np.clip(np.rint(c),0,255).astype('u1'),smooth=smooth))
        return self.objects[-1]

    def pipe(self,layer,name,stations,col,steps=6,flatten=1,flutes=0,rough=.0,light=.16,caps=True):
        """Transport the cross section, keeping ridges continuous at bends."""
        P=[]; C=[]; F=[]; side=None
        k=len(stations)
        path=np.array(stations,dtype=float)
        base=rgb(col)
        for i,row in enumerate(path):
            center=row[:3];r=row[3]
            tangent=unit(path[min(k-1,i+1),:3]-path[max(i-1,0),:3])
            if side is None: side=UP if abs(tangent[1])<.9 else A([.4,0.,.9165])
            b=unit(np.cross(tangent,side))
            side=unit(np.cross(b,tangent))
            for j in range(steps):
                a=tau*j/steps
                x=cos(a); y=sin(a)
                flute=math.cos(flutes*a+.145*i)
                noise=rough*(.66*flute+.34*sin(7*a+.326*i))
                normal=unit(x*side+y*b)
                off=(x*side*flatten+y*b)*r
                P.append(center+off*(1+noise))
                C.append(base*(1+normal[1]*light+noise*.88+sin(a+.52*i)*.049))
                if i==0: continue
                prev=(i-1)*steps+j; nex=(i-1)*steps+(j+1)%steps
                quad(F,prev,nex,nex+steps,prev+steps)
        if caps:
            for j in range(1,steps-1):
                F.extend([(0,j+1,j),((k-1)*steps,(k-1)*steps+j,(k-1)*steps+j+1)])
        return self.add(layer,name,P,F,C)

    def lump(self,layer,name,at,radii,col,rng,tilt=.1,n=7,crown=.48,
             bands=None,smooth=False,strata=.15,axis=None):
        """A weathered slab with a shear, an undercut and a broken cap."""
        if bands is None: bands=((-1,.65),(-.28,1),(.62,.85),(1,crown))
        angle=rng.random()*tau if axis is None else axis
        P=[]; C=[]; F=[]; R=rgb(col); ext=A(radii); at=A(at)
        shear=np.array([rng.uniform(-1,1)*.19,0,rng.uniform(-1,1)*.13])
        hash0=rng.random()*tau
        corners=[(tau*(j+rng.uniform(-.24,.24))/n,rng.uniform(.81,1.18)) for j in range(n)]
        for i,(h,r) in enumerate(bands):
            drift=rng.uniform(-.078,.078)
            for j,(t,length) in enumerate(corners):
                a=t+drift+angle
                v=polar(a)*r*(length+rng.uniform(-.08,.08)) + shear*h
                v[1]=h+tilt*cos(t)*r+strata*(rng.uniform(-.47,.47)+.4*sin(2*t+hash0))
                P.append(at+v*ext)
                C.append(R*(.81+.22*h+.08*math.cos(3*t)+rng.uniform(-.065,.08)))
                if i:
                    a=(i-1)*n+j; b=(i-1)*n+(j+1)%n
                    quad(F,a,a+n,b+n,b)
        k=(len(bands)-1)*n
        for j in range(1,n-1):
            F.extend([(0,j,j+1),(k,k+j+1,k+j)])
        return self.add(layer,name,P,F,C,smooth)

    def scene(self,views,lights):
        art=ART/self.id
        art.mkdir(parents=True,exist_ok=True)
        def enc(x):
            if isinstance(x,np.ndarray):return x.round(6).tolist()
            if isinstance(x,(np.integer,np.floating)):return x.item()
            raise ValueError(type(x))
        package=dict(name=self.id,views=views,lights=lights,objects=self.objects)
        (art/'objects.json').write_text(json.dumps(package,default=enc,separators=(',',':')),encoding='utf-8')
        return art

    def export(self,materials,views,lights):
        art=self.scene(views,lights)
        batches=defaultdict(list)
        for obj in self.objects:
            batches[obj['layer']].append(obj)
        index=[]; metrics=[]
        for layer,group in batches.items():
            current=[]; capacity=0
            for obj in group+[None]:
                if current and (obj is None or capacity+len(obj['f'])>12300):
                    packet=encode(current,getattr(self,'export_frames',{}).get(layer))
                    filename=self.id+'Shard%02dData'%(len(index)+1)
                    data=base64.b64encode(zstandard.ZstdCompressor(level=17).compress(packet)).decode()
                    assert len(data)<187000,(layer,len(data))
                    (CLIENT/(filename+'.luau')).write_text('-- Generated by '+self.id+' art export\nreturn "'+data+'"\n',encoding='ascii')
                    nv,nf=struct.unpack_from('<HH',packet)
                    mat,shadow,reflect,trans=materials[layer]
                    index.append('\t{"%s","%s",Enum.Material.%s,%s,%.5f,%.5f},'%(layer,filename,mat,str(shadow).lower(),reflect,trans))
                    metrics.append(dict(layer=layer,file=filename,objects=len(current),vertices=nv,triangles=nf,chars=len(data)))
                    capacity=0;current=[]
                if obj is not None:
                    current.append(obj);capacity+=len(obj['f'])
        assert not (set(materials)-set(batches)),set(materials)-set(batches)
        (CLIENT/(self.id+'Data.luau')).write_text('-- Material batches. Individual elements are editable in art/atmosphere/'+self.id+'.\nreturn {\n'+'\n'.join(index)+'\n}\n',encoding='ascii')
        report=dict(objects=len(self.objects),layers=len(index),triangles=sum(q['triangles'] for q in metrics),
                    encoded=sum(q['chars'] for q in metrics),entries=metrics,counts=self.count)
        (art/'metrics.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
        print(self.id, *(f'{k}={report[k]}' for k in ('objects','layers','triangles','encoded')))
        for item in metrics: print(item['layer'],item['triangles'],item['chars'])

def encode(group,frame=None):
    pts=[]; colors=[]; triangles=[]; modes=[]; offset=0
    for obj in group:
        pts.append(obj['p'])
        colors.append(obj['c'])
        triangles.append(offset+obj['f'])
        modes.extend([obj['smooth']]*len(obj['p']))
        offset+=len(obj['p'])
    points=np.vstack(pts)
    if frame is not None:
        # Bake local rest space only into the game mesh. The editable pieces
        # in the .blend retain their original world coordinates and pivots.
        origin,basis=frame
        assert np.allclose(basis@basis.T,np.eye(3)) and np.linalg.det(basis)>.99999
        points=(points-origin)@basis.T
    center=(points.min(0)+points.max(0))*.5
    scale=32750/max(abs(points-center).max(),.03)
    coords=np.rint((points-center)*scale).astype('<i2')
    f=np.vstack(triangles).astype('<u2')
    corners=coords[f].astype(float)
    normals=np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    length=np.linalg.norm(normals,axis=1)
    # Detect accidental zero areas and excessive quantisation before delivery.
    if np.min(length)<.5:
        off=0
        for o in group:
            tail=off+len(o['f'])
            if np.min(length[off:tail])<.5: print('check tiny area',o['name'],o['layer'])
            off=tail
        raise ValueError('degenerate geometry in '+group[0]['layer'])
    normals/=length[:,None]
    N=np.zeros_like(points)
    for i in range(3): np.add.at(N,f[:,i],normals)
    N/=np.maximum(np.linalg.norm(N,axis=1)[:,None],1e-10)
    N[~np.asarray(modes,dtype=bool)]=0
    nv=len(points); nf=len(f)
    assert nf<=19000 and nv<60000
    dt=np.dtype([('pos','<i2',(3,)),('color','u1',(3,)),('normal','i1',(3,))])
    data=np.zeros(nv,dtype=dt)
    data['pos']=coords;data['color']=np.vstack(colors);data['normal']=np.rint(N*127)
    return struct.pack('<HHffff',nv,nf,*center,1/scale)+data.tobytes()+f.tobytes()
