"""Assemble the user's separate Meshy body and floating pinions for CombatCore."""
import bpy,sys
from pathlib import Path
from mathutils import Vector
SOURCE=Path(r'C:/Users/iliam/OneDrive/Документы/Meshy/Projects/project_284dcbc5-7a76-4535-830d-5d1113de7dec/models')
OUT=Path(__file__).resolve().parents[2]/'assets/meshy/guardian_user'
OUT.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE/'воин-тело.glb'))
body=[o for o in bpy.context.scene.objects if o.type=='MESH']
for o in body:
 bpy.context.view_layer.objects.active=o;o.select_set(True)
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
points=[v.co for o in body for v in o.data.vertices]
low=min(v.z for v in points); high=max(v.z for v in points);h=high-low
print('BODY',low,high,[(o.name,len(o.data.polygons)) for o in body],flush=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE/'кольцо-крылья.glb'))
wings=[o for o in bpy.context.scene.objects if o.type=='MESH' and o not in body]
for o in wings:
 bpy.context.view_layer.objects.active=o
 for selected in bpy.context.selected_objects:selected.select_set(False)
 o.select_set(True);bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
pts=[v.co for o in wings for v in o.data.vertices]
lo=Vector(tuple(min(v[i] for v in pts) for i in range(3)))
hi=Vector(tuple(max(v[i] for v in pts) for i in range(3)))
print('WING',lo[:],hi[:],flush=True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Guardian_inspect.blend'))
