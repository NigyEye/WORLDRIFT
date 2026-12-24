"""python tools/art/forest_floor.py из CombatCore. Сборка в отдельном процессе Blender."""
from pathlib import Path
import base64
import struct
import sys
import json
import re
import math
import random

ROOT = Path(__file__).resolve().parents[2]
CLIENT = ROOT / 'src/client'
OUT = ROOT / 'qa/build'
OUT.mkdir(exist_ok=True, parents=True)
CACHE = OUT / 'forest_ground.json'

def unpack_ground():
    import zstandard
    parts = []
    data = CLIENT / 'RiparianValley/Data'
    for name in ('EastSoil', 'EastShore', 'SakuraSoil', 'WestShore', 'WestSoil', 'RiverBed'):
        pieces = sorted(data.glob(name+'Geometry_*.luau')) or [data/(name+'Geometry.luau')]
        encoded = ''.join(p.read_text().split('"')[1] for p in pieces)
        buf = zstandard.ZstdDecompressor().decompress(base64.b64decode(encoded))
        n, m, x, y, z = struct.unpack_from('<HHfff',buf)
        assert len(buf)==16+n*32+m*6
        verts = [(x+a, -z-c, y+b) for a,b,c in struct.iter_unpack('<fff20x',buf[16:16+n*32])]
        faces = list(struct.iter_unpack('<HHH',buf[16+n*32:]))
        parts.append([verts,faces])
    CACHE.write_text(json.dumps(parts))

if '--ground-ready' not in sys.argv:
    import subprocess
    import shutil
    import os
    unpack_ground()
    blender = os.getenv('BLENDER_EXE') or shutil.which('blender') or 'C:/Program Files/Blender Foundation/Blender 5.2/blender.exe'
    sys.exit(subprocess.call([blender,'-b','--factory-startup','-t','4','--python-exit-code','1','-P',__file__,'--','--ground-ready']))

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from math import sin,cos,pi,exp

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
verts, faces = [], []
for v,f in json.loads(CACHE.read_text()):
    faces.extend(tuple(i+len(verts) for i in tri) for tri in f)
    verts.extend(v)
base = BVHTree.FromPolygons(verts,faces,all_triangles=True)

def ground(x,z):
    p = base.ray_cast((x,-z,80),(0,0,-1))[0]
    assert p is not None, (x,z)
    return p.z

assert abs(ground(-3,-5)+3.874)<.01 and abs(ground(-24.3,8.5)+3.657)<.01

rng = random.Random(788355)
u = rng.uniform
def tone(c,k):
    return tuple(min(255,max(0,round(a*k))) for a in c)

def mix(a,b,t):
    t = min(1,max(0,t))
    return tuple((1-t)*x+t*y for x,y in zip(a,b))

class Batch:
    def __init__(self,name):
        self.name=name
        self.v,self.f,self.colors=[],[],[]
        self.pieces=0
    def vertex(self,x,z,h,color):
        self.v.append(tuple(round(value*500)/500 for value in (x,-z,h)))
        self.colors.append(tone(color,1))
        return len(self.v)-1
    def face(self,a,b,c):
        if (Vector(self.v[b])-Vector(self.v[a])).cross(Vector(self.v[c])-Vector(self.v[a])).length>0.00005:
            self.f.append((a,b,c))
    def quad(self,a,b,c,d):
        self.face(a,b,c)
        self.face(c,d,a)
    def finish(self, prefix='Trail'):
        # Острова разделяются по связности (P → By Loose Parts).
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.v,[],self.f)
        assert not mesh.validate(),self.name
        mesh.update()
        attr=mesh.color_attributes.new(name='Surface',type='BYTE_COLOR',domain='POINT')
        for p,col in zip(attr.data,self.colors):
            p.color_srgb=(*[x/255 for x in col],1)
        mat=bpy.data.materials.new(self.name)
        mat.use_nodes=True
        nodes=mat.node_tree.nodes
        attr_node=nodes.new('ShaderNodeVertexColor')
        attr_node.layer_name='Surface'
        mat.node_tree.links.new(attr_node.outputs['Color'],nodes['Principled BSDF'].inputs['Base Color'])
        mesh.materials.append(mat)
        obj=bpy.data.objects.new(self.name,mesh)
        sc.collection.objects.link(obj)
        raw=bytearray(struct.pack('<HH',len(self.v),len(self.f)))
        for (x,y,h),rgb in zip(self.v,self.colors):
            raw+=struct.pack('<hhhBBB',round(x*500),round(h*500),round(-y*500),*rgb)
        for tri in self.f:
            raw+=struct.pack('<HHH',*tri)
        s=base64.b64encode(raw).decode()
        print(self.name, self.pieces,'pieces',len(self.v),'vertices',len(self.f),'triangles',len(s),'bytes')
        assert len(s)<192000 and len(self.f)<18000
        (CLIENT/(prefix+self.name+'Data.luau')).write_text('return "'+s+'"\n',encoding='ascii')

