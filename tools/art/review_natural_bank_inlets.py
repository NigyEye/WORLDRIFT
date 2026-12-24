"""Review broad inlet geometry and a scanned near-boulder contact group."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from review_shore_material import signature
import bank_inlet_geometry
import bank_contact_pebbles
from landscape_grass_patches import surface, probe

SOURCE = ROOT / "assets/environment/cliff_study/qa/vegetation/VegetationStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/natural_inlets"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--render", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    scene = bpy.context.scene
    original = {obj.name: signature(obj) for obj in scene.objects if obj.type == "MESH"}
    inlets = bank_inlet_geometry.apply()
    pebbles = bank_contact_pebbles.build()
    allowed = {"ShoreLoft_-1", "ShoreLoft_1", "RiverRibbon_SCurve_DepthStudy"}
    for name, value in original.items():
        if name not in allowed and not name.startswith("StudyGrass_") and signature(bpy.data.objects[name]) != value:
            raise ValueError(f"Unexpected existing geometry/UV/placement change: {name}")
    print(json.dumps({"geometry_validated": True, "waterline_crossings": inlets["covered_waterline_edge_crossings"],
                      "pebbles": pebbles["count"], "pebble_triangles": pebbles["triangles"]}), flush=True)
    OUT.mkdir(parents=True, exist_ok=True)
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 12, True
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "JPEG", "RGB"
    scene.render.image_settings.quality = 85
    camera = scene.camera
    if args.render:
        scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600, 900, 50
        scene.render.filepath = str(OUT / "Review.jpg")
        bpy.ops.render.render(write_still=True)
        detail = camera.copy(); detail.data = camera.data.copy()
        scene.collection.objects.link(detail)
        detail.location = (-38, 5, 1)
        detail.rotation_euler = (Vector((-66, 32, -11.7)) - detail.location).to_track_quat("-Z", "Y").to_euler()
        detail.data.lens = 32
        scene.camera = detail
        scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 640, 480, 100
        scene.render.filepath = str(OUT / "BankDetail.jpg")
        bpy.ops.render.render(write_still=True)
        soil = [surface(obj) for obj in scene.objects if obj.type == "MESH"
                and obj.name.startswith(("ShoreLoft_", "OuterSoil_", "SakuraSoil_"))]
        hit = probe(soil, -17, 18)
        if hit is None: raise ValueError("Missing contact-detail soil")
        anchor = hit[0]
        detail.location = anchor + Vector((9, -12, 8))
        detail.rotation_euler = (anchor + Vector((0, 0, .35)) - detail.location).to_track_quat("-Z", "Y").to_euler()
        detail.data.lens = 45
        scene.render.filepath = str(OUT / "ContactDetail.jpg")
        bpy.ops.render.render(write_still=True)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600, 900, 50
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "NaturalInletsStudy.blend"))
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
    (OUT / "NaturalInletsQA.json").write_text(json.dumps({"source_sha256": before,
        "source_preserved": True, "inlets": inlets, "pebbles": pebbles,
        "other_geometry_uv_and_placement_preserved": True, "renders_written": args.render,
        "runtime_ready": False, "art_approval": False,
        "scope": "Local bank geometry and contact group; no source/place edit, downloads or engine terrain."}, indent=2), encoding="utf-8")


if __name__ == "__main__": main()
