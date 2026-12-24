"""Звонница сакуры. Запуск из CombatCore через Blender --background --python."""
import bpy, random, struct, base64
from pathlib import Path
from math import sin, cos, pi
from mathutils import Vector, Euler
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
rng=random.Random(938)
u=rng.uniform
verts,faces,colors=[],[],[]
stone=(147,157,175)
trim=(206,193,166)
gold=(224,160,79)
moss=(103,132,88)

def vertex(p,col,shade):
    verts.append(p)
    colors.append(tuple(min(255,round(c*shade)) for c in col))

def block(x,y,z,w,d,h,col=stone,angle=0,roll=0,*,taper=0,rough=.14,bevel=True):
    # Неровная шестигранная лицевая плоскость. Два угла каждого камня сколоты.
    mat=Euler((.022*sin(x*11+y*17+z*13),roll+.018*cos(47*x+13*y+21*z),angle)).to_matrix()
    shade=u(.8,1.07)
    tint=moss if z>0 and col==stone and rng.random()<.095 else col
    ring=[]
    corner=rng.randrange(4)
    for k,(i,j) in enumerate([(-1,-1),(1,-1),(1,1),(-1,1)]):
        a,b=i*u(.96,1.01),j*u(.94,1.04)
        if bevel and (k-corner)%2==0:
            chip=u(.14,.55)*min(w,h)
            pair=[(a,b-j*chip/h),(a-i*chip/w,b)]
            ring.extend(pair if i*j>0 else reversed(pair))
        else:
            ring.append((a,b))
    n=len(ring)
    base=len(verts)
    layers=[(.5,0,.62),(-.5+rough/d,0,.92),(-.5,1,1.06)] if bevel else [(.5,0,.65),(-.5,0,1)]
    for level,(depth,edge,light) in enumerate(layers):
        for i,j in ring:
            cut=rough*edge*u(.6,1.4)
            wear=sin(x*37+y*23+z*17+i*31+j*19+depth*61)
            pt=Vector((i*(w/2-cut)+.022*wear,depth*d+u(-.02,.02),j*(h/2-cut)*(1+i*taper)+.026*wear))
            vertex(mat@pt+Vector((x,y,z)),tint,shade*light*(.9+.15*j))
        if level:
            start=base+(level-1)*n
            for k in range(n):
                a,b=start+k,start+(k+1)%n
                faces.append((a,b,b+n,a+n))
    faces.append(tuple(reversed(range(base,base+n))))
    faces.append(tuple(range(len(verts)-n,len(verts))))

# Кольцевая кладка. Верх разрушен, по южной стороне уцелели зубцы.
for i in range(16):
    peak=round(13-3*sin(i*pi/8)+2*sin(i*pi/4)+u(-1,1))
    for row in range(-1,peak):
        a=(i+(row%2)*.5)*pi/8
        if abs(sin(a))<.32 and cos(a)>0 and row<6:continue
        if 7<=row<=9 and abs(sin(2*a))<.44:continue
        belt=row in (1,6,10)
        radius=5.1+u(-.13,.13)
        block(radius*sin(a),-radius*cos(a),row*1.12,2.38,1.91 if belt else 1.48,
              1.17,trim if belt else stone,a,u(-.055,.055),
              bevel=cos(a)>-.15 and row>=0)
# Портал с замковым камнем, наружным архивольтом и бронзовым цветком.
for side in [-1,1]:
    for row in range(6):
        block(side*2.15,-5,row*.94,1.06,2,.94,trim,rough=.085)
    for z in (.52,4.7):
        block(side*2.15,-5,z,1.52,2.53,.39,trim,rough=.065)
    block(side*2.71,-5,2.64,.35,1.68,3.98,gold,rough=.055)
    for j in range(5):
        block(side*4.3,-3.3,j*1.35,1.35,3.8-.35*j,1.34,stone,side*.88)
for i in range(13):
    a=pi*(i+.5)/13
    for radius,width,depth,col in [(2.15,1.09,2.28,trim),(2.87,.31,2.44,gold)]:
        block(radius*cos(a),-5,5.1+radius*sin(a),width,depth,.242*radius,
              col,0,-a,taper=width/(2*radius),rough=.055)