# Плавная ось через контрольные точки старой дорожки. Единицы ряда — studs.
s=(CLIENT/'ValleyGardenData.luau').read_text('utf8').split('Trail = {')[1].split('\n\t}')[0]
points=[Vector((float(x),float(z))) for x,z in re.findall(r'{([-\d.]+),([-\d.]+)}',s)]
assert len(points)==15, 'Изменился маршрут ValleyGardenData'
points += [Vector((-30,18)), Vector((-33,21))]
def path(t,d):
    t=min(len(points)-1.001,max(0,t))
    i=int(t)
    a,b,c,e=[points[max(0,min(i+j,len(points)-1))] for j in (-1,0,1,2)]
    f=t-i
    pos=b+(c-a)*(.5*f)+(a*2-b*5+c*4-e)*(.5*f*f)+(-a+b*3-c*3+e)*(.5*f**3)
    # Усреднение бокового уклона, чтобы края крутых поворотов не пересекались.
    ang=.53+.52/(1+exp(-(t-9)*1.14))+.07*sin(t*.99)
    return pos.x+sin(ang)*d,pos.y+cos(ang)*d

soil=Batch('Earth')
water=Batch('Pools')
stone=Batch('Schist')
wood=Batch('Branches')
leaves=[Batch('Litter'),Batch('Drift')]
grass=[Batch('Sedge'),Batch('Fescue')]
fern=Batch('Bracken')
pools=[(3.2,-.48,.93,.42),(7.7,.73,1.52,.64),(10.9,-.6,1.14,.42),(13.1,.51,1.6,.64)]
depths=[]
for t,d,r,w in pools:
    x,z=path(t,d)
    depths.append((x,z,r,w,ground(x,z)+.13))
def basin(x,z):
    return min((((x-a)*.79-(z-b)*.613)**2/r**2+((x-a)*.613+(z-b)*.79)**2/w**2,y) for a,b,r,w,y in depths)
prev=None
for i in range(160):
    t=i*.1
    row=[]
    for j in range(-18,19):
        f=j/18
        d=f*(5.65+sin(t*1.35+f)*.76+sin(t*3.1)*.28)+u(-.039,.039)
        x,z=path(t,d)
        relief=sin(x*1.63+cos(z))+sin(z*2.35)+.63*sin(x*3.34+z*2.05)
        rim=max(0,min(1,(abs(d)-1.65)*.55))
        roll=(.08+.10*rim)*(.87+relief*.37)+.067*rim
        h=ground(x,z)+.135+roll+u(-.043,.043)-.065*exp(-((abs(d)-.84)*2)**2)
        col=mix((151,116,82),(86,62,43),rim)
        col=mix(col,(90,101,49),max(0,(abs(f)-.66)*3+relief*.13))
        dist,y=basin(x,z)
        if dist<2.1:
            h=min(h,y-.07+dist*.083+u(-.017,.017))
            col=mix((64,50,42),col,dist*.46)
        h-=max(0,abs(f)-.84)*3.27+max(0,1-min(t,15.9-t)*2)*.5
        row.append(soil.vertex(x,z,h,tone(col,u(.83,1.16)+relief*.06)))
        if prev and j>-18:
            soil.quad(prev[j+17],row[-2],row[-1],prev[j+18])
    prev=row
