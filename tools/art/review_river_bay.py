"""Offline bay geometry, vegetation and saved-water QA; no game-place changes."""
from pathlib import Path
import hashlib,json,sys,struct
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent))
sys.path.insert(0,str(ROOT/'tools/tests'))
from review_shore_material import signature
import landscape_grass_patches as grass
SOURCE=ROOT/'assets/environment/cliff_study/qa/ridge_depth/RidgeDepthStudy.blend'
OUT=SOURCE.parent.parent/'river_bay'


def render(scene,path,width,height):
 scene.render.resolution_x=width;scene.render.resolution_y=height;scene.render.resolution_percentage=100
 scene.render.filepath=str(path);bpy.ops.render.render(write_still=True)

def meadow_checks(scene):
 wet=grass.surface(bpy.data.objects['RiverRibbon_SCurve_DepthStudy'])
 rocks=[grass.surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('ScannedRock_','CoastalCliff_','RidgeBoulder_','MidgroundOutcrop_'))]
 checks={}
 for obj in scene.objects:
  if obj.type!='MESH' or not obj.name.startswith('MeadowPatch_'):continue
  shape=grass.surface(obj)
  obstacles=[s for s in rocks if all(shape['low'][i]<=s['high'][i] and shape['high'][i]>=s['low'][i] for i in range(3))]
  water=len(shape['tree'].overlap(wet['tree']))
  stone=sum(len(shape['tree'].overlap(s['tree'])) for s in obstacles)
  if water or stone:raise ValueError(f'New meadow intersects water/rocks: {obj.name} {water}/{stone}')
  checks[obj.name]={'water_surface_pairs':water,'rock_surface_pairs':stone}
 return checks

def data_signature(obj):
 h=hashlib.sha256()
 for v in obj.data.vertices:h.update(struct.pack('<3f',*v.co))
 for face in obj.data.polygons:
  h.update(struct.pack('<I',len(face.vertices)));h.update(struct.pack('<'+'I'*len(face.vertices),*face.vertices))
 for uv in obj.data.uv_layers:
  h.update(uv.name.encode())
  for item in uv.data:h.update(struct.pack('<2f',*item.uv))
 for material in obj.data.materials:h.update((material.name if material else '').encode())
 return h.hexdigest()

