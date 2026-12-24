"""Терновый страж. Blender 5.2, вид спереди вдоль +Y, Z вверх."""
from pathlib import Path
import math, random, json, sys
import bpy, bmesh
from mathutils import Vector as V
from math import cos,sin,pi
P=Path(__file__).resolve().parent
r=random.Random(277)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
bpy.context.preferences.filepaths.save_version=0
def mat(name,code,metal=0,rough=.55,glow=0,grain=0):
    m=bpy.data.materials.new(name)
    c=tuple((int(code[i:i+2],16)/255)**2.2 for i in [0,2,4])+(1,)
    m.diffuse_color=c;m.use_nodes=True
    nd=m.node_tree.nodes;lk=m.node_tree.links
    bs=nd.get("Principled BSDF")
    for p,w in [('Base Color',c),('Metallic',metal),('Roughness',rough),('Emission Color',c),('Emission Strength',glow)]:
        bs.inputs[p].default_value=w
    if grain:
        n=nd.new('ShaderNodeTexNoise');n.location=(-700,0)
        n.inputs['Scale'].default_value=grain;n.inputs['Detail'].default_value=5
        a=nd.new('ShaderNodeValToRGB');a.location=(-450,80)
        for e,t,h in zip(a.color_ramp.elements,[.35,.67],[.28,1.22]):
            e.position=t;e.color=tuple(j*h for j in c[:3])+(1,)
        lk.new(n.outputs['Fac'],a.inputs[0]);lk.new(a.outputs[0],bs.inputs['Base Color'])
        b=nd.new('ShaderNodeBump');b.location=(-400,-230);b.inputs['Strength'].default_value=.24;b.inputs['Distance'].default_value=.012
        lk.new(n.outputs['Fac'],b.inputs['Height']);lk.new(b.outputs[0],bs.inputs['Normal'])
    return m
bone=mat('Патина кости','C5B083',grain=5)
ivory=mat('Скол','F7DAA4',grain=9)
armor=mat('Чернёная медь','316562',.68,.37,grain=5)
band=mat('Эмаль','102C34',.45,.42,grain=8)
gold=mat('Латунь','CB9151',.81,.32,grain=6)
edge=mat('Чеканка','FFC678',.74,.31)
wood=mat('Корни','65442F',grain=7)
dark=mat('Глазницы','0A100D')
vine=mat('Плющ','475B2B')
leaves=[mat('Зелень',q,.05,.42) for q in ['76A72F','AABE3A','386431','1F5835']]
silk=mat('Паутина','A3B9AA',.15,.42,.14)
moss=mat('Мох','5D7929',grain=7)
glow=mat('Живица','74FF12',0,.22,2.4)
ember=mat('Искра','F8FFB0',0,.25,7)
cloth=mat('Изношенный бархат','752E3A',grain=7)
rig='Body'
def form(name,verts,faces,m,b=0):
    me=bpy.data.meshes.new(name);me.from_pydata(verts,[],faces)
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free()
    col=bpy.data.collections.get(rig)
    if not col:
        col=bpy.data.collections.new(rig);sc.collection.children.link(col)
    ob=bpy.data.objects.new(rig+'__'+name,me);col.objects.link(ob)
    ob['rig']=rig;ob.data.materials.append(m)
    if b:
        v=ob.modifiers.new('Фаска','BEVEL');v.width=b;v.segments=1;v.angle_limit=.5
    return ob
def sweep(name,rings,m,b=0):
    n=len(rings[0]);N=n*len(rings)
    f=[tuple(reversed(range(n))),tuple(range(N-n,N))]
    for j in range(0,N-n,n):
        for i in range(n):
            a,c=j+i,j+(i+1)%n;f.append((a,c,c+n,a+n))
    return form(name,sum(rings,[]),f,m,b)
def loft(name,path,m,n=8,b=.002,square=False):
    sec=[(cos((i+.5)*2*pi/n),sin((i+.5)*2*pi/n)) for i in range(n)]
    if square:sec=[(-1,-.60),(-.66,-1),(.66,-1),(1,-.60),(1,.60),(.66,1),(-.66,1),(-1,.60)]
    return sweep(name,[[(x+dx*a,y+dy*c,z) for a,c in sec] for x,y,z,dx,dy in path],m,b)
