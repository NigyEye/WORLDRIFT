"""Build rigid fingered gauntlets for the Duelist's two hand sockets."""

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import ROOT, export_piece, keep_main_shell

OUT = ROOT / "qa/build/storm_gauntlets"
REVIEW = ROOT / "assets/meshy/storm_duelist/wardrobe/StormGauntlets.blend"


def oval(center, radius):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, location=center)
    obj = bpy.context.object
    obj.scale = radius
    return obj


def link(start, end, width):
    start, end = Vector(start), Vector(end)
    segment = end - start
    obj = oval((start + end) / 2, (width, width * .88, segment.length / 2 + width * .55))
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = segment.to_track_quat("Z", "Y")
    return obj


def glove(side):
    # Build in the socket's local frame. Roblox X is mirrored when exported.
    left = side == "Left"
    pieces = [oval((0, .015, .068), (.205, .128, .215)),
              oval((0, .013, .233), (.157, .125, .105))]
    for i, x in enumerate((-.151, -.049, .053, .145)):
        length = (.163, .195, .183, .143)[i]
        start = (x, .04, -.043)
        if left:
            knuckle = (x * 1.07, .008, -.130)
            end = (x * 1.02, -.076, -.130 - length * .56)
        else:
            knuckle = (x, -.082, -.120)
            end = (x * .91, -.173, -.086 - length * .17)
        pieces.extend((link(start, knuckle, .061), link(knuckle, end, .057)))
    thumb_base = (.144, -.025, .097)
    thumb_joint = (.221, -.078, .015)
    thumb_end = (.157, -.142, -.075 if left else -.105)
    pieces.extend((link(thumb_base, thumb_joint, .081), link(thumb_joint, thumb_end, .073)))
    bpy.ops.object.select_all(action="DESELECT")
    for part in pieces:
        part.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    obj.name = side + "Hand"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    shell = obj.modifiers.new("Seal glove seams", "REMESH")
    shell.mode = "VOXEL"
    shell.voxel_size = .009
    bpy.ops.object.modifier_apply(modifier=shell.name)
    simplify = obj.modifiers.new("Combat geometry", "DECIMATE")
    simplify.ratio = min(1, 1200 / sum(len(p.vertices) - 2 for p in obj.data.polygons))
    simplify.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=simplify.name)
    keep_main_shell(obj.data)
    layer = obj.data.color_attributes.new(name="BootColor", type="BYTE_COLOR", domain="POINT")
    for point in obj.data.vertices:
        x, y, z = point.co
        # Slate plating over midnight leather, with a warmer cuff seam.
        plate = max(0, min(1, (y - .045) / .09)) * max(0, min(1, (z + .12) / .05))
        cuff = max(0, 1 - abs(z - .187) / .020)
        grain = 2 * math.sin(35 * x + 23 * y + 11 * z)
        rgb = (31 + 32 * plate + 27 * cuff, 37 + 39 * plate + 15 * cuff, 52 + 55 * plate + 6 * cuff)
        layer.data[point.index].color_srgb = tuple((channel + grain) / 255 for channel in rgb) + (1,)
    obj.data.color_attributes.active_color = layer
    for face in obj.data.polygons:
        face.use_smooth = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=.008)
    bpy.ops.object.mode_set(mode="OBJECT")
    center = Vector((1.30 if left else -1.30, 0, -.36))
    for point in obj.data.vertices:
        point.co += center
    return obj, Vector((-center.x, center.z, center.y))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    material = bpy.data.materials.new("Storm leather and steel")
    material.use_nodes = True
    color = material.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "BootColor"
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .7
    material.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    rows = []
    for side in ("Left", "Right"):
        obj, socket = glove(side)
        obj.data.materials.append(material)
        entries, _ = export_piece(obj, OUT, "storm_gauntlets", socket)
        rows.extend(entries)
    (OUT / "storm_gauntlets.luau").write_text(
        "return {version = 2, sections = {\n" + "\n".join(rows) + "\n}}\n", encoding="utf-8")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(REVIEW))


if __name__ == "__main__":
    main()
