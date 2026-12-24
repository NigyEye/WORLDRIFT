"""Перенос Странника из Meshy в суставы HeroMesh с запеканием цвета по вершинам."""
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import ROOT, base_color, finish_piece
from export_meshy_armor import encode

from math import sin,cos,pi

# Сечения многослойной брони. Последняя координата задаёт свес по краю.
steel=(53,43,64)
gold=(182,129,84)
ruby=(183,18,55)
def loft(obj, rings, count=16):
    mesh=obj.data
    bm=bmesh.new()
    bm.from_mesh(mesh)
    tint=bm.verts.layers.color['BootColor']
    previous=None
    for x,y,z,w,d,drop,col in rings:
        ring=[]
        for i in range(count):
            angle=2*pi*i/count
            a,b=cos(angle),sin(angle)
            v=bm.verts.new((x+w*a,y+d*b,z-drop*abs(b)**5))
            v[tint]=tuple(k/255 for k in col)+(1,)
            ring.append(v)
        if previous:
            for i in range(count):
                bm.faces.new([previous[i-1],previous[i],ring[i],ring[i-1]])
        else:bm.faces.new(ring[::-1])
        previous=ring
    bm.faces.new(ring)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3])
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

def brooch(obj,x,y,z,size):
    loft(obj,[(x,y,z+h*size,w*size,d*size,0,c) for h,w,d,c in [
        (-1,.08,.04,gold),(-.12,.66,.28,gold),(0,.68,.32,gold),(.85,.13,.09,gold)]],8)
    loft(obj,[(x,y-.22*size,z+h*size,w*size,d*size,0,c) for h,w,d,c in [
        (-.74,.06,.04,(68,5,39)),(-.04,.47,.29,ruby),(.26,.34,.23,(246,39,67)),(.68,.05,.04,(255,122,102))]],6)

def embellish(obj,part):
    if part=='Body':
        loft(obj,[(.025,-.105,z,w,d,drop,col) for z,w,d,drop,col in [
            (.32,.755,.612,.14,gold),(.35,.76,.615,.14,gold),(.39,.765,.62,.14,steel),
            (.64,.75,.615,.07,steel),(.68,.746,.611,.07,gold),(.71,.74,.61,.07,gold),(.72,.66,.54,.07,steel)]],24)
        brooch(obj,.025,-.735,.36,.28)
        brooch(obj,.04,-.765,1.63,.19)
    if part.startswith('Arm'):
        side=1 if part=='ArmL' else -1
        x,y,z=(.8,-.165,1.77) if side==1 else (-.635,.17,1.72)
        for tier in range(2):
            loft(obj,[(x+side*(.115*tier+shift),y,z-.24*tier+h,w,d,drop,col) for h,shift,w,d,drop,col in [
                (-.24,.06,.236,.276,.08,steel),(-.176,.06,.37,.465,.128,steel),(-.16,.06,.395,.488,.13,gold),(-.128,.06,.4,.49,.13,gold),
                (-.09,.06,.405,.49,.13,steel),(.09,.04,.39,.45,.07,(70,55,80)),
                (.22,.0,.32,.36,.025,(89,69,87)),(.315,-.04,.175,.21,0,steel),
                (.34,-.04,.07,.07,0,gold)]])
        brooch(obj,x+.05*side,y-.49,z-.05,.165)

OUT = ROOT / "qa/build/pale_wanderer"
OUT.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT / "assets/meshy/pale_wanderer/rigged/rigged_character.glb"))
scene = bpy.context.scene
src = max((o for o in scene.objects if o.type == "MESH"), key=lambda o: len(o.data.vertices))
skeleton = src.find_armature()
skeleton.data.pose_position = 'REST'
bpy.context.view_layer.update()
scale = 6.2 / src.dimensions.z
floor = min((src.matrix_world @ v.co).z for v in src.data.vertices)
origin = Vector((-.012, 0, floor + 3.1 / scale))
joints = {}
for part, bone in [('Head','Head'),('ArmL','LeftArm'),('ArmR','RightArm')]:
    p = (skeleton.matrix_world @ skeleton.data.bones[bone].head_local - origin) * scale
    joints[part] = f'Vector3.new({-p.x:.5f},{p.z:.5f},{p.y:.5f})'

def group(index):
    name = src.vertex_groups[index].name
    if name in ('Head','head_end','headfront'):
        return 'Head'
    if name.endswith(('Arm','Hand')):
        return 'Arm' + name[0]
    if name.endswith(('Leg','Foot','ToeBase')):
        return 'Leg' + name[0]
    return 'Body'

def classify(face):
    totals = {}
    for i in face.vertices:
        for weight in src.data.vertices[i].groups:
            part = group(weight.group)
            totals[part] = totals.get(part, 0) + weight.weight
    return max(totals, key=totals.get)

