"""Portable crossed-card templates, fresh-reimport checked. No upload or place edits."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
from io_scene_gltf2.blender.exp import primitive_extract

ROOT = Path(__file__).resolve().parents[2]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--source-dir", type=Path, default=ROOT / "assets/environment/user_sakura_v2/blossom_source")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
BASE = args.source_dir.resolve()
SOURCE = BASE / "crown_review/CardCrownStudy.blend"
OUT = BASE / "cards/export_templates"
METRES_PER_STUD = .28


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def nearest_error(a, b):
    tree = KDTree(len(b))
    for index, point in enumerate(b):
        tree.insert(point, index)
    tree.balance()
    return max(tree.find(point)[2] for point in a)


def corner_records(obj):
    mesh = obj.data
    uv = mesh.uv_layers.active
    if not uv:
        raise ValueError("Missing UV map")
    normal_matrix = obj.matrix_world.to_3x3().inverted().transposed()
    records = {}
    for loop in mesh.loops:
        position = obj.matrix_world @ mesh.vertices[loop.vertex_index].co
        texcoord = uv.data[loop.index].uv
        key = tuple(round(v, 6) for v in (*position, *texcoord))
        normal = (normal_matrix @ mesh.corner_normals[loop.index].vector).normalized()
        records.setdefault(key, []).append(normal)
    return records


def normal_error(a, b):
    if set(a) != set(b):
        raise ValueError("Changed UVs or their position correspondence")
    return max(min((normal - candidate).length for candidate in b[key])
               for key, normals in a.items() for normal in normals)


def raw_records(raw, doc, json_length):
    """Check actual exported float32 attributes before Blender's normal storage."""
    nodes = doc.get("nodes", [])
    if len(nodes) != 1 or nodes[0].get("mesh") != 0:
        raise ValueError("Expected one directly placed mesh node")
    node = nodes[0]
    if ("matrix" in node or any(abs(v) > 1e-7 for v in node.get("translation", [0, 0, 0]))
            or any(abs(a - b) > 1e-7 for a, b in zip(node.get("rotation", [0, 0, 0, 1]), [0, 0, 0, 1]))
            or any(abs(v - METRES_PER_STUD) > 1e-7 for v in node.get("scale", [1, 1, 1]))):
        raise ValueError("Unexpected exported mesh node transform")
    if len(doc["meshes"][0]["primitives"]) != 1:
        raise ValueError("Expected one primitive per template")
    binary_offset = 20 + json_length + 8
    primitive = doc["meshes"][0]["primitives"][0]
    def values(attribute, width):
        accessor = doc["accessors"][primitive["attributes"][attribute]]
        if accessor["componentType"] != 5126:
            raise ValueError("Unexpected non-float32 attribute")
        view = doc["bufferViews"][accessor["bufferView"]]
        start = binary_offset + view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = view.get("byteStride", width * 4)
        return [struct.unpack_from("<" + "f" * width, raw, start + i * stride) for i in range(accessor["count"])]
    positions, normals, uvs = values("POSITION", 3), values("NORMAL", 3), values("TEXCOORD_0", 2)
    records = {}
    for p, n, uv in zip(positions, normals, uvs):
        # glTF Y-up -> Blender Z-up; the sole node has uniform .28 scale.
        position = Vector((p[0], -p[2], p[1])) * METRES_PER_STUD
        normal = Vector((n[0], -n[2], n[1])).normalized()
        key = tuple(round(v, 6) for v in (*position, uv[0], 1 - uv[1]))
        records.setdefault(key, []).append(normal)
    return records


before = sha(SOURCE)
crown_qa = json.loads((BASE / "crown_review/CrownQA.json").read_text(encoding="utf-8"))
planes = crown_qa["planes_per_cluster"]
if planes not in (3, 5):
    raise ValueError(f"Unsupported reviewed crossed-card plane count: {planes}")
expected_triangles = planes * 8
if crown_qa["card_glb_sha256"] != sha(BASE / "cards/BlossomCard.glb"):
    raise ValueError("Crown study is stale relative to the card texture export")
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
templates = sorted({o.data for o in bpy.context.scene.objects
                    if o.type == "MESH" and o.data.name.startswith("CurvedCrossedBlossoms_")}, key=lambda m: m.name)
if len(templates) != 3:
    raise ValueError("Expected the three reviewed crossed-card templates")
