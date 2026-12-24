"""Сборка затопленного святилища. Запускать в фоновом Blender из корня проекта."""
import base64
import math
import random
import struct
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

root = Path(__file__).resolve().parents[2]
art = root / 'art/arena'
art.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.scale_length = 0.28
rng = random.Random(391)
pieces, fallback = [], []
palette = {
    'basalt': (48, 57, 64), 'cut': (117, 129, 128), 'moss': (76, 96, 65),
    'jade': (65, 87, 90), 'gold': (188, 135, 71), 'edge': (145, 154, 145),
    'shadow': (18, 30, 40), 'slate': (85, 100, 105),
}
materials = {}
for k, rgb in palette.items():
    mat = bpy.data.materials.new(k)
    mat.diffuse_color = [pow(v / 255, 2.2) for v in rgb] + [1]
    materials[k] = mat

def stone(name, shade, x,y,z, w,h,d, angle=0, low=True, taper=1):
    # В игре Y вверх. В сцене Blender вертикаль Z, ближняя грань обращена к -Y.
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x,-z,y))
    obj = bpy.context.object
    obj.name = name
    for v in obj.data.vertices:
        v.co.x *= w * (taper if v.co.z > 0 else 1)
        v.co.y *= d
        v.co.z *= h
    obj.rotation_euler.y = -math.radians(angle)
    obj.data.materials.append(materials[shade])
    bevel = obj.modifiers.new('Скол', 'BEVEL')
    bevel.width = min(.13, min(w,h,d) * .14)
    bevel.segments = 1
    pieces.append((obj, shade, rng.uniform(.87,1.08)))
    # В облегчённом режиме арка собирается из прямых блоков.
    # Заполняем верхние зазоры между ними и оставляем рисунок двери.
    if low or name in {'GateStar', 'GateHeart', 'Inlay', 'Iris', 'Ray', 'Door'}:
        if taper > 1:
            w *= taper
        fallback.append((shade,x,y,z,w,h,d,angle))

# Подступёнки продолжаются до фундамента. Следы износа и сдвиги плит на подъёме.
for i in range(8):
    top = 4.68 + .59 * i
    x, z = -.013*i*i, -43.12-1.6*i
    stone('Stair','slate' if i%2 else 'cut', x,(top+1.6)/2,z,10.15-.12*i,top-1.6,1.62)
    for j in [-1,1]:
        stone('WornLip','edge',x+j*2.35,top-.04,z+.7,4.58-.06*i,.16,.32, rng.uniform(-.6,.6),False)
        if i%2==0:
            stone('Kerb','jade', x+j*5.25, top-.44,z-.82,1.23,2.1,3.24,0,True)
            stone('Cap','moss', x+j*5.25,top+.65,z-.82,1.33,.16,3.17,0,False)
stone('Landing','slate',-.7,5.25,-57.6,14,7.15,5.3)
stone('VaultShadow','shadow',-.7,12.6,-59.6,11,9,1.6)
# Погребённая дверь с утопленной бронзовой розеткой и расходящимися лучами.
for side in [-1,1]:
    stone('Door','basalt',-.7+side*2.14,12.87,-58.63,4.18,8.35,.61,0,False)
    stone('Reveal','jade',-.7+side*4.77,12.45,-57.4,1.76,8,2.96)
    stone('Fillet','cut',-.7+side*4.77,16.15,-57.4,2.3,.55,3.42)
    stone('Score','gold',-.7+side*.22,12.7,-58.24,.104,7.93,.16,0,False)
for j in range(11):
    t = (j+.5)*math.pi/11
    stone('Voussoir','slate' if j%2 else 'cut',-.7+4.73*math.cos(t),16.25+4.73*math.sin(t),-57.48,1.22,1.63,3.1,
          math.degrees(t)-90,True,1.39)
stone('Seal','gold',-.7,13.2,-58.14,2.6,2.6,.45,45)
stone('Inlay','jade',-.7,13.2,-57.88,2.22,2.22,.3,45,False)
stone('Iris','edge',-.7,13.2,-57.6,1,1,.28,45,False)
for i in range(12):
    a=math.pi*i/6
    stone('Ray','gold',-.7+math.sin(a)*2.5,13.2+math.cos(a)*2.5,-58.16,.22,1.04 if i%3==0 else 1.66,.48,-30*i,False)
# Разный излом кладки над боковыми пилонами. Верхняя дуга слева ещё держится.
for side in [-1,1]:
    for j in range(3 if side<0 else 2):
        stone('Pier','slate' if j%2 else 'jade',side*16.1,9.96+1.38*j,-46.1,3.56-.17*j,1.4,3.52)
    y=13.42 if side<0 else 12.04
    stone('Abacus','edge',side*16.1,y,-46.1,3.93,.62,3.81)
    for j in range(5 if side<0 else 2):
        t = math.radians(9+18*j)
        stone('BrokenArch','slate' if j%2 else 'cut',side*(11.94+4.16*math.cos(t)),y+.26+4.16*math.sin(t),-46.1,
              1.03,1.94,3.19,side*(math.degrees(t)-90),True,1.54)
    # Возврат арки с опорой на каменный ригель ворот.
    if side<0:
        stone('Shoulder','jade',-8.3,15.87,-45.9,3.26,.94,3.3)
        for j in range(3):
            t=math.radians(99+18*j)
            stone('ArchReturn','cut',-(11.94+4.16*math.cos(t)),y+.26+4.16*math.sin(t),-46.1,1.02,1.94,3.18,90-math.degrees(t),True,1.54)
    for j in range(2):
        stone('Band','gold',side*8.2,5.32+j*6.4,-45,3.75,.28,3.83,0,False)
        stone('Trim','jade',side*8.2,5+j*7.04,-45,3.95,.43,3.96,0,False)
    for k in range(6):
        x=side*rng.uniform(14.55,17.4)
        for i in range(rng.randint(2,6)):
            stone('Ivy','moss',x+.16*math.sin(i),y+.21-i*.31,-44.25+.031*k+.017*i,.34,.47,.3,30*(-1)**i,False)
