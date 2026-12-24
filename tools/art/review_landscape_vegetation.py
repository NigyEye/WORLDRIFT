"""Combine the latest material/flower study with scanned outcrops and real blades."""
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/qa/ground_pbr/GroundPBRStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/vegetation"
sys.path.insert(0, str(Path(__file__).parent))
import midground_rock_geometry
import landscape_grass_patches as grass


def signature(obj):
    h = hashlib.sha256()
    for row in obj.matrix_world:
        h.update(struct.pack("<4f", *row))
    for vertex in obj.data.vertices:
        h.update(struct.pack("<3f", *vertex.co))
    for polygon in obj.data.polygons:
        h.update(struct.pack("<I", len(polygon.vertices)))
        h.update(struct.pack("<" + "I" * len(polygon.vertices), *polygon.vertices))
    return h.hexdigest()


def render(name):
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT / (name + ".png"))
    bpy.ops.render.render(write_still=True)
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.quality = 78
    bpy.data.images["Render Result"].save_render(str(OUT / (name + ".jpg")), scene=scene)
    scene.render.image_settings.file_format = "PNG"


before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
original = {obj.name: signature(obj) for obj in bpy.context.scene.objects if obj.type == "MESH"}
# The first older group was mostly outside the lobby camera. Stagger the masses
# within the visible left bank, with depth gaps rather than a straight fence.
rocks = midground_rock_geometry.build(groups=[(-99, 84, 11), (-104, 154, 14), (-143, 207, 12)])
meadow = grass.build(target_clumps=900,ribbons=[
    [(-8,-3,2.4),(-15,4,3.8),(-18,13,4.0),(-20,25,2.7)],
    [(-86,70,3.5),(-92,88,4.0),(-104,98,3.4),(-116,110,2.2)],
    [(-84,138,3.4),(-102,158,4.0),(-121,183,2.8)],
])
soil = [grass.surface(obj) for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith(("ShoreLoft_", "OuterSoil_", "SakuraSoil_"))]
water = grass.surface(bpy.data.objects["RiverRibbon_SCurve_DepthStudy"])
rock_surfaces = [grass.surface(obj) for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith(("ScannedRock_", "CoastalCliff_", "RidgeBoulder_", "MidgroundOutcrop_"))]
rock_checks, grass_checks = {}, {}
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    if obj.name.startswith("MidgroundOutcrop_"):
        shape = grass.surface(obj)
        contacts = sum(len(shape["tree"].overlap(s["tree"])) for s in soil)
        wet = len(shape["tree"].overlap(water["tree"]))
        if not contacts or wet:
            raise ValueError(f"Unsupported/wet outcrop {obj.name}")
        rock_checks[obj.name] = {"soil_surface_pairs": contacts, "water_surface_pairs": wet}
    elif obj.name.startswith("MeadowPatch_"):
        shape = grass.surface(obj)
        obstacles = [s for s in rock_surfaces if all(shape["low"][i] <= s["high"][i] and shape["high"][i] >= s["low"][i] for i in range(3))]
        dry = len(shape["tree"].overlap(water["tree"]))
        stone = sum(len(shape["tree"].overlap(s["tree"])) for s in obstacles)
        if dry or stone:
            raise ValueError(f"Grass crosses water/rock surfaces: {obj.name} / {dry} / {stone}")
        grass_checks[obj.name] = {"water_surface_pairs": dry, "rock_surface_pairs": stone}
for name, digest in original.items():
    if name not in bpy.data.objects or signature(bpy.data.objects[name]) != digest:
        raise ValueError(f"Existing scene geometry was changed: {name}")
scene = bpy.context.scene
scene.render.threads_mode = "FIXED"; scene.render.threads = 2
scene.cycles.device = "CPU"; scene.cycles.samples = 12
scene.cycles.use_denoising = True
OUT.mkdir(parents=True, exist_ok=True)
print(json.dumps({"outcrops": rocks["count"], "grass_patches": meadow["patch_objects"], "grass_clumps": meadow["clumps"], "grass_triangles": meadow["added_triangles"]}),flush=True)
render("Review")
main = scene.camera
detail = main.copy(); detail.data = main.data.copy(); detail.name = "MeadowDetailCamera"
scene.collection.objects.link(detail)
anchor = Vector((-15,8,grass.probe(soil,-15,8)[0].z))
detail.location = anchor + Vector((8, -11, 6))
detail.rotation_euler = (anchor + Vector((0, 0, .4)) - detail.location).to_track_quat("-Z", "Y").to_euler()
detail.data.lens = 40
scene.camera = detail
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
render("MeadowDetail")
scene.camera = main
scene.render.resolution_x = 1600; scene.render.resolution_y = 900; scene.render.resolution_percentage = 50
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "VegetationStudy.blend"))
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
(OUT / "VegetationQA.json").write_text(json.dumps({
    "source_sha256": before, "source_preserved": True, "existing_geometry_preserved": True,
    "outcrops": rocks, "meadow": meadow,
    "rock_surface_checks": rock_checks, "grass_surface_checks": grass_checks,
    "runtime_ready": False, "art_approval": False,
    "scope": "soil probing and conservative surface-intersection checks; not full containment, wind or device performance",
}, indent=2), encoding="utf-8")