OUT.mkdir(parents=True, exist_ok=True)
results = []
template_names = {mesh: f"SakuraBlossom_Cross_{chr(65 + i)}" for i, mesh in enumerate(templates)}
# Export orientation separately from world placement. Runtime should retain each
# original cluster's centre and derive uniform size from its existing bounds,
# so planting height and the author's branch-wind relationship remain intact.
basis = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
placements = []
for obj in sorted((o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith("StudySakura_Cluster_")), key=lambda o: o.name):
    scale = obj.matrix_world.to_scale()
    basis_columns = obj.matrix_world.to_3x3().col
    if (min(scale) <= 0 or max(scale) - min(scale) > 1e-5
            or obj.matrix_world.to_3x3().determinant() <= 0
            or any(abs(basis_columns[i].normalized().dot(basis_columns[j].normalized())) > 1e-5
                   for i in range(3) for j in range(i))):
        raise ValueError(f"Placement must have positive uniform scale without shear: {obj.name}")
    rotation = basis @ obj.matrix_world.to_quaternion().to_matrix() @ basis.transposed()
    position = basis @ obj.matrix_world.translation
    error = max(abs((rotation.transposed() @ rotation)[i][j] - (1 if i == j else 0)) for i in range(3) for j in range(3))
    if obj.data not in template_names or error > 1e-5 or abs(rotation.determinant() - 1) > 1e-5:
        raise ValueError(f"Invalid placement orientation: {obj.name}")
    placements.append({"name": obj.name.removeprefix("StudySakura_"), "template": template_names[obj.data],
                       "rotation_roblox_row_major": [value for row in rotation for value in row],
                       "reference_study_position_studs_xyz": list(position),
                       "reference_study_uniform_scale": obj.matrix_world.to_scale().x})
if len(placements) != 745 or len({p["name"] for p in placements}) != 745:
    raise ValueError("Missing or duplicate cluster placement names")
if (crown_qa["cluster_objects"] != len(placements) or crown_qa["shared_meshes"] != len(templates)
        or crown_qa["triangles_after"] != expected_triangles * len(placements)):
    raise ValueError("Crown QA counts disagree with the actual template/placement layout")
