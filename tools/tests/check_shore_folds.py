"""Saved mesh heightfield QA, independent of authoring code and face normals.

blender --background CliffStudy.blend --python-exit-code 1 --python this.py -- --baseline
Baseline is write-once. Default output is ShoreFoldsQA.json. No art approval.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
EPS = 1e-8
AREA_TOL = 1e-6
ROWS, COLS = 81, 9


def cross(a, b, c):
    return (b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])


def area(poly):
    return abs(sum(a[0]*b[1]-a[1]*b[0] for a, b in zip(poly, poly[1:]+poly[:1])))*.5


def overlap_area(first, second):
    """Sutherland-Hodgman clipping; shared edges have zero positive area."""
    clip = list(second)
    if cross(*clip) < 0:
        clip.reverse()
    subject = list(first)
    for a, b in zip(clip, clip[1:]+clip[:1]):
        output = []
        if not subject:
            return 0.0
        previous = subject[-1]
        previous_d = cross(a, b, previous)
        for current in subject:
            current_d = cross(a, b, current)
            if (current_d >= 0) != (previous_d >= 0):
                t = previous_d/(previous_d-current_d)
                output.append((previous[0]+t*(current[0]-previous[0]),
                               previous[1]+t*(current[1]-previous[1])))
            if current_d >= 0:
                output.append(current)
            previous, previous_d = current, current_d
        subject = output
    return area(subject) if len(subject) >= 3 else 0.0


def self_test():
    a = [(0., 0.), (2., 0.), (0., 2.)]
    assert overlap_area(a, [(3., 0.), (5., 0.), (3., 2.)]) == 0
    assert overlap_area(a, [(0., 0.), (2., 0.), (0., -2.)]) == 0
    assert abs(overlap_area(a, [(1., 0.), (3., 0.), (1., 2.)])-.5) < 1e-10
    assert abs(overlap_area(a, list(reversed(a)))-2) < 1e-10


def inspect(obj, side, columns=COLS, rows=ROWS):
    if type(rows) is not int or type(columns) is not int or min(rows,columns)<2:
        raise ValueError("Invalid structured grid dimensions")
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    finite = all(math.isfinite(c) for p in points for c in p)
    result = {"vertices": len(points), "finite": finite, "rows": rows, "columns": columns,
              "inversion_count": 0, "overlap_count": 0, "first_inversions": [], "first_overlaps": []}
    if len(points) != rows*columns or not finite:
        result["error"] = f"expected finite {rows}x{columns} saved grid"
        return result
    expected={frozenset((r*columns+c,r*columns+c+1,(r+1)*columns+c+1,(r+1)*columns+c)):(r*columns+c,r*columns+c+1,(r+1)*columns+c+1,(r+1)*columns+c) for r in range(rows-1) for c in range(columns-1)}
    seen=set()
    for face in obj.data.polygons:
        ordered=tuple(face.vertices);key=frozenset(ordered)
        target=expected.get(key)
        if target is None or key in seen:
            result['error']='Missing, repeated or unexpected grid cell';return result
        cycles=[t[i:]+t[:i] for t in (target,target[::-1]) for i in range(4)]
        if ordered not in cycles:
            result['error']='Noncyclic grid cell vertex order';return result
        seen.add(key)
    if len(seen)!=len(expected):
        result['error']='Incomplete actual grid topology';return result
    xy = [(p.x, p.y) for p in points]
    indices, locations = [], []
    minimum = float("inf")
    for row in range(rows-1):
        for column in range(columns-1):
            a = row*columns+column
            b, c, d = a+1, a+columns+1, a+columns
            for half, triangle in enumerate(((a, b, c), (a, c, d))):
                determinant = side*cross(*(xy[i] for i in triangle))
                minimum = min(minimum, determinant)
                indices.append(triangle)
                locations.append({"row": row, "column": column, "half": half})
                if determinant <= EPS:
                    result["inversion_count"] += 1
                    if len(result["first_inversions"]) < 20:
                        result["first_inversions"].append({**locations[-1], "signed_double_area": determinant})
    result["minimum_ordered_signed_double_area"] = minimum
    tree = BVHTree.FromPolygons([(p.x, p.y, 0) for p in points], indices, all_triangles=True)
    pairs = sorted({tuple(sorted(pair)) for pair in tree.overlap(tree) if pair[0] != pair[1]})
    bvh_count = len(pairs)
    # Blender's triangle-overlap routine omits coplanar intersections, even
    # with a nonzero epsilon. Keep the requested projected BVH diagnostic, but
    # conservatively supplement it with an XY AABB sweep to prevent false pass.
    candidates = set(pairs)
    boxes = []
    for i, triangle in enumerate(indices):
        p = [xy[k] for k in triangle]
        boxes.append((min(v[0] for v in p), max(v[0] for v in p),
                      min(v[1] for v in p), max(v[1] for v in p), i))
    active = []
    for box in sorted(boxes):
        active = [other for other in active if other[1] >= box[0]]
        for other in active:
            if other[3] >= box[2] and box[3] >= other[2]:
                candidates.add(tuple(sorted((box[4], other[4]))))
        active.append(box)
    pairs = sorted(candidates)
    checked = 0
    max_area = 0.0
    for i, j in pairs:
        if set(indices[i]) & set(indices[j]):
            continue
        checked += 1
        value = overlap_area([xy[k] for k in indices[i]], [xy[k] for k in indices[j]])
        max_area = max(max_area, value)
        if value > AREA_TOL:
            result["overlap_count"] += 1
            if len(result["first_overlaps"]) < 20:
                result["first_overlaps"].append({"first": locations[i], "second": locations[j], "area_studs_squared": value})
    result.update({"bvh_candidate_pairs": bvh_count, "bvh_plus_xy_aabb_sweep_pairs": len(pairs),
                   "coplanar_bvh_fallback": "conservative XY AABB sweep",
                   "nonadjacent_pairs_clipped": checked,
                   "maximum_overlap_area_studs_squared": max_area})
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--baseline", action="store_true")
    parser.add_argument("--include-outer", action="store_true", help="Also inspect the 81x4 outer-soil strips")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    self_test()
    results, errors = {}, []
    cases=[(f"ShoreLoft_{side}",side,COLS) for side in (-1,1)]
    if args.include_outer:
        if args.baseline: raise ValueError("The write-once baseline covers the original two shore grids only")
        cases.extend((f"OuterSoil_{side}",side,4) for side in (-1,1))
    for name,side,columns in cases:
        obj = bpy.context.scene.objects.get(name)
        if obj is None or obj.type != "MESH":
            errors.append(f"missing mesh {name}")
            continue
        results[name] = inspect(obj, side, columns)
        r = results[name]
        if r.get("error") or r["inversion_count"] or r["overlap_count"]:
            errors.append(f"{name}: invalid={r.get('error')}, inversions={r['inversion_count']}, overlaps={r['overlap_count']}")
    source = Path(bpy.data.filepath)
    report = {"passed": not errors, "errors": errors, "blend": str(source),
              "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
              "jacobian_epsilon": EPS, "overlap_area_tolerance_studs_squared": AREA_TOL,
              "indices_zero_based": True, "objects": results,
              "scope": "saved world-space grid geometry heightfield checks; no normal-based inference, artistic approval or runtime validation"}
    filename = "ShoreAndOuterFoldsQA.json" if args.include_outer else "ShoreFoldsBaseline.json" if args.baseline else "ShoreFoldsQA.json"
    output = ROOT/"assets/environment/cliff_study"/filename
    with output.open("x" if args.baseline else "w", encoding="utf-8") as handle:
        json.dump(report, handle, indent=2)
    print(json.dumps({"passed": report["passed"], "errors": errors, "report": str(output),
                      "counts": {name: {key: r[key] for key in ("inversion_count", "overlap_count")} for name, r in results.items()}}))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
