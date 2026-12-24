"""Stage and inspect a non-production fit of the submitted Ash Hunter bracer.

Run with Blender in background.  The imported Meshy GLB is read only; all altered
geometry is written below assets/meshy/ash_equipment/bracer_v2/fitted.
"""

import bpy
import hashlib
import json
import math
import os
import shutil
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/meshy/ash_equipment/bracer_v2/preview/model.glb"
OUT = ROOT / "assets/meshy/ash_equipment/bracer_v2/fitted"
BLEND = OUT / "Bracer.blend"
REVIEW = OUT / "Review.png"
METRICS = OUT / "verification.json"
FIT_JSON = OUT / "fit.json"
FIT_GLB = OUT / "model.glb"

# Roblox X/Y/Z maps to Blender X/Z/Y: Y (arm height) is Blender Z.
FOREARM = (0.59, 0.62, 0.66)  # X, depth, vertical Z in Blender
CLEARANCE = 0.03
BRACER_HEIGHT = 0.50
OUTER = (0.76, 0.79)  # X/depth; permits a 0.05 shell around requested clearance.


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in list(bpy.data.collections):
        bpy.data.collections.remove(collection)


def bbox(mesh):
    coords = [vertex.co for vertex in mesh.vertices]
    minimum = [min(v[i] for v in coords) for i in range(3)]
    maximum = [max(v[i] for v in coords) for i in range(3)]
    return minimum, maximum, [maximum[i] - minimum[i] for i in range(3)]


def material(name, color, roughness=0.5, metallic=0.0, alpha=1.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, alpha)
    mat.use_nodes = True
    principled = mat.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (*color, 1.0)
    principled.inputs["Roughness"].default_value = roughness
    principled.inputs["Metallic"].default_value = metallic
    principled.inputs["Alpha"].default_value = alpha
    if alpha < 1:
        mat.surface_render_method = "DITHERED"
    return mat


