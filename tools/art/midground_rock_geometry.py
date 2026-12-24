"""Compose linked scanned outcrops on the landward bank, using real soil probes.

Blender-only art study. No downloads, Studio writes or runtime terrain primitives.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


def build(groups=None):
    for obj in list(bpy.data.objects):
        if obj.name.startswith("MidgroundOutcrop_"):
            bpy.data.objects.remove(obj, do_unlink=True)
    templates = sorted((m for m in bpy.data.meshes if m.name.startswith("ScannedTemplate_")), key=lambda m: m.name)
    if len(templates) != 6:
        raise ValueError("Expected the six complete, textured RiverRocks_LOD scans")
    soils = []
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.name.startswith(("OuterSoil_", "ShoreLoft_")):
            obj.data.calc_loop_triangles()
            points = [obj.matrix_world @ v.co for v in obj.data.vertices]
            soils.append(BVHTree.FromPolygons(points, [tuple(t.vertices) for t in obj.data.loop_triangles], all_triangles=True))
    if not soils:
        raise ValueError("Build the authored banks before placing outcrops")

    # Three staggered groups, with visible gaps rather than a fence or a row.
    # Coordinates are Blender XY (Roblox X/-Z); all are landward of the river.
    if groups is None:
        groups = [(-126, 67, 11), (-94, 135, 14), (-142, 189, 12)]
    placements = []
    rng = random.Random(39173)
    for group, (cx, cy, primary_scale) in enumerate(groups):
        for member, (dx, dy, factor) in enumerate(((0, 0, 1), (-12, 5, .65), (8, -9, .48), (13, 9, .6))):
            x, y = cx + dx, cy + dy
            mesh = templates[(group * 2 + member) % len(templates)]
            scale = primary_scale * factor
            yaw = rng.uniform(-math.pi, math.pi)
            # Upright fractured faces in the primary masses; the original scan
            # orientation alone repeats the same flat slab silhouette.
            tilt = math.radians(rng.uniform(32, 54) if member == 0 else rng.uniform(-24, 28))
            basis = Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Scale(scale, 4)
            local = [basis @ v.co for v in mesh.vertices]
            low, high = min(p.z for p in local), max(p.z for p in local)
            radius = min(7, scale * .45)
            hits = []
            for dx_probe, dy_probe in ((0, 0), (-radius, 0), (radius, 0), (0, -radius), (0, radius)):
                probe_hits = []
                for soil in soils:
                    point = soil.ray_cast(Vector((x + dx_probe, y + dy_probe, 150)), Vector((0, 0, -1)), 250)[0]
                    if point is not None:
                        probe_hits.append(point.z)
                if probe_hits:
                    hits.append(max(probe_hits))
            if len(hits) != 5:
                raise ValueError(f"Insufficient soil support for outcrop {group}/{member}")
            base = min(hits) - (high - low) * .28
            obj = bpy.data.objects.new(f"MidgroundOutcrop_{group}_{member}", mesh)
            bpy.context.scene.collection.objects.link(obj)
            obj.matrix_world = Matrix.Translation((x, y, base - low)) @ basis
            placements.append({"name": obj.name, "template": mesh.name,
                               "xy": [x, y], "uniform_scale": scale,
                               "tilt_radians": tilt,
                               "support_samples": len(hits), "support_range": [min(hits), max(hits)],
                               "base": base, "top": base + high - low})
    return {"source": "linked complete RiverRocks_LOD scans", "count": len(placements),
            "placements": placements, "art_approval": False}