def gem(name,x,y,z,w,d,h,m,n=7):
    return loft(name,[(x,y,z+h*j,w*k,d*k) for j,k in [(-1,.08),(-.25,1),(.4,.96),(1,.07)]],m,n,0)
def plate(name,path,y,d,m,b=.003):
    return sweep(name,[[(x,v,z) for x,z in path] for v in [y,y+d]],m,b)
def twig(name,path,m,w,n=6):
    pts=list(map(V,path));rings=[];axis=V((0,1,0))
    for i,p in enumerate(pts):
        tangent=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        if abs(tangent.dot(axis))>.99:axis=V((1,0,0))
        v=axis.cross(tangent).normalized();axis=tangent.cross(v).normalized()
        radius=w[i] if isinstance(w,list) else w
        rings.append([p+radius*(v*cos(j*2*pi/n)+axis*sin(j*2*pi/n)) for j in range(n)])
    return sweep(name,rings,m)
def leaf(p,dx,dz,size):
    p=V(p);u=V((dx,r.uniform(-.35,.08),dz)).normalized()*size
    v=V((-dz,r.uniform(-.46,.46),dx)).normalized()*size*.34
    mid=p+u*.44+V((0,-.013,0))
    pts=[p,p+u*.21+v*.83,p+u*.53+v,p+u,p+u*.47-v,p+u*.23-v*.95,mid,p+u*.44+V((0,.009,0))]
    fs=[(j,(j+1)%6,t) for j in range(6) for t in (6,7)]
    form('Лист',pts,fs,r.choice(leaves))
def ivy(points,w=.012):
    twig('Плеть',points,vine,[w*(1-.82*i/len(points)) for i in range(len(points))],5)
    for i,(p,q) in enumerate(zip(points,points[1:])):
        p=V(p);q=V(q)
        for j in range(max(1,round((p-q).length/.095))):
            leaf(p.lerp(q,r.random()),(-1)**(j+i),r.uniform(-1.3,.55),r.uniform(.058,.136))
# Череп и ветвистая корона
rig='Head'
loft('Череп',[(0,-.024,z,a,c) for z,a,c in [(2.667,.175,.174),(2.747,.29,.26),(2.905,.353,.287),(3.088,.336,.27),(3.16,.258,.209),(3.196,.13,.106)]],bone,b=.016,square=True)
loft('Челюсть',[(0,-.064,z,a,c) for z,a,c in [(2.54,.114,.117),(2.576,.188,.169),(2.66,.214,.18),(2.74,.234,.203)]],bone,b=.01,square=True)
plate('Оскал',[(-.21,2.699),(.21,2.699),(.17,2.60),(-.17,2.60)],-.281,.09,dark)
plate('Переносица',[(-.044,2.736),(0,2.816),(.044,2.736),(.016,2.716),(0,2.734),(-.016,2.716)],-.309,.04,dark)
for j in range(-3,4):
    x=j*.046;z=2.664+abs(j)*.007
    plate('Резец',[(x-.021,z+.046),(x+.021,z+.046),(x+.018,z-.015),(x-.016,z-.021)],-.295,.051,ivory)
    if j!=-2:gem('Резец',x,-.266,z-.054,.023,.02,.034,bone)
for s in [-1,1]:
    def face(label,pts,y,m,d=.045):plate(label,[(s*x,z) for x,z in pts],y,d,m,.007)
    face('Глазница',[(.037,2.899),(.237,2.973),(.289,2.913),(.222,2.8),(.096,2.789),(.046,2.826)],-.323,dark,.084)
    face('Надбровье',[(.005,2.972),(.236,3.027),(.32,3.001),(.277,2.961),(.045,2.884)],-.345,bone,.09)
    face('Скула',[(.098,2.785),(.235,2.816),(.274,2.851),(.317,2.808),(.242,2.748),(.129,2.725)],-.314,ivory,.123)
    gem('Око',.148*s,-.331,2.866,.056,.016,.045,glow)
    gem('Зрачок',.148*s,-.346,2.87,.018,.006,.035,ember)
    twig('Терн',[(s*.22,0,3.067),(s*.356,.04,3.213),(s*.498,.067,3.28),(s*.59,.086,3.47),(s*.75,.1,3.548)],wood,[.067,.053,.045,.02,.003])
    twig('Шип',[(s*.49,.067,3.276),(s*.455,.087,3.434),(s*.521,.09,3.59)],wood,[.041,.023,.003])
    ivy([(s*.308,-.028,3.145),(s*.39,-.034,3.221),(s*.522,.014,3.32),(s*.56,.092,3.445)])
    twig('Диадема',[(0,-.333,3.002),(s*.204,-.312,3.1),(s*.321,-.18,3.133),(s*.36,.02,3.102),(s*.255,.187,3.063),(0,.251,3.072)],gold,.026)