assert all((Vector(soil.v[b])-Vector(soil.v[a])).cross(Vector(soil.v[c])-Vector(soil.v[a])).z>0
           for a,b,c in soil.f), 'Складка или вырожденная грань тропы'
soil.pieces=1
# Луч по финальной триангуляции учитывает реальный рельеф, в том числе у кромки.
surface=BVHTree.FromPolygons(soil.v,soil.f,all_triangles=True)
def floor(x,z):
    p=surface.ray_cast((x,-z,80),(0,0,-1))[0]
    return max(ground(x,z),p.z if p else -100)
for x,z,r,w,y in depths:
    water.pieces+=1
    # Отражения разбиты на короткие штрихи вдоль направления света.
    prev=None
    for i in range(-14,15):
        row=[]
        for j in range(-8,9):
            dx,dz=r*i/14,w*j/8
            px,pz=x+dx*.79+dz*.613,z-dx*.613+dz*.79
            wave=sin(pz*27+sin(13*px+z)*1.75)+.58*cos(17*px+pz*21+z*4.4)
            light=exp(-((px-x+.16*sin(pz*7)+.15*sin(z))/.32)**2)
            edge=max(0,1-(i/14)**2-(j/8)**2)
            col=mix((45,39,32),(74,87,92),edge)
            col=mix(col,(146,151,143),light*edge*max(.025,wave*.41))
            row.append(water.vertex(px,pz,y,tone(col,1+.065*wave)))
            if prev and j>-8: water.quad(prev[j+7],prev[j+8],row[-1],row[-2])
        prev=row

# Полки мха и перегноя между опушкой и рекой. Край каждого островка утоплен.
humus=Batch('Humus')
beds=[(-40,10,5.4,2.7),(-37,5,4,4.4),(-32,1,6,3),(-28,-4,4,3.8),
      (-23,-2,5,2.7),(-18,-5,2.95,4),(-36,13,3,3),(-14,8,5.3,2.6),
      (-9,6.6,4.6,4.2),(-21,13,3.6,5),(-12,13,4,2.7),(-7,1.8,4,2.5),
      (-43,-1,5,3),(-47,6,4,3),(-39,-6,5,3),(-29,4,4,2),(-23,0,4,2),
      (-20,9,3,2),(-16,6.8,4,3),(-9,-5,3,3),(-24,17,3.8,3)]
for x,z,w,h in beds:
    prev=None
    phase=u(0,6)
    top=u(.19,.56)
    center=humus.vertex(x,z,ground(x,z)+top,(92,87,52))
    for j in range(1,8):
        row=[]
        for k in range(28):
            a=2*pi*k/28
            f=j/7
            t=f*(1+.11*sin(4*a+phase)+.1*cos(7*a)+u(-.037,.037))
            px,pz=x+w*t*cos(a),z+h*t*sin(a)
            m=.5+.24*sin(2*px+pz)+.26*cos(pz*2.7)
            color=mix((92,69,46),(109,126,56),m*.76+.36*f)
            y=ground(px,pz)+top*(1-f*f)+.21*(m-.5)+u(-.062,.062)-.18*f**6
            row.append(humus.vertex(px,pz,y,tone(color,u(.83,1.09))))
        for k in range(len(row)):
            if prev: humus.quad(prev[k],row[k],row[k-1],prev[k-1])
            else: humus.face(center,row[k],row[k-1])
        prev=row
    humus.pieces+=1
loam=BVHTree.FromPolygons(humus.v,humus.f,all_triangles=True)
path_floor=floor
def floor(x,z):
    p=loam.ray_cast((x,-z,80),(0,0,-1))[0]
    return max(path_floor(x,z),p.z if p else -100)

