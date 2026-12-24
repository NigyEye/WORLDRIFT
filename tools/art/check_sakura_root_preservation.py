import bpy, json, math, os, sys
from mathutils import Vector, kdtree
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
root=args[0] if args else r'C:\Users\iliam\Documents\Codex\2026-11-12\djn\CombatCore'
source=os.path.join(root,'assets','environment','user_sakura_v2','Sakura.blend')
new=os.path.join(root,'assets','environment','user_sakura_v2','root_rebuild','SakuraRootRebuild.blend')
out=os.path.join(root,'assets','environment','user_sakura_v2','root_rebuild','RootPreservationCheck.json')
cut=0.4037072449922562
# Source data are loaded from source file as a library, while current file remains candidate.
with bpy.data.libraries.load(source, link=False) as (data_from,data_to):
 data_to.objects=['Trunk']
src=data_to.objects[0]
if not src: raise RuntimeError('source Trunk library object missing')
candidate=bpy.data.objects.get('Trunk')
if not candidate: raise RuntimeError('candidate Trunk missing')
source_pts=[src.matrix_world@v.co for v in src.data.vertices if (src.matrix_world@v.co).z>=cut]
new_pts=[candidate.matrix_world@v.co for v in candidate.data.vertices]
tree=kdtree.KDTree(len(new_pts))
for i,p in enumerate(new_pts): tree.insert(p,i)
tree.balance()
deltas=[tree.find(p)[2] for p in source_pts]
report={'source_blend':source,'candidate_blend':new,'cut_z':cut,'method':'For each source Trunk vertex at world Z >= cut, nearest candidate Trunk vertex Euclidean distance; no total-count/bbox inference.','source_vertices_checked':len(source_pts),'max_nearest_delta':max(deltas,default=None),'mean_nearest_delta':sum(deltas)/len(deltas) if deltas else None,'exact_vertex_matches_epsilon_1e-7':sum(d<=1e-7 for d in deltas),'top_preservation':'PASS' if deltas and max(deltas)<=1e-7 else 'FAIL'}
with open(out,'w',encoding='utf8') as f: json.dump(report,f,indent=2)
print(json.dumps(report))
