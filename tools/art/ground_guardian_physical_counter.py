"""Fit one leg of a physical Guardian clip to the diagnostic floor on an isolated GLB."""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from ground_guardian_physical_attack import animation_channels, BASELINE
from pack_user_guardian_animations import append, read_glb, rest, values, write
from verify_guardian_animations import animations, preserved_rig, sha


CLIP = "CounterPhysical"
ATTACK = BASELINE / "attack_grounding" / "GuardianAttackGrounded.glb"
LEFT_COUNTER = BASELINE / "counter_grounding" / "GuardianPhysicalGrounded.glb"
BOTH_COUNTER = BASELINE / "counter_grounding_both" / "GuardianPhysicalGrounded.glb"


def unit(vector):
    length = np.linalg.norm(vector)
    if length <= 1e-10:
        raise ValueError("Degenerate leg geometry")
    return vector / length


def swing(start, end):
    """Return the shortest rotation carrying the original limb direction to its target."""
    first, second = unit(start), unit(end)
    cross = np.cross(first, second)
    angle = np.arctan2(np.linalg.norm(cross), np.dot(first, second))
    if angle < 1e-10:
        return Rotation.identity()
    return Rotation.from_rotvec(unit(cross) * angle)


def solve(hip, knee, ankle, target):
    """Solve knee position in the original bend plane without changing limb lengths."""
    first = np.linalg.norm(knee - hip)
    second = np.linalg.norm(ankle - knee)
    axis = unit(target - hip)
    distance = np.clip(np.linalg.norm(target - hip), abs(first - second) + 1e-7, first + second - 1e-7)
    along = (first**2 - second**2 + distance**2) / (2 * distance)
    original_bend = knee - hip
    pole = unit(original_bend - axis * np.dot(original_bend, axis))
    bend = np.sqrt(max(0, first**2 - along**2))
    return hip + axis * along + pole * bend, hip + axis * distance


