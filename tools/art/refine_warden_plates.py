"""Refine the convex armor plates in the Warden's editable Blender scene."""
from math import cos, radians, sin, tau
from pathlib import Path
import sys

import bmesh
import bpy


RING_SIZE = 10
CURVED_PLATES = (
    "Keel breastplate", "Layered pauldron", "Bevelled greave", "Tapered gauntlet",
    "Armoured sabaton",
)
STEEL = {
    "Blue steel": (57, 69, 79),
    "Burnished steel": (106, 115, 121),
}


def srgb_to_linear(channel):
    channel /= 255
    return ((channel + .055) / 1.055) ** 2.4 if channel > .04045 else channel / 12.92


def refine_plate(obj):
    old_mesh = obj.data
    rows = len(old_mesh.vertices) // RING_SIZE
    assert len(old_mesh.vertices) == rows * RING_SIZE and rows >= 3, obj.name
    sides = 24
    points = []
    for row in range(rows):
        ring = list(old_mesh.vertices[row * RING_SIZE:(row + 1) * RING_SIZE])
        center_x = sum(v.co.x for v in ring) / RING_SIZE
        center_y = sum(v.co.y for v in ring) / RING_SIZE
        radius_x = ring[0].co.x - center_x
        radius_y = max((v.co.y - center_y) / sin(i * tau / RING_SIZE)
                       for i, v in enumerate(ring) if sin(i * tau / RING_SIZE) > .3)
        assert abs(radius_x) > .01 and radius_y > .01, obj.name
        assert all(abs(v.co.z - ring[0].co.z) < 1e-5 for v in ring), obj.name
        # Leave clearance over the underlying sleeve.
        clearance = 1.04 if obj.name.startswith("Tapered gauntlet") else 1.0
        points.extend((center_x + radius_x * clearance * cos(i * tau / sides),
                       center_y + radius_y * clearance * sin(i * tau / sides), ring[0].co.z)
                      for i in range(sides))

    faces = [tuple(reversed(range(sides)))]
    for row in range(rows - 1):
        for i in range(sides):
            a, b = row * sides + i, row * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces.append(tuple(range((rows - 1) * sides, rows * sides)))
    mesh = bpy.data.meshes.new(old_mesh.name + " curved")
    mesh.from_pydata(points, [], faces)
    mesh.update()
    mesh.materials.append(old_mesh.materials[0])
    obj.data = mesh

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for face in bm.faces:
        face.smooth = len(face.verts) == 4
    bm.to_mesh(mesh)
    bm.free()

    bevel = obj.modifiers.get("Rolled edges")
    bevel.limit_method = "ANGLE"
    bevel.angle_limit = radians(28)
    bevel.width = .012
    bevel.segments = 2
    bevel.harden_normals = True


def recolor_steel(obj):
    layer = obj.data.color_attributes.active_color
    if not layer:
        return
    for sample in layer.data:
        tint = tuple(round(v * 255) for v in sample.color_srgb[:3])
        r, g, b = tint
        if not (78 <= r < g < b and b - g <= 12):
            continue
        if g - r >= 20:
            original, finish = (101, 126, 134), STEEL["Blue steel"]
        else:
            original, finish = (142, 159, 161), STEEL["Burnished steel"]
        adjusted = tuple(round(new + .75 * (old - ref)) / 255
                         for old, ref, new in zip(tint, original, finish))
        sample.color_srgb = (*adjusted, sample.color_srgb[3])


def main():
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or obj.get("rig") == "Head":
            continue
        if obj.name.split(".")[0] in CURVED_PLATES:
            refine_plate(obj)
        else:
            if obj.name == "Raised breastplate rib":
                obj.location.y -= .014
            recolor_steel(obj)
    for name, tint in STEEL.items():
        surface = bpy.data.materials[name]
        rgba = tuple(srgb_to_linear(channel) for channel in tint) + (1,)
        surface.diffuse_color = rgba
        surface.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = rgba

    bpy.ops.wm.save_as_mainfile(filepath=str(Path(sys.argv[sys.argv.index("--") + 1]).resolve()), compress=True)


if __name__ == "__main__":
    main()