rocks=[]
def rock(x,z,r,h,ang):
    start=len(stone.v)
    shade=rng.choice([(116,112,101),(118,103,87),(95,93,89),(138,127,109)])
    y=floor(x,z)-h*.18
    sides=8 if r>.59 else 5
    rims=[(-.65,.78),(.32,1),(.85,.76),(1,.42)] if sides==8 else [(-.72,.8),(.36,1),(.91,.6)]
    sx,sz=u(.9,1.24),u(.52,.89)
    shift=u(-.27,.23)
    prev=None
    for level,size in rims:
        row=[]
        for k in range(sides):
            a=2*pi*k/sides+.13*level
            dx=r*sx*(cos(a)*size*u(.82,1.14)+shift*level)
            dz=r*sz*sin(a)*size*u(.83,1.14)
            color=mix(shade,(102,115,53),max(0,level)*max(0,.68*sin(a+x*1.32)+.28))
            row.append(stone.vertex(x+dx*cos(ang)-dz*sin(ang),z+dx*sin(ang)+dz*cos(ang),
                         y+h*(level+u(-.12,.12)+.18*cos(a)),tone(color,u(.82,1.15)*(.78+.27*level))))
        if prev:
            for k in range(sides):
                stone.quad(prev[k],prev[k-1],row[k-1],row[k])
        else:
            for k in range(2,sides): stone.face(row[0],row[k-1],row[k])
        prev=row
    for k in range(2,sides): stone.face(row[0],row[k],row[k-1])
    contact=min(py-floor(px,-pz) for px,pz,py in stone.v[start:])
    if contact>-.01:
        stone.v[start:]=[(px,pz,round(py-contact-.02,2)) for px,pz,py in stone.v[start:]]
    assert min(py-floor(px,-pz) for px,pz,py in stone.v[start:])<0
    stone.pieces+=1
    if r>.42: rocks.append((x,z,r*.84))
for t,d,r in [(2,-3.9,1.4),(4.1,3.8,1.35),(6,-4,1.73),(8,4.4,1.45),(9.7,-3.3,1.14),
              (11.4,3.3,1.05),(12.3,-4.1,1.76),(14.4,3,1.32),(14,-8,2),(11,-9,1.65),(8,-10,1.48)]:
    x,z=path(t,d)
    rock(x,z,r,r*u(.51,.91),-.58)
    for k in range(6):
        a=k*2.4
        b=r*u(.17,.57)
        rock(x+cos(a)*r,z+sin(a)*r,b,b*u(.58,1.12),u(-.93,-.2))
for x,z,w,h in beds[::2]:
    for k in range(5):
        a=k*2.4
        r=u(.34,1.18) if k else u(1.48,2.47)
        rock(x+sin(a)*w*.47,z+cos(a)*h*.39,r,r*u(.42,.84),-.57)
for k in range(185):
    x,z=path(u(.5,15),rng.choice([-1,1])*u(1.37,4.84))
    r=u(.08,.38)
    rock(x,z,r,r*u(.43,.88),u(-1,1))

def clear(x,z):
    return basin(x,z)[0]>1.15 and all((x-a)**2+(z-b)**2>r*r for a,b,r in rocks)

def branch(x,z,angle,length,radius,fork=True):
    count=11 if fork else 6
    prev=None
    for i in range(count):
        q=i/(count-1)
        radius_here=radius*(1-.83*q)
        angle+=u(-.35,.35)
        if i:
            x+=cos(angle)*length/(count-1)
            z+=sin(angle)*length/(count-1)
        y=floor(x,z)+radius_here*.52
        row=[]
        for j in range(6):
            a=pi*j/3
            off=cos(a)*radius_here
            color=(136,92,55) if i==0 else (85,75,42) if j==1 else (86,54,34)
            row.append(wood.vertex(x-sin(angle)*off,z+cos(angle)*off,y+sin(a)*radius_here,
                                   tone(color,u(.82,1.14)+sin(a)*.25)))
        if prev:
            for k in range(6): wood.quad(prev[k],prev[k-1],row[k-1],row[k])
        if i in (0,count-1):
            for j in range(2,6): wood.face(row[0],row[j],row[j-1]) if i else wood.face(row[0],row[j-1],row[j])
        if fork and i in (4,7):
            branch(x,z,angle+(.9 if i==4 else -.7),length*.33,radius_here*.54,False)
        prev=row
    wood.pieces+=1

