"""Author a staged, modular Ash Hunter bracer for R15 review.

This does not replace a production asset.  It intentionally uses no Meshy geometry:
the rejected preview is only a style-language reference for dark plates and bevels.
Run with Blender background mode; output remains under assets/meshy/.../bracer_authored.
"""

import json
import math
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/meshy/ash_equipment/bracer_authored"
BLEND_PATH = OUT / "Bracer.blend"
GLB_PATH = OUT / "Bracer.glb"
REVIEW_PATH = OUT / "Review.png"
MANIFEST_PATH = OUT / "manifest.json"

# Blender coordinates: Roblox X/Y/Z => Blender X/Z/Y.  Thus R15 vertical Y is Blender Z.
FOREARM = (0.59, 0.62, 0.66)  # width X, depth Y, vertical Z
CLEARANCE = 0.03
TARGET_HEIGHT = 0.50
PLATE_THICKNESS = 0.035


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def new_material(name, color, metallic, roughness):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material


def apply_finish(obj, bevel=0.008):
    if bevel <= 0:
        return
    bevel_mod = obj.modifiers.new("Armor edge radius", "BEVEL")
    bevel_mod.width = bevel
    bevel_mod.segments = 2
    bevel_mod.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=bevel_mod.name)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    weighted = obj.modifiers.new("Weighted bevel normals", "WEIGHTED_NORMAL")
    weighted.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=weighted.name)
    obj.select_set(False)


