"""In Blender: --background FILE --python export_hero.py -- HERO_ID [OUTPUT_DIR] [TRIANGLE_BUDGET]."""
import base64
import struct
import sys
from collections import defaultdict
from pathlib import Path

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
hero = args[0]
root = Path(args[1]) if len(args) > 1 else Path(__file__).resolve().parents[2] / "src/shared/HeroMeshData"
root.mkdir(parents=True, exist_ok=True)
groups = defaultdict(list)
skirt_rigs = {"SkirtFrontL", "SkirtFrontR", "SkirtBackL", "SkirtBackR"}
equipment_rigs = {"WardenShield", "WardenHammer"}
objects = [obj for obj in bpy.context.scene.objects
           if obj.type in {"MESH", "CURVE", "SURFACE", "FONT"} and not obj.hide_render]
if len(args) > 2:
    budget = int(args[2])
    deps = bpy.context.evaluated_depsgraph_get()
    sizes = {}
    for obj in objects:
        evaluated = obj.evaluated_get(deps)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        sizes[obj] = len(mesh.loop_triangles)
        evaluated.to_mesh_clear()
    # Preserve small details by reducing the densest sculpted surfaces first.
    small_faces = sum(count for count in sizes.values() if count <= 120)
    large_faces = sum(sizes.values()) - small_faces
    if large_faces and budget > small_faces:
        ratio = min(1, (budget - small_faces) / large_faces)
        if ratio < 1:
            for obj, count in sizes.items():
                if obj.type == "MESH" and count > 120:
                    modifier = obj.modifiers.new("Runtime triangle budget", "DECIMATE")
                    modifier.ratio = ratio
    bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()


def srgb(v):
    v = min(1, max(0, v))
    return round(255 * (12.92*v if v <= .0031308 else 1.055*v**(1/2.4)-.055))


texture_samples = {}
def texture_sampler(mat):
    if not mat or not mat.use_nodes:
        return None
    if mat.name in texture_samples:
        return texture_samples[mat.name]
    shader = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    socket = shader.inputs["Base Color"] if shader else None
    node = socket.links[0].from_node if socket and socket.is_linked else None
    image = node.image if node and node.type == "TEX_IMAGE" else None
    if not image or not all(image.size):
        texture_samples[mat.name] = None
        return None
    from array import array
    width, height = image.size
    pixels = array("f", [0]) * (width * height * 4)
    image.pixels.foreach_get(pixels)
    def sample(uv):
        x = min(width-1, int((uv.x % 1) * width))
        y = min(height-1, int((uv.y % 1) * height))
        start = (y * width + x) * 4
        # Blender exposes the sRGB image pixels as stored color values.
        return tuple(round(max(0, min(1, pixels[start+i])) * 255) for i in range(3))
    texture_samples[mat.name] = sample
    return sample

for obj in objects:
    rig = obj.get("rig", obj.name.split("__")[0])
    if rig not in {"Head", "ArmL", "ArmR", "LegL", "LegR", "WingL", "WingR", "Halo"} | skirt_rigs | equipment_rigs:
        rig = "Body"
    ev = obj.evaluated_get(deps)
    mesh = ev.to_mesh(preserve_all_data_layers=True, depsgraph=deps)
    mesh.calc_loop_triangles()
    coords = [tuple(ev.matrix_world @ v.co) for v in mesh.vertices]
    rotation = ev.matrix_world.to_3x3()
    normals = rotation.inverted_safe().transposed()
    layer = mesh.color_attributes.active_color
    for tri in mesh.loop_triangles:
        slot = tri.material_index
        mat = mesh.materials[slot] if slot < len(mesh.materials) else None
        tint = tuple(srgb(v) for v in mat.diffuse_color[:3]) if mat else (170,170,180)
        sampler = texture_sampler(mat)
        uv_layer = mesh.uv_layers.active
        corners = []
        for loop in tri.loops:
            vi = mesh.loops[loop].vertex_index
            n = (normals @ mesh.corner_normals[loop].vector).normalized()
            normal = tuple(round(q * 127) for q in (-n.x, n.z, n.y))
            color = tint
            if layer and layer.domain in {"CORNER", "POINT"}:
                sample = layer.data[loop if layer.domain == "CORNER" else vi].color
                color = tuple(srgb(q) for q in sample[:3])
            elif sampler and uv_layer:
                color = sampler(uv_layer.data[loop].uv)
            corners.append((coords[vi], normal, color))
        if rotation.determinant() < 0:
            corners.reverse()
        groups[rig].append(corners)
    ev.to_mesh_clear()

zs = [p[2] for faces in groups.values() for face in faces for p,_,_ in face]
scale = (7.3 if hero == "mahoraga" else 6.3)/(max(zs)-min(zs))
floor = min(zs)
records = []
for rig, faces in groups.items():
    # A completely unshared triangle needs 42 bytes; base64 must fit one ModuleScript.
    for start in range(0,len(faces),2600):
        verts = {}
        tris = bytearray()
        for face in faces[start:start+2600]:
            keys = []
            for (x,y,z),normal,color in face:
                point = tuple(round(a*1024) for a in (-x*scale,(z-floor)*scale-3.1,y*scale))
                keys.append((*point,*normal,*color))
            if len({k[:3] for k in keys}) < 3:
                continue
            tris.extend(struct.pack("<HHH",*(verts.setdefault(k,len(verts)) for k in keys)))
        if not tris:
            continue
        key = f"{hero}_{rig}{start//2600}"
        data = struct.pack("<HH",len(verts),len(tris)//6)+b"".join(struct.pack("<hhhbbbBBB",*v) for v in verts)+tris
        (root/f"{key}.luau").write_text('return "'+base64.b64encode(data).decode()+'"\n')
        records.append(f'{{"{rig}",script.Parent.{key}}}')
joints = []
for obj in bpy.context.scene.objects:
    name = obj.get("export_joint")
    if name in {"ArmL", "ArmR", "Head"} | skirt_rigs:
        x, y, z = obj.matrix_world.translation
        joints.append(f"{name}=Vector3.new({-x*scale:.5f},{(z-floor)*scale-3.1:.5f},{y*scale:.5f})")
(root/f"{hero}.luau").write_text(
    'return {version=2,sections={'+','.join(records)+'},joints={'+','.join(joints)+'}}\n'
)
