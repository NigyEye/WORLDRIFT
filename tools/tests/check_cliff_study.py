"""Read the saved Blender candidate and verify river seams and cliff clearance.

Run with Blender --background CliffStudy.blend --python-exit-code 1 --python this.py.
This verifies geometry only; it cannot approve the artistic result.
"""
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tools/art"))
import river_bank_geometry as river


def world(obj):
    return [obj.matrix_world@vertex.co for vertex in obj.data.vertices]


def bvh(obj):
    obj.data.calc_loop_triangles()
    return BVHTree.FromPolygons(world(obj),[tuple(tri.vertices) for tri in obj.data.loop_triangles],all_triangles=True)


def main():
    errors=[]
    water=bpy.data.objects["RiverRibbon_SCurve_DepthStudy"]
    bed=bpy.data.objects["RiverBed_Gravel"]
    water_points=world(water); bed_points=world(bed)
    rows=river.samples()
    if len(water_points)!=len(rows)*2: errors.append("water row count mismatch")
    if not all(abs(p.z-river.WATER_LEVEL)<1e-4 for p in water_points): errors.append("water is not level")
    water_edge_error=0
    for i,(x,z,nx,nz,width) in enumerate(rows):
        for column,side in enumerate((-1,1)):
            expected=Vector((x+nx*(width+river.WATER_OVERLAP)*side,-z-nz*(width+river.WATER_OVERLAP)*side,river.WATER_LEVEL))
            water_edge_error=max(water_edge_error,(water_points[i*2+column]-expected).length)
    if water_edge_error>1e-4: errors.append("water does not overlap the shallow shore")
    if not all(p.z<river.WATER_LEVEL-.15 for p in bed_points): errors.append("bed protrudes above shallow water")
    seam_error=0
    bank_triangles={}
    for side in (-1,1):
        obj=bpy.data.objects[f"ShoreLoft_{side}"]
        points=world(obj)
        for i,(x,z,nx,nz,width) in enumerate(rows):
            expected=Vector((x+nx*width*side,-z-nz*width*side,river.WATER_LEVEL-river.SHORE_INNER_DEPTH))
            seam_error=max(seam_error,(points[i*9]-expected).length)
        obj.data.calc_loop_triangles()
        bank_triangles[obj.name]=len(obj.data.loop_triangles)
    if seam_error>1e-4: errors.append("bank inner edge does not meet bed edge")
    bed_seam_error=0
    for side,bed_column in ((-1,0),(1,6)):
        shore_points=world(bpy.data.objects[f"ShoreLoft_{side}"])
        for i in range(len(rows)):
            bed_seam_error=max(bed_seam_error,(shore_points[i*9]-bed_points[i*7+bed_column]).length)
    if bed_seam_error>1e-4: errors.append("bed-to-bank seam is open")
    if any(obj.name.startswith("BuriedFoundation_") for obj in bpy.context.scene.objects): errors.append("old flat support remains")
    cliffs=[obj for obj in bpy.context.scene.objects if obj.type=="MESH" and obj.name.startswith("CoastalCliff_")]
    water_tree=bvh(water)
    intersections={}
    for obj in cliffs:
        candidates=water_tree.overlap(bvh(obj))
        intersections[obj.name]=len(candidates)
    # BVH overlap pairs are a conservative intersection warning, not an artistic
    # or collider proof. A crossing must be inspected or moved before release.
    if any(intersections.values()): errors.append("cliff/water intersection candidates found")
    if len(cliffs)!=4: errors.append("expected four prepared cliff instances")
    nonfinite=[]
    total_draw_triangles=0
    grass_data=set()
    for obj in bpy.context.scene.objects:
        if obj.type!="MESH": continue
        if any(not math.isfinite(value) for p in world(obj) for value in p): nonfinite.append(obj.name)
        obj.data.calc_loop_triangles()
        total_draw_triangles+=len(obj.data.loop_triangles)
        if obj.name.startswith("StudyGrass_"): grass_data.add(obj.data)
    if nonfinite: errors.append("non-finite mesh coordinates")
    degenerate_grass=sum(triangle.area<1e-10 for mesh in grass_data for triangle in mesh.loop_triangles)
    if degenerate_grass: errors.append("degenerate triangles in authored grass templates")
    report={"passed":not errors,"errors":errors,"blend":bpy.data.filepath,
            "river_rows":len(rows),"bank_seam_max_error":seam_error,"bed_bank_seam_max_error":bed_seam_error,"water_edge_max_error":water_edge_error,
            "bank_triangles":bank_triangles,"bed_z_range":[min(p.z for p in bed_points),max(p.z for p in bed_points)],
            "cliff_water_bvh_overlap_pairs":intersections,"nonfinite_meshes":nonfinite,
            "scene_draw_triangles":total_draw_triangles,"grass_shared_meshes":len(grass_data),"degenerate_grass_template_triangles":degenerate_grass,
            "scope":"numeric geometry and conservative surface overlap only; no art approval or runtime test"}
    path=ROOT/"assets/environment/cliff_study/GeometryQA.json"
    path.write_text(json.dumps(report,indent=2),encoding="utf-8")
    print(json.dumps(report,indent=2))
    if errors: raise SystemExit(1)


if __name__=="__main__": main()
