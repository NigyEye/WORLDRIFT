"""Apply one shared bay warp to staging meshes, then rigidly reseat scans.

Caller opens a fresh RidgeDepthStudy, rebuilds Meadow using returned recipe,
checks whole waterline segments, and owns save/render. Failure requires reload;
this module never saves a partly edited scene or claims runtime/art approval.
"""
from pathlib import Path
import math
import sys
import bpy
from mathutils import Matrix, Vector
from river_bay_profile import RiverBayWarp
import river_bank_geometry as ground
from landscape_grass_patches import surface, probe
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tests'))
from check_shore_folds import inspect

CASES=[('RiverBed_Gravel',1,7),('RiverRibbon_SCurve_DepthStudy',1,2),
       ('ShoreLoft_-1',-1,9),('ShoreLoft_1',1,9),('OuterSoil_-1',-1,4),('OuterSoil_1',1,4)]
RIBBONS=[[(-8,-3,2.4),(-15,4,3.8),(-18,13,4.0),(-20,25,2.7)],
         [(-86,70,3.5),(-92,88,4.0),(-104,98,3.4),(-116,110,2.2)],
         # The new ridge occupies the old third ribbon; use the free east outer bank.
         [(-5,135,6),(4,160,6),(12,185,5)]]


def _valid(check):
    return not check.get('error') and check['finite'] and not check['inversion_count'] and not check['overlap_count']


