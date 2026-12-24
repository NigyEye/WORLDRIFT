"""Inspect and render staged, genuinely skinned Guardian animation clips."""
from pathlib import Path
import bpy,json
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'assets/meshy/guardian_animated'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT/'GuardianAnimated.glb'))
rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and o.find_armature()==rig]
for helper in bpy.context.scene.objects:
 if helper.type=='MESH' and helper not in meshes:helper.hide_render=True
assert len(rig.data.bones)==24
assert all(o.find_armature()==rig for o in meshes)
for track in rig.animation_data.nla_tracks:track.mute=True
points=[o.matrix_world@Vector(c) for o in meshes for c in o.bound_box]
low=Vector(tuple(min(p[i] for p in points) for i in range(3)))
high=Vector(tuple(max(p[i] for p in points) for i in range(3)))
center=(low+high)*.5;span=(high-low).z
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Review world');scene.world.color=(.15,.18,.24)
bpy.ops.object.camera_add(location=center+Vector((span*1.4,-span*2.3,span*.4)))
cam=bpy.context.object;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=span*1.45;scene.camera=cam
for xyz,power,tone in [((-1,-1,1.4),1400,(1,.85,.7)),((1,.4,1),1900,(.58,.75,1))]:
 bpy.ops.object.light_add(type='AREA',location=center+Vector(xyz)*span)
 light=bpy.context.object;light.data.energy=power;light.data.color=tone;light.data.size=span*1.4
 light.rotation_euler=(center-light.location).to_track_quat('-Z','Y').to_euler()
scene.render.engine='CYCLES';scene.cycles.samples=12;scene.cycles.use_denoising=True
scene.render.resolution_x=800;scene.render.resolution_y=800;scene.render.resolution_percentage=100
report={'bones':len(rig.data.bones),'meshes':len(meshes),'weightedVertices':sum(sum(bool(v.groups) for v in o.data.vertices) for o in meshes),'clips':[]}
for label in ('AttackPhysical','AttackMagical','CounterMagical'):
 action=next(a for a in bpy.data.actions if a.name==label or a.name.startswith(label+'.'))
 rig.animation_data.action=action
 if action.slots:rig.animation_data.action_slot=action.slots[0]
 start,end=action.frame_range
 scene.frame_set(round(start+(end-start)*.55))
 bpy.context.view_layer.update()
 scene.render.filepath=str(OUT/(label+'_Review.png'))
 bpy.ops.render.render(write_still=True)
 report['clips'].append({'name':label,'range':[start,end],'frame':scene.frame_current})
bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'GuardianAnimated.blend'))
(OUT/'BlenderValidation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(json.dumps(report),flush=True)
