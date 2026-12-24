"""Fit the Meshy Ash Hunter jacket and waist wrap around the R15 waist."""

import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import SOURCE, ROOT, base_color, bound, cut, export_piece, finish_piece

OUTPUT = ROOT / "qa/build/ash_coat"
REVIEW = ROOT / "assets/meshy/ash_hunter/classic_armor/coat"
PIECES = {
    "UpperTorso": ((.200, .630), (.205, 1.545), .243, .89, 1800),
    "LowerTorso": ((-.227, .231), (-.493, .335), .249, -.02, 1700),
}


def fit_torso(source, socket, samplers):
    source_height, target_height, half_width, _, triangles = PIECES[socket]
    mesh = bmesh.new()
    mesh.from_mesh(source.data)
    mesh.transform(source.matrix_world)
    cut(mesh, 0, -half_width, -1)
    cut(mesh, 0, half_width, 1)
    cut(mesh, 2, source_height[0], -1)
    cut(mesh, 2, source_height[1], 1)
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-5)
    low, high = bound([v.co for v in mesh.verts])
    center_y = (low.y + high.y) / 2
    for vertex in mesh.verts:
        x, y, z = vertex.co
        h = (z - low.z) / (high.z - low.z)
        side = x / half_width
        if socket == "UpperTorso":
            # Collar tapers below the hood while the shoulder meets the sleeve.
            width = .77 + .24 * min(1, h * 2) - .23 * max(0, (h - .78) / .22)
            depth = .87 + .17 * h
            tucked = max(0, 1 - h / .22) ** 2
            width -= .12 * tucked
            depth -= .17 * tucked
            height = target_height[0] + h * (target_height[1] - target_height[0])
        else:
            width = .85 + .09 * (1 - h)
            depth = 1.12 + .05 * (1 - h)
            # Put most of the height in the sash and allow the bottom edge
            # to drape over the high hip without obscuring the new trousers.
            height = target_height[0] + h ** 1.22 * (target_height[1] - target_height[0])
        transverse = (y - center_y) / (high.y - low.y)
        rounded_sides = 1 - .24 * abs(side) ** 3
        vertex.co = Vector((side * width, -.02 + transverse * depth * rounded_sides, height))
    return finish_piece(mesh, source, socket, samplers,
                        lining="Ash jacket lining", voxel_size=.012, triangle_limit=triangles)


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    lining = bpy.data.materials.new("Ash jacket lining")
    lining.use_nodes = True
    lining.diffuse_color = (.060, .070, .082, 1)
    lining.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = lining.diffuse_color
    samplers = [base_color(source.data.materials[0]), base_color(lining)]
    rows, report = [], {}
    pieces = [fit_torso(source, socket, samplers) for socket in PIECES]
    bpy.data.objects.remove(source, do_unlink=True)

    material = bpy.data.materials.new("Ash woven coat")
    material.use_nodes = True
    attributes = material.node_tree.nodes.new("ShaderNodeVertexColor")
    attributes.layer_name = "BootColor"
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .85
    material.node_tree.links.new(attributes.outputs["Color"], shader.inputs["Base Color"])
    for obj in pieces:
        height = PIECES[obj.name][3]
        entries, metrics = export_piece(obj, OUTPUT, "ash_coat", Vector((0, height, 0)))
        rows.extend(entries)
        report[obj.name] = metrics
        obj.data.materials.clear()
        obj.data.materials.append(material)
        for polygon in obj.data.polygons:
            polygon.material_index = 0
        for layer in list(obj.data.uv_layers):
            obj.data.uv_layers.remove(layer)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(island_margin=.008)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)

    (OUTPUT / "ash_coat.luau").write_text(
        "return {version = 2, sections = {\n" + "\n".join(rows) + "\n}}\n", encoding="utf-8")
    (REVIEW / "fitting.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(REVIEW / "AshCoat.blend"))


if __name__ == "__main__":
    main()
