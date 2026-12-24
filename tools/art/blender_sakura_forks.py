"""Fuse the trunk, major boughs and roots into one surface in Blender."""
import json
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform


source, destination = map(Path, sys.argv[sys.argv.index("--") + 1:])
data = json.loads(source.read_text(encoding="utf-8"))
vertices = [Vector(v) for v in data["vertices"]]
faces = data["faces"]
original = BVHTree.FromPolygons(vertices, faces, all_triangles=True)

mesh = bpy.data.meshes.new("Sakura Bark")
mesh.from_pydata(vertices, [], faces)
mesh.update()
tree = bpy.data.objects.new("Sakura Bark", mesh)
bpy.context.collection.objects.link(tree)
bpy.context.view_layer.objects.active = tree
tree.select_set(True)
mesh.remesh_voxel_size = .067
mesh.use_remesh_preserve_volume = True
bpy.ops.object.voxel_remesh()

mesh = bmesh.new()
mesh.from_mesh(tree.data)
remaining = set(mesh.verts)
components = []
while remaining:
    first = remaining.pop()
    component = [first]
    for vertex in component:
        for edge in vertex.link_edges:
            neighbor = edge.other_vert(vertex)
            if neighbor in remaining:
                remaining.remove(neighbor)
                component.append(neighbor)
    components.append(component)
largest = max(components, key=len)
bmesh.ops.delete(mesh, geom=[v for group in components if group is not largest for v in group], context="VERTS")
assert all(edge.is_manifold for edge in mesh.edges), "bark shell is open"
mesh.to_mesh(tree.data)
mesh.free()

smooth = tree.modifiers.new("Soften branch forks", "SMOOTH")
smooth.factor = .72
smooth.iterations = 7
bpy.ops.object.modifier_apply(modifier=smooth.name)
tree.data.calc_loop_triangles()
decimate = tree.modifiers.new("Sakura runtime triangle budget", "DECIMATE")
decimate.ratio = min(1, 5000 / len(tree.data.loop_triangles))
bpy.ops.object.modifier_apply(modifier=decimate.name)
triangulate = tree.modifiers.new("Triangulate bark", "TRIANGULATE")
bpy.ops.object.modifier_apply(modifier=triangulate.name)
tree.data.calc_loop_triangles()

# Project UVs onto the closest source surface per triangle. Projecting all
# corners from a single source face avoids interpolating across a bark seam.
output_vertices = [list(v.co) for v in tree.data.vertices]
output_faces, output_uvs = [], []
for triangle in tree.data.loop_triangles:
    coordinates = [tree.data.vertices[i].co for i in triangle.vertices]
    centroid = sum(coordinates, Vector()) / 3
    _, _, index, _ = original.find_nearest(centroid)
    source_points = [vertices[i] for i in faces[index]]
    uv = [Vector((u, v, 0)) for u, v in data["uvs"][index]]
    coords = [barycentric_transform(p, *source_points, *uv) for p in coordinates]
    output_faces.append(list(triangle.vertices))
    output_uvs.append([[max(0, min(1, v.x)), max(0, v.y)] for v in coords])

destination.write_text(json.dumps({"vertices": output_vertices, "faces": output_faces,
                                  "uvs": output_uvs}), encoding="utf-8")

if data.get("blend_output"):
    for obj in list(bpy.data.objects):
        if obj != tree:
            bpy.data.objects.remove(obj, do_unlink=True)
    materials = {}
    for name, color in data["palette"].items():
        material = bpy.data.materials.new(name)
        material.diffuse_color = (*color, 1)
        materials[name] = material
    bark = materials["Bark"]
    bark.use_nodes = True
    photo = bark.node_tree.nodes.new("ShaderNodeTexImage")
    photo.image = bpy.data.images.load(data["bark_texture"])
    photo.image.pack()
    shader = bark.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .83
    bark.node_tree.links.new(photo.outputs["Color"], shader.inputs["Base Color"])
    tree.data.materials.append(bark)
    uv_layer = tree.data.uv_layers.new(name="Bark")
    for face, uvs in zip(tree.data.polygons, output_uvs, strict=True):
        face.use_smooth = True
        for loop, uv in zip(face.loop_indices, uvs, strict=True):
            uv_layer.data[loop].uv = uv
    for name, section in data["crowns"].items():
        crown = bpy.data.meshes.new(name)
        crown.from_pydata(section["vertices"], [], [face[1:] for face in section["faces"]])
        crown.update()
        crown_object = bpy.data.objects.new(name, crown)
        bpy.context.collection.objects.link(crown_object)
        for material in materials.values():
            crown.materials.append(material)
        crown_uv = crown.uv_layers.new(name="Bark")
        for polygon, face in zip(crown.polygons, section["faces"], strict=True):
            polygon.material_index = list(materials).index(face[0])
            polygon.use_smooth = face[0] != "Bark"
            if face[0] == "Bark":
                for loop, uv in zip(polygon.loop_indices, section["uvs"][str(polygon.index)], strict=True):
                    crown_uv.data[loop].uv = uv
    # The authoring coordinates are Y-up. Use Blender's standard Z-up workspace.
    for obj in bpy.context.scene.objects:
        obj.rotation_euler.x = 1.5707963267948966
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                area.spaces.active.region_3d.view_location = (0, 0, 8)
                area.spaces.active.region_3d.view_distance = 29
                area.spaces.active.shading.color_type = "MATERIAL"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=data["blend_output"])
