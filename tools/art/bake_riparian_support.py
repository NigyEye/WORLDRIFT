"""Bake composite soil PBR in memory, export and verify, without changing source."""
from pathlib import Path
import json,sys,argparse
import bpy

sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

OUT=support.OUT/'baked_v2'
RESOLUTION=1024
SAMPLES=1

def freeze_uv(material,name):
    nodes=material.node_tree.nodes;links=material.node_tree.links
    uv=nodes.new('ShaderNodeUVMap');uv.uv_map=name
    for node in list(nodes):
        if node.type=='TEX_IMAGE' and not node.inputs['Vector'].is_linked:
            links.new(uv.outputs['UV'],node.inputs['Vector'])
        if node.type=='TEX_COORD':
            for link in list(node.outputs['UV'].links):
                socket=link.to_socket;links.remove(link);links.new(uv.outputs['UV'],socket)

def bake(obj):
    mesh=obj.data
    old_uv=mesh.uv_layers.active
    assert old_uv is not None
    old_name=old_uv.name
    for i,material in enumerate(list(mesh.materials)):
        mesh.materials[i]=material.copy();freeze_uv(mesh.materials[i],old_name)
    atlas=mesh.uv_layers.new(name='ExportAtlas');mesh.uv_layers.active=atlas
    # Bake can rebuild CustomData storage. Keep a plain name across bake calls,
    # never a retained RNA pointer into the old UV attribute allocation.
    atlas_name=atlas.name
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=.025,scale_to_bounds=True)
    bpy.ops.object.mode_set(mode='OBJECT')
    # Editing/packing a UV layer does not make it the render tangent basis.
    # All source sampling is pinned to its original UV names above/in materials.
    mesh.uv_layers[atlas_name].active_render=True
    images={}
    for kind,bake_type in [('Color','DIFFUSE'),('Normal','NORMAL'),('Roughness','ROUGHNESS')]:
        image=bpy.data.images.new(obj.name+'_'+kind,width=RESOLUTION,height=RESOLUTION,alpha=False)
        if kind!='Color':image.colorspace_settings.name='Non-Color'
        targets=[]
        for material in mesh.materials:
            nodes=material.node_tree.nodes
            for node in nodes:node.select=False
            target=nodes.new('ShaderNodeTexImage');target.image=image;target.select=True;nodes.active=target
            targets.append((material,target))
        options={'type':bake_type,'uv_layer':atlas_name,'margin':12,'use_clear':True}
        if kind=='Color':options['pass_filter']={'COLOR'}
        if kind=='Normal':options['normal_space']='TANGENT'
        bpy.ops.object.bake(**options)
        image.filepath_raw=str(OUT/(obj.name+'_'+kind+'.png'));image.file_format='PNG';image.save();image.pack()
        images[kind]=image
        for material,target in targets:material.node_tree.nodes.remove(target)
        print('BAKED '+obj.name+' '+kind,flush=True)
    mat=bpy.data.materials.new(obj.name+'_ExportPBR');mat.use_nodes=True
    nodes=mat.node_tree.nodes;links=mat.node_tree.links;shader=nodes.get('Principled BSDF')
    for kind,socket in [('Color','Base Color'),('Roughness','Roughness')]:
        tex=nodes.new('ShaderNodeTexImage');tex.image=images[kind];links.new(tex.outputs['Color'],shader.inputs[socket])
    tex=nodes.new('ShaderNodeTexImage');tex.image=images['Normal'];normal=nodes.new('ShaderNodeNormalMap')
    links.new(tex.outputs['Color'],normal.inputs['Color']);links.new(normal.outputs['Normal'],shader.inputs['Normal'])
    mesh.materials.clear();mesh.materials.append(mat)
    for face in mesh.polygons:face.material_index=0
    for name in [layer.name for layer in mesh.uv_layers]:
        if name!='ExportAtlas':mesh.uv_layers.remove(mesh.uv_layers[name])
    mesh.uv_layers.active=mesh.uv_layers['ExportAtlas'];mesh.uv_layers.active.active_render=True

