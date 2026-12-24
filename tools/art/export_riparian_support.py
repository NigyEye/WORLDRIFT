"""Export matching soil/bed/water surfaces; verify triangle geometry and UVs natively.

Run in disposable Blender. Does not upload assets or modify the source blend/place.
"""
from pathlib import Path
import hashlib, itertools, json, sys
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'assets/environment/cliff_study/qa/riparian_bank/subclusters_v3'
SOURCE=BASE/'RiparianBankStudy.blend'
OUT=BASE/'export/support'
sys.path.insert(0,str(Path(__file__).parent))
import landscape_grass_patches as grass

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()

def triangles(obj):
    mesh=obj.data; mesh.calc_loop_triangles(); uv=mesh.uv_layers.active
    result=[]
    for tri in mesh.loop_triangles:
        corners=[]
        for li in tri.loops:
            p=obj.matrix_world@mesh.vertices[mesh.loops[li].vertex_index].co
            corners.append((tuple(p),tuple(uv.data[li].uv) if uv else None))
        result.append(corners)
    return result

def compare(source,actual):
    assert len(source)==len(actual), 'triangle count changed'
    tree=KDTree(len(actual))
    for i,tri in enumerate(actual): tree.insert(sum((Vector(p) for p,u in tri),Vector())/3,i)
    tree.balance(); used=set(); max_p=max_uv=0.
    for tri in source:
        center=sum((Vector(p) for p,u in tri),Vector())/3
        matched=None
        for _,index,_ in tree.find_range(center,1e-4):
            if index in used: continue
            for perm in itertools.permutations(actual[index]):
                pe=max((Vector(a[0])-Vector(b[0])).length for a,b in zip(tri,perm))
                if pe>1e-4: continue
                if any((a[1] is None)!=(b[1] is None) for a,b in zip(tri,perm)): continue
                ue=max((max(abs(x-y) for x,y in zip(a[1],b[1])) if a[1] is not None else 0) for a,b in zip(tri,perm))
                if ue<=1e-5: matched=(index,pe,ue); break
            if matched: break
        assert matched is not None, 'triangle geometry/UV correspondence lost'
        used.add(matched[0]);max_p=max(max_p,matched[1]);max_uv=max(max_uv,matched[2])
    assert len(used)==len(actual), 'triangle matching is not bijective'
    return {'triangles':len(source),'max_position_error':max_p,'max_uv_error':max_uv,'bijective_triangle_match':True}

def main():
    before=sha(SOURCE)
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE));bpy.context.view_layer.update()
    objects=sorted([o for o in bpy.context.scene.objects if o.type=='MESH' and
                    (o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_')) or o.name in ('RiverBed_Gravel','RiverRibbon_SCurve_DepthStudy'))],key=lambda o:o.name)
    expected={'ShoreLoft_-1','ShoreLoft_1','OuterSoil_-1','OuterSoil_1','RiverBed_Gravel','RiverRibbon_SCurve_DepthStudy'}
    assert expected<={o.name for o in objects}
    source={o.name:triangles(o) for o in objects}
    qa=json.loads((BASE/'RiparianQA.json').read_text())
    OUT.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    glb=OUT/'RiparianSupport.glb'
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb));bpy.context.view_layer.update()
    imported={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
    assert set(imported)==set(source), 'support inventory changed'
    metrics={name:compare(source[name],triangles(o)) for name,o in imported.items()}
    soil=[grass.surface(o) for name,o in imported.items() if name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
    count=0;maximum=0.
    for patch in qa['new_vegetation']['patches']:
        for x,y,z in patch['root_anchors_world']:
            hit=grass.probe(soil,x,y);assert hit is not None,'root lost support'
            error=abs(hit[0].z-(z+patch['root_burial_studs']))
            assert error<=1e-4,'root height changed during export'
            maximum=max(maximum,error);count+=1
    assert count==97
    assert sha(SOURCE)==before,'source modified'
    report={'source_sha256':before,'source_preserved':True,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,
            'objects':metrics,'root_anchors_checked':count,'maximum_root_height_error':maximum,
            'geometry_uv_and_roots_passed':True,'materials_visual_passed':False,'roblox_imported':False,
            'scope':'Fresh native GLB reimport triangle/UV bijection and 97 root-anchor rays. Shader equivalence, water rendering, wind and Studio scale not verified.'}
    (OUT/'ExportQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('SUPPORT_EXPORT_VERIFIED '+json.dumps({k:v for k,v in report.items() if k!='objects'}),flush=True)

if __name__=='__main__':main()