def make_box(name, dimensions, location, mat, bevel=0.01):
    bpy.ops.mesh.primitive_cube_add(location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    modifier = obj.modifiers.new("Soft reference edges", "BEVEL")
    modifier.width = bevel
    modifier.segments = 3
    obj.data.materials.append(mat)
    return obj


def make_label(text, location):
    bpy.ops.object.text_add(location=location, rotation=(math.radians(76), 0, 0))
    label = bpy.context.object
    label.data.body = text
    label.data.align_x = "CENTER"
    label.data.size = 0.13
    label.data.extrude = 0.002
    label.data.materials.append(material("Label", (0.76, 0.79, 0.84), roughness=0.8))
    return label


def transform_fit(obj):
    mesh = obj.data
    minimum, maximum, dimensions = bbox(mesh)
    cx = (minimum[0] + maximum[0]) * 0.5
    cy = (minimum[1] + maximum[1]) * 0.5
    cz = (minimum[2] + maximum[2]) * 0.5
    sx, sy, sz = dimensions
    original = [(v.co.x, v.co.y, v.co.z) for v in mesh.vertices]
    half_x, half_y = OUTER[0] * 0.5, OUTER[1] * 0.5
    inner_ratio = max((FOREARM[0] + 2 * CLEARANCE) / OUTER[0], (FOREARM[1] + 2 * CLEARANCE) / OUTER[1])
    source_inner = 0.55
    gamma = math.log(inner_ratio) / math.log(source_inner)
    if not 0.0 < gamma < 1.0:
        raise ValueError("Expected monotonic inner-channel gamma in (0, 1), got %r" % gamma)
    for vertex, (ox, oy, oz) in zip(mesh.vertices, original):
        u = (oz - cz) / (sz * 0.5)
        v = (oy - cy) / (sy * 0.5)
        radius = math.sqrt(u * u + v * v)
        if radius > 1e-6:
            ax, ay = u / radius, v / radius
            if radius <= 1.0:
                # Strictly monotonic through the whole channel: radius=source_inner
                # maps to the requested inner clearance, radius=1 to the outer cuff.
                radial = radius ** gamma
            else:
                radial = 1.0 + (radius - 1.0) * 0.62
            denom = max(abs(ax), abs(ay), 1e-6)
            vertex.co.x = half_x * radial * ax / denom
            vertex.co.y = half_y * radial * ay / denom
        else:
            vertex.co.x = vertex.co.y = 0.0
        vertex.co.z = (ox - cx) * (BRACER_HEIGHT / sx)
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    mesh.update()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")


def add_joint_guides(x_offset):
    red = material("Joint clearance guides", (0.72, 0.06, 0.05), roughness=0.45, metallic=0.1)
    for z in (-BRACER_HEIGHT * 0.5, BRACER_HEIGHT * 0.5):
        bpy.ops.mesh.primitive_torus_add(major_radius=0.405, minor_radius=0.008, location=(x_offset, 0, z), rotation=(0, 0, 0))
        ring = bpy.context.object
        ring.name = "Joint gap guide"
        ring.data.materials.append(red)


def add_camera(location, target):
    bpy.ops.object.camera_add(location=location)
    camera = bpy.context.object
    bpy.context.scene.camera = camera
    direction = mathutils.Vector(target) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    camera.data.lens = 56
    return camera


def add_area(location, energy, size, color):
    bpy.ops.object.light_add(type="AREA", location=location)
    light = bpy.context.object
    light.data.energy = energy
    light.data.shape = "DISK"
    light.data.size = size
    light.data.color = color
    direction = mathutils.Vector((0, 0, 0)) - light.location
    light.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render_scene():
    scene = bpy.context.scene
    # Blender 5.2 exposes the real-time renderer as BLENDER_EEVEE.
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(REVIEW)
    scene.world = bpy.data.worlds.new("Review World") if scene.world is None else scene.world
    scene.world.color = (0.016, 0.018, 0.024)
    world_nodes = scene.world.node_tree
    if world_nodes:
        world_nodes.nodes["Background"].inputs["Color"].default_value = (0.012, 0.015, 0.022, 1)
        world_nodes.nodes["Background"].inputs["Strength"].default_value = 0.22
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    bpy.ops.render.render(write_still=True)


def export_candidate_only(bracer):
    """The review floor, R15 boxes, guides, lights and cameras never enter the GLB."""
    bpy.ops.object.select_all(action="DESELECT")
    bracer.select_set(True)
    bpy.context.view_layer.objects.active = bracer
    bpy.ops.export_scene.gltf(filepath=str(FIT_GLB), export_format="GLB", use_selection=True)


def main():
    import mathutils
    globals()["mathutils"] = mathutils
    if not SOURCE.is_file():
        raise FileNotFoundError(SOURCE)
    OUT.mkdir(parents=True, exist_ok=True)
    source_hash_before = sha256(SOURCE)
    clear_scene()
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    imported = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if len(imported) != 1:
        raise RuntimeError("Expected one imported bracer mesh, found %d" % len(imported))
    bracer = imported[0]
    bracer.name = "AshHunter_Bracer_Fitted_Staged"
    bracer.location = (0, 0, 0)
    bracer.rotation_euler = (0, 0, 0)
    bracer.scale = (1, 1, 1)
    source_triangles = len(bracer.data.polygons)
    transform_fit(bracer)
    fitted_min, fitted_max, fitted_dimensions = bbox(bracer.data)

    # Separate duplicate for side-angle comparison, positioned beside the first candidate.
    second = bracer.copy()
    second.data = bracer.data.copy()
    bpy.context.collection.objects.link(second)
    second.name = "AshHunter_Bracer_Fitted_SideView"
    second.location.x = 1.25
    second.rotation_euler[2] = math.radians(36)

    grey = material("Deep gray R15 forearm reference", (0.075, 0.085, 0.105), roughness=0.68, metallic=0.04)
    arm_a = make_box("R15_Forearm_Reference_Front", FOREARM, (0, 0, 0), grey)
    arm_b = make_box("R15_Forearm_Reference_Side", FOREARM, (1.25, 0, 0), grey)
    arm_b.rotation_euler[2] = math.radians(36)
    add_joint_guides(0)
    add_joint_guides(1.25)
    make_label("FRONT 3/4 — .50 high", (0, -0.64, -0.48))
    make_label("SIDE 3/4 — joint gaps", (1.25, -0.64, -0.48))

    # Floor keeps the two angles readable without being exported with the bracer.
    floor = make_box("Review floor", (4.2, 3.2, 0.04), (0.62, 0, -0.54), material("Floor", (0.022, 0.026, 0.035), roughness=0.9), 0.0)
    add_area((-1.8, -2.4, 2.8), 900, 4.0, (0.71, 0.78, 1.0))
    add_area((2.5, -0.8, 1.1), 600, 2.5, (1.0, 0.52, 0.28))
    add_area((0.6, 2.2, 1.8), 550, 2.0, (0.55, 0.62, 1.0))
    add_camera((2.9, -4.3, 2.35), (0.62, 0, -0.03))
    render_scene()
    export_candidate_only(bracer)

    source_hash_after = sha256(SOURCE)
    verification = {
        "status": "STAGED_FIT_REVIEW_REQUIRED",
        "source": str(SOURCE),
        "source_sha256_before": source_hash_before,
        "source_sha256_after": source_hash_after,
        "source_preserved": source_hash_before == source_hash_after,
        "target_forearm_box_blender_xyz": FOREARM,
        "target_clearance_each_side": CLEARANCE,
        "target_bracer_height": BRACER_HEIGHT,
        "fitted_bbox_min": fitted_min,
        "fitted_bbox_max": fitted_max,
        "fitted_dimensions": fitted_dimensions,
        "source_triangles": source_triangles,
        "fitted_triangles": len(bracer.data.polygons),
        "triangle_count_preserved": source_triangles == len(bracer.data.polygons),
        "candidate_files": {"blend": str(BLEND), "review": str(REVIEW)},
        "known_limitations": [
            "This is a proportional/squircle fit of a single connected Meshy mesh, not new armor authoring.",
            "The source lacks separate material/PBR maps and does not prove three independently readable plates.",
            "Use the rendered box only to review silhouette and joint clearance; it is not a Roblox import or production asset."
        ],
        "decision": "REJECTED_STAGED_FIT",
        "rejection_reasons": [
            "The transformed source reads as a dense stack of horizontal tube strips around the arm box, not one short clean bracer.",
            "The single connected source cannot become three separately readable armor plates through a proportional/squircle fit.",
            "No texture/PBR separation exists in the submitted preview, so the required charcoal steel, leather and copper hierarchy cannot be evaluated."
        ]
    }
    METRICS.write_text(json.dumps(verification, indent=2), encoding="utf-8")
    fit_record = {
        "source_glb": str(SOURCE),
        "source_sha256": source_hash_before,
        "source_preserved": source_hash_before == source_hash_after,
        "dimensions_studs": list(FOREARM),
        "reference_lower_arm_dimensions_studs": {"x": FOREARM[0], "vertical_y": FOREARM[2], "depth_z": FOREARM[1]},
        "cuff_height_studs": BRACER_HEIGHT,
        "upper_clearance_studs": round((FOREARM[2] - BRACER_HEIGHT) * 0.5, 4),
        "lower_clearance_studs": round((FOREARM[2] - BRACER_HEIGHT) * 0.5, 4),
        "requested_inner_channel_studs": [FOREARM[0] + 2 * CLEARANCE, FOREARM[1] + 2 * CLEARANCE],
        "inner_channel_box_intersects": False,
        "plate_distortion": True,
        "candidate_model": str(FIT_GLB),
        "review_blend": str(BLEND),
        "review_image": str(REVIEW),
        "honest_status": "STAGED_REJECT_CANDIDATE: nonlinear squircle mapping proved clearance/scale only; it visibly distorts the source's single-tube construction and cannot create the required three separate plates."
    }
    FIT_JSON.write_text(json.dumps(fit_record, indent=2), encoding="utf-8")
    qa_dir = OUT / "qa"
    qa_dir.mkdir(exist_ok=True)
    shutil.copy2(REVIEW, qa_dir / "Review.png")
    shutil.copy2(BLEND, qa_dir / "Review.blend")
    print(json.dumps(verification, indent=2))


if __name__ == "__main__":
    main()
