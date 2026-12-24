"""Build a review candidate with a vertical-only correction to AttackPhysical."""
import csv
import json

import numpy as np

from pack_user_guardian_animations import OUT, append, read_glb, values, write
from verify_guardian_animations import animations, preserved_rig, sha


CLIP = "AttackPhysical"
BASELINE = OUT / "foot_contact"
CANDIDATE = BASELINE / "attack_grounding"


def hips_translation(doc):
    clip = next(clip for clip in doc["animations"] if clip["name"] == CLIP)
    channel, = [
        channel for channel in clip["channels"]
        if channel["target"]["path"] == "translation"
        and doc["nodes"][channel["target"]["node"]]["name"] == "Hips"
    ]
    return clip["samplers"][channel["sampler"]]


def animation_channels(doc, binary):
    return {
        (clip["name"], channel["target"]["node"], channel["target"]["path"]): (
            sampler.get("interpolation", "LINEAR"),
            values(doc, binary, sampler["input"]),
            values(doc, binary, sampler["output"]),
        )
        for clip in doc["animations"]
        for channel in clip["channels"]
        for sampler in [clip["samplers"][channel["sampler"]]]
    }


def main():
    master_path = OUT / "GuardianAnimated.glb"
    upload_path = OUT / "GuardianAnimatedUpload.glb"
    report = json.loads((BASELINE / "FootContactQA.json").read_text(encoding="utf-8"))
    if report["source_sha256"] != sha(master_path):
        raise ValueError("Foot contact measurements do not match the master GLB")
    upload_hash = sha(upload_path)
    doc, binary = read_glb(upload_path)
    master, master_binary = read_glb(master_path)
    sampler = hips_translation(doc)
    master_sampler = hips_translation(master)
    times = values(doc, binary, sampler["input"])[:, 0]
    original = values(doc, binary, sampler["output"])
    if (sampler.get("interpolation", "LINEAR") != "LINEAR"
            or not np.array_equal(times, values(master, master_binary, master_sampler["input"])[:, 0])
            or not np.array_equal(original, values(master, master_binary, master_sampler["output"]))):
        raise ValueError("The upload and master must share the same sampled pelvis track")
    with (BASELINE / "FootContactFrames.csv").open(encoding="utf-8", newline="") as handle:
        rows = [row for row in csv.DictReader(handle) if row["clip"] == CLIP]
    measured_times = np.asarray([float(row["seconds"]) for row in rows])
    if not np.allclose(times, measured_times, atol=1e-6, rtol=0):
        raise ValueError("Measurements must cover each pelvis key")
    measured_pelvis = [float(row["hips_world_z"]) for row in rows]
    world_units_per_key_unit, origin = np.polyfit(original[:, 1], measured_pelvis, 1)
    if world_units_per_key_unit <= 0 or not np.allclose(
        original[:, 1] * world_units_per_key_unit + origin, measured_pelvis, atol=1e-5, rtol=0,
    ):
        raise ValueError("Cannot establish a consistent vertical conversion for this rig")

    left = np.asarray([float(row["left_signed_above_rest_floor"]) for row in rows])
    right = np.asarray([float(row["right_signed_above_rest_floor"]) for row in rows])
    clearance = np.minimum(left, right)
    height = report["rest_world_height"]
    # Keep a small margin above the diagnostic plane and smooth over five keys.
    # Lower both sides equally so the lifted foot retains its relative arc.
    target = np.maximum(0, clearance - height * .0005)
    smooth_target = np.convolve(np.pad(target, 2, mode="edge"), [1/16, 4/16, 6/16, 4/16, 1/16], mode="valid")
    lowering = np.minimum(target, smooth_target)
    corrected = original.copy()
    corrected[:, 1] -= lowering / world_units_per_key_unit
    before_channels = animation_channels(doc, binary)
    original_doc, original_binary = read_glb(upload_path)
    updated_binary = bytearray(binary)
    sampler["output"] = append(doc, updated_binary, corrected, "VEC3")
    CANDIDATE.mkdir(parents=True, exist_ok=True)
    output = CANDIDATE / "GuardianAttackGrounded.glb"
    write(output, doc, updated_binary)
    exported, exported_binary = read_glb(output)
    checked = preserved_rig(original_doc, original_binary, exported, exported_binary)
    animations(exported, exported_binary)
    after_channels = animation_channels(exported, exported_binary)
    if before_channels.keys() != after_channels.keys():
        raise ValueError("The set of animation channels changed")
    changed = []
    for key, (mode, key_times, track) in before_channels.items():
        new_mode, new_times, new_track = after_channels[key]
        if mode != new_mode or not np.array_equal(key_times, new_times):
            raise ValueError(f"Animation timing changed: {key}")
        if not np.array_equal(track, new_track):
            changed.append(key)
            if not np.array_equal(track[:, [0, 2]], new_track[:, [0, 2]]):
                raise ValueError(f"Unexpected horizontal motion: {key}")
    expected = (CLIP, next(i for i, n in enumerate(doc["nodes"]) if n["name"] == "Hips"), "translation")
    if changed != [expected] or sha(upload_path) != upload_hash or sha(master_path) != report["source_sha256"]:
        raise ValueError("Unexpected animation or source changes")
    (CANDIDATE / "GroundingCandidate.json").write_text(json.dumps({
        "master_sha256": report["source_sha256"],
        "upload_source_sha256": upload_hash,
        "candidate_sha256": sha(output),
        "exact_geometry_accessors": checked,
        "changed_track": "AttackPhysical / Hips / local translation Y only",
        "key_count": len(times),
        "world_units_per_key_unit": world_units_per_key_unit,
        "maximum_pelvis_lowering_over_height": float(lowering.max() / height),
        "baseline_contact": "Minimum of weighted shoe vertex heights against the Blender REST floor",
    }, indent=2), encoding="utf-8")
    print(output)


if __name__ == "__main__":
    main()
