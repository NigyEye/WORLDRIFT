"""Render a reviewed depth-placement proposal from the saved skyline candidate."""
from pathlib import Path
import hashlib,json,sys
import bpy
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent))
import ridge_depth_geometry
SOURCE=ROOT/'assets/environment/cliff_study/qa/ridge_skyline/RidgeSkylineStudy.blend'
OUT=SOURCE.parent.parent/'ridge_depth'
def main():
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
 bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
 report=ridge_depth_geometry.apply()
 print('DEPTH_GEOMETRY_VALIDATED='+json.dumps(report),flush=True)
 scene=bpy.context.scene
 scene.render.threads_mode='FIXED';scene.render.threads=2
 scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True
 scene.render.resolution_x=1600;scene.render.resolution_y=900;scene.render.resolution_percentage=50
 scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=88
 OUT.mkdir(parents=True,exist_ok=True)
 scene.render.filepath=str(OUT/'Review.jpg');bpy.ops.render.render(write_still=True)
 bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
 bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'RidgeDepthStudy.blend'))
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 report.update(source_sha256=before,source_preserved=True,render_sha256=hashlib.sha256((OUT/'Review.jpg').read_bytes()).hexdigest(),blend_sha256=hashlib.sha256((OUT/'RidgeDepthStudy.blend').read_bytes()).hexdigest())
 (OUT/'DepthQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
if __name__=='__main__':main()
