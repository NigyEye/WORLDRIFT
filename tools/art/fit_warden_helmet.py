"""Fit the Warden's sculpted visor to the existing arena head joint."""

import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fit_ash_boots import ROOT, base_color, bound, cut, finish_piece
from export_meshy_armor import encode

SOURCE = ROOT / "assets/meshy/iron_warden/game_mesh/model.glb"
REVIEW = ROOT / "assets/heroes/studies/WardenVisor.blend"
OUTPUT = ROOT / "qa/build/warden_helmet"


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")
    lining = bpy.data.materials.new("Warden visor lining")
    lining.use_nodes = True
    lining.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (.035, .043, .048, 1)
    donor = bmesh.new()
    donor.from_mesh(source.data)
    donor.transform(source.matrix_world)
    cut(donor, 2, .694, -1)
    cut(donor, 0, -.145, -1)
    cut(donor, 0, .145, 1)
    bmesh.ops.delete(donor, geom=[v for v in donor.verts if not v.link_faces], context="VERTS")
    bmesh.ops.remove_doubles(donor, verts=list(donor.verts), dist=1e-5)
    low, high = bound([v.co for v in donor.verts])
    center = (low + high) / 2
    span = high - low
    for vertex in donor.verts:
        x, y, z = (offset / size for offset, size in zip(vertex.co - center, span))
        vertex.co = Vector((x * 1.18, -.055 + y * 1.24, 2.56 + z * 1.24))
    shell = finish_piece(donor, source, "Head", [base_color(source.data.materials[0]), base_color(lining)],
                         lining=lining.name, voxel_size=.012, triangle_limit=1950)
    bpy.data.objects.remove(source, do_unlink=True)

    mesh = shell.data
    mesh.calc_loop_triangles()
    color = mesh.color_attributes["BootColor"]
    faces = []
    for triangle in mesh.loop_triangles:
        corners = []
        for index in triangle.loops:
            vertex = mesh.vertices[mesh.loops[index].vertex_index]
            x, y, z = vertex.co
            nx, ny, nz = mesh.corner_normals[index].vector
            rgb = tuple(round(v * 255) for v in color.data[vertex.index].color_srgb[:3])
            corners.append(((-x, z, y), (-nx, nz, ny), rgb))
        faces.append(corners)
    buffers = encode(faces, (0, 0, 0), 2, False)
    assert len(buffers) == 1
    (OUTPUT / "iron_warden_Head0.luau").write_text(f'return "{buffers[0]}"\n', encoding="utf-8")

    material = bpy.data.materials.new("Baked blackened steel")
    material.use_nodes = True
    attributes = material.node_tree.nodes.new("ShaderNodeVertexColor")
    attributes.layer_name = color.name
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .64
    material.node_tree.links.new(attributes.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.clear()
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.material_index = 0
    for layer in list(mesh.uv_layers):
        mesh.uv_layers.remove(layer)
    shell.select_set(True)
    bpy.context.view_layer.objects.active = shell
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(island_margin=.008)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(REVIEW))


if __name__ == "__main__":
    main()
