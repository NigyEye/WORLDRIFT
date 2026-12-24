"""Offline geometric footwear audit; run Blender 5.2 -b -t 2 --python this.py.

No render, upload, source edit or automatic animation correction. Weighted shoe
vertex minima are not physical contact events or combat impact markers.
"""
import argparse
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import sys

os.environ["OPENBLAS_NUM_THREADS"] = "2"
os.environ["OMP_NUM_THREADS"] = "2"
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/meshy/guardian_animated/GuardianAnimated.glb"
OUT = SOURCE.parent / "foot_contact"
LABELS = ("AttackPhysical", "CounterPhysical", "AttackMagical", "CounterMagical", "CastCharge")
RATE = 30
THRESHOLD = .5


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def world_vertices(obj, depsgraph):
    evaluated = obj.evaluated_get(depsgraph)
    mesh = evaluated.to_mesh()
    try:
        if len(mesh.vertices) != len(obj.data.vertices):
            raise ValueError(f"Evaluation changed vertex count: {obj.name}")
        points = np.empty(len(mesh.vertices) * 3, dtype=np.float32)
        mesh.vertices.foreach_get("co", points)
        points = points.reshape((-1, 3))
        transform = np.asarray(evaluated.matrix_world, dtype=np.float64)
        world = points @ transform[:3, :3].T + transform[:3, 3]
        if not np.isfinite(world).all():
            raise ValueError(f"Nonfinite evaluated vertices: {obj.name}")
        return world
    finally:
        evaluated.to_mesh_clear()


def foot_mask(obj, names):
    indices = {group.index for group in obj.vertex_groups if group.name in names}
    if len(indices) != len(names):
        raise ValueError(f"Missing footwear weight groups on {obj.name}: {names}")
    return np.asarray([
        sum(group.weight for group in vertex.groups if group.group in indices) >= THRESHOLD
        for vertex in obj.data.vertices
    ], dtype=bool)


def frame_set(scene, frame):
    integer = math.floor(frame)
    scene.frame_set(integer, subframe=frame - integer)
    bpy.context.view_layer.update()


def sample_times(duration, rate=RATE):
    result = [min(duration, index / rate) for index in range(math.floor(duration * rate + 1e-8) + 1)]
    if duration - result[-1] > 1e-8:
        result.append(duration)
    else:
        result[-1] = duration
    return result


