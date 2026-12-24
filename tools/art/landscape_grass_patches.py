"""Join curved authored blades into a few irregular, ground-probed mesh patches.

Reuses four existing grass-clump meshes. No Terrain primitives, downloads,
textures generated from noise, or thousands of separate runtime objects.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def surface(obj):
    obj.data.calc_loop_triangles()
    points = [obj.matrix_world @ v.co for v in obj.data.vertices]
    return {"tree": BVHTree.FromPolygons(points, [tuple(t.vertices) for t in obj.data.loop_triangles], all_triangles=True),
            "low": Vector(tuple(min(p[i] for p in points) for i in range(3))),
            "high": Vector(tuple(max(p[i] for p in points) for i in range(3)))}


def probe(surfaces, x, y):
    hits = []
    for item in surfaces:
        if item["low"].x <= x <= item["high"].x and item["low"].y <= y <= item["high"].y:
            point, normal, _, _ = item["tree"].ray_cast(Vector((x, y, 150)), Vector((0, 0, -1)), 300)
            if point is not None:
                hits.append((point, normal))
    return max(hits, key=lambda hit: hit[0].z) if hits else None


def material():
    mat = bpy.data.materials.new("Meadow blade root-to-tip colour")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .84
    shader.inputs["Subsurface Weight"].default_value = .07
    shader.inputs["Subsurface Radius"].default_value = (.08, .04, .02)
    color = mat.node_tree.nodes.new("ShaderNodeVertexColor"); color.layer_name = "Color"
    mat.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    return mat


def build(patches=None, target_clumps=72, ribbons=None, object_prefix="MeadowPatch_", allow_dry_over_water_apron=False, random_seed=39176, natural_height_variation=False, edge_density_fade=False, placement_filter=None):
    if not isinstance(object_prefix, str) or not object_prefix or not object_prefix.endswith("_"):
        raise ValueError("Grass object prefix must be a nonempty string ending in underscore")
    if placement_filter is not None and not callable(placement_filter):
        raise ValueError("placement_filter must be callable(dx, dy) -> bool")
    for obj in list(bpy.data.objects):
        if obj.name.startswith(object_prefix):
            bpy.data.objects.remove(obj, do_unlink=True)
    templates = sorted((m for m in bpy.data.meshes if m.name.startswith("GrassClumpTemplate_")), key=lambda m: m.name)
    if len(templates) != 4:
        raise ValueError("Expected the four existing curved grass-clump templates")
    template_faces = {}
    for mesh in templates:
        mesh.calc_loop_triangles()
        template_faces[mesh] = [tuple(t.vertices) for t in mesh.loop_triangles]
    soil, rocks, water = [], [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        if obj.name.startswith(("ShoreLoft_", "OuterSoil_", "SakuraSoil_")):
            soil.append(surface(obj))
        elif obj.name.startswith(("ScannedRock_", "CoastalCliff_", "RidgeBoulder_", "MidgroundOutcrop_")):
            rocks.append(surface(obj))
        elif obj.name == "RiverRibbon_SCurve_DepthStudy":
            water.append(surface(obj))
    if not soil or len(water) != 1:
        raise ValueError("Expected authored soil and the river surface")
    if patches is None:
        patches = [(-83, 78, 10, 7), (-118, 102, 12, 9), (-88, 145, 11, 8),
                   (-126, 187, 13, 10), (-55, 18, 8, 6), (-15, 8, 7, 6), (48, 4, 7, 8)]
    if ribbons is not None:
        patches = [(path[len(path)//2][0], path[len(path)//2][1], 0, 0) for path in ribbons]
    rng = random.Random(random_seed)
    mat = material()
    report = []
    dry_apron_clumps = 0
    for patch_index, (cx, cy, rx, ry) in enumerate(patches):
        vertices, faces, colors, roots, ranges = [], [], [], [], []
        placed_height_factors = []
        if ribbons is not None:
            path = ribbons[patch_index]
            lengths = [math.hypot(b[0]-a[0], b[1]-a[1]) for a,b in zip(path,path[1:])]
            total_length = sum(lengths)
            if not total_length:
                raise ValueError("Ribbon needs a nonzero path")
        attempts, rejected = 0, {"shape": 0, "spacing": 0, "soil": 0, "water": 0, "rock": 0, "slope": 0, "blade_intersection": 0}
        while len(roots) < target_clumps and attempts < target_clumps * 80:
            attempts += 1
            if ribbons is None:
                dx, dy = rng.uniform(-rx, rx), rng.uniform(-ry, ry)
                if placement_filter is not None and not placement_filter(dx, dy):
                    rejected["shape"] += 1; continue
                if placement_filter is None:
                    boundary = .66 + .14 * math.sin(dx * .65 + patch_index) * math.cos(dy * .7) + .09 * math.sin(dx * 1.3 - dy * .9)
                    if (dx / rx) ** 2 + (dy / ry) ** 2 > boundary:
                        rejected["shape"] += 1; continue
                if edge_density_fade:
                    boundary_or_one = 1.0 if placement_filter is not None else boundary
                    rho_squared = ((dx / rx) ** 2 + (dy / ry) ** 2) / boundary_or_one
                    if rng.random() > max(0., 1. - rho_squared) ** .8:
                        rejected["shape"] += 1; continue
                x, y = cx + dx, cy + dy
            else:
                distance = rng.uniform(0,total_length)
                path_distance = distance
                for segment, length in enumerate(lengths):
                    if distance <= length or segment == len(lengths)-1:
                        break
                    distance -= length
                a,b = path[segment],path[segment+1]
                t = distance / length
                width = a[2] + (b[2]-a[2])*t
                width *= .8 + .15*math.sin(path_distance*.65+patch_index) + .08*math.sin(path_distance*1.7)
                offset = rng.gauss(0,width*.43)
                if abs(offset)>width:
                    rejected["shape"] += 1; continue
                x = a[0]+(b[0]-a[0])*t-(b[1]-a[1])/length*offset
                y = a[1]+(b[1]-a[1])*t+(b[0]-a[0])/length*offset
            spacing_squared = .045 if ribbons is not None else .42
            if any((x - p[0]) ** 2 + (y - p[1]) ** 2 < spacing_squared for p in roots):
                rejected["spacing"] += 1; continue
            hit = probe(soil, x, y)
            if not hit:
                rejected["soil"] += 1; continue
            position, normal = hit
            if normal.z < .88:
                rejected["slope"] += 1; continue
            burial = .08 if ribbons is not None else .12
            water_hit = probe(water, x, y)
            dry_above_apron = False
            if water_hit:
                dry_above_apron = bool(allow_dry_over_water_apron and position.z - burial >= water_hit[0].z + .05)
                if not dry_above_apron:
                    rejected["water"] += 1; continue
            rock = probe(rocks, x, y)
            if rock and rock[0].z > position.z + .1:
                rejected["rock"] += 1; continue
            mesh = templates[len(roots) % len(templates)]
            scale = rng.uniform(.78, 1.14) if ribbons is not None else rng.uniform(.72, 1.35)
            short = ribbons is not None and rng.random() > .045
            height_factor = rng.uniform(.38,.70) if short else rng.uniform(.95,1.25) if ribbons is not None else 1
            if natural_height_variation:
                height_band = rng.random()
                height_factor = (rng.uniform(.28, .62) if height_band < .70 else
                                 rng.uniform(.62, .95) if height_band < .96 else rng.uniform(1.05, 1.35))
            growth = (normal * .25 + Vector((0, 0, .75))).normalized()
            transform = Matrix.Translation(position - Vector((0, 0, burial))) @ growth.to_track_quat("Z", "Y").to_matrix().to_4x4() @ Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Diagonal((scale,scale,scale*height_factor,1))
            points = [transform @ v.co for v in mesh.vertices]
            low = Vector(tuple(min(p[i] for p in points) for i in range(3)))
            high = Vector(tuple(max(p[i] for p in points) for i in range(3)))
            obstacles = [item for item in (*rocks, *water) if all(low[i]-.003 <= item["high"][i] and high[i]+.003 >= item["low"][i] for i in range(3))]
            if obstacles:
                blades = BVHTree.FromPolygons(points, template_faces[mesh], all_triangles=True, epsilon=.002)
                if any(blades.overlap(item["tree"]) for item in obstacles):
                    rejected["blade_intersection"] += 1; continue
            start = len(vertices)
            face_start = len(faces)
            vertices.extend(points)
            faces.extend(tuple(start + i for i in f) for f in template_faces[mesh])
            height = max(v.co.z for v in mesh.vertices)
            tint = rng.uniform(.86, 1.13)
            for v in mesh.vertices:
                t = max(0, min(1, v.co.z / height))
                colors.append(tuple((a + (b - a) * t) * tint for a, b in zip((.035, .075, .016), (.12, .225, .045))))
            roots.append((x, y, position.z - burial))
            if dry_above_apron: dry_apron_clumps += 1
            placed_height_factors.append(height_factor)
            ranges.append((start,len(vertices),face_start,len(faces)))
        if len(roots) < target_clumps // 3:
            raise ValueError(f"Patch {patch_index} has insufficient valid ground: {len(roots)} / {rejected}")
        anchor_hit = probe(soil, cx, cy)
        anchor = Vector((cx, cy, anchor_hit[0].z if anchor_hit else 0))
        objects, total_triangles = [], 0
        for chunk,start_clump in enumerate(range(0,len(ranges),256)):
            selected = ranges[start_clump:start_clump+256]
            v0,v1,f0,f1 = selected[0][0],selected[-1][1],selected[0][2],selected[-1][3]
            data = bpy.data.meshes.new(f"MeadowPatchMesh_{patch_index}_{chunk}" if object_prefix == "MeadowPatch_" else f"{object_prefix}Mesh_{patch_index}_{chunk}")
            data.from_pydata([p-anchor for p in vertices[v0:v1]], [], [tuple(i-v0 for i in face) for face in faces[f0:f1]])
            data.materials.append(mat)
            color = data.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
            for item,rgb in zip(color.data,colors[v0:v1]): item.color=(*rgb,1)
            for polygon in data.polygons: polygon.use_smooth=True
            data.update(); data.calc_loop_triangles()
            degenerate = sum(t.area<1e-10 for t in data.loop_triangles)
            if degenerate or len(data.vertices)>60000 or len(data.loop_triangles)>20000:
                raise ValueError(f"Invalid or oversized grass chunk {patch_index}/{chunk}")
            obj = bpy.data.objects.new(f"{object_prefix}{patch_index}_{chunk}",data)
            bpy.context.scene.collection.objects.link(obj); obj.location=anchor
            objects.append(obj.name); total_triangles+=len(data.loop_triangles)
        print(f"[Meadow] region {patch_index}: {len(roots)} clumps, {len(objects)} meshes, {total_triangles} triangles",flush=True)
        heights = sorted(placed_height_factors)
        height_summary = {"minimum": heights[0], "p10": heights[int((len(heights)-1)*.10)],
                          "median": heights[(len(heights)-1)//2], "p90": heights[int((len(heights)-1)*.90)], "maximum": heights[-1]} if heights else {}
        report.append({"height_factor_summary": height_summary, "name": f"MeadowRegion_{patch_index}", "objects": objects, "clumps": len(roots), "blades_per_clump": 9,
                       "triangles": total_triangles, "vertices": len(vertices),
                       "root_burial_studs": burial, "root_anchors_world": roots, "rejected": rejected,
                       "degenerate_triangles": 0, "attempts": attempts})
    # New objects use location, whose matrix_world remains stale until evaluation.
    # Callers immediately build world-space BVHs; evaluate once after all chunks.
    bpy.context.view_layer.update()
    return {"random_seed": random_seed, "natural_height_variation": bool(natural_height_variation),
            "edge_density_fade": bool(edge_density_fade), "object_prefix": object_prefix, "allow_dry_over_water_apron": bool(allow_dry_over_water_apron),
            "placed_dry_clumps_above_water_apron": dry_apron_clumps, "patch_objects": sum(len(p["objects"]) for p in report), "regions": len(report), "clumps": sum(p["clumps"] for p in report),
            "added_triangles": sum(p["triangles"] for p in report), "patches": report,
            "object_transforms_evaluated_before_return": True,
            "source": "four existing authored curved grass-clump meshes joined into low-core tapered ribbons" if ribbons is not None else "four authored curved clump meshes joined into irregular patches",
            "runtime_ready": False, "art_approval": False, "wind_ready": False}


if __name__ == "__main__":
    import argparse
    import json
    import sys
    parser = argparse.ArgumentParser(description="Read-only placement context from the open Blender study")
    parser.add_argument("--inspect-near", nargs=2, type=float, required=True)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    rows = []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH" or not obj.name.startswith(("ScannedRock_", "CoastalCliff_", "MidgroundOutcrop_")):
            continue
        points = [obj.matrix_world @ Vector(v) for v in obj.bound_box]
        low = [min(v[i] for v in points) for i in range(3)]
        high = [max(v[i] for v in points) for i in range(3)]
        distance = math.sqrt(sum(max(low[i] - args.inspect_near[i], 0, args.inspect_near[i] - high[i]) ** 2 for i in range(2)))
        rows.append({"name": obj.name, "distance": distance, "low": low, "high": high})
    print(json.dumps(sorted(rows, key=lambda row: row["distance"])[:5]))
