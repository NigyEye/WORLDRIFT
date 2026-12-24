"""Create the winged adaptation guardian and its studio portrait in Blender."""
import bpy, math
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi
bpy.ops.wm.read_factory_settings(use_empty=True)
out = Path(__file__).resolve().parents[2] / 'assets/heroes'
out.mkdir(parents=True,exist_ok=True)
def material(name, rgb, metal=0):
    m=bpy.data.materials.new(name); m.diffuse_color=(*rgb,1)
    m.use_nodes=True; p=m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value=(*rgb,1); p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=.37
    return m
bone=material('Old ivory',(.65,.62,.48)); skin=material('Verdigris slate',(.10,.20,.17))
black=material('Volcanic glass',(.035,.047,.058),.56); gold=material('Hammered brass',(.68,.34,.075),.75)
cloth=material('Indigo linen',(.055,.055,.115)); jade=material('Sea glass',(.10,.75,.58),.35)
rig='Body'
def finish(o,n,m):
    o.name=n; o.data.materials.append(m); o['rig']=rig; o['rig_group']=rig
    for p in o.data.polygons:p.use_smooth=True
    return o
def sculpt(n, center, dims,m,tilt=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=8,location=center)
    o=bpy.context.object;o.scale=dims;o.rotation_euler.y=tilt
    return finish(o,n,m)
def blade(n,rows,m,segments=10):
    # Loft elliptical sections; each section has its own spine, width and depth.
    verts=[(x+w*cos(2*pi*i/segments),y+d*sin(2*pi*i/segments),z)
           for x,y,z,w,d in rows for i in range(segments)]
    faces=[tuple(reversed(range(segments)))]
    for j in range(len(rows)-1):
        for i in range(segments):
            a=j*segments+i;b=j*segments+(i+1)%segments;faces.append((a,b,b+segments,a+segments))
    faces.append(tuple(range(len(verts)-segments,len(verts))))
    mesh=bpy.data.meshes.new(n);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(n,mesh);bpy.context.collection.objects.link(o);return finish(o,n,m)
blade('Tapered torso',[(0,0,2,.46,.3),(0,.02,2.35,.54,.32),(0,0,2.70,.70,.39),(0,.02,3.1,.93,.43),(0,.03,3.34,.87,.36),(0,0,3.5,.32,.24)],skin)
sculpt('Neck',(0,0,3.52),(.29,.23,.34),skin)
for s in [-1,1]:
    rig='Body'
    sculpt('Carved pectoral',(s*.41,-.32,3.13),(.49,.17,.25),bone,s*-.13)
    for j in range(3):sculpt('Costal plates',(s*(.22+j*.035),-.33,2.48+j*.19),(.23+j*.035,.10,.13),bone,s*-.14)
    rig='Arm'+('R' if s<0 else 'L'); shell=black if s<0 else bone
    sculpt('Pauldrons',(s*.94,0,3.23),(.39,.37,.35),shell)
    sculpt('Brachium',(s*1.13,-.02,2.89),(.29,.29,.49),shell,-s*.34)
    blade('Vambrace',[(s*1.39,-.20,1.98,.16,.16),(s*1.39,-.13,2.25,.29,.25),(s*1.29,-.03,2.60,.24,.23),(s*1.23,0,2.71,.18,.16)],shell)
    for j in range(3):sculpt('Cuff ridge',(s*1.38,-.16,2.04+j*.085),(.195+j*.024,.18+j*.018,.04),gold)
    sculpt('Palm',(s*1.40,-.21,1.89),(.195,.15,.22),shell)
    for j in range(4):
        x=s*(1.25+j*.09);blade('Talons',[(x,-.36,1.48+abs(j-1)*.045,.009,.012),(x,-.26,1.58,.045,.045),(x,-.21,1.83,.057,.055)],shell,8)
    rig='Leg'+('R' if s<0 else 'L')
    sculpt('Bound thigh',(s*.42,.02,1.66),(.36,.36,.65),cloth,-s*.12)
    blade('Greave',[(s*.57,0,.20,.15,.14),(s*.54,.04,.53,.21,.22),(s*.50,.04,.95,.25,.27),(s*.49,0,1.26,.19,.19)],skin)
    sculpt('Knee guard',(s*.50,-.19,1.14),(.215,.18,.26),gold)
    sculpt('Foot',(s*.57,-.16,.16),(.22,.36,.16),black)
    for j in range(3):
        sculpt('Split toe',(s*(.43+j*.135),-.40,.108),(.083,.23-j*.015,.107),skin)
        sculpt('Toe claw',(s*(.43+j*.135),-.565,.079),(.058,.118,.055),bone)
    for j in range(4):
        sculpt('Linen wrap',(s*.565,.014,.27+j*.077),(.17+j*.012,.157+j*.014,.048),cloth,s*.12*(-1)**j)
    rig='Body'
    blade('Serratus',[(s*.33,-.27,2.19,.08,.075),(s*.47,-.29,2.57,.14,.083),(s*.70,-.19,2.91,.12,.10),(s*.77,-.12,3.10,.052,.055)],skin)
    rig='Arm'+('R' if s<0 else 'L')
    for j in range(3):
        blade('Incised forearm channel',[(s*(1.40+(j-1)*.065),-.345,2.03,.009,.012),(s*(1.43+(j-1)*.08),-.372,2.26,.021,.015),(s*(1.31+(j-1)*.07),-.273,2.51,.013,.016)],gold if s<0 else skin,6)
    rig='Wing'+('R' if s<0 else 'L')
    for j in range(9):
        x=.65+j*.095; z=2.56+j*.12; h=-.52+j*.21
        dx=.99+.012*j
        length=(dx*dx+h*h)**.5
        verts=[]
        for t,width in [(0,.055),(.28,.14),(.6,.145),(.82,.089),(1,.004)]:
            cx=x+dx*t; cz=z+h*t+.17*sin(pi*t); cy=.44+.065*j+.08*t
            for cross,depth in [(-1,0),(0,-.07),(1,0),(0,.035)]:
                verts.append((s*(cx-cross*width*h/length),cy+depth,cz+cross*width*dx/length))
        faces=[(k*4+i,k*4+(i+1)%4,(k+1)*4+(i+1)%4,(k+1)*4+i) for k in range(4) for i in range(4)]
        faces.extend([(3,2,1,0),(16,17,18,19)])
        mesh=bpy.data.meshes.new('Pinion');mesh.from_pydata(verts,[],faces)
        o=bpy.data.objects.new('Pinion',mesh);bpy.context.collection.objects.link(o)
        finish(o,'Floating layered pinion',bone if j%3 else skin)
