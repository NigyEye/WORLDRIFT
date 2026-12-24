"""Blender-side geometry audit for the Blender-authored Ash Hunter bracer.

Expected handoff: assets/meshy/ash_equipment/bracer_authored/
  Bracer.blend
  provenance.json
  Review.png
Run: blender -b --python tools/art/check_authored_bracer.py -- [handoff-dir]

The model is to be newly authored in Blender. Meshy bracer_v2 may be cited as a
visual design reference only; it must not supply mesh geometry. Provenance is
reported as declared metadata and is not treated as cryptographic proof.
"""
import bpy
import hashlib
import json
import math
import sys
from collections import defaultdict
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT = ROOT / "assets/meshy/ash_equipment/bracer_authored"
TARGET_NAME = "Review_Forearm_Front"
PLATE_PREFIX = "Armor_Plate_"
STRAP_PREFIX = "Armor_BackStrap_"
VERTICAL_AXIS = "Z"  # Blender scene vertical; target's local Z must also be up.
TARGET_CLEARANCE = 0.03
MAX_CUFF_HEIGHT = 0.50
MAX_TRIANGLES = 4000


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def object_vertices_in_target_local(obj, target):
    inv = target.matrix_world.inverted()
    return [inv @ (obj.matrix_world @ v.co) for v in obj.data.vertices]


def edge_topology(mesh):
    face_use = defaultdict(int)
    for poly in mesh.polygons:
        for i, a in enumerate(poly.vertices):
            b = poly.vertices[(i + 1) % len(poly.vertices)]
            face_use[tuple(sorted((a, b)))] += 1
    return {
        "boundary_edges": sum(n == 1 for n in face_use.values()),
        "nonmanifold_edges": sum(n != 2 for n in face_use.values()),
    }


def obj_bounds_target_local(obj, target):
    verts = object_vertices_in_target_local(obj, target)
    if not verts:
        return None
    low = [min(v[i] for v in verts) for i in range(3)]
    high = [max(v[i] for v in verts) for i in range(3)]
    return {"min": low, "max": high, "dimensions": [high[i] - low[i] for i in range(3)]}


