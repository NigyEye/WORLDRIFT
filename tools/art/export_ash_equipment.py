"""Export the accepted Meshy bow, removing its fixed central string span.
Run with Blender --background --python tools/art/export_ash_equipment.py.
Original GLB remains untouched. Only accepted textured bow is exported.
"""
from pathlib import Path
import sys
import bpy,bmesh
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from export_meshy_armor import base_color,encode
ROOT=Path(__file__).resolve().parents[2]
SOURCE=ROOT/'assets/meshy/ash_equipment/bow/model.glb'
OUT=ROOT/'src/shared/HeroMeshData'

def main():
 if not SOURCE.exists():
  raise FileNotFoundError('Refined accepted bow has not been downloaded: '+str(SOURCE))
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=str(SOURCE))
 objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
 # Source GLB upright Y; Blender transforms it to upright Z. String is a
 # narrow strand on positive source X. Restrict cut to separated middle span.
 removed=0
 for obj in objects:
  bpy.context.view_layer.objects.active=obj
  bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
  bm=bmesh.new();bm.from_mesh(obj.data)
  selected=[]
  for face in bm.faces:
   c=face.calc_center_median();line=.052-.055*c.z
   if -.84<c.z<.62 and abs(c.x-line)<.012 and abs(c.y)<.025:
    selected.append(face)
  removed+=len(selected)
  bmesh.ops.delete(bm,geom=selected,context='FACES')
  bm.to_mesh(obj.data);bm.free()
  tris=sum(len(p.vertices)-2 for p in obj.data.polygons)
  if tris>2600:
   modifier=obj.modifiers.new('Game mesh','DECIMATE');modifier.ratio=2600/tris
   bpy.ops.object.modifier_apply(modifier=modifier.name)
 triangles=[]
 for obj in objects:
  mesh=obj.data;mesh.calc_loop_triangles();uv=mesh.uv_layers.active
  samplers=[base_color(m) for m in mesh.materials]
  nm=obj.matrix_world.to_3x3().inverted_safe().transposed()
  for tri in mesh.loop_triangles:
   corners=[]
   for loop in tri.loops:
    p=obj.matrix_world@mesh.vertices[mesh.loops[loop].vertex_index].co
    n=(nm@mesh.corner_normals[loop].vector).normalized()
    tint=samplers[tri.material_index](uv.data[loop].uv) if uv and samplers else (90,55,32)
    corners.append(((p.y,p.z,p.x),(n.y,n.z,n.x),tint))
   triangles.append(corners)
 points=[p for tri in triangles for p,_,_ in tri]
 low=Vector(tuple(min(p[i] for p in points) for i in range(3)))
 high=Vector(tuple(max(p[i] for p in points) for i in range(3)))
 center=(low+high)*.5;span=max(high-low)
 sections=[]
 for index,payload in enumerate(encode(triangles,center,span,False)):
  name=f'ash_equipment_Bow{index}'
  (OUT/(name+'.luau')).write_text(f'return "{payload}"\n',encoding='utf-8')
  sections.append('{"LeftHand",script.Parent.'+name+',"AshBow",Vector3.new(.14,3.4,.75),CFrame.new(0,-.30,-.15),false}')
 scale=Vector(tuple(a/b for a,b in zip((.14,3.4,.75),high-low)))
 def endpoint(height):
  p=Vector((0,height,.052-.055*height))
  v=(p-center)*scale+Vector((0,-.30,-.15))
  return 'Vector3.new('+','.join(f'{q:.6f}' for q in v)+')'
 cfg='return {version=2,sections={'+','.join(sections)+'},bowString={upper='+endpoint(.62)+',lower='+endpoint(-.84)+',arrowRest=Vector3.new(0,.25,-.30)}}\n'
 (OUT/'ash_equipment.luau').write_text(cfg,encoding='utf-8')
 bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE.parent/'Bow.blend'))
 print('bow triangles',len(triangles),'removed string faces',removed,flush=True)
 print(cfg,flush=True)
if __name__=='__main__':main()

