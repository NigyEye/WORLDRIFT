"""Inspect Meshy GLB/FBX assets with Blender 4.5, without modifying source files.

blender -b -t 4 --python-exit-code 1 --python tools/art/verify_meshy_glb.py -- MODEL.glb
blender -b -t 4 --python-exit-code 1 --python tools/art/verify_meshy_glb.py -- CLIP.fbx --expect-animation
"""
from argparse import ArgumentParser
from collections import Counter
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector


def inspect_mesh(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    skin = obj.find_armature()
    names = {bone.name for bone in skin.data.bones} if skin else set()
    group_indices = {group.index for group in obj.vertex_groups if group.name in names}
    weights = Counter(
        sum(1 for group in vertex.groups if group.group in group_indices and group.weight > .0001)
        for vertex in mesh.vertices
    ) if skin else {}
    triangles_by_material = Counter(
        (mesh.materials[tri.material_index].name
         if tri.material_index < len(mesh.materials) and mesh.materials[tri.material_index] else "(none)")
        for tri in mesh.loop_triangles
    )
    return {
        "name": obj.name, "vertices": len(mesh.vertices), "triangles": len(mesh.loop_triangles),
        "triangles_by_material": dict(triangles_by_material),
        "uv_layers": len(mesh.uv_layers), "skin": skin.name if skin else None,
        "skin_influences_per_vertex": dict(weights),
    }


def inspect(path, options):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.suffix.lower() in {".glb", ".gltf"}:
        bpy.ops.import_scene.gltf(filepath=str(path))
    elif path.suffix.lower() == ".fbx":
        bpy.ops.import_scene.fbx(filepath=str(path))
    else:
        raise ValueError("expected GLB, GLTF, or FBX")
    models = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    meshes = [inspect_mesh(obj) for obj in models]
    rigs = {
        obj.name: {"bones": len(obj.data.bones), "roots": [b.name for b in obj.data.bones if not b.parent]}
        for obj in bpy.context.scene.objects if obj.type == "ARMATURE"
    }
    actions = [
        {"name": action.name, "first_frame": action.frame_range[0], "last_frame": action.frame_range[1]}
        for action in bpy.data.actions if action.frame_range[1] > action.frame_range[0]
    ]
    textures = [
        {"name": img.name, "size": list(img.size), "packed": bool(img.packed_file),
         "color_space": img.colorspace_settings.name}
        for img in bpy.data.images if img.users and img.source != "GENERATED"
    ]
    def bounds_size(objects):
        corners = [obj.matrix_world @ Vector(corner) for obj in objects for corner in obj.bound_box]
        return [round(max(vec[i] for vec in corners) - min(vec[i] for vec in corners), 5)
                for i in range(3)] if corners else None

    size = bounds_size(models)
    skinned_size = bounds_size(obj for obj in models if obj.find_armature())
    problems = []
    if options.expect_animation and not actions:
        problems.append("missing animation clip")
    if options.expect_rig and not any(mesh["skin"] for mesh in meshes):
        problems.append("missing skinned mesh")
    if options.expect_rig and not textures:
        problems.append("missing texture images")
    warnings = []
    if options.expect_rig:
        warnings.extend(f"{mesh['name']}: unskinned geometry without a material"
                        for mesh in meshes if not mesh["skin"] and "(none)" in mesh["triangles_by_material"])
    for mesh in meshes:
        if max(mesh["triangles_by_material"].values(), default=0) > options.triangle_limit:
            problems.append(f"{mesh['name']}: material partition exceeds {options.triangle_limit} triangles")
        weights = mesh["skin_influences_per_vertex"]
        if weights.get(0, 0):
            problems.append(f"{mesh['name']}: {weights[0]} unweighted vertices")
        if max(weights, default=0) > 4:
            problems.append(f"{mesh['name']}: vertices with more than 4 skin influences")
    if not models and not options.expect_animation:
        problems.append("missing geometry")
    return {
        "file": str(path), "bytes": path.stat().st_size, "size": size,
        "skinned_size": skinned_size, "triangles": sum(mesh["triangles"] for mesh in meshes), "meshes": meshes,
        "rigs": rigs, "actions": actions, "images": textures, "issues": problems, "warnings": warnings,
    }


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="+")
    parser.add_argument("--expect-rig", action="store_true")
    parser.add_argument("--expect-animation", action="store_true")
    parser.add_argument("--triangle-limit", type=int, default=20_000)
    options = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    issues = False
    for path in options.files:
        try:
            result = inspect(path.resolve(strict=True), options)
        except (ValueError, OSError, RuntimeError) as error:
            result = {"file": str(path), "issues": [str(error)]}
        print(json.dumps(result, ensure_ascii=True), flush=True)
        issues |= bool(result["issues"])
    if issues:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
