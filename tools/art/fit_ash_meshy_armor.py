"""Extract and fit Ash Hunter armour from the existing Meshy game mesh.

Run in Blender background. Fittings use Blender X/right, Y/depth, Z/up.
The output GLB includes only accessories. The PNG shows the target block body.
"""
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets" / "meshy" / "ash_hunter" / "game_mesh" / "model.glb"
OUT = SOURCE.parents[1] / "classic_armor"
OUT.mkdir(exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
source = next(obj for obj in bpy.context.scene.objects if obj.type == "MESH")


def clip(name, planes, target, dimensions):
    work = bmesh.new()
    work.from_mesh(source.data)
    work.transform(source.matrix_world)
    for x, y, z, nx, ny, nz in planes:
        bmesh.ops.bisect_plane(
            work, geom=[*work.verts, *work.edges, *work.faces],
            dist=.00001, plane_co=(x,y,z), plane_no=(nx,ny,nz), clear_outer=True,
        )
        if not work.faces:
            raise ValueError(f"empty slice for {name}")
    loose = [v for v in work.verts if not v.link_faces]
    bmesh.ops.delete(work, geom=loose, context="VERTS")
    low = Vector(tuple(min(v.co[axis] for v in work.verts) for axis in range(3)))
    high = Vector(tuple(max(v.co[axis] for v in work.verts) for axis in range(3)))
    center = (low+high)*.5
    scale = Vector(tuple(size/(hi-lo) for size,lo,hi in zip(dimensions,low,high)))
    for vertex in work.verts:
        vertex.co = (vertex.co-center)*scale + Vector(target)
    work.normal_update()
    data = bpy.data.meshes.new(name)
    work.to_mesh(data)
    work.free()
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(source.data.materials[0])
    solid = obj.modifiers.new("Closed cut shell", "SOLIDIFY")
    solid.thickness = .022
    return obj


pieces = [
    clip("Head__AshHood", [(0,0,.626,0,0,-1)], (0,-.021,2.108), (1.30,1.28,1.37)),
    clip("UpperTorso__CrossedLeather", [(-.197,0,0,-1,0,0),(.196,0,0,1,0,0),
         (0,.000,0,0,1,0),(0,0,.282,0,0,-1),(0,0,.556,0,0,1)],
         (0,-.407,.895), (1.55,.22,1.13)),
    clip("LowerTorso__Sash", [(-.210,0,0,-1,0,0),(.204,0,0,1,0,0),
         (0,-.026,0,0,1,0),(0,0,.047,0,0,-1),(0,0,.203,0,0,1)],
         (0,-.475,-.015), (1.61,.13,.53)),
]
bpy.data.objects.remove(source, do_unlink=True)

for obj in pieces:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/"ash_armor.glb"), export_format="GLB", use_selection=True)

cloth = bpy.data.materials.new("Ash dyed linen")
cloth.diffuse_color=(.052,.061,.073,1)
leather = bpy.data.materials.new("Smoked leather")
leather.diffuse_color=(.084,.043,.028,1)

def block(at, size, material):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    part=bpy.context.object
    part.scale=size
    part.data.materials.append(material)
    bevel=part.modifiers.new("Edge bevel","BEVEL")
    bevel.width=.016
    bevel.segments=2

block((0,0,-.02),(1.68,.9,.68),leather)
block((0,0,.89),(1.67,.7,1.18),cloth)
for side in (-1,1):
    x=side*1.30
    block((x,0,.91),(.63,.68,.80),cloth)
    block((x,0,.18),(.59,.62,.66),leather)
    block((x,0,-.36),(.56,.57,.42),leather)
    x=side*.43
    block((x,0,-.88),(.78,.83,1.05),cloth)
    block((x,0,-1.94),(.67,.76,1.07),leather)
    block((x,-.13,-2.78),(.69,1.02,.64),leather)

scene=bpy.context.scene
scene.world=bpy.data.worlds.new("Studio surround")
scene.world.color=(.14,.16,.20)
bpy.ops.object.camera_add(location=(8,-20,5))
camera=bpy.context.object
camera.data.type="ORTHO"
camera.data.ortho_scale=6.6
target=Vector((0,0,-.25))
camera.rotation_euler=(target-camera.location).to_track_quat("-Z","Y").to_euler()
scene.camera=camera
for point, energy, tone in [((-4,-6,7),1900,(1,.85,.75)),((5,-4,2),1350,(.71,.82,1)),((2,4,6),2100,(1,.65,.34))]:
    bpy.ops.object.light_add(type="AREA", location=point)
    lamp=bpy.context.object
    lamp.rotation_euler=(target-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy=energy
    lamp.data.color=tone
    lamp.data.shape="DISK"
    lamp.data.size=5
scene.render.engine="CYCLES"
scene.cycles.samples=16
scene.cycles.use_denoising=True
scene.render.resolution_x=700
scene.render.resolution_y=740
scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/"fit_review.png")
bpy.ops.render.render(write_still=True)
