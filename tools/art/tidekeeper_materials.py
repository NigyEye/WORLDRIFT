"""Repeating 256 px/stud surfaces for the keeper, shared between Blender and Roblox.

The editable master keeps a UV layer on every finish. Runtime tiles are stored once,
independent of how many moving parts use the same material. No external textures.
"""
from pathlib import Path
import base64
import math
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree
import zstandard

N=256
UV_PER_STUD=1.0
ART=Path(__file__).resolve().parents[2]/'art'/'armory'/'finishes'
DEST=Path(__file__).resolve().parents[2]/'src'/'client'
# Base colours include the reflective substrate in the two metal finishes.
PALETTE={
    'Steel':('616f82',.44,.58,1.66),
    'Bronze':('c78c51',.37,.64,1.36),
    'Hide':('6b3b2b',.64,0,1.56),
    'Braid':('baad93',.74,0,1.46),
    'Skin':('ac8066',.64,0,1.05),
    'Horn':('e2b77f',.50,0,1.45),
    'Weave':('33313a',.84,0,.92),
}
def finish(group,name):
    if group not in ('Base','Master','Head','Mallet','Plate','Blades'): return ''
    if name.startswith(('Facial |','Face |','Cranium','Nose','Ear','Thumb','Palm','Gloved finger','Muscle','Shoulder','Elbow','Sleeve','Fist','Hand | Pad')) and not name.startswith(('Earring','Nose | Nostril')):
        return 'Skin'
    if name.startswith(('Crown prong','Pauldrons | Feather','Tusk |')): return 'Horn'
    if name.startswith(('Beard braid','Beard | Overlap','Beard | Plait','Ash brow','Mustache','Brow | Thatcher','Lock','Crown shard','Whisker | Silver','Temple | Gray lock')): return 'Braid'
    if name in ('Smock','Breeches','Bib | Binding','Cowl | Fabric'): return 'Weave'
    if name.startswith(('Boot wraps','Heavy glove','Leather coat','Work boots','Apron strap','Gauntlet','Apron | Pocket','Wide belt','Belt | Loop','Bracer | Hide','Crown | Circlet','Tool roll | Wrap')):
        return 'Hide'
    if name.startswith(('Pauldrons | Stepped','Mallet | Head','Cuirass | Plate','Pauldron | Scale','Helm | Shell','Cuirass | Fauld','Bracer | Blue plate','Hammer | Spine','Mitts | Plate','Votive | Half','Plate | Ravine')):
        return 'Steel'
    if name.startswith(('Pauldrons | Rolled','Copper band','Monocle','Gilt cuff','Grip band','Mallet | Band','Horn sheath','Copper epaulet','Beard | Bronze sleeve','Temples | Ring','Buckle trim','Bracer | Binding','Knee guards','Mitts | Finger scale','Hammer | Rim','Cuirass | Neck','Cuirass | Sash pin','Helm | Ridge','Votive | Quillon','Moon | Bow','Pauldron | Plate edge','Display | Binding')):
        return 'Bronze'
    return ''

def metric_uv(vs,faces,salt):
    # Map along the most suitable plane, then remove foreshortening. Axis choices are
    # stable across adjacent faces and remain attached in the animated local frame.
    out=[]
    vs=np.array(vs,dtype=float)
    off=np.array([(salt*.41431)%1,(salt*.66871)%1])
    for f in faces:
        p=vs[f]
        c=np.mean(p,axis=0)
        norm=np.cross(p[1]-p[0],p[2]-p[0])
        norm/=max(1e-12,np.linalg.norm(norm))
        i=np.argmax(np.abs(norm))
        a,b=((2,1),(0,2),(0,1))[i]
        xy=p[:,[a,b]]
        # Preserve the axis that lies closer to the plane. The correction matrix's
        # determinant is the inverse of the projected area ratio.
        q=norm[[a,b]]
        correction=np.eye(2)+np.outer(q,q)/(max(abs(norm[i]),1e-7)*(1+abs(norm[i])))
        uv=(xy-c[[a,b]])@correction+c[[a,b]]
        uv=uv*UV_PER_STUD+off
        out.append(uv.tolist())
    return out

