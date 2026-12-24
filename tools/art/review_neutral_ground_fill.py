"""Controlled light-color comparison for the false green ground seam."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(Path(__file__).parent))
from review_shore_material import signature
SOURCE = ROOT / "assets/environment/cliff_study/qa/natural_inlets/NaturalInletsStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/neutral_fill"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--detail-only", action="store_true")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--soft-moon", action="store_true")
    mode.add_argument("--balanced-night", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    scene = bpy.context.scene
    original = {obj.name: (signature(obj), tuple(mat.name for mat in obj.data.materials))
                for obj in scene.objects if obj.type == "MESH"}
    background = scene.world.node_tree.nodes.get("Background")
    def light_state():
        return {"lights": {obj.name: {"energy": obj.data.energy, "color": list(obj.data.color),
                    "angle": getattr(obj.data, "angle", None)} for obj in scene.objects if obj.type == "LIGHT"},
                "world_strength": background.inputs["Strength"].default_value, "exposure": scene.view_settings.exposure}
    lighting_before = light_state()
    fill = bpy.data.objects["Area.002"]
    old_color = list(fill.data.color)
    energy = fill.data.energy
    fill.data.color = (.66, .75, .9)
    sun = bpy.data.objects["Sun"]
    old_angle = sun.data.angle
    if args.soft_moon: sun.data.angle = .14
    if args.balanced_night:
        for name, power, color in (
            ("Area", 60000, (.6, .72, 1.)),
            ("Area.001", 32000, (1., .62, .48)),
            ("Area.002", 18000, (.66, .75, .9)),
            ("Sun", .8, (.62, .72, 1.)),
        ):
            light = bpy.data.objects[name].data
            light.energy, light.color = power, color
        background.inputs["Strength"].default_value = .9
        scene.view_settings.exposure = 1.05
    out = OUT.with_name("balanced_night") if args.balanced_night else OUT.with_name("soft_moon") if args.soft_moon else OUT
    for name, value in original.items():
        obj = bpy.data.objects[name]
        if (signature(obj), tuple(mat.name for mat in obj.data.materials)) != value:
            raise ValueError(f"Lighting pass changed mesh/UV/placement/material assignment: {name}")
    out.mkdir(parents=True, exist_ok=True)
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 12, True
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "JPEG", "RGB"
    scene.render.image_settings.quality = 85
    main_camera = scene.camera
    contact, = [obj for obj in scene.objects if obj.type == "CAMERA" and abs(obj.data.lens - 45) < .01]
    scene.camera = contact
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 640, 480, 100
    scene.render.filepath = str(out / "ContactDetail.jpg")
    bpy.ops.render.render(write_still=True)
    scene.camera = main_camera
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600, 900, 50
    if not args.detail_only:
        scene.render.filepath = str(out / "Review.jpg")
        bpy.ops.render.render(write_still=True)
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    label = "BalancedNightStudy" if args.balanced_night else "SoftMoonStudy" if args.soft_moon else "NeutralFillStudy"
    bpy.ops.wm.save_as_mainfile(filepath=str(out / (label + ".blend")))
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
    (out / "LightingQA.json").write_text(json.dumps({"source_sha256": before,
        "source_preserved": True, "mesh_geometry_uv_placement_and_material_assignments_preserved": True,
        "light": fill.name, "old_color_linear_rgb": old_color, "new_color_linear_rgb": list(fill.data.color),
        "energy_unchanged": fill.data.energy == energy, "energy": energy,
        "moon_angle_before_radians": old_angle, "moon_angle_after_radians": sun.data.angle,
        "lighting_before": lighting_before, "lighting_after": light_state(),
        "overview_rendered": not args.detail_only, "runtime_ready": False, "art_approval": False,
        "scope": ("Coherent night-light balance candidate; only light energies/colors, world strength and exposure changed. No geometry/material edits."
                  if args.balanced_night else "One area-light color, optionally the sun angular size; camera-ray evidence identifies the same ground mesh/material on both sides of the apparent seam. Visual comparison still required.")}, indent=2), encoding="utf-8")


if __name__ == "__main__": main()
