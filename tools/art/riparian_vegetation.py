"""Sparse asymmetric riparian subclusters with gaps, not grass rows or lawns.

Caller owns visual/root review. Existing Meadow patches stay untouched. Counts
record the actual result and are not an artistic acceptance criterion.
"""
import bpy
from review_shore_material import signature
import landscape_grass_patches as grass

# region, center x/y, radii x/y, target. Distinct lobes leave deliberate gaps.
SUBPATCHES = [
    ('near',-43.,12.,2.8,2.1,18),('near',-49.,18.,3.2,2.5,22),('near',-53.,24.,2.3,1.8,12),
    ('west',-92.,29.,3.,2.4,18),('west',-97.,36.,2.6,2.2,15),('west',-97.,42.,2.,1.7,12),
    ('far',-96.,54.,2.8,2.2,17),('far',-101.,62.,3.,2.5,21),('far',-96.,68.,2.5,1.8,11),
    ('isolated',-42.,23.,1.,.8,3),('isolated',-91.,22.,1.,.9,3),('isolated',-105.,57.,1.1,.8,3),
]

def build():
    meadow = {o.name:signature(o) for o in bpy.context.scene.objects
              if o.type=='MESH' and o.name.startswith('MeadowPatch_')}
    if not meadow: raise ValueError('Expected existing Meadow patches')
    for obj in list(bpy.data.objects):
        if obj.name.startswith('RiparianPatch_'):bpy.data.objects.remove(obj,do_unlink=True)
    groups=[];actual_by_region={}
    for i,(region,cx,cy,rx,ry,target) in enumerate(SUBPATCHES):
        seed=39176+i*1619
        group=grass.build(patches=[(cx,cy,rx,ry)],target_clumps=target,ribbons=None,
                          object_prefix=f'RiparianPatch_Group{i}_',allow_dry_over_water_apron=True,
                          random_seed=seed,natural_height_variation=True,edge_density_fade=True)
        group.update({'design_region':region,'requested_clumps':target,'patch_center':[cx,cy],'patch_radii':[rx,ry]})
        for patch in group['patches']:patch['name']=f'RiparianRegion_{i}'
        actual_by_region[region]=actual_by_region.get(region,0)+group['clumps'];groups.append(group)
    for region in ('near','west','far'):
        if actual_by_region.get(region,0)<=0:raise ValueError('No valid dry roots in required region: '+region)
    for name,digest in meadow.items():
        if signature(bpy.data.objects[name])!=digest:raise ValueError('Existing Meadow changed: '+name)
    patches=[p for g in groups for p in g['patches']]
    bpy.context.view_layer.update()
    generated=[bpy.data.objects[name] for patch in patches for name in patch['objects']]
    shared_material=generated[0].data.materials[0]
    for obj in generated:
        obj.data.materials.clear();obj.data.materials.append(shared_material)
        obj.data.calc_loop_triangles()
    actual_triangles=sum(len(obj.data.loop_triangles) for obj in generated)
    if actual_triangles!=sum(g['added_triangles'] for g in groups):raise ValueError('Riparian mesh/report triangle mismatch')
    return {'object_prefix':'RiparianPatch_','allow_dry_over_water_apron':True,
            'design_spec':'asymmetric_subclusters_with_gaps_and_feathered_edges',
            'natural_height_variation':True,'edge_density_fade':True,'random_seed_per_group':True,
            'join_performed':False,'actual_mesh_objects_after_join':len(generated),'actual_mesh_triangles':actual_triangles,'shared_material_count':1,
            'requested_clumps':sum(p[-1] for p in SUBPATCHES),'actual_by_major_region':actual_by_region,
            'placed_dry_clumps_above_water_apron':sum(g['placed_dry_clumps_above_water_apron'] for g in groups),
            'patch_objects':sum(g['patch_objects'] for g in groups),'regions':len(patches),'clumps':sum(g['clumps'] for g in groups),
            'added_triangles':sum(g['added_triangles'] for g in groups),'patches':patches,'groups':groups,
            'object_transforms_evaluated_before_return':True,'existing_meadow_objects_preserved':len(meadow),
            'source':'Twelve unequal small irregular subpatches using existing curved grass templates',
            'scope':'Actual root/soil probes, original spacing and blade BVH obstacle gates preserved. Counts are not an art-approval proxy; visual, wind and runtime acceptance pending.',
            'runtime_ready':False,'art_approval':False,'wind_ready':False}
