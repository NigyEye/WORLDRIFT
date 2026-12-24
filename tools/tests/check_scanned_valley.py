"""Blender-side numeric QA for the staged scanned valley.

Run with the staged blend already open, for example:
  blender --background assets/environment/scanned_valley/Valley.blend --python \
    tools/tests/check_scanned_valley.py -- --manifest assets/environment/scanned_valley/manifest.json

The checker is intentionally outside the production exporter.  It reads the
manifest and the real evaluated mesh vertices, writes a JSON report, and exits
non-zero when geometry claims disagree with the saved .blend.
"""
import argparse
import json
import math
from pathlib import Path
import sys

import bpy


ROOT = Path(__file__).resolve().parents[2]
DEFAULT_MANIFEST = ROOT / "assets/environment/scanned_valley/manifest.json"
DEFAULT_OUTPUT = ROOT / "assets/environment/scanned_valley/ScannedValleyQA.json"
TOLERANCE = 1e-3


def parser():
    result = argparse.ArgumentParser(description=__doc__)
    result.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    result.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    return result


def blender_args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def finite(value):
    return isinstance(value, (int, float)) and math.isfinite(value)


def finite_json(value):
    if isinstance(value, dict):
        return all(finite_json(item) for item in value.values())
    if isinstance(value, list):
        return all(finite_json(item) for item in value)
    return not isinstance(value, float) or math.isfinite(value)


def world_vertices(obj):
    return [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]


def roblox(point):
    """Blender X/Y/Z -> Roblox X/Y/Z for this staged scene."""
    return (point.x, point.z, -point.y)


def bounds(points):
    return [[min(point[index] for point in points), max(point[index] for point in points)] for index in range(3)]


def require(errors, condition, message):
    if not condition:
        errors.append(message)