for x,z,w,m in [(0,3.09,.092,gold),(0,3.09,.063,band),(0,3.09,.036,glow)]:
    y=-.364+w*.33;plate('Печать',[(x,z+w*1.5),(x+w,z),(x,z-w*1.5),(x-w,z)],y,.025,m)
ivy([(.0,-.155,3.16),(.107,-.216,3.172),(.22,-.246,3.136),(.294,-.244,3.05),(.351,-.215,2.97),(.362,-.227,2.774),(.415,-.22,2.66)])
for i in range(31):
    a=r.uniform(-.95,2.7);gem('Мох',.233*cos(a),.19*sin(a)-.023,3.155+r.uniform(-.01,.023),.065,.047,.045,moss,5)
twig('Трещина',[(-.125,-.314,3.11),(-.136,-.321,3.061),(-.103,-.324,3.044),(-.12,-.345,2.98)],wood,[.009,.008,.005,.002])

rig='Body'
for i in range(13):
    gem('Позвонок',0,.055,1.63+i*.081,.117,.127,.086,bone,8)
for s in [-1,1]:
    for j in range(4):
        z=2.41-j*.123;w=.525-j*.048
        twig('Ребро',[(0,.068,z-.023),(s*w*.49,.168,z),(s*w,.03,z+.022),(s*w*.90,-.16,z),(s*w*.65,-.248,z-.059),(s*(.106+j*.015),-.263,z-.097)],bone,[.047,.048,.057,.044,.036,.012],7)
    twig('Ключица',[(0,-.246,2.351),(s*.31,-.224,2.465),(s*.539,.002,2.438)],gold,.051)
    twig('Свод',[(0,-.298,1.968),(s*.178,-.299,2.105),(s*.187,-.319,2.264),(0,-.336,2.419)],armor,[.011,.037,.039,.027])
gem('Сердце дубравы',0,-.309,2.207,.11,.08,.19,gold)
gem('Сердце дубравы',0,-.357,2.207,.081,.071,.149,glow)
for j in range(3):
    z=1.505+.087*j
    loft('Пояс',[(0,0,z,.434,.24),(0,0,z+.079,.411,.213)],gold if j==1 else band,10,.006,True)
for s in [-1,1]:
    for j in range(3):
        x=s*(.25+j*.084)
        L=1.044-.19*j-.15*s
        twig('Полы',[(x,.01,1.61),(x+s*.143,.007,1.33),(x+s*.238,.095,L+.17),(x+s*.24,.179,L)],cloth,[.08,.109,.089,.009],5)
    twig('Тесьма',[(s*.18,-.204,1.541),(s*.2,-.26,1.198),(s*.12,-.277,1.04),(0,-.29,.911)],gold,.015)
