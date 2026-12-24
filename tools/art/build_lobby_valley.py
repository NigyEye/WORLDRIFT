"""Build separate cliffs, terraces and route stones in Blender (background)."""
import json
import math
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.noise import noise


destination, geometry = map(Path, sys.argv[sys.argv.index("--") + 1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(7235)
palette = [(69, 86, 91), (90, 108, 118), (119, 136, 141), (87, 105, 72),
           (118, 137, 91), (132, 142, 103), (136, 143, 150), (160, 158, 145)]
materials = []
for i, rgb in enumerate(palette):
    material = bpy.data.materials.new(("Basalt", "Slate", "Shale", "Moss", "Fern Green", "Grass", "Path Slate", "Path Worn")[i])
    material.diffuse_color = (*[c/255 for c in rgb], 1)
    materials.append(material)

sections = {}
ground_data = []
placements = []


def rock(section, name, x, z, sx, sz, summit, depth, yaw, sides=40, path=False):
    points, faces, face_materials = [], [], []
    seed = rng.uniform(0, 70)
    angle = math.radians(yaw)
    # Irregular layered profiles, with narrower rock at the buried bottom.
    rings = ((.75, 1), (1, .84), (.96, .61), (.98, .51), (.91, .23), (.75, .06), (.40, -.037))
    for radius, down in rings:
        for i in range(sides):
            a = math.tau * i / sides
            flutes = .073*math.sin(a*9+seed) + .035*math.sin(a*17+seed*.67)
            outline = 1 + .12*math.sin(a*3+seed) + .072*math.sin(a*5+seed*.45) + flutes
            u, v = math.cos(a)*radius*outline*sx, math.sin(a)*radius*outline*sz
            xx, zz = x + u*math.cos(angle)-v*math.sin(angle), z + u*math.sin(angle)+v*math.cos(angle)
            ripple = noise(Vector((xx*.075, zz*.075, seed)))
            yy = summit - depth*down + ripple*min(depth*.15, 5) + min(4, depth*.14)*math.sin(a*3+seed)*radius
            points.append((xx, -zz, yy))
    for ring in range(len(rings)-1):
        for i in range(sides):
            j = (i+1) % sides
            a, b = ring*sides+i, ring*sides+j
            c, d = a+sides, b+sides
            faces.extend(((a, c, d), (a, d, b)))
            choice = noise(Vector((i*.24, ring*.4, seed)))
            material = (6 if ring < 5 else 7) if path else ((3 + (choice > .09) + (choice > .31)) if ring >= 4 else (int(ring == 2) + (choice > .26)))
            face_materials.extend((material, material))
    top = len(points)
    points.append((x, -z, summit + depth*.045))
    bottom = len(points)
    points.append((x, -z, summit - depth))
    start = (len(rings)-1)*sides
    for i in range(sides):
        j = (i+1)%sides
        faces.extend(((start+i, top, start+j), (i, j, bottom)))
        face_materials.extend((7 if path else 4, 6 if path else 0))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    if section not in sections:
        collection = bpy.data.collections.new(section)
        bpy.context.scene.collection.children.link(collection)
        sections[section] = collection
    sections[section].objects.link(obj)
    for material in materials:
        mesh.materials.append(material)
    for polygon, material in zip(mesh.polygons, face_materials, strict=True):
        polygon.material_index = material
        polygon.use_smooth = True
    if not path:
        ground_data.append((points, faces))
    low = min(point[2] for point in points)
    high = max(point[2] for point in points)
    placements.append([x, z, (low+high)*.5, sx*2, high-low, sz*2, yaw, 7 if path else 4])


# Overlapping cliff faces arranged along the river rather than across the water.
# Each tuple sets the center, lateral spans, top elevation, depth and yaw.
east = [(22,-11,46,43,2,38,-20), (24,24,55,39,-3,30,-15), (41,-55,68,39,-1,42,7),
        (33,-103,53,45,-2,35,12), (43,-151,69,57,7,45,-5), (68,-192,86,49,17,53,12),
        (137,-106,76,60,13,53,-3), (140,-183,77,67,28,66,8), (169,-235,92,72,37,80,18),
        (8,-237,69,66,25,57,-8), (84,-265,95,61,57,105,12)]
west = [(-132,26,25,53,-7,29,-18),(-113,-18,32,40,-4,37,-17),(-107,-63,48,41,2,46,-12),
        (-97,-105,51,47,3,49,12),(-123,-141,50,53,12,55,1),(-130,-177,60,46,18,61,-13),
        (-152,-221,88,63,34,80,-6),(-225,-174,86,88,24,71,-18),(-213,-250,100,70,49,94,16),
        (-89,-249,54,58,33,64,8)]
for name, layout in (("West Terraces", west), ("East Terraces", east)):
    for i, spec in enumerate(layout, 1):
        rock(name, f"{name} {i:02}", *spec)

river = [(-104,47),(-81,15),(-63,-21),(-48,-52),(-39,-70),(-27,-92),
         (-32,-116),(-56,-140),(-60,-168),(-39,-200),(-21,-232)]
for i, (a, b) in enumerate(zip(river, river[1:]), 1):
    x, z = ((a[j]+b[j])*.5 for j in range(2))
    dx, dz = b[0]-a[0], b[1]-a[1]
    length = math.hypot(dx, dz)
    nx, nz = -dz/length, dx/length
    yaw = math.degrees(math.atan2(nz, nx))
    for sign, section in ((1, "East Terraces"), (-1, "West Terraces")):
        offset = 23 + rng.uniform(-2, 3)
        rock(section, f"River Ledge {i:02} {sign:+}", x+sign*nx*offset, z+sign*nz*offset,
             16+rng.uniform(-2, 3), length*.64+3, -9+rng.uniform(-.5, 1.8), 18, yaw, sides=20)
    rock("River Bed", f"Channel Foundation {i:02}", x, z, 17, length*.65+3, -15.7, 11, yaw, sides=20)

vertices, faces = [], []
for points, triangles in ground_data:
    faces.extend(tuple(len(vertices)+index for index in face) for face in triangles)
    vertices.extend(points)
bvh = BVHTree.FromPolygons(vertices, faces, all_triangles=True)
route = [(-13,34),(-9,28),(-3,22),(3,16),(7,10),(10,4),(12,-3),(14,-9),(15,-15)]
for i, (x, z) in enumerate(route, 1):
    hit, _, _, _ = bvh.ray_cast(Vector((x,-z,90)), Vector((0,0,-1)), 165)
    if hit is None:
        raise ValueError(f"Path stone {i} has no footing")
    rock("Sakura Path", f"Path Stone {i:02}", x, z, rng.uniform(2.4,3.7), rng.uniform(1.8,2.6),
         hit.z+.23, .75, rng.uniform(-24,24), sides=16, path=True)

ground, _, _, _ = bvh.ray_cast(Vector((19,17,90)), Vector((0,0,-1)), 165)
assert ground is not None
marker = bpy.data.objects.new("Sakura Root", None)
marker.location = ground
bpy.context.scene.collection.objects.link(marker)
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.region_3d.view_location = (0, 95, 0)
            area.spaces.active.region_3d.view_distance = 290
            area.spaces.active.shading.color_type = "MATERIAL"
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(destination.resolve()))

output = {}
for name, collection in sections.items():
    vertices, faces = [], []
    for obj in collection.objects:
        offset = len(vertices)
        vertices.extend((v.co.x, v.co.z, -v.co.y) for v in obj.data.vertices)
        faces.extend([*(offset+i for i in polygon.vertices), polygon.material_index] for polygon in obj.data.polygons)
    output[name.replace(" ", "")] = {"vertices": vertices, "faces": faces}
geometry.write_text(json.dumps({"sections": output, "palette": palette, "placements": placements}), encoding="utf-8")
