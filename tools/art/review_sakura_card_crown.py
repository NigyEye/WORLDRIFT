"""Fresh-import the card and review a complete copied crown. Offline staging only."""
import hashlib
import argparse
import json
import math
from pathlib import Path
import random
import re
import struct
import sys

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/CliffStudy.blend"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--blossom-dir", type=Path, default=ROOT / "assets/environment/user_sakura_v2/blossom_source")
parser.add_argument("--planes", type=int, choices=(3, 5), default=3, help="Separate crown-density study; object count remains unchanged")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
CARD = args.blossom_dir.resolve() / "cards/BlossomCard.glb"
OUT = args.blossom_dir.resolve() / "crown_review"


def wooden_digest():
    h = hashlib.sha256()
    wood = sorted((o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(("StudySakura_Trunk", "StudySakura_Branch_"))), key=lambda o: o.name)
    if len(wood) != 14:
        raise ValueError(f"Expected trunk and 13 branches, got {len(wood)}")
    for obj in wood:
        h.update(obj.name.encode())
        for row in obj.matrix_world:
            h.update(struct.pack("<4f", *row))
        for vertex in obj.data.vertices:
            h.update(struct.pack("<3f", *vertex.co))
    return h.hexdigest()


def crossed_mesh(material, angle, mirror, planes=3):
    vertices, faces, uvs = [], [], []
    variation = (angle - 77) * .35
    degrees = (0, 60 + variation, 120 - variation) if planes == 3 else (0, 36 + variation, 72 - variation, 108 + variation, 144 - variation)
    for turn in map(math.radians, degrees):
        rotation = Matrix.Rotation(turn, 3, "Z")
        start = len(vertices)
        for row in range(3):
            for col in range(3):
                u, v = col / 2, row / 2
                bow = .08 * math.sin(math.pi * u) * math.sin(math.pi * v)
                vertices.append(rotation @ Vector(((u - .5) * 1.24, bow, (v - .5) * 1.24)))
                uvs.append((1 - u if mirror else u, v))
        for row in range(2):
            for col in range(2):
                i = start + row * 3 + col
                faces.append((i, i + 1, i + 4, i + 3))
    data = bpy.data.meshes.new(f"CurvedCrossedBlossoms_{angle}")
    data.from_pydata(vertices, [], faces)
    data.materials.append(material)
    data.uv_layers.new(name="UVMap")
    for loop in data.loops:
        data.uv_layers.active.data[loop.index].uv = uvs[loop.vertex_index]
    for polygon in data.polygons:
        polygon.use_smooth = True
    data.update()
    data.calc_loop_triangles()
    return data


before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
wood_before = wooden_digest()
clusters = sorted((o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("StudySakura_Cluster_")), key=lambda o: o.name)
if len(clusters) != 745:
    raise ValueError(f"Expected 745 original cluster placements, got {len(clusters)}")
old_triangles = 0
placements = []
branch_roots = {int(o.name.rsplit("_", 1)[1]): o.matrix_world.translation.copy()
                for o in bpy.context.scene.objects if o.type == "MESH" and re.fullmatch(r"StudySakura_Branch_\d+", o.name)}
for obj in clusters:
    obj.data.calc_loop_triangles()
    old_triangles += len(obj.data.loop_triangles)
    low = Vector(tuple(min(v.co[i] for v in obj.data.vertices) for i in range(3)))
    high = Vector(tuple(max(v.co[i] for v in obj.data.vertices) for i in range(3)))
    center = obj.matrix_world @ ((low + high) * .5)
    branch_id = int(re.fullmatch(r"StudySakura_Cluster_(\d+)_\d+", obj.name)[1])
    direction = center - branch_roots[branch_id]
    rotation = direction.to_track_quat("Z", "Y") if direction.length > .001 else obj.matrix_world.to_quaternion()
    placements.append((obj.name, center, rotation, max(obj.dimensions) / 1.24))
    bpy.data.objects.remove(obj, do_unlink=True)
old_objects = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(CARD))
new_objects = set(bpy.data.objects) - old_objects
meshes = [o for o in new_objects if o.type == "MESH"]
if len(meshes) != 1:
    raise ValueError("Card roundtrip did not yield one mesh")
material = meshes[0].data.materials[0]
textures = [n.image for n in material.node_tree.nodes if n.type == "TEX_IMAGE" and n.image]
if len(textures) != 2 or any(list(i.size) != [512, 512] for i in textures):
    raise ValueError("Fresh import lost the two 512-square textures")
shader = material.node_tree.nodes.get("Principled BSDF")
if not shader or not shader.inputs["Alpha"].is_linked or not shader.inputs["Normal"].is_linked:
    raise ValueError("Fresh import lost alpha or normal shading")
templates = [crossed_mesh(material, angle, i % 2 == 1, args.planes) for i, angle in enumerate((61, 77, 94))]
for obj in new_objects:
    bpy.data.objects.remove(obj, do_unlink=True)
rng = random.Random(39175)
for index, (name, center, rotation, scale) in enumerate(placements):
    obj = bpy.data.objects.new(name, templates[index % len(templates)])
    bpy.context.scene.collection.objects.link(obj)
    yaw = Matrix.Rotation(rng.uniform(-math.pi, math.pi), 4, "Z")
    tilt = Matrix.Rotation(rng.uniform(-.45, .45), 4, "X")
    obj.matrix_world = Matrix.Translation(center) @ rotation.to_matrix().to_4x4() @ yaw @ tilt @ Matrix.Scale(scale, 4)
scene = bpy.context.scene
scene.render.resolution_percentage = 50
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.cycles.device = "CPU"
scene.cycles.samples = 12
scene.cycles.transparent_max_bounces = 32
scene.cycles.use_denoising = True
OUT.mkdir(parents=True, exist_ok=True)
scene.render.filepath = str(OUT / "Review.png")
bpy.ops.render.render(write_still=True)
if wooden_digest() != wood_before:
    raise ValueError("Wooden scaffold was changed")
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "CardCrownStudy.blend"))
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
(OUT / "CrownQA.json").write_text(json.dumps({
    "source_sha256": before, "source_preserved": True,
    "card_glb_sha256": hashlib.sha256(CARD.read_bytes()).hexdigest(),
    "wooden_scaffold_preserved": True, "wooden_scaffold_digest": wood_before,
    "cluster_objects": len(placements), "shared_meshes": len(templates),
    "planes_per_cluster": args.planes,
    "triangles_before": old_triangles,
    "triangles_after": sum(len(templates[i % len(templates)].loop_triangles) for i in range(len(placements))),
    "fresh_import_textures": [i.name for i in textures], "alpha_and_normal_connected": True,
    "sprig_orientation": "stem axis points outward from its original branch root, with seeded rotation",
    "runtime_ready": False, "art_approval": False,
    "scope": "fresh GLB import, preserved placement centers/scaffold and Blender-only crown rendering; not device FPS or wind validation",
}, indent=2), encoding="utf-8")
