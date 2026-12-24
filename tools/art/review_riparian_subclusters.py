"""Local riparian subcluster candidate with irregular lobes and gaps."""
from pathlib import Path
import hashlib
import json
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
sys.path.insert(0, str(ROOT / "tools/tests"))

from review_shore_material import signature
from review_river_bay import render, check_root_anchors
import landscape_grass_patches as grass
import riparian_subclusters

SOURCE = ROOT / "assets/environment/cliff_study/qa/bank_headland/BankHeadlandStudy.blend"
OUT = SOURCE.parent.parent / "riparian_bank" / "subclusters_v3"


def main():
    before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    scene = bpy.context.scene
    original = {o.name: signature(o) for o in scene.objects if o.type == "MESH"}
    materials = {o.name: list(o.data.materials) for o in scene.objects if o.type == "MESH"}
    variation = {
        "applied": False,
        "reason": "Continuous bright gravel band rejected by art review; preserve accepted headland materials",
    }
    active = set()
    for name, slots in materials.items():
        if name.startswith(("ShoreLoft_", "OuterSoil_")) and name not in active:
            obj = bpy.data.objects[name]
            obj.data.materials.clear()
            for material in slots:
                obj.data.materials.append(material)

    vegetation = riparian_subclusters.build()
    assert vegetation["clumps"] > 0
    assert vegetation["clumps"] == sum(p["clumps"] for p in vegetation["patches"])
    assert vegetation.get("design_spec") == "unequal_connected_lobes_with_internal_gaps_and_feathered_edges"

    root_report = check_root_anchors(vegetation, scene)

    wet = grass.surface(bpy.data.objects["RiverRibbon_SCurve_DepthStudy"])
    rocks = [
        grass.surface(o)
        for o in scene.objects
        if o.type == "MESH" and o.name.startswith(("ScannedRock_", "CoastalCliff_", "RidgeBoulder_", "MidgroundOutcrop_"))
    ]
    surface_checks = {}
    for obj in scene.objects:
        if obj.type != "MESH" or not obj.name.startswith("RiparianPatch_"):
            continue
        shape = grass.surface(obj)
        obstacles = [
            r
            for r in rocks
            if all(shape["low"][i] <= r["high"][i] and shape["high"][i] >= r["low"][i] for i in range(3))
        ]
        water = len(shape["tree"].overlap(wet["tree"]))
        stone = sum(len(shape["tree"].overlap(r["tree"])) for r in obstacles)
        assert not water and not stone, f"Riparian blades intersect water/rock: {obj.name} {water}/{stone}"
        surface_checks[obj.name] = {"water_surface_pairs": water, "rock_surface_pairs": stone}

    for name, digest in original.items():
        obj = bpy.data.objects[name]
        assert signature(obj) == digest, name
        if name not in active:
            assert list(obj.data.materials) == materials[name], name

    print("RIPARIAN_GEOMETRY_AND_ROOTS_VALIDATED", flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    main_camera = scene.camera
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.device = "CPU"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.quality = 88

    render(scene, OUT / "Review.jpg", 800, 450)
    scene.camera = bpy.data.objects["BayComparisonCamera"]
    render(scene, OUT / "BankDetail.jpg", 640, 480)
    scene.camera = main_camera

    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    destination = OUT / "RiparianBankStudy.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(destination))

    bpy.ops.wm.open_mainfile(filepath=str(destination))
    import check_inlet_water_coverage

    check_inlet_water_coverage.main()
    coverage = json.loads((OUT / "WaterlineSegmentsQA.json").read_text(encoding="utf-8"))
    assert coverage["passed"]
    assert coverage["blend_sha256"] == hashlib.sha256(destination.read_bytes()).hexdigest()
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before

    report = {
        "source_sha256": before,
        "source_preserved": True,
        "existing_mesh_geometry_uv_world_transforms_preserved": True,
        "source_2700_meadow_preserved": True,
        "new_vegetation": vegetation,
        "new_root_anchor_checks": root_report,
        "new_surface_checks": surface_checks,
        "material_variation": variation,
        "active_material_changes": sorted(active),
        "other_material_assignments_preserved": True,
        "water_coverage": coverage,
        "blend_sha256": coverage["blend_sha256"],
        "render_sha256": {
            name: hashlib.sha256((OUT / name).read_bytes()).hexdigest()
            for name in ["Review.jpg", "BankDetail.jpg"]
        },
        "art_approval": False,
        "runtime_ready": False,
        "canonical_place_modified": False,
        "scope": "Local material masks and added dry-root grass using existing authored templates. Unequal lobes with internal gaps and feathered edges. No wind, full-volume containment, exported assets, Roblox or FPS proof.",
    }
    (OUT / "RiparianQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print("RIPARIAN_SUBCLUSTERS_SAVED_AND_CHECKED", flush=True)


if __name__ == "__main__":
    main()
