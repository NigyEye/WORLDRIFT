"""Read-only bank-camera selection and sampled underside/soil contact diagnostic."""
from pathlib import Path
import hashlib,json,sys,statistics
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent))
from landscape_grass_patches import surface,probe
SOURCE=ROOT/'assets/environment/cliff_study/qa/river_bay/RiverBayStudy.blend'

def measure(obj,soil):
 shape=surface(obj);lo,hi=shape['low'],shape['high'];gaps=[]
 for i in range(21):
  for j in range(21):
   x=lo.x+(hi.x-lo.x)*(i+.5)/21;y=lo.y+(hi.y-lo.y)*(j+.5)/21
   bottom=shape['tree'].ray_cast(Vector((x,y,lo.z-1)),Vector((0,0,1)),hi.z-lo.z+2)[0]
   ground=probe(soil,x,y)
   if bottom is not None and ground is not None:gaps.append(bottom.z-ground[0].z)
 if not gaps:raise ValueError('No paired underside/soil ray samples')
 return {'paired_samples':len(gaps),'embedded_or_touching_samples':sum(g<=.02 for g in gaps),
  'embedded_or_touching_fraction':sum(g<=.02 for g in gaps)/len(gaps),'minimum_gap':min(gaps),
  'median_gap':statistics.median(gaps),'maximum_gap':max(gaps),'bounds':[list(lo),list(hi)],
  'scope':'Vertical underside/soil rays across a regular projected footprint; not solid collision or full physical support proof.'}

def main():
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest();bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
 camera=bpy.data.objects['BayComparisonCamera'];dg=bpy.context.evaluated_depsgraph_get()
 projection=camera.calc_matrix_camera(dg,x=640,y=480).inverted();hits=[];votes={}
 for x in (.51,.55,.59):
  for y in (.27,.31,.35):
   local=projection@Vector((x*2-1,1-y*2,-1,1));direction=camera.matrix_world.to_3x3()@(Vector(local[:3])/local.w)
   hit,point,normal,face,obj,_=scene.ray_cast(dg,camera.matrix_world.translation,direction.normalized())
   hits.append({'screen_xy':[x,y],'object':obj.name if hit else None})
   if hit and obj.name.startswith('ScannedRock_'):votes[obj.name]=votes.get(obj.name,0)+1
 assert votes,'No scanned rock in requested suspect screen patch'
 selected=max(votes,key=votes.get);soil=[surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
 report={'source_sha256':before,'camera':camera.name,'hits':hits,'selected':selected,'measurements':measure(bpy.data.objects[selected],soil),'source_preserved':True,'art_approval':False}
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 (SOURCE.parent/'BankRockContactDiagnostic.json').write_text(json.dumps(report,indent=2),encoding='utf-8');print(json.dumps({'selected':selected,'measurements':report['measurements']}),flush=True)
if __name__=='__main__':main()
