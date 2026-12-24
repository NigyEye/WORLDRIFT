"""Build Roblox river-rock meshes with baked diffuse tints from Poly Haven's UVs."""
import base64
from array import array
from pathlib import Path
import struct
import sys

import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
KIT = ROOT / "assets" / "environment" / "river_kit" / "rocks"
MOBILE_ARENA = "--" in sys.argv and "--arena-mobile" in sys.argv[sys.argv.index("--") + 1:]
OUTPUT = ROOT / "src" / "client" / ("ArenaRockLodData" if MOBILE_ARENA else "RiverRockData")
TRIANGLE_LIMIT = 460 if MOBILE_ARENA else 1600


def srgb(value):
    value = max(0, min(1, value))
    return round(255 * (12.92 * value if value <= .0031308 else 1.055 * value ** (1 / 2.4) - .055))


def make_sampler(material):
    shader = next(node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
    image = shader.inputs["Base Color"].links[0].from_node.image
    pixels = array("f", [0]) * len(image.pixels)
    image.pixels.foreach_get(pixels)
    width, height = image.size
    stride = len(pixels) // (width * height)

    def sample(uv):
        px = min(width - 1, int((uv.x % 1) * width))
        py = min(height - 1, int((uv.y % 1) * height))
        index = (py * width + px) * stride
        # Lift the photographic texture gently for moonlit silhouettes.
        return tuple(srgb(value * .92 + .037) for value in pixels[index:index + 3])

    return sample


def export(obj, path, sample):
    mesh = obj.data
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    assert 0 < count <= TRIANGLE_LIMIT, (obj.name, count)
    if MOBILE_ARENA:
        assert all(tri.area > 1e-8 for tri in mesh.loop_triangles), obj.name
    low = Vector(tuple(min(v.co[i] for v in mesh.vertices) for i in range(3)))
    high = Vector(tuple(max(v.co[i] for v in mesh.vertices) for i in range(3)))
    center, span = (high+low)*.5, high-low
    scale = max(span.x, span.y)
    tint = mesh.color_attributes.new(name="Rock tint", type="BYTE_COLOR", domain="CORNER")
    uv = mesh.uv_layers.active
    for loop in mesh.loops:
        tint.data[loop.index].color_srgb = tuple(v / 255 for v in sample(uv.data[loop.index].uv)) + (1,)
    mesh.color_attributes.active_color = tint
    vertices = {}
    triangles = bytearray()
    for tri in mesh.loop_triangles:
        indices = []
        for loop_index in tri.loops:
            loop = mesh.loops[loop_index]
            pos = (mesh.vertices[loop.vertex_index].co-center)/scale
            normal = mesh.corner_normals[loop_index].vector
            rgb = sample(uv.data[loop_index].uv)
            entry = (*[round(x*8192) for x in (pos.x,pos.z,-pos.y)],
                     *[round(x*127) for x in (normal.x,normal.z,-normal.y)], *rgb)
            indices.append(vertices.setdefault(entry,len(vertices)))
        triangles.extend(struct.pack("<HHH",*indices))
    payload = struct.pack("<HH",len(vertices),count)
    payload += b"".join(struct.pack("<hhhbbbBBB",*vertex) for vertex in vertices)
    payload += triangles
    path.write_text('return "'+base64.b64encode(payload).decode("ascii")+'"\n', encoding="utf-8")
    print(f"{path.stem}: {count} triangles, {len(vertices)} vertices", flush=True)


def weld_scan(mesh):
    # glTF дублирует позиции по границам UV. Сначала собираем оболочку,
    # иначе Decimate сдвигает края каждого лоскута независимо от соседнего.
    edit = bmesh.new()
    edit.from_mesh(mesh)
    bmesh.ops.remove_doubles(edit, verts=list(edit.verts), dist=1e-5)
    # У четвёртого скана есть девять одиночных треугольников на рёбрах.
    fins = [f for f in edit.faces if sum(e.is_boundary for e in f.edges) == 2
            and any(len(e.link_faces) == 3 for e in f.edges)]
    if fins:
        bmesh.ops.delete(edit, geom=fins, context="FACES")
    assert all(e.is_contiguous for e in edit.edges), mesh.name
    assert edit.calc_volume(signed=True) > 0
    edit.to_mesh(mesh)
    edit.free()
    mesh.update()


def clean_mobile_lod(mesh):
    edit = bmesh.new()
    edit.from_mesh(mesh)
    bmesh.ops.remove_doubles(edit, verts=list(edit.verts), dist=0.00005)
    for edge in list(edit.edges):
        if not edge.link_faces:
            edit.edges.remove(edge)
    remaining = set(edit.verts)
    while remaining:
        seed = remaining.pop()
        island, queue = [seed], [seed]
        for vertex in queue:
            for edge in vertex.link_edges:
                neighbour = edge.other_vert(vertex)
                if neighbour in remaining:
                    remaining.remove(neighbour)
                    island.append(neighbour)
                    queue.append(neighbour)
        if len(island) <= 16:
            bmesh.ops.delete(edit, geom=island, context="VERTS")
    edit.to_mesh(mesh)
    edit.free()


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(KIT / "rock_moss_set_01_1k.glb"))
rocks = sorted((obj for obj in bpy.context.scene.objects if obj.type=="MESH"), key=lambda obj: obj.name)
assert len(rocks)==6
OUTPUT.mkdir(exist_ok=True)
samplers = {}
for index, obj in enumerate(rocks, 1):
    if MOBILE_ARENA and index > 4:
        bpy.data.objects.remove(obj, do_unlink=True)
        continue
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    weld_scan(obj.data)
    if obj.data.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    obj.data.calc_loop_triangles()
    count = len(obj.data.loop_triangles)
    decimator=obj.modifiers.new(name="River Rock LOD",type="DECIMATE")
    decimator.ratio=min(1,(TRIANGLE_LIMIT-4)/count)
    decimator.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=decimator.name)
    if MOBILE_ARENA:
        clean_mobile_lod(obj.data)
    check = bmesh.new()
    check.from_mesh(obj.data)
    assert all(e.is_contiguous for e in check.edges), obj.name
    check.free()
    for polygon in obj.data.polygons:
        polygon.use_smooth=True
    material = obj.data.materials[0]
    if material.name not in samplers:
        samplers[material.name] = make_sampler(material)
    obj.name=f"RiverRock{index}"
    obj.asset_mark()
    obj.asset_data.description="Poly Haven Rock Moss Set 01, CC0, shoreline LOD."
    export(obj,OUTPUT/f"Rock{index}.luau",samplers[material.name])
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version=0
if MOBILE_ARENA:
    qa = ROOT / "qa" / "runtime" / "mobile_arena_lod"
    qa.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(qa/"ArenaRockLods.blend"),compress=True)
else:
    bpy.ops.wm.save_as_mainfile(filepath=str(KIT/"RiverRocks_LOD.blend"),compress=True)



