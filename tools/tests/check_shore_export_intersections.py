"""Fresh GLB import: numeric solid surface intersection QA, no art/physics approval."""
import argparse
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
WELD = 1e-6  # metres, Euclidean proximity including neighboring hash cells
PLANE_EPS = 1e-7
AREA_TOL = 1e-12  # square metres


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def weld(points):
    buckets, representatives, ids = {}, [], []
    for point in points:
        cell = tuple(math.floor(c/WELD) for c in point)
        candidates = []
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    candidates.extend(buckets.get((cell[0]+dx, cell[1]+dy, cell[2]+dz), []))
        found = next((i for i in candidates if (representatives[i]-point).length <= WELD), None)
        if found is None:
            found = len(representatives)
            representatives.append(point)
            buckets.setdefault(cell, []).append(found)
        ids.append(found)
    return ids, representatives


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--glb", type=Path, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    path = args.glb.resolve()
    source = ROOT/"assets/environment/cliff_study/CliffStudy.blend"
    before, glb_before = sha(source), sha(path)
    spec = importlib.util.spec_from_file_location("shore_folds", Path(__file__).with_name("check_shore_folds.py"))
    clipping = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(clipping)
    clipping.self_test()
    # Verify that a real transverse crossing is detected (unlike coplanar BVH),
    # and that UV-seam adjacency welds across neighboring spatial hash cells.
    test_points = [Vector(v) for v in ((0, 0, 0), (2, 0, 0), (0, 2, 0),
                                       (.5, .5, -1), (.5, .5, 1), (1.5, .5, 1))]
    test_tree = BVHTree.FromPolygons(test_points, [(0, 1, 2), (3, 4, 5)], all_triangles=True)
    assert (0, 1) in test_tree.overlap(test_tree)
    test_ids, _ = weld([Vector((.99e-6, 0, 0)), Vector((1.01e-6, 0, 0)), Vector((3e-6, 0, 0))])
    assert test_ids[0] == test_ids[1] and test_ids[2] != test_ids[1]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if len(objects) != 1:
        raise ValueError("Expected one imported mesh")
    obj = objects[0]
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    if not points or any(not math.isfinite(c) for p in points for c in p):
        raise ValueError("Empty/nonfinite imported geometry")
    obj.data.calc_loop_triangles()
    triangles = [tuple(t.vertices) for t in obj.data.loop_triangles]
    ids, representatives = weld(points)
    welded = [set(ids[i] for i in triangle) for triangle in triangles]
    normals, degenerate = [], []
    for index, triangle in enumerate(triangles):
        a, b, c = [points[i] for i in triangle]
        normal = (b-a).cross(c-a)
        if normal.length <= 2e-14 or len(welded[index]) < 3:
            degenerate.append(index)
            normals.append(None)
        else:
            normals.append(normal.normalized())
    tree = BVHTree.FromPolygons(points, triangles, all_triangles=True)
    bvh_pairs = {tuple(sorted(pair)) for pair in tree.overlap(tree) if pair[0] != pair[1]}

    def adjacent(i, j):
        return bool(welded[i] & welded[j])

    def coplanar(i, j):
        if normals[i] is None or normals[j] is None:
            return False
        if normals[i].cross(normals[j]).length > 1e-7:
            return False
        origin = points[triangles[i][0]]
        return all(abs((points[k]-origin).dot(normals[i])) <= PLANE_EPS for k in triangles[j])

    noncoplanar = sorted((i, j) for i, j in bvh_pairs if not adjacent(i, j) and not coplanar(i, j))
    boxes = []
    for i, triangle in enumerate(triangles):
        p = [points[k] for k in triangle]
        boxes.append((tuple(min(v[k] for v in p) for k in range(3)),
                      tuple(max(v[k] for v in p) for k in range(3)), i))
    active, coplanar_hits = [], []
    sweep_candidates = coplanar_checked = 0
    maximum = 0.0
    for low, high, i in sorted(boxes):
        active = [(lo, hi, j) for lo, hi, j in active if hi[0]+PLANE_EPS >= low[0]]
        for other_low, other_high, j in active:
            if adjacent(i, j) or any(high[k]+PLANE_EPS < other_low[k] or other_high[k]+PLANE_EPS < low[k] for k in (1, 2)):
                continue
            sweep_candidates += 1
            if not coplanar(i, j):
                continue
            coplanar_checked += 1
            axis = max(range(3), key=lambda k: abs(normals[i][k]))
            axes = [k for k in range(3) if k != axis]
            first = [tuple(points[k][a] for a in axes) for k in triangles[i]]
            second = [tuple(points[k][a] for a in axes) for k in triangles[j]]
            projected_area = clipping.overlap_area(first, second)
            value = projected_area/abs(normals[i][axis])
            maximum = max(maximum, value)
            if value > AREA_TOL:
                coplanar_hits.append({"triangles": sorted((i, j)), "overlap_area_metres_squared": value})
        active.append((low, high, i))
    errors = []
    if degenerate:
        errors.append(f"degenerate triangles: {len(degenerate)}")
    if noncoplanar:
        errors.append(f"nonadjacent noncoplanar BVH intersection pairs: {len(noncoplanar)}")
    if coplanar_hits:
        errors.append(f"nonadjacent coplanar positive-area overlaps: {len(coplanar_hits)}")
    preserved = sha(source) == before and sha(path) == glb_before
    if not preserved:
        errors.append("source blend or GLB changed during check")
    report = {"passed": not errors, "errors": errors, "glb": str(path), "glb_sha256": glb_before,
              "source_sha256": before, "source_and_glb_preserved": preserved,
              "imported_mesh_count": 1, "finite": True, "world_units": "metres", "vertices": len(points),
              "self_tests_passed": ["2D clipping disjoint/shared-edge/overlap/opposite winding", "transverse BVH crossing", "UV seam proximity weld across hash cells"],
              "welded_vertices": len(representatives), "weld_tolerance_metres": WELD,
              "triangles": len(triangles), "degenerate_count": len(degenerate), "first_degenerate_triangles": degenerate[:20],
              "nonadjacent_noncoplanar_bvh_pair_count": len(noncoplanar), "first_noncoplanar_bvh_pairs": noncoplanar[:20],
              "coplanar_positive_area_pair_count": len(coplanar_hits), "first_coplanar_overlaps": coplanar_hits[:20],
              "bvh_raw_pairs": len(bvh_pairs), "xyz_sweep_candidate_pairs": sweep_candidates,
              "coplanar_pairs_clipped": coplanar_checked, "maximum_coplanar_overlap_metres_squared": maximum,
              "plane_tolerance_metres": PLANE_EPS, "area_tolerance_metres_squared": AREA_TOL,
              "scope": "actual freshly imported GLB world triangles; shared welded vertex neighbors excluded; conservative noncoplanar BVH candidates and exact coplanar clipping under tolerances; no physical stability, collision runtime or art approval"}
    output = path.parent/"intersection_verification.json"
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"passed": report["passed"], "errors": errors, "report": str(output),
                      "triangles": len(triangles), "noncoplanar_pairs": len(noncoplanar), "coplanar_overlaps": len(coplanar_hits)}))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