def tile(tag,seed):
    rng=np.random.default_rng(seed)
    y,x=np.mgrid[:N,:N]
    def noise(sigma):
        v=gaussian_filter(rng.normal(size=(N,N)),sigma,mode='wrap')
        return v/(v.std()+1e-8)
    def cells(count):
        tree=cKDTree(rng.uniform(0,N,size=(count,2)),boxsize=N)
        points=np.stack((x,y),axis=2).reshape(-1,2)
        d=tree.query(points,k=2)[0].reshape(N,N,2)
        return d[:,:,0],d[:,:,1]-d[:,:,0]
    def trails(count):
        # Wrap every mark through the tile edges so a join cannot cut a scratch.
        scratches=np.zeros((N,N))
        for _ in range(count):
            u,v=rng.uniform(0,N,2)
            a=rng.uniform(-1.3,1.3) if rng.random()<.42 else rng.normal(.54,.18)
            t=np.linspace(-1,1,90)*rng.uniform(1,28)
            X=np.rint(u+np.cos(a)*t).astype(int)%N
            Y=np.rint(v+np.sin(a)*t+.0015*t*t).astype(int)%N
            np.add.at(scratches,(Y,X),np.hanning(90)*rng.uniform(.08,.38))
        return np.minimum(1,gaussian_filter(scratches,.45,mode='wrap'))
    fine=noise(.51)
    medium=noise(3.2)
    stain=noise(17.5)
    rough=noise(6)*.023
    base,avg,metal,gain=PALETTE[tag]
    hue=np.zeros((N,N,3))
    if tag in ('Steel','Bronze'):
        d,b=cells(382 if tag=='Bronze' else 148)
        hits=np.cos(np.clip(d/10,0,1)*math.pi)*.32
        pits=np.maximum(noise(.9)-1.98,0)
        patina=np.clip((stain+medium*.54-.39)*.49,0,1)
        streaks=noise((.52,6.6))
        scar=trails(166 if tag=='Steel' else 80)
        h=.073*hits+.012*fine+.056*medium+.022*streaks-.19*pits-.39*scar+.05*stain
        value=1+.096*stain+.064*medium+.021*fine+.042*streaks+.54*scar-.22*patina-.44*pits
        rough+=.23*patina-.29*scar+.05*medium
        hue[:]=patina[:,:,None]*([-.18,.041,.093] if tag=='Bronze' else [-.062,-.021,.038])
    elif tag=='Hide':
        d,b=cells(1184)
        folds=gaussian_filter(np.exp(-1.32*b),.48,mode='wrap')
        cracks=np.exp(-.65*cells(62)[1])*.64
        polish=trails(63)
        h=.028*fine-.32*folds-.375*cracks+.042*medium+.11*stain-.18*polish
        value=1+.112*stain+.057*medium+.044*fine-.47*folds-.49*cracks+.34*polish
        rough+=.19*folds-.062*stain-.18*polish
    elif tag=='Braid':
        curve=4.2*np.sin(y*(math.tau/N)+2.4*np.sin(x*(2*math.tau/N)))+1.67*noise(22)
        w=x+curve
        strand=np.sin(w*38*math.tau/N)+.56*np.sin(w*84*math.tau/N+.1*medium)
        lock=np.sin(w*9*math.tau/N+.48*stain)
        h=.105*strand+.28*lock+.032*fine+.032*medium
        value=1+.142*strand+.112*lock+.048*fine+.064*stain
        rough+=.057*lock
    elif tag=='Weave':
        warp=np.sin(x*math.tau*51/N+.159*stain)
        weft=np.sin(y*math.tau*55/N+.19*stain)
        h=.15*warp*weft+.072*(warp+weft)+.031*fine+.032*medium
        value=1+.129*warp*weft+.05*(warp+weft)+.087*stain+.093*fine
    elif tag=='Horn':
        ridges=np.cos(y*math.tau*21/N+1.66*stain)
        fleck=noise((7,.51))
        h=.095*ridges+.052*fleck+.041*medium+.047*fine
        value=1+.065*stain+.056*medium+.082*ridges+.048*fleck
    else:
        d,b=cells(2311)
        pores=np.exp(-.93*d*d)
        wrinkles=np.exp(-.85*cells(172)[1])*(np.maximum(0,stain)*.23)
        h=-.12*pores-.127*wrinkles+.014*fine+.028*medium+.052*stain
        value=1+.046*stain+.028*medium+.019*fine-.124*pores-.21*wrinkles
        hue[:,:,0]=medium*.036+stain*.031
        rough+=.081*pores
    # OpenGL normals. Image row numbers increase downwards.
    dx=(np.roll(h,1,axis=1)-np.roll(h,-1,axis=1))*.5*gain
    dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.5*gain
    norm=np.stack([dx,dy,np.ones_like(h)],axis=2)
    norm/=np.linalg.norm(norm,axis=2,keepdims=True)
    def pack(a,step=1):return np.clip(np.round(a/step)*step,0,255).astype('uint8')
    rgb=pack((value[:,:,None]+hue)*np.array(list(bytes.fromhex(base))),4)
    nt=pack(127.5+127*norm,4)
    r=pack((rough+avg)*255,8)
    return dict(ColorMap=rgb,NormalMap=nt,RoughnessMap=r),metal

def bake():
    ART.mkdir(exist_ok=True,parents=True)
    out={}
    for i,tag in enumerate(PALETTE):
        channels,metal=tile(tag,90915+171*i)
        raster=[]
        for name,signal in channels.items():
            Image.fromarray(signal).save(ART/(tag+'_'+name+'.png'))
            if signal.ndim==2:signal=np.repeat(signal[:,:,None],3,axis=2)
            rgba=np.dstack((signal,np.full((N,N),255,dtype='uint8')))
            raster.append(rgba.tobytes())
        if metal:
            raster.append(bytes([round(metal*255)]*3+[255])*N*N)
        raw=b''.join(raster)
        data=base64.b64encode(zstandard.ZstdCompressor(level=17).compress(raw)).decode()
        parts=[data[k:k+165000] for k in range(0,len(data),165000)]
        out[tag]=len(parts)
        for k,part in enumerate(parts):
            (DEST/f'FoundryTile{tag}{k+1}Data.luau').write_text('-- Generated by tools/art/tidekeeper_materials.py\nreturn "'+part+'"\n',encoding='utf8')
        print(tag, N, len(parts),len(data),flush=True)
    (DEST/'FoundryFinishData.luau').write_text('-- Generated by tools/art/tidekeeper_materials.py\nreturn {Size='+str(N)+', Tiles={\n'+
        ''.join(f'\t{k}={v},\n' for k,v in out.items())+'}}\n',encoding='utf8')
if __name__=='__main__': bake()
