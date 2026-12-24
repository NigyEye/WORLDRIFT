"""Read-only Blender measurement of actual bank/water-level crossing widths.

Run Blender -b --python this.py -- --source PATH --candidate PATH.
No geometry-application modules, rendering, blend saves or art acceptance.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "assets/environment/cliff_study/qa"
ROWS = 81
EPS = 1e-5
WARP_BOX = {"x": [-108., -32.], "y": [-4., 68.]}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def points(obj):
    result = [tuple(float(value) for value in (obj.matrix_world @ vertex.co)) for vertex in obj.data.vertices]
    if not result or any(not math.isfinite(value) for point in result for value in point):
        raise ValueError(f"Empty/nonfinite world geometry: {obj.name}")
    return result


def grid(name, columns):
    obj = bpy.data.objects.get(name)
    if obj is None or obj.type != "MESH":
        raise ValueError(f"Missing grid mesh: {name}")
    if len(obj.data.vertices) != ROWS * columns or len(obj.data.polygons) != (ROWS - 1) * (columns - 1):
        raise ValueError(f"Invalid {ROWS}x{columns} vertex/quad counts: {name}")
    expected = {frozenset((row * columns + col, row * columns + col + 1,
                           (row + 1) * columns + col + 1, (row + 1) * columns + col))
                for row in range(ROWS - 1) for col in range(columns - 1)}
    actual = [frozenset(polygon.vertices) for polygon in obj.data.polygons]
    if any(len(polygon.vertices) != 4 for polygon in obj.data.polygons) or len(set(actual)) != len(actual) or set(actual) != expected:
        raise ValueError(f"Row/column topology is not the expected quad grid: {name}")
    return points(obj)


def outer_crossing(row, level):
    """Last intersection along the actual 0..8 inner-to-outer bank polyline."""
    hits = []
    for index, (a, b) in enumerate(zip(row, row[1:])):
        da, db = a[2] - level, b[2] - level
        if abs(da) <= EPS:
            hits.append((float(index), (a[0], a[1], level)))
        if abs(db) <= EPS:
            hits.append((float(index + 1), (b[0], b[1], level)))
        if da * db < 0:
            fraction = -da / (db - da)
            hits.append((index + fraction, (a[0] + (b[0] - a[0]) * fraction,
                                           a[1] + (b[1] - a[1]) * fraction, level)))
    if not hits:
        raise ValueError("Bank row has no actual water-level intersection")
    parameter, crossing = max(hits, key=lambda value: value[0])
    return {"position": list(crossing), "polyline_parameter": parameter,
            "distinct_crossings": len({round(value[0], 7) for value in hits})}


def cap_snapshot():
    caps = sorted((obj for obj in bpy.context.scene.objects if obj.type == "MESH" and obj.name.startswith("SakuraSoil_")), key=lambda o: o.name)
    if not caps:
        raise ValueError("Missing SakuraSoil cap")
    all_points, digest = [], hashlib.sha256()
    for obj in caps:
        world = points(obj)
        all_points.extend(world)
        digest.update(obj.name.encode("utf-8"))
        for point in world:
            digest.update(struct.pack("<3d", *point))
        for polygon in obj.data.polygons:
            digest.update(struct.pack("<I", len(polygon.vertices)))
            digest.update(struct.pack("<" + "I" * len(polygon.vertices), *polygon.vertices))
    low = [min(point[axis] for point in all_points) for axis in range(3)]
    high = [max(point[axis] for point in all_points) for axis in range(3)]
    outside = (high[0] < WARP_BOX["x"][0] or low[0] > WARP_BOX["x"][1]
               or high[1] < WARP_BOX["y"][0] or low[1] > WARP_BOX["y"][1])
    if not outside:
        raise ValueError("Combined SakuraSoil cap AABB is not completely outside the closed XY warp box")
    return {"names": [obj.name for obj in caps], "world_aabb": [low, high],
            "aabb_fully_outside_warp_box": outside, "world_geometry_sha256": digest.hexdigest()}


def snapshot(path):
    bpy.ops.wm.open_mainfile(filepath=str(path))
    banks = {side: grid(f"ShoreLoft_{side}", 9) for side in (-1, 1)}
    bed = grid("RiverBed_Gravel", 7)
    water = grid("RiverRibbon_SCurve_DepthStudy", 2)
    level = math.fsum(point[2] for point in water) / len(water)
    planar_error = max(abs(point[2] - level) for point in water)
    if planar_error > EPS:
        raise ValueError(f"Water is not a horizontal plane: {path} / {planar_error}")
    measurements = []
    for row in range(ROWS):
        try:
            crossings = {str(side): outer_crossing(banks[side][row * 9:(row + 1) * 9], level) for side in (-1, 1)}
        except ValueError as error:
            raise ValueError(f"{path.name} row {row}: {error}") from error
        a, b = crossings["-1"]["position"], crossings["1"]["position"]
        width = math.hypot(a[0] - b[0], a[1] - b[1])
        if not math.isfinite(width) or width <= EPS:
            raise ValueError(f"Invalid wet width: {path.name} row {row}")
        measurements.append({"row": row, "water_center_y": (water[row * 2][1] + water[row * 2 + 1][1]) / 2,
                             "wet_width_xy": width, "bank_crossings": crossings})
    # Returned records contain only Python values: loading candidate cannot
    # invalidate source RNA objects or overwrite source measurements.
    return {"water_level": level, "water_planar_max_error": planar_error,
            "counts": {"rows": ROWS, "bank_columns": 9, "bed_vertices": len(bed), "bed_columns": 7,
                       "water_vertices": len(water), "water_columns": 2},
            "cap": cap_snapshot(), "rows": measurements}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=BASE / "ridge_depth/RidgeDepthStudy.blend")
    parser.add_argument("--candidate", type=Path, default=BASE / "river_bay/RiverBayStudy.blend")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    source, candidate = args.source.resolve(), args.candidate.resolve()
    before = {str(path): sha(path) for path in (source, candidate)}
    original = snapshot(source)
    proposed = snapshot(candidate)
    if abs(original["water_level"] - proposed["water_level"]) > EPS:
        raise ValueError("Bay pass changed water plane level")
    if original["cap"]["world_geometry_sha256"] != proposed["cap"]["world_geometry_sha256"]:
        raise ValueError("SakuraSoil cap world geometry changed")
    comparisons = []
    for old, new in zip(original["rows"], proposed["rows"]):
        delta = new["wet_width_xy"] - old["wet_width_xy"]
        comparisons.append({"row": old["row"], "source_y": old["water_center_y"],
                            "candidate_y": new["water_center_y"], "source_width": old["wet_width_xy"],
                            "candidate_width": new["wet_width_xy"], "increase": delta,
                            "increase_percent": delta / old["wet_width_xy"] * 100.,
                            "source_bank_crossings": old["bank_crossings"],
                            "candidate_bank_crossings": new["bank_crossings"]})
    maximum = max(comparisons, key=lambda row: row["increase"])
    near_center = min(comparisons, key=lambda row: abs(row["source_y"] - 32.))
    for path in (source, candidate):
        if sha(path) != before[str(path)]:
            raise ValueError(f"Input blend changed during measurement: {path}")
    report = {
        "measurement_passed": True, "widening_positive": maximum["increase"] > EPS,
        "visual_approval": None, "runtime_ready": False, "source_preserved": True, "candidate_preserved": True,
        "source": str(source), "candidate": str(candidate), "input_sha256": before,
        "water_level_unchanged": True, "source_water_level": original["water_level"],
        "candidate_water_level": proposed["water_level"], "grid_counts": proposed["counts"],
        "warp_box_xy": WARP_BOX, "source_cap": original["cap"], "candidate_cap": proposed["cap"],
        "cap_world_geometry_unchanged": True, "max_width_increase": maximum,
        "near_y32": {"requested_y": 32., "sample_distance_y": abs(near_center["source_y"] - 32.), **near_center},
        "rows": comparisons,
        "scope": "Actual world-water-level crossings along each nine-vertex bank row, taking the outermost polyline intersection; XY crossing-to-crossing distance. Geometric strength measurement, not art/physics acceptance.",
    }
    output = candidate.parent / "BayWidthQA.json"
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"measurement_passed": True, "widening_positive": report["widening_positive"],
                      "maximum_increase": maximum["increase"], "maximum_percent": maximum["increase_percent"],
                      "row": maximum["row"], "y": maximum["source_y"], "output": str(output)}), flush=True)


if __name__ == "__main__":
    main()