stone('GateCrest','gold',0,14.18,-42.48,2.38,2.38,.49,45)
stone('GateStar','jade',0,14.18,-42.14,1.95,1.95,.26,45,False)
stone('GateHeart','gold',0,14.18,-41.93,1.13,1.13,.21,45,False)
stone('Threshold','basalt',0,2.95,-41.3,11.3,2.49,2.77,0,False)
for k in range(7):
    stone('Sill','edge',-4.8+k*1.6,4.37,-40.87,1.57,.58,2.84,0,False)

bpy.context.view_layer.update()
scene.render.engine='BLENDER_WORKBENCH'
scene.display.shading.light='STUDIO'
scene.display.shading.color_type='MATERIAL'
scene.display.shading.show_cavity=True
scene.display.shading.cavity_type='BOTH'
scene.display.shading.show_shadows=True
scene.render.resolution_x=1000
scene.render.resolution_y=480
scene.render.resolution_percentage=100
bpy.ops.object.camera_add(location=(6,-8,19))
camera=scene.camera=bpy.context.object
camera.rotation_euler=(Vector((0,48,11))-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.lens=40
scene.render.filepath=str(art/'Sanctuary.png')
# Контекстные опоры присутствуют в Roblox. В экспорт их не включаем.
guides=[]
for side in [-1,1]:
    guides.extend([(8.2*side,8.35,-45,3.2,8.5,3.4),(16.1*side,6.85,-46.1,3.55,4.83,3.44)])
guides.extend([(0,13.85,-45,20.2,1.8,3.65),(0,15.05,-45,22,.75,4.8)])
for x,y,z,w,h,d in guides:
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x,-z,y))
    obj=bpy.context.object
    obj.name='Context'
    obj.dimensions=(w,d,h)
    obj.data.materials.append(materials['basalt'])
bpy.ops.render.render(write_still=True)
for obj in list(bpy.data.objects):
    if obj.name.startswith('Context'):
        bpy.data.objects.remove(obj,do_unlink=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(art/'Sanctuary.blend'))

# Тот же двоичный формат, что у RiverRocks. Кодируем раздельные плоскости фасок.
deps=bpy.context.evaluated_depsgraph_get()
vertices, faces, coords = [], [], []
for obj,shade,variation in pieces:
    mesh = obj.evaluated_get(deps).data
    bm=bmesh.new()
    bm.from_mesh(mesh)
    assert all(e.is_manifold for e in bm.edges) and bm.calc_volume(signed=True)>0
    bm.free()
    mesh.calc_loop_triangles()
    index={}
    for tri in mesh.loop_triangles:
        ids=[]
        for i in tri.vertices:
            key=i,tri.polygon_index
            if key not in index:
                index[key]=len(vertices)
                p=obj.matrix_world @ mesh.vertices[i].co
                n=obj.matrix_world.to_3x3() @ tri.normal
                pos=Vector((p.x,p.z,-p.y))
                coords.append(pos)
                tint=variation*(.77+.22*max(0,n.z)+.095*max(0,-n.y))
                vertices.append((pos,(n.x,n.z,-n.y),[round(v*tint) for v in palette[shade]]))
            ids.append(index[key])
        faces.append(ids)
assert len(faces)<20000 and len(vertices)<60000
center=[(max(v[i] for v in coords)+min(v[i] for v in coords))/2 for i in range(3)]
factor=8
blob=bytearray(struct.pack('<HH',len(vertices),len(faces)))
for pos,n,c in vertices:
    blob.extend(struct.pack('<hhhbbbBBB',*[round((pos[i]-center[i])*8192/factor) for i in range(3)],*[round(a*127) for a in n],*c))
for face in faces:
    blob.extend(struct.pack('<HHH',*face))
folder=root/'src/client/SanctuaryData'
folder.mkdir(exist_ok=True)
(folder/'Rock1.luau').write_text('return "'+base64.b64encode(blob).decode()+'"\n')
def nums(row):
    return ','.join(f'{v:.4f}'.rstrip('0').rstrip('.') for v in row)
s='-- Генератор tools/art/arena_sanctuary.py\nreturn {\n Center=Vector3.new('+nums(center)+'), Scale='+str(factor)+',\n Colors={\n'
for k,c in palette.items():
    s+='  '+k+'=Color3.fromRGB('+nums(c)+'),\n'
s+=' },\n Blocks={\n'
for shade,*row in fallback:
    s+='  {"'+shade+'",'+nums(row)+'},\n'
(folder/'Layout.luau').write_text(s+' },\n}\n',encoding='utf8')
print('Sanctuary',len(pieces),len(fallback),len(vertices),len(faces),center,len(blob))
