"""Create a review-only Sakura root candidate without touching the source blend.

The edit is deliberately narrow: only the outer radial excess of Trunk vertices
within 0.8 Blender units above its lowest point is eased inward.  UV layers,
materials, topology, and every vertex above that band are retained verbatim.
Run with Blender in background mode; the file is saved to root_candidate, never
back over Sakura.blend.
"""

from __future__ import annotations

import json
import hashlib
import math
import struct
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets" / "environment" / "user_sakura_v2" / "root_candidate"
OUT_BLEND = OUT_DIR / "RootCandidate.blend"
OUT_RENDER = OUT_DIR / "RootCandidate.png"
OUT_REPORT = OUT_DIR / "RootCandidate.json"

# Audit-driven edit limits in the source mesh's local coordinates (Z is up).
ROOT_BAND_HEIGHT = 0.8
CORE_RADIUS = 0.65
OUTER_FALLOFF_START = 0.74
LOWER_ROOT_EXCESS_SCALE = 0.58


def smoothstep(value: float) -> float:
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def look_at(obj: bpy.types.Object, point: Vector) -> None:
    obj.rotation_euler = (point - obj.location).to_track_quat("-Z", "Y").to_euler()


def digest_uvs(mesh: bpy.types.Mesh) -> str:
    payload = bytearray()
    for layer in mesh.uv_layers:
        payload.extend(layer.name.encode("utf-8"))
        payload.append(0)
        for item in layer.data:
            payload.extend(struct.pack("<2f", item.uv.x, item.uv.y))
    return hashlib.sha256(payload).hexdigest()


def digest_faces(mesh: bpy.types.Mesh) -> str:
    payload = bytearray()
    for polygon in mesh.polygons:
        payload.extend(struct.pack("<I", len(polygon.vertices)))
        for vertex_index in polygon.vertices:
            payload.extend(struct.pack("<I", vertex_index))
    return hashlib.sha256(payload).hexdigest()


def dampen_outer_roots(trunk: bpy.types.Object) -> dict[str, float | int | bool]:
    mesh = trunk.data
    z_bottom = min(vertex.co.z for vertex in mesh.vertices)
    z_top = max(vertex.co.z for vertex in mesh.vertices)
    before_positions = [vertex.co.copy() for vertex in mesh.vertices]
    immutable_upper = [
        index for index, point in enumerate(before_positions)
        if point.z >= z_bottom + ROOT_BAND_HEIGHT
    ]
    max_radius_before = max(math.hypot(vertex.co.x, vertex.co.y) for vertex in mesh.vertices)
    changed = 0

    for vertex in mesh.vertices:
        local_height = vertex.co.z - z_bottom
        if local_height >= ROOT_BAND_HEIGHT:
            continue
        radius = math.hypot(vertex.co.x, vertex.co.y)
        if radius <= OUTER_FALLOFF_START:
            continue

        # Full strength at the soil line; exactly zero at z_bottom + 0.8.
        vertical_weight = 1.0 - smoothstep(local_height / ROOT_BAND_HEIGHT)
        outer_weight = smoothstep(
            (radius - OUTER_FALLOFF_START) / (max_radius_before - OUTER_FALLOFF_START)
        )
        weight = vertical_weight * outer_weight
        if weight <= 0.0:
            continue

        # Keep the compact trunk core, only shorten the protruding root excess.
        target_radius = CORE_RADIUS + (radius - CORE_RADIUS) * LOWER_ROOT_EXCESS_SCALE
        new_radius = radius + (target_radius - radius) * weight
        ratio = new_radius / radius
        vertex.co.x *= ratio
        vertex.co.y *= ratio
        changed += 1

    mesh.update()
    max_radius_after = max(math.hypot(vertex.co.x, vertex.co.y) for vertex in mesh.vertices)
    displacements = [(vertex.co - before_positions[index]).length for index, vertex in enumerate(mesh.vertices)]
    max_displacement = max(displacements, default=0.0)
    upper_unchanged = all(displacements[index] == 0.0 for index in immutable_upper)
    return {
        "vertices_changed": changed,
        "z_bottom": z_bottom,
        "z_top": z_top,
        "max_radius_before": max_radius_before,
        "max_radius_after": max_radius_after,
        "max_displacement": max_displacement,
        "upper_vertices_checked": len(immutable_upper),
        "upper_zone_unchanged": upper_unchanged,
    }


