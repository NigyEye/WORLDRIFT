"""Build the separate continuous-surface guardian study, with articulated basalt pinions and an orbital astrolabe."""
import bpy, math
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi, exp, sqrt
root=Path(__file__).resolve().parents[2]/'assets/heroes'
out=root/'studies'
out.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(root/'Mahoraga.blend'))
for o in list(bpy.data.objects):
    if o.type=='MESH' :
        bpy.data.objects.remove(o,do_unlink=True)
def surface_material(name,color,rough,metal,grain,strength):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    nodes=m.node_tree.nodes;link=m.node_tree.links.new;p=nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    noise=nodes.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=grain;noise.inputs['Detail'].default_value=3
    bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=strength;bump.inputs['Distance'].default_value=.014
    link(noise.outputs['Fac'],bump.inputs['Height']);link(bump.outputs['Normal'],p.inputs['Normal'])
    return m
hide=surface_material('Fossil ivory hide',(.36,.365,.28),.57,.04,57,.26)
slate=surface_material('Carbonised basalt',(.037,.046,.047),.40,.32,27,.34)
lip=surface_material('Recessed cartilage',(.069,.034,.035),.55,.03,46,.17)
horn=surface_material('Laminated horn',(.19,.15,.095),.35,.2,63,.32)
silk=surface_material('Oxide red flax',(.20,.037,.025),.75,.02,260,.35)
linen=surface_material('Carbon linen',(.038,.049,.057),.81,.01,300,.35)
brass=bpy.data.materials['Hammered brass'];eye=bpy.data.materials['Sea glass']
rig='Body'
def obj(name,verts,faces,mat):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);o['rig']=o['rig_group']=rig;mesh.materials.append(mat)
    for f in mesh.polygons:f.use_smooth=True
    return o
def rings(name,fn,n,k,mat):
    v=[fn(j/k,i*2*pi/n) for j in range(k+1) for i in range(n)]
    f=[tuple(reversed(range(n))),tuple(range(k*n,(k+1)*n))]
    f.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for j in range(k) for i in range(n))
    return obj(name,v,f,mat)
def interp(rows,u):
    p=min(len(rows)-1.000001,max(0,u*(len(rows)-1)));i=int(p);t=p-i
    a,b,c,d=[rows[max(0,min(len(rows)-1,i+x))] for x in [-1,0,1,2]]
    return [(.5*((2*B)+(-A+C)*t+(2*A-5*B+4*C-D)*t*t+(-A+3*B-3*C+D)*t**3)) for A,B,C,D in zip(a,b,c,d)]
def tube(name,rows,mat,segments=14):
    def fn(t,a):
        x,y,z,w,h=interp(rows,t)
        d=Vector(interp(rows,min(1,t+.002))[:3])-Vector(interp(rows,max(0,t-.002))[:3])
        d.normalize();v=d.cross(Vector((0,1,0)))
        if v.length<.05:v=d.cross(Vector((1,0,0)))
        v.normalize();u=d.cross(v).normalized()
        return Vector((x,y,z))+v*(max(.001,w)*cos(a))+u*(max(.001,h)*sin(a))
    return rings(name,fn,segments,len(rows)*4,mat)
def g(v):return exp(-min(100,v*v))
profile=[(1.96,.41,.25),(2.17,.51,.31),(2.39,.50,.31),(2.62,.61,.35),(2.85,.77,.39),(3.10,.89,.42),(3.31,.92,.39),(3.43,.73,.32),(3.53,.38,.25),(3.64,.25,.20)]
def torso(t,a):
    z,w,d=interp(profile,t);x=w*cos(a);q=abs(x);front=max(0,-sin(a))**1.7;back=max(0,sin(a))**2
    pectoral=.14*g((q-.40)/.35)*g((z-3.15-.085*q)/.14)-.045*g((z-2.99-.12*q)/.042)*g((q-.42)/.39)
    abdominal=.071*g((q-.18)/.16)*sum(g((z-level-.085*q)/.10) for level in (2.36,2.57,2.78,2.96))
    oblique=.080*g((q-.46-(z-2.65)*.40)/.12)*g((z-2.66)/.36)
    clavicle=.055*g((z-3.38+.07*cos(q*5))/.042)*g((q-.46)/.38)
    sternum=-.045*g(x/.068)*g((z-2.90)/.51)
    ribs=.024*cos((z-.65*q)*37)*g((q-.61)/.18)*g((z-2.91)/.25)
    return x,d*sin(a)-front*(pectoral+abdominal+oblique+clavicle+sternum+ribs)+back*.065*g((q-.29)/.19)*g((z-3.0)/.34),z
