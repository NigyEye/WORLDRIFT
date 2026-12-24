"""Densified authored left-bank headland; caller opens fresh RiverBayStudy.

No save/render/import. Failed application requires reloading the source scene.
Ground seams use one source-XYZ field; submerged inner bed edge stays fixed.
"""
from pathlib import Path
import math,sys
import bpy
from mathutils import Vector
from river_bay_profile import kernel,MAX_KERNEL_SLOPE
from landscape_grass_patches import surface,probe
from bank_rock_contact import measure
from bank_promontory_geometry import _visibility
import river_bank_geometry as ground
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tests'))
from check_shore_folds import inspect

MAIN='ScannedRock_09_03_west_inner'

def _lerp(values,rows,cols,r,c):
    ri=min(int(r),rows-2);ci=min(int(c),cols-2);u,v=r-ri,c-ci
    a,b,d,e=values[ri*cols+ci],values[ri*cols+ci+1],values[(ri+1)*cols+ci],values[(ri+1)*cols+ci+1]
    # Preserve the original fixed A-C triangles, including concave quads.
    if v>=u:return a*(1-v)+b*(v-u)+e*u
    return a*(1-u)+e*v+d*(u-v)

def _subdivide(obj,cols):
    rows=81;factor=3;nr,nc=(rows-1)*factor+1,(cols-1)*factor+1
    old=obj.data
    if len(old.vertices)!=rows*cols or any(len(p.vertices)!=4 for p in old.polygons):raise ValueError('Expected source quad grid')
    points=[v.co.copy() for v in old.vertices]
    attrs={a.name:[d.value for d in a.data] for a in old.attributes if a.domain=='POINT' and a.data_type=='FLOAT'}
    vertices=[_lerp(points,rows,cols,r/factor,c/factor) for r in range(nr) for c in range(nc)]
    faces=[];parents=[]
    for r in range(nr-1):
        for c in range(nc-1):
            ri,ci=r//factor,c//factor;parent=old.polygons[ri*(cols-1)+ci]
            source_corners=[ri*cols+ci,ri*cols+ci+1,(ri+1)*cols+ci+1,(ri+1)*cols+ci]
            order=[source_corners.index(i) for i in parent.vertices]
            a=r*nc+c;corners=[a,a+1,a+nc+1,a+nc]
            faces.append(tuple(corners[k] for k in order));parents.append(parent)
    mesh=bpy.data.meshes.new(obj.name+'_HeadlandGrid');mesh.from_pydata(vertices,[],faces)
    for mat in old.materials:mesh.materials.append(mat)
    for poly,parent in zip(mesh.polygons,parents):poly.material_index=parent.material_index;poly.use_smooth=parent.use_smooth
    for name,values in attrs.items():
        attr=mesh.attributes.new(name,type='FLOAT',domain='POINT')
        for r in range(nr):
            for c in range(nc):attr.data[r*nc+c].value=_lerp(values,rows,cols,r/factor,c/factor)
    obj.data=mesh;mesh.update();obj['GridRows']=nr;obj['GridColumns']=nc
    ground.ground_uv(obj)
    return nr,nc

def _segment_distance(p,a,b):
    delta=b-a;t=max(0.,min(1.,(p-a).dot(delta)/delta.length_squared)) if delta.length_squared else 0.
    return (p-a-delta*t).length

