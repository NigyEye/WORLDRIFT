"""Normalize texture-free water UV only in a new v3 export; no rebaking."""
from pathlib import Path
import json,sys
import bpy
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

BASE=support.OUT/'baked_v3_2k_8s'
OUT=support.OUT/'baked_v3_wateruv'

def main():
    qa=json.loads((BASE/'ExportQA.json').read_text())
    assert support.sha(BASE/'RiparianSupport.glb')==qa['glb_sha256']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    assert bpy.ops.import_scene.gltf(filepath=str(BASE/'RiparianSupport.glb'))=={'FINISHED'}
    bpy.context.view_layer.update()
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
    source={o.name:support.triangles(o) for o in objects}
    water=bpy.data.objects['RiverRibbon_SCurve_DepthStudy']
    water_name=water.name
    assert not any(n.type=='TEX_IMAGE' for m in water.data.materials for n in m.node_tree.nodes), 'UV edit needs texture preservation policy'
    uv=water.data.uv_layers.active;assert uv
    low=[min(loop.uv[k] for loop in uv.data) for k in range(2)]
    high=[max(loop.uv[k] for loop in uv.data) for k in range(2)]
    assert all(high[k]>low[k] for k in range(2))
    for loop in uv.data:
        loop.uv=tuple((loop.uv[k]-low[k])/(high[k]-low[k]) for k in range(2))
    expected={o.name:support.triangles(o) for o in objects}
    for name in source:
        if name!=water.name:support.compare(source[name],expected[name])
    support.compare([[(p,None) for p,u in tri] for tri in source[water.name]],
                    [[(p,None) for p,u in tri] for tri in expected[water.name]])
    OUT.mkdir(exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    glb=OUT/'RiparianSupport.glb'
    assert bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT')=={'FINISHED'}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    assert bpy.ops.import_scene.gltf(filepath=str(glb))=={'FINISHED'}
    bpy.context.view_layer.update()
    final={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'};assert set(final)==set(expected)
    checks={name:support.compare(expected[name],support.triangles(o)) for name,o in final.items()}
    bounds=[list(loop.uv) for loop in final[water_name].data.uv_layers.active.data]
    assert all(-1e-6<=x<=1+1e-6 for pair in bounds for x in pair)
    assert support.sha(BASE/'RiparianSupport.glb')==qa['glb_sha256']
    report={'source_sha256':qa['source_sha256'],'source_glb_sha256':qa['glb_sha256'],'glb_sha256':support.sha(glb),
            'objects':checks,'water_uv_old_bounds':[low,high],'water_uv_in_0_1':True,'water_geometry_preserved':True,
            'soil_geometry_uv_preserved':True,'rebaked':False,'materials_visual_passed':False,'studio_imported':False,
            'scope':'Only untextured water UV normalized; fresh import geometry/UV checks. Post-edit material/render equivalence still requires review.'}
    (OUT/'ExportQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('WATER_UV_FIXED',flush=True)

if __name__=='__main__':main()
