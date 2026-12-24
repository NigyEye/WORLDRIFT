"""Compact soil promontory beneath the existing visible bank boulder.

Caller opens RiverBayStudy, rebuilds Meadow, validates saved whole-waterline
coverage, renders and saves. No scan deformation, water edits, or file I/O here.
"""
from pathlib import Path
import math
import sys
import bpy
from mathutils import Vector
from river_bay_profile import kernel
from landscape_grass_patches import surface, probe
from bank_rock_contact import measure
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tests'))
from check_shore_folds import inspect

MAIN_ROCK='ScannedRock_09_03_west_inner'
CASES=[('RiverBed_Gravel',1,7),('RiverRibbon_SCurve_DepthStudy',1,2),
       ('ShoreLoft_-1',-1,9),('ShoreLoft_1',1,9),('OuterSoil_-1',-1,4),('OuterSoil_1',1,4)]


def field(x,y,amplitude):
    # Compact C2 support; a gentle along-bank bias avoids a symmetric cone.
    u,v=(x+72.)/11.,(y-40.)/14.
    return amplitude*kernel(u)*kernel(v)*(1.+.15*v)


def _checks():
    values={name:inspect(bpy.data.objects[name],side,cols) for name,side,cols in CASES}
    if any(v.get('error') or not v['finite'] or v['inversion_count'] or v['overlap_count'] for v in values.values()):
        raise ValueError('Ground/water grid winding or overlap check failed')
    return values


def _visibility(obj,soil):
    shape=surface(obj);lo,hi=shape['low'],shape['high']
    front=[];visible=0;paired=0
    for i in range(21):
        for j in range(21):
            x=lo.x+(hi.x-lo.x)*(i+.5)/21;y=lo.y+(hi.y-lo.y)*(j+.5)/21
            top=shape['tree'].ray_cast(Vector((x,y,hi.z+1)),Vector((0,0,-1)),hi.z-lo.z+2)[0]
            hit=probe(soil,x,y)
            if top is None or hit is None:continue
            paired+=1;visible+=top.z-hit[0].z>=1.
            if y<=lo.y+(hi.y-lo.y)*.30:front.append(hit[0].z)
    if not front or not paired:raise ValueError('No paired front-face visibility samples')
    return {'paired_top_samples':paired,'samples_with_at_least_one_unit_exposure':visible,
            'exposed_sample_fraction':visible/paired,'near_face_maximum_soil_z':max(front),
            'near_face_soil_ceiling':hi.z-1.,'near_face_definition':'front 30% of world-Y scan bounds; 21x21 paired top/soil rays'}