def apply():
    scene=bpy.context.scene
    if scene.get('BankHeadlandApplied'):raise ValueError('Reload RiverBayStudy; headland already applied')
    shore=bpy.data.objects['ShoreLoft_-1'];outer=bpy.data.objects['OuterSoil_-1'];rock=bpy.data.objects[MAIN]
    rock_matrix=rock.matrix_world.copy()
    soil_objects=[o for o in scene.objects if o.type=='MESH' and o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
    old_soil=[surface(o) for o in soil_objects]
    contact_before={};affected=[]
    water=bpy.data.objects['RiverRibbon_SCurve_DepthStudy'];water_points=[water.matrix_world@v.co for v in water.data.vertices]
    level=sum(p.z for p in water_points)/len(water_points)
    def deformation(p):
        t=max(0.,min(1.,(p.z-(level-.30))/.70));fade=t*t*t*(10.+t*(-15.+6.*t))
        weight=kernel((p.x+73.)/16.)*kernel((p.y-44.)/20.)
        return Vector((5.*weight,0.,.65*weight*fade))
    for obj in scene.objects:
        if obj.type!='MESH' or not obj.name.startswith('ScannedRock_'):continue
        shape=surface(obj)
        if not any(deformation(obj.matrix_world@v.co).length>1e-7 for v in obj.data.vertices):continue
        affected.append(obj);contact_before[obj.name]=sum(len(shape['tree'].overlap(s['tree'])) for s in old_soil)
    original_bed=bpy.data.objects['RiverBed_Gravel'];bededge=[original_bed.matrix_world@original_bed.data.vertices[r*7].co for r in range(81)]
    right_shore=bpy.data.objects['ShoreLoft_1']
    right_edge=[right_shore.matrix_world@right_shore.data.vertices[r*9].co for r in range(81)]
    dimensions={shore.name:_subdivide(shore,9),outer.name:_subdivide(outer,4),original_bed.name:_subdivide(original_bed,7)}
    bedrows,bedcols=dimensions[original_bed.name]
    for r in range(bedrows):
        point=original_bed.matrix_world@original_bed.data.vertices[r*bedcols+bedcols-1].co
        if abs(deformation(point).x)>1e-7:raise ValueError('Refine right shore too: new right bed seam falls inside X warp domain')
    edited=[shore,outer,original_bed,right_shore,bpy.data.objects['OuterSoil_1'],water]
    for obj,cols in ((right_shore,9),(bpy.data.objects['OuterSoil_1'],4),(water,2)):dimensions[obj.name]=(81,cols)
    source_positions={obj.name:[obj.matrix_world@v.co for v in obj.data.vertices] for obj in edited}
    refinement_checks={}
    for obj in edited:
        rows,cols=dimensions[obj.name];side=-1 if obj in (shore,outer) else 1
        check=inspect(obj,side,cols,rows=rows);refinement_checks[obj.name]=check
        if check.get('error') or not check['finite'] or check['inversion_count'] or check['overlap_count']:
            raise ValueError(f'BEFORE FIELD refined grid invalid {obj.name}: error={check.get("error")}, inversions={check.get("inversion_count")}, overlaps={check.get("overlap_count")}, first={check.get("first_inversions")}')
    changes={};maxshift=0.
    for obj in edited:
        inverse=obj.matrix_world.inverted();changed=0;maximum=0.
        for vertex in obj.data.vertices:
            p=obj.matrix_world@vertex.co;delta=deformation(p)
            if obj==water:delta.z=0.
            vertex.co=inverse@(p+delta)
            if delta.length>1e-7:changed+=1
            maximum=max(maximum,delta.x);maxshift=max(maxshift,delta.x)
        obj.data.update();ground.ground_uv(obj)
        nr,nc=dimensions[obj.name];points=[obj.matrix_world@v.co for v in obj.data.vertices]
        obj.data.calc_loop_triangles();triangles=len(obj.data.loop_triangles)
        if triangles>=20000:raise ValueError('Headland per-mesh triangle budget exceeded')
        changes[obj.name]={'rows':nr,'columns':nc,'triangles':triangles,'changed_vertices':changed,'maximum_actual_x_shift':maximum,
                          'world_bounds':[[min(p[k] for p in points) for k in range(3)],[max(p[k] for p in points) for k in range(3)]]}
    if maxshift<=3.:raise ValueError('Headland deformation is too weak to satisfy requested visible XY change')
    nr,sc=dimensions[shore.name];_,oc=dimensions[outer.name]
    seam=max(((shore.matrix_world@shore.data.vertices[r*sc+sc-1].co)-(outer.matrix_world@outer.data.vertices[r*oc].co)).length for r in range(nr))
    bed_error=max(((shore.matrix_world@shore.data.vertices[r*sc].co)-(original_bed.matrix_world@original_bed.data.vertices[r*bedcols].co)).length for r in range(nr))
    right_bed_error=max(min(_segment_distance(original_bed.matrix_world@original_bed.data.vertices[r*bedcols+bedcols-1].co,a,b) for a,b in zip(right_edge,right_edge[1:])) for r in range(bedrows))
    if max(seam,bed_error,right_bed_error)>1e-4:raise ValueError('Headland broke outer or whole-polyline bed seam')
    checks={}
    for obj in edited:
        rows,cols=dimensions[obj.name];side=-1 if obj in (shore,outer) else 1
        check=inspect(obj,side,cols,rows=rows);checks[obj.name]=check
        if check.get('error') or not check['finite'] or check['inversion_count'] or check['overlap_count']:raise ValueError(f'Headland grid invalid {obj.name}: finite={check.get("finite")}, error={check.get("error")}, inversions={check.get("inversion_count")}, overlaps={check.get("overlap_count")}, first={check.get("first_inversions")}')
    new_soil=[surface(o) for o in soil_objects];contacts={}
    for obj in affected:
        shape=surface(obj);after=sum(len(shape['tree'].overlap(s['tree'])) for s in new_soil)
        if contact_before[obj.name] and not after:raise ValueError('Headland lost existing rock/soil contact: '+obj.name)
        contacts[obj.name]={'before':contact_before[obj.name],'after':after,'rigid_transform_changed':False}
    visibility=_visibility(rock,new_soil)
    if visibility['exposed_sample_fraction']<.10:raise ValueError('Headland hides the main boulder body')
    if rock.matrix_world!=rock_matrix:raise ValueError('Main boulder moved')
    replanted=[]
    for obj in scene.objects:
        if not obj.name.startswith('StudyGrass_'):continue
        p=obj.matrix_world.translation
        if deformation(p).length<=1e-7:continue
        shifted=p+deformation(p)
        hit=probe(new_soil,shifted.x,shifted.y)
        if hit is None:raise ValueError('Grass lost soil support: '+obj.name)
        matrix=obj.matrix_world.copy();matrix.translation=Vector((shifted.x,shifted.y,hit[0].z-.025));obj.matrix_world=matrix;replanted.append(obj.name)
    for obj in (water,original_bed):
        if any(abs((obj.matrix_world@v.co).z-p.z)>1e-7 for v,p in zip(obj.data.vertices,source_positions[obj.name])):
            raise ValueError('Water or submerged bed Z changed')
    scene['BankHeadlandApplied']=True
    return {'mesh_changes':changes,'maximum_actual_x_shift':maxshift,'left_shore_outer_seam_error':seam,
            'left_bed_exact_refined_seam_error':bed_error,'right_bed_whole_polyline_seam_error':right_bed_error,'right_bed_edge_x_warp_zero':True,
            'interpolation':'piecewise original A-C triangles','refinement_checks_before_field':refinement_checks,
            'continuous_x_jacobian_lower_bound':1.-5.*MAX_KERNEL_SLOPE/16.,'grid_checks':checks,'rock_surface_contacts':contacts,
            'main_rock_matrix_preserved':True,'main_rock_contact_before':measure(rock,old_soil),'main_rock_contact_after':measure(rock,new_soil),
            'rock_visibility':visibility,'water_level':level,'water_and_bed_z_preserved':True,'water_x_uses_same_compact_map':True,'replanted_legacy_grass':replanted,
            'meadow_rebuild':{'required':True},'art_approval':False,'runtime_ready':False,
            'scope':'Densified piecewise-A-C left-bank/bed grids, shared compact X map and source-height-faded Z headland and actual grid/seam/contact checks. Caller must rebuild Meadow and validate saved water coverage; no art/runtime acceptance.'}
