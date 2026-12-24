"""Руины на левом хребте. Единицы экспорта соответствуют Roblox studs."""
from pathlib import Path
import bpy,math,random,base64,struct
from math import sin,cos,pi
from mathutils import Vector,Euler
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(736)
u=rng.uniform
verts,faces,colors=[],[],[]
stone=(113,108,116)
rim=(158,146,136)
shale=(80,77,88)
def shaft(x,y,z,w,d,h,tone=stone,angle=0,tilt=0,taper=.93,n=4):
    base=len(verts)
    mat=Euler((0,tilt,angle)).to_matrix()
    shade=u(.75,1.08)
    for k in range(2):
        for i in range(n):
            a=(i+.5)*2*pi/n
            r=(taper if k else 1)*(.7071 if n==4 else .5)
            v=Vector((cos(a)*w*r,sin(a)*d*r,(k-.5)*h))
            verts.append(mat@v+Vector((x,y,z)))
            colors.append(tuple(round(c*shade*(.69+.38*k)) for c in tone))
            if k:
                j=base+i
                l=base+(i+1)%n
                faces.append((j,l,l+n,j+n))
    faces.extend([tuple(reversed(range(base,base+n))),tuple(range(base+n,base+n*2))])
def arch(x,y,z,r,h):
    for side in (-1,1):
        for j in range(6):
            a=j/6
            b=(j+1)/6
            dx=r*side*(a*a-b*b)
            dz=h/6
            shaft(x+r*side*(1-(a*a+b*b)/2),y,z+h*(a+b)/2,1.23,1.8,math.hypot(dx,dz)*1.12,rim,0,math.atan2(dx,dz))
# Проломанная скала и осыпь.
for i in range(29):
    a=2*pi*i/29
    r=u(10,18)
    shaft(r*sin(a),r*cos(a),-3,u(7,14),u(8,15),u(16,35),shale,a,u(-.31,.31),.48,6)
for i in range(16):
    a=2*pi*i/16
    for j in range(13):
        b=a+(j%2)*pi/16
        if j in (6,7,10,11) and abs(sin(4*b))<.45:continue
        belt=j in (4,9,12)
        shaft(10*sin(b),-10*cos(b),j*2.7,4.42,3.55 if belt else 2.44,2.77,rim if belt else stone,b)
    if i%2==0:
        shaft(11*sin(a),-11*cos(a),15,2.7,4,36,stone,a,0,.62)
        shaft(11*sin(a),-11*cos(a),33,2.6,3,1.2,rim,a)
    if i%3:shaft(10*sin(a),-10*cos(a),35,2.12,2.2,u(2.4,5.6),stone,a)
# Два сломанных шпиля и пустая стрельчатая арка.
for s in (-1,1):
    for j in range(3):
        x=s*(9.6+j*1.35)
        top=58-j*3+u(-2,3)+s*2
        shaft(x,-3+j*3,(28+top)/2,2.9,3.8,top-28,stone,0,.025*s,.64)
        for h in (37,top-4,top):
            shaft(x,-3+j*3,h,3.1,4,1,rim)
        shaft(x,-3+j*3,top+2.6,2.2,3.4,6,stone,0,.1*s,.08)
    for j in range(5):
        shaft(s*8.6,-5,35+j*2.2,2.4,2.5,2.3,stone)
    arch(s*7,-10,23,1.65,4)
arch(0,-5,45,8.5,10)
arch(0,-11.7,16,4.4,7)
for s in (-1,1):shaft(4.4*s,-11.7,10,1.35,1.8,12,rim)
# Уцелевшая галерея к западному обрыву.
for j in range(4):
    x=-(11+10*j)
    shaft(x,0,5,3.55,5,32,stone,0,0,.68)
    shaft(x,0,16,4.5,5.6,1.8,rim)
    shaft(x,0,22,3,4,u(4,9),shale)
    if j<3:
        arch(x-5,0,15,4.9,6)
        shaft(x-5,0,22,10.5,3,2.8,stone)
        for k in range(4):
            if rng.random()<.77:shaft(x-1-k*2.5,0,24,1.4,2.4,u(1,3),rim)
