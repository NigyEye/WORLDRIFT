"""Separate the Lotus costume panels and author their waist pivots in Blender."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector


def mean(points):
    return sum(points, Vector()) / len(points)


def bounds(objects):
    points = [obj.matrix_world @ vertex.co for obj in objects for vertex in obj.data.vertices]
    return (Vector(tuple(min(point[i] for point in points) for i in range(3))),
            Vector(tuple(max(point[i] for point in points) for i in range(3))))


def joint(section, location):
    pivot = bpy.data.objects.new("Joint_" + section, None)
    pivot.location = location
    pivot["export_joint"] = section
    bpy.context.collection.objects.link(pivot)


output = Path(sys.argv[sys.argv.index("--") + 1])
objects = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
panels = [obj for obj in objects if obj.name.startswith("Body__Split overskirt")]
assert len(panels) == 10, "Expected the ten panels of the Lotus costume"
body_min, body_max = bounds([obj for obj in objects if obj.get("rig") == "Body"])
body_width, _, body_height = body_max - body_min
body_center = (body_min + body_max) * .5
low, high = bounds(objects)
scale = 6.3 / (high.z - low.z)
arm_spacing = min(1.2, max(.61, body_width * .43 * scale)) / scale
for side, sign in (("R", -1), ("L", 1)):
    joint("Arm" + side, body_center + Vector((sign * arm_spacing, 0, body_height * .34)))

anchors = {}
centers = {
    panel: [mean([vertex.co for vertex in list(panel.data.vertices)[i:i + 12]]) for i in range(0, 36, 12)]
    for panel in panels
}
for panel in panels:
    vertices = panel.data.vertices
    assert len(vertices) == 36
    # The source has three ordered cross-sections, with the waist at the top.
    rings = [list(vertices)[i:i + 12] for i in range(0, 36, 12)]
    anchor = mean([panel.matrix_world @ vertex.co for vertex in rings[-1]])
    center = centers[panel][1]
    side = "R" if center.x < 0 else "L"
    depth = "Front" if center.y <= 0 else "Back"
    section = "Skirt" + depth + side
    anchors.setdefault(section, []).append(anchor)
    panel["rig"] = section
    panel.name = section + "__" + panel.name.split("__", 1)[1]
    mesh = panel.data
    fabric = mesh.materials[0].diffuse_color
    color = mesh.color_attributes.new(name="Silk", type="FLOAT_COLOR", domain="POINT")
    mesh.color_attributes.active_color = color
    # Follow the ellipse at the waist, with clearance along the neighbouring cut.
    angle = math.atan2(center.y / .35, center.x / (.56 * .89))
    tangent = Vector((-.56 * .89 * math.sin(angle), .35 * math.cos(angle), 0)).normalized()
    radial = Vector((tangent.y, -tangent.x, 0))
    for row, ring in enumerate(rings):
        middle = centers[panel][row]
        nearest = min((middle.xy - points[row].xy).length for other, points in centers.items() if other != panel)
        half_width = nearest * (.30, .47, .44)[row]
        thickness = (.016, .029, .028)[row]
        for column, vertex in enumerate(ring):
            phase = column * math.tau / 12
            vertex.co = middle + tangent * (half_width * math.sin(phase)) + radial * (thickness * math.cos(phase))
            vertex.co.z += .012 * math.sin(phase)
            shade = .86 + .18 * math.cos(phase) ** 2 + .03 * row
            color.data[vertex.index].color = tuple(min(1, channel * shade) for channel in fabric[:3]) + (1,)
    # New ring tangent/radial basis preserves consistently outward-facing faces.
    mesh.update()

assert len(anchors) == 4, anchors
for section, points in anchors.items():
    joint(section, mean(points))

# Small stagger at the attached ends keeps neighbouring ornament caps from
# drawing on the same plane. It preserves the authored flower silhouettes.
for prefix, offset in (("ArmL__Lotus bloom", .009), ("Head__Hair blossom", .0075),
                       ("Body__Lotus collar", .006)):
    petals = sorted((obj for obj in objects if obj.name.startswith(prefix)), key=lambda obj: obj.name)
    for index, obj in enumerate(petals):
        rise = (index - (len(petals) - 1) / 2) * offset
        for vertex in obj.data.vertices:
            vertex.co.z += rise
        obj.data.update()

bpy.context.preferences.filepaths.save_version = 0
output.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=str(output.resolve()), compress=True)
