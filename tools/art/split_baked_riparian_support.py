"""Split baked support GLB by authored object, preserving geometry/UV and pixels."""
from pathlib import Path
import hashlib,json,sys,argparse
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

BASE=support.OUT/'baked_v1'
OUT=BASE/'parts'

def images(objects):
    result=set()
    for obj in objects:
        for mat in obj.data.materials:
            if not mat or not mat.use_nodes:continue
            for node in mat.node_tree.nodes:
                if node.type=='TEX_IMAGE' and node.image:
                    im=node.image; pixels=np.empty(len(im.pixels),dtype=np.float32);im.pixels.foreach_get(pixels)
                    result.add((tuple(im.size),im.colorspace_settings.name,hashlib.sha256(pixels.tobytes()).hexdigest()))
    return result

def main():
    global BASE,OUT
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--variant',choices=['baked_v1','baked_v3_2k_8s','baked_v3_wateruv'],default='baked_v1')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    BASE=support.OUT/args.variant;OUT=BASE/'parts'
    before=support.sha(BASE/'RiparianSupport.glb')
    qa=json.loads((BASE/'ExportQA.json').read_text())
    assert before==qa['glb_sha256']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(BASE/'RiparianSupport.glb'));bpy.context.view_layer.update()
    objects=sorted([o for o in bpy.context.scene.objects if o.type=='MESH'],key=lambda o:o.name)
    assert {o.name for o in objects}==set(qa['objects'])
    source={o.name:support.triangles(o) for o in objects}
    expected_images={o.name:images([o]) for o in objects}
    OUT.mkdir(exist_ok=True)
    files=[]
    for obj in objects:
        bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
        file=OUT/(obj.name+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT')
        assert file.stat().st_size<=20_000_000, 'part too large for MCP'
        files.append({'object':obj.name,'file':file.name,'bytes':file.stat().st_size,'sha256':support.sha(file)})
    bpy.ops.wm.read_factory_settings(use_empty=True)
    checks={}
    for entry in files:
        old=set(bpy.context.scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(OUT/entry['file']));bpy.context.view_layer.update()
        imported=[o for o in bpy.context.scene.objects if o not in old and o.type=='MESH']
        assert len(imported)==1 and imported[0].name==entry['object']
        obj=imported[0];check=support.compare(source[obj.name],support.triangles(obj))
        assert expected_images[obj.name]==images(imported), 'texture pixels or color space changed'
        checks[obj.name]={**check,'texture_pixels_and_color_space_preserved':True}
    assert support.sha(BASE/'RiparianSupport.glb')==before
    report={'source_glb_sha256':before,'source_preserved':True,'parts':files,'checks':checks,
            'all_parts_under_mcp_limit':True,'runtime_imported':False,'visual_review':'separate material review required',
            'scope':'Split-object fresh Blender reimport: bijective geometry/UV, referenced texture pixel and color-space sets. Material graph equivalence and Studio import not verified.'}
    (OUT/'SplitQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('SPLIT_PARTS_VERIFIED',flush=True)

if __name__=='__main__':main()
