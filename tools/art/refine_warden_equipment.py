"""Split the Warden equipment from his armour and build shield attachments."""
import math
import sys
from pathlib import Path

import bpy


def mesh(name, rig, vertices, faces, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj["rig"] = rig
    data.materials.append(material)
    return obj


def strap(name, x, z, width, radius_x, radius_y, material):
    vertices, faces = [], []
    count = 20
    for i in range(count):
        angle = math.tau * i / count
        # The front of the band meets the inner plate. The rear bows away from it.
        center_y = radius_y - .239
        for thickness, edge in ((0, -1), (.018, -1), (.018, 1), (0, 1)):
            vertices.append((x + (radius_x + thickness) * math.cos(angle),
                             center_y + (radius_y + thickness) * math.sin(angle),
                             z + edge * width / 2))
    for i in range(count):
        for a in range(4):
            b = (a + 1) % 4
            start, end = 4 * i, 4 * ((i + 1) % count)
            faces.append((start + a, end + a, end + b, start + b))
    obj = mesh(name, "WardenShield", vertices, faces, material)
    for polygon in obj.data.polygons:
        polygon.use_smooth = polygon.index % 2 == 1
    obj.data.validate()
    return obj


def rear_rivet(name, x, y, z, material):
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=.037, depth=.044,
                                       location=(x, y, z), rotation=(math.pi / 2, 0, 0))
    obj = bpy.context.object
    obj.name = name
    obj["rig"] = "WardenShield"
    obj.data.materials.append(material)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bevel = obj.modifiers.new("Rounded brass head", "BEVEL")
    bevel.width = .008
    bevel.segments = 2
    return obj


shield_prefixes = (
    "Bastion shield", "Enamelled shield inset", "Brass gate insignia", "Gate spine",
)
hammer_prefixes = ("War hammer ash handle", "Hammer side plate", "Hammer striking face")
for obj in bpy.context.scene.objects:
    if obj.type != "MESH":
        continue
    rig = obj.get("rig")
    is_rivet = obj.name.startswith("Hex-head rivet")
    if rig == "ArmL":
        if obj.name.startswith(shield_prefixes) or (
            is_rivet and max((obj.matrix_world @ v.co).y for v in obj.data.vertices) < -.39
        ):
            obj["rig"] = "WardenShield"
    elif rig == "ArmR":
        if obj.name.startswith(hammer_prefixes) or (
            is_rivet and max((obj.matrix_world @ v.co).z for v in obj.data.vertices) < 1
        ):
            obj["rig"] = "WardenHammer"


leather = bpy.data.materials.new("Saddle leather")
leather.diffuse_color = (.105, .055, .029, 1)
brass = bpy.data.materials["Patinated brass"]
for index, (x, z, width, rx, ry) in enumerate((
    (.91, 1.64, .094, .231, .208),
    (.86, 2.08, .123, .274, .232),
), 1):
    panel = strap(f"Shield rear strap {index}", x, z, width, rx, ry, leather)
    color = panel.data.color_attributes.new(name="Wear", type="FLOAT_COLOR", domain="POINT")
    panel.data.color_attributes.active_color = color
    for vertex in panel.data.vertices:
        tint = .91 + .1 * math.sin(vertex.co.x * 17 + vertex.co.y * 13)
        color.data[vertex.index].color = tuple(v * tint for v in leather.diffuse_color[:3]) + (1,)
    for side in (-1, 1):
        rear_rivet(f"Shield strap {index} anchor {side}", x + side * .107, -.225, z + width * .45, brass)

output = Path(sys.argv[sys.argv.index("--") + 1])
output.parent.mkdir(parents=True, exist_ok=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(output.resolve()), compress=True)
