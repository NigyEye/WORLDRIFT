"""Build one packed, staged <=10k-triangle Mountainside candidate from its LOD3 mesh."""

import hashlib
import json
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "assets/environment/river_kit/cliffs/mountainside"
SOURCE = SOURCE_DIR / "mountainside_1k.blend"
OUT = SOURCE_DIR / "lod_candidate"
BLEND = OUT / "Mountainside_LOD.blend"
GLB = OUT / "Mountainside_LOD.glb"
REVIEW = OUT / "Review.png"
MANIFEST = OUT / "manifest.json"
TARGET_TRIANGLES = 10000


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def triangle_count(mesh):
    return sum(len(face.vertices) - 2 for face in mesh.polygons)


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def load_source_mesh():
    with bpy.data.libraries.load(str(SOURCE), link=False) as (src, dst):
        dst.objects = ["mountainside_LOD3"]
    source_obj = dst.objects[0]
    if source_obj is None or source_obj.type != "MESH":
        raise RuntimeError("Expected Mountainside LOD3 mesh")
    mesh = source_obj.data.copy()
    bpy.data.objects.remove(source_obj, do_unlink=True)
    obj = bpy.data.objects.new("Mountainside_LOD10K_Staged", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def make_packed_pbr(obj):
    material = bpy.data.materials.new("Mountainside_1K_PBR_Packed")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    bsdf = nodes.get("Principled BSDF")

    def texture(label, filename, non_color=False):
        image = bpy.data.images.load(str(SOURCE_DIR / filename), check_existing=True)
        if non_color:
            image.colorspace_settings.name = "Non-Color"
        node = nodes.new("ShaderNodeTexImage")
        node.name = label
        node.label = label
        node.image = image
        return node, image

    diffuse, diffuse_image = texture("Diffuse 1K", "mountainside_diff_1k.jpg")
    normal, normal_image = texture("Normal GL 1K", "mountainside_nor_gl_1k.jpg", True)
    rough, rough_image = texture("Roughness 1K", "mountainside_rough_1k.jpg", True)
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.48
    links.new(diffuse.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(rough.outputs["Color"], bsdf.inputs["Roughness"])
    links.new(normal.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    obj.data.materials.clear()
    obj.data.materials.append(material)
    # Pack only images referenced by this staged material; source files stay untouched.
    for image in (diffuse_image, normal_image, rough_image):
        image.pack()
    return material, [diffuse_image, normal_image, rough_image]


def decimate(obj):
    before = triangle_count(obj.data)
    modifier = obj.modifiers.new("LOD10K_Decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = min(0.50, (TARGET_TRIANGLES - 150) / before)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    obj.select_set(False)
    after = triangle_count(obj.data)
    if after > TARGET_TRIANGLES:
        raise RuntimeError("Candidate over budget: %d > %d" % (after, TARGET_TRIANGLES))
    return before, after


def add_review_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = str(REVIEW)
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.view_settings.exposure = 0.65
    world = bpy.data.worlds.new("Mountainside review world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.004, 0.012, 0.028, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.32
    scene.world = world
    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, -0.21))
    floor = bpy.context.object
    floor.name = "ReviewFloor_not_exported"
    floor_mat = bpy.data.materials.new("ReviewFloorMat")
    floor_mat.diffuse_color = (0.013, 0.020, 0.032, 1)
    floor.data.materials.append(floor_mat)

    def area(location, energy, size, color):
        bpy.ops.object.light_add(type="AREA", location=location)
        light = bpy.context.object
        light.data.energy = energy
        light.data.shape = "DISK"
        light.data.size = size
        light.data.color = color
        light.rotation_euler = (Vector((0, 0.5, 5.0)) - light.location).to_track_quat("-Z", "Y").to_euler()

    area((-13, -17, 22), 2400, 18, (0.45, 0.58, 1.0))
    area((14, -8, 13), 1400, 12, (1.0, 0.34, 0.14))
    bpy.ops.object.light_add(type="SUN", location=(0, 0, 30))
    bpy.context.object.data.energy = 1.3
    bpy.context.object.data.color = (0.5, 0.62, 1.0)
    bpy.ops.object.camera_add(location=(16, -25, 14))
    camera = bpy.context.object
    camera.data.lens = 56
    camera.rotation_euler = (Vector((0, 0.3, 5.0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = camera
    bpy.ops.render.render(write_still=True)


def export_glb(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(GLB), export_format="GLB", use_selection=True)


def bounds(mesh):
    mins = [min(vertex.co[i] for vertex in mesh.vertices) for i in range(3)]
    maxs = [max(vertex.co[i] for vertex in mesh.vertices) for i in range(3)]
    return [round(maxs[i] - mins[i], 5) for i in range(3)]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    before_hash = sha256(SOURCE)
    reset_scene()
    mountain = load_source_mesh()
    source_triangles, candidate_triangles = decimate(mountain)
    uv_before = len(mountain.data.uv_layers)
    material, images = make_packed_pbr(mountain)
    if uv_before == 0:
        raise RuntimeError("Candidate lacks UVs")
    add_review_render()
    export_glb(mountain)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND))
    after_hash = sha256(SOURCE)
    manifest = {
        "status": "STAGED_LOD_CANDIDATE_REVIEW_REQUIRED",
        "production_changed": False,
        "source": str(SOURCE),
        "source_sha256_before": before_hash,
        "source_sha256_after": after_hash,
        "source_preserved": before_hash == after_hash,
        "source_mesh": "mountainside_LOD3",
        "source_triangles": source_triangles,
        "candidate_mesh": mountain.name,
        "candidate_triangles": candidate_triangles,
        "triangle_budget": TARGET_TRIANGLES,
        "uv_layer_count": len(mountain.data.uv_layers),
        "uv_preserved": len(mountain.data.uv_layers) > 0,
        "pbr_material": material.name,
        "packed_pbr_images": [{"name": image.name, "packed": image.packed_file is not None, "size": list(image.size)} for image in images],
        "orientation": "X width, Y depth, Z up; composition must use uniform scale only.",
        "bounds_xyz": bounds(mountain.data),
        "files": {"blend": str(BLEND), "glb": str(GLB), "review": str(REVIEW)},
        "next_gate": "staged composition and silhouette review at uniform 6–9x only; no Studio import approved."
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