for t,d,a,l,r in [(3,-2.5,-1,3,.11),(5,3.8,2.1,3.7,.12),(6,-3.3,1.8,3.6,.15),(8.2,3,2.68,3.4,.09),
                  (11,-2.5,2.1,3.5,.18),(11.8,4,2.7,2.9,.12),(12.4,-5,2.35,4.7,.25),(14,2,-.4,2.7,.13),
                  (9,-9,-.35,4.1,.19),(14,-9,-1.2,5,.22)]:
    branch(*path(t,d),a,l,r)
for x,z,w,h in beds[1::2]:
    branch(x-.8,z-.5,u(-.7,.7),u(2.4,4.4),u(.11,.18))
for k in range(28):
    branch(*path(u(1,14),rng.choice((-1,1))*u(2,5)),u(0,6),u(.7,1.84),u(.04,.08),False)

def leaf(batch,x,z):
    a=u(0,2*pi)
    length=u(.29,.74)
    color=tone(rng.choice([(158,82,37),(196,129,58),(112,65,41),(145,96,55),(188,107,48),(117,88,47)]),u(.85,1.14))
    def point(dx,dz,dy,k):
        px=x+length*(cos(a)*dx-sin(a)*dz)
        pz=z+length*(sin(a)*dx+cos(a)*dz)
        return batch.vertex(px,pz,floor(px,pz)+.018+length*dy,tone(color,k))
    spine=point(0,0,.097,1.03)
    rim=[point(-.49,0,.02,.68),point(-.22,.19,.04,.82),point(-.10,.14,.015,.94),
         point(.14,.28,.05,.97),point(.22,.14,.02,1.02),point(.53,0,.10,.91),
         point(.18,-.16,.02,.85),point(.06,-.25,.04,.93),point(-.19,-.17,.02,.69)]
    for j in range(len(rim)): batch.face(spine,rim[j-1],rim[j])
    batch.pieces+=1
for side,batch in zip([-1,1],leaves):
    for k in range(49):
        t,d=u(.6,15.2),side*u(1.43,4.95)
        for j in range(rng.randint(8,21)):
            x,z=path(t+u(-.45,.45),d+u(-.74,.74))
            if clear(x,z): leaf(batch,x,z)
    for k in range(66):
        x,z=path(u(1,15),u(-1.72,1.72))
        if clear(x,z): leaf(batch,x,z)

def tuft(batch,x,z,size):
    for j in range(17):
        a=j*2.4
        dx,dz=cos(a),sin(a)
        r=u(.04,.47)*size
        px,pz=x+dx*r,z+dz*r
        h=floor(px,pz)-.055
        length=u(.45,1.05)*size
        w=u(.022,.055)*size
        col=rng.choice([(121,133,52),(164,152,69),(90,110,43),(117,130,61)])
        def pt(t,b,k):
            bend=(t*t*.36+.06*t)*length
            return batch.vertex(px+dx*bend+dz*w*b,pz+dz*bend-dx*w*b,h+t*length,tone(col,k))
        l,r,m,n,p=pt(0,-1,.48),pt(0,1,.48),pt(.58,-.71,1.1),pt(.58,.71,1.1),pt(1,0,1.38)
        batch.quad(l,r,n,m)
        batch.face(m,n,p)
    batch.pieces+=1
for side,batch in zip([-1,1],grass):
    for k in range(35):
        t,d=u(.7,15),side*u(3.1,7.6)
        for j in range(4):
            x,z=path(t+u(-.5,.5),d+u(-.66,.66))
            if clear(x,z): tuft(batch,x,z,u(.39,1.18))

