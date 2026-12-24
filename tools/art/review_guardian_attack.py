"""Render the Guardian at contact in the wide and guarded attack poses."""
from pathlib import Path
from math import radians

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "meshy" / "guardian_user"
bpy.ops.wm.open_mainfile(filepath=str(OUT / "Guardian.blend"))
scene = bpy.context.scene
scene.render.resolution_percentage = 68
scene.cycles.samples = 12
arm_names = ("ArmR", "ArmL", "Head")
joint_points = {o["export_joint"]: o.location.copy() for o in scene.objects if "export_joint" in o}
# This basis matches tools/art/export_hero.py (Blender X,Y,Z -> Roblox -X,Z,Y).
basis = Matrix(((-1,0,0,0),(0,0,1,0),(0,1,0,0),(0,0,0,1)))
asset_parts = [o for o in scene.objects if o.type == "MESH" and "rig" in o]
base = {o: o.matrix_world.copy() for o in asset_parts}
minimum_z = min((o.matrix_world @ v.co).z for o in asset_parts for v in o.data.vertices)
root_origin = Vector((0,0,minimum_z + 3.1/7.3 * (max((o.matrix_world @ v.co).z for o in asset_parts for v in o.data.vertices)-minimum_z)))


def apply_pose(rotations, yaw):
    body_rotation = (Matrix.Translation(root_origin)
                     @ basis @ Matrix.Rotation(radians(yaw),4,"Y") @ basis
                     @ Matrix.Translation(-root_origin))
    for obj in asset_parts:
        name = obj["rig"]
        if name in ("LegL","LegR"):
            obj.matrix_world = base[obj]
            continue
        relative = Matrix.Identity(4)
        if name in arm_names:
            angles = rotations[arm_names.index(name)]
            joint = joint_points[name]
            rx, ry, rz = (Matrix.Rotation(radians(a),4,axis) for a,axis in zip(angles, "XYZ"))
            relative = Matrix.Translation(joint) @ basis @ rx @ ry @ rz @ basis @ Matrix.Translation(-joint)
        obj.matrix_world = body_rotation @ relative @ base[obj]


def render(name, rotations, yaw):
    apply_pose(rotations,yaw)
    scene.render.filepath = str(OUT / name)
    bpy.ops.render.render(write_still=True)


render("Guardian_attack_wide_pose.png", ((95,-15,-3),(80,25,-22),(0,-5,0)), -18)
render("Guardian_attack_review.png", ((26,-6,2),(18,6,-3),(0,-5,0)), -8)
