# Строит риг Махораги из отдельных мешей Mahoraga.blend (-Y = перед, R = -X).
# Запуск: blender -b assets/heroes/Mahoraga.blend --python tools/mahoraga/build_rig.py -- out.blend
import bpy, re, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
BASE = {}

def center(o):
    return sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8

# (head, tail, parent)
S = {"R": -1, "L": 1}
bones = {
    "Root": ((0, 0, 0), (0, 0, 0.5), None),
    "Hips": ((0, 0, 2.0), (0, 0, 2.5), "Root"),
    "Spine": ((0, 0, 2.5), (0, 0, 3.0), "Hips"),
    "Chest": ((0, 0, 3.0), (0, 0, 3.4), "Spine"),
    "Neck": ((0, 0, 3.4), (0, 0, 3.6), "Chest"),
    "Head": ((0, 0, 3.6), (0, 0, 4.3), "Neck"),
    "RingRoot": ((0, 0, 4.72), (0, 0, 4.9), "Root"),
    "RingSpin": ((0, 0, 4.72), (0, 0, 4.9), "RingRoot"),
}
for side, s in S.items():
    bones[f"Clavicle{side}"] = ((0.0, 0, 3.25), (s * 0.95, 0, 3.25), "Chest")
    bones[f"UpperArm{side}"] = ((s * 0.95, 0, 3.25), (s * 1.3, 0, 2.35), f"Clavicle{side}")
    bones[f"Forearm{side}"] = ((s * 1.3, 0, 2.35), (s * 1.45, -0.1, 2.0), f"UpperArm{side}")
    bones[f"Hand{side}"] = ((s * 1.45, -0.1, 2.0), (s * 1.45, -0.2, 1.45), f"Forearm{side}")
    bones[f"Thigh{side}"] = ((s * 0.42, 0, 2.0), (s * 0.42, 0, 1.15), "Hips")
    bones[f"Shin{side}"] = ((s * 0.42, 0, 1.15), (s * 0.45, 0, 0.3), f"Thigh{side}")
    bones[f"Foot{side}"] = ((s * 0.45, 0, 0.3), (s * 0.5, -0.5, 0.05), f"Shin{side}")
    bones[f"WingRoot{side}"] = ((s * 0.9, 0.4, 3.2), (s * 1.3, 0.5, 3.2), "Root")
    for sec, tail in (("A", (s * 1.3, 0.6, 2.4)), ("B", (s * 1.6, 0.8, 3.3)), ("C", (s * 1.9, 0.95, 4.1))):
        bones[f"Wing{sec}{side}"] = ((s * 0.9, 0.4, 3.2), tail, f"WingRoot{side}")

def bone_for(name, c):
    side = "L" if c.x > 0 else "R"
    n = re.sub(r"\.\d+$", "", name)
    m = {
        "Tapered torso": "Chest", "Serratus": "Chest", "Carved pectoral": "Chest", "Costal plates": "Chest",
        "Sash": "Hips", "Brocade fall": "Hips", "Pleated war skirt": "Hips",
        "Neck": "Neck",
        "Crested mask": "Head", "Brow visor": "Head", "Eye slit": "Head", "Ceremonial cheek vents": "Head",
        "Mandible ridge": "Head", "Nasal crest": "Head", "Swept temple horn": "Head",
        "Gyroscope": "RingSpin", "Adaptation seal": "RingSpin",
    }
    if n in m: return m[n]
    if n in ("Pauldrons", "Brachium"): return f"UpperArm{side}"
    if n in ("Vambrace", "Incised forearm channel", "Cuff ridge"): return f"Forearm{side}"
    if n in ("Palm", "Talons"): return f"Hand{side}"
    if n in ("Bound thigh",): return f"Thigh{side}"
    if n in ("Knee guard", "Greave", "Linen wrap"): return f"Shin{side}"
    if n in ("Foot", "Split toe", "Toe claw"): return f"Foot{side}"
    if n == "Floating layered pinion":
        sec = "A" if c.z < 3.0 else ("B" if c.z < 3.75 else "C")
        return f"Wing{sec}{side}"
    return None

meshes = [o for o in bpy.data.objects if o.type == "MESH"]
arm_data = bpy.data.armatures.new("MahoragaRig")
arm = bpy.data.objects.new("MahoragaRig", arm_data)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for n, (h, t, p) in bones.items():
    b = arm_data.edit_bones.new(n)
    b.head, b.tail = Vector(h), Vector(t)
    if (b.tail - b.head).length < 0.05: b.tail = b.head + Vector((0, 0, 0.3))
for n, (h, t, p) in bones.items():
    if p: arm_data.edit_bones[n].parent = arm_data.edit_bones[p]
bpy.ops.object.mode_set(mode="OBJECT")

missing = []
for o in meshes:
    bn = bone_for(o.name, center(o))
    if not bn:
        missing.append(o.name); continue
    vg = o.vertex_groups.new(name=bn)
    vg.add([v.index for v in o.data.vertices], 1.0, "REPLACE")
    o.parent = arm
    mod = o.modifiers.new("Armature", "ARMATURE"); mod.object = arm
print("UNASSIGNED", missing)
bpy.ops.wm.save_as_mainfile(filepath=out)
print("SAVED", out, len(bones), "bones")
