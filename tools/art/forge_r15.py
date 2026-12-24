"""Сменные формы костюмов R15. Запуск из CombatCore в фоновом Blender."""
from pathlib import Path
import math, struct, base64
import bpy, bmesh
from mathutils import Vector
from math import sin,cos,pi
bpy.ops.wm.read_factory_settings(use_empty=True)
palette=[]
for i,grey in enumerate([.17,.29,.49,.73,1]):
    material=bpy.data.materials.new("Finish"+str(i))
    material.diffuse_color=(grey,grey,grey,1)
    palette.append(material)
out=[]
v,f,tones=[],[],[]
def face(ids,t):
    f.append(ids)
    tones.append(t)
def loft(profile,n=12,power=.46,front=False,center=(0,0,0),scale=(1,1,1),tilt=0,fold=0,seams=True):
    # Горизонтальные сечения. Для накладок ось выходит из лицевой плоскости.
    # Extra cross-sections shape catchlights and recessed seams. Keep the
    # square silhouette and the original bounding box of fitted sockets.
    n*=2
    refined=[profile[0]]
    for a,b in zip(profile,profile[1:]):
        h,w,d,t=a
        H,W,D,T=b
        def step(u,k,tone):
            refined.append((h+(H-h)*u,(w+(W-w)*u)*k,(d+(D-d)*u)*k,tone))
        if seams and H-h>.32 and not fold and min(w,d,W,D)>.28:
            step(.10,1,T)
            step(.13,.96,1)
            step(.16,.96,0)
            step(.20,1,4)
        elif H-h>.012 and (seams or W!=w):
            step(.52,1.0 if fold else (1.014 if W!=w else .991),T)
        refined.append(b)
    profile=refined
    base=len(v)
    for k,(h,w,d,t) in enumerate(profile):
        for j in range(n):
            angle=2*pi*j/n
            a,b=cos(angle),sin(angle)
            x=math.copysign(abs(a)**power,a)*w
            z=math.copysign(abs(b)**power,b)*d
            y=h
            if fold:
                z+=fold*cos(x*11)*(.7-.6*h)
            if front:y,z=z,-y
            x,y,z=x*scale[0],y*scale[1],z*scale[2]
            x,y=x*cos(tilt)-y*sin(tilt),y*cos(tilt)+x*sin(tilt)
            v.append((x+center[0],y+center[1],z+center[2]))
            if k:
                i=base+k*n+j
                l=base+k*n+(j+1)%n
                face((i-n,i,l,l-n),t)
    face(tuple(range(base,base+n)),profile[0][3])
    face(tuple(range(len(v)-1,len(v)-n-1,-1)),profile[-1][3])
def jewel(x,y,z,w,h,ang=0,t=3):
    loft([(-.04,.8,.8,1),(0,1,1,2),(.045,.65,.65,t),(.064,.23,.23,4)],6,1,True,(x,y,z),(w,h,1),ang)
def save(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x,-z,y) for x,y,z in v],[],f)
    assert not mesh.validate(),name
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_manifold and e.is_contiguous for e in bm.edges),name
    assert bm.calc_volume(signed=True)>0,name
    bm.free()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location=(len(out)%5*1.65,0,len(out)//5*1.7)
    for material in palette:mesh.materials.append(material)
    for poly,t in zip(mesh.polygons,tones):poly.material_index=t
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=.008)
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.select_set(False)
    mesh.calc_loop_triangles()
    data=bytearray(struct.pack('<HH',len(v),len(mesh.loop_triangles)))
    for point in mesh.vertices:
        x,y,z=point.co
        data.extend(struct.pack('<hhh',round(1024*x),round(1024*z),round(-1024*y)))
    for tri in mesh.loop_triangles:
        assert tri.area>1e-8,name
        data.extend(struct.pack('<HHHB',*tri.vertices,mesh.polygons[tri.polygon_index].material_index))
    out.append('  '+name+' = "'+base64.b64encode(data).decode()+'",')
    print(name,len(v),len(mesh.loop_triangles))
    v.clear();f.clear();tones.clear()
def rings(*rows,**kw):
    loft([(h,w,w,t) for h,w,t in rows],**kw)
rings((-.5,.408,1),(-.425,.5,2),(.409,.5,4),(.5,.426,3),power=.32)
save("Soft")
rings((-.50,.424,1),(-.43,.488,2),(-.33,.5,4),(.22,.5,4),(.4,.462,4),(.50,.37,4),n=16,power=.33,seams=False)
save("Head")
rings((-.5,.39,3),(-.38,.49,4),(.16,.5,4),(.5,.4,3),power=.49,seams=False)
save("Palm")
rings((-.5,.42,0),(-.4,.50,3),(.11,.49,4),(.34,.45,4),(.46,.35,3),(.5,.26,4),n=16)
save("Dome")
rings((-.5,.46,1),(-.44,.5,3),(-.26,.5,4),(-.20,.46,1),(.1,.45,3),(.33,.39,4),(.49,.26,4),(.5,.21,3),n=16,power=.56)
for side in [-1,1]:
    jewel(.28*side,-.04,-.426,.037,.099,.32*side)
    for j in range(3):
        jewel(side*(.085+j*.095),-.34,-.487,.028,.052,.24*side)
