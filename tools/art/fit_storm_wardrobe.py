"""Fit the Duelist's Meshy waist wrap, coat tails and boots to its combat rig."""

import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import ROOT, base_color, bound, cut, export_piece, finish_piece, mirrored_boot

SOURCE = ROOT / "assets/meshy/storm_duelist/game_mesh/model.glb"
REVIEW = ROOT / "assets/meshy/storm_duelist/wardrobe"
OUTPUT = ROOT / "qa/build/storm_wardrobe"
PIECES = {
    "LowerTorso": ((-.22, .165), (-.46, .362), (1.80, 1.01), (0, -.02, 0), 1150),
    "LeftUpperLeg": ((-.66, -.222), (-1.47, -.345), (.80, .90), (-.43, -.88, 0), 1100),
    "LeftFoot": ((-.96, -.829), (-3.10, -2.405), (.73, 1.02), (-.43, -2.78, -.13), 840),
}


def build(source, name, samplers):
    source_height, target_height, dimensions, center, budget = PIECES[name]
    mesh = bmesh.new()
    mesh.from_mesh(source.data)
    mesh.transform(source.matrix_world)
    cut(mesh, 2, source_height[0], -1)
    cut(mesh, 2, source_height[1], 1)
    if name == "LowerTorso":
        cut(mesh, 0, -.248, -1)
        cut(mesh, 0, .248, 1)
    else:
        cut(mesh, 0, .083, -1)
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-5)
    low, high = bound([v.co for v in mesh.verts])
    middle = (low + high) / 2
    for v in mesh.verts:
        x, y, z = v.co
        h = (z - low.z) / (high.z - low.z)
        taper = 1 - .19 * h ** 5 if name == "LowerTorso" else 1
        if name == "LeftFoot":
            taper = 1 - .13 * h ** 3
        v.co = Vector((
            -center[0] + (x - middle.x) * dimensions[0] / (high.x - low.x) * taper,
            center[2] + (y - middle.y) * dimensions[1] / (high.y - low.y) * taper,
            target_height[0] + h * (target_height[1] - target_height[0]),
        ))
    obj = finish_piece(mesh, source, name, samplers, lining="Storm lining",
                       voxel_size=.012, triangle_limit=budget)
    if name == "LeftFoot":
        shift = target_height[0] - min(v.co.z for v in obj.data.vertices)
        for v in obj.data.vertices:
            v.co.z += shift
    return obj, Vector(center)


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    lining = bpy.data.materials.new("Storm lining")
    lining.use_nodes = True
    lining.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (.049, .060, .087, 1)
    samplers = [base_color(source.data.materials[0]), base_color(lining)]
    rows, report, objects = [], {}, []
    for name in PIECES:
        obj, center = build(source, name, samplers)
        counterparts = [(obj, center)]
        if name.startswith("Left"):
            counterparts.append((mirrored_boot(obj), Vector((-center.x, center.y, center.z))))
        for part, socket in counterparts:
            entries, metrics = export_piece(part, OUTPUT, "storm_wardrobe", socket)
            rows.extend(entries)
            report[part.name] = metrics
            objects.append(part)
    bpy.data.objects.remove(source, do_unlink=True)

    material = bpy.data.materials.new("Storm dyed cloth and leather")
    material.use_nodes = True
    color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "BootColor"
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .78
    material.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    for obj in objects:
        obj.data.materials.clear()
        obj.data.materials.append(material)
        for face in obj.data.polygons:
            face.material_index = 0
        for layer in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(layer)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=.008)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
    (OUTPUT / "storm_wardrobe.luau").write_text(
        "return {version = 2, sections = {\n" + "\n".join(rows) + "\n}}\n", encoding="utf-8")
    (REVIEW / "fitting.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(REVIEW / "StormWardrobe.blend"))


if __name__ == "__main__":
    main()
