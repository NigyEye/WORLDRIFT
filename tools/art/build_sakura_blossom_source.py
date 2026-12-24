"""Detailed blossom source for future foliage-card baking; not a runtime mesh.

Preserves the user's tree. Compares one existing cluster against an independently
authored, curved seven-flower spray at the same overall size.
"""
import hashlib
import argparse
import json
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/user_sakura_v2/Sakura.blend"
OUT = ROOT / "assets/environment/user_sakura_v2/blossom_source"
sys.path.insert(0, str(Path(__file__).parent))
import export_sakura_spray as author


def material(name, rgb):
    # Artist palette is specified in sRGB; Blender shader sockets use linear.
    palette = {"Petal0": (.94, .58, .71), "Petal1": (.98, .70, .79),
               "Petal2": (.86, .43, .60), "PetalHeart": (.94, .58, .71)}
    if name in palette:
        rgb = tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in palette[name])
    mat = bpy.data.materials.new("Blossom source " + name)
    mat.diffuse_color = (*rgb, 1)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = .64 if name.startswith("Petal") else .78
    if name.startswith("Petal"):
        shader.inputs["Subsurface Weight"].default_value = .07
        shader.inputs["Subsurface Radius"].default_value = (.08, .035, .025)
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 22
        noise.inputs["Detail"].default_value = 2
        mix = nodes.new("ShaderNodeMixRGB")
        mix.inputs[1].default_value = (*(c * .91 for c in rgb), 1)
        mix.inputs[2].default_value = (*rgb, 1)
        links.new(noise.outputs["Fac"], mix.inputs[0])
        blush = nodes.new("ShaderNodeAttribute")
        blush.attribute_name = "BlossomBlush"
        root = nodes.new("ShaderNodeMixRGB")
        root.inputs[2].default_value = (.40, .09, .16, 1)
        links.new(blush.outputs["Fac"], root.inputs[0])
        links.new(mix.outputs[0], root.inputs[1])
        links.new(root.outputs[0], shader.inputs["Base Color"])
    return mat


