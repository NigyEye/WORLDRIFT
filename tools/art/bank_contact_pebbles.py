"""Local scanned contact stones; call build() on the open landscape study.

No render/save, imports of external assets, or edits to existing scene geometry.
"""
import math
import random
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).parent))
from landscape_grass_patches import surface, probe

PREFIX = "BankContactPebble_"
MAX_CHUNK = 20000
MAX_TOTAL = 60000


def _near(a, b):
    return all(a["low"][i] - .002 <= b["high"][i] and a["high"][i] + .002 >= b["low"][i] for i in range(3))


def _tree(points, triangles):
    return {"tree": BVHTree.FromPolygons(points, triangles, all_triangles=True),
            "low": Vector(tuple(min(p[i] for p in points) for i in range(3))),
            "high": Vector(tuple(max(p[i] for p in points) for i in range(3)))}


def _pairs(candidate, others):
    return sum(len(candidate["tree"].overlap(other["tree"])) for other in others if _near(candidate, other))


def _clear():
    for obj in list(bpy.data.objects):
        if obj.name.startswith(PREFIX):
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.name.startswith(PREFIX) and mesh.users == 0:
            bpy.data.meshes.remove(mesh)


def build():
    if bpy.context.mode != "OBJECT":
        raise ValueError("Build contact pebbles in Object mode")
    _clear()
    templates = sorted((mesh for mesh in bpy.data.meshes if mesh.name.startswith("ScannedTemplate_")), key=lambda m: m.name)
    if len(templates) != 6:
        raise ValueError("Expected six existing textured scanned templates")
    geometry = {}
    for mesh in templates:
        mesh.calc_loop_triangles()
        if not mesh.materials or len(mesh.loop_triangles) > MAX_CHUNK:
            raise ValueError(f"Invalid scanned template: {mesh.name}")
        geometry[mesh] = [tuple(triangle.vertices) for triangle in mesh.loop_triangles]
    soils, rocks, water = [], [], []
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        if obj.name.startswith(("ShoreLoft_", "OuterSoil_", "SakuraSoil_")):
            soils.append(surface(obj))
        elif obj.name.startswith(("ScannedRock_", "CoastalCliff_", "RidgeBoulder_", "MidgroundOutcrop_")):
            rocks.append(surface(obj))
        elif obj.name == "RiverRibbon_SCurve_DepthStudy":
            water.append(surface(obj))
    if not soils or not rocks or len(water) != 1:
        raise ValueError("Expected authored soil, existing rocks and one water surface")
    rng = random.Random(39181)
    # Unequal pockets following only the exposed edge of the large near boulder.
    # Gaussian scatter is truncated, with no circular rim or repeated row step.
    pockets = [(-19.2, 17., 3.5, 2.5, 18), (-15., 25., 4., 3., 8)]
    rejected = {key: 0 for key in ("shape", "soil", "water", "rock_height", "spacing", "slope", "intersection", "contact", "buried")}
    placements, objects, pebble_surfaces = [], [], []
    triangles_total = 0
    selected_before = list(bpy.context.selected_objects)
    active_before = bpy.context.view_layer.objects.active
    try:
        for pocket, (cx, cy, rx, ry, target) in enumerate(pockets):
            count, attempts = 0, 0
            while count < target and attempts < target * 180:
                attempts += 1
                dx, dy = rng.gauss(0, rx * .52), rng.gauss(0, ry * .52)
                if (dx / rx) ** 2 + (dy / ry) ** 2 > 1:
                    rejected["shape"] += 1; continue
                x, y = cx + dx, cy + dy
                hit = probe(soils, x, y)
                if not hit:
                    rejected["soil"] += 1; continue
                position, normal = hit
                if normal.z < .85:
                    rejected["slope"] += 1; continue
                if probe(water, x, y):
                    rejected["water"] += 1; continue
                rock_hit = probe(rocks, x, y)
                if rock_hit and rock_hit[0].z > position.z + .015:
                    rejected["rock_height"] += 1; continue
                mesh = rng.choice(templates)
                triangles = geometry[mesh]
                if triangles_total + len(triangles) > MAX_TOTAL:
                    break
                size = rng.uniform(.35, 1.2)
                if any((x - p["root"][0]) ** 2 + (y - p["root"][1]) ** 2 < (.36 * (size + p["maximum_size"])) ** 2 for p in placements):
                    rejected["spacing"] += 1; continue
                rotation = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Z") @ Matrix.Rotation(rng.uniform(-.2, .2), 4, "X")
                rotated = [rotation @ vertex.co for vertex in mesh.vertices]
                low = Vector(tuple(min(p[i] for p in rotated) for i in range(3)))
                high = Vector(tuple(max(p[i] for p in rotated) for i in range(3)))
                factor = size / max(high - low)
                scaled = [point * factor for point in rotated]
                low, high = low * factor, high * factor
                radius = min(high.x - low.x, high.y - low.y) * .22
                support = [probe(soils, x + a, y + b) for a, b in ((0, 0), (-radius, 0), (radius, 0), (0, -radius), (0, radius))]
                if any(value is None for value in support):
                    rejected["soil"] += 1; continue
                heights = [value[0].z for value in support]
                burial = rng.uniform(.2, .35)
                height = high.z - low.z
                center = (low + high) * .5
                translation = Vector((x - center.x, y - center.y, min(heights) - burial * height - low.z))
                points = [point + translation for point in scaled]
                candidate = _tree(points, triangles)
                if candidate["high"].z <= max(heights) + height * .2:
                    rejected["buried"] += 1; continue
                if _pairs(candidate, water) or _pairs(candidate, rocks) or _pairs(candidate, pebble_surfaces):
                    rejected["intersection"] += 1; continue
                contact = _pairs(candidate, soils)
                if contact == 0:
                    rejected["contact"] += 1; continue
                index = len(placements)
                data = mesh.copy()
                data.name = PREFIX + f"Mesh_{index:03d}"
                data.calc_loop_triangles()
                obj = bpy.data.objects.new(PREFIX + f"Stone_{index:03d}", data)
                bpy.context.scene.collection.objects.link(obj)
                obj.matrix_world = Matrix.Translation(translation) @ rotation @ Matrix.Scale(factor, 4)
                group_name = "ContactProof_" + str(index)
                obj.vertex_groups.new(name=group_name).add(list(range(len(data.vertices))), 1., "REPLACE")
                objects.append(obj)
                pebble_surfaces.append(candidate)
                placements.append({"index": index, "pocket": pocket, "template": mesh.name,
                                   "root": [x, y, min(heights)], "maximum_size": size,
                                   "uniform_scale": factor, "burial_fraction": burial,
                                   "support_samples": len(heights), "soil_contact_pairs_before_join": contact,
                                   "group": group_name})
                triangles_total += len(triangles)
                count += 1
        if len(placements) < 20:
            raise ValueError(f"Insufficient valid contact stones: {len(placements)}; {rejected}")
        chunks, batch, batch_triangles = [], [], 0
        def finish_batch():
            for value in bpy.context.selected_objects:
                value.select_set(False)
            for value in batch:
                value.select_set(True)
            bpy.context.view_layer.objects.active = batch[0]
            bpy.ops.object.join()
            joined = bpy.context.object
            joined.name = PREFIX + f"Chunk_{len(chunks):02d}"
            joined.data.calc_loop_triangles()
            if len(joined.data.loop_triangles) > MAX_CHUNK:
                raise ValueError("Joined pebble chunk exceeds budget")
            chunks.append(joined)
        for obj in objects:
            count = len(obj.data.loop_triangles)
            if batch and batch_triangles + count > MAX_CHUNK:
                finish_batch(); batch, batch_triangles = [], 0
            batch.append(obj); batch_triangles += count
        if batch:
            finish_batch()
        final_pairs = {"water": 0, "existing_rocks": 0}
        for obj in chunks:
            points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
            triangles = [tuple(t.vertices) for t in obj.data.loop_triangles]
            joined = _tree(points, triangles)
            final_pairs["water"] += _pairs(joined, water)
            final_pairs["existing_rocks"] += _pairs(joined, rocks)
            groups = {group.name: group.index for group in obj.vertex_groups}
            for placement in placements:
                group_index = groups.get(placement["group"])
                if group_index is None:
                    continue
                indices = {vertex.index for vertex in obj.data.vertices if any(g.group == group_index and g.weight > .99 for g in vertex.groups)}
                faces = [triangle for triangle in triangles if all(index in indices for index in triangle)]
                if not indices or not faces:
                    raise ValueError("Lost per-stone proof group after joining")
                mapping = {old: new for new, old in enumerate(sorted(indices))}
                stone = _tree([points[index] for index in sorted(indices)], [tuple(mapping[i] for i in face) for face in faces])
                contacts = _pairs(stone, soils)
                if contacts == 0:
                    raise ValueError("Stone lost soil surface contact after joining")
                placement["chunk"] = obj.name
                placement["soil_contact_pairs_after_join"] = contacts
        final_triangles = sum(len(obj.data.loop_triangles) for obj in chunks)
        if final_triangles != triangles_total or final_triangles > MAX_TOTAL or any(final_pairs.values()):
            raise ValueError(f"Final pebble geometry/obstacle validation failed: {final_pairs}")
        if any("chunk" not in placement for placement in placements):
            raise ValueError("A stone was lost during joining")
        return {"objects": [obj.name for obj in chunks], "count": len(placements), "triangles": final_triangles,
                "max_chunk_triangles": max(len(obj.data.loop_triangles) for obj in chunks),
                "placements": placements, "rejected": rejected, "post_join_surface_pairs": final_pairs,
                "post_join_soil_contacts": len(placements), "seed": 39181,
                "runtime_ready": False, "art_approval": False,
                "scope": "Actual post-join surface BVH pairs and five soil probes; not a full closed-volume containment or physics proof"}
    except Exception:
        _clear()
        raise
    finally:
        for obj in bpy.context.selected_objects:
            obj.select_set(False)
        for obj in selected_before:
            if obj.name in bpy.context.scene.objects:
                obj.select_set(True)
        if active_before and active_before.name in bpy.context.scene.objects:
            bpy.context.view_layer.objects.active = active_before
