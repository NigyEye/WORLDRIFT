"""Render the actual exported GLB after a fresh Blender import, not source nodes."""
import json
import argparse
import sys
from pathlib import Path
import hashlib

import bpy
from mathutils import Vector

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/"assets/environment/cliff_study/export/ridge_infill"
parser=argparse.ArgumentParser()
parser.add_argument("--object",default="RidgeSoilInfill")
parser.add_argument("--output-subdir",default="ridge_infill")
args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
subdir=Path(args.output_subdir)
if subdir.is_absolute() or ".." in subdir.parts: raise ValueError("Output must be an export subdirectory")
OUT=ROOT/"assets/environment/cliff_study/export"/subdir
stem=args.object+"_BakedPBR" if args.object.startswith("ShoreLoft_") else "RidgeSoil_BakedPBR"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT/(stem+".glb")))
objects=[obj for obj in bpy.context.scene.objects if obj.type=="MESH"]
if len(objects)!=1: raise ValueError("Round-trip mesh count mismatch")
obj=objects[0]
points=[obj.matrix_world@vertex.co for vertex in obj.data.vertices]
low=Vector(tuple(min(p[i] for p in points) for i in range(3)))
high=Vector(tuple(max(p[i] for p in points) for i in range(3)))
center=(low+high)*.5
images=[node.image for material in obj.data.materials for node in material.node_tree.nodes if node.type=="TEX_IMAGE" and node.image]
if len(images)!=2 or not all(all(image.size) for image in images): raise ValueError("Round-trip images missing")
if any(list(image.size)!=[1024,1024] for image in images): raise ValueError("Round-trip map size mismatch")
verification=json.loads((OUT/"verification.json").read_text(encoding="utf-8"))
expected=verification["gltf_checks"]["world_size_metres"]
actual=list(high-low)
if any(abs(a-b)>.002 for a,b in zip(actual,[expected[0],expected[2],expected[1]])):
    raise ValueError("Round-trip scale mismatch")
obj.data.calc_loop_triangles()
if len(obj.data.loop_triangles)!=verification["gltf_checks"]["triangles"]: raise ValueError("Round-trip triangle count mismatch")
glb_sha=hashlib.sha256((OUT/(stem+".glb")).read_bytes()).hexdigest()
if glb_sha!=verification["glb_sha256"]: raise ValueError("GLB changed after verification")
bpy.ops.object.camera_add(location=center+Vector((65,-80,48)))
camera=bpy.context.object
camera.rotation_euler=(center-camera.location).to_track_quat("-Z","Y").to_euler()
camera.data.type="ORTHO"; camera.data.ortho_scale=110
scene=bpy.context.scene; scene.camera=camera
scene.world=bpy.data.worlds.new("Export review world"); scene.world.use_nodes=True
scene.world.node_tree.nodes["Background"].inputs["Color"].default_value=(.10,.14,.22,1)
scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value=.5
bpy.ops.object.light_add(type="SUN",location=(0,0,35))
bpy.context.object.rotation_euler=(.4,-.6,-.5); bpy.context.object.data.energy=2.2
scene.render.engine="BLENDER_EEVEE"; scene.render.resolution_x=1280; scene.render.resolution_y=720; scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/"RoundtripReview.png")
bpy.ops.render.render(write_still=True)
obj.data.calc_loop_triangles()
report={"mesh_count":len(objects),"triangles":len(obj.data.loop_triangles),"images":[{"name":image.name,"size":list(image.size)} for image in images],
        "glb_sha256":glb_sha,"scale_and_triangle_checks_passed":True,"metres_per_authored_stud":verification["metres_per_authored_stud"],
        "blender_size_metres":list(high-low),"review":"RoundtripReview.png","scope":"fresh local GLB reimport, not Roblox validation or art approval"}
(OUT/"roundtrip.json").write_text(json.dumps(report,indent=2),encoding="utf-8")
print(json.dumps(report,indent=2))
