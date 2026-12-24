"""Low-thread, local-only art review; leaves the main study and place unchanged."""
import hashlib
import json
from pathlib import Path
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/environment/cliff_study/qa/midground"
SOURCE = ROOT / "assets/environment/cliff_study/CliffStudy.blend"
before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
sys.path.insert(0, str(Path(__file__).parent))
import midground_rock_geometry

report = midground_rock_geometry.build()
scene = bpy.context.scene
scene.render.resolution_percentage = 50
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.cycles.device = "CPU"
scene.cycles.samples = 12
scene.cycles.use_denoising = True
OUT.mkdir(parents=True, exist_ok=True)
scene.render.filepath = str(OUT / "Review.png")
bpy.ops.render.render(write_still=True)
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "MidgroundStudy.blend"))
if hashlib.sha256(SOURCE.read_bytes()).hexdigest() != before:
    raise ValueError("Source study was modified")
report["source_sha256"] = before
report["source_preserved"] = True
report["scope"] = "soil probe placement and low-resolution Blender art review; no runtime validation"
(OUT / "PlacementQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