plate('Обрядовый плат',[(-.19,1.59),(.19,1.59),(.21,1.181),(0,.91),(-.21,1.181)],-.277,.081,cloth)
plate('Знак дубравы',[(0,1.49),(.091,1.27),(0,1.08),(-.091,1.27)],-.29,.028,gold)
gem('Пряжка',0,-.295,1.645,.133,.067,.153,gold,6)
gem('Пряжка',0,-.339,1.645,.087,.052,.109,armor,6)
ivy([(-.48,-.17,2.478),(-.39,-.246,2.332),(-.425,-.255,2.174),(-.281,-.286,1.99),(-.241,-.187,1.744),(-.066,-.238,1.683)])
for s,side in [(-1,'R'),(1,'L')]:
    rig='Leg'+side;x=s*.319
    twig('Бедро',[(s*.284,0,1.56),(x,0,1.343),(x,-.074,.909)],bone,[.135,.083,.119],8)
    for dx in [-.058,.061]:
        twig('Голень',[(x+dx,-.051,.91+dx*.44),(x+dx,.015,.59),(x+dx,.007,.18+dx*.3)],bone,[.061,.042,.065])
    loft('Сапог',[(x,-.087,0,.193,.318),(x,-.099,.115,.198,.312),(x,-.001,.294,.158,.197),(x,0,.368,.134,.159)],band,b=.017,square=True)
    for z in [.07,.315,.68]:
        loft('Кант',[(x,-.09 if z<.1 else 0,z,.201 if z<.1 else .166,.327 if z<.1 else .194),(x,-.09 if z<.1 else 0,z+.037,.201 if z<.1 else .163,.328 if z<.1 else .194)],gold,square=True)
    loft('Поножа',[(x,0,.334,.14,.164),(x,0,.699,.173,.176),(x,-.028,.815,.139,.169)],armor,square=True)
    gem('Колено',x,-.078,.888,.185,.149,.213,band)
    for w,y,m in [(.158,-.23,gold),(.132,-.252,armor),(.052,-.267,edge)]:
        plate('Наколенник',[(x,y0) if a==0 else (x+a*w,y0) for a,y0 in [(0,.888+w*1.323),(1,.932),(.57,.888-w*.822),(0,.888-w*1.286),(-.57,.888-w*.822),(-1,.932)]],y,.067,m)
    if s==1:
        ivy([(.375,-.208,1.545),(.428,-.126,1.36),(.365,-.136,1.211),(.21,-.144,1.167),(.146,-.114,.95),(.164,-.192,.846),(.385,-.197,.648),(.464,-.164,.477)])
    rig='Arm'+side;x=s*.67
    twig('Плечо',[(s*.505,0,2.438),(x,.017,2.298),(s*.757,0,1.922)],bone,[.133,.075,.089])
    gem('Локоть',s*.757,0,1.932,.126,.118,.123,band)
    for dx in [-.048,.048]:
        twig('Предплечье',[(s*.757+dx,0,1.93),(s*.835+dx,-.119,1.703),(s*.875+dx,-.219,1.498)],bone,[.056,.039,.049])
    loft('Наруч',[(s*.858,-.183,1.558,.133,.135),(s*.822,-.119,1.716,.156,.154),(s*.78,-.058,1.865,.16,.152)],armor,square=True)
    for z,a,c,w in [(1.533,.867,-.197,.145),(1.802,.796,-.069,.17),(1.853,.78,-.058,.168)]:
        loft('Обруч',[(s*a,c,z,w,w),(s*a,c,z+.04,w,w)],gold,square=True)
    gem('Ладонь',s*.88,-.241,1.445,.121,.092,.139,band)
    for i in range(4):
        a=s*(.79+i*.059)
        twig('Палец',[(a,-.296,1.445),(a+s*.022,-.323,1.342),(a+s*.022,-.292,1.237+abs(i-1)*.025),(a,-.245,1.221+abs(i-1)*.025)],bone,[.029,.026,.021,.014],6)
    twig('Большой палец',[(s*.803,-.236,1.483),(s*.722,-.249,1.412),(s*.734,-.262,1.322)],bone,[.037,.031,.023])
    for j in range(3):
        z=2.112+j*.134;w=.24+j*.032 if s<0 else .19+j*.019
        a=s*(.715-.046*j)
        loft('Наплечник',[(a,0,z,w,w*.96),(a,0,z+.123,w*.94,w*.903),(a-.056*s,0,z+.228,w*.68,w*.679)],armor if j!=1 else band,8,.009,True)
        loft('Чеканный кант',[(a,0,z-.01,w+.01,w),(a,0,z+.025,w+.011,w)],gold,8,.003,True)
        for dx in [-.5,.5]:gem('Заклёпка',a+dx*w,-w*.95,z+.079,.022,.021,.022,edge)
    if s<0:
        for i in range(3):
            a=-.549-i*.114
            twig('Сучок',[(a,0,2.532),(a-.095,.026,2.663),(a-.209,.073,2.849-i*.096)],wood,[.083,.055,.005])
        ivy([(-.478,-.129,2.636),(-.656,-.188,2.573),(-.82,-.225,2.511),(-.951,-.151,2.435),(-1.04,-.076,2.32),(-1.029,-.141,2.102),(-.942,-.195,2.048)])
    else:ivy([(.731,-.102,2.278),(.859,-.141,2.112),(.907,-.106,1.999),(.919,-.137,1.779),(.864,-.298,1.707),(.795,-.337,1.601)])
    if s<0:
        ivy([(-.45,-.173,2.522),(-.555,-.304,2.549),(-.689,-.311,2.494),(-.803,-.348,2.422),(-.808,-.338,2.338),(-.932,-.291,2.257),(-.956,-.209,2.14)])
        for k in range(11):
            a=r.uniform(-.793,-.5)
            gem('Мох',a,-.158,2.58+.18*(a+.58),.067,.07,.045,moss,5)
    else:
        ivy([(.768,-.034,2.521),(.844,-.105,2.472),(.881,-.127,2.334),(.939,-.089,2.245),(.996,-.045,2.16),(.97,-.074,2.079),(.96,-.099,1.958)])