block(0,-6.18,7.53,1.41,.56,1.41,stone,0,pi/4,rough=.10)
for i in range(6):
    a=i*pi/3
    block(.38*cos(a),-6.49,7.53+.38*sin(a),.44,.2,.26,gold,0,-a,taper=.32,rough=.035)
block(0,-6.54,7.53,.34,.25,.34,(93,209,211),0,pi/4,rough=.04)
# Обвалившаяся стена и остатки опор.
for side in (-1,1):
    for i in range(9):
        x=side*(6.4+i*2.5)
        for j in range(-1,int(2+2*cos(i*1.4)+u(0,2))):
            block(x+i*.05,1,j*1.16,2.58,2.1,1.17,stone,u(-.09,.09),bevel=j>=0)
        if i in (2,7):
            block(x,1,0,3.1,3.3,9)
            block(x,1,4.7,3.6,3.8,.65,trim)
        for j in range(3):
            block(x+u(-1,1),u(-5,0),u(-.4,.4),u(.9,2),1.4,1.2,stone,u(-1,1),u(-.65,.65))
# Листья с центральным ребром и градиентом до кончика.
def leaf(root,slant,length):
    base=len(verts)
    col=rng.choice([(94,151,84),(143,171,89),(58,121,94),(95,136,68)])
    mat=Euler((u(-.27,.1),slant,u(-.46,.46))).to_matrix()
    for x,y,z,k in [(0,0,0,.53),(-.35,0,-.38,1),(0,-.13,-1,1.24),
                    (.35,0,-.38,.83),(0,-.19,-.4,1.2),(0,.03,-.39,.7)]:
        vertex(root+mat@Vector((x,y,z))*length,col,k)
    for i in range(4):
        a,b=base+i,base+(i+1)%4
        faces.extend([(a,b,base+4),(b,a,base+5)])
for x,y,h in [(-3.9,-4.75,11.8),(3.8,-4.76,11),(-2.8,-5.95,7.8),(2.72,-5.89,6),
              (-11,-.73,5),(17,-.21,3),(5.4,-3,9),(-5.1,-3,9.3)]:
    for strand in range(2):
        length=rng.randint(9,14)
        # Плети входят верхним кончиком в кладку, листья идут по стеблю.
        stalk_x=x+(strand-.5)*.49
        block(stalk_x,y+.03,h-length*.185+.12,.14,.12,length*.37+.44,
              (78,110,57),bevel=False)
        block(stalk_x,y+.59,h,.18,1.31,.16,(90,123,60),bevel=False)
        for j in range(length):
            off=.045*sin(j*.47+strand)+(strand-.5)*.49
            leaf(Vector((x+off,y+u(-.015,.035),h-.37*j)),(-1)**j*u(.12,1.12),u(.84,1.45)*(1-.32*j/length))

mesh=bpy.data.meshes.new("SakuraWatch")
mesh.from_pydata(verts,[],faces)
mesh.update()
obj=bpy.data.objects.new(mesh.name,mesh)
bpy.context.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Stone",type="BYTE_COLOR",domain="POINT")
for i,c in enumerate(colors):attr.data[i].color_srgb=tuple(v/255 for v in c)+(1,)
mat=bpy.data.materials.new("Камень и плющ")
mat.use_nodes=True
color=mat.node_tree.nodes.new('ShaderNodeVertexColor')
color.layer_name="Stone"
pbr=mat.node_tree.nodes.get('Principled BSDF')
mat.node_tree.links.new(color.outputs['Color'],pbr.inputs['Base Color'])
pbr.inputs['Roughness'].default_value=.79
obj.data.materials.append(mat)
mesh.calc_loop_triangles()
data=bytearray(struct.pack("<HH",len(verts),len(mesh.loop_triangles)))
for v,c in zip(mesh.vertices,colors):
    x,y,z=v.co
    data.extend(struct.pack("<hhhBBB",round(x*100),round(z*100),round(-y*100),*c))
for t in mesh.loop_triangles:data.extend(struct.pack("<HHH",*t.vertices))
encoded=base64.b64encode(data).decode()
assert len(encoded)<184950 and len(mesh.loop_triangles)<16000
Path("src/client/WatchtowerData.luau").write_text('return "'+encoded+'"\n')
print(len(encoded),len(mesh.loop_triangles))
bpy.ops.wm.save_as_mainfile(filepath=str(Path("qa/build/SakuraWatch.blend").resolve()))



