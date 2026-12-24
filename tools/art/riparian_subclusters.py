"""Riparian grass as connected, unequal subclusters with gaps and feathered edges.

Each conceptual region (near/west/far/isolated) is broken into 2-3 small lobes.
Lobes sit close enough to read as one patch but with deliberate gaps between them.
Each lobe has:
  - irregular, soft boundary
  - lower internal density (natural holes)
  - strong height/scale falloff toward the edge and between lobes
  - a few isolated single clumps outside the main group

Existing Meadow patches stay untouched. New RiparianPatch_* objects replace any
previous RiparianPatch_* objects. Counts record the actual result and are not an
art-approval criterion.
"""
import math
import random

import bpy

from review_shore_material import signature
import landscape_grass_patches as grass


# Logical lobes. Each lobe is a small, low-density cluster.
# Fields: (region, center_x, center_y, radius_x, radius_y, target_clumps)
LOBE_SPEC = [
    # near bank - two unequal lobes plus a tiny trailing one
    ("near", -41.0, 10.5, 2.0, 1.4, 12),
    ("near", -47.0, 17.0, 2.6, 1.9, 16),
    ("near", -52.5, 22.5, 1.4, 1.0, 6),
    # west bank - three connected lobes with gaps
    ("west", -90.0, 27.5, 1.8, 1.3, 9),
    ("west", -95.5, 35.0, 2.4, 1.8, 13),
    ("west", -96.5, 42.0, 1.5, 1.1, 7),
    # far bank - two unequal lobes plus trailing one
    ("far", -94.0, 53.0, 1.9, 1.4, 10),
    ("far", -101.0, 62.0, 2.7, 2.1, 15),
    ("far", -95.0, 68.0, 1.3, 1.0, 5),
    # isolated edge clumps far from main groups
    ("isolated", -37.5, 22.0, 0.8, 0.6, 2),
    ("isolated", -88.5, 21.0, 0.8, 0.6, 2),
    ("isolated", -106.0, 57.0, 0.8, 0.6, 2),
]


def _make_filter(cx, cy, rx, ry, shape_seed):
    """Return a callable(dx, dy) that accepts irregular lobe points."""
    rng = random.Random(shape_seed)
    phase_x = rng.uniform(0, math.tau)
    phase_y = rng.uniform(0, math.tau)

    def ok(dx, dy):
        # Soft irregular boundary.
        boundary = (1.0
                    + 0.18 * math.sin(dx * 0.9 + dy * 0.4 + phase_x)
                    * math.cos(dy * 0.7 + phase_y)
                    + 0.10 * math.sin(dx * 1.4 - dy * 1.1 + phase_x))
        boundary = max(0.45, min(1.35, boundary))
        rho2 = (dx / rx) ** 2 + (dy / ry) ** 2
        if rho2 > boundary:
            return False
        # Deliberate internal gaps (larger near center, smaller at edges).
        hole = (math.sin(dx * 2.1 + phase_y) * math.cos(dy * 1.8 - phase_x)
                + 0.5 * math.sin(dx * 4.2 - dy * 3.6 + phase_x))
        if rho2 < boundary * 0.60 and hole > 0.50 + 0.30 * (rho2 / (boundary * 0.60)):
            return False
        return True

    return ok


def build(seed_base=39176):
    meadow = {o.name: signature(o) for o in bpy.context.scene.objects
              if o.type == "MESH" and o.name.startswith("MeadowPatch_")}
    if not meadow:
        raise ValueError("Expected existing Meadow patches")

    for obj in list(bpy.data.objects):
        if obj.name.startswith("RiparianPatch_"):
            bpy.data.objects.remove(obj, do_unlink=True)

    groups = []
    actual_by_region = {}
    for lobe_index, (region, cx, cy, rx, ry, target) in enumerate(LOBE_SPEC):
        seed = seed_base + lobe_index * 1619
        placement_filter = _make_filter(cx, cy, rx, ry, seed + 50000)

        # landscape_grass_patches places clumps inside the provided radii, then
        # our placement_filter rejects points outside the irregular lobe or
        # inside deliberate gaps. All soil/water/rock/slope/BVH gates remain.
        group = grass.build(
            patches=[(cx, cy, rx, ry)],
            target_clumps=target,
            ribbons=None,
            object_prefix=f"RiparianPatch_Lobe{lobe_index}_",
            allow_dry_over_water_apron=True,
            random_seed=seed,
            natural_height_variation=True,
            edge_density_fade=True,
            placement_filter=placement_filter,
        )
        group.update({
            "design_region": region,
            "requested_clumps": target,
            "lobe_center": [cx, cy],
            "lobe_radii": [rx, ry],
        })
        for patch in group["patches"]:
            patch["name"] = f"RiparianLobe_{lobe_index}"
        actual_by_region[region] = actual_by_region.get(region, 0) + group["clumps"]
        groups.append(group)

    for region in ("near", "west", "far"):
        if actual_by_region.get(region, 0) <= 0:
            raise ValueError("No valid dry roots in required region: " + region)

    for name, digest in meadow.items():
        if signature(bpy.data.objects[name]) != digest:
            raise ValueError("Existing Meadow changed: " + name)

    patches = [p for g in groups for p in g["patches"]]
    bpy.context.view_layer.update()
    generated = [bpy.data.objects[name] for patch in patches for name in patch["objects"]]
    if not generated:
        raise ValueError("No riparian geometry generated")
    shared_material = generated[0].data.materials[0]
    for obj in generated:
        obj.data.materials.clear()
        obj.data.materials.append(shared_material)
        obj.data.calc_loop_triangles()

    actual_triangles = sum(len(obj.data.loop_triangles) for obj in generated)
    if actual_triangles != sum(g["added_triangles"] for g in groups):
        raise ValueError("Riparian mesh/report triangle mismatch")

    return {
        "object_prefix": "RiparianPatch_",
        "allow_dry_over_water_apron": True,
        "design_spec": "unequal_connected_lobes_with_internal_gaps_and_feathered_edges",
        "natural_height_variation": True,
        "edge_density_fade": True,
        "random_seed_per_group": True,
        "join_performed": False,
        "actual_mesh_objects_after_join": len(generated),
        "actual_mesh_triangles": actual_triangles,
        "shared_material_count": 1,
        "requested_clumps": sum(s[5] for s in LOBE_SPEC),
        "actual_by_major_region": actual_by_region,
        "placed_dry_clumps_above_water_apron": sum(g["placed_dry_clumps_above_water_apron"] for g in groups),
        "patch_objects": sum(g["patch_objects"] for g in groups),
        "regions": len(patches),
        "clumps": sum(g["clumps"] for g in groups),
        "added_triangles": sum(g["added_triangles"] for g in groups),
        "patches": patches,
        "groups": groups,
        "object_transforms_evaluated_before_return": True,
        "existing_meadow_objects_preserved": len(meadow),
        "source": "Unequal connected lobes with deliberate gaps using existing curved grass templates",
        "scope": "Actual root/soil probes, original spacing and blade BVH obstacle gates preserved. Counts are not an art-approval proxy; visual, wind and runtime acceptance pending.",
        "runtime_ready": False,
        "art_approval": False,
        "wind_ready": False,
    }


if __name__ == "__main__":
    build()
