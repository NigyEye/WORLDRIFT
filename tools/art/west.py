"""Западный отрог. Координаты Blender X, -Z, Y относительно центра лобби."""
import bpy, math, random, struct, base64
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(437)
U=rng.uniform
verts,faces,colors=[],[],[]
def vertex(p,c,g):
    verts.append(p)
    colors.append(tuple(round(max(0,min(255,q*g))) for q in c))
    return len(verts)-1
def link(a,b,c,d):
    faces.extend([(a,b,c),(a,c,d)])
def pine(x,y,z,h):
    lean=U(-.08,.08)
    for k in range(5):
        t=k*.16
        r=h*(.24-.044*k)
        n=10
        phase=U(0,4)
        top=vertex((x+h*lean*(t+.43),y,z+h*(t+.43)),(87,111,85),U(.75,1.08))
        row=[]
        for i in range(n):
            angle=phase+i*2*pi/n
            d=r*U(.54,1.29)
            row.append(vertex((x+h*lean*t+d*cos(angle),y+d*sin(angle),z+h*(t+U(-.09,.025)-.093*(i%2))),(35,61,58),U(.64,1.26)))
        for i in range(n):faces.append((row[i-1],row[i],top))
def escarp(start,end,width,height,count,seed):
    start,end=Vector(start),Vector(end)
    tangent=(end-start).normalized()
    normal=Vector((tangent.y,-tangent.x))
    trees=[]
    rows=[]
    for i in range(count):
        u=i/(count-1)
        p=start.lerp(end,u)
        q=u*17+seed
        fault=sin(q*3.1)+.57*cos(q*6.28)+.32*sin(q*12)
        shelf=sin(q*.88)+.41*sin(q*2.7)
        height_here=height*(.73+.16*shelf+.068*fault)*min(1,5*u+.08,6*(1-u)+.06)
        center=p+normal*(5*sin(q*.51)+2*fault)
        row=[]
        for j,(s,t) in enumerate([(1.6,-.35),(1.19,.13),(.99,.33),(.92,.36),(.77,.42),(.76,.6),(.72,.67),(.49,.74),(.5,.91),(.44,.98),(.23,1),(-.15,.96),(-.65,.57),(-1.35,-.3)]):
            pos=center+normal*(width*s+U(-1,1)+2.5*sin(q*2.5+t*2))+tangent*(U(-.42,.42)+2*t)
            z=t*height_here+U(-.7,.7)+1.2*sin(q+t*3)-2
            if j in (0,13):z=-18
            green=j in (3,6,9,10,11) and sin(q*1.7+t)+cos(3*q) > -.63
            shade=[.52,.68,.94,.88,.59,.78,1,.62,.85,1.1,1,.9,.74,.5][j]
            c=(99,114,71) if green else ((114,117,127) if j in (2,6,8,9) else (92,97,111))
            row.append(vertex((*pos,z),c,shade*U(.9,1.09)*(.96+.12*fault)))
            if green and j==10 and rng.random()<.54 and height_here>10:
                for _ in range(rng.randint(1,2)):
                    trees.append((pos.x+U(-2,2),pos.y+U(-2,2),z-1.6,U(4,12)))
            if i and j:link(rows[-1][j-1],row[j-1],row[j],rows[-1][j])
        rows.append(row)
    for a in trees[:16]:pine(*a)
escarp((-245,206),(-97,3),18,23,110,1)
# Хребты вдоль видимого горизонта. Координата d идёт вглубь долины,
# u вправо от замка. Пологая седловина оставляет просвет у правой башни.
def point(u,d,z):
    return (-132+.854*u-.52*d,129+.52*u+.854*d,z)

def mound(u,d,z,w,h,depth,tone,leaf):
    # Неровные, слегка наклонённые пласты песчаника и кроны кустарника.
    phase=U(0,pi)
    rake=U(-.24,.24)
    prev=[]
    rings=[(-.78,.65,.56),(.08,1,.85),(.69,.75,1.05)] if leaf else [(-1.,1,.6),(.48,.97,.78),(.80,.72,1.06)]
    for level,size,brightness in rings:
        row=[]
        for i in range(7):
            a=phase+i*2*pi/7
            x,y=cos(a)*size*U(.88,1.11),sin(a)*size*U(.83,1.14)
            row.append(vertex(point(u+w*x,d+depth*y,z+h*(level+rake*x+U(-.1,.1))),tone,brightness*U(.87,1.15)))
        if prev:
            for i in range(7):link(prev[i-1],prev[i],row[i],row[i-1])
        prev=row
    tip=vertex(point(u,d,z+h),tone,1.13)
    for i in range(7):faces.append((prev[i-1],prev[i],tip))

