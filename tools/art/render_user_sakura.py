"""Render the staged user Sakura export without changing the original file."""
from pathlib import Path
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
folder=ROOT/'assets/environment/user_sakura_v2'
bpy.ops.wm.open_mainfile(filepath=str(folder/'Sakura.blend'))
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Review night')
scene.world.use_nodes=True
scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.045,.065,.12,1)
scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.6
points=[o.matrix_world@Vector(c) for o in scene.objects if o.type=='MESH' for c in o.bound_box]
lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
target=(lo+hi)*.5
span=max(hi-lo)
bpy.ops.object.camera_add(location=target+Vector((-span*1.2,-span*1.6,span*.6)))
cam=bpy.context.object
cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO';cam.data.ortho_scale=span*1.18;scene.camera=cam
for offset,power,color in [((-1,-1,1.5),1000,(1,.76,.83)),((1,.2,1),1400,(.46,.65,1))]:
 bpy.ops.object.light_add(type='AREA',location=target+Vector(offset)*span*.65)
 lamp=bpy.context.object;lamp.data.energy=power;lamp.data.color=color;lamp.data.shape='DISK';lamp.data.size=span*.8
 lamp.rotation_euler=(target-lamp.location).to_track_quat('-Z','Y').to_euler()
scene.render.engine='CYCLES';scene.cycles.samples=16;scene.cycles.use_denoising=True
scene.render.resolution_x=960;scene.render.resolution_y=960;scene.render.resolution_percentage=100
scene.render.filepath=str(folder/'BlenderReview.png')
bpy.ops.render.render(write_still=True)
