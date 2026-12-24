"""Лиственный клён для рощ вдоль реки. Blender 5.2."""
from pathlib import Path
import bpy,random,math,base64,struct
from mathutils import Vector as V
r=random.Random(231)
u=r.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
verts=[]; colors=[]; faces=[]
def add(p,c):
    verts.append(p)
    colors.append(tuple(min(255,max(0,int(v))) for v in c))
    return len(verts)-1
def limb(a,b,w,t):
    axis=(b-a).normalized()
    x=axis.orthogonal().normalized()
    y=axis.cross(x)
    k=len(verts)
    for p,s in [(a,w),(b,t)]:
        for i in range(6):
            add(p+s*(x*math.cos(i*math.tau/6)+y*math.sin(i*math.tau/6)),V((89,61,46))*u(.65,1.15))
    for i in range(6):
        l=k+i;m=k+(i+1)%6
        faces.extend([(l,m,l+6),(l+6,m,m+6)])
def crown(p,s,base):
    def col(h):
        return V((94,142,54)).lerp(V((184,194,71)),max(0,h)*.54)*base*u(.74,1.15)*(.72+.35*h)
    bottom=add(p-V((0,0,.7*s)),col(-1))
    for j in range(3):
        h=(j-1)*.62
        for i in range(9):
            a=i*math.tau/9+j*.31
            d=V((math.cos(a),math.sin(a),0))
            pt=p+s*(d*u(.77,1.28)*(1-h*h*.65)+V((0,0,h*.78+u(-.12,.12))))
            k=add(pt,col(h))
            l=k+1 if i<8 else k-8
            if j: faces.extend([(k-9,l-9,k),(l-9,l,k)])
            else: faces.append((bottom,l,k))
    top=add(p+V((0,0,s*.84)),col(1))
    for i in range(9):faces.append((top-9+i,top-9+(i+1)%9,top))
    for i in range(40):
        a=u(0,math.tau);h=u(-.8,.85)
        d=V((math.cos(a),math.sin(a),0))
        w=V((-d.y,d.x,u(-.9,.9)))*s*.16
        pt=p+s*(d*u(.79,1.08)*(1-h*h*.5)+V((0,0,h*.7)))
        k=add(pt-w,col(h));add(pt+w,col(h));add(pt+s*(d*.31+V((0,0,u(-.25,.25)))),col(h+.16))
        faces.append((k,k+1,k+2))
fork=V((.28,0,3.8))
limb(V((0,0,-.8)),fork,.58,.34)
for i in range(10):
    a=i*2.4
    d=V((math.cos(a),math.sin(a),0))
    mid=fork+d*u(1,2)+V((0,0,u(.35,1.5)))
    end=fork+d*(3.25-i*.29)+V((0,0,1.2+i*.43))
    limb(fork,mid,.235,.14);limb(mid,end,.15,.07)
    crown(end,u(1.7,2.38),.75+i*.035)
    crown(end+d*1.41+V((0,0,.5)),u(.93,1.61),.83+i*.037)
root=Path(__file__).resolve().parents[2]
mesh=bpy.data.meshes.new("Maple")
mesh.from_pydata(verts,[],faces);mesh.update()
obj=bpy.data.objects.new("RiverMaple",mesh);bpy.context.scene.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Leaves",type="FLOAT_COLOR",domain="POINT")
for i,c in enumerate(colors):attr.data[i].color_srgb=(*[x/255 for x in c],1)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'assets/environment/RiverMaple.blend'))
b=bytearray(struct.pack('<HH',len(verts),len(faces)))
for (x,y,z),c in zip(verts,colors):b.extend(struct.pack('<hhhBBB',round(x*100),round(z*100),round(-y*100),*c))
for f in faces:b.extend(struct.pack('<HHH',*f))
(root/'src/client/MapleData.luau').write_text('return "'+base64.b64encode(b).decode()+'"\n',encoding='ascii')
print(len(verts),len(faces))