def make_plate(name, z_bottom, z_top, half_width, front_y, material):
    """Closed dorsal shield: flat clearance face inside, subtly crowned outer face."""
    # 3 x 2 front grid (edge, crown, edge), then matching inner clearance face.
    xs = (-half_width, 0.0, half_width)
    front_ys = (front_y + 0.010, front_y, front_y + 0.010)
    inner_y = -FOREARM[1] * 0.5 - CLEARANCE
    vertices = []
    for z in (z_bottom, z_top):
        for x, y in zip(xs, front_ys):
            vertices.append((x, y, z))
    for z in (z_bottom, z_top):
        for x in xs:
            vertices.append((x, inner_y, z))
    faces = [
        (0, 1, 4, 3), (1, 2, 5, 4),            # outer, slight crown
        (6, 9, 10, 7), (7, 10, 11, 8),          # inner clearance face
        (0, 6, 7, 1), (1, 7, 8, 2),             # lower edge
        (3, 4, 10, 9), (4, 5, 11, 10),          # upper edge
        (0, 3, 9, 6), (2, 8, 11, 5),            # folded side ends
    ]
    mesh = bpy.data.meshes.new(name + "_Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    apply_finish(obj)
    return obj


def cube_object(name, dimensions, location, material, bevel=0.006):
    bpy.ops.mesh.primitive_cube_add(location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    apply_finish(obj, bevel)
    return obj


def rivet(name, location, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = (0.016, 0.010, 0.016)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def build_bracer():
    charcoal = new_material("Armor_CharcoalSteel", (0.028, 0.038, 0.052), 0.82, 0.32)
    leather = new_material("Armor_DarkBrownLeather", (0.090, 0.028, 0.012), 0.0, 0.61)
    copper = new_material("Armor_MutedCopper", (0.36, 0.095, 0.018), 0.72, 0.35)

    # Each shield is a separate object. They overlap by .02-.03 Z, lower plate foremost.
    plate_specs = [
        ("Armor_Plate_Lower", -0.250, -0.065, 0.274, -0.385),
        ("Armor_Plate_Middle", -0.090, 0.115, 0.282, -0.394),
        ("Armor_Plate_Upper", 0.090, 0.250, 0.266, -0.383),
    ]
    plates = []
    for name, low, high, width, front_y in plate_specs:
        plate = make_plate(name, low, high, width, front_y, charcoal)
        plates.append(plate)
        rivet("Armor_Rivet_%s_L" % name.rsplit("_", 1)[-1], (-width * 0.70, front_y - 0.006, (low + high) * 0.5), copper)
        rivet("Armor_Rivet_%s_R" % name.rsplit("_", 1)[-1], (width * 0.70, front_y - 0.006, (low + high) * 0.5), copper)

    # Two independent back straps: not a torus, no full cuff/wrap.
    for index, z in enumerate((-0.120, 0.132), start=1):
        strap = cube_object("Armor_BackStrap_%d" % index, (0.678, 0.028, 0.040), (0.0, FOREARM[1] * 0.5 + CLEARANCE + 0.014, z), leather, 0.006)
        # Complete each leather strap around the arm, rather than leaving a
        # detached strip behind it. Inner faces keep the same .03 clearance.
        cube_object("Armor_StrapFront_%d" % index, (.678,.028,.040), (0,-.354,z), leather, .006)
        for side in (-1,1):
            cube_object("Armor_StrapSide_%d_%s" % (index,side), (.028,.708,.040), (side*.339,0,z), leather,.006)
        buckle = cube_object("Armor_Buckle_%d" % index, (0.070, 0.018, 0.052), (0.0, FOREARM[1] * 0.5 + CLEARANCE + 0.030, z), copper, 0.004)

    return plates


def review_materials():
    grey = new_material("Review_DeepGreyForearm", (0.055, 0.070, 0.095), 0.05, 0.70)
    floor = new_material("Review_DarkFloor", (0.009, 0.014, 0.026), 0.0, 0.9)
    red = new_material("Review_JointGap", (0.72, 0.035, 0.025), 0.12, 0.40)
    label = new_material("Review_Label", (0.60, 0.72, 0.90), 0.0, 0.7)
    return grey, floor, red, label


def add_reference_box(name, x_offset, material, rotation=0.0):
    obj = cube_object(name, FOREARM, (x_offset, 0, 0), material, 0.012)
    obj.rotation_euler[2] = rotation
    return obj


def add_gap_guides(x_offset, material, rotation=0.0):
    for z in (-TARGET_HEIGHT * 0.5, TARGET_HEIGHT * 0.5):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.41, minor_radius=0.007, major_segments=40, minor_segments=8, location=(x_offset, 0, z))
        ring = bpy.context.object
        ring.name = "Review_joint_gap"
        ring.rotation_euler[2] = rotation
        ring.data.materials.append(material)


def duplicate_armor_for_review(x_offset, z_rotation):
    for obj in [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Armor_")]:
        duplicate = obj.copy()
        duplicate.data = obj.data.copy()
        duplicate.name = "ReviewSide_" + obj.name
        bpy.context.collection.objects.link(duplicate)
        duplicate.location.x += x_offset
        duplicate.rotation_euler[2] = z_rotation


def add_label(text, location, material):
    bpy.ops.object.text_add(location=location, rotation=(math.radians(73), 0, 0))
    obj = bpy.context.object
    obj.name = "Review_label"
    obj.data.body = text
    obj.data.align_x = "CENTER"
    obj.data.size = 0.115
    obj.data.extrude = 0.002
    obj.data.materials.append(material)


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_area(location, energy, size, color):
    bpy.ops.object.light_add(type="AREA", location=location)
    obj = bpy.context.object
    obj.data.energy = energy
    obj.data.shape = "DISK"
    obj.data.size = size
    obj.data.color = color
    look_at(obj, (0.65, 0, 0))


def create_review_scene():
    grey, floor_mat, red, labels = review_materials()
    add_reference_box("Review_Forearm_Front", 0.0, grey)
    add_gap_guides(0.0, red)
    duplicate_armor_for_review(1.33, math.radians(180))
    add_reference_box("Review_Forearm_Back", 1.33, grey, math.radians(180))
    add_gap_guides(1.33, red, math.radians(180))
    cube_object("Review_Floor", (4.2, 3.0, 0.040), (0.67, 0, -0.55), floor_mat, 0.0)
    add_label("FRONT 3/4 — THREE SEPARATE PLATES", (0, -0.64, -0.49), labels)
    add_label("BACK 3/4 — TWO STRAPS", (1.33, -0.64, -0.49), labels)
    add_area((-1.6, -2.2, 2.4), 780, 3.2, (0.27, 0.43, 1.0))
    add_area((2.8, -1.1, 1.4), 610, 2.4, (1.0, 0.22, 0.09))
    add_area((0.70, 2.0, 2.1), 480, 2.0, (0.36, 0.18, 1.0))
    bpy.ops.object.camera_add(location=(3.1, -4.4, 2.25))
    camera = bpy.context.object
    camera.name = "Review_camera"
    camera.data.lens = 57
    look_at(camera, (0.66, 0, -0.04))
    bpy.context.scene.camera = camera
    world = bpy.data.worlds.new("Review_Night") if bpy.context.scene.world is None else bpy.context.scene.world
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.003, 0.007, 0.02, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.18


def export_armor():
    bpy.ops.object.select_all(action="DESELECT")
    export_objects = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("Armor_")]
    for obj in export_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = export_objects[0]
    bpy.ops.export_scene.gltf(filepath=str(GLB_PATH), export_format="GLB", use_selection=True)
    return export_objects


def scene_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(REVIEW_PATH)
    scene.render.film_transparent = False
    bpy.ops.render.render(write_still=True)


def object_triangles(obj):
    return sum(len(poly.vertices) - 2 for poly in obj.data.polygons)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    clear_scene()
    plates = build_bracer()
    create_review_scene()
    armor = export_armor()
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    scene_render()
    manifest = {
        "status": "STAGED_AUTHORED_REVIEW_REQUIRED",
        "production_changed": False,
        "meshy_geometry_used": False,
        "rejected_preview_role": "style-language reference only; its mesh was not imported or deformed",
        "target_forearm_blender_xyz": list(FOREARM),
        "coordinate_note": "Blender Z is Roblox vertical Y for this staged fit.",
        "target_height": TARGET_HEIGHT,
        "end_joint_gaps": (FOREARM[2] - TARGET_HEIGHT) / 2,
        "inner_clearance": CLEARANCE,
        "inner_clearance_box": [FOREARM[0] + 2 * CLEARANCE, FOREARM[1] + 2 * CLEARANCE],
        "plate_names": [plate.name for plate in plates],
        "separate_plate_object_count": len(plates),
        "back_strap_names": ["Armor_BackStrap_1", "Armor_BackStrap_2"],
        "armor_export_object_names": [obj.name for obj in armor],
        "armor_triangle_total": sum(object_triangles(obj) for obj in armor),
        "triangle_budget": 4000,
        "files": {"blend": str(BLEND_PATH), "glb": str(GLB_PATH), "review": str(REVIEW_PATH)},
        "materials": ["constant charcoal metal", "constant dark brown leather", "constant muted copper"],
        "review_required": ["plate readability", "R15 motion clearance", "night readability", "Roblox import fit"]
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
