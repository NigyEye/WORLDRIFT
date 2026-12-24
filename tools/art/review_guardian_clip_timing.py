"""Render timestamped poses and measure hand motion on the staged Guardian rig."""
import argparse
import csv
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from audit_guardian_foot_contact import OUT, frame_set, sample_times, sha, world_vertices

SOURCE = OUT / "physical_playback_candidate/GuardianPhysicalGrounded.glb"
REVIEW = SOURCE.parent / "timing_review"
CLIPS = ("AttackPhysical", "CounterPhysical", "AttackMagical", "CounterMagical")
HANDS = ("LeftHand", "RightHand")


def main(source, review, clip, times):
    source_hash = sha(source)
    if bpy.ops.import_scene.gltf(filepath=str(source)) != {"FINISHED"}:
        raise RuntimeError("Guardian import failed")
    scene = bpy.context.scene
    rig, = (obj for obj in scene.objects if obj.type == "ARMATURE")
    mesh, = (obj for obj in scene.objects if obj.type == "MESH" and obj.find_armature() == rig)
    if len(rig.data.bones) != 24:
        raise ValueError("Unexpected Guardian skeleton")
    for obj in scene.objects:
        if obj.animation_data:
            for track in obj.animation_data.nla_tracks:
                track.mute = True
        if obj.type == "MESH" and obj != mesh:
            obj.hide_render = True
    rig.animation_data.action = None
    rig.data.pose_position = "REST"
    frame_set(scene, 0)
    points = world_vertices(mesh, bpy.context.evaluated_depsgraph_get())
    low, high = points.min(axis=0), points.max(axis=0)
    height = float(high[2] - low[2])
    center = Vector((low + high) / 2)
    rig.data.pose_position = "POSE"

    scene.world = bpy.data.worlds.new("Review backdrop")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = .35
    for relative, energy in [((-.5, -1.5, 1.4), 960), ((1.2, .5, 1.2), 1280)]:
        bpy.ops.object.light_add(type="AREA", location=center + Vector(relative) * height)
        light = bpy.context.object
        light.data.energy = energy
        light.data.size = height
        light.rotation_euler = (center - light.location).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.camera_add(location=center + Vector((1.6, -2.0, .35)) * height)
    camera = bpy.context.object
    camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = height * 1.32
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.render.resolution_x = 320
    scene.render.resolution_y = 320
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "JPEG"

    fps = scene.render.fps / scene.render.fps_base
    review.mkdir(parents=True, exist_ok=True)
    frames = []
    samples = []
    for name in (clip,) if clip else CLIPS:
        action = bpy.data.actions[name]
        rig.animation_data.action = action
        slot, = (slot for slot in action.slots if slot.target_id_type == "OBJECT")
        rig.animation_data.action_slot = slot
        first, last = map(float, action.frame_range)
        duration = (last - first) / fps
        for seconds in sample_times(duration, 60):
            frame_set(scene, first + seconds * fps)
            evaluated = rig.evaluated_get(bpy.context.evaluated_depsgraph_get())
            sample = {"clip": name, "seconds": seconds}
            hip = evaluated.pose.bones["Hips"].head
            for hand in HANDS:
                wrist = evaluated.matrix_world.to_3x3() @ (evaluated.pose.bones[hand].head - hip)
                sample.update({f"{hand}_{axis}": value for axis, value in zip("xyz", wrist)})
            samples.append(sample)
        selected = times or np.linspace(0, duration, 10)
        for index, seconds in enumerate(selected):
            if not 0 <= seconds <= duration + 1e-6:
                raise ValueError(f"{name}: {seconds:.3f}s outside clip")
            frame_set(scene, first + seconds * fps)
            filename = f"{name}_{seconds:.3f}_{index:02}.jpg"
            scene.render.filepath = str(review / filename)
            bpy.ops.render.render(write_still=True)
            frames.append({"clip": name, "seconds": round(float(seconds), 3), "file": filename})
    with (review / "WristMotion.csv").open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(samples[0]))
        writer.writeheader()
        writer.writerows(samples)
    if sha(source) != source_hash:
        raise ValueError("Source GLB changed during review")
    (review / "RenderedPoses.json").write_text(json.dumps({
        "source_sha256": source_hash,
        "bone_count": len(rig.data.bones),
        "world_rest_height": height,
        "sample_rate_hz": 60,
        "frames": frames,
    }, indent=2), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--out", type=Path, default=REVIEW)
    parser.add_argument("--clip", choices=CLIPS)
    parser.add_argument("--times", type=float, nargs="+")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    main(args.source.resolve(), args.out.resolve(), args.clip, args.times)
