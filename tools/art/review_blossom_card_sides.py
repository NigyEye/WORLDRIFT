"""Fresh GLB import: front/back, white background and identical lighting."""
import hashlib
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
CARD = ROOT / "assets/environment/user_sakura_v2/blossom_source/cards/BlossomCard.glb"
OUT = CARD.parent / "side_review"
before = hashlib.sha256(CARD.read_bytes()).hexdigest()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(CARD))
objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
if len(objects) != 1:
    raise ValueError("Expected a single imported card")
front = objects[0]
base = front.matrix_world.copy()
front.name = "Front"
front.matrix_world = Matrix.Translation((-.76, 0, 0)) @ base
back = front.copy()
bpy.context.scene.collection.objects.link(back)
back.name = "Back"
back.matrix_world = Matrix.Translation((.76, 0, 0)) @ Matrix.Rotation(math.pi, 4, "Z") @ base
material = front.data.materials[0]
if material.use_backface_culling:
    raise ValueError("Imported material hides its back face")
for x, label in ((-1.0, "FRONT"), (.52, "BACK")):
    text = bpy.data.curves.new(label, type="FONT")
    text.body = label
    text.size = .1
    obj = bpy.data.objects.new(label + " label", text)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = (x, -.01, -.75)
    obj.rotation_euler.x = math.pi / 2
    mat = bpy.data.materials.new(label + " text")
    mat.diffuse_color = (.025, .025, .025, 1)
    mat.use_nodes = True
    mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.025, .025, .025, 1)
    text.materials.append(mat)
scene = bpy.context.scene
scene.world = bpy.data.worlds.new("White background")
scene.world.use_nodes = True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.85, .85, .85, 1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .7
bpy.ops.object.camera_add(location=(0, -4, 0))
camera = bpy.context.object
camera.rotation_euler = (Vector((0, 0, 0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.type = "ORTHO"
camera.data.ortho_scale = 3.1
scene.camera = camera
bpy.ops.object.light_add(type="AREA", location=(-2, -3, 3))
light = bpy.context.object
light.data.energy = 120
light.data.size = 3
light.rotation_euler = (-light.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 16
scene.cycles.transparent_max_bounces = 16
scene.cycles.use_denoising = False
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.render.resolution_x = 1000
scene.render.resolution_y = 500
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
OUT.mkdir(parents=True, exist_ok=True)
scene.render.filepath = str(OUT / "FrontBack.png")
bpy.ops.render.render(write_still=True)
bpy.ops.file.pack_all()
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "SideReview.blend"))
assert hashlib.sha256(CARD.read_bytes()).hexdigest() == before
(OUT / "SideQA.json").write_text(json.dumps({
    "glb_sha256": before, "source_preserved": True,
    "shared_mesh": front.data == back.data, "backface_culling": material.use_backface_culling,
    "scope": "two-sided fresh-import Blender render; no Roblox, mipmap or wind validation",
    "art_approval": False,
}, indent=2), encoding="utf-8")
