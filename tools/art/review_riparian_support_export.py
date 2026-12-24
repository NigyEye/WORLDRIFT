"""Render original vs reimported support materials under identical scene lighting."""
from pathlib import Path
import hashlib,json
import bpy

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'assets/environment/cliff_study/qa/riparian_bank/subclusters_v3'
SOURCE=BASE/'RiparianBankStudy.blend'
OUT=BASE/'export/support'
DETAIL=False
NORMALS_OFF=False
USE_PARTS=False

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    source_sha=sha(SOURCE)
    qa=json.loads((OUT/'ExportQA.json').read_text())
    assert qa['source_sha256']==source_sha and qa['glb_sha256']==sha(OUT/'RiparianSupport.glb')
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE));scene=bpy.context.scene
    original={name:bpy.data.objects[name] for name in qa['objects']}
    if DETAIL:
        from mathutils import Vector
        camera=scene.camera.copy();camera.data=scene.camera.data.copy();scene.collection.objects.link(camera)
        camera.location=(-38,5,1)
        camera.rotation_euler=(Vector((-66,32,-11.7))-camera.location).to_track_quat('-Z','Y').to_euler()
        camera.data.lens=32;scene.camera=camera
    scene.render.threads_mode='FIXED';scene.render.threads=2
    scene.cycles.device='CPU';scene.cycles.samples=8;scene.cycles.use_denoising=True
    scene.render.resolution_x=800;scene.render.resolution_y=450;scene.render.resolution_percentage=100
    scene.render.image_settings.file_format='JPEG';scene.render.image_settings.color_mode='RGB';scene.render.image_settings.quality=90
    prefix=('Detail' if DETAIL else 'Materials')+('NormalsOff' if NORMALS_OFF else '')
    scene.render.filepath=str(OUT/(prefix+'Original.jpg'));bpy.ops.render.render(write_still=True)
    before=set(scene.objects)
    if USE_PARTS:
        split=json.loads((OUT/'parts/SplitQA.json').read_text())
        assert split['source_glb_sha256']==qa['glb_sha256']
        for entry in split['parts']:
            path=OUT/'parts'/entry['file']
            assert sha(path)==entry['sha256']
            assert bpy.ops.import_scene.gltf(filepath=str(path))=={'FINISHED'}
    else:
        assert bpy.ops.import_scene.gltf(filepath=str(OUT/'RiparianSupport.glb'))=={'FINISHED'}
    bpy.context.view_layer.update()
    imported=[o for o in scene.objects if o not in before and o.type=='MESH']
    assert len(imported)==len(original)
    mapping={}
    for obj in imported:
        candidates=[name for name in original if obj.name==name or obj.name.startswith(name+'.')]
        assert len(candidates)==1,(obj.name,candidates)
        name=candidates[0];assert name not in mapping
        mapping[name]=obj.name
    assert set(mapping)==set(original)
    if NORMALS_OFF:
        for obj in imported:
            if obj.name.startswith('RiverRibbon_'):continue
            for mat in obj.data.materials:
                if not mat or not mat.use_nodes:continue
                for shader in [n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED']:
                    for link in list(shader.inputs['Normal'].links):mat.node_tree.links.remove(link)
    for obj in original.values():obj.hide_render=True
    scene.render.filepath=str(OUT/(prefix+'Reimport.jpg'));bpy.ops.render.render(write_still=True)
    assert sha(SOURCE)==source_sha
    report={'source_sha256':source_sha,'glb_sha256':qa['glb_sha256'],'source_preserved':True,
            'same_camera_and_lighting':True,'diagnostic_normal_maps_disabled':NORMALS_OFF,'replaced_objects':mapping,'render_sha256':{f:sha(OUT/f) for f in [prefix+'Original.jpg',prefix+'Reimport.jpg']},
            'reviewed_split_parts':split['parts'] if USE_PARTS else None,
            'art_verdict':'PENDING_INSPECTION','canonical_modified':False,'studio_imported':False}
    (OUT/(prefix+'Review.json')).write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('MATERIAL_COMPARISON_RENDERED',flush=True)

if __name__=='__main__':main()
