"""Create a non-production <=15k-triangle cliff candidate from Poly Haven LOD3.

The official source remains read-only. This script writes only an independently staged
LOD candidate with its own relinked local 1K PBR material.
"""

import hashlib
import json
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "assets/environment/river_kit/cliffs/coastal_cliff_01"
SOURCE_BLEND = SOURCE_DIR / "coastal_cliff_01_1k.blend"
OUT = SOURCE_DIR / "lod_candidate"
OUT_BLEND = OUT / "CoastalCliff_LOD.blend"
OUT_GLB = OUT / "CoastalCliff_LOD.glb"
OUT_REVIEW = OUT / "Review.png"
OUT_MANIFEST = OUT / "manifest.json"


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def load_lod3():
    with bpy.data.libraries.load(str(SOURCE_BLEND), link=False) as (from_data, to_data):
        to_data.objects = ["coastal_cliff_01_LOD3"]
    loaded = to_data.objects[0]
    if loaded is None or loaded.type != "MESH":
        raise RuntimeError("coastal_cliff_01_LOD3 did not load")
    mesh = loaded.data.copy()
    source_triangles = sum(len(face.vertices) - 2 for face in mesh.polygons)
    bpy.data.objects.remove(loaded, do_unlink=True)
    obj = bpy.data.objects.new("CoastalCliff_LOD15K_Staged", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj, source_triangles


def image_node(material, name, file_name, non_color=False):
    image = bpy.data.images.load(str(SOURCE_DIR / file_name), check_existing=True)
    if non_color:
        image.colorspace_settings.name = "Non-Color"
    node = material.node_tree.nodes.new("ShaderNodeTexImage")
    node.name = name
    node.label = name
    node.image = image
    return node


def assign_pbr_material(obj):
    material = bpy.data.materials.new("CoastalCliff_1K_PBR_Staged")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    principled = nodes.get("Principled BSDF")
    diffuse = image_node(material, "Diffuse 1K", "coastal_cliff_01_diff_1k.jpg")
    normal = image_node(material, "Normal GL 1K", "coastal_cliff_01_nor_gl_1k.jpg", non_color=True)
    roughness = image_node(material, "Roughness 1K", "coastal_cliff_01_rough_1k.jpg", non_color=True)
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.55
    links.new(diffuse.outputs["Color"], principled.inputs["Base Color"])
    links.new(roughness.outputs["Color"], principled.inputs["Roughness"])
    links.new(normal.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], principled.inputs["Normal"])
    obj.data.materials.clear()
    obj.data.materials.append(material)
    return material


def decimate_to_budget(obj, budget=15000):
    original_triangles = sum(len(face.vertices) - 2 for face in obj.data.polygons)
    modifier = obj.modifiers.new("LOD15K_Decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = min(0.245, (budget - 200) / original_triangles)
    modifier.use_symmetry = False
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.select_set(False)
    triangles = sum(len(face.vertices) - 2 for face in obj.data.polygons)
    if triangles > budget:
        raise RuntimeError("Decimation missed budget: %d > %d" % (triangles, budget))
    return original_triangles, triangles


def add_floor_and_lighting():
    floor_mat = bpy.data.materials.new("Review floor")
    floor_mat.diffuse_color = (0.016, 0.022, 0.032, 1.0)
    bpy.ops.mesh.primitive_plane_add(size=220, location=(0, 0, -0.66))
    floor = bpy.context.object
    floor.name = "ReviewFloor_not_exported"
    floor.data.materials.append(floor_mat)

    def area(location, energy, size, color):
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        light.data.color = color
        light.rotation_euler = (Vector((0, 0, 4.4)) - light.location).to_track_quat("-Z", "Y").to_euler()

    area((-24, -28, 34), 2600, 25, (0.52, 0.66, 1.0))
    area((30, -15, 18), 1700, 18, (1.0, 0.44, 0.18))
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 50))
    bpy.context.object.data.energy = 1.5
    bpy.context.object.data.color = (0.48, 0.58, 1.0)


def render_review():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(OUT_REVIEW)
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.8
    world = bpy.data.worlds.new("ReviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.006, 0.012, 0.028, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.25
    scene.world = world
    bpy.ops.object.camera_add(location=(57, -76, 35))
    camera = bpy.context.object
    camera.name = "ReviewCamera_not_exported"
    camera.data.lens = 54
    camera.rotation_euler = (Vector((0, 0.0, 4.0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    bpy.ops.render.render(write_still=True)


def export_candidate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(OUT_GLB), export_format="GLB", use_selection=True)


def dimensions(obj):
    corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    minimum = [min(corner[i] for corner in corners) for i in range(3)]
    maximum = [max(corner[i] for corner in corners) for i in range(3)]
    return [round(maximum[i] - minimum[i], 5) for i in range(3)]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    source_hash_before = sha256(SOURCE_BLEND)
    clear_scene()
    cliff, source_triangles = load_lod3()
    uv_layers_before = len(cliff.data.uv_layers)
    material = assign_pbr_material(cliff)
    _, triangle_count = decimate_to_budget(cliff)
    uv_layers_after = len(cliff.data.uv_layers)
    if uv_layers_after == 0:
        raise RuntimeError("UVs were lost during candidate build")
    add_floor_and_lighting()
    render_review()
    export_candidate(cliff)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT_BLEND))
    source_hash_after = sha256(SOURCE_BLEND)
    texture_files = ["coastal_cliff_01_diff_1k.jpg", "coastal_cliff_01_nor_gl_1k.jpg", "coastal_cliff_01_rough_1k.jpg"]
    manifest = {
        "status": "STAGED_LOD_CANDIDATE_REVIEW_REQUIRED",
        "production_changed": False,
        "source_blend": str(SOURCE_BLEND),
        "source_sha256_before": source_hash_before,
        "source_sha256_after": source_hash_after,
        "source_preserved": source_hash_before == source_hash_after,
        "source_object": "coastal_cliff_01_LOD3",
        "source_triangles": source_triangles,
        "candidate_object": cliff.name,
        "candidate_triangles": triangle_count,
        "triangle_budget": 15000,
        "uv_layers_before": uv_layers_before,
        "uv_layers_after": uv_layers_after,
        "uv_preserved": uv_layers_after > 0,
        "orientation": "X cliff-face width; Y depth; Z up",
        "bounds_xyz": dimensions(cliff),
        "material": material.name,
        "pbr_textures": {name: {"path": str(SOURCE_DIR / name), "exists": (SOURCE_DIR / name).is_file()} for name in texture_files},
        "files": {"blend": str(OUT_BLEND), "glb": str(OUT_GLB), "review": str(OUT_REVIEW)},
        "license": "CC0; see ../SOURCES.md",
        "next_gate": "Visual, texture-link, silhouette and Roblox import review before any composition or production use."
    }
    OUT_MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
