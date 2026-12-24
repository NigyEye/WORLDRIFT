"""Export seven shared obstacle meshes and exact 72-instance authored layout."""
from pathlib import Path
import json,sys
import bpy
from mathutils import Matrix
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

OUT=support.OUT/'obstacles'

def main():
    manifest=json.loads((support.OUT/'SceneTransferManifest.json').read_text())
    assert support.sha(support.SOURCE)==manifest['source_sha256']
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE));bpy.context.view_layer.update()
    rows=manifest['groups']['obstacles'];templates={};placements=[]
    OUT.mkdir(exist_ok=True)
    for row in rows:
        obj=bpy.data.objects[row['name']]
        assert [list(r) for r in obj.matrix_world]==row['world_matrix']
        assert [m.name if m else None for m in obj.data.materials]==row['materials']
        # Object material overrides would require a distinct template variant.
        assert all(slot.link=='DATA' for slot in obj.material_slots)
        key=row['mesh_geometry_uv_sha256']
        if key not in templates:
            clone=obj.copy();clone.data=obj.data.copy();clone.name='ObstacleTemplate_'+str(len(templates)+1)
            clone.matrix_world=Matrix.Identity(4);bpy.context.scene.collection.objects.link(clone)
            bpy.context.view_layer.update()
            templates[key]={'object':clone,'source_geometry':support.triangles(clone),'source_mesh':row['mesh'],
                            'source_materials':row['materials']}
        assert templates[key]['source_materials']==row['materials'], 'same geometry with different materials needs variant'
        placements.append({'name':row['name'],'template':templates[key]['object'].name,'world_matrix':row['world_matrix']})
    files=[]
    for key,entry in templates.items():
        obj=entry['object'];bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
        file=OUT/(obj.name+'.glb')
        bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT')
        assert file.stat().st_size<=20_000_000
        files.append({'name':obj.name,'file':file.name,'source_mesh':entry['source_mesh'],'source_geometry_uv_sha256':key,
                      'bytes':file.stat().st_size,'sha256':support.sha(file)})
    source={entry['object'].name:entry['source_geometry'] for entry in templates.values()}
    bpy.ops.wm.read_factory_settings(use_empty=True);checks={}
    for entry in files:
        old=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(OUT/entry['file']));bpy.context.view_layer.update()
        objects=[o for o in bpy.context.scene.objects if o not in old and o.type=='MESH']
        assert len(objects)==1 and objects[0].name==entry['name']
        checks[entry['name']]=support.compare(source[entry['name']],support.triangles(objects[0]))
    assert support.sha(support.SOURCE)==manifest['source_sha256']
    report={'source_sha256':manifest['source_sha256'],'source_preserved':True,'templates':files,'placements':placements,'geometry_uv_checks':checks,
            'coordinate_contract':'Template vertices in original Blender local coordinates, matrix identity. Apply instance world_matrix once; GLB Y-up already converts axes. Studio importer unit scale still requires verification.',
            'runtime_verified':False,'materials_visual_verified':False,
            'scope':'Native template geometry/UV reimport and exact source layout. Not rendered material equivalence, Studio placement, vertex colors, collision or FPS proof.'}
    (OUT/'ExportQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('OBSTACLE_TEMPLATES_VERIFIED '+json.dumps({'templates':len(files),'instances':len(placements),'max_bytes':max(r['bytes'] for r in files)}),flush=True)

if __name__=='__main__':main()
