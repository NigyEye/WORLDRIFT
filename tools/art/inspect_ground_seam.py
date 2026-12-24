"""Read-only camera-ray identification of the bright ground seam."""
import json
import hashlib
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/qa/natural_inlets/NaturalInletsStudy.blend"
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
scene = bpy.context.scene
scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 640, 480, 100
candidates = [o for o in scene.objects if o.type == "CAMERA" and abs(o.data.lens - 45) < .01]
if len(candidates) != 1: raise ValueError(f"Ambiguous contact camera: {[o.name for o in candidates]}")
camera = candidates[0]
dg = bpy.context.evaluated_depsgraph_get()
projection = camera.calc_matrix_camera(dg, x=640, y=480).inverted()
rows = []
for x, y in ((.08,.4),(.08,.47),(.15,.32),(.22,.32),(.15,.4),(.22,.4),(.30,.4),(.36,.5),(.60,.6)):
    local = projection @ Vector((x * 2 - 1, 1 - y * 2, -1, 1))
    direction = camera.matrix_world.to_3x3() @ (Vector(local[:3]) / local.w)
    hit, point, normal, face, obj, _ = scene.ray_cast(dg, camera.matrix_world.translation, direction.normalized())
    if not hit: rows.append({"pixel": [x,y], "hit": None}); continue
    polygon = obj.data.polygons[face]
    mat = obj.data.materials[polygon.material_index] if obj.data.materials else None
    lights = {}
    for light in scene.objects:
        if light.type != "LIGHT" or light.data.type not in {"AREA", "SUN"}: continue
        delta = ((light.matrix_world.to_quaternion() @ Vector((0, 0, 1))) * 1000
                 if light.data.type == "SUN" else light.matrix_world.translation - point)
        obstructed, _, _, _, blocker, _ = scene.ray_cast(dg, point + normal * .002, delta.normalized(), distance=delta.length - .01)
        lights[light.name] = {"center_ray_blocker": blocker.name if obstructed else None, "color": list(light.data.color)}
    rows.append({"pixel": [x,y], "object": obj.name, "material": mat.name if mat else None,
                 "world_point": list(point), "normal": list(normal), "lights": lights})
report = {"source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(), "camera": camera.name, "hits": rows,
          "scope": "Geometric camera and light-center rays; foliage alpha/area-emitter integration is not modeled. No render, scene save or source edits."}
(SOURCE.parent / "GroundSeamRaysQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
print(json.dumps([{"pixel": r["pixel"], "object": r.get("object"),
                   "blockers": {n: v["center_ray_blocker"] for n,v in r.get("lights", {}).items()}} for r in rows]))
