"""UV-matched ground scan normals/roughness on a copied scene. No runtime edits."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/user_sakura_v2/blossom_source/dense/crown_review/CardCrownStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/ground_pbr"
sys.path.insert(0, str(Path(__file__).parent))
import river_bank_geometry as ground


def geometry_digest():
    h = hashlib.sha256()
    for obj in sorted((o for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda o: o.name):
        h.update(obj.name.encode())
        for row in obj.matrix_world:
            h.update(struct.pack("<4f", *row))
        for v in obj.data.vertices:
            h.update(struct.pack("<3f", *v.co))
        for polygon in obj.data.polygons:
            h.update(struct.pack("<I", len(polygon.vertices)))
            h.update(struct.pack("<" + "I" * len(polygon.vertices), *polygon.vertices))
    return h.hexdigest()


def dependency_images(socket):
    images, seen = set(), set()
    def visit(node):
        if node in seen:
            return
        seen.add(node)
        if node.type == "TEX_IMAGE" and node.image:
            images.add(node.image)
        for input_socket in node.inputs:
            for link in input_socket.links:
                visit(link.from_node)
    for link in socket.links:
        visit(link.from_node)
    return images


def render(name):
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    # Native render preview, compact enough for visual review without sending
    # large PNGs. The lossless artifact remains available on disk.
    mode = scene.render.image_settings.color_mode
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.quality = 78
    bpy.data.images["Render Result"].save_render(str(OUT / (name + ".jpg")), scene=scene)
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = mode


before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
geometry_before = geometry_digest()
scene = bpy.context.scene
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.cycles.device = "CPU"
scene.cycles.samples = 12
scene.cycles.use_denoising = True
main_camera = scene.camera
detail = main_camera.copy(); detail.data = main_camera.data.copy()
detail.name = "GroundDetailReviewCamera"
scene.collection.objects.link(detail)
detail.location = (-112, 33, 12)
detail.rotation_euler = (Vector((-132, 66, -2.7)) - detail.location).to_track_quat("-Z", "Y").to_euler()
detail.data.lens = 48
scene.camera = detail
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
OUT.mkdir(parents=True, exist_ok=True)
render("DetailBefore")

kit = ROOT / "assets/environment/river_kit"
gravel = ground.pbr("UV scanned river gravel", kit / "gravel", "river_small_rocks", "_diff_1k.jpg", "_nor_gl_1k.jpg", "_rough_1k.jpg")
sand = ground.pbr("UV damp sand", kit / "sand", "damp_sand", "_diff_1k.jpg", "_nor_gl_1k.jpg", "_rough_1k.jpg", .24)
grass = ground.pbr("UV grass scan", ROOT / "assets/textures/scene/ground/Grass001", "Grass001_1K-JPG", "_Color.jpg", "_NormalGL.jpg", "_Roughness.jpg", .2)
shore = ground.shore_material(gravel, sand, grass)
mainland = ground.mainland_material(grass, gravel, shore)
targets = {}
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    material = (shore if obj.name.startswith("ShoreLoft_") else
                mainland if obj.name.startswith("OuterSoil_") else
                gravel if obj.name == "RiverBed_Gravel" else
                grass if obj.name == "SakuraSoil_AuthoredCap" else None)
    if material is None:
        continue
    ground.ground_uv(obj)
    obj.data.materials.clear(); obj.data.materials.append(material)
    uv = obj.data.uv_layers["GroundUV"]
    error = 0
    for loop in obj.data.loops:
        position = obj.matrix_world @ obj.data.vertices[loop.vertex_index].co
        error = max(error, abs(uv.data[loop.index].uv.x - position.x), abs(uv.data[loop.index].uv.y - position.y))
    if error > 1e-4:
        raise ValueError(f"World XY UV mismatch: {obj.name} / {error}")
    obj.data.calc_loop_triangles()
    degenerate = 0
    for triangle in obj.data.loop_triangles:
        a, b, c = [uv.data[i].uv for i in triangle.loops]
        if abs((b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x)) < 1e-10:
            degenerate += 1
    if degenerate:
        raise ValueError(f"Undefined UV tangent basis on {obj.name}")
    shader = material.node_tree.nodes.get("Principled BSDF")
    normals = dependency_images(shader.inputs["Normal"])
    roughness = dependency_images(shader.inputs["Roughness"])
    if not normals or any("nor" not in i.name.lower() or i.colorspace_settings.name != "Non-Color" for i in normals):
        raise ValueError(f"Normal input is not driven exclusively by real scan normals: {obj.name}")
    if not roughness or any("rough" not in i.name.lower() or i.colorspace_settings.name != "Non-Color" for i in roughness):
        raise ValueError(f"Roughness input is not driven by scan roughness: {obj.name}")
    targets[obj.name] = {"uv_world_xy_error": error, "degenerate_uv_triangles": degenerate,
                         "normal_dependencies": sorted(i.name for i in normals),
                         "roughness_dependencies": sorted(i.name for i in roughness)}
if len(targets) != 6:
    raise ValueError(f"Expected six heightfield ground objects, got {len(targets)}")
if geometry_digest() != geometry_before:
    raise ValueError("Ground material pass changed geometry or object placement")
render("DetailAfter")
scene.camera = main_camera
scene.render.resolution_x = 1600; scene.render.resolution_y = 900
scene.render.resolution_percentage = 50
render("Review")
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "GroundPBRStudy.blend"))
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
(OUT / "GroundPBRQA.json").write_text(json.dumps({
    "source_sha256": before, "source_preserved": True,
    "geometry_preserved": True, "geometry_digest": geometry_before,
    "targets": targets, "runtime_ready": False, "art_approval": False,
    "scope": "UV tangent basis and connected scan channels on six ground meshes; no runtime/performance validation",
}, indent=2), encoding="utf-8")
