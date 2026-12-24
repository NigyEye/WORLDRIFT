"""Export a user's instanced Sakura GLB with local-space templates for Roblox."""
from array import array
from pathlib import Path
import base64
import os
import struct
import subprocess
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = Path(os.environ.get("COMBATCORE_SAKURA_OUTPUT", str(ROOT / "src" / "client" / "UserSakuraData")))
DEST = Path(os.environ.get("COMBATCORE_SAKURA_DEST", str(ROOT / "assets" / "environment" / "user_sakura")))
source = Path(sys.argv[-1])
BASIS = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
OUTPUT.mkdir(parents=True,exist_ok=True)
DEST.mkdir(parents=True,exist_ok=True)


def values(items):
    return ",".join(f"{v:.7g}" for v in items)


def compress(data):
    # Node 24 ships Zstd, so the Blender tool needs no pip packages.
    result = subprocess.run(
        ["node", "-e", "const fs=require('node:fs'); const z=require('node:zlib');process.stdout.write(z.zstdCompressSync(fs.readFileSync(0)));"],
        check=True, input=data, capture_output=True,
    )
    return base64.b64encode(result.stdout).decode("ascii")


def code_chunks(prefix, encoded):
    names = []
    for i in range(0,len(encoded),36000):
        name = f"{prefix}_{i//36000}"
        (OUTPUT/f"{name}.luau").write_bytes(f'return "{encoded[i:i+36000]}"\n'.encode("ascii"))
        names.append("script.Parent."+name)
    return names


def sample_and_export_atlas():
    material = next(m for m in bpy.data.materials if m.use_nodes)
    image = next(n.image for n in material.node_tree.nodes
                 if n.type=="TEX_IMAGE" and n.image.colorspace_settings.name=="sRGB")
    packed = array("f", [0]) * len(image.pixels)
    image.pixels.foreach_get(packed)
    w, h = image.size
    stride = len(packed) // (w * h)

    def color(uv):
        x = min(w-1,int(uv.x%1*w))
        y = min(h-1,int(uv.y%1*h))
        offset = (y*w+x)*stride
        return tuple(round(v*255) for v in packed[offset:offset+3])

    # Blender's image rows start at bottom left. Roblox expects top left.
    pixels = bytearray()
    for y in range(h-1,-1,-1):
        for x in range(w):
            i = (y*w+x)*stride
            pixels.extend(round(v*255) for v in packed[i:i+3])
    chunks = code_chunks("Atlas",compress(pixels))
    (OUTPUT/"Atlas.luau").write_bytes(
        f"return {{Width={w},Height={h},Chunks={{{','.join(chunks)}}}}}\n".encode("ascii")
    )
    return color


def lod_mesh(obj, budget):
    source = obj.data
    source.calc_loop_triangles()
    if len(source.loop_triangles) <= budget:
        return source
    temp = obj.copy()
    temp.data = source.copy()
    bpy.context.collection.objects.link(temp)
    modifier = temp.modifiers.new("Runtime LOD", "DECIMATE")
    modifier.ratio = (budget - 4) / len(source.loop_triangles)
    modifier.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = temp
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    result = temp.data
    bpy.data.objects.remove(temp, do_unlink=True)
    return result


def encode(mesh, tint):
    mesh.calc_loop_triangles()
    points = [BASIS @ v.co for v in mesh.vertices]
    low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
    high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
    center = (low+high)*.5
    normals = [BASIS @ loop.vector for loop in mesh.corner_normals]
    uv = mesh.uv_layers.active
    vertex_color = mesh.color_attributes.get("Color")
    vertices = {}
    triangles = bytearray()
    for tri in mesh.loop_triangles:
        indices = []
        for i in tri.loops:
            p = points[mesh.loops[i].vertex_index]-center
            texcoord = uv.data[i].uv
            rgb = tint(texcoord)
            modulation = (255,255,255)
            if vertex_color:
                color_index = i if vertex_color.domain=="CORNER" else mesh.loops[i].vertex_index
                modulation = tuple(round(v*255) for v in vertex_color.data[color_index].color_srgb[:3])
                rgb = tuple(round(a*b/255) for a,b in zip(rgb,modulation))
            key = (*[round(v*8192) for v in p], *[round(v*127) for v in normals[i]], *rgb,
                   round(max(0,min(1,texcoord.x))*65535),
                   round(max(0,min(1,1-texcoord.y))*65535),*modulation)
            indices.append(vertices.setdefault(key,len(vertices)))
        triangles.extend(struct.pack("<HHH",*indices))
    payload = struct.pack("<HH",len(vertices),len(mesh.loop_triangles))
    payload += b"".join(struct.pack("<hhhbbbBBBHHBBB",*key) for key in vertices)
    payload += triangles
    return center, compress(payload)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(source))
objects = [o for o in bpy.context.scene.objects if o.type=="MESH"]
trees = [o for o in objects if not o.name.startswith("FallingPetal_")]
extents = [(o.matrix_world @ Vector(p)).z for o in trees for p in o.bound_box]
height = max(extents)-min(extents)
sample = sample_and_export_atlas()
by_mesh = {}
templates = []
placements = []
petal = None
for obj in sorted(objects,key=lambda o:o.name):
    if obj.data not in by_mesh:
        index = len(templates)+1
        by_mesh[obj.data] = index
        budget = 6500 if obj.name == "Trunk" else 1850 if obj.name.startswith("Branch_") else 500
        bake = lod_mesh(obj,budget)
        center, encoded = encode(bake,sample)
        sections = code_chunks(f"Mesh{index:02}",encoded)
        templates.append("{"+values(center)+"},{"+",".join(sections)+"}")
        if bake != obj.data: bpy.data.meshes.remove(bake)
    index = by_mesh[obj.data]
    if obj.name.startswith("FallingPetal_"):
        if petal is None:
            petal = (index,*obj.matrix_world.to_scale())
        continue
    pos, quaternion, scale = obj.matrix_world.decompose()
    pos = BASIS @ pos
    rotation = BASIS @ quaternion.to_matrix() @ BASIS.transposed()
    unscaled = (scale.x,scale.z,scale.y)
    transform = (*pos,*[p for r in rotation for p in r],*unscaled)
    placements.append(f'{{"{obj.name}",{index},{values(transform)}}}')
(OUTPUT/"Templates.luau").write_text("return {\n"+",\n".join("{"+t+"}" for t in templates)+"\n}\n",encoding="utf-8")
placement_modules = []
for i in range(0,len(placements),120):
    name = f"Placement{i//120+1}"
    (OUTPUT/f"{name}.luau").write_text("return {\n"+",\n".join(placements[i:i+120])+"\n}\n",encoding="utf-8")
    placement_modules.append("script.Parent."+name)
(OUTPUT/"Placements.luau").write_text(
    f"return {{Height={height:.8g},Floor={min(extents):.8g},Petal={{{values(petal)}}},"
    +"Chunks={"+",".join(placement_modules)+"}}\n",encoding="utf-8")
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(DEST / "Sakura.blend"),compress=True)
print(f"{len(templates)} templates; {len(placements)} trunk/branch/cluster nodes; height={height}")
