"""Inspect the saved candidate, never the manifest.

blender --background CliffStudy.blend --python-exit-code 1 --python this.py
Numeric checks are conservative geometry QA, not art or physical stability approval.
"""
import json
import math
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def main():
    errors = []
    scene = bpy.context.scene
    expected = {f"RidgeBoulder_{i:02d}" for i in range(15)}
    found = {o.name for o in scene.objects if o.name.startswith("RidgeBoulder_")}
    if found != expected:
        errors.append(f"ridge object set mismatch: missing={sorted(expected-found)}, extra={sorted(found-expected)}")
    old = sorted(o.name for o in scene.objects
                 if o.name.startswith(("DistantMountainside", "DistantCapstone")))
    if old:
        errors.append(f"obsolete skyline objects remain: {old}")
    depsgraph = bpy.context.evaluated_depsgraph_get()
    trees, details, rock_points = {}, {}, {}
    for name in sorted(found):
        obj = scene.objects[name]
        if obj.type != "MESH":
            errors.append(f"{name}: not a mesh")
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            points = [evaluated.matrix_world @ v.co for v in mesh.vertices]
            mesh.calc_loop_triangles()
            triangles = [tuple(t.vertices) for t in mesh.loop_triangles]
            if not points or not triangles or any(not math.isfinite(c) for p in points for c in p):
                errors.append(f"{name}: empty or nonfinite evaluated geometry")
                continue
            basis = evaluated.matrix_world.to_3x3()
            axes = [basis.col[i] for i in range(3)]
            scales = [a.length for a in axes]
            uniform = min(scales) > 0 and max(scales)-min(scales) <= max(scales)*1e-5
            orthogonal = all(abs(axes[i].normalized().dot(axes[j].normalized())) < 1e-5
                             for i, j in ((0, 1), (0, 2), (1, 2))) if min(scales) > 0 else False
            if not uniform or not orthogonal or basis.determinant() <= 0:
                errors.append(f"{name}: nonuniform, sheared or mirrored transform")
            trees[name] = BVHTree.FromPolygons(points, triangles, all_triangles=True)
            rock_points[name] = points
            details[name] = {"vertices": len(points), "triangles": len(triangles),
                             "world_min": [min(p[i] for p in points) for i in range(3)],
                             "world_max": [max(p[i] for p in points) for i in range(3)],
                             "axis_scales": scales}
        finally:
            evaluated.to_mesh_clear()
    soil_report = {}
    soil = scene.objects.get("RidgeSoilInfill")
    if soil is None or soil.type != "MESH":
        errors.append("missing RidgeSoilInfill mesh")
    else:
        evaluated = soil.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            points = [evaluated.matrix_world @ v.co for v in mesh.vertices]
            mesh.calc_loop_triangles()
            finite = bool(points) and all(math.isfinite(c) for p in points for c in p)
            normals_finite = all(math.isfinite(c) for face in mesh.polygons for c in face.normal)
            edge_faces = defaultdict(list)
            for face in mesh.polygons:
                vertices = list(face.vertices)
                for a, b in zip(vertices, vertices[1:] + vertices[:1]):
                    edge_faces[tuple(sorted((a, b)))].append((a, b))
            nonmanifold = sum(len(faces) != 2 for faces in edge_faces.values())
            inconsistent = sum(len(faces) == 2 and faces[0] != tuple(reversed(faces[1]))
                               for faces in edge_faces.values())
            degenerate = sum(t.area < 1e-10 for t in mesh.loop_triangles)
            soil_report = {"finite_vertices": finite, "finite_normals": normals_finite,
                           "nonmanifold_edges": nonmanifold, "inconsistent_winding_edges": inconsistent,
                           "degenerate_triangles": degenerate, "base_rock_contacts": {}}
            if not finite or not normals_finite or nonmanifold or inconsistent or degenerate:
                errors.append("soil geometry is nonfinite, degenerate, nonmanifold or inconsistently wound")
            if finite:
                soil_tree = BVHTree.FromPolygons(points, [tuple(t.vertices) for t in mesh.loop_triangles], all_triangles=True)
                soil_min = [min(p[i] for p in points) for i in range(3)]
                soil_max = [max(p[i] for p in points) for i in range(3)]
                soil_report["world_min"] = soil_min
                soil_report["world_max"] = soil_max
                for i in range(6):
                    name = f"RidgeBoulder_{i:02d}"
                    if name not in trees:
                        continue
                    low, high = details[name]["world_min"], details[name]["world_max"]
                    bounds_overlap = all(low[j] <= soil_max[j] and high[j] >= soil_min[j] for j in range(3))
                    pairs = len(soil_tree.overlap(trees[name]))
                    # The authored soil is a closed, single-valued height field
                    # with a flat underside. Full containment is distinct from
                    # surface contact: check every evaluated rock vertex, not
                    # just bounds or the sparse contact probes below.
                    buried_count = 0
                    missing_top_count = 0
                    containment_max_above_top = None
                    for point in rock_points[name]:
                        top = soil_tree.ray_cast(Vector((point.x, point.y, 100)),
                                                 Vector((0, 0, -1)), 100-soil_min[2]+1)[0]
                        if top is None:
                            missing_top_count += 1
                            continue
                        above = point.z - top.z
                        containment_max_above_top = (above if containment_max_above_top is None
                                                     else max(containment_max_above_top, above))
                        if above <= 1e-5 and point.z >= soil_min[2]-1e-5:
                            buried_count += 1
                    fully_buried = buried_count == len(rock_points[name])
                    probes = []
                    ray_start = max(high[2], soil_max[2]) + 1
                    ray_length = ray_start - min(low[2], soil_min[2]) + 1
                    for fx in (.25, .5, .75):
                        for fy in (.25, .5, .75):
                            x, y = low[0] + (high[0]-low[0])*fx, low[1] + (high[1]-low[1])*fy
                            hit = soil_tree.ray_cast(Vector((x, y, ray_start)), Vector((0, 0, -1)), ray_length)[0]
                            rock_hit = trees[name].ray_cast(Vector((x, y, ray_start)), Vector((0, 0, -1)), ray_length)[0]
                            if hit is not None:
                                probes.append({"xy": [x, y], "soil_top_z": hit.z,
                                               "rock_top_z": rock_hit.z if rock_hit is not None else None,
                                               "soil_top_within_rock_z_bounds": low[2] <= hit.z <= high[2]})
                    soil_report["base_rock_contacts"][name] = {"bounds_overlap": bounds_overlap,
                        "surface_overlap_candidates": pairs, "top_ray_probes": probes,
                        "classification": "surface_contact_candidate" if bounds_overlap and pairs else
                                          "fully_buried" if fully_buried else "unsupported_by_soil_evidence",
                        "fully_buried": fully_buried, "containment_checked_vertices": len(rock_points[name]),
                        "containment_vertices_inside": buried_count, "containment_missing_top_rays": missing_top_count,
                        "containment_max_above_soil_top": containment_max_above_top,
                        "containment_min_above_soil_bottom": low[2]-soil_min[2]}
                    if (not bounds_overlap or not pairs) and not fully_buried:
                        errors.append(f"{name}: no soil bounds/surface overlap evidence")
        finally:
            evaluated.to_mesh_clear()
    edges = []
    neighbors = {name: set() for name in trees}
    names = sorted(trees)
    for i, name in enumerate(names):
        for other in names[:i]:
            count = len(trees[name].overlap(trees[other]))
            if count:
                edges.append({"a": name, "b": other, "surface_overlap_candidates": count})
                neighbors[name].add(other)
                neighbors[other].add(name)
    # First six are the designed base course. Inspect their actual world bounds;
    # metadata cannot stand in for contact with the intended buried plane.
    roots = set()
    for i in range(6):
        name = f"RidgeBoulder_{i:02d}"
        if name in details:
            low, high = details[name]["world_min"][2], details[name]["world_max"][2]
            if abs(low + 12) > 1e-3 or high <= -12:
                errors.append(f"{name}: base does not reach designed burial plane -12")
            else:
                roots.add(name)
    connected = set(roots)
    pending = list(roots)
    while pending:
        for neighbor in neighbors[pending.pop()] - connected:
            connected.add(neighbor)
            pending.append(neighbor)
    disconnected = sorted(set(trees) - connected)
    if disconnected:
        errors.append(f"no surface overlap path to base course: {disconnected}")
    report = {"passed": not errors, "errors": errors, "blend": bpy.data.filepath,
              "ridge_objects": details, "obsolete_objects": old, "overlap_edges": edges,
              "base_connected": sorted(connected), "soil": soil_report,
              "scope": "evaluated world geometry; conservative BVH overlap connectivity only; does not prove gravity support, terrain contact, artistic quality or Roblox runtime behavior"}
    output = Path(__file__).resolve().parents[2] / "assets/environment/cliff_study/RidgeGeometryQA.json"
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"passed": report["passed"], "errors": errors,
                      "ridge_count": len(details), "overlap_edge_count": len(edges),
                      "fully_buried_base_count": sum(contact.get("fully_buried", False)
                          for contact in soil_report.get("base_rock_contacts", {}).values()),
                      "report": str(output)}, indent=2))
    if errors:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
