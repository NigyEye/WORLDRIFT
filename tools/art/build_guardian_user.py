"""Assemble the two user-provided guardian GLBs, keeping their UVs and joints."""
from pathlib import Path
from math import radians
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "meshy" / "guardian_user"
FILES = Path(sys.argv[sys.argv.index("--") + 1])
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def load(name):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(FILES / name))
    created = set(bpy.context.scene.objects) - before
    meshes = [o for o in created if o.type == "MESH"]
    if len(meshes) != 1:
        raise ValueError(f"{name}: expected one source mesh")
    return meshes[0]


def create_piece(rig, name, source, bm, transform=None):
    if transform:
        bm.transform(transform)
    old_slots = list(source.data.materials)
    data = bpy.data.meshes.new(rig + "__" + name)
    for mat in old_slots:
        data.materials.append(mat)
    bm.to_mesh(data)
    bm.free()
    data.update()
    data.calc_loop_triangles()
    if not data.uv_layers or not data.polygons:
        raise ValueError(f"{name}: geometry or original UVs missing")
    obj = bpy.data.objects.new(data.name, data)
    obj["rig"] = rig
    bpy.context.collection.objects.link(obj)
    return len(data.loop_triangles)


def source_mesh(source):
    bm = bmesh.new()
    bm.from_mesh(source.data)
    bm.transform(source.matrix_world)
    return bm


def slice_piece(rig, source, planes, underlap=None):
    bm = source_mesh(source)
    for point, normal in planes:
        bmesh.ops.bisect_plane(bm, geom=[*bm.verts,*bm.edges,*bm.faces], dist=.00001,
                             plane_co=point, plane_no=normal, clear_outer=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    if underlap:
        for vertex in bm.verts:
            inset = underlap(vertex.co)
            if inset > 0:
                vertex.co -= vertex.normal * inset
    return create_piece(rig, "UserBody", source, bm)


def upper(z): return ((0,0,z),(0,0,1))
def lower(z): return ((0,0,z),(0,0,-1))
def inward(side, x): return ((side*x,0,0),(side,0,0))
def outward(side, x): return ((side*x,0,0),(-side,0,0))


body = load("воин-тело.glb")
head_line = .279
waist_line = -.089
shoulder_line = .114
count = slice_piece("Head", body, [lower(head_line)])
count += slice_piece("Body", body,
                     [upper(head_line), lower(waist_line-.016),
                      inward(1,shoulder_line+.013), inward(-1,shoulder_line+.013)],
                     lambda v: max(0,abs(v.x)-shoulder_line,waist_line-v.z)*.23)
for side, label in ((-1, "R"), (1, "L")):
    count += slice_piece("Arm"+label, body,
                         [upper(head_line), lower(-.113), outward(side,shoulder_line-.016),
                          ((side*(shoulder_line-.016),0,.148),(-side,0,-.52))],
                         lambda v: max(0,shoulder_line-abs(v.x))*.35)
    count += slice_piece("Leg"+label, body, [upper(waist_line), outward(side,0), inward(side, .180)])
bpy.data.objects.remove(body, do_unlink=True)

ornament = load("кольцо-крылья.glb")
center_z = -.082
for rig in ("WingL", "WingR", "Body", "Halo"):
    bm = source_mesh(ornament)
    discarded=[]
    for face in bm.faces:
        center=face.calc_center_median()
        radius = (center.x**2+(center.z-center_z)**2)**.5
        group = "Halo" if radius < .112 else ("WingL" if center.x > 0 else "WingR")
        if group != ("Halo" if rig == "Body" else rig):
            discarded.append(face)
    bmesh.ops.delete(bm, geom=discarded, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    if rig=="Halo":
        transform = (Matrix.Translation(Vector((0,.035,.532)))
                     @ Matrix.Rotation(radians(-76),4,"X")
                     @ Matrix.Scale(.87,4)
                     @ Matrix.Translation(Vector((0,0,-center_z))))
    else:
        transform = Matrix.Translation(Vector((0,.115,.248))) @ Matrix.Scale(.97,4)
    count += create_piece(rig,"UserOrnament",ornament,bm,transform)
bpy.data.objects.remove(ornament, do_unlink=True)

for name, pos in {"ArmL":(.113,.016,.243),"ArmR":(-.113,.016,.243),"Head":(0,.012,.279)}.items():
    joint = bpy.data.objects.new("Joint "+name, None)
    bpy.context.collection.objects.link(joint)
    joint.location=pos
    joint["export_joint"]=name

scene=bpy.context.scene
scene.world=bpy.data.worlds.new("Studio Surround")
scene.world.color=(.08,.11,.15)
target=Vector((0,0,.028))
bpy.ops.object.camera_add(location=(.25,-2.6,.29))
camera=bpy.context.object
camera.data.type="ORTHO"
camera.data.ortho_scale=1.20
camera.rotation_euler=(target-camera.location).to_track_quat("-Z","Y").to_euler()
scene.camera=camera
for point, power, hue in [((-.8,-1.2,1.5),110,(1,.91,.82)),((.9,-.9,.46),72,(.72,.82,1)),((.4,.85,1.25),145,(.72,.84,1))]:
    bpy.ops.object.light_add(type="AREA",location=point)
    lamp=bpy.context.object
    lamp.rotation_euler=(target-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy=power
    lamp.data.color=hue
    lamp.data.size=1.45
scene.render.engine="CYCLES"
scene.cycles.samples=24
scene.cycles.use_denoising=True
scene.render.resolution_x=800
scene.render.resolution_y=840
scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/"Guardian.png")
bpy.context.preferences.filepaths.save_version=0
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"Guardian.blend"),compress=True)
print(f"Guardian mesh: {count} triangles",flush=True)
if count > 30_000:
    raise ValueError("triangle budget exceeded")
bpy.ops.render.render(write_still=True)