save("Pauldron")
rings((-.50,.465,1),(-.36,.5,3),(.28,.5,4),(.50,.47,4),n=16,power=.54)
save("Braid")
rings((-.5,.423,1),(-.45,.46,3),(-.36,.45,4),(-.33,.425,1),(.24,.471,3),(.30,.5,1),(.42,.5,4),(.5,.456,3))
for side in (-1,1):
    jewel(.16*side,-.006,-.44,.028,.27,-.55*side)
    for j in range(3):
        jewel(side*.29,.16-j*.17,-.395,.031,.052,-.45*side)
save("Sleeve")
rings((-.5,.419,1),(-.44,.47,3),(-.34,.455,4),(-.3,.432,1),(.23,.48,4),(.31,.5,2),(.43,.5,4),(.5,.46,3),power=.43)
loft([(-.02,.315,.38,1),(0,.291,.394,2),(.044,.246,.343,4),(.082,.051,.23,3)],6,1,True,(0,-.05,-.431))
for sign in (-1,1):
    for j in range(3):
        jewel(sign*(.15+.018*j),-.2+j*.125,-.48,.022,.091,-.62*sign)
save("Shin")
rings((-.50,.43,1),(-.43,.5,3),(.06,.5,4),(.18,.48,2),(.50,.42,4),power=.38)
save("Shoe")
rings((-.5,.424,1),(-.4,.5,2),(.08,.50,4),(.18,.455,2),(.23,.445,1),(.3,.414,4),(.5,.12,3),n=8,front=True)
save("CutStone")
rings((-.5,.41,1),(-.41,.5,3),(.20,.5,4),(.31,.455,2),(.50,.372,4),front=True,power=.32)
save("Panel")
rings((-.5,.28,1),(-.29,.49,2),(-.12,.50,4),(.06,.41,3),(.43,.098,4),(.5,.015,4),n=6,power=1)
save("Spire")
loft([(-.5,.5,.16,2),(-.414,.49,.16,4),(.12,.45,.16,4),(.5,.428,.14,3)],32,.79,fold=.26)
save("Drape")
loft([(-.5,.48,.42,1),(-.34,.5,.5,3),(-.22,.485,.5,4),(-.12,.48,.48,2),(.29,.485,.492,4),(.5,.47,.424,3)],16,.33)
save("Belt")
# Выпуклые парные шевроны на латах и поясах.
for s in (-1,1):
    for i in range(3):
        jewel(s*(.19+i*.076),.13-i*.12,0,.042,.28-i*.045,-s*(.99+.07*i))
    jewel(s*.433,.19,0,.051,.064)
jewel(0,0,-.03,.095,.31)
save("Pinions")
for i in range(7):
    a=(i-3)*.51
    jewel(.265*sin(a),.265*cos(a)-.12,0,.084,.257,-a)
jewel(0,-.14,-.036,.135,.126)
save("Rosette")
for s in (-1,1):
    for i in range(2):
        jewel(s*(.15+.12*i),-.17+.18*i,0,.058,.245,-s*.95)
    jewel(s*.39,.138,0,.048,.118,s*.42)
jewel(0,.01,-.032,.106,.47)
save("Thunder")
# Перекрывающиеся пластины юбки. Нижняя кромка каждой заходит под следующую.
for j in range(3):
    w=.43+.033*j
    loft([(-.036,w-.034,.18,0),(.0,w,.214,2),(.031,w-.02,.199,4),
          (.04,w-.065,.151,1),(.062,w-.078,.14,3)],
         12,.46,True,center=(0,j*.307-.304,-j*.059))
    for sign in (-1,1):
        jewel(.283*sign,j*.307-.32,-j*.059-.061,.028,.034)
save("Lamellar")
# Дутый окат и узкие складки под наплечником.
rings((-.5,.29,1),(-.39,.4,2),(-.22,.47,3),(-.17,.449,1),(-.13,.492,3),
      (.02,.5,4),(.073,.462,2),(.12,.49,4),(.29,.446,3),(.45,.32,4),(.5,.2,3),power=.83)
save("Gusset")
# Слоистая подошва, узкая союзка, закруглённый носок.
loft([(-.5,.424,.45,0),(-.455,.493,.5,2),(-.31,.5,.5,1),(-.26,.48,.48,0),
      (-.21,.50,.495,3),(-.15,.496,.49,2),(.06,.472,.482,4),
      (.144,.463,.46,3),(.206,.47,.451,1),(.249,.465,.445,4),(.50,.422,.351,3)],16,.51)
save("Sabaton")
# Арка с каплевидной подвеской и боковой зернью.
for sign in (-1,1):
    for j in range(6):
        a=.22+j*.31
        jewel(.36*sign*sin(a),.34*cos(a)-.035,0,.026,.097,-a*sign+sign*pi/2)
    jewel(.345*sign,-.238,0,.045,.099,-.18*sign)
jewel(0,.334,-.04,.061,.14)
jewel(0,-.331,-.04,.066,.165)
save("Filigree")
# Articulated glove shells with transverse ridges and a recessed nail plate.
rings((-.5,.32,1),(-.42,.46,3),(-.24,.5,4),(-.12,.46,2),(-.04,.49,4),
      (.21,.5,4),(.28,.44,1),(.34,.48,3),(.46,.43,4),(.5,.32,3),n=8,power=.46)
save("Phalanx")
result='-- tools/art/forge_r15.py\nreturn {\n'+'\n'.join(out)+'\n}\n'
print('bytes',len(result))
assert len(result)<490000
Path('src/server/ArmorFormsData.luau').write_text(result,encoding="utf-8")
bpy.ops.wm.save_as_mainfile(filepath=str(Path("qa/build/ArmorForms.blend").resolve()))

