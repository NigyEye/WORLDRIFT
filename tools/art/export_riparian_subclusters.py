"""Export accepted riparian placement only, with fresh GLB reimport checks.

Run inside Blender in a disposable process; factory reset is intentional. No
network, uploads, canonical writes or source saves. CLI: --output-dir PATH.
"""
import argparse
from collections import Counter
import hashlib,json,math,struct,sys
from pathlib import Path
import bpy
from mathutils.kdtree import KDTree
from mathutils import Matrix,Vector,Quaternion

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/'assets/environment/cliff_study/qa/riparian_bank/subclusters_v3'
SOURCE=BASE/'RiparianBankStudy.blend'

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def records(objects):
    result={}
    for obj in objects:
        mesh=obj.data;mesh.calc_loop_triangles()
        color=mesh.color_attributes.get('Color')
        if color is None or color.domain not in ('POINT','CORNER'):raise ValueError('Missing source/reimport vertex Color')
        corners=[]
        for tri in mesh.loop_triangles:
            for li in tri.loops:
                loop=mesh.loops[li];p=obj.matrix_world@mesh.vertices[loop.vertex_index].co
                c=color.data[loop.vertex_index if color.domain=='POINT' else li].color
                if not all(math.isfinite(v) for v in (*p,*c)):raise ValueError('Nonfinite position/color')
                corners.append((tuple(p),tuple(c)))
        result[obj.name]={'corners':corners,'triangles':len(mesh.loop_triangles),
                          'native_vertices':len(mesh.vertices),'color_data_type':color.data_type,'color_domain':color.domain,'matrix':[list(row) for row in obj.matrix_world]}
    return result

def compare(source,actual, require_color=True):
    # Use triangle-corner records: glTF may split vertices without changing geometry.
    a=source['corners'];b=actual['corners']
    if len(a)!=len(b):raise ValueError('Triangle-corner count changed')
    tree=KDTree(len(b))
    for i,(p,c) in enumerate(b):tree.insert(p,i)
    tree.balance();max_position=0.;max_color=0.
    for p,c in a:
        matches=tree.find_range(p,1e-4)
        if not matches:raise ValueError('Reimport world vertex lies beyond 1e-4 tolerance')
        chosen=min(matches,key=lambda item:max(abs(x-y) for x,y in zip(c,b[item[1]][1])))
        color_error=max(abs(x-y) for x,y in zip(c,b[chosen[1]][1]));max_color=max(max_color,color_error);max_position=max(max_position,chosen[2])
        if require_color and color_error>1e-5:raise ValueError(f'Reimport vertex color error={color_error:.12g} beyond1e-5; source_type={source["color_data_type"]}, import_type={actual["color_data_type"]}, source_rgba={c}, imported_rgba={b[chosen[1]][1]}')
    # Bidirectional matching prevents an extra displaced corner passing only one-way.
    reverse=KDTree(len(a))
    for i,(p,_) in enumerate(a):reverse.insert(p,i)
    reverse.balance()
    if max(reverse.find(p)[2] for p,_ in b)>1e-4:raise ValueError('Unexpected reimport position')
    bbox=lambda items:[[min(p[k] for p,c in items) for k in range(3)],[max(p[k] for p,c in items) for k in range(3)]]
    ba,bb=bbox(a),bbox(b);bounds_error=max(abs(x-y) for aa,ab in zip(ba,bb) for x,y in zip(aa,ab))
    if bounds_error>1e-4:raise ValueError('World bounds changed')
    return {'triangle_corners':len(a),'maximum_position_error':max_position,'maximum_color_error':max_color,
            'maximum_world_bounds_error':bounds_error,'source_world_bounds':ba,'reimport_world_bounds':bb,
            'source_color_data_type':source['color_data_type'],'reimport_color_data_type':actual['color_data_type'],
            'source_color_domain':source['color_domain'],'reimport_color_domain':actual['color_domain'],
            'source_native_vertices':source['native_vertices'],'reimport_native_vertices':actual['native_vertices'],
            'position_color_quantized_6dp_multiset_equal':Counter(tuple(round(v,6) for v in (*p,*c)) for p,c in a)==Counter(tuple(round(v,6) for v in (*p,*c)) for p,c in b)}

