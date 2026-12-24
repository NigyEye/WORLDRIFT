"""Verify saved outcrop placement, not artistic quality or runtime collision."""
import hashlib
import json
import math
from pathlib import Path

import bpy
from mathutils.bvhtree import BVHTree


def tree(obj):
    obj.data.calc_loop_triangles()
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    return BVHTree.FromPolygons(points, [tuple(t.vertices) for t in obj.data.loop_triangles], all_triangles=True)


objects = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("MidgroundOutcrop_")]
soils = [tree(o) for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(("OuterSoil_", "ShoreLoft_"))]
water = tree(bpy.data.objects["RiverRibbon_SCurve_DepthStudy"])
errors = []
if len(objects) != 12:
    errors.append(f"Expected 12 linked outcrops, got {len(objects)}")
results = {}
for obj in objects:
    scale = obj.matrix_world.to_scale()
    finite = all(math.isfinite(v) for row in obj.matrix_world for v in row)
    geometry = tree(obj)
    soil_pairs = sum(len(geometry.overlap(soil)) for soil in soils)
    water_pairs = len(geometry.overlap(water))
    uniform = max(scale) - min(scale) < 1e-4
    linked_scan = obj.data.name.startswith("ScannedTemplate_") and bool(obj.data.materials)
    if not finite or not uniform or not linked_scan or not soil_pairs or water_pairs:
        errors.append(obj.name)
    results[obj.name] = {"finite_transform": finite, "uniform_scale": uniform,
                         "linked_textured_scan": linked_scan, "soil_surface_overlap_pairs": soil_pairs,
                         "water_surface_overlap_pairs": water_pairs, "triangles": len(obj.data.loop_triangles)}
source = Path(bpy.data.filepath)
report = {"passed": not errors, "errors": errors, "source_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
          "objects": results, "added_draw_triangles": sum(r["triangles"] for r in results.values()),
          "scope": "BVH surface candidates, uniform scale and source reuse; no artistic or runtime approval"}
output = source.parent / "GeometryQA.json"
output.write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps({"passed": report["passed"], "errors": errors,
                  "added_draw_triangles": report["added_draw_triangles"], "report": str(output)}))
if errors:
    raise SystemExit(1)