def main():
    global OUT,RESOLUTION,SAMPLES
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--pilot',choices=['ShoreLoft_-1'])
    parser.add_argument('--quality',choices=['standard','high'],default='standard')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    if args.quality=='high':
        OUT=support.OUT/'baked_v3_2k_8s';RESOLUTION=2048;SAMPLES=8
    if args.pilot:
        OUT=support.OUT/'baked_pilot_2k_8s';RESOLUTION=2048;SAMPLES=8
    before=support.sha(support.SOURCE)
    source_qa=json.loads((support.OUT/'ExportQA.json').read_text())
    assert before==source_qa['source_sha256']
    OUT.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE));scene=bpy.context.scene
    scene.render.engine='CYCLES';scene.render.threads_mode='FIXED';scene.render.threads=2
    scene.cycles.device='CPU';scene.cycles.samples=SAMPLES;scene.render.bake.use_selected_to_active=False
    objects=[bpy.data.objects[name] for name in source_qa['objects'] if not args.pilot or name==args.pilot]
    positions={o.name:[tuple(v.co) for v in o.data.vertices] for o in objects}
    reused=[]
    for o in scene.objects:o.hide_render=True
    for obj in objects:
        if obj.name=='RiverRibbon_SCurve_DepthStudy':continue
        if args.quality=='high' and not args.pilot and obj.name=='ShoreLoft_-1':
            pilot=support.OUT/'baked_pilot_2k_8s'
            evidence=json.loads((pilot/'ExportQA.json').read_text())
            assert evidence['source_sha256']==before and evidence['resolution']==RESOLUTION and evidence['samples']==SAMPLES
            assert support.sha(pilot/'RiparianSupport.glb')==evidence['glb_sha256']
            original=support.triangles(obj);old=set(scene.objects)
            bpy.ops.import_scene.gltf(filepath=str(pilot/'RiparianSupport.glb'));bpy.context.view_layer.update()
            imported=[o for o in scene.objects if o not in old and o.type=='MESH'];assert len(imported)==1
            new=imported[0]
            support.compare([[(p,None) for p,u in tri] for tri in original],
                            [[(p,None) for p,u in tri] for tri in support.triangles(new)])
            obj.data=new.data.copy();obj.matrix_world=new.matrix_world.copy()
            bpy.data.objects.remove(new,do_unlink=True)
            reused.append({'object':obj.name,'pilot_glb_sha256':evidence['glb_sha256']})
            print('REUSED_VERIFIED_PILOT '+obj.name,flush=True)
            continue
        bpy.ops.object.select_all(action='DESELECT');obj.hide_render=False;obj.select_set(True);bpy.context.view_layer.objects.active=obj
        bake(obj);obj.hide_render=True
        assert positions[obj.name]==[tuple(v.co) for v in obj.data.vertices]
    for obj in objects:obj.hide_render=False
    bpy.context.view_layer.update()
    source={o.name:support.triangles(o) for o in objects}
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:obj.select_set(True)
    glb=OUT/'RiparianSupport.glb'
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,export_yup=True,export_materials='EXPORT')
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(glb));bpy.context.view_layer.update()
    imported={o.name:o for o in bpy.context.scene.objects if o.type=='MESH'}
    assert set(imported)==set(source)
    metrics={name:support.compare(source[name],support.triangles(obj)) for name,obj in imported.items()}
    assert support.sha(support.SOURCE)==before
    report={'source_sha256':before,'source_preserved':True,'glb_sha256':support.sha(glb),'objects':metrics,
            'geometry_unchanged_during_bake':True,'maps_per_soil':3,'resolution':RESOLUTION,'samples':SAMPLES,'soil_objects_baked':sum(o!='RiverRibbon_SCurve_DepthStudy' for o in source),
            'export_atlas_is_render_uv_during_bake':True,
            'reused_verified_pilots':reused,
            'fresh_reimport_geometry_uv_passed':True,'materials_visual_passed':False,'studio_imported':False,
            'scope':'Baked soil albedo/normal/roughness with new atlas. Visual review pending; water unchanged.'}
    (OUT/'ExportQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('BAKED_SUPPORT_EXPORTED',flush=True)

if __name__=='__main__':main()