rings('Continuous pectoral, rib, abdominal and clavicle sculpt',torso,112,96,hide)
for s in [-1,1]:
    rig='Arm'+('L' if s>0 else 'R');m=hide if s>0 else slate
    arm=[(s*.73,.025,3.35,.16,.19),(s*.95,.015,3.30,.31,.30),(s*1.08,-.01,3.13,.30,.29),(s*1.15,-.03,2.92,.245,.27),(s*1.22,.00,2.73,.20,.22),(s*1.23,.045,2.61,.18,.20),(s*1.31,-.015,2.48,.23,.23),(s*1.39,-.12,2.25,.205,.177),(s*1.42,-.19,2.04,.132,.129),(s*1.42,-.23,1.92,.164,.113),(s*1.41,-.26,1.80,.152,.090)]
    tube('Extensor and flexor mass',arm,m,32)
    for j in range(4):
        fx=s*(1.29+j*.083);end=1.52+.038*abs(j-1);curl=(.9-.105*j if s<0 else .16+.09*j)
        tube('Articulated digit',[(fx,-.27,1.85,.054,.064),(fx+s*.014,-.292,1.74,.047,.052),(fx+s*.017,-.34-.08*curl,end+.085+.09*curl,.043,.047),(fx,-.395-.12*curl,end+.17*curl,.031,.034),(fx-s*.015,-.422-.065*curl,end+.012+.22*curl,.009,.013)],m)
        tube('Dorsal tendon',[(fx,-.343,1.82,.026,.015),(s*(1.41+(j-1.4)*.061),-.34,1.93,.019,.012),(s*(1.42+(j-1.4)*.047),-.325,2.03,.012,.01)],horn)
    tube('Opposed thumb',[(s*1.33,-.249,1.99,.083,.075),(s*1.24,-.26,1.91,.070,.067),(s*1.18,-.31,1.81,.052,.05),(s*1.20,-.375,1.74,.034,.04),(s*1.23,-.387,1.74,.009,.012)],m)
    for j in range(4):
        tube('Carved forearm ridges',[(s*(1.42+(j-1.5)*.046),-.285,2.045,.008,.008),(s*(1.40+(j-1.5)*.071),-.298,2.27,.023,.018),(s*(1.31+(j-1.5)*.086),-.225,2.48,.028,.020),(s*(1.23+(j-1.5)*.07),-.150,2.59,.008,.007)],horn if s<0 else hide)
    for j in range(3):
        tube('Deltoid fibre',[(s*(.76+.018*j),-.10+.06*j,3.40,.012,.011),(s*(.99+.047*j),-.235+.066*j,3.28,.044,.038),(s*(1.12+.041*j),-.21+.053*j,3.07,.037,.035),(s*(1.17+.024*j),-.157+.035*j,2.91,.009,.009)],m)
    rig='Leg'+('L' if s>0 else 'R')
    tube('Grounded quadriceps, shin and ankle',[(s*.36,.03,2.03,.27,.28),(s*.42,.04,1.75,.32,.32),(s*.47,-.015,1.46,.25,.26),(s*.50,-.055,1.20,.18,.21),(s*.53,.014,.98,.21,.21),(s*.55,.065,.82,.218,.231),(s*.57,.07,.52,.138,.155),(s*.58,.048,.26,.116,.131),(s*.58,-.02,.14,.14,.131)],hide,28)
    tube('Instep',[(s*.58,.16,.14,.112,.10),(s*.58,0,.168,.145,.128),(s*.58,-.19,.113,.17,.101),(s*.58,-.32,.08,.167,.074)],hide)
    for j in range(4):
        x=s*(.445+j*.084);tube('Toes',[(x,-.24,.085,.063,.071),(x,-.36,.08,.056,.062),(x,-.46+j*.026,.064,.044,.046),(x,-.49+j*.026,.058,.019,.014)],hide)
    for j in range(6):
        z=.27+j*.07;wx=.14+j*.009
        rings('Wound linen binding',lambda t,a:(s*.57+(wx+.009*sin(3*a))*cos(a),.052+(wx+.01)*sin(a),z+.053*t+.032*cos(a+.8*j)),32,2,linen)
