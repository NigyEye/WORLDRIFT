"""A few broad, shallow inlets in existing authored bank meshes, not Terrain."""
import math
from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).parent))
import river_bank_geometry as ground
from landscape_grass_patches import surface, probe
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tests"))
from check_shore_folds import inspect


def apply():
    rows = ground.samples()
    soil_objects = [o for o in bpy.context.scene.objects if o.type == "MESH"
                    and o.name.startswith(("ShoreLoft_", "OuterSoil_", "SakuraSoil_"))]
    old_soil = [surface(o) for o in soil_objects]
    rock_surfaces = {o.name: surface(o) for o in bpy.context.scene.objects if o.type == "MESH"
                     and o.name.startswith(("ScannedRock_", "CoastalCliff_", "RidgeBoulder_", "MidgroundOutcrop_"))}
    old_contacts = {name: sum(len(rock["tree"].overlap(s["tree"])) for s in old_soil)
                    for name, rock in rock_surfaces.items()}
    # Few long-form pockets, offset between the banks. Depth changes, not XY
    # distortion, preserve the already checked inside-bend heightfield winding.
    pockets = {-1: [(20, 4.8, 4.2), (48, 5., 1.6), (70, 4., 1.3)],
                1: [(22, 4.5, -1.4), (57, 4.5, 1.4)]}
    changes, checks = {}, {}
    for side in (-1, 1):
        obj = bpy.data.objects[f"ShoreLoft_{side}"]
        if len(obj.data.vertices) != len(rows) * 9 or obj.matrix_world != Matrix.Identity(4):
            raise ValueError("Expected the authored identity-transform 81x9 bank grid")
        distances = obj.data.attributes["ShoreDistance"].data
        modified, maximum, raising = 0, 0., 0.
        for index, vertex in enumerate(obj.data.vertices):
            row, column = divmod(index, 9)
            distance = distances[index].value
            outer_distance = distances[row * 9 + 8].value
            if outer_distance <= 0: raise ValueError("Invalid bank width")
            edge_fade = min(1., distance / .75) * max(0., 1. - distance / min(6., outer_distance)) ** 1.2
            depth = sum(amplitude * math.exp(-.5 * ((row - center) / width) ** 2)
                        for center, width, amplitude in pockets[side]) * edge_fade
            if column in (0, 8) and depth != 0:
                raise ValueError("Inlet changed bed or outer-soil seam")
            vertex.co.z -= depth
            if abs(depth) > 1e-8: modified += 1
            maximum = max(maximum, depth)
            raising = max(raising, -depth)
        obj.data.update()
        checks[obj.name] = inspect(obj, side, 9)
        changes[obj.name] = {"changed_vertices": modified, "maximum_lowering": maximum,
                             "maximum_raising": raising,
                             "xy_and_uv_unchanged": True, "bed_and_outer_seams_unchanged": True}
    # Extend only the hidden water apron under the bank. The central channel,
    # its bed and level remain intact; extra water is occluded by dry high soil.
    water = bpy.data.objects["RiverRibbon_SCurve_DepthStudy"]
    if len(water.data.vertices) != len(rows) * 2:
        raise ValueError("Unexpected water ribbon layout")
    water_aprons = []
    for index, (x, z, nx, nz, width) in enumerate(rows):
        limits = []
        for side in (-1, 1):
            edge = bpy.data.objects[f"ShoreLoft_{side}"].data.vertices[index * 9 + 8].co
            limits.append(((edge.x - x) * nx - (edge.y + z) * nz) * side - .25)
        reach = min(width + 6., *limits)
        if reach <= width: raise ValueError("No safe water apron within authored banks")
        water_aprons.append(reach - width)
        for column, side in enumerate((-1, 1)):
            water.data.vertices[index * 2 + column].co = (x + nx * reach * side,
                -z - nz * reach * side, ground.WATER_LEVEL)
    water.data.update()
    ground.ground_uv(water)
    checks[water.name] = inspect(water, 1, 2)
    if any(value.get("error") or value["inversion_count"] or value["overlap_count"] for value in checks.values()):
        raise ValueError("Inlets introduced an inverted/overlapping bank or water grid")
    wet = surface(water)
    crossings, maximum_edge_rounding = 0, 0.
    for side in (-1, 1):
        obj = bpy.data.objects[f"ShoreLoft_{side}"]
        obj.data.calc_loop_triangles()
        for triangle in obj.data.loop_triangles:
            points = [obj.matrix_world @ obj.data.vertices[i].co for i in triangle.vertices]
            for a, b in zip(points, points[1:] + points[:1]):
                da, db = a.z - ground.WATER_LEVEL, b.z - ground.WATER_LEVEL
                if da * db < 0:
                    point = a.lerp(b, da / (da - db))
                    hit = wet["tree"].ray_cast(point + Vector((0, 0, 1)), Vector((0, 0, -1)), 2)[0]
                    if hit is None:
                        # Ray misses can round just outside a surface boundary.
                        # Accept only a measured <=1e-4-stud distance.
                        nearest, _, _, distance = wet["tree"].find_nearest(point)
                        if nearest is not None and distance <= 1e-4:
                            hit = nearest
                            maximum_edge_rounding = max(maximum_edge_rounding, distance)
                    if hit is None or abs(hit.z - ground.WATER_LEVEL) > 1e-4:
                        raise ValueError(f"Waterline outside water surface: bank={side}, triangle={tuple(triangle.vertices)}, point={tuple(point)}")
                    crossings += 1
    soil = [surface(o) for o in soil_objects]
    contacts = {}
    for name, rock in rock_surfaces.items():
        count = sum(len(rock["tree"].overlap(s["tree"])) for s in soil)
        if old_contacts[name] and not count:
            raise ValueError(f"Inlet removed existing rock/soil contact: {name}")
        contacts[name] = {"before": old_contacts[name], "after": count}
    replanted = 0
    for obj in bpy.context.scene.objects:
        if obj.name.startswith("StudyGrass_"):
            hit = probe(soil, obj.location.x, obj.location.y)
            if hit is None: raise ValueError(f"Lost grass soil support: {obj.name}")
            height = hit[0].z - .025
            if abs(obj.location.z - height) > 1e-5:
                obj.location.z = height
                replanted += 1
    return {"banks": changes, "heightfield_checks": checks, "covered_waterline_edge_crossings": crossings,
            "maximum_water_boundary_rounding_studs": maximum_edge_rounding,
            "existing_rock_surface_contacts": contacts, "replanted_legacy_grass_clumps": replanted,
            "water_level": ground.WATER_LEVEL, "water_hidden_apron_distance_range": [min(water_aprons), max(water_aprons)],
            "scope": "Broad bank Z depressions, water apron coverage, grid winding and preserved rock surface contacts; not full containment, art or runtime proof.",
            "runtime_ready": False, "art_approval": False}