placement_path = OUT / "placements.json"
placement_path.write_text(json.dumps({
    "source_sha256": before,
    "position_policy": "Reference study positions are diagnostics only. Retain the original runtime cluster centre; uniformly match its maximum size using the imported template's actual bounds.",
    "wind_policy": "Store the new centre/orientation relative to its original branch; use an identity centre offset for the centred replacement mesh.",
    "placements": placements,
}, indent=2), encoding="utf-8")
for index, source_mesh in enumerate(templates):
    for item in bpy.context.scene.objects:
        item.select_set(False)
    name = f"SakuraBlossom_Cross_{chr(65 + index)}"
    obj = bpy.data.objects.new(name, source_mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.matrix_world = Matrix.Scale(METRES_PER_STUD, 4)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    source_mesh.calc_loop_triangles()
    triangles = len(source_mesh.loop_triangles)
    if triangles != expected_triangles:
        raise ValueError(f"Expected {expected_triangles} triangles for {planes} planes, got {triangles}")
    expected = [obj.matrix_world @ v.co for v in source_mesh.vertices]
    expected_corners = corner_records(obj)
    expected_bounds = [[min(p[i] for p in expected), max(p[i] for p in expected)] for i in range(3)]
    path = OUT / (name + ".glb")
    # Blender 5.2's exporter rounds normals to four decimals by default
    # (primitive_extract.__get_normals). Preserve float32 detail for this call
    # only; do not modify the installed add-on or other exports.
    default_digits = primitive_extract.ROUNDING_DIGIT
    try:
        primitive_extract.ROUNDING_DIGIT = 7
        bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True)
    finally:
        primitive_extract.ROUNDING_DIGIT = default_digits
    raw = path.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20 + length])
    if len(doc.get("meshes", [])) != 1 or len(doc.get("images", [])) != 2:
        raise ValueError("Expected one mesh and two embedded textures")
    if any("bufferView" not in image for image in doc["images"]):
        raise ValueError("External texture left in portable GLB")
    mat_doc = doc["materials"][0]
    if mat_doc.get("alphaMode") != "BLEND" or not mat_doc.get("doubleSided"):
        raise ValueError("Alpha or double-sided rendering lost on export")
    if "normalTexture" not in mat_doc or "baseColorTexture" not in mat_doc["pbrMetallicRoughness"]:
        raise ValueError("Normal or colour texture lost on export")
    raw_normal_error = normal_error(expected_corners, raw_records(raw, doc, length))
    if raw_normal_error > 1e-6:
        raise ValueError(f"Raw GLB changed normals: {raw_normal_error}")
    old_objects = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = set(bpy.data.objects) - old_objects
    meshes = [item for item in imported if item.type == "MESH"]
    if len(meshes) != 1:
        raise ValueError("Fresh import did not yield one mesh")
    result = meshes[0]
    result.data.calc_loop_triangles()
    if len(result.data.loop_triangles) != triangles:
        raise ValueError("Triangle count changed during roundtrip")
    actual = [result.matrix_world @ v.co for v in result.data.vertices]
    error = max(nearest_error(actual, expected), nearest_error(expected, actual))
    if error > 1e-6 or any(not math.isfinite(value) for p in actual for value in p):
        raise ValueError(f"Roundtrip changed scale/orientation/positions: {error}")
    if not result.data.uv_layers.active:
        raise ValueError("Fresh import has no UV map")
    actual_corners = corner_records(result)
    imported_normal_error = normal_error(expected_corners, actual_corners)
    # Keep raw export strict above. Allow at most .01 degree of measured
    # reimport rounding in Blender's stored custom normals; not a shading change.
    if imported_normal_error > 2 * math.sin(math.radians(.01) / 2):
        raise ValueError(f"Fresh import changed vertex normals: {imported_normal_error}")
    mat = result.data.materials[0]
    shader = mat.node_tree.nodes.get("Principled BSDF")
    images = [node.image for node in mat.node_tree.nodes if node.type == "TEX_IMAGE" and node.image]
    if len(images) != 2 or any(list(image.size) != [512, 512] for image in images):
        raise ValueError("Fresh import lost image data")
    if mat.use_backface_culling or not shader.inputs["Alpha"].is_linked or not shader.inputs["Normal"].is_linked:
        raise ValueError("Fresh import lost alpha/normal/material setup")
    size = [(hi - lo) / METRES_PER_STUD for lo, hi in expected_bounds]
    results.append({"name": name, "glb": path.name, "sha256": sha(path), "bytes": len(raw),
                    "triangles": triangles, "bounds_blender_metres_xyz": expected_bounds,
                    "expected_size_roblox_studs_xyz": [size[0], size[2], size[1]],
                    "roundtrip_max_position_error_metres": error,
                    "roundtrip_uv_position_records_match": True, "raw_glb_max_normal_error": raw_normal_error,
                    "roundtrip_max_normal_error": imported_normal_error,
                    "roundtrip_max_normal_angle_degrees": math.degrees(2 * math.asin(min(1, imported_normal_error / 2))),
                    "embedded_images": 2, "texture_size": [512, 512], "alpha_mode": "BLEND",
                    "double_sided": True, "alpha_and_normal_connected_after_reimport": True})
    for item in imported:
        bpy.data.objects.remove(item, do_unlink=True)
    bpy.data.objects.remove(obj, do_unlink=True)
assert sha(SOURCE) == before
(OUT / "manifest.json").write_text(json.dumps({
    "status": "LOCAL_EXPORT_AND_FRESH_REIMPORT_VERIFIED_NOT_UPLOADED",
    "source_sha256": before, "source_card_sha256": crown_qa["card_glb_sha256"],
    "source_preserved": True, "metres_per_authored_stud": METRES_PER_STUD,
    "planes_per_cluster": planes, "runtime_foliage_triangles": expected_triangles * len(placements),
    "exporter_local_normal_rounding_digits": 7, "exporter_default_normal_rounding_digits": default_digits,
    "placements": {"file": placement_path.name, "count": len(placements), "sha256": sha(placement_path)},
    "templates": results, "runtime_ready": False, "art_approval": False,
    "remaining": ["overall art approval", "Roblox asset import and material verification", "wind", "alpha-overdraw and device performance"],
}, indent=2), encoding="utf-8")
print(json.dumps({"exported": len(results), "total_template_triangles": sum(r["triangles"] for r in results),
                  "max_position_error": max(r["roundtrip_max_position_error_metres"] for r in results)}))