def check_root_anchors(meadow,scene):
 soil=[grass.surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
 maximum=0.;count=0
 for patch in meadow['patches']:
  assert len(patch['root_anchors_world'])==patch['clumps']
  for x,y,z in patch['root_anchors_world']:
   hit=grass.probe(soil,x,y)
   if hit is None:raise ValueError('Saved grass placement anchor lost ground')
   error=abs(hit[0].z-(z+patch['root_burial_studs']));maximum=max(maximum,error);count+=1
   if error>1e-4:raise ValueError('Saved grass placement anchor does not match current ground')
 return {'checked_placement_anchors':count,'maximum_ground_height_error':maximum,
  'scope':'Re-probed placement anchors and burial; not all blade vertices or closed-volume containment.'}

def main():
 import river_bay_geometry
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
 bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
 original={o.name:signature(o) for o in scene.objects if o.type=='MESH'}
 rock_data={o.name:data_signature(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('ScannedRock_','CoastalCliff_','MidgroundOutcrop_'))}
 scene.render.threads_mode='FIXED';scene.render.threads=2
 scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True
 scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=88
 OUT.mkdir(parents=True,exist_ok=True)
 main_camera=scene.camera
 detail=bpy.data.objects.new('BayComparisonCamera',bpy.data.cameras.new('BayComparisonCamera'))
 scene.collection.objects.link(detail);detail.location=(-38,5,1)
 detail.rotation_euler=(Vector((-66,32,-11.7))-detail.location).to_track_quat('-Z','Y').to_euler();detail.data.lens=32
 baseline=OUT/'BaselineBankDetail.jpg';baseline_evidence=OUT/'BaselineEvidence.json'
 baseline_key=hashlib.sha256(json.dumps({'source_sha256':before,'script_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'blender_version':bpy.app.version_string,'render_engine':scene.render.engine,'camera_matrix':[list(row) for row in detail.matrix_world],'lens':detail.data.lens,'resolution':[640,480],'samples':12},sort_keys=True).encode()).hexdigest()
 cached=json.loads(baseline_evidence.read_text()) if baseline_evidence.exists() else {}
 if cached.get('baseline_key')!=baseline_key or not baseline.exists():
  scene.camera=detail;render(scene,baseline,640,480)
  baseline_evidence.write_text(json.dumps({'source_sha256':before,'baseline_key':baseline_key,'render_sha256':hashlib.sha256(baseline.read_bytes()).hexdigest()},indent=2),encoding='utf-8')
 else:assert cached['render_sha256']==hashlib.sha256(baseline.read_bytes()).hexdigest()
 print('BASELINE_READY',flush=True)
 geometry=river_bay_geometry.apply()
 print('BAY_GEOMETRY_VALIDATED',flush=True)
 recipe=geometry['meadow_rebuild']
 assert recipe['required']
 meadow=grass.build(target_clumps=recipe['target_clumps'],ribbons=recipe['ribbons'])
 assert meadow['clumps']>=2700,'Do not silently remove vegetation during bay rebuild'
 grass_report=meadow_checks(scene)
 root_report=check_root_anchors(meadow,scene)
 for name,digest in rock_data.items():assert data_signature(bpy.data.objects[name])==digest,'Scan data changed: '+name
 exact={'RiverBed_Gravel','RiverRibbon_SCurve_DepthStudy','ShoreLoft_-1','ShoreLoft_1','OuterSoil_-1','OuterSoil_1'}
 exact.update(p['name'] for p in geometry['rigid_scan_reseating'])
 prefixes=('StudyGrass_','MeadowPatch_')
 for name,digest in original.items():
  if name not in exact and not name.startswith(prefixes):
   assert name in bpy.data.objects and signature(bpy.data.objects[name])==digest,name
 print('BAY_MEADOW_VALIDATED',flush=True)
 scene.camera=main_camera;render(scene,OUT/'Review.jpg',800,450)
 scene.camera=detail;render(scene,OUT/'BankDetail.jpg',640,480)
 scene.camera=main_camera;scene.render.resolution_x=1600;scene.render.resolution_y=900;scene.render.resolution_percentage=50
 bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
 destination=OUT/'RiverBayStudy.blend';bpy.ops.wm.save_as_mainfile(filepath=str(destination))
 # Reopen the actual saved candidate before the independent whole-segment check.
 bpy.ops.wm.open_mainfile(filepath=str(destination))
 import check_inlet_water_coverage
 check_inlet_water_coverage.main()
 coverage=json.loads((OUT/'WaterlineSegmentsQA.json').read_text())
 assert coverage['passed'] and coverage['blend_sha256']==hashlib.sha256(destination.read_bytes()).hexdigest()
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 report={'source_sha256':before,'source_preserved':True,'geometry':geometry,'meadow':meadow,'meadow_surface_checks':grass_report,'meadow_root_anchor_checks':root_report,'scan_geometry_uv_material_assignments_preserved':True,
 'unrelated_mesh_geometry_uv_placement_preserved':True,'saved_candidate_water_coverage':coverage,
 'render_sha256':{name:hashlib.sha256((OUT/name).read_bytes()).hexdigest() for name in ['Review.jpg','BankDetail.jpg','BaselineBankDetail.jpg']},
 'runtime_ready':False,'art_approval':False,'canonical_place_modified':False,
 'scope':'Authored Blender mesh candidate and static support/water checks. No Roblox, wind, weather, exported geometry, swimming or FPS verification.'}
 (OUT/'BayQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
 print('BAY_SAVED_AND_CHECKED',flush=True)
if __name__=='__main__':main()
