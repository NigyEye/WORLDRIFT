"""Inventory exact Blender support/vegetation/obstacle transforms for scene transfer."""
from pathlib import Path
import hashlib,json,struct,sys
import bpy
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

GROUPS={'support':('ShoreLoft_','OuterSoil_','SakuraSoil_','RiverBed_','RiverRibbon_'),
        'riparian':('RiparianPatch_',),'meadow':('MeadowPatch_',),
        'obstacles':('ScannedRock_','CoastalCliff_','RidgeBoulder_','MidgroundOutcrop_')}

def mesh_hash(mesh):
    h=hashlib.sha256()
    for v in mesh.vertices:h.update(struct.pack('<3f',*v.co))
    for face in mesh.polygons:
        h.update(struct.pack('<I',len(face.vertices)))
        h.update(struct.pack('<'+'I'*len(face.vertices),*face.vertices))
    for layer in mesh.uv_layers:
        h.update(layer.name.encode())
        for loop in layer.data:h.update(struct.pack('<2f',*loop.uv))
    return h.hexdigest()

def main():
    source_sha=support.sha(support.SOURCE)
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE));bpy.context.view_layer.update()
    groups={key:[] for key in GROUPS};hashes={}
    for obj in sorted(bpy.context.scene.objects,key=lambda o:o.name):
        if obj.type!='MESH':continue
        group=next((key for key,prefixes in GROUPS.items() if obj.name.startswith(prefixes)),None)
        if group is None:continue
        mesh=obj.data
        if mesh.name not in hashes:hashes[mesh.name]=mesh_hash(mesh)
        mesh.calc_loop_triangles()
        corners=[obj.matrix_world@Vector(p) for p in obj.bound_box]
        groups[group].append({'name':obj.name,'mesh':mesh.name,'mesh_geometry_uv_sha256':hashes[mesh.name],
                              'world_matrix':[list(row) for row in obj.matrix_world],
                              'world_bounds':[[min(p[k] for p in corners) for k in range(3)],[max(p[k] for p in corners) for k in range(3)]],
                              'triangles':len(mesh.loop_triangles),'vertices':len(mesh.vertices),
                              'materials':[m.name if m else None for m in mesh.materials]})
    assert len(groups['support'])==7 and len(groups['riparian'])==12
    assert groups['meadow'] and groups['obstacles']
    assert support.sha(support.SOURCE)==source_sha
    summary={key:{'objects':len(rows),'unique_meshes':len({r['mesh'] for r in rows}),
                  'placed_triangles':sum(r['triangles'] for r in rows)} for key,rows in groups.items()}
    report={'source_sha256':source_sha,'source_preserved':True,'groups':groups,'summary':summary,
            'coordinates':'Blender world; relative Roblox = (x,z,-y), then lobby origin (0,400,0). GLB Y-up already converts axes; do not convert twice.',
            'studio_verified':False,'scope':'Exact source mesh/UV identity and obstacle placements. Not asset export, collision proof in game, wind or full scene inventory.'}
    (support.OUT/'SceneTransferManifest.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('TRANSFER_INVENTORY '+json.dumps(summary),flush=True)

if __name__=='__main__':main()
