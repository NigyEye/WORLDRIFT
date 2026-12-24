"""Offline linked-scan skyline study. Does not edit the game or source blend."""
from pathlib import Path
import hashlib,json,math,random,sys
import bpy
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent))
from review_shore_material import signature
from landscape_grass_patches import surface,probe
SOURCE=ROOT/'assets/environment/cliff_study/qa/balanced_night/BalancedNightStudy.blend'
OUT=SOURCE.parent.parent/'ridge_skyline'

def main():
 before=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
 bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
 original={o.name:signature(o) for o in scene.objects if o.type=='MESH' and not o.name.startswith('RidgeBoulder_')}
 old=[o for o in scene.objects if o.name.startswith('RidgeBoulder_')]
 old_count=len(old)
 for o in old:bpy.data.objects.remove(o,do_unlink=True)
 templates=sorted((m for m in bpy.data.meshes if m.name.startswith('ScannedTemplate_')),key=lambda m:m.name)
 assert len(templates)==6
 soils=[surface(o) for o in scene.objects if o.type=='MESH' and o.name.startswith('OuterSoil_')]
 # A connected, asymmetric left-bank ridge; preserve the valley opening on right.
 anchors=[(0,-205,155,72),(0,-160,190,84),(0,-122,220,88),(0,-88,240,64),
          (1,-185,171,67),(1,-143,207,75),(1,-107,230,62),
          (2,-177,178,54),(2,-136,212,59)]
 rng=random.Random(40821);placed=[];trees=[]
 for i,(layer,x,y,scale) in enumerate(anchors):
  scale *= .50
  mesh=templates[(i*5+2)%6];mesh.calc_loop_triangles()
  yaw=rng.uniform(-math.pi,math.pi);tilt=rng.uniform(-.12,.12)
  basis=Matrix.Rotation(yaw,4,'Z')@Matrix.Rotation(tilt,4,'X')@Matrix.Scale(scale,4)
  pts=[basis@v.co for v in mesh.vertices];lo=min(p.z for p in pts);height=max(p.z for p in pts)-lo
  if layer==0:
   hit=probe(soils,x,y)
   assert hit, f'No supporting soil at {x},{y}'
   bottom=hit[0].z-height*.32
   support='soil';support_height=hit[0].z
  else:
   hits=[]
   for attempt in range(6):
    for old_tree,old_name in trees:
     ray_top=max(150.,max(p['max_z'] for p in placed)+50.)
     hit=old_tree.ray_cast(Vector((x,y,ray_top)),Vector((0,0,-1)),ray_top+200.)[0]
     if hit is not None:hits.append((hit.z,old_name))
    if hits:break
    lower=[p for p in placed if p['layer']<layer]
    nearest=min(lower,key=lambda p:(p['center_xy'][0]-x)**2+(p['center_xy'][1]-y)**2)
    x=x*.35+nearest['center_xy'][0]*.65
    y=y*.35+nearest['center_xy'][1]*.65
   assert hits, f'No supporting rock at {x},{y}'
   support_height,support=max(hits);bottom=support_height-height*.60
  obj=bpy.data.objects.new(f'RidgeBoulder_{i:02d}',mesh);scene.collection.objects.link(obj)
  obj.matrix_world=Matrix.Translation((x,y,bottom-lo))@basis
  points=[obj.matrix_world@v.co for v in mesh.vertices]
  tree=BVHTree.FromPolygons(points,[tuple(t.vertices) for t in mesh.loop_triangles],all_triangles=True)
  overlaps=sum(len(tree.overlap(t)) for t,_ in trees)
  support_overlap=0
  if layer:
   chosen=next(t for t,n in trees if n==support)
   support_overlap=len(tree.overlap(chosen))
   assert support_overlap>0, 'Upper rock lacks intersection with its selected support'
  trees.append((tree,obj.name))
  placed.append({'name':obj.name,'template':mesh.name,'layer':layer,'uniform_scale':scale,
   'center_xy':[x,y],'min_z':min(p.z for p in points),'max_z':max(p.z for p in points),
   'support':support,'support_z':support_height,'prior_rock_surface_overlap_pairs':overlaps,'selected_support_overlap_pairs':support_overlap,
   'triangles':len(mesh.loop_triangles)})
 # Local moon fill, no change to global exposure, world or existing key/rim.
 data=bpy.data.lights.new('RidgeMoonFill','AREA');data.energy=15000;data.color=(.60,.71,1.0);data.shape='DISK';data.size=90
 light=bpy.data.objects.new('RidgeMoonFill',data);scene.collection.objects.link(light)
 light.location=(-160,100,85);light.rotation_euler=(Vector((-140,210,25))-light.location).to_track_quat('-Z','Y').to_euler()
 for name,digest in original.items():assert signature(bpy.data.objects[name])==digest, name
 OUT.mkdir(parents=True,exist_ok=True)
 scene.render.threads_mode='FIXED';scene.render.threads=2
 scene.cycles.device='CPU';scene.cycles.samples=12;scene.cycles.use_denoising=True
 scene.render.resolution_x=1600;scene.render.resolution_y=900;scene.render.resolution_percentage=50
 scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=88
 scene.render.filepath=str(OUT/'Review.jpg');bpy.ops.render.render(write_still=True)
 bpy.ops.file.pack_all();bpy.context.preferences.filepaths.save_version=0
 bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'RidgeSkylineStudy.blend'))
 assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==before
 report={'source_sha256':before,'source_preserved':True,'unrelated_mesh_geometry_uv_placement_preserved':True,
  'old_ridge_objects':old_count,'new_ridge_objects':len(placed),'placements':placed,
  'triangles_total':sum(p['triangles'] for p in placed),'linked_templates':True,'nonuniform_scales':False,
  'fill':{'energy':data.energy,'rgb':list(data.color),'size':data.size,'position':list(light.location)},
  'exposure':scene.view_settings.exposure,'art_approval':False,'runtime_ready':False,
  'scope':'Visual candidate using existing complete PBR scans. Support rays and surface overlap only; not solid collision, final art acceptance, Roblox or FPS proof.'}
 (OUT/'RidgeQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
 print('RIDGE_QA='+json.dumps({'count':len(placed),'triangles':report['triangles_total'],'max_z':max(p['max_z'] for p in placed)}))
if __name__=='__main__':main()