rig='Body'
for s in [-1,1]:
    for j in range(3):
        blade('Brocade fall',[(s*(.21+j*.085),-.46+j*.033,1.27+j*.10,.045,.03),(s*(.25+j*.083),-.48+j*.035,1.51,.089,.039),(s*(.18+j*.079),-.422+j*.031,1.85,.066,.035),(s*(.17+j*.07),-.391+j*.032,2.15,.07,.032)],cloth if j%2 else skin)
for j in range(12):
    a=2*pi*j/12;x=.49*cos(a);y=.34*sin(a)
    blade('Pleated war skirt',[(x*1.37,y*1.5,1.35+.13*cos(3*a),.13,.10),(x*1.2,y*1.44,1.57,.22,.13),(x,y,2.17,.22,.13)],cloth)
sculpt('Sash',(0,0,2.14),(.62,.43,.13),gold)
rig='Head'
blade('Crested mask',[(0,-.1,3.46,.13,.14),(0,-.09,3.63,.28,.23),(0,-.04,3.91,.35,.27),(0,0,4.09,.26,.24),(0,.04,4.18,.11,.12)],bone)
for s in [-1,1]:
    sculpt('Brow visor',(s*.15,-.286,3.88),(.19,.06,.06),black,-s*.27)
    sculpt('Eye slit',(s*.155,-.335,3.86),(.09,.026,.022),jade,-s*.27)
    blade('Swept temple horn',[(s*.23,0,3.87,.14,.14),(s*.40,.05,4.03,.13,.12),(s*.50,.10,4.27,.08,.08),(s*.52,.18,4.49,.008,.01)],black)
for s in [-1,1]:
    blade('Mandible ridge',[(s*.075,-.254,3.50,.036,.043),(s*.18,-.274,3.61,.058,.045),(s*.25,-.23,3.76,.072,.046)],skin)
    for j in range(3):
        blade('Ceremonial cheek vents',[(s*(.080+.05*j),-.303,3.63+.014*j,.019,.014),(s*(.14+.054*j),-.311,3.74+.013*j,.025,.018)],black,6)
blade('Nasal crest',[(0,-.30,3.69,.045,.057),(0,-.317,3.81,.067,.077),(0,-.29,3.97,.032,.025)],bone)
rig='Halo'
for r in [.55,.66]:
    bpy.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=.042,major_segments=40,minor_segments=8,location=(0,0,4.72))
    finish(bpy.context.object,'Gyroscope',gold)
for j in range(8):
    a=j*pi/4;sculpt('Adaptation seal',(.65*cos(a),.65*sin(a),4.72),(.095,.095,.08),jade)
scene=bpy.context.scene
def point(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(3,-12,5.3));cam=bpy.context.object;point(cam,(0,0,2.53));cam.data.type='ORTHO';cam.data.ortho_scale=5.9;scene.camera=cam
for pos,power,color in [((-4,-5,7),740,(1,.86,.68)),((4,-3,4),510,(.64,.82,1)),((1,4,6),980,(.46,1,.78))]:
    bpy.ops.object.light_add(type='AREA',location=pos);l=bpy.context.object;l.data.energy=power;l.data.color=color;l.data.shape='DISK';l.data.size=4;point(l,(0,0,2.5))
scene.world=bpy.data.worlds.new('Midnight');scene.world.color=(.022,.032,.042)
scene.render.engine='CYCLES';scene.cycles.samples=8;scene.cycles.use_denoising=True
scene.render.resolution_x=600;scene.render.resolution_y=600;scene.render.resolution_percentage=100
scene.render.filepath=str(out/'Mahoraga.png')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Mahoraga.blend'),compress=True)
bpy.ops.render.render(write_still=True)



