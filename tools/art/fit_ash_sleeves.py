"""Fit the Meshy Ash Hunter's arm pieces around the classic archer sockets."""

import json
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import SOURCE, ROOT, base_color, bound, cut, export_piece, finish_piece, mirrored_boot

OUTPUT = ROOT / "qa/build/ash_sleeves"
REVIEW = ROOT / "assets/meshy/ash_hunter/classic_armor/sleeves"
SHOULDER = Vector((.247, .052, .442))
ARM_DOWN = Vector((.37, -.185, -.91)).normalized()
ARM_OUT = Vector((1, 0, 0))
ARM_OUT = (ARM_OUT - ARM_OUT.dot(ARM_DOWN) * ARM_DOWN).normalized()
ARM_BACK = ARM_OUT.cross(ARM_DOWN)

# Clip range on the donor's arm axis, then target floor-relative elevations and
# the rig's original socket centers. Sleeve overlaps hide the joint rims.
PIECES = {
    "UpperArm": ((-.037, .247), (.46, 1.355), (.70, .69), .91),
    "LowerArm": ((.229, .476), (-.187, .565), (.565, .565), .18),
    "Hand": ((.454, .670), (-.594, -.129), (.46, .42), -.36),
}


def fit_arm(donor, source, part, sampler):
    source_range, elevation, width_depth, _ = PIECES[part]
    mesh = donor.copy()
    cut(mesh, 2, -source_range[1], -1)
    cut(mesh, 2, -source_range[0], 1)
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=1e-5)
    low, high = bound([v.co for v in mesh.verts])
    assert min(high - low) > .005, f"Empty arm slice for {part}"
    center = (low + high) / 2
    for vertex in mesh.verts:
        x, y, z = vertex.co
        height = (z - low.z) / (high.z - low.z)
        inward = .13 * height ** 2 if part == "UpperArm" else 0
        grip = .07 * (1 - height) ** 2 if part == "Hand" else 0
        vertex.co = Vector((
            1.30 + (x - center.x) * width_depth[0] / (high.x - low.x) - inward,
            (y - center.y) * width_depth[1] / (high.y - low.y) - grip,
            elevation[0] + height * (elevation[1] - elevation[0]),
        ))
    return finish_piece(mesh, source, "Left" + part, sampler,
                        lining="Dark cuff lining", voxel_size=.012, triangle_limit=820)


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    REVIEW.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    lining = bpy.data.materials.new("Dark cuff lining")
    lining.use_nodes = True
    lining.diffuse_color = (.052, .046, .044, 1)
    lining.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = lining.diffuse_color
    samplers = [base_color(source.data.materials[0]), base_color(lining)]
    donor = bmesh.new()
    donor.from_mesh(source.data)
    donor.transform(source.matrix_world)
    for vertex in donor.verts:
        from_shoulder = vertex.co - SHOULDER
        vertex.co = Vector((ARM_OUT.dot(from_shoulder), ARM_BACK.dot(from_shoulder), -ARM_DOWN.dot(from_shoulder)))
    cut(donor, 0, -.076, -1)
    cut(donor, 0, .082, 1)
    cut(donor, 1, -.132, -1)
    cut(donor, 1, .128, 1)

    rows, report = [], {}
    for part, (_, _, _, center_y) in PIECES.items():
        left = fit_arm(donor, source, part, samplers)
        right = mirrored_boot(left)
        for side, obj in ((-1, left), (1, right)):
            pieces, metrics = export_piece(obj, OUTPUT, "ash_sleeves", Vector((side * 1.30, center_y, 0)))
            rows.extend(pieces)
            report[obj.name] = metrics
    donor.free()
    bpy.data.objects.remove(source, do_unlink=True)

    material = bpy.data.materials.new("Ash cloth and skin")
    material.use_nodes = True
    attributes = material.node_tree.nodes.new("ShaderNodeVertexColor")
    attributes.layer_name = "BootColor"
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .84
    material.node_tree.links.new(attributes.outputs["Color"], shader.inputs["Base Color"])
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.data.materials.clear()
            obj.data.materials.append(material)
            for polygon in obj.data.polygons:
                polygon.material_index = 0
            # The sampled colors are already stored per vertex. Pack a clean
            # UV set for future editing instead of duplicating donor islands.
            for layer in list(obj.data.uv_layers):
                obj.data.uv_layers.remove(layer)
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.mode_set(mode="EDIT")
            bpy.ops.mesh.select_all(action="SELECT")
            bpy.ops.uv.smart_project(island_margin=.008)
            bpy.ops.object.mode_set(mode="OBJECT")
            obj.select_set(False)

    (OUTPUT / "ash_sleeves.luau").write_text(
        "return {version = 2, sections = {\n" + "\n".join(rows) + "\n}}\n", encoding="utf-8")
    (REVIEW / "fitting.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(REVIEW / "AshSleeves.blend"))


if __name__ == "__main__":
    main()
