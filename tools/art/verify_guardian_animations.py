"""Offline audit of the actual Guardian exports, independent of packer's checks.

Verifies skin/geometry preservation and animation structure, not artistic quality,
foot contact, Roblox import, or whether an animation is assigned to gameplay.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

import numpy as np

from pack_meshy_roblox import read_glb

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SOURCE = Path(r"C:/Users/iliam/OneDrive/Документы/Meshy/Projects/project_284dcbc5-7a76-4535-830d-5d1113de7dec/models/воин-атаки.glb")
KINDS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
TYPES = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
EXPECTED_CLIPS = {"AttackPhysical", "CounterPhysical", "AttackMagical", "CounterMagical", "CastCharge"}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def accessor(doc, binary, index):
    value = doc["accessors"][index]
    if "sparse" in value:
        raise ValueError("Sparse accessor not covered by this audit")
    view = doc["bufferViews"][value["bufferView"]]
    if view.get("buffer", 0) != 0:
        raise ValueError("External buffer not covered")
    code, size = TYPES[value["componentType"]]
    width = KINDS[value["type"]]
    packed = size * width
    stride = view.get("byteStride", packed)
    relative = value.get("byteOffset", 0)
    count = value["count"]
    if count <= 0 or stride < packed or relative < 0:
        raise ValueError("Invalid accessor layout")
    length = relative + (count - 1) * stride + packed
    start = view.get("byteOffset", 0)
    if length > view["byteLength"] or start + view["byteLength"] > len(binary):
        raise ValueError("Accessor exceeds its buffer view")
    rows = np.array([struct.unpack_from("<" + code * width, binary, start + relative + i * stride)
                     for i in range(count)])
    if not np.isfinite(rows).all():
        raise ValueError("Nonfinite accessor")
    return rows


def same_accessor(a, ab, ai, b, bb, bi):
    for key in ("componentType", "type", "count", "normalized"):
        if a["accessors"][ai].get(key) != b["accessors"][bi].get(key):
            raise ValueError(f"Accessor metadata changed: {key}")
    if not np.array_equal(accessor(a, ab, ai), accessor(b, bb, bi)):
        raise ValueError("Accessor values changed")


def preserved_rig(reference, reference_bin, candidate, candidate_bin):
    if reference["nodes"] != candidate["nodes"]:
        raise ValueError("Rest node hierarchy/TRS changed")
    if reference["materials"] != candidate["materials"]:
        raise ValueError("Material assignments changed")
    if len(reference["meshes"]) != len(candidate["meshes"]):
        raise ValueError("Mesh count changed")
    checked = 0
    for old_mesh, new_mesh in zip(reference["meshes"], candidate["meshes"]):
        if len(old_mesh["primitives"]) != len(new_mesh["primitives"]):
            raise ValueError("Primitive count changed")
        for old, new in zip(old_mesh["primitives"], new_mesh["primitives"]):
            if old.get("targets") or new.get("targets"):
                raise ValueError("Morph targets not covered")
            for key in ("material", "mode"):
                if old.get(key) != new.get(key):
                    raise ValueError(f"Primitive {key} changed")
            if set(old["attributes"]) != set(new["attributes"]):
                raise ValueError("Vertex attribute set changed")
            for semantic, index in old["attributes"].items():
                same_accessor(reference, reference_bin, index, candidate, candidate_bin, new["attributes"][semantic])
                checked += 1
            same_accessor(reference, reference_bin, old["indices"], candidate, candidate_bin, new["indices"])
            checked += 1
    if len(reference["skins"]) != len(candidate["skins"]):
        raise ValueError("Skin count changed")
    for old, new in zip(reference["skins"], candidate["skins"]):
        if {k: v for k, v in old.items() if k != "inverseBindMatrices"} != {k: v for k, v in new.items() if k != "inverseBindMatrices"}:
            raise ValueError("Skin hierarchy/joint indices changed")
        same_accessor(reference, reference_bin, old["inverseBindMatrices"], candidate, candidate_bin, new["inverseBindMatrices"])
    return checked


def animations(doc, binary):
    clips = doc["animations"]
    names = [a["name"] for a in clips]
    if set(names) != EXPECTED_CLIPS or len(names) != len(EXPECTED_CLIPS):
        raise ValueError("Missing, duplicate or unexpected clips")
    joints = set(doc["skins"][0]["joints"])
    if len(joints) != 24:
        raise ValueError("Expected 24 Guardian joints")
    reports = []
    for clip in clips:
        seen, end, quaternion_error, root_range = set(), 0, 0, None
        for channel in clip["channels"]:
            node, field = channel["target"]["node"], channel["target"]["path"]
            if node not in joints or field not in {"translation", "rotation", "scale"} or (node, field) in seen:
                raise ValueError("Unexpected or duplicate animated joint channel")
            seen.add((node, field))
            sampler = clip["samplers"][channel["sampler"]]
            if sampler.get("interpolation", "LINEAR") not in {"LINEAR", "STEP"}:
                raise ValueError("Unsupported animation interpolation")
            times = accessor(doc, binary, sampler["input"])
            rows = accessor(doc, binary, sampler["output"])
            input_info, output_info = (doc["accessors"][sampler[key]] for key in ("input", "output"))
            if (input_info["componentType"] != 5126 or input_info["type"] != "SCALAR"
                    or output_info["componentType"] != 5126
                    or output_info["type"] != ("VEC4" if field == "rotation" else "VEC3")
                    or len(times) != len(rows) or times[0, 0] < 0 or np.any(np.diff(times[:, 0]) <= 0)):
                raise ValueError("Invalid animation times or output layout")
            end = max(end, float(times[-1, 0]))
            if field == "rotation":
                error = float(np.max(np.abs(np.linalg.norm(rows, axis=1) - 1)))
                if error > 1e-5:
                    raise ValueError("Non-unit animation quaternion")
                quaternion_error = max(quaternion_error, error)
            if field == "translation" and doc["nodes"][node]["name"] == "Hips":
                if np.any(np.ptp(rows[:, [0, 2]], axis=0) > 1e-5):
                    raise ValueError("Horizontal Hips root motion remains")
                root_range = [rows.min(axis=0).tolist(), rows.max(axis=0).tolist()]
        if len(seen) != len(joints) * 3 or root_range is None or end <= 0:
            raise ValueError("Incomplete clip channels/duration")
        reports.append({"name": clip["name"], "seconds": end, "channels": len(seen),
                        "max_quaternion_norm_error": quaternion_error, "hips_local_range": root_range})
    return reports


def verify(source, directory):
    reference, reference_bin = read_glb(source)
    files = [directory / name for name in ("GuardianAnimated.glb", "GuardianAnimatedUpload.glb")]
    hashes = {str(path): sha(path) for path in [source, *files]}
    reports = []
    for path in files:
        doc, binary = read_glb(path)
        checked = preserved_rig(reference, reference_bin, doc, binary)
        clips = animations(doc, binary)
        reports.append({"file": path.name, "sha256": hashes[str(path)], "bytes": path.stat().st_size,
                        "exact_geometry_accessors": checked, "exact_skin_and_inverse_bind_matrices": True,
                        "clips": clips})
    if any(sha(path) != hashes[str(path)] for path in [source, *files]):
        raise ValueError("Input changed during audit")
    report = {"version": 2, "status": "OFFLINE_STRUCTURE_VERIFIED_NOT_RUNTIME_APPROVED",
              "reference_sha256": hashes[str(source)], "exports": reports,
              "scope": "Exact geometry/weights/rest hierarchy/IBM/materials versus author's attack source; finite complete channels, times, unit quaternions and constant local Hips XZ.",
              "not_verified": ["rest-relative equivalence to every source animation", "foot contacts and vertical root motion", "artistic motion and impact timing",
                               "missing Idle/Block/Death/Inspect clips", "game action/aspect assignment",
                               "Roblox import, deformation and playback"], "runtime_ready": False}
    output = directory / "verification_v2.json"
    temporary = output.with_suffix(".json.tmp")
    temporary.write_text(json.dumps(report, indent=2), encoding="utf-8")
    temporary.replace(output)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--directory", type=Path, default=ROOT / "assets/meshy/guardian_animated")
    args = parser.parse_args()
    reports = verify(args.source, args.directory)["exports"]
    print(json.dumps({"exports": len(reports), "clips_per_export": [len(r["clips"]) for r in reports],
                      "exact_geometry_accessors": [r["exact_geometry_accessors"] for r in reports], "runtime_ready": False}))


if __name__ == "__main__":
    main()