def build_source(dense=False):
    mesh = author.Mesh()
    blush_values = {}
    rng = random.Random(39174)
    root = (0, 0, -.7)
    author.tube(mesh, [root, (0, 0, -.1), (.12, .06, .48)], [.035, .024, .012], "Bark", 7)
    centers = [(-.42, -.14, .25), (.36, -.22, .39), (.02, -.43, .02),
               (-.29, .25, .48), (.29, .30, .1), (-.12, .02, .72), (.15, .12, -.2)]
    roots = [(0, 0, -.1)] * len(centers)
    if dense:
        tips = centers[:6]
        centers, roots = [], []
        for group, tip in enumerate(tips):
            author.tube(mesh, [(0, 0, -.1), tip], [.012, .006], "Bark", 5)
            for spur in range(5):
                phase = spur * 2.399963 + group * .67
                subtip = author.add(tip, (.15 * math.cos(phase), .10 * math.sin(phase), (spur - 2) * .075))
                author.tube(mesh, [tip, subtip], [.005, .0025], "Bark", 4)
                for bloom in range(6):
                    turn = bloom * 2.399963 + phase
                    radius = rng.uniform(.045, .082)
                    centers.append(author.add(subtip, (radius * math.cos(turn), radius * .7 * math.sin(turn), rng.uniform(-.055, .065))))
                    roots.append(subtip)
    for i, center in enumerate(centers):
        normal = (center[0] * 1.1, center[1] * 1.1 - .5, .8 if i != 6 else .3)
        if dense:
            normal = (normal[0] + rng.uniform(-.3, .3), normal[1] + rng.uniform(-.2, .2), rng.uniform(.35, .9))
        author.tube(mesh, [roots[i], center], [.0024, .0011] if dense else [.013, .006], "Bark", 5)
        start = len(mesh.vertices)
        face_start = len(mesh.faces)
        flower_scale = rng.uniform(.048, .070) if dense else rng.uniform(.38, .49)
        author.flower(mesh, center, normal, flower_scale, i % 3, 0, rng=rng)
        # The old generator assigns one common material to every inner oval.
        # Retain this flower's palette there; vertex blush handles its true root.
        for face_index in range(face_start, len(mesh.faces)):
            face = mesh.faces[face_index]
            if face[0] == "PetalHeart":
                mesh.faces[face_index] = ("Petal" + str(i % 3), *face[1:])
        for index in range(start, len(mesh.vertices)):
            distance = (Vector(mesh.vertices[index]) - Vector(center)).length
            blush_values[index] = .38 * max(0, 1 - distance / (flower_scale * .31))
    for center, direction, length in [((0, 0, -.3), (-.7, .1, .2), .45),
                                       ((.08, .03, .15), (.8, .2, .5), .39),
                                       ((0, 0, -.1), (.1, .7, .5), .34)]:
        author.leaf(mesh, center, direction, length * (.5 if dense else 1))
    data = bpy.data.meshes.new("Detailed dense blossom source" if dense else "Detailed seven-blossom source")
    data.from_pydata(mesh.vertices, [], [tuple(i - 1 for i in (face[:0:-1] if face[0].startswith("Petal") else face[1:])) for face in mesh.faces])
    data.update()
    blush = data.attributes.new("BlossomBlush", "FLOAT", "POINT")
    for index, value in blush_values.items():
        blush.data[index].value = value
    names = list(author.MATERIALS)
    for name in names:
        data.materials.append(material(name, author.MATERIALS[name]))
    for polygon, face in zip(data.polygons, mesh.faces):
        polygon.material_index = names.index(face[0])
        polygon.use_smooth = True
    obj = bpy.data.objects.new("DetailedBlossomSource", data)
    obj["flower_count"] = len(centers)
    obj["leaf_count"] = 3
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    global OUT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dense", action="store_true", help="Separate 180-small-flower study; preserve the seven-flower prototype")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.dense:
        OUT = OUT / "dense"
    before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    existing = next(o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Cluster_"))
    original = existing.copy()
    original.data = existing.data.copy()
    for obj in list(bpy.data.objects):
        if obj != original:
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.context.scene.collection.objects.link(original)
    original.name = "OriginalClusterComparison"
    original.matrix_world.identity()
    low = Vector(tuple(min(v.co[i] for v in original.data.vertices) for i in range(3)))
    high = Vector(tuple(max(v.co[i] for v in original.data.vertices) for i in range(3)))
    center = (low + high) * .5
    extent = max(high - low)
    for v in original.data.vertices:
        v.co = (v.co - center) / extent
    original.location.x = -.76
    candidate = build_source(args.dense)
    low = Vector(tuple(min(v.co[i] for v in candidate.data.vertices) for i in range(3)))
    high = Vector(tuple(max(v.co[i] for v in candidate.data.vertices) for i in range(3)))
    center = (low + high) * .5
    factor = max(high - low)
    for v in candidate.data.vertices:
        v.co = (v.co - center) / factor
    candidate.location.x = .76
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Neutral blossom review")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.07, .09, .12, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .5
    bpy.ops.object.camera_add(location=(0, -4.5, 2.8))
    camera = bpy.context.object
    camera.rotation_euler = (Vector((0, 0, 0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 3.0
    scene.camera = camera
    for position, energy, color in [((-2, -3, 4), 170, (1, .94, .9)), ((3, 1, 2), 90, (.77, .87, 1))]:
        bpy.ops.object.light_add(type="AREA", location=position)
        lamp = bpy.context.object
        lamp.data.energy = energy
        lamp.data.color = color
        lamp.data.size = 3
        lamp.rotation_euler = (-lamp.location).to_track_quat("-Z", "Y").to_euler()
    scene.view_settings.view_transform = "AgX"
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 20
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.render.resolution_x = 1000
    scene.render.resolution_y = 500
    scene.render.resolution_percentage = 100
    OUT.mkdir(parents=True, exist_ok=True)
    scene.render.filepath = str(OUT / "Comparison.png")
    bpy.ops.render.render(write_still=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "BlossomSource.blend"))
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
    candidate.data.calc_loop_triangles()
    (OUT / "SourceQA.json").write_text(json.dumps({
        "original_preserved": True, "source_sha256": before,
        "candidate_triangles": len(candidate.data.loop_triangles),
        "flowers": candidate["flower_count"], "petals_per_flower": 5, "leaves": candidate["leaf_count"],
        "runtime_ready": False, "purpose": "high-detail source for foliage-card baking, not 745 runtime copies",
        "art_approval": False,
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
