import bpy,json
from pathlib import Path
p=Path(__file__).resolve().parents[2]/'assets/environment/cliff_study/qa/balanced_night/BalancedNightStudy.blend'
bpy.ops.wm.open_mainfile(filepath=str(p))
from mathutils import Vector
out={'camera':{'position':list(bpy.context.scene.camera.location),'rotation':list(bpy.context.scene.camera.rotation_euler)},'objects':[]}
for o in bpy.context.scene.objects:
 if o.type=='LIGHT' or (o.type=='MESH' and ('ScannedRock' in o.name or 'OuterSoil' in o.name)):
  points=[o.matrix_world@Vector(c) for c in o.bound_box]
  out['objects'].append({'name':o.name,'type':o.type,'location':list(o.location),'bounds':[[min(p[k] for p in points) for k in range(3)],[max(p[k] for p in points) for k in range(3)]],'energy':o.data.energy if o.type=='LIGHT' else None})
print('SCENE_INSPECT='+json.dumps(out))
