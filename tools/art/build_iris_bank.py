"""Куртины осоки и луговые цветы по поверхности обоих берегов лобби."""
from pathlib import Path
import bpy, math, random, struct, base64, re, subprocess
from mathutils import Vector
from mathutils.bvhtree import BVHTree

bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(__file__).resolve().parents[2]
src=root/'src/client/RiparianValley/Data'
def decode(name):
    def chunks(key):
        text=(src/(key+'.luau')).read_text()
        if 'WaitForChild' in text:
            return ''.join(chunks(n) for n in re.findall('"([^"]+)"',text))
        return ''.join(re.findall('"([^"]+)"',text))
    return subprocess.run(['node','-e',"process.stdout.write(require('node:zlib').zstdDecompressSync(require('node:fs').readFileSync(0)))"],input=base64.b64decode(chunks(name+'Geometry')),capture_output=True,check=True).stdout

points,faces=[],[]
for name in ['WestShore','EastShore','WestSoil','EastSoil','SakuraSoil']:
    data=decode(name)
    nv,nf,x,y,z=struct.unpack_from('<HHfff',data)
    base=len(points)
    for i in range(nv):
        a,b,c=struct.unpack_from('<fff',data,16+i*32)
        points.append((x+a,-z-c,y+b))
    for f in struct.iter_unpack('<HHH',data[16+nv*32:]):
        faces.append(tuple(base+k for k in f))
ground=BVHTree.FromPolygons(points,faces,all_triangles=True)
rng=random.Random(632)
rand=rng.uniform
palette=[(38,57,38),(77,115,56),(148,168,75),(174,184,100),(230,193,121),(230,204,238),(170,128,222),(254,238,202),(233,169,179)]
vertices,triangles,colors=[],[],[]
def vert(p,c):
    vertices.append(p)
    colors.append(c)
    return len(vertices)-1
up=Vector((0,0,1))
def plant(p,s,bloom):
    for i in range(9):
        a=rand(0,6.28)
        d=Vector((math.cos(a),math.sin(a),0))
        w=Vector((-d.y,d.x,0))*s*rand(.038,.085)
        h=s*rand(.56,1.42)
        foot=p+d*rand(.02,.27)*s
        bow=foot+up*h*.66+d*.21*s
        tip=foot+up*h*rand(.67,1.26)+d*rand(.34,.91)*s
        low=vert(foot-w,0)
        vert(foot+w,0)
        vert(bow-w*.82,1)
        vert(bow+w*.82,1)
        vert(tip,rng.choice([1,2,2,3]))
        triangles.extend([(low,low+1,low+2),(low+1,low+3,low+2),(low+2,low+3,low+4)])
    if not bloom:return
    q=p+up*s*rand(1.05,1.7)+Vector((.12,.08,0))*s
    w=Vector((.019,0,0))*s
    k=vert(p-w,0)
    vert(p+w,0)
    vert(q,3)
    triangles.append((k,k+1,k+2))
    for j in range(3):
        center=q+Vector((rand(-.09,.09),rand(-.1,.1),-.12*j))*s
        k=vert(center,4)
        for i in range(5):
            a=math.tau*i/5+j
            d=Vector((math.cos(a),math.sin(a),.62))
            wing=Vector((-d.y,d.x,0))*.075
            t=vert(center+(d*.14+wing)*s,bloom)
            vert(center+(d*.14-wing)*s,bloom)
            triangles.append((k,t+1,t))
# x, глубина, радиус, число розеток, высота
beds=[(-34,30,6,36,1.25),(-27,43,5,26,1.55),(-19,32,6,28,1.15),
      (-12,24,5,28,.98),(-4,14,4,36,1.1),(8,17,5,21,1.25),(18,9,5,24,.92),
      (-60,66,6,25,2),(-54,78,6,29,1.9),(-44,99,5,22,1.88),
      (-71,60,8,28,1.7),(-45,118,6,24,2.1),(-23,61,6,22,1.7),
      (-31,15,4,23,1.12),(-18,10,5,25,1.26),(-9,7,5,25,1.08)]
count=0
for x,y,r,num,h in beds:
    color=rng.choice([5,6,7,8])
    for i in range(num):
        a=rand(0,math.tau)
        reach=r*math.sqrt(rng.random())
        p,n,_,_=ground.ray_cast(Vector((x+math.cos(a)*reach,y+.66*math.sin(a)*reach,60)), -up)
        if p is None or p.z < -11.8 or abs(n.z)<.67:continue
        plant(p-up*.13,h*rand(.63,1.31),color if rng.random()<.42 else None)
        count+=1
assert len(triangles)<20000
mesh=bpy.data.meshes.new('IrisBank')
mesh.from_pydata(vertices,[],triangles)
mesh.update()
obj=bpy.data.objects.new('IrisBank',mesh)
bpy.context.scene.collection.objects.link(obj)
attr=mesh.color_attributes.new(name='Leaves',type='FLOAT_COLOR',domain='POINT')
for i,c in enumerate(colors):
    attr.data[i].color_srgb=(*[x/255 for x in palette[c]],1)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'assets/environment/IrisBank.blend'))
buf=bytearray(struct.pack('<HHH',len(vertices),len(triangles),count))
for (x,y,z),c in zip(vertices,colors):
    buf.extend(struct.pack('<hhhB',round(x*100),round(z*100),round(-y*100),c+1))
for f in triangles:buf.extend(struct.pack('<HHH',*f))
packed=subprocess.run(['node','-e',"process.stdout.write(require('node:zlib').zstdCompressSync(require('node:fs').readFileSync(0)))"],input=buf,capture_output=True,check=True).stdout
s=base64.b64encode(packed).decode()
rgb=','.join('Color3.fromRGB'+str(c) for c in palette)
for i,name in enumerate(['MeadowData','MeadowTailData']):
    half=s[:145000] if i==0 else s[145000:]
    (root/f'src/client/{name}.luau').write_text('return {Palette={'+rgb+'}, Mesh=table.concat({'+','.join('"'+half[j:j+32000]+'"' for j in range(0,len(half),32000))+'})}\\n'.replace('\\n','\n'),encoding='ascii')
print(count,len(vertices),len(triangles),len(s))