parts = [classify(f) for f in src.data.polygons]
lining = bpy.data.materials.new('Velvet')
samplers = [base_color(src.data.materials[0]), lambda uv: (13,7,12)]
mat = bpy.data.materials.new('Burgundy')
mat.use_nodes = True
colors = mat.node_tree.nodes.new('ShaderNodeVertexColor')
colors.layer_name = 'BootColor'
shader = mat.node_tree.nodes.get('Principled BSDF')
mat.node_tree.links.new(colors.outputs['Color'],shader.inputs['Base Color'])
rows = []
objects = []
bpy.ops.object.select_all(action='DESELECT')
for part, budget in [('Body',1550),('LegL',2130),('LegR',2130),('ArmL',1570),('ArmR',1570),('Head',2280)]:
    bm = bmesh.new()
    bm.from_mesh(src.data)
    bm.transform(src.matrix_world)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if parts[f.index]!=part],context='FACES')
    for v in bm.verts:
        v.co = (v.co-origin)*scale
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0001)
    # ��������� ������ ������ ��������� ������ � ���������� ���������.
    bm.normal_update()
    rim=set(e for e in bm.edges if e.is_boundary)
    while rim:
        edge=min(rim,key=lambda e:e.index)
        rim.remove(edge)
        loop=edge.link_loops[0]
        start, end=loop.vert,loop.link_loop_next.vert
        chain=[start,end]
        while end!=start:
            candidates=[e for e in end.link_edges if e in rim]
            if not candidates:break
            edge=min(candidates,key=lambda e:e.index)
            rim.remove(edge)
            end=edge.other_vert(end)
            chain.append(end)
        if len(chain)<4:continue
        middle=sum((v.co for v in chain[:-1]),Vector())/(len(chain)-1)
        center=bm.verts.new(middle.lerp(Vector((0,0,1.3)),.045))
        for a,b in zip(chain,chain[1:]):
            try:bm.faces.new([b,a,center]).material_index=1
            except ValueError:pass
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bm.calc_volume(signed=True)<0:bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
    obj = finish_piece(bm,src,part,samplers,lining=lining.name,voxel_size=.014 if part=='Head' else .021,triangle_limit=min(2280,budget))
    for value in obj.data.color_attributes['BootColor'].data:
        value.color_srgb=tuple(c**(.68 if part=="Head" else .51) for c in value.color_srgb[:3])+(1,)
    embellish(obj,part)
    objects.append(obj)
    mesh = obj.data
    mesh.materials.clear()
    mesh.materials.append(mat)
    for f in mesh.polygons:
        f.material_index = 0
        f.use_smooth = True
    for layer in list(mesh.uv_layers):
        mesh.uv_layers.remove(layer)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=.008)
    bpy.ops.object.mode_set(mode='OBJECT')
    obj.select_set(False)
    mesh.calc_loop_triangles()
    tint = mesh.color_attributes['BootColor'].data
    faces = []
    for tri in mesh.loop_triangles:
        corners = []
        for i in tri.vertices:
            v = mesh.vertices[i]
            x,y,z = v.co
            a,b,c = v.normal
            rgb = tuple(round(k*255) for k in tint[i].color_srgb[:3])
            corners.append(((-x,z,y),(-a,c,b),rgb))
        faces.append(corners)
    print(part,len(faces),obj.dimensions)
    assert len(faces)<=2300
    for i, block in enumerate(encode(faces,(0,0,0),2,False)):
        name = f'pale_wanderer_{part}{i}'
        (OUT / (name+'.luau')).write_text(f'return "{block}"\n',encoding='utf-8')
        rows.append('{"'+part+'",script.Parent.'+name+'}')
config = 'return {version=2,sections={'+','.join(rows)+'},joints={'+','.join(k+'='+v for k,v in joints.items())+'}}\n'
(OUT / 'pale_wanderer.luau').write_text(config,encoding='utf-8')
for obj in list(scene.objects):
    if obj not in objects:
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Wanderer.blend'))
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.color_type='VERTEX'
scene.display.shading.light='STUDIO'
scene.display.shading.show_specular_highlight=False
scene.render.resolution_x=450
scene.render.resolution_y=620
scene.render.resolution_percentage=100
bpy.ops.object.camera_add()
cam=scene.camera=bpy.context.object
cam.data.type='ORTHO'
cam.data.ortho_scale=6.9
for name,pos in [('front',(0,-12,0)),('side',(9,-9,1)),('back',(1,12,0))]:
    cam.location=pos
    cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(OUT/(name+'.png'))
    bpy.ops.render.render(write_still=True)