# Западная куртина спускается по гребню, затем поворачивает в долину.
moss=(85,97,57)
weathered=(138,132,126)
for j,top in enumerate((24,20,13,16,24,17,10,7,12,16,13,7,4)):
    x=-44-j*5
    shaft(x,0,(top-22)/2,5.25,5,top+22,weathered,0,0,.98)
    shaft(x,0,top,5.4,6,1.3,rim,0,u(-.16,.16))
    if j%3!=1:
        shaft(x,-.4,top+1.4,2.7,4,u(2,4),stone,0,u(-.2,.2))
        shaft(x,-3,(top-14)/2,2.6,4,top+14,stone,0,0,.67)
    for k in range(2):
        shaft(x+u(-2,2),-3,top-k*2,u(1,4),1.3,u(1,3),moss,0,.3,.5,5)
    shaft(x,-5,-14,u(9,17),u(12,21),u(24,43),shale,u(-1,1),u(-.35,.35),.63,6)
# Три пролета над скальными ступенями и сломанный край дозорной башни.
start=len(verts)
for j,top in enumerate((26,22,18,21,13,8,4)):
    x=-j*13
    shaft(x,0,(top-30)/2,5,7,top+30,weathered,0,0,.81)
    shaft(x,0,top-4,5.8,8,1.6,rim)
    shaft(x,-3,(top-29)/2,2.8,6,top+19,stone,0,0,.5)
    if j in (0,1,3):
        h=min(top,(22,18,21,13)[j])-9
        arch(x-6.5,-1,h,5.1,6)
        shaft(x-6.5,0,h+6.6,13,5,2.8,stone)
        shaft(x-6.5,0,h+8,13.3,6,1,rim)
        for k in range(4):
            if rng.random()<.78: shaft(x-2-3*k,0,h+9,1.8,4,u(2,4),weathered)
    for k in range(3):
        shaft(x+u(-6,6),u(-11,-4),-16,u(9,16),u(9,19),u(23,39),shale,u(-1,1),u(-.36,.36),.52,6)
    for k in range(4):
        shaft(x+u(-5,5),u(-7,-3),u(-2,3),u(2,6),3,u(2,5),moss if k%2 else stone,u(-1,1),u(-1,1))
turn=Euler((0,0,1.93)).to_matrix()
for i in range(start,len(verts)):
    verts[i]=turn@verts[i]+Vector((-65,0,0))
# Передний уступ: обвалившиеся ворота с отдельными клинчатыми камнями.
start=len(verts)
pale=(180,173,159)
for side in (-1,1):
    for k in range(7 if side<0 else 5):
        shaft(6*side,0,-3+k*1.65,4.6 if k in (3,4) else 4,4.8,1.67,pale if k==4 else weathered,0,u(-.07,.07))
    for j in range(7 if side<0 else 4):
        a=(j+.5)*pi/14
        shaft(5*side*cos(a),0,4.6+5*sin(a),2.1,4,1.23,pale,0,-side*a,.95)
    for j in range(3):
        x=side*(10+j*3.1)
        for k in range(5-j):
            shaft(x,0,k*1.5-3,3.2,4,1.54,weathered,0,u(-.12,.12))
        shaft(x,-1,3.7-j*1.5,3.4,3.6,.6,moss,0,u(-.19,.19),.8,5)
    for j in range(9):
        shaft(side*u(4,17),u(-6,-2),u(-2,.4),u(1,3),2,u(1,3),moss if j%3==0 else rim,u(-1,1),u(-1,1))
for k in range(9):
    shaft(-8+k*2,0,-6,5,8,11,shale,u(-.5,.5),u(-.2,.2),.75,5)
for x,y,h in ((-17,4,16),(-13,6,11),(13,3,9),(16,5,14)):
    shaft(x,y,0,1.1,1.1,12,(80,56,41))
    for k in range(4):
        shaft(x+u(-.55,.55),y,h*(.22+.19*k),6-k,5-k*.7,h*.52,
              (51+9*k,76+10*k,49+5*k),u(-1,1),u(-.15,.15),.14,6)
