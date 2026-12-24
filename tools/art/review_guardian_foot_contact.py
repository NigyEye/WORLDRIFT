"""Render footwear extrema or fixed-camera pose sequences from the measured clips."""
import argparse
import csv
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/art"))
from audit_guardian_foot_contact import SOURCE, OUT, foot_mask, frame_set, sha, world_vertices


def main(sequence=False, source=SOURCE, out=OUT, clip=None, center=None):
    source, out = source.resolve(), out.resolve()
    report = json.loads((out / "FootContactQA.json").read_text(encoding="utf-8"))
    before = sha(source)
    if report["source_sha256"] != before:
        raise ValueError("Foot contact report is stale")
    with (out / "FootContactFrames.csv").open(encoding="utf-8", newline="") as handle:
        rows = list(csv.DictReader(handle))
    support_height = lambda row: min(float(row[side + "_signed_above_rest_floor"]) for side in ("left", "right"))
    cases = [
        ("AttackPhysical_MaxSupportGap", max((r for r in rows if r["clip"] == "AttackPhysical"), key=support_height)),
        ("CounterPhysical_MinFootHeight", min((r for r in rows if r["clip"] == "CounterPhysical"), key=support_height)),
    ]
    if clip:
        cases = [(label, row) for label, row in cases if row["clip"] == clip]
        if center is not None:
            row = min((row for row in rows if row["clip"] == clip),
                      key=lambda row: abs(float(row["seconds"]) - center))
            cases = [(clip, row)]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    scene = bpy.context.scene
    rig, = [o for o in scene.objects if o.type == "ARMATURE"]
    bodies = [o for o in scene.objects if o.type == "MESH" and o.find_armature() == rig]
    body, = bodies
    feet = foot_mask(body, {"LeftFoot", "LeftToeBase"}) | foot_mask(body, {"RightFoot", "RightToeBase"})
    for obj in scene.objects:
        if obj.animation_data:
            for track in obj.animation_data.nla_tracks: track.mute = True
        if obj.type == "MESH" and obj not in bodies: obj.hide_render = True
    height, floor = report["rest_world_height"], report["rest_world_floor_z"]
    low, high = map(Vector, report["rest_world_bounds"])
    center = (low + high) * .5
    focus = Vector((center.x, center.y, floor + height * .055))
    bpy.ops.mesh.primitive_plane_add(size=height * 3, location=(center.x, center.y, floor))
    ground = bpy.context.object
    ground.name = "Diagnostic_REST_Floor"
    mat = bpy.data.materials.new("Neutral diagnostic floor")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (.31, .34, .38, 1)
    shader.inputs["Roughness"].default_value = .9
    ground.data.materials.append(mat)
    scene.world = bpy.data.worlds.new("Neutral footwear review")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (.3, .34, .4, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .45
    for delta, power in [((1, -1.5, 2), 1100), ((-1, .2, 1), 700)]:
        bpy.ops.object.light_add(type="AREA", location=center + Vector(delta) * height)
        light = bpy.context.object
        light.data.energy, light.data.shape, light.data.size = power, "DISK", height
        light.rotation_euler = (focus - light.location).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.camera_add(location=focus + Vector((.45, -.85, .3)) * height)
    camera = bpy.context.object
    camera.rotation_euler = (focus - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera.data.type, camera.data.ortho_scale = "ORTHO", height * .47
    scene.camera = camera
    scene.render.engine = "CYCLES"
    scene.cycles.device, scene.cycles.samples, scene.cycles.use_denoising = "CPU", 8, True
    scene.render.threads_mode, scene.render.threads = "FIXED", 2
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 768, 512, 100
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "JPEG", "RGB"
    scene.render.image_settings.quality = 85
    reviews = []
    def frame_points(points, aspect):
        lower, upper = points.min(axis=0), points.max(axis=0)
        lower[2] = min(lower[2], floor)
        target = Vector((lower + upper) * .5)
        camera.location = target + Vector((.45, -.85, .3)) * height * 2
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        rotation = camera.rotation_euler.to_matrix()
        # Include the floor directly beneath every sample, so a gap remains in
        # frame. Fit the actual deformed footwear, not the REST body center.
        floor_points = points.copy()
        floor_points[:, 2] = floor
        projected = np.vstack((points, floor_points))
        width = np.ptp(projected @ np.asarray(rotation.col[0]))
        vertical = np.ptp(projected @ np.asarray(rotation.col[1]))
        camera.data.ortho_scale = float(max(width, vertical * aspect) * 1.25)

    if sequence:
        output = out / "sequences"
        output.mkdir(exist_ok=True)
        scene.cycles.samples = 4
        scene.render.resolution_x, scene.render.resolution_y = 480, 480
        for label, center_row in cases:
            action, = [a for a in bpy.data.actions if a.name == center_row["clip"]]
            rig.animation_data.action = action
            if action.slots:
                rig.animation_data.action_slot = action.slots[0]
            clip_rows = [row for row in rows if row["clip"] == action.name]
            center_time = float(center_row["seconds"])
            # Use the measured 30 Hz poses nearest to each target time.
            times = [center_time + offset for offset in (-.6, -.4, -.2, 0, .2, .4, .6)]
            samples = [min(clip_rows, key=lambda row: abs(float(row["seconds"]) - time)) for time in times]
            samples = list({row["frame"]: row for row in samples}.values())
            bounds = []
            for row in samples:
                frame_set(scene, float(row["frame"]))
                bounds.append(world_vertices(body, bpy.context.evaluated_depsgraph_get()))
            frame_points(np.vstack(bounds), 1)
            for index, row in enumerate(samples):
                frame_set(scene, float(row["frame"]))
                file = f"{label}_{index:02}.jpg"
                scene.render.filepath = str(output / file)
                bpy.ops.render.render(write_still=True)
                reviews.append({
                    "file": file,
                    "clip": action.name,
                    "seconds": float(row["seconds"]),
                    "left_floor_delta_over_height": float(row["left_signed_above_rest_floor_over_height"]),
                    "right_floor_delta_over_height": float(row["right_signed_above_rest_floor_over_height"]),
                })
        if sha(source) != before:
            raise ValueError("Source GLB changed")
        (output / "FootSequenceQA.json").write_text(json.dumps({
            "source_sha256": before,
            "scope": "Fixed camera per clip, observed against the REST reference plane.",
            "animation_unchanged": True,
            "reviews": reviews,
        }, indent=2), encoding="utf-8")
        return

    for label, row in cases:
        action, = [a for a in bpy.data.actions if a.name == row["clip"]]
        rig.animation_data.action = action
        if action.slots: rig.animation_data.action_slot = action.slots[0]
        frame_set(scene, float(row["frame"]))
        points = world_vertices(body, bpy.context.evaluated_depsgraph_get())
        scene.render.resolution_x, scene.render.resolution_y = 768, 512
        frame_points(points[feet], 768 / 512)
        scene.render.filepath = str(out / (label + ".jpg"))
        bpy.ops.render.render(write_still=True)
        scene.render.resolution_x, scene.render.resolution_y = 640, 640
        frame_points(points, 1)
        scene.render.filepath = str(out / (label + "_FullPose.jpg"))
        bpy.ops.render.render(write_still=True)
        reviews.append({"file": label + ".jpg", "clip": row["clip"], "seconds": float(row["seconds"]),
                        "full_pose_file": label + "_FullPose.jpg",
                        "left_floor_delta_over_height": float(row["left_signed_above_rest_floor_over_height"]),
                        "right_floor_delta_over_height": float(row["right_signed_above_rest_floor_over_height"])})
    if sha(source) != before: raise ValueError("Source GLB changed")
    (out / "FootReviewQA.json").write_text(json.dumps({"source_sha256": before,
        "scope": "Two sampled footwear extrema against the REST reference plane; not artistic or runtime approval.",
        "animation_unchanged": True, "reviews": reviews}, indent=2), encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sequence", action="store_true")
    parser.add_argument("--source", type=Path, default=SOURCE)
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--clip", choices=["AttackPhysical", "CounterPhysical"])
    parser.add_argument("--center", type=float)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    if args.center is not None and not args.clip:
        parser.error("--center requires --clip")
    main(args.sequence, args.source, args.out, args.clip, args.center)