def main(side, source, target_path, interframe_dir=None, clip_name=CLIP):
    if source.resolve() == target_path.resolve():
        raise ValueError("The corrected GLB must be a separate file")
    source_hash = sha(source)
    audit = source.parent
    leg = tuple(side.title() + suffix for suffix in ("UpLeg", "Leg", "Foot"))
    measurements = json.loads((audit / "FootContactQA.json").read_text(encoding="utf-8"))
    if measurements["source_sha256"] != source_hash:
        raise ValueError("Counter measurements must come from the input GLB")
    source_doc, source_binary = read_glb(source)
    doc, binary = read_glb(source)
    clip = next(clip for clip in doc["animations"] if clip["name"] == clip_name)
    nodes = doc["nodes"]
    ids = {node["name"]: index for index, node in enumerate(nodes)}
    chain = [ids[name] for name in ("Armature", "Hips", *leg)]
    if any(child not in nodes[parent].get("children", []) for parent, child in zip(chain, chain[1:])):
        raise ValueError("Unexpected Guardian leg hierarchy")
    samplers = {
        (channel["target"]["node"], channel["target"]["path"]): clip["samplers"][channel["sampler"]]
        for channel in clip["channels"]
    }
    hip_sampler = samplers[chain[1], "rotation"]
    times = values(doc, binary, hip_sampler["input"])[:, 0]
    with (audit / "FootContactFrames.csv").open(newline="", encoding="utf-8") as handle:
        measured_rows = [row for row in csv.DictReader(handle) if row["clip"] == clip_name]
    if not np.allclose(times, [float(row["seconds"]) for row in measured_rows], atol=1e-6, rtol=0):
        raise ValueError("The audit must include all pose keys for the selected clip")

    def track(node, field, fallback):
        sampler = samplers.get((node, field))
        if sampler is None:
            return np.tile(fallback, (len(times), 1))
        interpolation = sampler.get("interpolation", "LINEAR")
        if interpolation not in ("LINEAR", "STEP"):
            raise ValueError(f"Unsupported interpolation for {field} on {nodes[node]['name']}")
        key_times = values(doc, binary, sampler["input"])[:, 0]
        rows = values(doc, binary, sampler["output"])
        if np.array_equal(times, key_times):
            return rows
        if field == "rotation":
            raise ValueError("Rotation keys must match the measured pose times")
        if interpolation == "STEP":
            indices = np.searchsorted(key_times, times, side="right") - 1
            return rows[np.clip(indices, 0, len(rows) - 1)]
        return np.column_stack([np.interp(times, key_times, column) for column in rows.T])

    translations, rotations, scales = {}, {}, {}
    for node in chain:
        translation, rotation, scale = rest(nodes[node])
        translations[node] = track(node, "translation", translation)
        rotations[node] = Rotation.from_quat(track(node, "rotation", rotation))
        scale_track = track(node, "scale", scale)
        if np.max(np.ptp(scale_track, axis=1)) > 1e-5:
            raise ValueError("The solver requires approximately uniform scale")
        scales[node] = scale_track.mean(axis=1)

    height = measurements["rest_world_height"]
    clearance = np.asarray([float(row[f"{side}_signed_above_rest_floor"]) for row in measured_rows])
    lift = np.maximum(0, height * .0005 - clearance)
    if interframe_dir is not None:
        dense_report = json.loads((interframe_dir / "FootContactQA.json").read_text(encoding="utf-8"))
        if dense_report["source_sha256"] != source_hash or dense_report["sample_rate_hz"] <= 30:
            raise ValueError("Interframe measurements must come from the input GLB at a higher sample rate")
        with (interframe_dir / "FootContactFrames.csv").open(newline="", encoding="utf-8") as handle:
            dense_rows = [row for row in csv.DictReader(handle) if row["clip"] == clip_name]
        dense_times = np.asarray([float(row["seconds"]) for row in dense_rows])
        dense_heights = np.asarray([float(row[f"{side}_signed_above_rest_floor"]) for row in dense_rows])
        deficits = np.maximum(0, height * .0005 - dense_heights)
        # Cover the deficit from both bracketing keys so it remains supported
        # as Blender interpolates the corrected rotations between them.
        upper = np.searchsorted(times, dense_times, side="left")
        np.maximum.at(lift, np.clip(upper - 1, 0, len(times) - 1), deficits)
        np.maximum.at(lift, np.clip(upper, 0, len(times) - 1), deficits)
    # Spread the edge of a lift over nearby keys rather than chopping it at contact.
    smoothed = np.convolve(np.pad(lift, 2, mode="edge"), [1/16, 4/16, 6/16, 4/16, 1/16], mode="valid")
    lift = np.maximum(lift, smoothed)
    updated = {
        node: values(doc, binary, samplers[node, "rotation"]["output"]).copy()
        for node in chain[2:]
    }
    max_target_error = 0.0
    max_rotation = 0.0
    for index, offset in enumerate(lift):
        if offset == 0:
            continue
        position, rotation, scale = np.zeros(3), Rotation.identity(), 1
        positions, world_rotations = [], []
        for node in chain:
            position = position + rotation.apply(scale * translations[node][index])
            rotation = rotation * rotations[node][index]
            scale *= scales[node][index]
            positions.append(position)
            world_rotations.append(rotation)
        hip, knee, ankle = positions[-3:]
        parent_rotation, thigh_rotation, shin_rotation, foot_rotation = world_rotations[-4:]
        target = ankle + [0, offset, 0]
        new_knee, new_ankle = solve(hip, knee, ankle, target)
        new_thigh = swing(knee - hip, new_knee - hip) * thigh_rotation
        new_shin = swing(ankle - knee, new_ankle - new_knee) * shin_rotation
        new_rotations = (
            parent_rotation.inv() * new_thigh,
            new_thigh.inv() * new_shin,
            new_shin.inv() * foot_rotation,
        )
        for node, new_rotation in zip(chain[2:], new_rotations):
            max_rotation = max(max_rotation, (rotations[node][index].inv() * new_rotation).magnitude())
            quaternion = new_rotation.as_quat()
            updated[node][index] = quaternion if np.dot(quaternion, updated[node][index]) >= 0 else -quaternion
        max_target_error = max(max_target_error, np.linalg.norm(new_ankle - target))

    if max_target_error > height * .0002 or max_rotation > np.deg2rad(22):
        raise ValueError("Correction exceeds the allowed target or rotation adjustment")
    new_binary = bytearray(binary)
    for node, track_rows in updated.items():
        samplers[node, "rotation"]["output"] = append(doc, new_binary, track_rows, "VEC4")
    target_path.parent.mkdir(parents=True, exist_ok=True)
    write(target_path, doc, new_binary)
    result, result_binary = read_glb(target_path)
    checked = preserved_rig(source_doc, source_binary, result, result_binary)
    animations(result, result_binary)
    previous = animation_channels(source_doc, source_binary)
    current = animation_channels(result, result_binary)
    if previous.keys() != current.keys():
        raise ValueError("The set of animation channels changed")
    changed = set()
    for key, (mode, key_times, original) in previous.items():
        new_mode, new_times, new_values = current[key]
        if mode != new_mode or not np.array_equal(key_times, new_times):
            raise ValueError(f"Animation timing changed: {key}")
        if not np.array_equal(original, new_values):
            changed.add(key)
    if changed != {(clip_name, node, "rotation") for node in chain[2:]} or sha(source) != source_hash:
        raise ValueError(f"Unexpected changes beyond {clip_name} {side} leg rotations")
    report_name = "CounterGroundingCandidate.json" if clip_name == CLIP else "AttackGroundingInterframe.json"
    (target_path.parent / report_name).write_text(json.dumps({
        "source_sha256": source_hash,
        "candidate_sha256": sha(target_path),
        "exact_geometry_accessors": checked,
        "changed_tracks": [f"{clip_name} / {name} / rotation" for name in leg],
        "samples": len(times),
        "changed_samples": int(np.count_nonzero(lift)),
        "interframe_sample_rate_hz": dense_report["sample_rate_hz"] if interframe_dir is not None else None,
        "maximum_ankle_lift_over_height": float(lift.max() / height),
        "maximum_local_rotation_delta_degrees": float(np.rad2deg(max_rotation)),
        "maximum_ankle_target_error_over_height": float(max_target_error / height),
    }, indent=2), encoding="utf-8")
    print(target_path)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--clip", choices=[CLIP, "AttackPhysical"], default=CLIP)
    parser.add_argument("--side", choices=["left", "right"], default="left")
    parser.add_argument("--source", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--interframe", type=Path)
    args = parser.parse_args()
    if args.clip != CLIP and (args.source is None or args.output is None):
        parser.error("--source and --output are required for an alternate clip")
    source, target = (ATTACK, LEFT_COUNTER) if args.side == "left" else (LEFT_COUNTER, BOTH_COUNTER)
    main(args.side, args.source or source, args.output or target, args.interframe, args.clip)