def make_review_render(trunk: bpy.types.Object, z_bottom: float) -> None:
    scene = bpy.context.scene
    for obj in scene.objects:
        obj.hide_render = obj != trunk

    review = bpy.data.collections.get("ROOT_CANDIDATE_REVIEW")
    if review is None:
        review = bpy.data.collections.new("ROOT_CANDIDATE_REVIEW")
        scene.collection.children.link(review)

    # A matte floor makes the modified root silhouette readable without
    # changing the imported tree's own material assignments.
    bpy.ops.mesh.primitive_plane_add(size=16, location=(0, 0, z_bottom - 0.015))
    floor = bpy.context.object
    floor.name = "RootCandidate_Floor"
    for collection in list(floor.users_collection):
        collection.objects.unlink(floor)
    review.objects.link(floor)
    floor.hide_render = False
    floor_material = bpy.data.materials.new("RootCandidate_Floor_Matte")
    floor_material.diffuse_color = (0.035, 0.043, 0.04, 1.0)
    floor_material.use_nodes = True
    principled = floor_material.node_tree.nodes.get("Principled BSDF")
    principled.inputs["Base Color"].default_value = (0.025, 0.034, 0.03, 1.0)
    principled.inputs["Roughness"].default_value = 0.92
    floor.data.materials.append(floor_material)

    def area(name: str, location: tuple[float, float, float], energy: float, color: tuple[float, float, float], size: float) -> None:
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.color = color
        data.shape = "DISK"
        data.size = size
        lamp = bpy.data.objects.new(name, data)
        review.objects.link(lamp)
        lamp.location = location
        look_at(lamp, Vector((0, 0, z_bottom + 0.48)))

    # Bright neutral review lighting: this is a geometry approval render, not
    # a moody beauty shot, so every root seam must remain visible.
    area("RootCandidate_Key", (4.1, -4.8, z_bottom + 4.0), 1500.0, (1.0, 0.81, 0.68), 3.8)
    area("RootCandidate_Fill", (-4.4, -1.2, z_bottom + 2.2), 1050.0, (0.68, 0.8, 1.0), 4.4)
    area("RootCandidate_Rim", (0.6, 4.0, z_bottom + 3.3), 1200.0, (1.0, 0.68, 0.75), 3.1)

    camera_data = bpy.data.cameras.new("RootCandidate_Camera")
    camera_data.lens = 63
    camera = bpy.data.objects.new("RootCandidate_Camera", camera_data)
    review.objects.link(camera)
    camera.location = (4.9, -6.2, z_bottom + 2.65)
    look_at(camera, Vector((0, 0, z_bottom + 0.67)))
    scene.camera = camera

    # Blender 5.2 still exposes the Eevee Next renderer as BLENDER_EEVEE.
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 1200
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT_RENDER)
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("RootCandidate_World")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    if background:
        background.inputs["Color"].default_value = (0.035, 0.045, 0.07, 1.0)
        background.inputs["Strength"].default_value = 0.3
    scene.view_settings.look = "AgX - Medium High Contrast"
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    bpy.ops.render.render(write_still=True)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    trunk = bpy.data.objects.get("Trunk")
    if trunk is None or trunk.type != "MESH":
        raise RuntimeError("Sakura.blend must contain mesh object named Trunk")
    if len(trunk.data.uv_layers) == 0:
        raise RuntimeError("refusing to make candidate: Trunk has no UV layer")
    material_names = [material.name if material else None for material in trunk.data.materials]
    integrity_before = {
        "vertex_count": len(trunk.data.vertices),
        "face_count": len(trunk.data.polygons),
        "uv_hash": digest_uvs(trunk.data),
        "face_hash": digest_faces(trunk.data),
        "material_names": material_names,
    }
    stats = dampen_outer_roots(trunk)
    integrity_after = {
        "vertex_count": len(trunk.data.vertices),
        "face_count": len(trunk.data.polygons),
        "uv_hash": digest_uvs(trunk.data),
        "face_hash": digest_faces(trunk.data),
        "material_names": [material.name if material else None for material in trunk.data.materials],
    }
    if integrity_before != integrity_after or not stats["upper_zone_unchanged"]:
        raise RuntimeError("candidate validation failed: non-position data or upper zone changed")
    make_review_render(trunk, float(stats["z_bottom"]))
    stats.update(
        source_object="Trunk",
        uv_layers=len(trunk.data.uv_layers),
        material_slots=material_names,
        integrity_before=integrity_before,
        integrity_after=integrity_after,
        root_band_height=ROOT_BAND_HEIGHT,
        lower_root_excess_scale=LOWER_ROOT_EXCESS_SCALE,
        status="rejected_after_visual_review",
        review_notes=[
            "Rejected: radial damping leaves the flat spoke silhouette visible.",
            "Rejected: the central white gap/discontinuity is still visible.",
            "Rejected: roots still read as detached from the lower trunk.",
            "Do not use as a production replacement.",
            "Next art path: rebuild continuous buttress roots and remesh the lower trunk while transferring UVs, or source a separate Meshy base.",
        ],
    )
    OUT_REPORT.write_text(json.dumps(stats, indent=2), encoding="utf-8")
    print("ROOT_CANDIDATE", json.dumps(stats, sort_keys=True))


if __name__ == "__main__":
    main()
