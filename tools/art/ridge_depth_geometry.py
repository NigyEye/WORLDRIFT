"""Depth variation for the saved RidgeSkylineStudy (offline Blender only).

apply() adjusts one upper linked scan and preserves the visible primary peak. It never opens/saves/renders a file,
changes terrain/materials/lights, or imports assets. The caller owns those steps.
Support evidence is ray coverage + surface intersections, NOT closed-solid contact.
"""
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from review_shore_material import signature

PREFIX = "RidgeBoulder_"


def _surface(obj):
    obj.data.calc_loop_triangles()
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    faces = [tuple(t.vertices) for t in obj.data.loop_triangles]
    return BVHTree.FromPolygons(points, faces, all_triangles=True), points


def _bounds(points):
    return [[min(p[k] for p in points) for k in range(3)],
            [max(p[k] for p in points) for k in range(3)]]


def apply():
    scene = bpy.context.scene
    rocks = {o.name: o for o in scene.objects if o.type == "MESH" and o.name.startswith(PREFIX)}
    expected = {f"{PREFIX}{i:02d}" for i in range(9)}
    if set(rocks) != expected:
        raise ValueError("Expected the nine reviewed RidgeSkylineStudy objects")
    # Reject applying repeatedly or accidentally against a different composition.
    for number, center in ((6, (-107, 230)), (8, (-136, 212))):
        obj = rocks[f"{PREFIX}{number:02d}"]
        if (Vector((obj.location.x, obj.location.y)) - Vector(center)).length > .01:
            raise ValueError("Open the original RidgeSkylineStudy before each application")
    untouched = {o.name: signature(o) for o in scene.objects
                 if o.type == "MESH" and o.name != PREFIX + "06"}
    original_matrices = {name: o.matrix_world.copy() for name, o in rocks.items()}
    original_meshes = {name: o.data for name, o in rocks.items()}
    base_trees = {f"{PREFIX}{i:02d}": _surface(rocks[f"{PREFIX}{i:02d}"])[0] for i in range(4)}
    soil = [_surface(o)[0] for o in scene.objects if o.type == "MESH" and o.name.startswith("OuterSoil_")]
    if not soil:
        raise ValueError("Expected the authored OuterSoil support meshes")
    peak = _bounds(_surface(rocks[PREFIX + "08"])[1])[1][2]
    ray_top = max(200., max(_bounds(_surface(o)[1])[1][2] for o in rocks.values()) + 50.)
    ray_length = ray_top + 250.
    changes = []
    plans = [
        (6, .75, .65, [(-101., 242.)]),
    ]
    try:
        for number, factor, peak_ratio, targets in plans:
            obj = rocks[f"{PREFIX}{number:02d}"]
            before_bounds = _bounds(_surface(obj)[1])
            basis = obj.matrix_world.to_3x3().to_4x4() @ Matrix.Scale(factor, 4)
            transformed = [basis @ v.co for v in obj.data.vertices]
            local_low = min(v.z for v in transformed)
            height = max(v.z for v in transformed) - local_low
            width = max(v.x for v in transformed) - min(v.x for v in transformed)
            depth = max(v.y for v in transformed) - min(v.y for v in transformed)
            chosen = None
            for x, y in targets:
                origin = Vector((x, y, ray_top))
                soil_hits = [tree.ray_cast(origin, Vector((0, 0, -1)), ray_length)[0] for tree in soil]
                # Soil remains below the supporting base: this is not a suspended far island.
                if not any(point is not None for point in soil_hits):
                    continue
                support_hits = []
                for name, tree in base_trees.items():
                    if name != PREFIX + "03": continue
                    point, normal, _, _ = tree.ray_cast(origin, Vector((0, 0, -1)), ray_length)
                    if point is None or normal.z < .25:
                        continue
                    coverage = 0
                    for dx, dy in ((0, 0), (-width*.16, 0), (width*.16, 0), (0, -depth*.16), (0, depth*.16)):
                        hit = tree.ray_cast(Vector((x+dx, y+dy, ray_top)), Vector((0, 0, -1)), ray_length)[0]
                        coverage += hit is not None
                    if coverage >= 3:
                        support_hits.append((point.z, name, coverage))
                for support_z, name, coverage in sorted(support_hits, reverse=True):
                    for burial in (.60, .68, .76, .84, .90):
                        obj.matrix_world = Matrix.Translation((x, y, support_z-height*burial-local_low)) @ basis
                        tree, points = _surface(obj)
                        bounds = _bounds(points)
                        if bounds[1][2] > peak * peak_ratio:
                            continue
                        overlaps = len(tree.overlap(base_trees[name]))
                        if not overlaps:
                            continue
                        chosen = {"name": obj.name, "support": name, "support_z": support_z,
                                  "support_ray_coverage": coverage, "support_ray_samples": 5,
                                  "selected_support_surface_overlap_pairs": overlaps,
                                  "uniform_scale_multiplier": factor, "burial_fraction": burial,
                                  "before_bounds": before_bounds, "after_bounds": bounds,
                                  "matrix_before": [list(row) for row in original_matrices[obj.name]],
                                  "matrix_after": [list(row) for row in obj.matrix_world]}
                        break
                    if chosen: break
                if chosen: break
            if chosen is None:
                raise ValueError(f"No supported farther/lower placement found for {obj.name}")
            changes.append(chosen)
        for name, digest in untouched.items():
            if signature(bpy.data.objects[name]) != digest:
                raise ValueError(f"Unexpected geometry/UV/world-transform change: {name}")
        if any(o.data.as_pointer() != original_meshes[name].as_pointer() for name, o in rocks.items()):
            raise ValueError("Linked source mesh changed")
        for obj in rocks.values(): obj.data.calc_loop_triangles()
        triangles = sum(len(o.data.loop_triangles) for o in rocks.values())
        if triangles >= 25000:
            raise ValueError("Ridge triangle budget exceeded")
    except Exception:
        for name, matrix in original_matrices.items(): rocks[name].matrix_world = matrix
        raise
    return {"changes": changes, "ridge_objects": len(rocks), "triangles_total": triangles,
            "near_peak_object": PREFIX + "08", "near_peak_max_z_preserved": peak,
            "other_eight_ridge_signatures_preserved": True, "four_base_transforms_preserved": True,
            "unrelated_mesh_geometry_uv_world_transforms_preserved": True,
            "linked_geometry_and_material_assignments_unchanged": True,
            "lights_and_exposure_changed": False,
            "art_approval": False, "runtime_ready": False,
            "scope": "One upper scan moved farther and lower; visible primary peak 08 and other seven ridge objects preserved; 5 support rays and selected-support surface overlap. Not solid-volume/complete-footprint/collision proof. Requires visual review."}
