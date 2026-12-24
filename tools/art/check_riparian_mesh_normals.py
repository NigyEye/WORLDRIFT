"""Check geometric corner normals across source -> baked GLB, separately from maps."""
from pathlib import Path
import json,sys
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree
import math
sys.path.insert(0,str(Path(__file__).parent))
import export_riparian_support as support

BASE=support.OUT/'baked_v1'

def records(obj):
    mesh=obj.data;mesh.calc_loop_triangles()
    normal_matrix=obj.matrix_world.to_3x3().inverted().transposed()
    result=[]
    for tri in mesh.loop_triangles:
        corners=[]
        for li in tri.loops:
            pos=obj.matrix_world@mesh.vertices[mesh.loops[li].vertex_index].co
            normal=(normal_matrix@mesh.corner_normals[li].vector).normalized()
            corners.append((tuple(pos),tuple(normal)))
        result.append(corners)
    return result

def main():
    qa=json.loads((BASE/'ExportQA.json').read_text())
    assert support.sha(support.SOURCE)==qa['source_sha256']
    assert support.sha(BASE/'RiparianSupport.glb')==qa['glb_sha256']
    bpy.ops.wm.open_mainfile(filepath=str(support.SOURCE));bpy.context.view_layer.update()
    source={name:records(bpy.data.objects[name]) for name in qa['objects']}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(BASE/'RiparianSupport.glb'));bpy.context.view_layer.update()
    result={}
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH':continue
        try:
            metric=support.compare(source[obj.name],records(obj))
            result[obj.name]={'passed':True,'maximum_normal_component_error':metric['max_uv_error'],'triangles':metric['triangles']}
        except AssertionError as error:
            actual=records(obj)
            # Separate topology/position failures from the normal-component gate.
            geom=support.compare([[(p,None) for p,n in tri] for tri in source[obj.name]],
                                 [[(p,None) for p,n in tri] for tri in actual])
            corners=[corner for tri in actual for corner in tri]
            tree=KDTree(len(corners))
            for i,(p,n) in enumerate(corners):tree.insert(p,i)
            tree.balance();angles=[]
            for tri in source[obj.name]:
                for p,n in tri:
                    candidates=tree.find_range(p,1e-4);assert candidates
                    cosine=max(Vector(n).dot(Vector(corners[i][1])) for _,i,_ in candidates)
                    angles.append(math.degrees(math.acos(max(-1,min(1,cosine)))))
            angles.sort()
            result[obj.name]={'passed':False,'error':str(error),'position_triangle_gate':geom,
                              'nearest_corner_angle_max_degrees':max(angles),
                              'nearest_corner_angle_p95_degrees':angles[int(.95*(len(angles)-1))],
                              'angle_scope':'Nearest matching position, best normal among coincident corners; diagnostic only, not a bijective normal proof.'}
    assert set(result)==set(source)
    report={'source_sha256':qa['source_sha256'],'glb_sha256':qa['glb_sha256'],'objects':result,
            'passed':all(r['passed'] for r in result.values()),
            'scope':'Geometric corner normals only, not tangent normal-map shading or material fidelity.'}
    (BASE/'MeshNormalsQA.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    print('MESH_NORMAL_AUDIT '+json.dumps(report),flush=True)

if __name__=='__main__':main()