def main(source=SOURCE, out=OUT, rate=RATE):
    original_hash = sha(source)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    scene = bpy.context.scene
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    rigs = [obj for obj in scene.objects if obj.type == "ARMATURE"]
    if len(rigs) != 1 or len(rigs[0].data.bones) != 24:
        raise ValueError("Expected exactly one 24-bone armature")
    rig = rigs[0]
    if "Hips" not in rig.data.bones:
        raise ValueError("Missing Hips bone")
    meshes = [obj for obj in scene.objects if obj.type == "MESH" and obj.find_armature() == rig]
    if len(meshes) != 1:
        raise ValueError("Expected the author's single skinned body mesh")
    mesh = meshes[0]
    for obj in scene.objects:
        if obj.animation_data:
            for track in obj.animation_data.nla_tracks:
                track.mute = True
    rig.animation_data_create()
    rig.animation_data.action = None
    masks = {
        "left": foot_mask(mesh, {"LeftFoot", "LeftToeBase"}),
        "right": foot_mask(mesh, {"RightFoot", "RightToeBase"}),
    }
    if any(not mask.any() for mask in masks.values()):
        raise ValueError("Empty weighted footwear selection")
    rig.data.pose_position = "REST"
    frame_set(scene, 0)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    rest_points = world_vertices(mesh, depsgraph)
    low, high = rest_points.min(axis=0), rest_points.max(axis=0)
    floor = float(low[2])
    height = float(high[2] - low[2])
    if height <= 0:
        raise ValueError("Invalid rest height")
    rest_feet = {side: float(rest_points[mask, 2].min()) for side, mask in masks.items()}
    rig.data.pose_position = "POSE"
    fps = scene.render.fps / scene.render.fps_base
    if not math.isfinite(fps) or fps <= 0:
        raise ValueError("Invalid scene frame rate")
    rows, reports = [], []
    for label in LABELS:
        matches = [action for action in bpy.data.actions if action.name == label]
        if len(matches) != 1:
            raise ValueError(f"Expected a unique action: {label}")
        action = matches[0]
        rig.animation_data.action = action
        if action.slots:
            compatible = [slot for slot in action.slots if slot.target_id_type == "OBJECT"]
            if len(compatible) != 1:
                raise ValueError(f"Ambiguous object animation slots: {label}")
            rig.animation_data.action_slot = compatible[0]
        start, end = map(float, action.frame_range)
        duration = (end - start) / fps
        if not math.isfinite(duration) or duration <= 0:
            raise ValueError(f"Invalid action range: {label}")
        clip_rows = []
        for seconds in sample_times(duration, rate):
            frame = start + seconds * fps
            frame_set(scene, frame)
            depsgraph = bpy.context.evaluated_depsgraph_get()
            points = world_vertices(mesh, depsgraph)
            evaluated_rig = rig.evaluated_get(depsgraph)
            hips = (evaluated_rig.matrix_world @ evaluated_rig.pose.bones["Hips"].matrix).translation
            if not all(math.isfinite(value) for value in hips):
                raise ValueError("Nonfinite world hips position")
            row = {"clip": label, "seconds": seconds, "frame": frame,
                   "hips_world_x": float(hips.x), "hips_world_y": float(hips.y), "hips_world_z": float(hips.z)}
            for side, mask in masks.items():
                minimum = float(points[mask, 2].min())
                delta = minimum - floor
                row.update({f"{side}_foot_min_world_z": minimum,
                            f"{side}_signed_above_rest_floor": delta,
                            f"{side}_signed_above_rest_floor_over_height": delta / height,
                            f"{side}_lift_above_rest_floor": max(0., delta),
                            f"{side}_penetration_below_rest_floor": max(0., -delta)})
            rows.append(row)
            clip_rows.append(row)
        hips_values = np.asarray([[row[f"hips_world_{axis}"] for axis in "xyz"] for row in clip_rows])
        ranges = hips_values.max(axis=0) - hips_values.min(axis=0)
        summary = {"clip": label, "frame_range": [start, end], "duration_seconds": duration,
                   "samples": len(clip_rows), "includes_start_and_end": True,
                   "hips_world_range_xyz": ranges.tolist(),
                   "hips_planar_range_xy": ranges[:2].tolist(),
                   "hips_planar_range_xy_over_height": (ranges[:2] / height).tolist()}
        for side in masks:
            deltas = [row[f"{side}_signed_above_rest_floor"] for row in clip_rows]
            summary[side] = {"signed_floor_delta_range": [min(deltas), max(deltas)],
                             "signed_floor_delta_range_over_height": [min(deltas) / height, max(deltas) / height],
                             "maximum_lift": max(0., max(deltas)),
                             "maximum_penetration": max(0., -min(deltas))}
        reports.append(summary)
        print(f"[foot-contact] {label}: {len(clip_rows)} samples", flush=True)
    if sha(source) != original_hash:
        raise ValueError("Original GLB changed during audit")
    report = {
        "source": str(source), "source_sha256": original_hash, "source_preserved": True,
        "status": "GEOMETRIC_SAMPLING_ONLY_NOT_ART_OR_RUNTIME_APPROVAL", "runtime_ready": False,
        "scope": "World-Z minima of vertices weighted >=0.5 to each Foot+ToeBase pair, relative to evaluated REST body floor. Not physics contacts or combat timing markers.",
        "world_vertical_axis": "Z", "planar_axes": ["X", "Y"], "sample_rate_hz": rate,
        "scene_fps": scene.render.fps, "scene_fps_base": scene.render.fps_base,
        "effective_fps": fps, "bone_count": len(rig.data.bones), "vertex_count": len(mesh.data.vertices),
        "rest_world_bounds": [low.tolist(), high.tolist()], "rest_world_height": height,
        "rest_world_floor_z": floor, "rest_foot_min_world_z": rest_feet,
        "foot_weight_sum_threshold": THRESHOLD,
        "selected_foot_vertices": {side: int(mask.sum()) for side, mask in masks.items()},
        "clips": reports, "csv": "FootContactFrames.csv", "total_samples": len(rows),
        "limitations": [f"{rate} Hz may miss between-sample extrema", "weighted mask omits vertices below threshold",
                        "REST floor is the full body minimum, not an asserted physical ground plane",
                        "This audit does not modify the input or establish artistic acceptance"],
    }
    out.mkdir(parents=True, exist_ok=True)
    with (out / "FootContactFrames.csv").open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    (out / "FootContactQA.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({"clips": len(reports), "samples": len(rows), "source_preserved": True}), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--rate", type=int, default=RATE)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.rate <= 0:
        parser.error("--rate must be positive")
    main(args.source, args.out, args.rate)