def shoulder(rear):
    strata=[(-41,-19),(-25,-15),(-12,-10),(-9,-7),(-6,-6.4),(-4,-2.5),(0,0),(7,-.3),(19,-4),(37,-16)]
    if rear:
        strata=[(-45,-21),(-30,-14),(-12,-9),(-5,-3),(0,0),(15,-2),(37,-17)]
    rows=[]
    samples=91 if not rear else 60
    for i in range(samples):
        u=-100+221*i/(samples-1)
        level=(24-0.155*u+3.1*cos(u*.088+1.9)) if rear else (21-.14*u+1.9*cos(.124*u-.3))
        level+=1.2*sin(.32*u)+.56*cos(.62*u)
        level=min(level,28,5+(u+100)*.53,(121-u)*.55-3)
        axis=(76 if rear else 26)+8*sin(.053*u)+2*cos(.18*u)
        row=[]
        for j,(offset,loss) in enumerate(strata):
            t=u+U(-.36,.36)
            d=axis+offset+U(-.36,.36)
            h=level+loss+U(-.55,.55)+1.08*sin(.26*u+.19*offset)
            if j==0 or j==len(strata)-1:h=-22
            elif j in (1,2):h+=1.55*sin(.21*t+1.6*j)
            green=j in ((3,4,5) if rear else (1,3,6,7,8))
            color=(96,121,97) if green else (114,123,136)
            if rear:color=(109,130,142) if green else (123,135,157)
            row.append(vertex(point(t,d,h),color,U(.83,1.03) if green else U(.77,.96)))
            if i and j:link(rows[-1][j-1],row[j-1],row[j],rows[-1][j])
        rows.append(row)

    # Группы кустов в карманах, рваная бровка сланца и несколько рощ,
    # прижатых к грунту. Высоты берём из тех же вершин, что идут в игру.
    if rear:return
    for start,length,band in [(48,15,2),(58,10,1),(67,9,2),(77,8,2),(18,7,6),(26,4,3),(33,8,6),(45,5,4),(51,6,6),(62,8,3),(68,9,6),(78,6,3)]:
        for i in range(start,start+length,2):
            x,y,z=verts[rows[i][band]]
            u,d=.854*(x+132)+.52*(y-129),-.52*(x+132)+.854*(y-129)
            if band<=2:
                mound(u,d,z-1,U(3.3,6.6),U(2.4,4.7),U(3,5),(100,109,111),False)
            else:
                mound(u,d,z-.65,U(3.1,6.3),U(1.7,3.8),U(2,4),(116,120,125),False)
    for start,length,band in [(49,6,2),(56,7,1),(64,3,2),(68,9,1),(18,4,6),(27,3,6),(36,3,3),(46,3,6),(55,6,5),(64,3,6),(69,6,3),(78,5,6)]:
        for i in range(start,start+length):
            x,y,z=verts[rows[i][band]]
            u,d=.854*(x+132)+.52*(y-129),-.52*(x+132)+.854*(y-129)
            r=U(2,3.8)
            mound(u,d,z+.3*r,r,r*U(.74,1.27),r,(61,91,66),True)
            if i%3==0:pine(x,y,z-.7,U(4,7))

shoulder(True)
shoulder(False)
mesh=bpy.data.meshes.new("West")
mesh.from_pydata(verts,[],faces)
obj=bpy.data.objects.new("West",mesh)
bpy.context.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Stone",type="BYTE_COLOR",domain="POINT")
for i,c in enumerate(colors):attr.data[i].color_srgb=tuple(v/255 for v in c)+(1,)
# В Studio цвета идут на вершины материала Rock. В Blender они также
# видны в режиме Material Preview при свободном осмотре.
mat=bpy.data.materials.new("Stone")
mat.use_nodes=True
color_node=mat.node_tree.nodes.new('ShaderNodeVertexColor')
color_node.layer_name=attr.name
mat.node_tree.links.new(color_node.outputs["Color"],mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"])
mesh.materials.append(mat)
data=bytearray(struct.pack("<HH",len(verts),len(faces)))
for (x,y,z),c in zip(verts,colors):
    data.extend(struct.pack("<hhhBBB",round(x*100),round(z*100),round(-y*100),*c))
for f in faces:data.extend(struct.pack("<HHH",*f))
encoded=base64.b64encode(data).decode()
print("West",len(encoded),len(verts),len(faces),flush=True)
assert len(encoded)<197000
Path("src/client/WestRidgeData.luau").write_text('return "'+encoded+'"\n')
with bpy.data.libraries.load(str(Path("qa/build/EclipseKeep.blend").resolve())) as (src,dst):
    dst.objects=src.objects
for o in dst.objects:
    if o and o.type=='MESH':
        bpy.context.collection.objects.link(o)
        o.location=(-132,129,10)
        o.rotation_euler.z=.35
        o.scale=(.78,)*3
scene=bpy.context.scene
scene.render.engine='BLENDER_WORKBENCH'
shade=scene.display.shading
shade.light='STUDIO'
shade.color_type='VERTEX'
shade.show_cavity=True
shade.cavity_type='BOTH'
bpy.ops.object.camera_add(location=(-13,-82,26))
scene.camera=bpy.context.object
scene.camera.rotation_euler=(Vector((-141,129,29))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
scene.camera.data.lens=51
scene.render.resolution_x=960
scene.render.resolution_y=480
scene.render.resolution_percentage=100
scene.render.filepath=str(Path("qa/build/WesternRidge.png").resolve())
bpy.ops.wm.save_as_mainfile(filepath=str(Path("qa/build/WesternRidge.blend").resolve()))
bpy.ops.render.render(write_still=True)

scene.camera.location=(-57,52,43)
scene.camera.rotation_euler=(Vector((-110,153,17))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
scene.render.filepath=str(Path("qa/build/WesternRidgeSlope.png").resolve())
bpy.ops.render.render(write_still=True)
