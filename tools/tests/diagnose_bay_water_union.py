"""Diagnose associated-cell failures against the actual union of water quads.

Read-only Blender checker. Interval clipping proves whole straight segments,
including gaps whose two endpoints happen to lie in different water cells.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import sys

import bpy

sys.path.insert(0, str(Path(__file__).parent))
from check_inlet_water_coverage import TOL, convex, inside, cross, coverage, selftests

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ROOT / "assets/environment/cliff_study/qa/river_bay/RiverBayStudy.blend"

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    source = args.source.resolve()
    before = sha(source)
    checks = selftests()
    bpy.ops.wm.open_mainfile(filepath=str(source))
    water = bpy.data.objects["RiverRibbon_SCurve_DepthStudy"]
    points = [water.matrix_world @ vertex.co for vertex in water.data.vertices]
    if len(points) != 162 or len(water.data.polygons) != 80 or any(not math.isfinite(value) for point in points for value in point):
        raise ValueError("Expected finite 81x2 water ribbon")
    level = math.fsum(point.z for point in points) / len(points)
    if max(abs(point.z - level) for point in points) > 1e-5:
        raise ValueError("Water is not a horizontal plane")
    quads = [[tuple(points[row * 2 + i]) for i in (0, 1, 3, 2)] for row in range(80)]
    for row, polygon in enumerate(water.data.polygons):
        if tuple(polygon.vertices) != (row * 2, row * 2 + 1, row * 2 + 3, row * 2 + 2) or not convex(quads[row]):
            raise ValueError(f"Invalid convex water cell: {row}")
    outside, failures, by_row = [], [], {}
    segments, touches, endpoints = 0, 0, 0
    for side in (-1, 1):
        shore = bpy.data.objects[f"ShoreLoft_{side}"]
        if len(shore.data.vertices) != 729:
            raise ValueError("Expected 81x9 shore")
        shore.data.calc_loop_triangles()
        for triangle in shore.data.loop_triangles:
            rows = {index // 9 for index in triangle.vertices}
            if len(rows) != 2 or max(rows) - min(rows) != 1:
                raise ValueError("Triangle does not span adjacent bank rows")
            row = min(rows)
            vertices = [shore.matrix_world @ shore.data.vertices[index].co for index in triangle.vertices]
            if any(not math.isfinite(value) for point in vertices for value in point):
                raise ValueError("Nonfinite shore vertices")
            if all(abs(point.z - level) < 1e-8 for point in vertices):
                raise ValueError("Coplanar triangle requires separate area-union proof")
            hits = []
            for a, b in zip(vertices, vertices[1:] + vertices[:1]):
                da, db = a.z - level, b.z - level
                if da * db < 0:
                    hits.append(a.lerp(b, da / (da - db)))
                elif abs(da) < 1e-8:
                    hits.append(a)
            unique = []
            for point in hits:
                if not any((point - other).length < 1e-7 for other in unique):
                    unique.append(point)
            if not unique:
                continue
            if len(unique) > 2:
                raise ValueError("Unexpected noncoplanar water intersection polygon")
            key = f"{side}:{row}"
            row_stats = by_row.setdefault(key, {"side": side, "row": row, "endpoints": 0,
                                               "outside_associated_endpoints": 0, "outside_union_endpoints": 0,
                                               "segments": 0, "uncovered_segments": 0, "maximum_gap_studs": 0.})
            for point in unique:
                endpoints += 1
                row_stats["endpoints"] += 1
                associated = inside(point, quads[row])
                containing = [index for index, quad in enumerate(quads) if inside(point, quad)]
                if not associated:
                    row_stats["outside_associated_endpoints"] += 1
                    outside.append({"side": side, "row": row, "triangle": triangle.index,
                                    "point": list(point), "inside_any_water_quad": bool(containing),
                                    "containing_water_rows": containing})
                if not containing:
                    row_stats["outside_union_endpoints"] += 1
            if len(unique) == 1:
                touches += 1
                if not any(inside(unique[0], quad) for quad in quads):
                    failures.append({"side": side, "row": row, "triangle": triangle.index, "type": "isolated_touch_outside_union", "point": list(unique[0])})
                continue
            segments += 1
            row_stats["segments"] += 1
            proof = coverage(unique[0], unique[1], quads)
            length = (unique[1] - unique[0]).length
            maximum_gap = max(((end - start) * length for start, end in proof["gaps"]), default=0.)
            row_stats["maximum_gap_studs"] = max(row_stats["maximum_gap_studs"], maximum_gap)
            if not proof["covered"]:
                row_stats["uncovered_segments"] += 1
                failures.append({"side": side, "row": row, "triangle": triangle.index,
                                 "type": "segment_gap", "endpoints": [list(point) for point in unique],
                                 "length_studs": length, "maximum_gap_studs": maximum_gap, **proof})
    if not segments:
        raise ValueError("No bank/water intersection segments measured")
    if sha(source) != before:
        raise ValueError("Source blend changed during diagnostic")
    report = {
        "measurement_passed": True, "whole_union_coverage_passed": not failures,
        "source": str(source), "source_sha256": before, "source_preserved": True,
        "selftests": checks, "water_level": level, "convex_water_cells": 80,
        "segments": segments, "isolated_touches": touches, "endpoints": endpoints,
        "outside_associated_endpoint_count": len(outside),
        "outside_associated_but_inside_union_count": sum(point["inside_any_water_quad"] for point in outside),
        "outside_union_endpoint_count": sum(row["outside_union_endpoints"] for row in by_row.values()),
        "uncovered_segment_count": sum(row["uncovered_segments"] for row in by_row.values()),
        "maximum_gap_studs": max((row["maximum_gap_studs"] for row in by_row.values()), default=0.),
        "maximum_gap_row": max(by_row.values(), key=lambda row: row["maximum_gap_studs"]),
        "maximum_associated_failure_row": max(by_row.values(), key=lambda row: row["outside_associated_endpoints"]),
        "boundary_tolerance_studs": TOL, "interval_merge_parameter_epsilon": PARAM_EPS,
        "outside_associated_endpoints": outside, "failures": failures,
        "rows": sorted(by_row.values(), key=lambda value: (value["side"], value["row"])),
        "visual_approval": None, "runtime_ready": False,
        "scope": "All actual triangulated-bank straight water-plane intersection segments clipped against the union of 80 saved convex water quads. Not wet volumes, physics, exported assets or art acceptance.",
    }
    output = source.parent / "BayWaterUnionDiagnostic.json"
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({key: report[key] for key in ("whole_union_coverage_passed", "outside_associated_endpoint_count", "outside_associated_but_inside_union_count", "outside_union_endpoint_count", "uncovered_segment_count", "maximum_gap_studs")}), flush=True)


if __name__ == "__main__":
    main()