def main():
    args = parser().parse_args(blender_args())
    manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
    errors = []
    river = manifest.get("river", {})
    placements = manifest.get("placements", [])

    require(errors, finite_json(manifest), "manifest contains non-finite numeric value")
    require(errors, manifest.get("production_changed") is False, "staged manifest reports a production change")
    require(errors, manifest.get("placement_count") == len(placements), "placement_count disagrees with placements")
    require(errors, river.get("half_width_studs_range") == [8.0, 9.56], "manifest half-width must be [8.0, 9.56]")
    require(errors, river.get("width_studs_range") == [16.0, 19.12], "manifest full width must be [16.0, 19.12]")
    require(errors, finite(river.get("water_y")), "manifest water_y is not finite")

    river_meshes = [obj for obj in bpy.data.objects if obj.type == "MESH" and obj.name.startswith("RiverRibbon_SCurve_")]
    river_obj = river_meshes[0] if len(river_meshes) == 1 else None
    require(errors, river_obj is not None, "expected exactly one RiverRibbon_SCurve mesh")
    foundations = [bpy.data.objects.get("BuriedFoundation_-1"), bpy.data.objects.get("BuriedFoundation_1")]
    actual_foundations = [obj for obj in bpy.data.objects if obj.name.startswith("BuriedFoundation_")]
    require(errors, all(obj and obj.type == "MESH" for obj in foundations), "expected exactly two named BuriedFoundation meshes")
    require(errors, len(actual_foundations) == 2, f"expected two foundation meshes, found {len(actual_foundations)}")

    rock_objects = []
    actual_points = []
    base_deltas = []
    for placement in placements:
        obj = bpy.data.objects.get(placement["object"])
        require(errors, obj is not None and obj.type == "MESH", f"missing placed rock: {placement['object']}")
        if not obj or obj.type != "MESH":
            continue
        points = world_vertices(obj)
        require(errors, bool(points), f"placed rock has no vertices: {obj.name}")
        require(errors, all(math.isfinite(value) for point in points for value in point), f"non-finite world vertex: {obj.name}")
        if points:
            measured_base = min(point.z for point in points)
            expected_base = placement.get("base_height")
            require(errors, finite(expected_base), f"missing finite base_height: {obj.name}")
            if finite(expected_base):
                base_deltas.append(abs(measured_base - expected_base))
                require(errors, abs(measured_base - expected_base) <= TOLERANCE,
                        f"base misalignment {obj.name}: expected {expected_base:.3f}, got {measured_base:.3f}")
        rock_objects.append(obj)
        actual_points.extend(points)

    require(errors, len(rock_objects) == 51, f"expected 51 finite placed rocks, found {len(rock_objects)}")
    require(errors, len([obj for obj in bpy.data.objects if obj.name.startswith("ScannedRock_")]) == 51,
            "scene has extra or missing ScannedRock objects")
    require(errors, len(rock_objects) == manifest.get("placement_count"), "real placed-rock count differs from manifest")
    require(errors, sum(len(obj.data.polygons) for obj in rock_objects) == manifest.get("native_draw_triangle_count"),
            "rock mesh face total differs from native_draw_triangle_count")

    water_widths = []
    foundation_faces = 0
    foundation_edge_heights = []
    foundation_edge_offsets = []
    if river_obj and river_obj.type == "MESH":
        river_points = world_vertices(river_obj)
        actual_points.extend(river_points)
        require(errors, len(river_points) == river.get("ribbon_sample_count", 0) * 2,
                "river vertex count does not match manifest sample count")
        require(errors, len(river_obj.data.polygons) == max(0, river.get("ribbon_sample_count", 0) - 1),
                "river face count does not match samples")
        require(errors, all(math.isfinite(value) for point in river_points for value in point), "river has non-finite world vertices")
        water_y = river.get("water_y")
        if finite(water_y):
            require(errors, all(abs(point.z - water_y) <= TOLERANCE for point in river_points),
                    "river vertices are not level at manifest water_y")
        for index in range(0, len(river_points), 2):
            water_widths.append((river_points[index] - river_points[index + 1]).length)
        require(errors, bool(water_widths) and abs(min(water_widths) - 16.0) <= TOLERANCE,
                f"actual river min full width must be 16.0, got {min(water_widths, default=float('nan')):.3f}")
        require(errors, bool(water_widths) and abs(max(water_widths) - 19.12) <= TOLERANCE,
                f"actual river max full width must be 19.12, got {max(water_widths, default=float('nan')):.3f}")

        for foundation in foundations:
            if not foundation or foundation.type != "MESH":
                continue
            points = world_vertices(foundation)
            actual_points.extend(points)
            foundation_faces += len(foundation.data.polygons)
            require(errors, len(points) == river.get("ribbon_sample_count", 0) * 4,
                    f"foundation vertex count is wrong: {foundation.name}")
            require(errors, all(math.isfinite(value) for point in points for value in point),
                    f"foundation has non-finite world vertices: {foundation.name}")
            for sample, center_index in enumerate(range(0, len(river_points), 2)):
                edge = points[sample * 4]
                center = (river_points[center_index] + river_points[center_index + 1]) * 0.5
                foundation_edge_heights.append(edge.z)
                foundation_edge_offsets.append(math.hypot(edge.x - center.x, edge.y - center.y))

        require(errors, foundation_faces == 240, f"expected 240 foundation faces total, got {foundation_faces}")
        if finite(water_y) and foundation_edge_heights:
            expected_foundation_y = water_y - 0.2
            require(errors, all(abs(height - expected_foundation_y) <= TOLERANCE for height in foundation_edge_heights),
                    f"foundation inner edge must be water_y - 0.2 ({expected_foundation_y:.3f})")
        if water_widths and foundation_edge_offsets:
            expected_offsets = [width * .5 for width in water_widths]
            require(errors, all(abs(offset - expected_offsets[index % len(expected_offsets)]) <= TOLERANCE
                                for index, offset in enumerate(foundation_edge_offsets)),
                    "foundation inner edge is not horizontally aligned with water edge")

    require(errors, bool(actual_points), "scene had no checked mesh vertices")
    require(errors, all(math.isfinite(value) for point in actual_points for value in point), "scene bounds include non-finite value")
    blender_bounds = bounds(actual_points) if actual_points else []
    roblox_bounds = bounds([roblox(point) for point in actual_points]) if actual_points else []

    report = {
        "passed": not errors,
        "errors": errors,
        "manifest": str(args.manifest),
        "blend": bpy.data.filepath,
        "rock_count": len(rock_objects),
        "rock_faces": sum(len(obj.data.polygons) for obj in rock_objects),
        "max_rock_base_alignment_error": max(base_deltas, default=None),
        "river_vertices": len(world_vertices(river_obj)) if river_obj and river_obj.type == "MESH" else 0,
        "water_full_width_range": [min(water_widths), max(water_widths)] if water_widths else [],
        "foundation_mesh_count": sum(obj is not None for obj in foundations),
        "foundation_faces": foundation_faces,
        "foundation_inner_y_range": [min(foundation_edge_heights), max(foundation_edge_heights)] if foundation_edge_heights else [],
        "blender_world_bounds_xyz": blender_bounds,
        "roblox_world_bounds_xyz": roblox_bounds,
    }
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