bank=Batch('Meadow')
oak=Batch('Oak')
for x,z,w,h in beds:
    for j in range(6):
        px,pz=x+u(-.81,.81)*w,z+u(-.77,.77)*h
        if clear(px,pz): tuft(bank,px,pz,u(.59,1.26))
    for j in range(2):
        px,pz=x+u(-.67,.67)*w,z+u(-.7,.7)*h
        for k in range(19):
            lx,lz=px+u(-1.26,1.26),pz+u(-.74,.74)
            if clear(lx,lz): leaf(oak,lx,lz)

for t,d in [(3.3,4.9),(5.5,-4),(8.3,4.8),(9.1,-3.8),(11.7,4.9),(12.8,-5.7),(14.6,4.7),(10,-10.8)]:
    x,z=path(t,d)
    h=floor(x,z)-.06
    for j in range(7):
        a=j*2.4+u(-.22,.22)
        length=u(1.05,2.35)
        dx,dz=cos(a),sin(a)
        color=rng.choice([(53,94,42),(79,109,48),(74,111,51)])
        def frond(q,b,c):
            return fern.vertex(x+length*(q*dx-b*dz),z+length*(q*dz+b*dx),
                             h+length*(1.64*q-1.36*q*q+abs(b)*.23),tone(color,c))
        old=None
        for n in range(12):
            q=n/11
            pair=[frond(q,b,.55+.55*q) for b in (-.011,.011)]
            if old: fern.quad(old[0],old[1],pair[1],pair[0])
            old=pair
            if n in (0,1,11): continue
            for sign in (-1,1):
                w=sign*(.155*sin(q*2.92)+.021)
                tip=frond(q+.13,w,.91+q*.5)
                mid=frond(q+.094,w*.45,.68+q*.38)
                fern.quad(pair[0],frond(q+.04,w*.55,.76),tip,mid)
        fern.pieces+=1
batches=[soil,water,stone,wood,*leaves,*grass,fern,humus,bank,oak]
for b in batches:
    b.finish()
# Контроль посадки после округления до точности игрового буфера.
for b, stride in [(bank,5),(grass[0],5),(grass[1],5),(oak,10),(leaves[0],10),(leaves[1],10)]:
    offsets=[min(h-floor(x,-z) for x,z,h in b.v[i:i+stride]) for i in range(0,len(b.v),stride)]
    print(b.name, "max contact gap", round(max(offsets),4))
    assert max(offsets)<.07
print('Triangles total',sum(len(b.f) for b in batches))
# Исходная опора для проверки посадки. Остаётся только в Blender.
support=bpy.data.meshes.new('BankSupport')
region=[f for f in faces if any(-57<v[0]<6 and -26<v[1]<17 for v in (verts[i] for i in f))]
indices=sorted(set(i for f in region for i in f))
mapping={i:j for j,i in enumerate(indices)}
support.from_pydata([verts[i] for i in indices],[],[tuple(mapping[i] for i in f) for f in region])
support.materials.append(bpy.data.materials.new('Soil'))
support.materials[0].diffuse_color=(.08,.105,.032,1)
sc.collection.objects.link(bpy.data.objects.new('BankSupport',support))
sys.path.insert(0,str(Path(__file__).parent))
import forest_understory
forest_understory.build(Batch,tone,floor,stone,path,CLIENT,sc)
camera=bpy.data.cameras.new('TrailLens')
obj=bpy.data.objects.new('TrailCamera',camera)
sc.collection.objects.link(obj)
sc.camera=obj
sc.render.engine='BLENDER_WORKBENCH'
sc.display.shading.color_type='VERTEX'
sc.display.shading.light='STUDIO'
sc.display.shading.show_cavity=True
sc.display.shading.cavity_type='BOTH'
sc.display.shading.show_shadows=True
sc.render.resolution_x,sc.render.resolution_y,sc.render.resolution_percentage=1000,600,100
for name,eye,target,lens in [('TrailWide',(-18,-6,38),(-18,-6,-3),31),('TrailNear',(-28,-15,1),(-18,-3,-4.3),30)]:
    obj.location=eye
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    camera.lens=lens
    sc.render.filepath=str(OUT/(name+'.png'))
    bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'ForestFloor.blend'))
