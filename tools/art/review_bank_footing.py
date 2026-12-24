"""Local scanned footing group, preserving the already embedded main boulder."""
from pathlib import Path
import hashlib,json,math,sys
import bpy
from mathutils import Matrix,Vector
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(Path(__file__).parent))
from landscape_grass_patches import surface,probe
from review_shore_material import signature
from bank_rock_contact import measure
SOURCE=ROOT/'assets/environment/cliff_study/qa/river_bay/RiverBayStudy.blend'
OUT=SOURCE.parent.parent/'bank_footing'
def main():
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest();bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
 original={o.name:signature(o) for o in scene.objects if o.type=='MESH'}
 soil=[surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
 water=surface(bpy.data.objects['RiverRibbon_SCurve_DepthStudy'])
 meadow=[surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('MeadowPatch_','StudyGrass_'))]
 templates=sorted((m for m in bpy.data.meshes if m.name.startswith('ScannedTemplate_')),key=lambda m:m.name)
 assert len(templates)==6
 placements=[]
 for i,(x,y,diameter,yaw) in enumerate([(-72.8,40.5,3.4,.7),(-75.9,39.5,2.1,2.5),(-78.4,40.5,1.1,-.8)]):
  mesh=templates[i*2];mesh.calc_loop_triangles()
  dimensions=[max(v.co[k] for v in mesh.vertices)-min(v.co[k] for v in mesh.vertices) for k in range(3)]
  basis=Matrix.Rotation(yaw,4,'Z')@Matrix.Scale(diameter/max(dimensions),4)
  points=[basis@v.co for v in mesh.vertices];low=min(p.z for p in points);height=max(p.z for p in points)-low
  hit=probe(soil,x,y);assert hit is not None, f"No dry-bank support at {i}: {x},{y}"
  obj=bpy.data.objects.new(f'BankFooting_{i:02d}',mesh);scene.collection.objects.link(obj)
  obj.matrix_world=Matrix.Translation((x,y,hit[0].z-height*.42-low))@basis
  shape=surface(obj);contact=sum(len(shape['tree'].overlap(s['tree'])) for s in soil)
  wet=len(shape['tree'].overlap(water['tree']))
  grass=sum(len(shape['tree'].overlap(s['tree'])) for s in meadow if all(shape['low'][k]<=s['high'][k] and shape['high'][k]>=s['low'][k] for k in range(3)))
  assert contact>0 and wet==0 and grass==0, f'Invalid footing contact/water/grass {i}: {contact}/{wet}/{grass}'
  measured=measure(obj,soil);assert measured['embedded_or_touching_fraction']>=.4
  placements.append({'name':obj.name,'template':mesh.name,'diameter':diameter,'soil_surface_pairs':contact,'water_surface_pairs':wet,'grass_surface_pairs':grass,'underside_samples':measured,'triangles':len(mesh.loop_triangles)})
 bpy.context.view_layer.update()
 for name,digest in original.items():assert signature(bpy.data.objects[name])==digest,name
 OUT.mkdir(parents=True,exist_ok=True)
 scene.camera=bpy.data.objects['BayComparisonCamera'];scene.render.threads_mode='FIXED';scene.render.threads=2
 scene.cycles.device='CPU';scene.cycles.samples=16;scene.cycles.use_denoising=True
 scene.render.resolution_x=640;scene.render.resolution_y=480;scene.render.resolution_percentage=100
 scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=88
 scene.render.filepath=str(OUT/'BankDetail.jpg');bpy.ops.render.render(write_still=True)
 bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
 destination=OUT/'BankFootingStudy.blend';bpy.ops.wm.save_as_mainfile(filepath=str(destination))
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 (OUT/'FootingQA.json').write_text(json.dumps({'source_sha256':before,'source_preserved':True,'existing_geometry_uv_world_transforms_preserved':True,'main_boulder_unchanged':True,'placements':placements,'triangles_added':sum(p['triangles'] for p in placements),'blend_sha256':hashlib.sha256(destination.read_bytes()).hexdigest(),'render_sha256':hashlib.sha256((OUT/'BankDetail.jpg').read_bytes()).hexdigest(),'art_approval':False,'runtime_ready':False,'scope':'Three linked scanned footing stones, static support rays and surface checks; no full-volume, whole-landscape, wind or Roblox proof.'},indent=2),encoding='utf-8')
 print('FOOTING_SAVED',flush=True)
if __name__=='__main__':main()