def main(folder):
    blend = folder / "Bracer.blend"
    provenance_path = folder / "manifest.json"
    review = folder / "Review.png"
    report_path = folder / "QA_geometry.json"
    if not blend.is_file() or not provenance_path.is_file() or not review.is_file():
        raise SystemExit(f"Expected Bracer.blend, provenance.json and Review.png in {folder}")

    # This process opens the handoff scene read-only and writes only a JSON report.
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    scene = bpy.context.scene
    provenance = json.loads(provenance_path.read_text(encoding="utf-8"))
    meshes = [o for o in scene.objects if o.type == "MESH"]
    target = next((o for o in meshes if o.name == TARGET_NAME), None)
    plates = sorted((o for o in meshes if o.name.startswith(PLATE_PREFIX)), key=lambda o: o.name)
    straps = sorted((o for o in meshes if o.name.startswith(STRAP_PREFIX)), key=lambda o: o.name)
    armor = [o for o in meshes if o.name.startswith("Armor_")]

    target_info = None
    target_bvh = None
    if target:
        target_info = {
            "name": target.name,
            "dimensions_scene_units": list(target.dimensions),
            "bbox_target_local": obj_bounds_target_local(target, target),
        }
        depsgraph = bpy.context.evaluated_depsgraph_get()
        target_bvh = BVHTree.FromObject(target, depsgraph, epsilon=0.0)

    per_object = []
    total_triangles = 0
    finite_vertices = True
    all_vertex_clearances = []
    overlap_pairs = []
    union_low = [float("inf")] * 3
    union_high = [float("-inf")] * 3
    target_half = [float(d) * 0.5 for d in target.dimensions] if target else None

    for obj in armor:
        me = obj.data
        coords = [obj.matrix_world @ v.co for v in me.vertices]
        finite_count = sum(all(math.isfinite(float(c)) for c in v) for v in coords)
        finite_vertices &= finite_count == len(coords)
        triangles = sum(max(0, len(poly.vertices) - 2) for poly in me.polygons)
        total_triangles += triangles
        bounds = obj_bounds_target_local(obj, target) if target else None
        if bounds:
            for i in range(3):
                union_low[i] = min(union_low[i], bounds["min"][i])
                union_high[i] = max(union_high[i], bounds["max"][i])
        inside_count = 0
        min_vertex_distance = None
        if target:
            for v in object_vertices_in_target_local(obj, target):
                delta = [max(abs(float(v[i])) - target_half[i], 0.0) for i in range(3)]
                distance = math.sqrt(sum(x * x for x in delta))
                if distance <= 1e-7:
                    inside_count += 1
                min_vertex_distance = distance if min_vertex_distance is None else min(min_vertex_distance, distance)
            if target_bvh:
                depsgraph = bpy.context.evaluated_depsgraph_get()
                obj_bvh = BVHTree.FromObject(obj, depsgraph, epsilon=0.0)
                hits = obj_bvh.overlap(target_bvh)
                if hits:
                    overlap_pairs.append({"object": obj.name, "triangle_pair_count": len(hits)})
        all_vertex_clearances.append(min_vertex_distance)
        per_object.append({
            "name": obj.name,
            "kind": "plate" if obj.name.startswith(PLATE_PREFIX) else "strap",
            "vertices": len(me.vertices),
            "triangles": triangles,
            "finite_vertices": finite_count,
            "vertex_count": len(me.vertices),
            "inside_target_box_vertices": inside_count,
            "minimum_vertex_distance_to_target_box": min_vertex_distance,
            "target_local_bbox": bounds,
            "materials": [m.name if m else None for m in me.materials],
            **edge_topology(me),
        })

    arm_height = float(target.dimensions["XYZ".index(VERTICAL_AXIS)]) if target else None
    cuff_height = union_high["XYZ".index(VERTICAL_AXIS)] - union_low["XYZ".index(VERTICAL_AXIS)] if target and armor else None
    centered_upper_gap = (arm_height - cuff_height) * 0.5 if arm_height is not None and cuff_height is not None else None
    centered_lower_gap = centered_upper_gap
    min_clearance = min((d for d in all_vertex_clearances if d is not None), default=None)

    report = {
        "status": "GEOMETRY_AUDIT_ONLY; NO AUTOMATIC ACCEPTANCE",
        "blend": str(blend.resolve()),
        "blend_sha256": sha256(blend),
        "review_image": str(review.resolve()),
        "provenance_declaration": provenance,
        "provenance_interpretation": "The scene is declared Blender-authored; Meshy geometry provenance cannot be proven from mesh bytes alone. Compare scene/source history manually if provenance is in doubt.",
        "target_object_found": target is not None,
        "target": target_info,
        "separate_plate_mesh_object_count": len(plates),
        "separate_strap_mesh_object_count": len(straps),
        "total_armor_triangle_count": total_triangles,
        "triangle_budget_at_most_4000": total_triangles <= MAX_TRIANGLES,
        "all_candidate_vertices_finite": finite_vertices,
        "arm_surface_triangle_intersections": overlap_pairs,
        "armor_vertices_inside_target_box_count": sum(o["inside_target_box_vertices"] for o in per_object),
        "minimum_vertex_distance_from_target_box": min_clearance,
        "minimum_clearance_at_least_0_03": bool(min_clearance is not None and min_clearance >= TARGET_CLEARANCE),
        "cuff_height_scene_units_along_target_local_vertical": cuff_height,
        "cuff_height_at_most_0_50": bool(cuff_height is not None and cuff_height <= MAX_CUFF_HEIGHT + 1e-6),
        "centered_upper_end_gap_scene_units": centered_upper_gap,
        "centered_lower_end_gap_scene_units": centered_lower_gap,
        "per_object_geometry": per_object,
        "limitations": [
            "Clearance uses mesh vertices plus BVH surface intersection against the oriented target-box mesh; it is not a Roblox animation or import test.",
            "A rendered image and manual Blender inspection are still required for layering, clean surfaces, and appearance.",
            "Material naming alone does not prove appropriate PBR maps or runtime visual quality."
        ],
    }
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(Path(args[0]) if args else DEFAULT)
