"""Sculpt a local relief study on the baked Blender river kit."""
from math import exp, sin
from pathlib import Path
import sys

import bpy


ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/qa/riparian_bank/subclusters_v3/export/support/baked_v3_wateruv/parts"
OUT = ROOT / "qa/runtime/lobby_relief"
LOD = {"ShoreLoft_-1": .44, "RiverBed_Gravel": .10}
PARTS = ("ShoreLoft_-1", "ShoreLoft_1", "OuterSoil_-1", "OuterSoil_1",
         "SakuraSoil_AuthoredCap", "RiverBed_Gravel")


def hill(x, z, center_x, center_z, width, length, height, skew):
    dz = z - center_z
    dx = x - center_x + dz * skew
    return height * exp(-(dx / width) ** 2 - (dz / length) ** 2)


def sculpt(x, z, height):
    # Keep the wetted shore stable and use the same deformation on both sides
    # of each mesh boundary so that fitted seams remain fitted.
    weight = max(0, min(1, (height + 8.5) / 5))
    weight = weight * weight * (3 - 2 * weight)
    spurs = (
        hill(x, z, -103, -63, 23, 55, 17, .45)
        + hill(x, z, -124, -119, 41, 22, 21, .24)
        + hill(x, z, -82, -167, 28, 38, 13, -.38)
        + hill(x, z, 42, -38, 37, 45, 11, -.57)
        + hill(x, z, 8, -119, 32, 24, 16, -.68)
        + hill(x, z, -28, -34, 24, 24, -4, .17)
    )
    breakup = (sin((x + z * .7) * .19) * sin(z * .11) * .7
               + sin((z - x * .25) * .21) * .45)
    return weight * (spurs + breakup)


def main():
    parts = OUT / "parts"
    parts.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for label in PARTS:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.ops.import_scene.gltf(filepath=str(SOURCE / f"{label}.glb"))
        obj, = [item for item in bpy.context.selected_objects if item.type == "MESH"]
        obj.name = label
        if label != "RiverBed_Gravel":
            world_to_local = obj.matrix_world.inverted()
            for vertex in obj.data.vertices:
                world = obj.matrix_world @ vertex.co
                world.z += sculpt(world.x, -world.y, world.z)
                vertex.co = world_to_local @ world
        if label in LOD:
            reduction = obj.modifiers.new("Reduce triangles for Studio comparison", "DECIMATE")
            reduction.ratio = LOD[label]
            reduction.use_collapse_triangulate = True
        obj.data.update()
        bpy.ops.export_scene.gltf(filepath=str(parts / f"{label}.glb"), use_selection=True,
                                  export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "RiparianRelief.blend"))


if __name__ == "__main__":
    main()