rig='Body'
for idx,(start,arc,base,top,mat) in enumerate([(-pi,2*pi,1.29,2.19,linen),(-2.85,3.66,1.12,2.19,silk),(.72,2.44,1.46,2.18,linen)]):
    n=80;k=17;v=[];f=[]
    for j in range(k+1):
        t=j/k
        for i in range(n+1):
            a=start+arc*i/n; phase=18*a+.8*sin(2*a)+1.6*t
            fold=(.036+.035*(1-t))*cos(phase)+.013*cos(2*phase)
            rad=1+.43*(1-t)+.11*sin(pi*t)+fold+idx*.095
            z=base+(top-base)*t+(.13*sin(3*a+.4)+.068*cos(phase))*(1-t)
            v.append((.585*rad*cos(a),.414*rad*sin(a),z))
    for j in range(k):
        for i in range(n):
            p=j*(n+1)+i;f.append((p,p+1,p+n+2,p+n+1))
    o=obj('Overlapping cut and folded linen',v,f,mat);mod=o.modifiers.new('Hem thickness','SOLIDIFY');mod.thickness=.012
for j in range(4):
    rings('Wrapped girdle',lambda t,a:((.703-.017*j)*cos(a),(.515-.012*j)*sin(a),2.047+.042*j+.052*t+.032*sin(2*a+j*.36)),64,3,slate if j%2==0 else horn)
rig='Head'
head=[(3.47,.095,.09),(3.57,.16,.17),(3.68,.237,.22),(3.79,.27,.20),(3.89,.305,.207),(4.02,.315,.218),(4.13,.255,.20),(4.22,.135,.135),(4.28,.03,.04)]
def skull(t,a):
    z,w,d=interp(head,t);x=w*cos(a);q=abs(x);front=max(0,-sin(a))
    bridge=.105*g(x/.065)*g((z-3.85)/.18)
    brow=.076*g((z-3.98-.32*q)/.059)*g((q-.156)/.13)
    cheek=.073*g((z-3.78-.4*q)/.052)*g((q-.185)/.08)
    orbit=-.062*g((z-3.88-.24*q)/.056)*g((q-.17)/.11)
    return x,-.058+d*sin(a)-front*(bridge+brow+cheek+orbit),z
rings('Continuous horned skull',skull,80,68,hide)
for s in [-1,1]:
    tube('Angular orbital buttress',[(s*.032,-.31,3.971,.018,.022),(s*.092,-.302,3.992,.041,.040),(s*.202,-.252,4.043,.043,.042),(s*.286,-.192,4.061,.034,.035),(s*.315,-.134,4.036,.014,.02)],hide)
    tube('Taut jawline',[(s*.04,-.259,3.526,.035,.037),(s*.114,-.261,3.561,.046,.043),(s*.204,-.226,3.614,.053,.055),(s*.241,-.19,3.737,.042,.038)],hide)
    tube('Recessed eye',[(s*.068,-.269,3.90,.008,.012),(s*.126,-.257,3.927,.035,.023),(s*.21,-.221,3.959,.025,.02),(s*.27,-.185,3.978,.003,.009)],slate)
    tube('Luminous iris',[(s*.127,-.280,3.924,.004,.005),(s*.15,-.275,3.939,.012,.01),(s*.176,-.262,3.946,.004,.003)],eye)
    tube('Swept crown',[(s*.21,.025,4.05,.105,.116),(s*.35,.05,4.13,.107,.095),(s*.42,.09,4.27,.065,.074),(s*.39,.115,4.43,.034,.042),(s*.33,.12,4.54,.002,.003)],horn)
    tube('Cheek tusk',[(s*.209,-.17,3.70,.067,.051),(s*.249,-.207,3.75,.045,.041),(s*.25,-.226,3.825,.007,.01)],horn)
    for j in range(3):
        tube('Nuchal plume',[(s*.24,.08,3.86-j*.05,.065,.06),(s*(.37+.023*j),.20,3.86-j*.11,.072,.052),(s*(.49+.023*j),.30,3.98-j*.17,.013,.017)],horn)
tube('Lip cleft',[(-.153,-.239,3.70,.007,.01),(-.08,-.309,3.674,.019,.01),(0,-.322,3.681,.017,.008),(.08,-.309,3.674,.018,.011),(.153,-.24,3.70,.007,.01)],lip)
for j in range(7):
    x=(j-3)*.029
    tube('Exposed enamel',[(x,-.320+abs(x)*.14,3.694,.011,.009),(x,-.323+abs(x)*.14,3.675,.008,.007),(x,-.323+abs(x)*.14,3.67,.002,.003)],horn,8)
