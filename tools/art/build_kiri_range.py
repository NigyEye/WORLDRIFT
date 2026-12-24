"""Blender 5.2. Авторский дальний план лобби и его компактная сетка для Studio."""
from pathlib import Path
import bpy, base64, struct, math
from mathutils import noise, Vector

root = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
cols, rows = 205, 45
verts, faces, colors = [], [], []
payload = bytearray()
def n(x,y,k):
    return noise.noise(Vector((x,y,k)),noise_basis='PERLIN_NEW')
def clamp(x):
    return min(1,max(0,x))
# Разные оси отрогов и провал над истоком реки.
peaks = [(-379,339,86),(-294,356,110),(-238,313,78),(-188,355,96),
         (-162,347,103),(-123,318,64),(-70,335,48),(9,362,69),
         (78,324,97),(130,363,116),(201,341,81),(312,345,112),(383,339,85)]
for j in range(rows):
    y = 214 + j*5
    for i in range(cols):
        x = i*4-408
        u = x + 13*n(x/63,y/77,3.8) + 4*n(x/21,y/33,7.7)
        v = y + 9*n(x/45,y/50,1.3)
        h = max(z - math.hypot((u-a)*1.04,(v-b)*.96) for a,b,z in peaks)
        rib = sum(scale * (.36-abs(n(u/scale,v/(scale*1.6),13.3))) for scale in [44,21,10,5])
        fold = abs(n(u/15 + v/63,v/61,2.4)) + .5*abs(n(u/9-v/43,v/31,5.6))
        z = max(-32,h + rib*.79 + 14*(.34-fold) - max(0,263-y)*.7)
        verts.append((x,y,z))
        if i and j:
            k = len(verts)-1
            faces.extend([(k-cols-1,k-cols,k),(k-cols-1,k,k-1)])
mesh=bpy.data.meshes.new("Snowline")
mesh.from_pydata(verts,[],faces)
mesh.update()
obj=bpy.data.objects.new("KiriRange",mesh)
bpy.context.scene.collection.objects.link(obj)
attr=mesh.color_attributes.new(name="Alpine",type="FLOAT_COLOR",domain="POINT")
for i,(x,y,z) in enumerate(verts):
    normal=mesh.vertices[i].normal
    light=clamp(.42 + normal.dot(Vector((.68,-.31,.66)))*.57)
    snow=clamp((z-78+29*n(x/30,y/25,8.7)+49*(normal.z-.58))*.105)
    stone=Vector((40,52,79)).lerp(Vector((141,148,165)),light)
    stone *= 1.14-.54*fold
    tint=stone.lerp(Vector((215,224,255)),snow*(.57+.43*light))
    tint=tint.lerp(Vector((149,151,179)),clamp((50-z)/60)*.71)
    rgb=[round(c) for c in tint]
    attr.data[i].color_srgb=(*[c/255 for c in rgb],1)
    payload.extend(struct.pack('<hBBB',round(z*100),*rgb))
mat=bpy.data.materials.new('Alpine')
mat.use_nodes=True
vc=mat.node_tree.nodes.new('ShaderNodeVertexColor')
vc.layer_name='Alpine'
mat.node_tree.links.new(vc.outputs['Color'],mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
obj.data.materials.append(mat)
out=root/'assets/environment/KiriRange.blend'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out))
(root/'src/client/RangeData.luau').write_text('return {Columns=205, Rows=45, X=-408, Z=-214, StepX=4, StepZ=5, Heights="'+base64.b64encode(payload).decode()+'"}\n',encoding='ascii')
print('Range',len(verts),len(faces))

