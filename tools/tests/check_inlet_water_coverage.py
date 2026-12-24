"""Saved bank/water meshes: prove whole shoreline segments fit convex water cells.

Run Blender -b candidate.blend --python-exit-code 1 --python this.py.
No geometry, materials or source files are changed.
"""
import hashlib
import json
import math
from pathlib import Path

import bpy

TOL = 1e-4  # World-space studs, allowing float32 boundary rounding only.


def cross(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def convex(poly):
    turns = [cross(poly[i], poly[(i + 1) % 4], poly[(i + 2) % 4]) for i in range(4)]
    return all(v > 1e-8 for v in turns) or all(v < -1e-8 for v in turns)


def inside(point, poly):
    sign = 1 if cross(poly[0], poly[1], poly[2]) > 0 else -1
    return all(sign * cross(a, b, point) >= -TOL * math.hypot(b[0] - a[0], b[1] - a[1])
               for a, b in zip(poly, poly[1:] + poly[:1]))


PARAM_EPS = 1e-10


def clip_interval(a, b, polygon):
    """Closed parameter interval of a+t*(b-a) inside a convex quad + TOL."""
    if not convex(polygon):
        raise ValueError("Clipping requires a strictly convex quad")
    sign = 1 if cross(polygon[0], polygon[1], polygon[2]) > 0 else -1
    lower, upper = 0., 1.
    for p, q in zip(polygon, polygon[1:] + polygon[:1]):
        length = math.hypot(q[0] - p[0], q[1] - p[1])
        first = sign * cross(p, q, a)
        slope = sign * (cross(p, q, b) - cross(p, q, a))
        threshold = -TOL * length
        if abs(slope) < 1e-14:
            if first < threshold:
                return None
            continue
        boundary = (threshold - first) / slope
        if slope > 0:
            lower = max(lower, boundary)
        else:
            upper = min(upper, boundary)
        if lower > upper:
            return None
    return [lower, upper]


def coverage(a, b, polygons):
    intervals = []
    for row, polygon in enumerate(polygons):
        interval = clip_interval(a, b, polygon)
        if interval is not None:
            intervals.append({"row": row, "interval": interval})
    merged = []
    for entry in sorted(intervals, key=lambda value: value["interval"]):
        start, end = entry["interval"]
        if not merged or start > merged[-1][1] + PARAM_EPS:
            merged.append([start, end])
        else:
            merged[-1][1] = max(merged[-1][1], end)
    gaps, cursor = [], 0.
    for start, end in merged:
        if start > cursor + PARAM_EPS:
            gaps.append([cursor, start])
        cursor = max(cursor, end)
    if cursor < 1. - PARAM_EPS:
        gaps.append([cursor, 1.])
    return {"covered": not gaps, "merged_intervals": merged, "gaps": gaps,
            "covering_water_rows": [entry["row"] for entry in intervals]}


def selftests():
    square = [(0., 0.), (1., 0.), (1., 1.), (0., 1.)]
    next_square = [(1., 0.), (2., 0.), (2., 1.), (1., 1.)]
    distant = [(2., 0.), (3., 0.), (3., 1.), (2., 1.)]
    assert coverage((.2, .5), (1.8, .5), [square, next_square])["covered"]
    assert coverage((1.8, .5), (.2, .5), [square[::-1], next_square[::-1]])["covered"]
    assert inside((.2, .5), square) and inside((2.8, .5), distant)
    gap = coverage((.2, .5), (2.8, .5), [square, distant])
    assert not gap["covered"] and len(gap["gaps"]) == 1, "endpoints in union do not prove whole segment coverage"
    assert not coverage((.2, 1.2), (.8, 1.2), [square])["covered"]
    assert coverage((.5, .5), (.5, .5), [square])["covered"]
    assert coverage((.2, 1.), (.8, 1.), [square])["covered"]
    return "adjacent union, reverse winding/direction, disjoint gap, exterior, degenerate point and boundary passed"



def main():
    selftests()
    square = [(0, 0), (1, 0), (1, 1), (0, 1)]
    assert convex(square) and inside((.5, .5), square) and not inside((2, .5), square)
    assert not convex([(0, 0), (1, 0), (.2, .2), (0, 1)])
    source = Path(bpy.data.filepath)
    before = hashlib.sha256(source.read_bytes()).hexdigest()
    water = bpy.data.objects["RiverRibbon_SCurve_DepthStudy"]
    points = [water.matrix_world @ vertex.co for vertex in water.data.vertices]
    if len(points) != 162 or any(not math.isfinite(c) for p in points for c in p) or max(p.z for p in points) - min(p.z for p in points) > 1e-5:
        raise ValueError("Expected the planar 81x2 water ribbon")
    level = sum(p.z for p in points) / len(points)
    quads = [[points[row * 2 + i] for i in (0, 1, 3, 2)] for row in range(80)]
    if len(water.data.polygons) != 80:
        raise ValueError("Unexpected water topology")
    for row, (quad, polygon) in enumerate(zip(quads, water.data.polygons)):
        if tuple(polygon.vertices) != (row * 2, row * 2 + 1, row * 2 + 3, row * 2 + 2) or not convex(quad):
            raise ValueError(f"Water cell {row} is not the expected convex quad")
    segments, touches, union_fallbacks = 0, 0, 0
    cases=[(-1,"ShoreLoft_-1",9),(1,"ShoreLoft_1",9)]
    if "RiverBed_Gravel" in bpy.data.objects: cases.append((1,"RiverBed_Gravel",7))
    for side,name,columns in cases:
        shore = bpy.data.objects[name]
        row_count=shore.get("GridRows",81)
        columns=shore.get("GridColumns",columns)
        if type(row_count) is not int or type(columns) is not int or min(row_count,columns)<2:
            raise ValueError("Invalid saved grid dimensions")
        if len(shore.data.vertices) != row_count*columns or len(shore.data.polygons)!=(row_count-1)*(columns-1):
            raise ValueError("Unexpected shore topology")
        expected={frozenset((r*columns+c,r*columns+c+1,(r+1)*columns+c+1,(r+1)*columns+c)) for r in range(row_count-1) for c in range(columns-1)}
        actual=[frozenset(p.vertices) for p in shore.data.polygons]
        if len(set(actual))!=len(actual) or set(actual)!=expected:
            raise ValueError("Saved faces do not match the declared structured grid")
        for face in shore.data.polygons:
            ordered=tuple(face.vertices);r=min(i//columns for i in ordered);c=min(i%columns for i in ordered)
            target=(r*columns+c,r*columns+c+1,(r+1)*columns+c+1,(r+1)*columns+c)
            if ordered not in [t[i:]+t[:i] for t in (target,target[::-1]) for i in range(4)]:
                raise ValueError("Noncyclic saved grid cell order")
        shore.data.calc_loop_triangles()
        for triangle in shore.data.loop_triangles:
            rows = {index // columns for index in triangle.vertices}
            if len(rows) != 2 or max(rows) - min(rows) != 1:
                raise ValueError("Shore triangle spans unexpected rows")
            quad = quads[min(rows)] if row_count==81 else None
            vertices = [shore.matrix_world @ shore.data.vertices[index].co for index in triangle.vertices]
            if any(not math.isfinite(c) for p in vertices for c in p):
                raise ValueError("Nonfinite shore coordinates")
            if all(abs(v.z - level) < 1e-8 for v in vertices):
                raise ValueError("Coplanar shore triangle requires a surface coverage check")
            ends = []
            for a, b in zip(vertices, vertices[1:] + vertices[:1]):
                da, db = a.z - level, b.z - level
                if da * db < 0: ends.append(a.lerp(b, da / (da - db)))
                elif abs(da) < 1e-8: ends.append(a)
            unique = []
            for point in ends:
                if not any((point - other).length < 1e-7 for other in unique): unique.append(point)
            if len(unique) > 2:
                raise ValueError("Unexpected noncoplanar intersection polygon")
            if unique and (quad is None or any(not inside(point, quad) for point in unique)):
                # Nonlinear row deformations can move a crossing into a neighboring
                # cell. Prove the WHOLE segment lies in the actual water union.
                union_fallbacks += 1
                if len(unique) > 2:
                    raise ValueError("Unexpected noncoplanar intersection polygon")
                if unique and not coverage(unique[0], unique[-1], quads)["covered"]:
                    raise ValueError(f"Shoreline gap in water union: side={side}, row={min(rows)}")
            if len(unique) >= 2: segments += 1
            elif unique: touches += 1
    if not segments: raise ValueError("No shoreline segments checked")
    if hashlib.sha256(source.read_bytes()).hexdigest() != before: raise ValueError("Source changed")
    report = {"passed": True, "blend_sha256": before, "convex_water_cells": len(quads),
              "whole_shoreline_segments_covered": segments, "isolated_vertex_touches_covered": touches,
              "boundary_tolerance_studs": TOL, "source_preserved": True,
              "segments_requiring_union_clipping": union_fallbacks,
              "method": "Associated convex cell proof when possible; otherwise exact segment clipping against all convex water cells and interval-union gap detection. Disjoint-gap negative selftests run before measurement.",
              "scope": "Actual saved planar water, triangulated shore meshes and river bed when present; not wet volume, materials, physical swimming or exported meshes."}
    (source.parent / "WaterlineSegmentsQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report))


if __name__ == "__main__": main()