def apply():
    scene=bpy.context.scene
    if scene.get('BankPromontoryApplied'):raise ValueError('Reload RiverBayStudy before applying again')
    rock=bpy.data.objects[MAIN_ROCK];rock_matrix=rock.matrix_world.copy()
    ground=[o for o in scene.objects if o.type=='MESH' and o.name.startswith(('RiverBed_','ShoreLoft_','OuterSoil_','SakuraSoil_'))]
    if not ground:raise ValueError('Missing authored ground meshes')
    if any(o.data.users!=1 for o in ground):raise ValueError('Ground mesh unexpectedly shared')
    soil_objects=[o for o in ground if not o.name.startswith('RiverBed_')]
    old_soil=[surface(o) for o in soil_objects];before=measure(rock,old_soil)
    source_checks=_checks()
    snapshot={o.name:[v.co.copy() for v in o.data.vertices] for o in ground}
    legacy={o.name:o.matrix_world.copy() for o in scene.objects if o.name.startswith('StudyGrass_')}
    water=bpy.data.objects['RiverRibbon_SCurve_DepthStudy']
    water_points=[water.matrix_world@v.co for v in water.data.vertices]
    if not water_points:raise ValueError("Missing water-level samples")
    water_level=sum(p.z for p in water_points)/len(water_points)
    fade_low,fade_high=water_level-.30,water_level+.40
    def faded_raise(x,y,source_z,amplitude):
        t=max(0.,min(1.,(source_z-fade_low)/.70))
        smooth=t*t*t*(10.+t*(-15.+6.*t))
        return field(x,y,amplitude)*smooth
    seams={}
    for o in ground:
        for index,v in enumerate(o.data.vertices):
            p=o.matrix_world@v.co
            seams.setdefault(tuple(round(c,5) for c in p),[]).append((o.name,index))
    def restore():
        for o in ground:
            for v,co in zip(o.data.vertices,snapshot[o.name]):v.co=co
            o.data.update()
        for name,matrix in legacy.items():bpy.data.objects[name].matrix_world=matrix
    chosen=None
    try:
        for amplitude in (2.,1.8,1.6,1.5):
            restore();changes={}
            for obj in ground:
                inverse=obj.matrix_world.inverted();changed=0;maximum=0.
                for vertex,co in zip(obj.data.vertices,snapshot[obj.name]):
                    p=obj.matrix_world@co;delta=faded_raise(p.x,p.y,p.z,amplitude)
                    if delta>1e-8:changed+=1
                    maximum=max(maximum,delta);vertex.co=inverse@Vector((p.x,p.y,p.z+delta))
                obj.data.update()
                if changed:changes[obj.name]={'changed_vertices':changed,'maximum_z_raise':maximum}
            soil=[surface(o) for o in soil_objects];visibility=_visibility(rock,soil)
            # Never solve a gap by burying the visible boulder body completely.
            if visibility['near_face_maximum_soil_z']>visibility['near_face_soil_ceiling']+1e-5:continue
            if visibility['exposed_sample_fraction']<.10:continue
            chosen=(amplitude,changes,soil,visibility);break
        if chosen is None:raise ValueError('No bounded mound preserves one unit of exposed near-face rock')
        amplitude,changes,soil,visibility=chosen
        bed=bpy.data.objects["RiverBed_Gravel"]
        bed_points=[bed.matrix_world@v.co for v in bed.data.vertices]
        source_bed=[bed.matrix_world@co for co in snapshot[bed.name]]
        if max(p.z for p in source_bed)>fade_low+1e-5:
            raise ValueError("Source bed exceeds the assumed submerged fade boundary")
        bed_change=max((a-b).length for a,b in zip(bed_points,source_bed))
        if bed_change>1e-7:raise ValueError("Submerged river bed changed")
        if max(p.z for p in bed_points)>=water_level:
            raise ValueError("River bed breaches the preserved water surface")
        after=measure(rock,soil)
        if after['maximum_gap']>before['maximum_gap']+1e-4:raise ValueError('Raising soil unexpectedly increased maximum underside gap')
        checks=_checks();maximum_seam=0.;seam_count=0
        for members in seams.values():
            if len({name for name,_ in members})<2:continue
            points=[bpy.data.objects[n].matrix_world@bpy.data.objects[n].data.vertices[i].co for n,i in members]
            error=max((p-points[0]).length for p in points);maximum_seam=max(maximum_seam,error);seam_count+=1
            if error>1e-4:raise ValueError('Identical Z field diverged at shared ground seam')
        replanted=[]
        for name,matrix in legacy.items():
            p=matrix.translation
            if field(p.x,p.y,amplitude)<=1e-8:continue
            hit=probe(soil,p.x,p.y)
            if hit is None:raise ValueError('Legacy grass lost mound soil support')
            updated=matrix.copy();updated.translation=Vector((p.x,p.y,hit[0].z-.025))
            bpy.data.objects[name].matrix_world=updated;replanted.append(name)
        if rock.matrix_world!=rock_matrix:raise ValueError('Main rock transform changed')
        if any((water.matrix_world@v.co-p).length>1e-7 for v,p in zip(water.data.vertices,water_points)):
            raise ValueError('Water surface changed')
    except Exception:
        restore();raise
    scene['BankPromontoryApplied']=True
    return {'field':{'center':[-72.,40.],'radii':[11.,14.],'amplitude':amplitude,'along_bank_bias':.15,'compact_C2':True},
            'height_fade':{'source_z_low':fade_low,'source_z_high':fade_high,'quintic_C2':True,'water_level':water_level},
            'river_bed_unchanged':True,'maximum_bed_vertex_change':bed_change,'maximum_bed_z':max(p.z for p in bed_points),
            'affected_ground_meshes':changes,'xy_and_ground_uv_unchanged':True,'main_rock':MAIN_ROCK,
            'main_rock_matrix_preserved':True,'paired_underside_soil_before':before,'paired_underside_soil_after':after,
            'rock_visibility':visibility,'source_grid_checks':source_checks,'grid_checks':checks,
            'shared_vertex_groups_checked':seam_count,'maximum_shared_vertex_error':maximum_seam,
            'water_surface_and_level_preserved':True,'replanted_legacy_grass':replanted,
            'meadow_rebuild':{'required':True,'reason':'Joined roots must be regenerated/verified against raised soil; retain RiverBayStudy ribbon recipe.'},
            'whole_saved_waterline_segment_coverage_check_required':True,'art_approval':False,'runtime_ready':False,
            'scope':'Compact ground-only Z field with source-height quintic fade protecting submerged bed; sampled paired rock exposure/contact; shared vertices checked, not whole-segment seams, solid-volume contact, visual acceptance or runtime proof.'}