for i in range(start,len(verts)):
    verts[i]=Euler((0,0,.24)).to_matrix()@verts[i]+Vector((-4,-153,-6))
mesh=bpy.data.meshes.new("EclipseKeep")
mesh.from_pydata(verts,[],faces)
assert not mesh.validate()
mesh.update()
obj=bpy.data.objects.new(mesh.name,mesh)
bpy.context.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Stone",type="BYTE_COLOR",domain="POINT")
for i,c in enumerate(colors):attr.data[i].color_srgb=tuple(v/255 for v in c)+(1,)
mat=bpy.data.materials.new("Basalt")
mat.use_nodes=True
color=mat.node_tree.nodes.new('ShaderNodeVertexColor')
color.layer_name="Stone"
mat.node_tree.links.new(color.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
obj.data.materials.append(mat)
mesh.calc_loop_triangles()
data=bytearray(struct.pack("<HH",len(verts),len(mesh.loop_triangles)))
for v,c in zip(mesh.vertices,colors):
    x,y,z=v.co
    data.extend(struct.pack("<hhhBBB",round(x*100),round(z*100),round(-y*100),*c))
for t in mesh.loop_triangles:
    assert t.area>1e-6
    data.extend(struct.pack("<HHH",*t.vertices))
encoded=base64.b64encode(data).decode()
assert len(encoded)<150000
print(len(encoded),len(mesh.loop_triangles))
Path("src/client/EclipseKeepData.luau").write_text('return "'+encoded+'"\n')
# Второй меш добавляет резьбу, кладку, стрельчатые окна и утолщения моста.
verts,faces,colors=[],[],[]
rng.seed(9012)
chalk=(193,181,164)
slate=(67,63,78)
silt=(124,115,116)
bronze=(174,116,72)
glass=(32,26,39)

def lancet(x,y,h,w,height):
    shaft(x,y,h,w,.26,height,glass,taper=.99)
    for s in (-1,1):
        shaft(x+s*w*.56,y-.12,h,w*.18,.62,height+.2,rim)
        shaft(x+s*w*.29,y-.1,h+height*.5+w*.37,w*.23,.66,w*.99,chalk,0,-s*.64)
    shaft(x,y-.07,h+height*.52,w*.82,.28,w*.78,glass,taper=.15)
    shaft(x,y-.15,h-height*.5,w*1.6,.8,.42,rim)
    shaft(x,y-.25,h,.15,.25,height,bronze)
    shaft(x,y-.3,h+w*.45,w,.28,.14,bronze)

for i in range(8):
    a=i*pi/4
    first=len(verts)
    for x in (-1.24,1.24):
        shaft(x,-12.7,17,.62,1.8,29,stone,taper=.55)
        shaft(x,-12.7,26,.76,1.63,.65,chalk)
        shaft(x,-12.7,31,.65,1.5,.57,rim)
    for k in range(11):
        shaft(0,-12.9+.08*k,5.5+k*2.35,2.4-k*.07,1.81,2.32,weathered if k%3 else rim)
    for h in (9,15,23,30,34):
        shaft(0,-12.4,h,3.3,3.1,.55,rim,taper=1.09)
        shaft(0,-12.4,h+.54,3.8,3.6,.51,chalk)
    shaft(0,-12,36,2,2,3.5,stone)
    shaft(0,-12,38,2.25,2.25,.5,rim)
    shaft(0,-12,40,2.1,2.1,4,shale,taper=.03)
    shaft(0,-12,42,.35,.35,1.8,bronze,taper=.17)
    if i not in (0,7):
        lancet(4.14,-10.65,19,1.8,5)
        lancet(4.14,-10.65,28,1.5,3.6)
    for j in range(first,len(verts)):
        verts[j]=Euler((0,0,a)).to_matrix()@verts[j]

# Профилированные колонны, ложные окна и конусные пинакли.
for s in (-1,1):
    for k in range(3):
        x=s*(9.6+k*1.35)
        y=k*3-5
        tops=[v.co.z for v in mesh.vertices if abs(v.co.x-x)<1.9 and abs(v.co.y-y-2)<2 and v.co.z>46]
        top=max(tops)-5.6
        for sign in (-1,1):
            shaft(x+sign*1.21,y,(top+32)/2,.68,1.2,top-32,weathered,taper=.52)
            shaft(x+sign*1.21,y,top+1,.85,1.15,4,slate,taper=.08)
        for j in range(int((top-33)/1.44)):
            shaft(x,y,33.6+j*1.44,2.26,.68,1.39,stone if j%4 else rim)
        for h in (35,39,top-5,top-1,top+.4):
            shaft(x,y+1.9,h,3.7,5.6,.37,chalk)
            shaft(x,y+1.9,h-.57,3.35,5,.7,stone,taper=1.13)
        lancet(x,y-.43,42,1.14,4.4)
        shaft(x,y+1.9,top+3,2.81,4.34,6.1,slate,taper=.06,n=6)
        shaft(x,y+1.9,top+6,.4,.4,3.2,bronze,taper=.17)
        for j in range(4):
            shaft(x,y+1.9,top+1+j,2.77-.48*j,4.18-.68*j,.26,rim,n=6)
    for k in range(11):
        a=(k+.5)/11
        shaft(s*8.6*(1-a*a),-6.1,45+10*a,1.07,1.15,math.hypot(10,17.2*a)/11,chalk,0,-s*math.atan(1.72*a))
    for k in range(9):
        shaft(s*4.44,-12.74,7+1.12*k,1.58,.81,1.04,rim)
    lancet(s*2,-11.65,12.7,2.22,7)
print('keep additions',len(verts))
# Аркада с замковыми камнями, водоотводами и проходом между парапетами.
def pier(x,h):
    for i in range(12):
        shaft(x,-2.14,h-1.6*i,3.26-.04*(12-i),1.48,1.53,weathered if i%3 else rim)
    for sign in (-1,1):
        shaft(x+sign*1.44,-2.33,h-9,.74,1.85,19,stone,taper=.52)
        shaft(x+sign*1.44,-2.44,h-1,.93,2,1.1,rim)
    for z in (h-13,h-6,h,h+5):
        shaft(x,0,z,4.22,6.65,.5,rim,taper=1.14)
        shaft(x,0,z+.55,4.88,7.08,.44,chalk)
    shaft(x,-2.11,h+6.6,2.3,2.54,3.2,weathered)
    shaft(x,-2.11,h+8.32,2.72,2.98,.56,rim)
    shaft(x,-2.11,h+10.2,2.25,2.6,3.66,shale,taper=.08)
    shaft(x,-2.11,h+12,.28,.28,2,bronze,taper=.2)
    lancet(x,-3,h+2.67,1.13,3.02)
def span(x,h,r):
    for s in (-1,1):
        for k in range(9):
            a=(k+.5)/9
            angle=-s*math.atan(2*a*r/6)
            shaft(x+s*r*(1-a*a),-1.84,h+6*a,1.32,4.28,math.hypot(6,2*r*a)/9*1.02,weathered,0,angle)
            shaft(x+s*(r+.48)*(1-a*a),-4.01,h+6.65*a,.39,.62,math.hypot(6.65,2*(r+.48)*a)/9*1.08,chalk,0,angle)
    shaft(x,-4.05,h+6,1.43,1,1.93,chalk,taper=1.39)
    shaft(x,-4.61,h+6.29,.75,.22,.75,bronze,0,.785)
    for i in range(6):
        X=x+r*(i-2.5)/3
        shaft(X,-2.39,h+7.61,r/3,3.44,1.64,stone)
        shaft(X,-2.39,h+8.6,r/3,3.95,.48,rim)
        shaft(X,-3.3,h+9,r/3,1.06,.53,weathered)
        if i%2:shaft(X,-3.3,h+9.72,1.12,1.32,1.2,rim)
for j in range(4):
    x=-(11+10*j)
    pier(x,15)
    if j<3:span(x-5,15,4.9)
for j,top in enumerate((24,20,13,16,24,17,10,7,12,16,13,7,4)):
    x=-44-j*5
    for i in range(6):
        shaft(x,-2.6,top-1.28-i*1.45,4.78,1.04,1.39,stone if i%2 else weathered)
    shaft(x,-2.61,top-.24,5.1,1.6,.39,chalk)
start=len(verts)
for j,h in ((0,13),(1,9),(3,4)):
    pier(-13*j,h)
    span(-13*j-6.5,h,5.75)
for i in range(start,len(verts)):
    verts[i]=turn@verts[i]+Vector((-65,0,0))
# Ажурные розетки на поясе и ребристые капители.
for j in range(8):
    first=len(verts)
    shaft(4.5,-11.1,28,2.7,.45,2.7,glass,0,.785)
    for i in range(8):
        a=i*pi/4
        shaft(4.5+1.6*sin(a),-11.42,28+1.6*cos(a),1.38,.49,.36,rim,0,a)
        shaft(4.5+.72*sin(a),-11.36,28+.72*cos(a),.18,.36,1.52,bronze,0,a)
    shaft(4.5,-11.7,28,.8,.42,.8,chalk,0,.785)
    for i in range(6):
        shaft(2.2+i*.9,-11.5,32.6,.65,1.3,1.7,rim,0,0,1.35)
    for i in range(first,len(verts)):
        verts[i]=Euler((0,0,j*pi/4)).to_matrix()@verts[i]
mesh=bpy.data.meshes.new("EclipseBridge")
mesh.from_pydata(verts,[],faces)
assert not mesh.validate()
mesh.update()
obj=bpy.data.objects.new(mesh.name,mesh)
bpy.context.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Stone",type="BYTE_COLOR",domain="POINT")
for i,c in enumerate(colors):attr.data[i].color_srgb=tuple(v/255 for v in c)+(1,)
mat=bpy.data.materials.new("Basalt")
mat.use_nodes=True
color=mat.node_tree.nodes.new('ShaderNodeVertexColor')
color.layer_name="Stone"
mat.node_tree.links.new(color.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
obj.data.materials.append(mat)
mesh.calc_loop_triangles()
data=bytearray(struct.pack("<HH",len(verts),len(mesh.loop_triangles)))
for v,c in zip(mesh.vertices,colors):
    x,y,z=v.co
    data.extend(struct.pack("<hhhBBB",round(x*100),round(z*100),round(-y*100),*c))
for t in mesh.loop_triangles:
    assert t.area>1e-6
    data.extend(struct.pack("<HHH",*t.vertices))
encoded=base64.b64encode(data).decode()
print("detail",len(encoded),len(mesh.loop_triangles))
assert len(mesh.loop_triangles)<20000 and len(encoded)<380000
Path("src/client/EclipseBridgeData.luau").write_text('return "'+encoded[:180000]+'"\n')
Path("src/client/EclipseBridgeTailData.luau").write_text('return "'+encoded[180000:]+'"\n')
scene=bpy.context.scene
scene.render.engine='BLENDER_WORKBENCH'
shade=scene.display.shading
shade.light='STUDIO'
shade.color_type='VERTEX'
shade.show_cavity=True
shade.cavity_type='BOTH'
bpy.ops.object.camera_add(location=(14,-151,35))
scene.camera=bpy.context.object
scene.camera.rotation_euler=(Vector((-18,0,32))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
scene.camera.data.lens=48
scene.render.resolution_x=1024
scene.render.resolution_y=720
scene.render.resolution_percentage=100
scene.render.filepath=str(Path("qa/build/EclipseKeep.png").resolve())
bpy.ops.wm.save_as_mainfile(filepath=str(Path("qa/build/EclipseKeep.blend").resolve()))
bpy.ops.render.render(write_still=True)