# Each floating wing has an articulated spar, overlapping coverts, and long split primaries.
quill = surface_material('Oxidised flight vane', (.23,.29,.25), .46, .22, 43, .30)
patina = surface_material('Dark verdigris', (.057,.128,.108), .44, .30, 39, .26)
for side in (-1, 1):
    rig = 'WingL' if side > 0 else 'WingR'
    tube('Wing spar', [(side*.94,.58,2.75,.072,.065),(side*1.36,.65,3.05,.135,.13),
         (side*1.82,.75,3.58,.11,.082),(side*2.13,.88,3.96,.067,.052),
         (side*2.29,.98,4.22,.012,.016)], slate)
    for index in range(11):
        u=index/10
        x=1.12+1.07*u
        z=2.82+1.27*u
        reach=.52+.69*sin(pi*u*.68)
        fall=.57*cos(pi*u)-.18
        tube('Primary vane', [(side*x,.71,z,.069,.038),
             (side*(x+reach*.37),.79+.15*u,z+fall*.22,.149-.025*u,.053),
             (side*(x+reach*.75),.93+.16*u,z+fall*.80,.103-.021*u,.043),
             (side*(x+reach),1.08+.17*u,z+fall,.009,.006)],
             quill if index%3 else patina, 12)
        if index < 8:
            tube('Tapered covert', [(side*(x-.11),.54,z+.04,.046,.027),
                 (side*(x+.16),.57,z+.02,.12,.056),(side*(x+.43),.68,z-.16,.076,.03),
                 (side*(x+.56),.76,z-.31,.008,.006)], hide if index%2 else patina,12)
    for index in range(5):
        z=2.8+.14*index
        tube('Metal ligament',[(side*(1.1+.09*index),.51,z,.015,.013),
             (side*(1.31+.12*index),.55,z+.14,.023,.016),
             (side*(1.48+.12*index),.63,z+.34,.007,.006)],brass,8)

rig='Halo'
for radius,thickness,tilt,start,arc in [(.60,.042,.22,.1,5.72),(.79,.029,-.29,2.7,4.74)]:
    rows=[]
    for index in range(24):
        a=start+arc*index/23
        rows.append((radius*cos(a),.35+radius*sin(a),4.68+tilt*cos(a),thickness,thickness))
    tube('Section of orbital astrolabe',rows,brass,9)
for index in range(6):
    a=index*pi/3
    x,y,z=.67*cos(a),.35+.67*sin(a),4.68+.13*cos(a)
    tube('Astrolabe calibration tooth',[(x*.93,y,z-.081,.044,.032),
         (x,y,z,.065,.043),(x*1.10,y,z+.081,.011,.011)],patina,8)

# Bake low-frequency variation as point colours. The same tones survive Roblox export.
for sculpt in bpy.context.scene.objects:
    if sculpt.type != 'MESH' or not sculpt.data.materials:
        continue
    material = sculpt.data.materials[0]
    base = material.diffuse_color
    layer = sculpt.data.color_attributes.new(name='VertexTint',type='FLOAT_COLOR',domain='POINT')
    sculpt.data.color_attributes.active_color = layer
    for vertex in sculpt.data.vertices:
        x,y,z=vertex.co
        wash=1 + .11*sin(10*z+5*x)*cos(7*y-3*z)+.06*sin(29*x+23*z)
        layer.data[vertex.index].color=(*(max(0,min(1,channel*wash)) for channel in base[:3]),1)
    if material.use_nodes and not material.node_tree.nodes.get('VertexTint'):
        nodes=material.node_tree.nodes
        tint=nodes.new('ShaderNodeVertexColor');tint.name='VertexTint';tint.layer_name='VertexTint'
        material.node_tree.links.new(tint.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
for joint, location in {'ArmR':(-.91,.02,3.30), 'ArmL':(.91,.02,3.30), 'Head':(0,0,3.54)}.items():
    point = bpy.data.objects.new('Joint ' + joint, None)
    bpy.context.collection.objects.link(point)
    point.location = location
    point['export_joint'] = joint

scene=bpy.context.scene
scene.world.color=(.14,.16,.17)
cam=scene.camera;cam.location=(2.4,-13.0,4.65);cam.rotation_euler=(Vector((0,0,2.44))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.ortho_scale=7.35
scene.render.resolution_x=960;scene.render.resolution_y=1000;scene.cycles.samples=16
scene.render.filepath=str(out/'Mahoraga_Sculpt.png');bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Mahoraga_Sculpt.blend'),compress=True)
bpy.ops.render.render(write_still=True)



