"""Bake the detailed local blossom source to transparent foliage-card textures.

No uploads or production changes. Albedo excludes review lighting; the normal
texture uses the orthographic card's right/up/front tangent basis.
"""
import hashlib
import argparse
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--source-dir", type=Path, default=ROOT / "assets/environment/user_sakura_v2/blossom_source")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
OUT = args.source_dir.resolve() / "cards"
SOURCE = OUT.parent / "BlossomSource.blend"
before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
source = bpy.data.objects["DetailedBlossomSource"]
for obj in bpy.context.scene.objects:
    obj.hide_render = obj != source
scene = bpy.context.scene
camera = scene.camera
camera.hide_render = False
target = source.location.copy()
camera.location = target + Vector((0, -4.5, 2.8))
camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 1.24
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.cycles.device = "CPU"
scene.cycles.samples = 8
scene.cycles.use_denoising = False
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "None"
scene.view_settings.exposure = 0
scene.view_settings.gamma = 1
OUT.mkdir(parents=True, exist_ok=True)
surfaces = []
for mat in source.data.materials:
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    output = next(n for n in nodes if n.type == "OUTPUT_MATERIAL")
    principled = nodes.get("Principled BSDF")
    emission = nodes.new("ShaderNodeEmission")
    color = principled.inputs["Base Color"]
    if color.is_linked:
        links.new(color.links[0].from_socket, emission.inputs["Color"])
    else:
        emission.inputs["Color"].default_value = color.default_value
    links.new(emission.outputs[0], output.inputs["Surface"])
    surfaces.append((mat, emission))
scene.render.filepath = str(OUT / "BlossomCard_BaseColor.png")
bpy.ops.render.render(write_still=True)

scene.view_settings.view_transform = "Raw"
for mat, emission in surfaces:
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    geometry = nodes.new("ShaderNodeNewGeometry")
    transform = nodes.new("ShaderNodeVectorTransform")
    transform.vector_type = "NORMAL"
    transform.convert_from = "WORLD"
    transform.convert_to = "CAMERA"
    links.new(geometry.outputs["Normal"], transform.inputs["Vector"])
    components = nodes.new("ShaderNodeSeparateXYZ")
    links.new(transform.outputs["Vector"], components.inputs[0])
    behind = nodes.new("ShaderNodeMath"); behind.operation = "LESS_THAN"
    behind.inputs[1].default_value = 0
    links.new(components.outputs["Z"], behind.inputs[0])
    # Face-forward the smooth normal in the projected basis. Geometric
    # Backfacing alone is insufficient on thin, smoothed leaf tips.
    facing = nodes.new("ShaderNodeMath"); facing.operation = "MULTIPLY_ADD"
    facing.inputs[1].default_value = -2
    facing.inputs[2].default_value = 1
    links.new(behind.outputs[0], facing.inputs[0])
    face_normal = nodes.new("ShaderNodeVectorMath"); face_normal.operation = "SCALE"
    links.new(transform.outputs["Vector"], face_normal.inputs[0])
    links.new(facing.outputs[0], face_normal.inputs[3])
    scale = nodes.new("ShaderNodeVectorMath"); scale.operation = "SCALE"
    scale.inputs[3].default_value = .5
    links.new(face_normal.outputs[0], scale.inputs[0])
    offset = nodes.new("ShaderNodeVectorMath"); offset.operation = "ADD"
    offset.inputs[1].default_value = (.5, .5, .5)
    links.new(scale.outputs["Vector"], offset.inputs[0])
    links.new(offset.outputs["Vector"], emission.inputs["Color"])
scene.render.filepath = str(OUT / "BlossomCard_Normal.png")
bpy.ops.render.render(write_still=True)

image = bpy.data.images.load(str(OUT / "BlossomCard_BaseColor.png"), check_existing=False)
alpha = list(image.pixels)[3::4]
transparent = sum(a < .01 for a in alpha)
opaque = sum(a > .99 for a in alpha)
if transparent < len(alpha) * .1 or opaque < len(alpha) * .03:
    raise ValueError("Missing transparent silhouette or insufficient visible blossom area")

# One tangent-space card is the portable building block. Instancing/LOD and
# crossed-card placement need a separate full-crown review before runtime use.
for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
mesh = bpy.data.meshes.new("BlossomCard")
mesh.from_pydata([(-.62, 0, -.62), (.62, 0, -.62), (.62, 0, .62), (-.62, 0, .62)], [], [(0, 1, 2, 3)])
mesh.uv_layers.new(name="UVMap")
for loop, uv in zip(mesh.uv_layers.active.data, ((0, 0), (1, 0), (1, 1), (0, 1))):
    loop.uv = uv
card = bpy.data.objects.new("BlossomCard_Candidate", mesh)
bpy.context.scene.collection.objects.link(card)
mat = bpy.data.materials.new("Transparent blossom card candidate")
mat.use_nodes = True
mat.use_backface_culling = False
mat.surface_render_method = "DITHERED"
nodes, links = mat.node_tree.nodes, mat.node_tree.links
shader = nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value = .72
color = nodes.new("ShaderNodeTexImage"); color.image = image
links.new(color.outputs["Color"], shader.inputs["Base Color"])
links.new(color.outputs["Alpha"], shader.inputs["Alpha"])
normal_image = bpy.data.images.load(str(OUT / "BlossomCard_Normal.png"), check_existing=False)
normal_image.colorspace_settings.name = "Non-Color"
normal_pixels = list(normal_image.pixels)
solid_blue = [normal_pixels[4 * i + 2] for i, a in enumerate(alpha) if a > .99]
front_fraction = sum(b >= .49 for b in solid_blue) / len(solid_blue)
if front_fraction < .98:
    raise ValueError("Projected normal map points behind its visible card surface")
normal = nodes.new("ShaderNodeTexImage"); normal.image = normal_image
decode = nodes.new("ShaderNodeNormalMap")
links.new(normal.outputs["Color"], decode.inputs["Color"])
links.new(decode.outputs["Normal"], shader.inputs["Normal"])
mesh.materials.append(mat)
card.select_set(True)
bpy.context.view_layer.objects.active = card
path = OUT / "BlossomCard.glb"
bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True)
raw = path.read_bytes()
length = struct.unpack_from("<I", raw, 12)[0]
doc = json.loads(raw[20:20 + length])
if doc["materials"][0].get("alphaMode") not in ("MASK", "BLEND"):
    raise ValueError("Export lost alpha rendering")
if len(doc.get("images", [])) != 2 or any("bufferView" not in i for i in doc["images"]):
    raise ValueError("Export must embed both textures")
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "BlossomCard.blend"))
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
(OUT / "BakeQA.json").write_text(json.dumps({
    "source_sha256": before, "source_preserved": True,
    "texture_size": list(image.size), "transparent_pixels": transparent,
    "opaque_pixels": opaque, "total_pixels": len(alpha),
    "glb_alpha_mode": doc["materials"][0]["alphaMode"], "embedded_images": len(doc["images"]),
    "front_facing_normal_fraction": front_fraction,
    "card_triangles": 2, "runtime_ready": False,
    "remaining": ["full crown crossed-card review", "edge halos/lighting at distance", "Roblox alpha import and wind", "device performance"],
}, indent=2), encoding="utf-8")
