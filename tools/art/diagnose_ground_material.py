"""One controlled gray-material render; not a replacement game material."""
import hashlib
import json
import argparse
import sys
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/qa/neutral_fill/NeutralFillStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/ground_material_diagnostic"
before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
parser = argparse.ArgumentParser(description=__doc__)
controls = parser.add_mutually_exclusive_group()
controls.add_argument("--albedo", action="store_true")
controls.add_argument("--normal-off", action="store_true")
controls.add_argument("--roughness-flat", action="store_true")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
scene = bpy.context.scene
soil = bpy.data.objects["OuterSoil_1"]
old_materials = [mat.name for mat in soil.data.materials]
if args.normal_off or args.roughness_flat:
    mat = soil.data.materials[0].copy()
    mat.name = "Diagnostic isolated PBR component"
    shader = mat.node_tree.nodes.get("Principled BSDF")
    socket = shader.inputs["Normal" if args.normal_off else "Roughness"]
    for link in list(socket.links): mat.node_tree.links.remove(link)
    if args.roughness_flat: socket.default_value = .9
elif args.albedo:
    mat = soil.data.materials[0].copy()
    mat.name = "Diagnostic unlit original Base Color"
    shader = mat.node_tree.nodes.get("Principled BSDF")
    color = shader.inputs["Base Color"]
    emission = mat.node_tree.nodes.new("ShaderNodeEmission")
    if color.is_linked: mat.node_tree.links.new(color.links[0].from_socket, emission.inputs["Color"])
    else: emission.inputs["Color"].default_value = color.default_value
    output = next(node for node in mat.node_tree.nodes if node.type == "OUTPUT_MATERIAL" and node.is_active_output)
    mat.node_tree.links.new(emission.outputs[0], output.inputs["Surface"])
else:
    mat = bpy.data.materials.new("Diagnostic uniform gray — no texture or normal map")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.18, .18, .18, 1)
    shader.inputs["Roughness"].default_value = .9
soil.data.materials.clear(); soil.data.materials.append(mat)
camera, = [obj for obj in scene.objects if obj.type == "CAMERA" and abs(obj.data.lens - 45) < .01]
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 640, 480, 100
scene.render.threads_mode, scene.render.threads = "FIXED", 2
scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 12, True
scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "JPEG", "RGB"
scene.render.image_settings.quality = 85
OUT.mkdir(parents=True, exist_ok=True)
label = "NormalOff" if args.normal_off else "ConstantRoughness" if args.roughness_flat else "AlbedoOnly" if args.albedo else "UniformGray"
scene.render.filepath = str(OUT / (label + ".jpg"))
bpy.ops.render.render(write_still=True)
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
(OUT / (label + "QA.json")).write_text(json.dumps({"source_sha256": before,
    "source_preserved": True, "changed_object": soil.name, "original_materials": old_materials,
    "control": ("Only OuterSoil_1 Normal input disconnected; original albedo, roughness, lights and other materials retained." if args.normal_off else
                "Only OuterSoil_1 Roughness input set to .9; original albedo, normal, lights and other materials retained." if args.roughness_flat else
                "Only OuterSoil_1 original Base Color displayed through emission, isolating its color masks from shading. Emission may alter nearby indirect light; only the ground color pattern is diagnostic." if args.albedo else
                "Only OuterSoil_1 material replaced by uniform gray BSDF with geometric normals; all other scene materials, foliage alpha, geometry and lighting retained."),
    "blend_saved": False, "runtime_ready": False, "art_approval": False}, indent=2), encoding="utf-8")