def raw_glb_records(raw,doc):
    chunks={};offset=12
    while offset<len(raw):
        size,kind=struct.unpack_from('<II',raw,offset);offset+=8
        if offset+size>len(raw):raise ValueError('GLB chunk exceeds container')
        chunks[kind]=raw[offset:offset+size];offset+=size
    binary=chunks[0x004e4942]
    formats={5121:('B',1),5123:('H',2),5125:('I',4),5126:('f',4)}
    widths={'SCALAR':1,'VEC3':3,'VEC4':4}
    def accessor(index,float_required=False):
        a=doc['accessors'][index]
        if 'sparse' in a:raise ValueError('Sparse accessor unsupported in strict verifier')
        if float_required and a['componentType']!=5126:raise ValueError('Expected raw FLOAT position/color accessor')
        fmt,size=formats[a['componentType']];width=widths[a['type']]
        view=doc['bufferViews'][a['bufferView']]
        if view.get('buffer',0)!=0:raise ValueError('External buffer unsupported')
        start=view.get('byteOffset',0)+a.get('byteOffset',0);stride=view.get('byteStride',size*width)
        if stride<size*width:raise ValueError('Invalid accessor stride')
        if a['count'] and start+(a['count']-1)*stride+size*width>view.get('byteOffset',0)+view['byteLength']:raise ValueError('Accessor exceeds bufferView')
        return [struct.unpack_from('<'+fmt*width,binary,start+i*stride) for i in range(a['count'])]
    result={}
    def visit(index,parent,ancestors):
        if index in ancestors:raise ValueError('Cyclic GLB node tree')
        node=doc['nodes'][index]
        if 'matrix' in node:
            local=Matrix(tuple(tuple(node['matrix'][c*4+r] for c in range(4)) for r in range(4)))
        else:
            xyzw=node.get('rotation',[0,0,0,1]);q=Quaternion((xyzw[3],*xyzw[:3]))
            local=Matrix.Translation(Vector(node.get('translation',[0,0,0])))@q.to_matrix().to_4x4()@Matrix.Diagonal((*node.get('scale',[1,1,1]),1))
        world=parent@local
        if 'mesh' in node:
            name=node.get('name',doc['meshes'][node['mesh']].get('name'))
            if name in result:raise ValueError('Duplicate GLB mesh object name')
            corners=[];pbr=[];vertices=0
            for primitive in doc['meshes'][node['mesh']]['primitives']:
                if primitive.get('mode',4)!=4:raise ValueError('Expected triangle GLB primitive')
                positions=accessor(primitive['attributes']['POSITION'],True);colors=accessor(primitive['attributes']['COLOR_0'],True)
                if len(colors)!=len(positions):raise ValueError('GLB position/color count mismatch')
                indices=[v[0] for v in accessor(primitive['indices'])] if 'indices' in primitive else list(range(len(positions)))
                if len(indices)%3:raise ValueError('Invalid triangle indices')
                for i in indices:
                    p=world@Vector(positions[i]);c=colors[i]
                    # Inverse of standard Blender -> +Y-up glTF (x,z,-y).
                    corners.append(((p.x,-p.z,p.y),tuple(c)+(1.,) if len(c)==3 else tuple(c)))
                vertices+=len(positions)
                pbr.append(doc['materials'][primitive['material']]['pbrMetallicRoughness'])
            result[name]={'corners':corners,'triangles':len(corners)//3,'native_vertices':vertices,
                          'color_data_type':'RAW_FLOAT','color_domain':'GLTF_VERTEX','pbr':pbr}
        for child in node.get('children',[]):visit(child,world,ancestors|{index})
    scene=doc['scenes'][doc.get('scene',0)]
    for index in scene['nodes']:visit(index,Matrix.Identity(4),set())
    return result

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--output-dir',type=Path,default=BASE/'export')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    out=args.output_dir.resolve()
    if out==BASE:raise ValueError('Export into a separate directory')
    qa=json.loads((BASE/'RiparianQA.json').read_text(encoding='utf-8-sig'));before=sha(SOURCE)
    if before!=qa['blend_sha256']:raise ValueError('Source blend does not match saved RiparianQA')
    vegetation=qa['new_vegetation']
    if vegetation['clumps']!=97 or vegetation['added_triangles']!=6111:raise ValueError('Unexpected accepted source counts')
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE));objects=sorted((o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('RiparianPatch_')),key=lambda o:o.name)
    expected={name for patch in vegetation['patches'] for name in patch['objects']}
    if len(objects)!=12 or {o.name for o in objects}!=expected:raise ValueError('Riparian object inventory changed')
    source=records(objects)
    source_pbr={}
    for obj in objects:
        factors=[]
        for material in obj.data.materials:
            shader=next(n for n in material.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
            factors.append({'baseColorFactor':([1.,1.,1.,1.] if shader.inputs['Base Color'].is_linked else list(shader.inputs['Base Color'].default_value)),
                            'roughnessFactor':shader.inputs['Roughness'].default_value,
                            'metallicFactor':shader.inputs['Metallic'].default_value})
        source_pbr[obj.name]=factors
    if sum(r['triangles'] for r in source.values())!=6111:raise ValueError('Actual source triangle count changed')
    roots=[root for patch in vegetation['patches'] for root in patch['root_anchors_world']]
    if len(roots)!=97:raise ValueError('Root metadata count changed')
    props=bpy.ops.export_scene.gltf.get_rna_type().properties
    options={'filepath':str(out/'RiparianSubclusters.glb'),'export_format':'GLB','use_selection':True,'export_yup':True,'export_materials':'EXPORT'}
    if 'export_vertex_color' in props:
        options['export_vertex_color']='MATERIAL'
        if 'export_all_vertex_colors' in props:options['export_all_vertex_colors']=True
    elif 'export_colors' in props:options['export_colors']=True
    else:raise ValueError('glTF exporter exposes no supported vertex-color option')
    if 'export_extras' in props:options['export_extras']=False
    out.mkdir(parents=True,exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(**options)
    glb=out/'RiparianSubclusters.glb';raw=glb.read_bytes()
    magic,version,length=struct.unpack_from('<III',raw)
    if magic!=0x46546c67 or version!=2 or length!=len(raw):raise ValueError('Invalid GLB container')
    size,kind=struct.unpack_from('<II',raw,12);doc=json.loads(raw[20:20+size])
    primitives=[p for m in doc.get('meshes',[]) for p in m.get('primitives',[])]
    if not primitives or any('COLOR_0' not in p['attributes'] for p in primitives):raise ValueError('GLB lost vertex colors')
    if any('pbrMetallicRoughness' not in m for m in doc.get('materials',[])):raise ValueError('GLB missing PBR material')
    raw_records=raw_glb_records(raw,doc)
    if set(raw_records)!=set(source):raise ValueError('Raw GLB mesh inventory changed')
    raw_metrics={name:compare(source[name],raw_records[name]) for name in source}
    for name,r in raw_records.items():
        if r['triangles']!=source[name]['triangles']:raise ValueError('Raw GLB triangle count changed')
        for pbr in r['pbr']:
            def same(expected):
                return (max(abs(a-b) for a,b in zip(pbr.get('baseColorFactor',[1,1,1,1]),expected['baseColorFactor']))<=1e-5
                        and abs(pbr.get('roughnessFactor',1)-expected['roughnessFactor'])<=1e-5
                        and abs(pbr.get('metallicFactor',1)-expected['metallicFactor'])<=1e-5)
            if not any(same(factor) for factor in source_pbr[name]):raise ValueError('Authored PBR factors changed')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import_options={'filepath':str(glb)}
    import_props=bpy.ops.import_scene.gltf.get_rna_type().properties
    if 'import_vertex_color' in import_props:
        identifiers={item.identifier for item in import_props['import_vertex_color'].enum_items}
        float_modes=identifiers.intersection({'FLOAT','FLOAT_COLOR'})
        if len(float_modes)==1:import_options['import_vertex_color']=next(iter(float_modes))
        else:raise ValueError(f'No unambiguous FLOAT import vertex color enum: {sorted(identifiers)}')
    bpy.ops.import_scene.gltf(**import_options)
    imported=[o for o in bpy.context.scene.objects if o.type=='MESH'];actual=records(imported)
    if set(actual)!=set(source):raise ValueError('Reimport object names/inventory changed')
    metrics={name:compare(source[name],actual[name],require_color=False) for name in source}
    # Geometry is mandatory. Only known default BYTE_COLOR precision loss is recorded.
    limited=[]
    for name,metric in metrics.items():
        if metric['maximum_color_error']>1e-5:
            if actual[name]['color_data_type']!='BYTE_COLOR':raise ValueError('Unexpected non-BYTE reimport color loss')
            limited.append(name)
    native_passed=not limited
    if sum(r['triangles'] for r in actual.values())!=6111:raise ValueError('Reimport triangle count changed')
    if sha(SOURCE)!=before:raise ValueError('Source blend changed during export')
    (out/'RootMetadata.json').write_text(json.dumps({'source_blend_sha256':before,'clumps':97,'patches':vegetation['patches'],'wind_ready':False},indent=2),encoding='utf-8')
    report={'source_blend_sha256':before,'source_preserved':True,'glb_sha256':sha(glb),'glb_bytes':glb.stat().st_size,
            'source_mesh_objects':len(source),'reimport_mesh_objects':len(actual),'triangles':6111,'clumps':97,
            'export_yup':True,'import_options':import_options,'vertex_color_export_options':{k:v for k,v in options.items() if 'color' in k},
            'glb_color_0_present_on_all_primitives':True,'raw_glb_float_verification_passed':True,'raw_glb_objects':raw_metrics,'authored_pbr_factors_verified':True,
            'fresh_reimport_geometry_passed':True,'fresh_reimport_passed':native_passed,'color_precision_limited':bool(limited),
            'native_byte_color_limited_objects':limited,'native_maximum_color_error':max(m['maximum_color_error'] for m in metrics.values()),
            'native_importer_limitation':'Default Blender 5.2 io_scene_gltf2/blender/imp/mesh.py creates BYTE_COLOR; no compatibility shim used', 'objects':metrics,
            'placement_art_review':'PASS_SOURCE_PLACEMENT_ONLY','art_approval':False,'runtime_ready':False,'wind_ready':False,
            'roblox_import_verified':False,'scope':'Local GLB native export and fresh Blender reimport; geometry world placement and vertex-color tolerance checks. No Roblox import, wind, collisions, device performance or full-scene approval.'}
    manifest={'asset':'RiparianSubclusters.glb','glb_sha256':sha(glb),'source_blend_sha256':before,
              'root_metadata':'RootMetadata.json','clumps':97,'triangles':6111,
              'scale_policy':{'mode':'raw_stud_numeric_coordinates','source_numeric_unit':'one Roblox stud',
                              'export_scale_applied':1.0,'glTF_physical_meter_interpretation_not_verified':True,
                              'alternative_physical_conversion':'0.28 meters per stud, applied once either to export copies or importer; never both'},
              'source_coordinates':'Blender=(Roblox X, -Roblox Z, Roblox Y)',
              'runtime_coordinates':'Vector3(source.x, source.z, -source.y) + lobbyOrigin',
              'lobby_origin_studs':[0,400,0],
              'required_before_attach':['Confirm actual Studio import scale using bounds in studs',
                                        'Compare model placement with the matching headland landscape; canonical river currently differs',
                                        'Verify soil roots and water/rock obstacles in the real target landscape'],
              'raw_glb_float_verification_passed':True,'native_reimport_color_precision_limited':bool(limited),
              'native_fresh_reimport_passed':native_passed,'roblox_import_verified':False,'runtime_ready':False,'wind_ready':False,
              'placement_art_review':'PASS_SOURCE_PLACEMENT_ONLY','export_reimport_checks':'ExportQA.json'}
    (out/'Manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
    (out/'ExportQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print(json.dumps({'glb':str(glb),'triangles':6111,'raw_glb_float_verification_passed':True,'fresh_reimport_passed':native_passed,'color_precision_limited':bool(limited)}),flush=True)
if __name__=='__main__':main()