# Нити между рукой и латами
rig='Body'
for side in [-1,1]:
    a=V((side*.83,-.255,1.616));b=V((side*.438,-.024,1.572));c=V((side*.605,-.14,2.24))
    paths=[]
    for i in range(6):
        end=a.lerp(b,i/5)
        points=[c.lerp(end,j/6)+V((side*.025*sin(pi*j/6),-.018*sin(pi*j/6),0)) for j in range(7)]
        twig('Нить',points,silk,.0016,4);paths.append(points)
    for j in [2,3,5,6]:
        pts=[p[j] for p in paths]
        for l,h in zip(pts,pts[1:]):
            twig('Паутина',[l,l.lerp(h,.5)-V((0,0,.018)),h],silk,.0013,3)

rig='Studio'
sc.render.engine='CYCLES';sc.cycles.samples=10;sc.cycles.use_denoising=True
sc.render.resolution_x=850;sc.render.resolution_y=1050;sc.render.resolution_percentage=100
sc.world=bpy.data.worlds.new("Сумерки");sc.world.color=(.016,.031,.047)
floor=mat('Сланец','15222A',.15,.42,grain=12)
loft('Пол',[(0,0,-.08,80,80),(0,0,0,80,80)],floor,32)
def light(name,xyz,col,power,size,kind='AREA'):
    lamp=bpy.data.lights.new(name,kind);lamp.energy=power;lamp.color=col
    ob=bpy.data.objects.new(name,lamp);sc.collection.objects.link(ob);ob.location=xyz
    if kind=='AREA':
        lamp.shape='DISK';lamp.size=size
        ob.rotation_euler=(V((0,0,1.97))-ob.location).to_track_quat('-Z','Y').to_euler()
    else:lamp.shadow_soft_size=size
light('Закат',(-3,-4,6),(1,.807,.57),334,3.6)
light('Заполнение',(3,-2,3),(.43,.64,1),94,3)
light('Луна',(1,2.4,4.7),(.39,.91,1),519,2.2)
light('Живица',(0,-.48,2.198),(.23,1,.015),1.93,.15,'POINT')
for s in [-1,1]:light('Пламя',(s*.146,-.403,2.877),(.22,1,.026),.62,.065,'POINT')
cam=bpy.data.cameras.new('Камера');obj=bpy.data.objects.new('Камера',cam);sc.collection.objects.link(obj)
sc.camera=obj;cam.type='ORTHO'
def shot(fn,xyz,z,scale):
    obj.location=xyz;obj.rotation_euler=(V((0,0,z))-obj.location).to_track_quat('-Z','Y').to_euler()
    cam.ortho_scale=scale;sc.render.filepath=str(P/(fn+'.png'))
shot('ThornWarden',(-2.2,-11,3.52),1.81,3.995)
bpy.ops.wm.save_as_mainfile(filepath=str(P/'ThornWarden.blend'))
bpy.ops.render.render(write_still=True)
shot('Portrait',(3.7,-10,3.76),2.735,2.19)
sc.render.resolution_x=820;sc.render.resolution_y=730
bpy.ops.render.render(write_still=True)
