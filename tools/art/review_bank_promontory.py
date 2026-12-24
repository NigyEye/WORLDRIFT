"""Offline soil promontory candidate; no production-place edits."""
from pathlib import Path
import hashlib,json,sys
import bpy
ROOT=Path(__file__).resolve().parents[2];sys.path.insert(0,str(Path(__file__).parent));sys.path.insert(0,str(ROOT/'tools/tests'))
from review_shore_material import signature
from review_river_bay import render,meadow_checks,check_root_anchors
import landscape_grass_patches as grass
SOURCE=ROOT/'assets/environment/cliff_study/qa/river_bay/RiverBayStudy.blend'
OUT=SOURCE.parent.parent/'bank_promontory'
def main():
 import bank_promontory_geometry
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest();bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
 original={o.name:signature(o) for o in scene.objects if o.type=='MESH'}
 geometry=bank_promontory_geometry.apply();print('PROMONTORY_GEOMETRY_VALIDATED',flush=True)
 source_qa=json.loads((SOURCE.parent/'BayQA.json').read_text(encoding='utf-8'));assert source_qa['saved_candidate_water_coverage']['blend_sha256']==before;recipe=source_qa['geometry']['meadow_rebuild']
 meadow=grass.build(target_clumps=recipe['target_clumps'],ribbons=recipe['ribbons']);assert meadow['clumps']==2700
 collisions=meadow_checks(scene);roots=check_root_anchors(meadow,scene)
 allowed={'RiverBed_Gravel','ShoreLoft_-1','ShoreLoft_1','OuterSoil_-1','OuterSoil_1','SakuraSoil_AuthoredCap'}
 for name,digest in original.items():
  if name not in allowed and not name.startswith(('MeadowPatch_','StudyGrass_')):assert signature(bpy.data.objects[name])==digest,name
 print('PROMONTORY_MEADOW_VALIDATED',flush=True)
 OUT.mkdir(parents=True,exist_ok=True);main_camera=scene.camera
 scene.render.threads_mode='FIXED';scene.render.threads=2;scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True
 scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=88
 render(scene,OUT/'Review.jpg',800,450);scene.camera=bpy.data.objects['BayComparisonCamera'];render(scene,OUT/'BankDetail.jpg',640,480)
 scene.camera=main_camera;bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
 destination=OUT/'BankPromontoryStudy.blend';bpy.ops.wm.save_as_mainfile(filepath=str(destination))
 bpy.ops.wm.open_mainfile(filepath=str(destination))
 import check_inlet_water_coverage
 check_inlet_water_coverage.main();coverage=json.loads((OUT/'WaterlineSegmentsQA.json').read_text(encoding='utf-8'))
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 report={'source_sha256':before,'source_preserved':True,'geometry':geometry,'meadow':meadow,'meadow_surface_checks':collisions,'meadow_root_checks':roots,'water_coverage':coverage,'other_geometry_uv_world_transforms_preserved':True,'runtime_ready':False,'art_approval':False,'canonical_place_modified':False,'blend_sha256':hashlib.sha256(destination.read_bytes()).hexdigest(),'render_sha256':{name:hashlib.sha256((OUT/name).read_bytes()).hexdigest() for name in ['Review.jpg','BankDetail.jpg']}}
 assert coverage['passed'] and coverage['blend_sha256']==report['blend_sha256']
 (OUT/'PromontoryQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8');print('PROMONTORY_SAVED_AND_CHECKED',flush=True)
if __name__=='__main__':main()
