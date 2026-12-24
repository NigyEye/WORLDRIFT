"""Local shore/soil material comparison. Never edits the source or game place."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/environment/cliff_study/qa/vegetation/VegetationStudy.blend"
OUT = ROOT / "assets/environment/cliff_study/qa/shore_variation"
sys.path.insert(0, str(Path(__file__).parent))


def signature(obj):
    result = hashlib.sha256()
    for row in obj.matrix_world: result.update(struct.pack("<4f", *row))
    for vertex in obj.data.vertices: result.update(struct.pack("<3f", *vertex.co))
    for polygon in obj.data.polygons:
        result.update(struct.pack("<I", len(polygon.vertices)))
        result.update(struct.pack("<" + "I" * len(polygon.vertices), *polygon.vertices))
    for uv in obj.data.uv_layers:
        result.update(uv.name.encode("utf-8"))
        for loop in uv.data: result.update(struct.pack("<2f", *loop.uv))
    return result.hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--inspect", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    before = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    scene = bpy.context.scene
    if args.inspect:
        print(json.dumps({"lights": [{"name": o.name, "type": o.data.type, "energy": o.data.energy,
            "color": list(o.data.color), "position": list(o.location), "rotation": list(o.rotation_euler),
            "size": getattr(o.data, "size", None), "size_y": getattr(o.data, "size_y", None),
            "angle": getattr(o.data, "angle", None)} for o in scene.objects if o.type == "LIGHT"],
            "view": {"transform": scene.view_settings.view_transform, "look": scene.view_settings.look,
                     "exposure": scene.view_settings.exposure, "gamma": scene.view_settings.gamma}}, indent=2))
        return
    import shore_material_variation
    original = {o.name: signature(o) for o in scene.objects if o.type == "MESH"}
    materials = shore_material_variation.apply()
    # Full mainland material on the tree cap, without an artificial shore seam.
    cap = bpy.data.objects["SakuraSoil_AuthoredCap"]
    outer = bpy.data.objects["OuterSoil_-1"]
    cap_material = outer.data.materials[0].copy()
    cap_material.name = "Sakura cap — grass and rocky soil mosaic"
    for node in cap_material.node_tree.nodes:
        if node.type == "ATTRIBUTE" and node.attribute_name == "MainlandBlend":
            for link in list(node.outputs["Fac"].links):
                socket = link.to_socket
                cap_material.node_tree.links.remove(link)
                socket.default_value = 1
    cap.data.materials.clear()
    cap.data.materials.append(cap_material)
    for name, value in original.items():
        if signature(bpy.data.objects[name]) != value:
            raise ValueError(f"Material pass changed geometry/UV/placement: {name}")
    OUT.mkdir(parents=True, exist_ok=True)
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 12, True
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "JPEG", "RGB"
    scene.render.image_settings.quality = 85
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600, 900, 50
    scene.render.filepath = str(OUT / "Review.jpg")
    bpy.ops.render.render(write_still=True)
    camera = scene.camera
    detail = camera.copy(); detail.data = camera.data.copy()
    scene.collection.objects.link(detail)
    detail.location = (-38, 5, 1)
    detail.rotation_euler = (Vector((-66, 32, -11.7)) - detail.location).to_track_quat("-Z", "Y").to_euler()
    detail.data.lens = 32
    scene.camera = detail
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 640, 480, 100
    scene.render.filepath = str(OUT / "BankDetail.jpg")
    bpy.ops.render.render(write_still=True)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1600, 900, 50
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "ShoreVariationStudy.blend"))
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == before
    (OUT / "ShoreVariationQA.json").write_text(json.dumps({"source_sha256": before,
        "source_preserved": True, "mesh_geometry_uv_and_placement_preserved": True,
        "materials": materials, "cap_material": cap_material.name, "runtime_ready": False,
        "art_approval": False, "scope": "Material-only Blender candidate; no new geometry, downloads, uploads or place edits."}, indent=2), encoding="utf-8")


if __name__ == "__main__": main()