def apply():
    scene=bpy.context.scene
    if scene.get('RiverBayWarpApplied'):
        raise ValueError('Reload the original staging blend; do not apply the warp twice')
    warp=RiverBayWarp()
    meshes={name:bpy.data.objects[name] for name,_,_ in CASES}
    old_points={name:[obj.matrix_world@v.co for v in obj.data.vertices] for name,obj in meshes.items()}
    baseline={name:inspect(meshes[name],side,cols) for name,side,cols in CASES}
    if not all(_valid(c) for c in baseline.values()):
        raise ValueError('Source bay grids already fail their fixed winding/overlap checks')
    soil_objects=[o for o in scene.objects if o.type=='MESH' and o.name.startswith(('ShoreLoft_','OuterSoil_','SakuraSoil_'))]
    for obj in soil_objects:
        if obj.name.startswith("SakuraSoil_"):
            for vertex in obj.data.vertices:
                point=obj.matrix_world@vertex.co
                if abs(warp.displacement(point.x,point.y))>1e-7:
                    raise ValueError("Bay warp reaches the excluded sakura soil cap")
    old_soil={o.name:surface(o) for o in soil_objects}
    rocks=[o for o in scene.objects if o.type=='MESH' and o.name.startswith(('ScannedRock_','CoastalCliff_','MidgroundOutcrop_'))]
    affected=[]
    for obj in rocks:
        points=[obj.matrix_world@v.co for v in obj.data.vertices]
        if not any(abs(warp.displacement(p.x,p.y))>1e-7 for p in points):continue
        rock=surface(obj)
        contacts={name:len(rock['tree'].overlap(s['tree'])) for name,s in old_soil.items()}
        if not any(contacts.values()):raise ValueError(f'No existing surface contact for affected scan {obj.name}')
        support=max(contacts,key=contacts.get)
        # Soil ray inside the rock AABB; separate BVH contact establishes the selected soil relation.
        # The ray itself does not prove that this point belongs to the scan footprint.
        lo,hi=rock['low'],rock['high'];anchor=None
        for fx,fy in ((.5,.5),(.3,.5),(.7,.5),(.5,.3),(.5,.7)):
            x,y=lo.x+(hi.x-lo.x)*fx,lo.y+(hi.y-lo.y)*fy
            hit=probe([old_soil[support]],x,y)
            if hit is not None:anchor=(x,y,hit[0].z);break
        if anchor is None:raise ValueError(f'No old specific soil ray for {obj.name}')
        affected.append((obj,support,anchor,contacts[support],obj.matrix_world.copy()))
    # Record shared world positions before modification. Matching duplicates must stay matched.
    shared={}
    for name,points in old_points.items():
        for i,p in enumerate(points):shared.setdefault(tuple(round(c,5) for c in p),[]).append((name,i))
    changes={}
    for name,obj in meshes.items():
        if obj.data.users!=1:raise ValueError(f'Unexpected shared editable ground mesh: {name}')
        inverse=obj.matrix_world.inverted();count=0;maximum=0.
        for vertex,p in zip(obj.data.vertices,old_points[name]):
            target=Vector(warp.point(*p));delta=(target-p).length
            if delta>1e-7:count+=1
            maximum=max(maximum,delta);vertex.co=inverse@target
        obj.data.update();ground.ground_uv(obj)
        changes[name]={'changed_vertices':count,'maximum_world_displacement':maximum,'z_preserved':True}
    for side in (-1,1):
        shore=meshes[f'ShoreLoft_{side}'];outer=meshes[f'OuterSoil_{side}']
        for obj,cols in ((shore,9),(outer,4)):
            attribute=obj.data.attributes.get('ShoreDistance')
            if not attribute or attribute.domain!='POINT':raise ValueError('Missing point ShoreDistance')
            for i,v in enumerate(obj.data.vertices):
                row=i//cols;origin=shore.matrix_world@shore.data.vertices[row*9].co
                p=obj.matrix_world@v.co;attribute.data[i].value=math.hypot(p.x-origin.x,p.y-origin.y)
    maximum_seam=0.;shared_groups=0
    for members in shared.values():
        if len({name for name,_ in members})<2:continue
        points=[meshes[name].matrix_world@meshes[name].data.vertices[i].co for name,i in members]
        error=max((p-points[0]).length for p in points);maximum_seam=max(maximum_seam,error);shared_groups+=1
        if error>1e-4:raise ValueError('Shared ground seam diverged')
    checks={name:inspect(meshes[name],side,cols) for name,side,cols in CASES}
    if not all(_valid(c) for c in checks.values()):raise ValueError('Bay generated inverted/overlapping saved grid triangles')
    new_soil={o.name:surface(o) for o in soil_objects};reseated=[]
    for obj,support,anchor,before_contact,old_matrix in affected:
        # Translate the whole scan by its anchor displacement; do not warp its vertices.
        ax,ay,az=anchor;nx,ny,_=warp.point(ax,ay,az)
        hit=probe([new_soil[support]],nx,ny)
        if hit is None:raise ValueError(f'Lost specific soil ray for {obj.name}')
        delta=Vector((nx-ax,ny-ay,hit[0].z-az));chosen=None
        for adjustment in (0.,-.10,.10,-.25,.25,-.5,.5,-1.,1.):
            obj.matrix_world=Matrix.Translation(delta+Vector((0,0,adjustment)))@old_matrix
            current=surface(obj);contact=len(current['tree'].overlap(new_soil[support]['tree']))
            if contact:
                chosen={'name':obj.name,'support':support,'before_contact_pairs':before_contact,
                        'after_contact_pairs':contact,'translation':list(delta+Vector((0,0,adjustment))),
                        'matrix_before':[list(r) for r in old_matrix],'matrix_after':[list(r) for r in obj.matrix_world]}
                break
        if chosen is None:raise ValueError(f'Rigid reseating lost specific soil contact: {obj.name}')
        reseated.append(chosen)
    grass=[]
    for obj in scene.objects:
        if not obj.name.startswith('StudyGrass_'):continue
        p=obj.matrix_world.translation;nx,ny,_=warp.point(*p)
        if abs(nx-p.x)<1e-7:continue
        hit=probe(list(new_soil.values()),nx,ny)
        if hit is None:raise ValueError(f'Lost legacy grass support: {obj.name}')
        matrix=obj.matrix_world.copy();matrix.translation=Vector((nx,ny,hit[0].z-.025));obj.matrix_world=matrix;grass.append(obj.name)
    scene['RiverBayWarpApplied']=True
    recipe={'required':True,'function':'landscape_grass_patches.build','target_clumps':900,
            'ribbons':[[(warp.point(x,y,0)[0],y,width) for x,y,width in ribbon] for ribbon in RIBBONS],
            'reason':'Rebuild all three joined ribbons against current soil/rock/water; old root checks are stale.'}
    return {'warp':dict(warp.__dict__),'minimum_continuous_jacobian':warp.minimum_continuous_jacobian,
            'mesh_changes':changes,'source_grid_checks':baseline,'grid_checks':checks,
            'sakura_soil_cap_outside_warp_verified':True,
            'shared_cross_mesh_vertex_groups':shared_groups,'maximum_shared_vertex_seam_error':maximum_seam,
            'rigid_scan_reseating':reseated,'replanted_legacy_grass':grass,'meadow_rebuild':recipe,
            'whole_waterline_segment_coverage_check_required':True,'runtime_ready':False,'art_approval':False,
            'scope':'One common world XY map with unchanged Z; exact shared vertices, fixed grid orientation/overlaps and selected soil surface contacts. Whole shoreline segments, joined grass, water intrusion, art/runtime still require caller verification.'}
