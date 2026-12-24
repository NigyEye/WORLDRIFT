"""Две наборные печати арены. Blender 5.2, 1 единица = 1 stud, ось Z вверх."""
import base64
import math
from pathlib import Path
import random
import struct
import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / 'art/arena'
DATA = ROOT / 'src/client/CourtData'
DATA.mkdir(parents=True, exist_ok=True)
ART.mkdir(parents=True, exist_ok=True)
TAU = math.tau
SCALE = 16
FLOOR = 3.39
bpy.context.preferences.filepaths.save_version = 0


def polar(a, radius, width=0):
    return (math.sin(a)*radius+math.cos(a)*width, math.cos(a)*radius-math.sin(a)*width)


def piece(name, points, base, height, shade, bevel=0, crest=0):
    """Отдельный замкнутый камень со скошенными кромками или центральным ребром."""
    n = len(points)
    cx, cy = [sum(v[i] for v in points)/n for i in [0, 1]]
    verts = [(x-cx, y-cy, 0) for x,y in points]
    faces = [list(range(n))]
    for z, size in ([(height-base-bevel, 1), (height-base, .965)] if bevel else [(height-base, 1)]):
        start = len(verts)
        verts.extend(((x-cx)*size, (y-cy)*size, z) for x,y in points)
        for i in range(n):
            a, b = start+i, start+(i+1)%n
            faces.append([a-n,b-n,b,a])
    if crest:
        verts.append((0,0,height-base+crest))
        for i in range(n):
            faces.append([start+i,start+(i+1)%n,len(verts)-1])
    else:
        faces.append(list(range(start,start+n)))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    assert all(e.is_manifold for e in bm.edges) and bm.calc_volume(signed=True)>0
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    # Развёртка отдельных плоскостей для правки материалов исходника.
    uv = mesh.uv_layers.new(name='Stone')
    cols = math.ceil(math.sqrt(len(mesh.polygons)))
    for i, face in enumerate(mesh.polygons):
        axis = face.normal.orthogonal().normalized()
        up = face.normal.cross(axis)
        coords = [(v.co.dot(axis),v.co.dot(up)) for v in (mesh.vertices[j] for j in face.vertices)]
        x,y = zip(*coords)
        span = max(max(x)-min(x),max(y)-min(y))
        for loop, (u,v) in zip(face.loop_indices,coords):
            uv.data[loop].uv = ((i%cols+.03+.94*(u-min(x))/span)/cols,
                                (i//cols+.03+.94*(v-min(y))/span)/cols)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = cx,cy,FLOOR+base
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(materials[shade])
    pieces.append((obj, palette[shade], rng.uniform(.86,1.08)))


def corona(count, r0, r1, base, height, style, gap, steps, phase=0, bevel=0):
    for i in range(count):
        arc = [(i+phase+j/steps)*TAU/count + gap*(1-2*j/steps) for j in range(steps+1)]
        shape = [polar(a,r1) for a in arc] + [polar(a,r0) for a in reversed(arc)]
        piece('Voussoir',shape,base,height+rng.uniform(-.003,.003),style[i%len(style)],bevel)


def stone(name, a, coords, shade, top, base=.052, crest=.025):
    piece(name, [polar(a,r,w) for r,w in coords],base,top,shade,crest=crest)


def design(forest):
    # У основания глухой диск, через зазоры между плитками виден тёмный шов.
    piece('Bed', [polar(i*TAU/64,10.43) for i in range(64)],-.08,.027,'joint')
    corona(24,7.77,10.39,.018,.080,['outer','stone','outer','dark'],.004,3,bevel=.022)
    corona(16,7.33,7.70,.016,.085,['gilt','worn','worn','edge'],.005,4,.5,.015)
    corona(12,1.63,7.28,.014,.066,['dark','joint','dark'],.005,6,.5)
    corona(8,1.40,1.60,.022,.097,['gilt','worn'],.011,4)
    for i in range(24):
        a = (i+.5)*TAU/24
        wide = i%3==0
        stone('Marker',a,[(8.03,0),(8.88,.65 if wide else .23),(10.1 if wide else 9.56,0),(8.88,-.65 if wide else -.23)],
              'gilt' if wide else 'worn',.101,.075,.028)
        if wide:
            stone('Glass',a,[(8.54,0),(8.94,.27),(9.42,0),(8.94,-.27)],'jade',.145,.093)
    if forest:
        for i in range(8):
            a = i*TAU/8
            stone('Sepal',a+TAU/16,[(3.65,0),(5.07,.72),(6.32,0),(5.07,-.72)],'moss',.092)
            for s in [-1,1]:
                stone('Lotus',a,[(1.73,.048*s),(3.92,1.38*s),(5.50,1.09*s),(7.10,.048*s)],
                      'petal' if s>0 else 'jade',.106)
            stone('Vein',a,[(2.03,0),(3.84,.20),(6.62,0),(3.84,-.20)],'edge',.156,.098)
    else:
        for i in range(16):
            a = TAU*i/16
            tip = 7.08 if i%4==0 else 6.09 if i%2==0 else 4.42
            for s in [-1,1]:
                stone('Sunray',a,[(1.72,.035*s),(3.11,.54*s),(tip,.035*s)],
                      ('edge' if i%2==0 else 'worn') if s>0 else 'bronze',.108)
            if i%2:
                stone('Star',a,[(4.79,0),(5.49,.47),(6.65,0),(5.49,-.47)],'jade',.112)
    piece('Boss',[polar(i*TAU/8,1.36) for i in range(8)],.016,.125,'bronze',crest=.042)
    piece('Heart',[polar(i*TAU/4,1.08) for i in range(4)],.113,.179,'edge',crest=.04)
    piece('Iris',[polar(i*TAU/4,.72) for i in range(4)],.166,.23,'jade',crest=.037)
    # Две боковые полосы за пределами проходов, между светильниками.
    litter = []
    for sign in (-1,1):
        for row in range(-4,5):
            y = row*3.94
            x = sign*26.2
            def tile(name,shape,shade,z=.056):
                piece(name,[(x+dx,y+dy) for dx,dy in shape],-.06,z,shade,crest=.015)
            for s in (-1,1):
                tile('Braid',[(0,s*.65),(1.61,s*1.65),(1.61,s*1.92),(0,s*.99),(-1.61,s*1.92),(-1.61,s*1.65)],'worn')
            tile('Lozenge',[(0,-.55),(.78,0),(0,.55),(-.78,0)],'jade' if row%2 else 'edge')
        # Листва скапливается в нескольких защищённых карманах по краям площадки.
        for x,y in [(33,12),(37,-2),(30,-14),(23,16),(16,19),(10,-17),(42,6)]:
            center = Vector((sign*x+rng.uniform(-1,1),y+rng.uniform(-1,1)))
            for _ in range(rng.randrange(9,18)):
                p = center + Vector((rng.gauss(0,1.64),rng.gauss(0,1.42)))
                a = rng.random()*TAU
                length = rng.uniform(.23,.66)
                shape = [p+Vector(polar(a,d*length,w*length)) for d,w in [(-1,0),(-.16,.37),(1,0),(0,-.47)]]
                level,shade = rng.uniform(.028,.086),rng.choice(['moss','bud','fallen'])
                if p.y>19.65 or any((p-q).length<length+other for q,other in litter):
                    continue
                litter.append((p,length))
                piece('Leaf',shape,-.05,level,shade,crest=.069)


def export(index):
    bpy.context.view_layer.update()
    vertices, triangles = [], []
    for obj, tint, jitter in pieces:
        mesh = obj.data
        mesh.calc_loop_triangles()
        ids = {}
        for tri in mesh.loop_triangles:
            n = tri.normal
            if n.z < -.99:
                continue  # Дно заделано в мощение и никогда не видно.
            intensity = (.63+.34*n.z-.21*n.y+.09*n.x)*jitter
            rgb = [min(255,round(v*intensity)) for v in tint]
            face = []
            for v in tri.vertices:
                key = v,tri.polygon_index
                if key not in ids:
                    ids[key] = len(vertices)
                    p = obj.matrix_world @ mesh.vertices[v].co
                    vertices.append(((p.x,p.z,-p.y),(n.x,n.z,-n.y),rgb))
                face.append(ids[key])
            triangles.append(face)
    assert len(triangles)<20000 and len(vertices)<60000
    center = [(max(coords)+min(coords))*.5 for coords in zip(*(v[0] for v in vertices))]
    blob = bytearray(struct.pack('<HH',len(vertices),len(triangles)))
    for point,normal,rgb in vertices:
        blob.extend(struct.pack('<hhhbbbBBB',*[round((x-c)*8192/SCALE) for x,c in zip(point,center)],
                                *[round(v*127) for v in normal],*rgb))
    for face in triangles:
        blob.extend(struct.pack('<HHH',*face))
    (DATA/f'Rock{index}.luau').write_text('return "'+base64.b64encode(blob).decode()+'"\n', encoding='utf8')
    print(index,len(pieces),len(triangles),len(vertices),center)
    return '{Center=Vector3.new('+','.join(f'{v:.6f}' for v in center)+'),Scale='+str(SCALE)+'}'


layouts = []
for index, name in enumerate(['Lotus','Solstice'],1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(9717+index)
    pieces = []
    palette = dict(joint=(43,55,54), dark=(55,71,71), stone=(94,99,89), outer=(78,86,80),
                   jade=(77,142,133), edge=(209,168,95), gilt=(172,133,78), bronze=(118,81,47),
                   worn=(121,106,77), moss=(92,115,66), bud=(167,131,62), fallen=(140,79,40),
                   petal=(135,180,167))
    if index==2:
        palette.update(jade=(56,103,112),outer=(97,89,82),dark=(59,62,69),bud=(159,109,66))
    materials = {}
    for key,color in palette.items():
        mat = materials[key] = bpy.data.materials.new(name=key)
        mat.diffuse_color = [v/255 for v in color]+[1.]
    design(index==1)
    layouts.append(export(index))
    # Эквивалент верхней плоскости плит арены для проверки опор.
    # В игре эти плиты создаёт ArenaService, в сетку они не экспортируются.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0,-2,FLOOR/2))
    support = bpy.context.object
    support.name = 'CourtReference'
    support.dimensions = (96,47,FLOOR)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    support.data.materials.append(materials['dark'])
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.show_cavity = True
    scene.display.shading.cavity_type = 'BOTH'
    scene.render.resolution_x = 760
    scene.render.resolution_y = 500
    scene.render.resolution_percentage = 100
    bpy.ops.object.camera_add(location=(0,-21,25))
    camera = scene.camera = bpy.context.object
    camera.rotation_euler = (Vector((0,0,FLOOR))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 26
    scene.render.filepath = str(ART/f'{name}.png')
    bpy.ops.render.render(write_still=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ART/f'{name}.blend'))

(DATA/'Layout.luau').write_text('-- tools/art/arena_inlay.py\nreturn {\n  '+',\n  '.join(layouts)+'\n}\n',encoding='utf8')
